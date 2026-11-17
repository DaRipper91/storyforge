extends SceneTree
## Dev tool (WP3): renders the detailed characters (race x state x role) to PNGs through an
## offscreen SubViewport. Needs a window (not --headless).
##
##   godot --path godot --resolution 2410x1080 -s res://tests/visual/details_sheet.gd -- \
##       --out-dir=/abs/dir --parts=solo,heroes,phone,grid,matrix,walk [--race=voidwraith]
##       [--races=a,b,c] [--state=behemoth] [--role=vanguard] [--prefix=wp3-] [--size=2400x1080]
##
## solo    : one race (--race/--state/--role), four views: front, 3/4, side, back (close, 20 deg down)
## heroes  : the 5 hero races, tabletop angle (ortho, 45 deg) and close 3/4 view -> 2 images
## phone   : the 5 heroes at phone scale (~120 px tall) next to the plain bases is not needed: just 120 px
## grid    : all 35 races (or --races) in a grid, tabletop angle
## matrix  : one race (--race), 4 states x 4 roles
## walk    : heroes (or --races): Walk frames + Run + Death, side view, all details on
## Prints one line per image. Exit code 1 if any image failed to save.

const _Races := preload("res://scripts/core/data/races_data.gd")
const HEROES := ["voidwraith", "solarlord", "bloodweaver", "ironveil", "ashenborn"]
const STATES := ["behemoth", "phantom", "swarm_host", "mimic"]
const ROLES := ["stalker", "vanguard", "catalyst", "siphoner"]

var _fail := false
var _state := ""
var _role := ""


func _init() -> void:
	call_deferred("_run")


func _arg(arg_name: String, default_value := "") -> String:
	var prefix := "--%s=" % arg_name
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return default_value


func _stage(parent: Node, bg := Color(0.16, 0.14, 0.12)) -> Node3D:
	var stage := Node3D.new()
	parent.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.light_energy = 1.2
	stage.add_child(sun)
	return stage


func _floor(stage: Node3D, centre: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.26, 0.21)
	mi.material_override = mat
	mi.position = centre + Vector3(0.0, -0.01, 0.0)
	stage.add_child(mi)


func _label(stage: Node3D, text: String, pos: Vector3, size := 0.0035) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	stage.add_child(l)


func _spawn(stage: Node3D, race: String, pos: Vector3, yaw_deg := 0.0, state := "", role := "") -> CharacterModel:
	var cm := CharacterModel.new()
	stage.add_child(cm)
	var opts := {}
	if state != "":
		opts["state"] = state
	if role != "":
		opts["role"] = role
	if not cm.setup(race, opts):
		printerr("CharacterModel.setup FAILED for ", race)
		_fail = true
	cm.position = pos
	cm.rotation.y = deg_to_rad(180.0 + yaw_deg)
	return cm


func _pose(cm: CharacterModel, clip: StringName, t: float) -> void:
	var ap := cm.get_animation_player()
	if ap == null:
		return
	ap.stop()
	ap.play(clip)
	ap.pause()
	ap.seek(t, true)


func _camera(stage: Node3D, focus: Vector3, size: float, pitch: float, yaw: float, dist := 30.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.far = 200.0
	stage.add_child(cam)
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	cam.position = focus + Vector3(dist * cos(p) * sin(y), dist * sin(p), dist * cos(p) * cos(y))
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	return cam


func _save(img: Image, path: String) -> void:
	var err := img.save_png(path)
	print("SAVED %s (%dx%d) err=%d" % [path, img.get_width(), img.get_height(), err])
	if err != OK:
		_fail = true


func _frames(n := 6) -> void:
	for _i in n:
		await process_frame


## Renders `build` (a Callable taking the stage) into an offscreen viewport and saves it.
func _shoot(size: Vector2i, build: Callable, path: String, waits := 8) -> void:
	var sv := SubViewport.new()
	sv.size = size
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(sv)
	var stage := _stage(sv)
	build.call(stage)
	await _frames(waits)
	_save(sv.get_texture().get_image(), path)
	sv.queue_free()
	await _frames(2)


func _run() -> void:
	var out_dir := _arg("out-dir", "/tmp")
	var prefix := _arg("prefix", "")
	var parts := _arg("parts", "heroes").split(",", false)
	var race := _arg("race", "voidwraith")
	_state = _arg("state", "")
	_role = _arg("role", "")
	var races: PackedStringArray = _arg("races").split(",", false)
	var sz := _arg("size", "2400x1080").split("x")
	var size := Vector2i(int(sz[0]), int(sz[1]))
	var idle := HumanoidAnimLibrary.CLIP_IDLE

	if "solo" in parts:
		await _shoot(size, func(stage: Node3D) -> void:
			var views := [["front", 0.0, 15.0], ["3/4", 35.0, 20.0], ["side", 90.0, 15.0], ["back", 180.0, 15.0]]
			for i in views.size():
				var pos := Vector3((i - 1.5) * 1.1, 0.0, 0.0)
				var cm := _spawn(stage, race, pos, views[i][1], _state, _role)
				_pose(cm, idle, 0.8)
			_floor(stage, Vector3.ZERO, Vector2(8.0, 3.0))
			_camera(stage, Vector3(0.0, 0.45, 0.0), 1.9, 15.0, 0.0),
			"%s/%ssolo_%s%s%s.png" % [out_dir, prefix, race, "_" + _state if _state != "" else "", "_" + _role if _role != "" else ""])

	if "surfdebug" in parts:
		# Each surface of each base in a flat debug colour: 0 red 1 green 2 blue 3 yellow 4 magenta
		await _shoot(size, func(stage: Node3D) -> void:
			var pal := [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW, Color.MAGENTA]
			var bright := {"head": 1.0, "body": 0.7, "legs": 0.45, "feet": 0.25, "pants": 0.45}
			var dl: PackedStringArray = races if not races.is_empty() else PackedStringArray(HEROES)
			for i in dl.size():
				var cm := _spawn(stage, dl[i], Vector3((i - (dl.size() - 1) * 0.5) * 0.9, 0.0, 0.0), 0.0)
				_pose(cm, idle, 0.8)
				for node in cm.find_children("*", "MeshInstance3D", true, false):
					var mi := node as MeshInstance3D
					var z := 0.6
					for k in bright:
						if String(mi.name).to_lower().contains(k):
							z = bright[k]
					for si in mi.mesh.get_surface_count():
						var m := StandardMaterial3D.new()
						m.albedo_color = pal[si % 5] * z
						m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						mi.set_surface_override_material(si, m)
			_floor(stage, Vector3.ZERO, Vector2(8.0, 3.0))
			_camera(stage, Vector3(0.0, 0.7, 0.0), 1.9, 0.0, 0.0),
			"%s/%ssurfdebug.png" % [out_dir, prefix])

	if "heroes" in parts:
		var hs: PackedStringArray = races if not races.is_empty() else PackedStringArray(HEROES)
		await _shoot(size, func(stage: Node3D) -> void:
			for i in hs.size():
				var pos := Vector3((i - (hs.size() - 1) * 0.5) * 1.25, 0.0, 0.0)
				_pose(_spawn(stage, hs[i], pos, 0.0, _state, _role), idle, 0.8)
				_label(stage, hs[i], pos + Vector3(0.0, -0.02, 0.45))
			_floor(stage, Vector3.ZERO, Vector2(12.0, 5.0))
			_camera(stage, Vector3(0.0, 0.45, 0.0), 1.9, 45.0, 0.0),
			"%s/%sheroes_tabletop.png" % [out_dir, prefix])
		await _shoot(size, func(stage: Node3D) -> void:
			for i in hs.size():
				var pos := Vector3((i - (hs.size() - 1) * 0.5) * 1.05, 0.0, 0.0)
				_pose(_spawn(stage, hs[i], pos, 28.0, _state, _role), idle, 0.8)
			_floor(stage, Vector3.ZERO, Vector2(12.0, 5.0))
			_camera(stage, Vector3(0.0, 0.5, 0.0), 1.55, 12.0, 0.0),
			"%s/%sheroes_close.png" % [out_dir, prefix])

	if "phone" in parts:
		var hs2: PackedStringArray = races if not races.is_empty() else PackedStringArray(HEROES)
		# 120 px for a 0.9 tall character at the 45 degree tabletop pitch
		var units := 1080.0 * 0.9 * cos(deg_to_rad(45.0)) / 120.0
		await _shoot(Vector2i(2400, 1080), func(stage: Node3D) -> void:
			for i in hs2.size():
				var pos := Vector3((i - (hs2.size() - 1) * 0.5) * 1.6, 0.0, 0.0)
				_pose(_spawn(stage, hs2[i], pos, 0.0, _state, _role), idle, 0.8)
			_floor(stage, Vector3.ZERO, Vector2(60.0, 30.0))
			_camera(stage, Vector3(0.0, 0.3, 0.0), units, 45.0, 0.0),
			"%s/%sphone.png" % [out_dir, prefix])

	if "grid" in parts:
		var all: PackedStringArray = races if not races.is_empty() else PackedStringArray(_Races.RACES.keys())
		await _shoot(size, func(stage: Node3D) -> void:
			var cols := 7
			var cell := 1.15
			var rows := int(ceil(all.size() / float(cols)))
			for i in all.size():
				var pos := Vector3((i % cols - (cols - 1) * 0.5) * cell, 0.0, ((i / cols) - (rows - 1) * 0.5) * cell * 1.12)
				_pose(_spawn(stage, all[i], pos, 0.0, _state, _role), idle, 0.8)
				_label(stage, all[i], pos + Vector3(0.0, -0.02, 0.45), 0.0028)
			_floor(stage, Vector3.ZERO, Vector2(cols * cell + 1.0, rows * cell * 1.2 + 1.0))
			_camera(stage, Vector3(0.0, 0.35, 0.0), rows * cell * 1.12 * 0.95 + 1.9, 38.0, 0.0),
			"%s/%sgrid.png" % [out_dir, prefix], 10)

	if "matrix" in parts:
		await _shoot(size, func(stage: Node3D) -> void:
			for si in STATES.size():
				for ri in ROLES.size():
					var pos := Vector3((ri - 1.5) * 1.3, 0.0, (si - 1.5) * 1.3)
					_pose(_spawn(stage, race, pos, 0.0, STATES[si], ROLES[ri]), idle, 0.8)
					_label(stage, "%s / %s" % [STATES[si], ROLES[ri]], pos + Vector3(0.0, -0.02, 0.5), 0.003)
			_floor(stage, Vector3.ZERO, Vector2(8.0, 8.0))
			_camera(stage, Vector3(0.0, 0.3, 0.0), 5.6, 40.0, 0.0),
			"%s/%smatrix_%s.png" % [out_dir, prefix, race], 12)

	if "walk" in parts:
		var ws: PackedStringArray = races if not races.is_empty() else PackedStringArray(HEROES)
		await _shoot(size, func(stage: Node3D) -> void:
			var times := [0.0, 0.2, 0.4, 0.6]
			var dx := 1.2
			for gi in ws.size():
				var y := (2 - gi) * 1.2
				for ti in times.size():
					_pose(_spawn(stage, ws[gi], Vector3((ti - 2.5) * dx, y, 0.0), 90.0, _state, _role), HumanoidAnimLibrary.CLIP_WALK, times[ti])
				_pose(_spawn(stage, ws[gi], Vector3(1.5 * dx, y, 0.0), 90.0, _state, _role), HumanoidAnimLibrary.CLIP_RUN, 0.12)
				_pose(_spawn(stage, ws[gi], Vector3(2.5 * dx + 0.3, y, 0.0), 90.0, _state, _role), HumanoidAnimLibrary.CLIP_DEATH, HumanoidAnimLibrary.DEATH_LENGTH)
				_label(stage, ws[gi], Vector3(-4.4, y + 0.5, 0.0))
			_camera(stage, Vector3(-0.2, 0.2, 0.0), 6.3, 0.0, 0.0),
			"%s/%swalk.png" % [out_dir, prefix], 10)

	if "poses" in parts:
		# One race, side view, 8 poses incl. Interact/Hit.
		await _shoot(size, func(stage: Node3D) -> void:
			var poses := [
				[HumanoidAnimLibrary.CLIP_IDLE, 0.8], [HumanoidAnimLibrary.CLIP_WALK, 0.2],
				[HumanoidAnimLibrary.CLIP_RUN, 0.12], [HumanoidAnimLibrary.CLIP_INTERACT, 0.45],
				[HumanoidAnimLibrary.CLIP_HIT, 0.15], [HumanoidAnimLibrary.CLIP_DEATH, 0.3],
				[HumanoidAnimLibrary.CLIP_DEATH, 0.55], [HumanoidAnimLibrary.CLIP_DEATH, HumanoidAnimLibrary.DEATH_LENGTH],
			]
			for i in poses.size():
				var pos := Vector3(((i % 4) - 1.5) * 1.3, (1 - i / 4) * 1.3, 0.0)
				_pose(_spawn(stage, race, pos, 90.0, _state, _role), poses[i][0], poses[i][1])
				_label(stage, "%s %.2f" % [poses[i][0], poses[i][1]], pos + Vector3(0.0, -0.1, 0.0))
			_camera(stage, Vector3(0.0, 0.85, 0.0), 3.4, 0.0, 0.0),
			"%s/%sposes_%s.png" % [out_dir, prefix, race], 10)

	quit(1 if _fail else 0)
