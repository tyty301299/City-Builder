extends Node
## Render the two earned campaign outcomes at exactly the same camera framing.


func _ready() -> void:
	var directory: String = ProjectSettings.globalize_path("res://build/evidence/investment-qa")
	for route: String in ["compact", "expanded"]:
		var game := preload("res://scenes/main.tscn").instantiate()
		var b: Node3D = game.get_node("Builder")
		b.save_path = directory.path_join("render-fixture/" + route + "/city-v1.json")
		add_child(game)
		var state: DataMap = SaveStore.read_file(directory.path_join(route + "-city.json"), b.structures, "campaign")
		if state == null:
			push_error("FAIL: run game checks to generate the investment evidence cities first")
			get_tree().quit(2)
			return
		b._apply_map(state)
		b.set_process(false)
		Audio.enabled = false
		game._start()
		b.life.set_process(false)
		b.life.traffic.set_process(false)
		var framing: Array[Vector3i] = [Vector3i(-3, 0, -2), Vector3i(3, 0, 10)]
		game.view.frame_cells(framing, true)
		for frame: int in range(12):
			await get_tree().process_frame
		game.hud._toast.hide()
		RenderingServer.force_draw(false)
		var error: Error = get_viewport().get_texture().get_image().save_png(directory.path_join(route + ".png"))
		if error != OK:
			push_error("FAIL: cannot write investment screenshot")
			get_tree().quit(2)
			return
		b._dirty = false
		b._save_debounce.stop()
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("INVESTMENT NATIVE CHECKS: two earned campaign cities, identical camera framing")
	get_tree().quit()
