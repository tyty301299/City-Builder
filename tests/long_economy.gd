extends Node
## Extend InvestmentChecks' two earned campaigns to two simulated hours per route.

const START := 900
const END := 7200
const WATER := Vector2i(1, 1)
var investment := InvestmentChecks.new()
var failures: Array[String] = []
var passed := 0


func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failures.append(message)
		push_error(message)


func _ready() -> void:
	await investment.run(self)
	var results: Array[Dictionary] = []
	for route in ["compact", "expanded"]:
		for policy in ["keep", "repair", "neglect"]:
			results.append(await _extend(route, policy))
	var directory := "res://build/evidence/long-economy"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var file := FileAccess.open(directory.path_join("results.json"), FileAccess.WRITE)
	if file == null:
		check(false, "cannot write economy report")
	else:
		file.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"),
			"simulated_seconds_per_route": END, "human_playtest": false, "results": results,
			"failures": failures}, "\t") + "\n")
		file.close()
	print("LONG ECONOMY: %d passed, %d failed" % [passed, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _extend(route: String, policy: String) -> Dictionary:
	var slot := route + "-" + policy
	var game := await investment._open(slot)
	var b: Node3D = game.builder
	var source := investment._directory.path_join(route).path_join("city-v1.json")
	var original := SaveStore.read_file(source, b.structures, "campaign")
	check(original != null and SaveStore.write(b.save_path, original, b.structures) == OK, slot + " copies earned route")
	game._action("open_campaign")
	check(SaveStore.encode(b.snapshot(), b.structures) == SaveStore.encode(original, b.structures), slot + " opens exact checkpoint")
	var start_cash: int = b.map.cash
	var income := 0
	var upkeep := 0
	var waived := 0
	var min_pop: int = b.map.population
	var min_cash := start_cash
	var broke_at := -1
	var recovered_at := -1
	var hourly_cash := 0
	investment._spent = 0
	investment._refunds = 0
	investment._transactions_valid = true
	if policy != "keep":
		var before := investment._encoded(b)
		var water: int = investment._index(b, "service-water")
		b.set_mode(b.Mode.DEMOLISH)
		b.selected_cell = Vector3i(WATER.x, 0, WATER.y)
		b.has_selection = true
		game._action("confirm")
		investment._record(b, before, -BuildRules.refund(b.structures[water].price))
		game._action("cancel")
		check(b.economy.water == 0, slot + " removes water")
	for second in range(START + 1, END + 1):
		if policy == "repair" and second == START + 61:
			investment._place(game, "service-water", WATER)
		var before_cash: int = b.map.cash
		var settled: bool = b.economy.step(b.map)
		b._advance_progress(settled)
		if settled:
			var revenue: int = b.economy.revenue(b.map.population)
			income += revenue
			upkeep += b.economy.upkeep
			waived += maxi(0, b.economy.upkeep - before_cash - revenue + b.economy.recovery_reserve(b.map))
		min_cash = mini(min_cash, b.map.cash)
		min_pop = mini(min_pop, b.map.population)
		if b.map.cash == 0 and broke_at == -1:
			broke_at = second
		if policy == "repair" and second > START + 60 and b.map.population >= original.population and recovered_at == -1:
			recovered_at = second
		if second == 3600:
			hourly_cash = b.map.cash
	var net: int = b.economy.revenue(b.map.population) - b.economy.operating_cost(b.map)
	check(investment._transactions_valid and b.map.cash == start_cash + investment._refunds - investment._spent + income - upkeep + waived, slot + " reconciles ledger with no repeated reward")
	if policy == "neglect":
		var price: int = b.structures[investment._index(b, "service-water")].price
		check(b.map.population == 0 and net == 0 and b.map.cash == price, slot + " limits operating charges to leave only the missing station price")
		check(broke_at == -1 and waived > 0, slot + " avoids bankruptcy without crediting cash")
	else:
		check(broke_at == -1 and b.map.population == 200 and net > 0 and (policy == "keep" or recovered_at > 0), slot + " sustains or recovers")
	var final := investment._encoded(b)
	var result := {"route": route, "policy": policy, "cash_900": start_cash, "cash_3600": hourly_cash, "cash_7200": b.map.cash,
		"min_cash_after_900": min_cash, "min_population": min_pop, "population": b.map.population, "zero_at": broke_at,
		"recovered_at": recovered_at, "income": income, "upkeep": upkeep, "unpaid_upkeep": waived,
		"refunds": investment._refunds, "spent": investment._spent, "net_per_cycle": net,
		"water": b.economy.water, "power": b.economy.power, "housing": b.economy.housing_capacity,
		"happiness": b.economy.happiness, "park_homes": b.economy.homes_with_park, "homes": b.economy.connected_houses,
		"commercial": b.economy.commercial_revenue(b.map.population), "commercial_capacity": b.economy.commercial_income}
	check(b.save_city(true) == OK, slot + " saves")
	game.queue_free()
	await get_tree().process_frame
	game = await investment._open(slot)
	game._action("open_campaign")
	game.builder._advance_progress(false)
	check(investment._encoded(game.builder) == final and not game._story_open, slot + " reload preserves progress without duplicate reward")
	if policy == "neglect":
		b = game.builder
		investment._place(game, "service-water", WATER)
		check(b.map.cash == 0 and b.economy.recovery_reserve(b.map) == 0 and investment._transactions_valid, slot + " spends the reserve on real construction")
		for i in 120:
			b.economy.step(b.map)
		check(b.map.population == 200 and b.map.cash > 0, slot + " recovers residents and operating cash after rebuilding")
	game.queue_free()
	await get_tree().process_frame
	return result
