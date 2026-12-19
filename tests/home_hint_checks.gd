extends RefCounted


func run(runner: Node) -> void:
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/home-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	game._action("create_sandbox")
	b.set_process(false)
	b.selected_cell = Vector3i(1, 0, -2)
	b.gridmap.set_cell_item(b.selected_cell, 7)
	b.has_selection = true
	b._rebuild_economy()
	b._update_selector()
	var hint: Label = b.feedback._home_hint
	runner.check(hint.visible and hint.text.contains("Thiếu đường") and hint.mouse_filter == Control.MOUSE_FILTER_IGNORE, "selected disconnected house explains the missing road without intercepting touches")
	b.gridmap.set_cell_item(Vector3i(1, 0, -1), 0)
	b._rebuild_economy()
	runner.check(b.home_hint().contains("Đặt trạm điện"), "connected home requests power first")
	b.gridmap.set_cell_item(Vector3i(3, 0, 2), 15)
	b._rebuild_economy()
	runner.check(b.home_hint().contains("Nối đường vào trạm điện"), "an existing offline station is preferred over buying another")
	b.gridmap.set_cell_item(Vector3i(0, 0, 1), 15)
	b._rebuild_economy()
	runner.check(b.home_hint().contains("Đặt trạm nước"), "powered city needs water")
	b.gridmap.set_cell_item(Vector3i(-1, 0, 1), 16)
	b._rebuild_economy()
	runner.check(b.home_hint().contains("Đang đón"), "connected and supplied home awaits the simulation tick")
	b._process(1.0)
	runner.check(b.map.population > 0 and not hint.visible, "home tip clears on arrival")
	b._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame
