extends SceneTree
# TEMPORARY debug script (removed before review).

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for variant in ["fresh", "after_probe"]:
		if variant == "after_probe":
			var p := ModelLibrary.instantiate_hero("voidwraith", 0.9)
			print("probe non-null: ", p != null)
			if p != null:
				p.free()
		var cm := CharacterModel.new()
		get_root().add_child(cm)
		print(variant, " setup: ", cm.setup("voidwraith"), " hero=", not CharacterModel.hero_path("voidwraith").is_empty())
		var ap := cm.get_animation_player()
		var fired := [false]
		ap.animation_finished.connect(func(c): fired[0] = true; print("  finished ", c, " playing=", ap.is_playing(), " cur=", ap.current_animation))
		cm.set_walking(true)
		cm.play(&"Interact")
		var a := ap.get_animation(&"Interact")
		print("  libs=", ap.get_animation_library_list(), " len=", a.length, " loop=", a.loop_mode, " cur=", ap.current_animation, " active=", ap.active, " cb=", ap.callback_mode_process)
		ap.advance(HumanoidAnimLibrary.INTERACT_LENGTH + 0.5)
		print("  after advance cur=", ap.current_animation, " playing=", ap.is_playing(), " fired=", fired[0])
		await process_frame
		await process_frame
		print("  after frames cur=", cm.current_clip(), " playing=", ap.is_playing(), " fired=", fired[0])
		cm.free()
	quit(0)
