extends Node
## Instant construction, simulated time. No progression or currency overrides.
var route := InvestmentChecks.new()
var game: Node3D
var b: Node3D
var milestones: Array[Dictionary] = []
var errors: Array[String] = []


func _ready() -> void:
	route._runner = self
	route._directory = ProjectSettings.globalize_path("res://build/test-data/medals-%d" % Time.get_ticks_usec())
	game = await route._open("earned")
	game._action("create_campaign")
	b = game.builder
	route._road(game, Vector2i(-2, 0), Vector2i(2, 0))
	for point: Vector2i in InvestmentChecks.HOMES:
		route._place(game, "building-small-a", point)
	route._place(game, "service-power", Vector2i(-1, 1))
	route._place(game, "service-water", Vector2i(1, 1))
	route._place(game, "pavement-fountain", Vector2i(0, -1))
	route._place(game, "building-garage", Vector2i(-2, 1))
	for threshold in [50, 100]:
		await _wait(func() -> bool: return b.map.peak_population >= threshold)
		for point: Vector2i in InvestmentChecks.HOMES:
			route._upgrade(game, point)
	await _wait(func() -> bool: return b.map.completed_objectives.size() == 12)
	route._dismiss(game)
	_capture("campaign")
	route._road(game, Vector2i(-7, 0), Vector2i(7, 0))
	route._road(game, Vector2i.ZERO, Vector2i(0, 4))
	route._road(game, Vector2i(-4, 4), Vector2i(4, 4))
	for x in [-6, -4, -3]:
		await _buy("service-power", x, 1)
		await _buy("service-water", -x, 1)
	for x in [-5, 5, -1, 1]:
		await _buy("grass-trees", x, -2 if absi(x) == 5 else 2)
	for x in [-7, -6, -5, -4, -3, 3, 4]:
		await _buy("building-small-b", x, -1)
	await _medal(1)
	for x in [5, 6, 7]:
		await _buy("building-small-b", x, -1)
	for x in [-2, 2]:
		await _buy("building-small-b", x, 3)
	for x in [-3, -1, 1, 3]:
		await _buy("building-small-c", x, 3)
	await _medal(2)
	await _buy("grass-trees", 4, 2)
	await _buy("building-small-a", 4, 3)
	await _medal(3)
	if not route._transactions_valid or b.map.population != 800 or b.map.seen_stories.size() != CityScenario.CAMPAIGN.stories.size():
		errors.append("transactions or final progression")
	var victory := route._encoded(b)
	# A manual save here could mask a missing medal autosave.
	var saved := SaveStore.read_file(b.save_path, b.structures, "campaign")
	if saved == null or saved.city_medals != 3 or saved.cash != b.map.cash:
		errors.append("victory autosave missing")
	game.queue_free()
	await get_tree().process_frame
	game = await route._open("earned")
	game._action("open_campaign")
	b = game.builder
	if route._encoded(b) != victory or game._menu_open or game._story_open:
		errors.append("fresh scene did not restore exact victory")
	var expected: int = b.map.cash + b.economy.revenue(b.map.population) - b.economy.upkeep
	for i in 10:
		route._tick(game)
	if b.map.cash != expected or b.map.city_medals != 3:
		errors.append("reward replay or incorrect settlement")
	_capture("reopened_plus_10s")
	var report := {"milestones": milestones, "errors": errors, "human_playtest": false}
	var file := FileAccess.open("res://build/medal-run.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("MEDAL RUN ", JSON.stringify(report))
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if errors.is_empty() else 1)


func _buy(id: String, x: int, z: int) -> void:
	var price: int = b.structures[route._index(b, id)].price
	await _wait(func() -> bool: return b.map.cash >= price + 500)
	route._place(game, id, Vector2i(x, z))


func _medal(stage: int) -> void:
	await _wait(func() -> bool: return b.map.city_medals >= stage)
	if b.map.city_medals != stage:
		errors.append("medal %d" % stage)
	_capture("medal_%d" % stage)


func _wait(condition: Callable) -> void:
	if not await route._until(game, condition, 1200):
		errors.append("timeout at %d" % route._seconds)
		print("MEDAL TIMEOUT ", errors)
		get_tree().quit(1)


func _capture(label: String) -> void:
	milestones.append({"label": label, "seconds": route._seconds, "population": b.map.population,
		"objectives": b.map.completed_objectives.size(), "medals": b.map.city_medals,
		"cash": b.map.cash, "spent": route._spent, "capacity": b.economy.target_population,
		"green": b.economy.homes_with_park, "happiness": b.economy.happiness,
		"net": b.economy.revenue(b.map.population) - b.economy.upkeep})
	print(milestones.back())
