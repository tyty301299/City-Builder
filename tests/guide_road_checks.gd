class_name GuideRoadChecks
extends RefCounted


func run(runner: Node) -> void:
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/guide-roads-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	game._action("create_campaign")
	game._action("story_continue")
	b.simulation_enabled = false
	var original: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	game.hud._mission_button.pressed.emit()
	runner.check(SaveStore.encode(b.snapshot(), b.structures) == original, "guided road preview leaves the entry roads and money untouched")
	game._action("cancel")
	runner.check(SaveStore.encode(b.snapshot(), b.structures) == original and b.mode == b.Mode.VIEW, "canceling guided road leaves the city unchanged")
	for step: int in range(2):
		game.hud._mission_button.pressed.emit()
		var cell: Vector3i = b.selected_cell
		game._action("confirm")
		runner.check(_exits(b, cell) == 5, "guided entry extension %d faces along the existing east-west street" % step)
		game._action("cancel")
	runner.check(b.gridmap.get_used_cells().size() == 5 and b.map.cash == 10050 and b.map.completed_objectives == ["c1_road"], "two guided roads charge once each and grant the road objective once")
	# A later road suggestion may attach to the side of an existing street.
	var before_branch: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	b.show_suggestion(0, Vector2i(0, 1))
	runner.check(SaveStore.encode(b.snapshot(), b.structures) == before_branch, "guided branch preview does not reshape the live junction")
	game._open_menu()
	runner.check(b.mode == b.Mode.VIEW and SaveStore.encode(b.snapshot(), b.structures) == before_branch, "menu cancels guided junction and leaves the original street intact")
	game._action("resume")
	b.simulation_enabled = false
	b.show_suggestion(0, Vector2i(0, 1))
	game._action("confirm")
	runner.check(_exits(b, Vector3i.ZERO) == 7 and _exits(b, Vector3i(0, 0, 1)) == 10, "guided branch joins both the new road and existing street with matching visual exits")
	var committed: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	game._action("confirm")
	runner.check(SaveStore.encode(b.snapshot(), b.structures) == committed, "repeated guided road confirmation cannot charge or reward twice")
	runner.check(b.save_city(true) == OK and b.load_city() and SaveStore.encode(b.snapshot(), b.structures) == committed, "guided road shapes and money survive save and reload")
	b.map.cash = 24
	var poor: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	b.show_suggestion(0, Vector2i(0, 2))
	game._action("confirm")
	runner.check(SaveStore.encode(b.snapshot(), b.structures) == poor, "unaffordable guided road cannot reshape neighbors or spend money")
	b.cancel_selection()
	b._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame


func _exits(b: Node3D, cell: Vector3i) -> int:
	var item: int = b.gridmap.get_cell_item(cell)
	if item < 0:
		return -1
	var shape: String = b.structures[item].resource_path.get_file().get_basename()
	if not CityBuildTools.ROAD_SHAPES.has(shape):
		return -1
	var mask: int = CityBuildTools.ROAD_SHAPES[shape]
	var basis: Basis = b.gridmap.get_basis_with_orthogonal_index(b.gridmap.get_cell_item_orientation(cell))
	var result: int = 0
	for i: int in range(4):
		if mask & (1 << i):
			var direction: Vector2i = CityBuildTools.DIRECTIONS[i]
			var world: Vector3 = basis * Vector3(direction.x, 0, direction.y)
			result |= 1 << CityBuildTools.DIRECTIONS.find(Vector2i(roundi(world.x), roundi(world.z)))
	return result
