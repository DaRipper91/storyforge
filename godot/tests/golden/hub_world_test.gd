extends SceneTree
## Regression test for the Central Hub world (WP4): the hero spawns inside the camera frame, the ground
## uses baked albedo+normal PBR textures, and the scene stays inside the mobile budget.
##
##   godot --headless --path godot -s res://tests/golden/hub_world_test.gd -- --backend=local --save-dir=<dir>
## Last line: RESULT: OK | RESULT: FAILED. Includes negative controls (the checks must be able to fail).

const ABILITIES := {"STR": 8, "DEX": 15, "CON": 14, "INT": 10, "WIS": 12, "CHA": 13}
const MAX_TRIS := 150000
const MAX_DRAWS := 150
const MAX_SHADOW_LIGHTS := 2
const MAX_OMNI := 8

var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run()


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s" % label)


func _post(pc: Node, path: String, body: Dictionary) -> Array:
	var http = pc.post_request(path, body)
	return await http.request_completed


func _walk(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children():
		_walk(c, out)


## True when the world point projects inside the viewport rectangle and in front of the camera.
func _in_view(cam: Camera3D, p: Vector3) -> bool:
	if cam.is_position_behind(p):
		return false
	var rect := Rect2(Vector2.ZERO, cam.get_viewport().get_visible_rect().size).grow(-4.0)
	return rect.has_point(cam.unproject_position(p))


func _has_pbr(m: Material) -> bool:
	var sm := m as StandardMaterial3D
	return sm != null and sm.albedo_texture != null and sm.normal_enabled and sm.normal_texture != null


func _tris_of(mesh: Mesh) -> int:
	var t := 0
	for s in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			t += (idx as PackedInt32Array).size() / 3
		else:
			t += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func _run() -> void:
	await process_frame
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var pc := root.get_node_or_null("PythonClient")
	_ok(pc != null, "PythonClient autoload present")
	if pc == null:
		print("RESULT: FAILED")
		quit(1)
		return
	await _post(pc, "/lobby/join", {"controller_id": "world"})
	await _post(pc, "/lobby/set_phase", {"phase": "creation"})
	await _post(pc, "/character/create", {"abilities": ABILITIES, "evolution_state": "behemoth", "name": "Hero",
		"predator_role": "vanguard", "race": "bloodweaver", "slot_index": 0, "starting_era": "after"})
	await _post(pc, "/lobby/start", {})

	var tabletop := (load("res://scenes/Tabletop.tscn") as PackedScene).instantiate()
	root.add_child(tabletop)
	for _i in 90:
		await process_frame
	var cam: Camera3D = tabletop.camera

	print("-- spawn framing")
	_ok(tabletop._current_room_id == "central_hub", "current room is central_hub (%s)" % tabletop._current_room_id)
	_ok(not tabletop._miniatures.is_empty(), "a miniature exists")
	for k in tabletop._miniatures:
		var mini: Node3D = tabletop._miniatures[k]
		var head := mini.global_position + Vector3(0, 0.9, 0)
		_ok(_in_view(cam, mini.global_position) and _in_view(cam, head),
			"hero %s feet+head inside the camera frame (feet at %s)" % [k, str(cam.unproject_position(mini.global_position))])
	_ok(not _in_view(cam, Vector3(400, 0, 400)), "negative control: a point far away is NOT in view")

	print("-- world nodes")
	var nodes: Array = []
	_walk(tabletop, nodes)
	var detail: Node = tabletop.get_node_or_null("DungeonRoot/CentralHub/Detail")
	_ok(detail != null, "hub Detail node built")
	var plaza := tabletop.get_node_or_null("DungeonRoot/CentralHub/Detail/PlazaCobble") as MeshInstance3D
	var grass := tabletop.get_node_or_null("DungeonRoot/CentralHub/Detail/GroundGrass") as MeshInstance3D
	_ok(plaza != null and _has_pbr(plaza.material_override), "plaza ground has albedo + normal textures")
	_ok(grass != null and _has_pbr(grass.material_override), "outer ground has albedo + normal textures")
	_ok(not _has_pbr(StandardMaterial3D.new()), "negative control: a plain material is not PBR-textured")
	_ok(tabletop.get_node_or_null("DungeonRoot/CentralHub/Terrain/Ground/CollisionShape3D") != null, "ground collision kept")
	_ok(tabletop.get_node_or_null("DungeonRoot/CentralHub/SpawnPoint") != null, "SpawnPoint kept")
	var envs := 0
	for n in nodes:
		if n is WorldEnvironment:
			envs += 1
	_ok(envs == 1, "exactly one WorldEnvironment (%d)" % envs)

	print("-- budget")
	var tris := 0
	var draws := 0
	var shadow_lights := 0
	var omni := 0
	for n in nodes:
		if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree() and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			if mi.get_parent() is Node3D and mi.get_parent().name.begins_with("Mini_"):
				pass
			tris += _tris_of(mi.mesh)
			draws += mi.mesh.get_surface_count()
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).is_visible_in_tree():
			var mm := (n as MultiMeshInstance3D).multimesh
			tris += _tris_of(mm.mesh) * mm.instance_count
			draws += 1
		elif n is CPUParticles3D and (n as CPUParticles3D).is_visible_in_tree():
			draws += 1
		if n is Light3D and (n as Light3D).is_visible_in_tree():
			if (n as Light3D).shadow_enabled:
				shadow_lights += 1
			if n is OmniLight3D:
				omni += 1
	print("  numbers: triangles=%d draw_calls~%d shadow_lights=%d omni_lights=%d nodes=%d" % [tris, draws, shadow_lights, omni, nodes.size()])
	_ok(tris <= MAX_TRIS, "triangles %d <= %d" % [tris, MAX_TRIS])
	_ok(tris > 5000, "hub is detailed (triangles %d > 5000)" % tris)
	_ok(draws <= MAX_DRAWS, "draw calls %d <= %d" % [draws, MAX_DRAWS])
	_ok(shadow_lights <= MAX_SHADOW_LIGHTS, "shadow-casting lights %d <= %d" % [shadow_lights, MAX_SHADOW_LIGHTS])
	_ok(omni <= MAX_OMNI, "visible omni lights %d <= %d (mobile per-object limit)" % [omni, MAX_OMNI])

	print("-- orphans")
	tabletop.queue_free()
	for _i in 10:
		await process_frame
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_ok(orphans_after <= orphans_before, "no orphan nodes left by the hub (%d -> %d)" % [orphans_before, orphans_after])

	print("hub_world_test: %d checks, %d failed" % [_checks, _failed])
	print("RESULT: OK" if _failed == 0 else "RESULT: FAILED")
	quit(0 if _failed == 0 else 1)
