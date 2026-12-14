class_name GrowthChoiceChecks
extends RefCounted


func run(runner: Node) -> void:
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/growth-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	b.set_process(false)
	b.life.set_process(false)
	b.life.traffic.set_process(false)
	# InvestmentChecks generated this earned checkpoint earlier in the same run.
	var comparison: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://build/evidence/investment-qa/comparison.json"))
	var base: DataMap = SaveStore.decode(comparison.shared_checkpoint, b.structures)
	runner.check(base != null, "growth guidance uses the earned campaign checkpoint")
	_restore(game, base)
	var before: Dictionary = _state(b)
	var options: Array[Dictionary] = CityGrowthChoices.options(b.snapshot(), b.economy, b.structures)
	var upgrade: Dictionary = _option(options, "upgrade")
	var build: Dictionary = _option(options, "build")
	var land: Dictionary = _option(options, "land")
	runner.check(options.size() == 3 and _state(b) == before and not b._dirty, "computing three growth options changes no map, money, progress or save state")
	runner.check(upgrade.cost == 170 and upgrade.added_capacity == 16 and upgrade.added_upkeep == 1 and upgrade.target_id == "building-small-b", "growth upgrade uses the real incremental price, capacity and operating cost")
	runner.check(build.cost == 350 and build.added_capacity == 32 and b.gridmap.get_cell_item(Vector3i(build.cell.x, 0, build.cell.y)) == -1, "growth build proposes an unlocked house on an owned vacant site")
	runner.check(land.cost == 1200 and land.added_cells == 320 and land.old_size == 16 and land.new_size == 24, "growth land option shows the real next ring without claiming added population")
	game._action("mission")
	var panel: CityGrowthPanel = game.hud._growth_panel
	runner.check(panel.visible and b.mode == b.Mode.VIEW and not game.hud._mission_button.visible and not game.hud._dock_panel.visible, "housing objective opens one choice card while leaving the map and city stats visible")
	runner.check(panel.buttons.upgrade.text.contains("$170") and panel.buttons.build.text.contains("$350") and panel.buttons.land.text.contains("Đất trống"), "choice copy distinguishes upgrade, new footprint and empty purchased land")
	var button_id: int = panel.buttons.upgrade.get_instance_id()
	game._refresh()
	game._refresh()
	runner.check(panel.visible and panel.buttons.upgrade.get_instance_id() == button_id and _state(b) == before, "economy refresh preserves the choice buttons and never reserves a payment")
	for kind: String in ["upgrade", "build", "land"]:
		game._action("mission")
		panel.buttons[kind].pressed.emit()
		var expected_mode: int = b.Mode.UPGRADE if kind == "upgrade" else (b.Mode.BUILD if kind == "build" else b.Mode.EXPAND)
		runner.check(not panel.visible and b.mode == expected_mode and _state(b) == before and not b._dirty, "%s option opens the ordinary uncharged preview" % kind)
		game._action("cancel")
		runner.check(b.mode == b.Mode.VIEW and _state(b) == before, "canceling %s choice keeps the original city" % kind)
	await _layout(runner, game)
	game._action("mission")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	panel._unhandled_key_input(escape)
	runner.check(not panel.visible and _state(b) == before, "Escape closes growth comparison without editing or paying")
	for interruption: String in ["menu", "background", "back", "scenic", "catalog", "services", "project", "confirmation"]:
		_restore(game, base)
		before = _state(b)
		game._action("mission")
		match interruption:
			"menu": game._open_menu()
			"background": game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			"back": game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			"scenic": game.hud.set_scenic(true)
			"catalog": game.hud.open_category(1)
			"services": game._action("services")
			"project": game._action("neighborhood")
			"confirmation": game.hud.confirm_action("create_campaign", "Fixture")
		runner.check(not panel.visible, "growth card closes on %s" % interruption)
		game._action("growth_build")
		runner.check(b.mode == b.Mode.VIEW and _state(b) == before, "late growth action after %s cannot place, spend or enter a hidden edit" % interruption)
		if interruption == "back":
			runner.check(not game._menu_open and b.simulation_enabled, "Android Back dismisses growth choices before opening the menu")
	_restore(game, base)
	game._action("mission")
	upgrade = _option(panel.choices, "upgrade")
	b.gridmap.set_cell_item(Vector3i(upgrade.cell.x, 0, upgrade.cell.y), 9)
	b._rebuild_economy()
	before = _state(b)
	game._action("growth_upgrade")
	runner.check(panel.visible and b.mode == b.Mode.VIEW and _state(b) == before, "a changed captured house refreshes options instead of silently retargeting the old choice")
	_restore(game, base)
	b.map.cash = 169
	game._action("mission")
	game._action("growth_upgrade")
	runner.check(b.mode == b.Mode.UPGRADE and game.hud._confirm.disabled and b.map.cash == 169, "insufficient funds still allow comparison but cannot purchase the upgrade preview")
	game._action("confirm")
	runner.check(b.map.cash == 169 and b.gridmap.get_cell_item(b.selected_cell) == 7, "growth preview reuses the builder's payment guard")
	b.map.cash = 170
	b.changed.emit()
	game._action("confirm")
	runner.check(b.map.cash == 0 and b.gridmap.get_cell_item(b.selected_cell) == 8 and b.mode == b.Mode.VIEW, "growth upgrade charges the current incremental price exactly once")
	game._action("growth_upgrade")
	game._action("confirm")
	runner.check(b.map.cash == 0 and b.gridmap.get_cell_item(b.selected_cell) == 8, "double confirmation and a stale choice cannot purchase another upgrade")
	_restore(game, base)
	var reversed: Array[Structure] = b.structures.duplicate()
	reversed.reverse()
	var decoded: DataMap = SaveStore.decode(SaveStore.encode(base, b.structures), reversed)
	var economy := CityEconomy.new()
	economy.rebuild(decoded, reversed)
	var reordered: Dictionary = _option(CityGrowthChoices.options(decoded, economy, reversed), "upgrade")
	runner.check(reordered.cost == 170 and reordered.cell == upgrade.cell and reordered.target_id == "building-small-b", "growth alternatives use stable resource IDs and deterministic sites after catalog reordering")
	var locked: DataMap = base.duplicate(true)
	locked.peak_population = 49
	locked.population = 49
	economy.rebuild(locked, b.structures)
	var locked_options: Array[Dictionary] = CityGrowthChoices.options(locked, economy, b.structures)
	runner.check(_option(locked_options, "upgrade").is_empty() and _option(locked_options, "land").is_empty(), "growth comparison does not advertise population-locked upgrades or land")
	var shortage: DataMap = base.duplicate(true)
	shortage.structures = shortage.structures.filter(func(cell: DataStructure) -> bool: return b.structures[cell.structure].kind != CityEconomy.POWER)
	economy.rebuild(shortage, b.structures)
	runner.check(CityGrowthChoices.options(shortage, economy, b.structures).is_empty(), "a current service deficit does not open housing investment choices")
	_restore(game, shortage)
	game._action("mission")
	runner.check(not panel.visible and b.mode == b.Mode.BUILD and b.structures[b.index].kind == CityEconomy.POWER, "housing objective first previews missing power instead of increasing the service deficit")
	game._action("cancel")
	var creative: DataMap = base.duplicate(true)
	creative.play_mode = "sandbox"
	creative.plot_tier = 2
	economy.rebuild(creative, b.structures)
	runner.check(CityGrowthChoices.options(creative, economy, b.structures).is_empty(), "Sandbox retains its existing free-building flow")
	var complete: DataMap = base.duplicate(true)
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		if not complete.completed_objectives.has(str(objective.id)):
			complete.completed_objectives.append(str(objective.id))
	economy.rebuild(complete, b.structures)
	runner.check(CityGrowthChoices.options(complete, economy, b.structures).is_empty(), "completed campaign never forces a new investment objective")
	_restore(game, base)
	game._action("mission")
	runner.check(b.save_city(true) == OK and not SaveStore.encode(SaveStore.read_file(b.save_path, b.structures), b.structures).has("growth_choices"), "investment comparison is transient and adds no save fields")
	b._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame


func _restore(game: Node3D, base: DataMap) -> void:
	game.hud.cancel_confirmation()
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game.builder._apply_map(base.duplicate(true))
	game.hud.set_scenic(false)
	game.hud.close_catalog()
	game.hud.set_project_visible(false)
	game.hud.set_service_layer("")
	game._start()


func _option(options: Array[Dictionary], kind: String) -> Dictionary:
	for option: Dictionary in options:
		if option.kind == kind:
			return option
	return {}


func _state(builder: Node3D) -> Dictionary:
	var state: Dictionary = SaveStore.encode(builder.snapshot(), builder.structures)
	state.cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x if a.x != b.x else a.z < b.z)
	return state


func _layout(runner: Node, game: Node3D) -> void:
	var tree: SceneTree = runner.get_tree()
	var previous_size: Vector2i = tree.root.size
	for size: Vector2i in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1280, 720)]:
		tree.root.size = size
		game._action("mission")
		await tree.process_frame
		await tree.process_frame
		var panel: CityGrowthPanel = game.hud._growth_panel
		var bounds: Rect2 = panel.get_global_rect()
		runner.check(game.hud.get_viewport().get_visible_rect().encloses(bounds) and panel.buttons.values().all(func(button: Button) -> bool: return not button.visible or bounds.encloses(button.get_global_rect())), "growth choices and three actions fit landscape viewport %s" % size)
		game._action("growth_close")
	tree.root.size = previous_size
	await tree.process_frame
