class_name WorldTimeChecks
extends RefCounted
## The world around the city: time of day, weather, street lamps, the re-themed
## countryside and starters. All of it is visual: none of it touches the map or money.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	_clock()
	_countryside()
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/world-time-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await tree.process_frame
	var daylight := game.get_node_or_null("Daylight") as CityDaylight
	_check.call(daylight != null and daylight.get_parent() == game, "CityGame adds the daylight as $Daylight, a child of Main")
	if daylight == null:
		game.queue_free()
		return
	_contract(daylight)
	await _menu_clock(game, daylight, tree)
	game._action("create_campaign")
	await tree.process_frame
	if game._story_open:
		game._action("story_continue")
	b.simulation_enabled = false
	await tree.process_frame
	_light(game, daylight)
	await _lamps(game, daylight, tree)
	_weather(game, daylight)
	_ambient(game, daylight)
	_starters(game)
	_no_gameplay(game, daylight)
	daylight.set_weather("clear", true)
	daylight.set_hour(CityDaylight.DEFAULT_HOUR)
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame
	_check.call(is_zero_approx(float(RenderingServer.global_shader_parameter_get("city_night")) if RenderingServer.global_shader_parameter_get("city_night") != null else 0.0), "leaving the game puts the shared night glow back to day")


## The clock maths on its own: night curve, day length and the sun's path.
func _clock() -> void:
	_check.call(ProjectSettings.has_setting("shader_globals/city_night"), "project declares the shared city_night shader global")
	_check.call(is_zero_approx(CityDaylight.night_at(12.0)) and is_zero_approx(CityDaylight.night_at(15.5)) and is_equal_approx(CityDaylight.night_at(0.0), 1.0) and is_equal_approx(CityDaylight.night_at(23.0), 1.0) and is_equal_approx(CityDaylight.night_at(3.0), 1.0), "night is 0 through the day and 1 through the night")
	var dusk: float = CityDaylight.night_at(19.5)
	var dawn: float = CityDaylight.night_at(5.8)
	_check.call(dusk > 0.1 and dusk < 0.9 and dawn > 0.1 and dawn < 0.9 and CityDaylight.night_at(19.0) < CityDaylight.night_at(20.0), "dusk and dawn ease the night in and out")
	var night_hours: float = 24.0 - CityDaylight.NIGHT_FROM + CityDaylight.NIGHT_TO
	var day_seconds: float = (24.0 - night_hours) * CityDaylight.DAY_SECONDS_PER_HOUR
	var night_seconds: float = night_hours * CityDaylight.NIGHT_SECONDS_PER_HOUR
	_check.call(absf(day_seconds + night_seconds - 480.0) < 30.0 and absf(night_seconds - 90.0) < 15.0, "a full day lasts about eight minutes and the night about one and a half")
	var noon: Vector3 = CityDaylight._sun_direction(12.9)
	var golden: Vector3 = CityDaylight._sun_direction(18.2)
	var morning: Vector3 = CityDaylight._sun_direction(7.5)
	_check.call(noon.y > golden.y and golden.y > 0.1 and morning.y > 0.1 and Vector2(morning.x, morning.z).angle_to(Vector2(golden.x, golden.z)) > 1.5, "the sun arcs across the sky: high at noon, low in the morning and evening, rising and setting on opposite sides")
	_check.call(CityDaylight._sun_height(12.9) > 0.0 and CityDaylight._sun_height(2.0) < 0.0, "the sun is below the horizon at night")
	var keyed: Array = CityDaylight._sample(CityDaylight.DEFAULT_HOUR)
	_check.call((keyed[1] as Color).is_equal_approx(Color(1.0, 0.84, 0.64)) and is_equal_approx(float(keyed[2]), 1.6), "the default afternoon keeps the game's familiar sunlight")
	var warm: Color = CityDaylight._sample(18.2)[1]
	var white: Color = CityDaylight._sample(12.5)[1]
	_check.call(warm.b < white.b - 0.3 and warm.r >= 0.99, "noon light is near white and golden hour is warm")


func _contract(daylight: CityDaylight) -> void:
	_check.call(typeof(daylight.hour) == TYPE_FLOAT and typeof(daylight.auto_cycle) == TYPE_BOOL and typeof(daylight.weather) == TYPE_STRING, "daylight exposes hour, auto_cycle and weather")
	_check.call(daylight.has_method("set_hour") and daylight.has_method("night_amount") and daylight.has_method("set_weather") and daylight.has_signal("hour_changed"), "daylight exposes set_hour, night_amount, set_weather and hour_changed")
	_check.call(is_equal_approx(daylight.hour, CityDaylight.DEFAULT_HOUR) and daylight.auto_cycle and daylight.weather == "clear", "a new game opens on a clear afternoon with the day cycle on")
	var heard: Array[float] = []
	var listener := func(value: float) -> void: heard.append(value)
	daylight.hour_changed.connect(listener)
	daylight.set_hour(25.5)
	daylight.hour_changed.disconnect(listener)
	_check.call(is_equal_approx(daylight.hour, 1.5) and heard.size() >= 1 and is_equal_approx(heard[-1], 1.5), "set_hour wraps past midnight and announces the new hour")
	daylight.set_hour(23.0)
	var global_night: Variant = RenderingServer.global_shader_parameter_get("city_night")
	_check.call(is_equal_approx(daylight.night_amount(), 1.0) and is_equal_approx(daylight.sent_night, 1.0) and (global_night == null or is_equal_approx(float(global_night), 1.0)), "city_night follows the hour: full night at 23:00")
	daylight.set_hour(13.0)
	global_night = RenderingServer.global_shader_parameter_get("city_night")
	_check.call(is_zero_approx(daylight.night_amount()) and is_zero_approx(daylight.sent_night) and (global_night == null or is_zero_approx(float(global_night))), "city_night follows the hour: day at 13:00")
	daylight.set_hour(19.6)
	_check.call(daylight.sent_night > 0.05 and daylight.sent_night < 0.95, "city_night is part-way at dusk")
	daylight.set_hour(CityDaylight.DEFAULT_HOUR)


## The clock stands still in the menu and runs while the city is played.
func _menu_clock(game: Node3D, daylight: CityDaylight, tree: SceneTree) -> void:
	var before: float = daylight.hour
	for frame: int in range(5):
		await tree.process_frame
	daylight._process(5.0)
	_check.call(is_equal_approx(daylight.hour, before), "the day does not pass while the menu is open")
	game._action("create_sandbox")
	await tree.process_frame
	if game._story_open:
		game._action("story_continue")
	game.get_node("Builder").simulation_enabled = false
	daylight.set_hour(12.0)
	daylight._process(CityDaylight.DAY_SECONDS_PER_HOUR)
	var day_step: float = daylight.hour - 12.0
	daylight.set_hour(23.0)
	daylight._process(CityDaylight.NIGHT_SECONDS_PER_HOUR)
	var night_step: float = CityDaylight._hour_gap(daylight.hour, 23.0)
	_check.call(absf(day_step - 1.0) < 0.01 and absf(night_step - 1.0) < 0.01, "while playing the day advances by itself, faster through the night")
	daylight.auto_cycle = false
	daylight.set_hour(12.0)
	daylight._process(30.0)
	_check.call(is_equal_approx(daylight.hour, 12.0), "with the day cycle off the hour holds still")
	daylight.auto_cycle = true
	daylight.set_hour(CityDaylight.DEFAULT_HOUR)


func _light(game: Node3D, daylight: CityDaylight) -> void:
	var sun: DirectionalLight3D = game.get_node("Sun")
	var environment: Environment = (game.get_node("View/Camera") as Camera3D).environment
	daylight.set_hour(12.9)
	var noon_height: float = (sun.global_transform.basis.z).y
	var noon_energy: float = sun.light_energy
	var noon_fog: float = environment.fog_light_color.get_luminance()
	var noon_ambient: Color = environment.ambient_light_color
	daylight.set_hour(18.2)
	var golden_height: float = (sun.global_transform.basis.z).y
	var golden_color: Color = sun.light_color
	daylight.set_hour(23.0)
	var night_energy: float = sun.light_energy
	var moon: Color = sun.light_color
	var night_fog: float = environment.fog_light_color.get_luminance()
	var night_ambient: Color = environment.ambient_light_color
	_check.call(noon_height > golden_height and golden_height > 0.05, "the sun is high at noon and low at golden hour")
	_check.call(golden_color.b < 0.6 and golden_color.r > 0.9, "golden hour sunlight is warm")
	_check.call(night_energy < noon_energy * 0.4 and moon.b > moon.r and (sun.global_transform.basis.z).y > 0.3, "at night a dim, blue moon lights the land from above")
	_check.call(night_fog < noon_fog * 0.5 and night_ambient.b > night_ambient.r and noon_ambient != night_ambient, "fog and ambient light follow the hour: dark and blue at night")
	var sky := environment.sky.sky_material as ProceduralSkyMaterial
	var other_sky: Sky = preload("res://scenes/main-environment.tres").sky
	_check.call(sky.sky_top_color.get_luminance() < 0.1 and sky != other_sky.sky_material, "the night sky is dark, and only this game's own sky copy changes")
	daylight.set_hour(CityDaylight.DEFAULT_HOUR)


## Lamps stand only on road cells, glow only after dark and are rebuilt only when
## the roads change.
func _lamps(game: Node3D, daylight: CityDaylight, tree: SceneTree) -> void:
	var b: Node3D = game.get_node("Builder")
	var lamps: CityStreetLamps = daylight.lamps
	for cell: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(0, -1), Vector2i(0, -2)]:
		b.gridmap.set_cell_item(Vector3i(cell.x, 0, cell.y), 0)
	b.structures_view.sync()
	b.changed.emit()
	await tree.process_frame
	await tree.process_frame
	var roads: Array[Vector2i] = b.structures_view.road_cells()
	var on_roads: bool = not lamps.lamp_cells.is_empty()
	for cell: Vector2i in lamps.lamp_cells:
		on_roads = on_roads and roads.has(cell)
	var posts: MultiMesh = (lamps.get_node("Posts") as MultiMeshInstance3D).multimesh
	var placed: bool = posts.instance_count == lamps.lamp_cells.size() and lamps.post_transforms.size() == lamps.lamp_cells.size()
	for i: int in range(lamps.post_transforms.size()):
		var foot: Vector3 = lamps.post_transforms[i].origin
		var cell: Vector2i = lamps.lamp_cells[i]
		placed = placed and absf(foot.x - cell.x) <= 0.5 and absf(foot.z - cell.y) <= 0.5
		var corners: PackedFloat32Array = b.structures_view.corners(cell)
		placed = placed and foot.y >= minf(minf(corners[0], corners[1]), minf(corners[2], corners[3])) - 0.01 and foot.y <= maxf(maxf(corners[0], corners[1]), maxf(corners[2], corners[3])) + 0.06
	_check.call(on_roads and placed, "street lamps stand only on road cells, at the road's drawn height")
	var rebuilt: int = lamps.rebuild_count
	daylight.set_hour(22.0)
	daylight.set_hour(9.0)
	b.gridmap.set_cell_item(Vector3i(-1, 0, 1), 7)
	b.structures_view.sync()
	b.changed.emit()
	for frame: int in range(3):
		await tree.process_frame
	_check.call(lamps.rebuild_count == rebuilt, "the clock and a new building never rebuild the lamps")
	b.gridmap.set_cell_item(Vector3i(-2, 0, 0), 0)
	b.gridmap.set_cell_item(Vector3i(-3, 0, 0), 0)
	b.structures_view.sync()
	b.changed.emit()
	await tree.process_frame
	await tree.process_frame
	_check.call(lamps.rebuild_count == rebuilt + 1 and lamps.lamp_cells.has(Vector2i(-2, 0)), "a new road gets its lamps in one rebuild")
	daylight.set_hour(13.0)
	var halos: Node3D = lamps.get_node("Halos")
	var pools: Node3D = lamps.get_node("Pools")
	var day_hidden: bool = not halos.visible and not pools.visible
	daylight.set_hour(22.0)
	_check.call(day_hidden and halos.visible and pools.visible and (lamps.get_node("Posts") as Node3D).visible, "lamp glow and light pools show only after dark; posts stand all day")
	_check.call(lamps.heads.size() >= lamps.lamp_cells.size() and (halos as MultiMeshInstance3D).multimesh.instance_count == lamps.heads.size(), "every lamp head has one glow")
	for cell: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(0, -1), Vector2i(0, -2), Vector2i(-1, 1), Vector2i(-2, 0), Vector2i(-3, 0)]:
		b.gridmap.set_cell_item(Vector3i(cell.x, 0, cell.y), GridMap.INVALID_CELL_ITEM)
	b.structures_view.sync()
	daylight.set_hour(CityDaylight.DEFAULT_HOUR)


func _weather(game: Node3D, daylight: CityDaylight) -> void:
	var b: Node3D = game.get_node("Builder")
	var rain: Node3D = daylight.get_node("Rain")
	_check.call(not rain.visible and is_zero_approx(daylight.wetness), "clear weather: no rain and dry ground")
	daylight.set_weather("rain", true)
	var scenery: CityScenery = game.get_node("Scenery")
	var wet: bool = true
	for material: ShaderMaterial in scenery.ground_materials():
		wet = wet and is_equal_approx(float(material.get_shader_parameter("wetness")), 1.0)
	var lake: float = float(b.terrain.lake_material.get_shader_parameter("rain"))
	var river: float = float((CityScenery._world().water_material as ShaderMaterial).get_shader_parameter("rain"))
	_check.call(daylight.weather == "rain" and rain.visible and wet and is_equal_approx(lake, 1.0) and is_equal_approx(river, 1.0), "rain falls around the camera, wets the ground and ripples the lake and river")
	var environment: Environment = (game.get_node("View/Camera") as Camera3D).environment
	var sun: DirectionalLight3D = game.get_node("Sun")
	var rain_energy: float = sun.light_energy
	var rain_saturation: float = environment.adjustment_saturation
	daylight.set_weather("bogus", true)
	_check.call(daylight.weather == "rain", "an unknown weather name is ignored")
	daylight.set_weather("clear", true)
	_check.call(sun.light_energy > rain_energy * 1.5 and environment.adjustment_saturation > rain_saturation and not rain.visible, "clearing skies brighten the sun and stop the rain")
	daylight.set_weather("cloudy")
	_check.call(daylight.weather == "cloudy" and daylight.cloud_amount < 0.1, "a chosen weather eases in rather than snapping")
	for step: int in range(12):
		daylight._process(1.0)
	_check.call(is_equal_approx(daylight.cloud_amount, 0.6), "cloudy skies settle within a few seconds")
	daylight.set_weather("rain", true)
	daylight.set_weather("clear")
	for step: int in range(8):
		daylight._process(1.0)
	_check.call(daylight.wetness > 0.3 and is_zero_approx(daylight.rain_amount), "the ground stays wet for a while after the rain")
	b.feedback.reduced_motion = true
	daylight.set_weather("rain", true)
	daylight._process(0.01)
	_check.call(not rain.visible and daylight.wetness > 0.9, "reduced motion keeps the rain look without falling streaks")
	b.feedback.reduced_motion = false
	daylight._process(0.01)
	# The sky changes weather by itself: mostly clear, rain rare and short.
	daylight.set_weather("clear", true)
	var seconds: Dictionary = {"clear": 0.0, "cloudy": 0.0, "rain": 0.0}
	var longest_rain: float = 0.0
	var spell: float = 0.0
	for step: int in range(3600):
		daylight._auto_weather(2.0)
		seconds[daylight.weather] += 2.0
		spell = spell + 2.0 if daylight.weather == "rain" else 0.0
		longest_rain = maxf(longest_rain, spell)
	var total: float = 7200.0
	_check.call(float(seconds.clear) / total > 0.5 and float(seconds.rain) / total < 0.15 and float(seconds.rain) > 0.0 and longest_rain <= 62.0, "automatic weather is mostly clear, with rare short showers")
	daylight.set_weather("clear", true)


func _ambient(game: Node3D, daylight: CityDaylight) -> void:
	var ambient: CityAmbient = game.get_node("Builder").life.ambient
	var visible_clouds := func() -> int:
		return ambient._clouds.filter(func(cloud: Decal) -> bool: return cloud.visible).size()
	daylight.set_hour(14.0)
	daylight.set_weather("clear", true)
	var clear: int = visible_clouds.call()
	daylight.set_weather("cloudy", true)
	var cloudy: int = visible_clouds.call()
	daylight.set_weather("rain", true)
	var rainy: int = visible_clouds.call()
	_check.call(clear > 0 and cloudy > clear and rainy == 0 and not ambient._birds.visible, "cloud shadows follow the weather and birds shelter from the rain")
	daylight.set_weather("clear", true)
	daylight.set_hour(23.0)
	_check.call(not ambient._birds.visible and visible_clouds.call() == 0 and ambient._fireflies.visible, "at night the birds roost, cloud shadows go and fireflies come out")
	daylight.set_hour(14.0)
	_check.call(ambient._birds.visible and not ambient._fireflies.visible, "birds fly again by day")


func _starters(game: Node3D) -> void:
	var b: Node3D = game.get_node("Builder")
	var scenery: CityScenery = game.get_node("Scenery")
	var kinds: Array[String] = []
	for starter: Dictionary in CityScenery.STARTERS:
		kinds.append(str(starter.kind))
	var old: bool = false
	for name: String in ["banyan", "tea_stall", "milestone", "bamboo", "bang", "haystack"]:
		old = old or kinds.has(name)
	_check.call(not old and kinds.has("gum") and kinds.has("welcome_sign") and kinds.has("bus_stop") and kinds.has("letterbox") and kinds.has("flowers"), "the entrance starters are a gum tree, a welcome sign, a bus stop, a letterbox and flowers")
	var sign: Node3D = scenery.get_node("Starter_welcome_sign")
	var text := sign.get_node_or_null("Text") as Label3D
	_check.call(sign.visible and text != null and text.text == "Chào mừng", "the welcome sign greets in Vietnamese on a fresh campaign")
	b.gridmap.set_cell_item(Vector3i(-2, 0, 1), 7)
	scenery.refresh_starters()
	var hidden: bool = not sign.visible
	b.gridmap.set_cell_item(Vector3i(-2, 0, 1), GridMap.INVALID_CELL_ITEM)
	scenery.refresh_starters()
	_check.call(hidden and sign.visible, "the welcome sign steps aside when its cell is built and returns when cleared")


func _countryside() -> void:
	var world: Dictionary = CityScenery._world()
	var counts: Dictionary = world.counts
	var old: bool = false
	for kind: String in ["palm", "bamboo", "bang", "farmer", "house0", "house5", "round"]:
		old = old or counts.has(kind)
	_check.call(not old, "the countryside has no rice-village props left (palms, bamboo, nón lá farmers, tube houses)")
	var farmland: bool = true
	for kind: String in ["sheep", "cow", "barn", "silo", "fence", "hedge", "cottage", "shop", "turbine", "rotor", "windpump", "pine", "gum", "oak", "bales"]:
		farmland = farmland and int(counts.get(kind, 0)) > 0
	_check.call(farmland, "farms, paddocks with sheep and cattle, a country town, hedgerows, forests and wind turbines fill the countryside")
	var singles: Array[String] = []
	for single: Dictionary in world.singles:
		singles.append(str(single.name))
	_check.call(singles.has("Bridge") and singles.has("Church"), "the river has a road bridge and the town a church with a spire")
	var shadow: int = world.batches.filter(func(batch: Dictionary) -> bool: return batch.shadow).size()
	_check.call(world.batches.size() <= 64 and shadow <= 16, "scenery stays within 64 batches and 16 shadow casters")
	var image: Image = CityScenery.mask_image()
	var texel := func(x: float, z: float) -> Color:
		return image.get_pixel(int((x + CityScenery.MASK_EXTENT) / (CityScenery.MASK_EXTENT * 2.0) * CityScenery.MASK_SIZE), int((z + CityScenery.MASK_EXTENT) / (CityScenery.MASK_EXTENT * 2.0) * CityScenery.MASK_SIZE))
	var entrance: Color = texel.call(-12.0, 0.0)
	var west: Color = texel.call(-30.0, 0.0)
	var east: Color = texel.call(18.0, 0.0)
	_check.call(entrance.r > 0.9 and west.r > 0.9 and east.r > 0.9 and absf(entrance.g - 0.5) < 0.15, "the highway runs in along the entrance road's line (z = 0) from both sides")
	_check.call(texel.call(-40.0, -45.0).b > 0.9 and texel.call(-7.0, -27.0).b < 0.1, "crop fields fill the farmland, while paddocks stay grass")
	var material: ShaderMaterial = world.material
	_check.call(material.shader.code.contains("global uniform float city_night") and (world.spin_material as ShaderMaterial).get_shader_parameter("spin") != null, "village windows and lamps glow with city_night; rotors turn in the scenery shader")


## The day, the weather and the lamps never touch the map, the money or the saves.
func _no_gameplay(game: Node3D, daylight: CityDaylight) -> void:
	var b: Node3D = game.get_node("Builder")
	b._dirty = false
	b._save_debounce.stop()
	var before: DataMap = b.snapshot()
	var cash: int = b.map.cash
	var population: int = b.map.population
	var target: int = b.economy.target_population
	var cells: int = b.gridmap.get_used_cells().size()
	var hour: float = daylight.hour
	for step: int in range(150):
		daylight._process(2.0)
		if step % 30 == 0:
			daylight.set_weather(["rain", "cloudy", "clear"][step / 30 % 3])
	var after: DataMap = b.snapshot()
	_check.call(absf(CityDaylight._hour_gap(daylight.hour, hour)) > 1.0, "the no-gameplay check really ran the clock through the day")
	_check.call(b.map.cash == cash and b.map.population == population and b.economy.target_population == target and b.gridmap.get_used_cells().size() == cells, "a whole day and its weather never change cash, population or cells")
	_check.call(var_to_str(before.structures) == var_to_str(after.structures) and before.cash == after.cash and not b._dirty and is_zero_approx(b._save_debounce.time_left), "the day cycle never edits the map or schedules a save")
