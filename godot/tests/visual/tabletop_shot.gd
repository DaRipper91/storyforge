extends SceneTree
## Dev tool: put a character into the REAL Tabletop scene (offline backend, throwaway save dir) and
## screenshot it at the size of a phone window. Needs a display (not --headless).
##
##   godot --path godot --resolution 2410x1080 -s res://tests/visual/tabletop_shot.gd -- \
##       --backend=local --save-dir=/abs/dir --out=/abs/shot.png [--race=bloodweaver] [--zoom=-3] [--wait=90]
##
## --zoom=N sends |N| mouse-wheel steps (negative = zoom in, positive = out) through the same
## input path the wheel and the touch layer's pinch use, so it also proves zoom actually works.
## --room=<room id> shows another seeded room (the hero is moved to a floor cell near its middle);
## --hour=N sets the in-game hour (day/night look); --yaw/--pitch orbit the camera (degrees).
## Prints the Camera3D size, the on-screen height of the player's mini (base 1280x720 viewport px:
## multiply by the window height / 720 for real pixels) and RenderingServer triangle / draw-call counts.

const ABILITIES := {"STR": 8, "DEX": 15, "CON": 14, "INT": 10, "WIS": 12, "CHA": 13}


func _init() -> void:
	call_deferred("_run")


func _arg(arg_name: String, default_value := "") -> String:
	var prefix := "--%s=" % arg_name
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return default_value


func _post(pc: Node, path: String, body: Dictionary) -> Array:
	var http = pc.post_request(path, body)
	return await http.request_completed


func _run() -> void:
	var out_path := _arg("out", "/tmp/tabletop_shot.png")
	var race := _arg("race", "bloodweaver")
	var zoom := int(_arg("zoom", "0"))
	var waits := int(_arg("wait", "90"))

	var pc := get_root().get_node_or_null("PythonClient")
	if pc == null:
		print("SHOT no PythonClient autoload")
		quit(2)
		return
	for _i in 6:
		await process_frame

	var last_state := {}
	pc.state_updated.connect(func(st): last_state = st)
	await _post(pc, "/lobby/join", {"controller_id": "shot"})
	await _post(pc, "/lobby/set_phase", {"phase": "creation"})
	var r := await _post(pc, "/character/create", {
		"abilities": ABILITIES, "evolution_state": "behemoth", "name": "Hero",
		"predator_role": "vanguard", "race": race, "slot_index": 0, "starting_era": "after"})
	print("SHOT create_character status=%d" % int(r[1]))
	r = await _post(pc, "/lobby/start", {})
	print("SHOT start status=%d" % int(r[1]))

	var tabletop := (load("res://scenes/Tabletop.tscn") as PackedScene).instantiate()
	get_root().add_child(tabletop)
	for _i in waits:
		await process_frame

	var room := _arg("room", "")
	if not room.is_empty() and not last_state.is_empty():
		var st: Dictionary = last_state.duplicate(true)
		st["current_room_id"] = room
		var rdict: Dictionary = st["rooms"][room]
		var rw: int = rdict["width"]
		var rh: int = rdict["height"]
		var spot := Vector2i(rw / 2, rh / 2)
		for ring in range(0, 6):
			var found := false
			for dy in range(-ring, ring + 1):
				for dx in range(-ring, ring + 1):
					var cx := spot.x + dx
					var cy := spot.y + dy
					var idx: int = cy * rw + cx
					if idx < rdict["cells"].size() and rdict["cells"][idx]["terrain"] == "floor" and not found:
						spot = Vector2i(cx, cy)
						found = true
			if found:
				break
		for ch in st["characters"].values():
			ch["position"] = {"x": spot.x, "y": spot.y}
		st["npcs"] = {}
		st["enemies"] = {}
		tabletop._miniatures.clear()
		for ch in tabletop.get_children():
			if String(ch.name).begins_with("Mini_"):
				ch.queue_free()
		tabletop._on_state_updated(st)
		for _i in 40:
			await process_frame
	var hour := int(_arg("hour", "-1"))
	if hour >= 0:
		var tm := get_root().get_node_or_null("TimeManager")
		if tm:
			tm.hour = hour
			tm.minute = 0
			tm.is_day = hour >= 6 and hour < 20
			tm.period_changed.emit(tm.is_day)
			tm.time_changed.emit(tm.day, tm.hour, tm.minute)
		for _i in 200:
			await process_frame
	if _arg("yaw", "") != "":
		tabletop._cam_yaw = float(_arg("yaw"))
	if _arg("pitch", "") != "":
		tabletop._cam_pitch = float(_arg("pitch"))
	for _i in absi(zoom):
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_UP if zoom < 0 else MOUSE_BUTTON_WHEEL_DOWN
		ev.pressed = true
		ev.position = Vector2(get_root().size) * 0.5
		Input.parse_input_event(ev)
		await process_frame
	for _i in 12:
		await process_frame

	var pitch_arg := _arg("pitch", "")
	if pitch_arg != "":
		tabletop._cam_pitch = float(pitch_arg)
		tabletop._update_camera()
	var cam_arg := _arg("cam", "")
	if cam_arg != "":
		var xz := cam_arg.split(",")
		tabletop._cam_target = Vector3(float(xz[0]), 0.0, float(xz[1]))
		tabletop._update_camera()
		for _i in 6:
			await process_frame
	var cam: Camera3D = tabletop.camera
	var info := "SHOT camera size=%.2f projection=%d" % [cam.size, cam.projection]
	for k in tabletop._miniatures:
		var mini: Node3D = tabletop._miniatures[k]
		var head := cam.unproject_position(mini.global_position + Vector3(0, CharacterModel.DEFAULT_HEIGHT, 0))
		var feet := cam.unproject_position(mini.global_position)
		info += " | mini %s height_px=%.0f" % [k, absf(feet.y - head.y)]
	print(info)
	await process_frame
	await process_frame
	print("SHOT render objects=%d draw_calls=%d triangles=%d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

	var img := get_root().get_texture().get_image()
	var err := img.save_png(out_path)
	print("SAVED %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
	quit(0 if err == OK else 1)
