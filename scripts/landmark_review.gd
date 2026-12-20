extends Node
## Visual review of the world landmarks: a "world park" boulevard with every landmark,
## by day and by night (city_night forced to 1 here, by hand), close-ups at the game's
## own zoom, the build catalog's Kỳ quan tab, and one landmark inside the sample city.
## Uses its own save directory; never the player's saves.
##
##   Godot --path . --rendering-method mobile --resolution 1560x720 \
##       res://scenes/landmark_review.tscn -- --capture-dir=<dir> [--only=day|night|close|catalog|sample]

const LookReview = preload("res://scripts/look_review.gd")
const GRASS_TREES: int = 13
const HOUSE_A: int = 7
const HOUSE_B: int = 8
const SHOP: int = 11

var _directory: String
var _game: Node
var _landmarks: Array[int] = []


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("landmark-evidence")
	var only: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(_directory)
	_game = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = _game.get_node("Builder")
	b.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(_game)
	await get_tree().process_frame
	for i: int in range(b.structures.size()):
		if b.structures[i].resource_path.get_file().begins_with("landmark-"):
			_landmarks.append(i)
	b._apply_map(park(b, _landmarks))
	_game._start()
	b.simulation_enabled = false
	_game.hud._toast.hide()
	b.life.active = true
	b.life.update_population(b.map.population)
	var view: Node3D = _game.view
	for i: int in range(30):
		await get_tree().process_frame
	_game.hud.visible = false
	if only.is_empty() or only == "day":
		LookReview._look(view, Vector3(0.0, 0.0, 0.0), 42.0, Vector3(-40.0, 20.0, 0.0))
		await _capture("landmarks-park-day")
		LookReview._look(view, Vector3(-3.5, 0.4, 0.0), 22.0, Vector3(-35.0, 20.0, 0.0))
		await _capture("landmarks-park-west-zoom22")
		LookReview._look(view, Vector3(3.5, 0.4, 0.0), 22.0, Vector3(-35.0, 20.0, 0.0))
		await _capture("landmarks-park-east-zoom22")
	if only.is_empty() or only == "night":
		_night(true)
		LookReview._look(view, Vector3(0.0, 0.0, 0.0), 42.0, Vector3(-40.0, 20.0, 0.0))
		await _capture("landmarks-park-night")
		LookReview._look(view, Vector3(-3.5, 0.4, 0.0), 22.0, Vector3(-35.0, 20.0, 0.0))
		await _capture("landmarks-park-night-west")
		LookReview._look(view, Vector3(3.5, 0.4, 0.0), 22.0, Vector3(-35.0, 20.0, 0.0))
		await _capture("landmarks-park-night-east")
		_night(false)
	if only.is_empty() or only == "close":
		# A spaced-out gallery so nothing stands in front of the landmark in view.
		b._apply_map(gallery(b, _landmarks))
		b.simulation_enabled = false
		for i: int in range(20):
			await get_tree().process_frame
		for n: int in range(_landmarks.size()):
			var cell: Vector2i = _gallery_cell(n)
			var id: String = b.structures[_landmarks[n]].resource_path.get_file().get_basename()
			LookReview._look(view, Vector3(cell.x, 0.55, cell.y), 7.5, Vector3(-26.0, 28.0, 0.0))
			await _capture("close-" + id)
		LookReview._look(view, Vector3(0.0, 0.3, -2.0), 22.0, Vector3(-38.0, 25.0, 0.0))
		await _capture("gallery-zoom22")
		_night(true)
		for n: int in [0, 4, 6, 9, 12, 13]:
			var cell: Vector2i = _gallery_cell(n)
			var id: String = b.structures[_landmarks[n]].resource_path.get_file().get_basename()
			LookReview._look(view, Vector3(cell.x, 0.55, cell.y), 7.5, Vector3(-26.0, 28.0, 0.0))
			await _capture("night-" + id)
		_night(false)
	if only.is_empty() or only == "catalog":
		_game.hud.visible = true
		LookReview._look(view, Vector3(0.0, 0.0, 0.0), 42.0, Vector3(-40.0, 20.0, 0.0))
		_game.hud.open_category(_game.hud.CATEGORIES.size() - 1)
		for i: int in range(40):
			await get_tree().process_frame
		await _capture("landmarks-catalog")
		_game.hud.close_catalog()
		_game.hud.visible = false
	if only.is_empty() or only == "sample":
		b.load_sample()
		b.economy.step(b.map)
		b.simulation_enabled = false
		_game.hud._toast.hide()
		var spot: Vector2i = _free_spot(b)
		var cell := DataStructure.new()
		cell.position = spot
		cell.structure = _landmarks[4]
		cell.orientation = 0
		var state: DataMap = b.snapshot()
		state.structures.append(cell)
		b._apply_map(state)
		b.simulation_enabled = false
		for i: int in range(20):
			await get_tree().process_frame
		_game.hud.visible = false
		LookReview._look(view, Vector3(spot.x, 0.3, spot.y), 22.0, Vector3(-38.0, 30.0, 0.0))
		await _capture("landmarks-in-sample-city")
		LookReview._look(view, Vector3(spot.x, 0.3, spot.y), 42.0, Vector3(-42.0, 30.0, 0.0))
		await _capture("landmarks-in-sample-city-wide")
	b._dirty = false
	b._save_debounce.stop()
	get_tree().quit()


## Review-only night (see look_review.gd): the shared global at 1, the sun and sky
## turned down by hand; the daylight system owns this in the game.
func _night(on: bool) -> void:
	# With the game's own sky, ask it for night; it owns the sun, sky and city_night.
	var daylight: Node = _game.get_node_or_null("Daylight")
	if daylight != null:
		daylight.set("auto_cycle", false)
		daylight.call("set_hour", 22.5 if on else 15.5)
		return
	RenderingServer.global_shader_parameter_set("city_night", 1.0 if on else 0.0)
	for light: Node in _game.find_children("*", "DirectionalLight3D", true, false):
		var sun := light as DirectionalLight3D
		if on:
			sun.set_meta("day_energy", sun.light_energy)
			sun.light_energy = 0.06
			sun.light_color = Color(0.6, 0.7, 1.0)
		elif sun.has_meta("day_energy"):
			sun.light_energy = float(sun.get_meta("day_energy"))
			sun.light_color = Color.WHITE
	var camera: Camera3D = _game.view.camera
	var environment: Environment = camera.environment if camera.environment != null else get_viewport().world_3d.environment
	if environment != null:
		if on:
			environment.set_meta("ambient", environment.ambient_light_energy)
			environment.ambient_light_energy = 0.12
			environment.background_energy_multiplier = 0.15
		elif environment.has_meta("ambient"):
			environment.ambient_light_energy = float(environment.get_meta("ambient"))
			environment.background_energy_multiplier = 1.0


## Landmark n's cell: two rows facing a boulevard, gardens between them.
static func _cell(n: int) -> Vector2i:
	var column: int = n / 2
	return Vector2i(-6 + column * 2, -1 if n % 2 == 0 else 1)


## A flat boulevard with every landmark along it, gardens between and a few homes
## at the ends for scale.
static func park(b: Node3D, landmarks: Array[int]) -> DataMap:
	var map: DataMap = b._fresh_city("sandbox")
	map.structures.clear()
	map.terrain_heights = PackedFloat32Array()
	map.plot_tier = CityDevelopment.max_tier()
	map.population = 400
	map.peak_population = 400
	var along_x: int = LookReview._orient(b, PI / 2.0)
	var north: int = LookReview._orient(b, 0.0)
	var south: int = LookReview._orient(b, PI)
	for x: int in range(-10, 11):
		if x != 0:
			LookReview._put(map, Vector2i(x, 0), 0, along_x)
	LookReview._put(map, Vector2i(0, 0), 0, along_x)
	for n: int in range(landmarks.size()):
		var cell: Vector2i = _cell(n)
		LookReview._put(map, cell, landmarks[n], north if cell.y < 0 else south)
	for x: int in range(-9, 10):
		for z: int in [-1, 1]:
			var taken: bool = false
			for s: DataStructure in map.structures:
				taken = taken or s.position == Vector2i(x, z)
			if not taken:
				var item: int = GRASS_TREES if absi(x) < 8 else [HOUSE_A, HOUSE_B, SHOP][(x + z + 20) % 3]
				LookReview._put(map, Vector2i(x, z), item, north if z < 0 else south)
	return map


static func _gallery_cell(n: int) -> Vector2i:
	return Vector2i(-9 + (n % 7) * 3, -5 if n < 7 else 1)


## Every landmark alone on a lawn, all facing the street in front (+Z).
static func gallery(b: Node3D, landmarks: Array[int]) -> DataMap:
	var map: DataMap = b._fresh_city("sandbox")
	map.structures.clear()
	map.terrain_heights = PackedFloat32Array()
	map.plot_tier = CityDevelopment.max_tier()
	var along_x: int = LookReview._orient(b, PI / 2.0)
	for x: int in range(-12, 13):
		LookReview._put(map, Vector2i(x, 0), 0, along_x)
		LookReview._put(map, Vector2i(x, -4), 0, along_x)
	for z: int in [-3, -2, -1]:
		LookReview._put(map, Vector2i(0, z), 0, 0)
	for n: int in range(landmarks.size()):
		var cell: Vector2i = _gallery_cell(n)
		LookReview._put(map, cell, landmarks[n], 0)
	return map


## An empty cell beside a road, with open ground in front (towards the camera).
func _free_spot(b: Node3D) -> Vector2i:
	var occupied: Dictionary = {}
	for s: DataStructure in b.map.structures:
		occupied[s.position] = b.structures[s.structure].kind
	var best := Vector2i.ZERO
	var best_score: int = -1000000
	for x: int in range(-8, 9):
		for z: int in range(-8, 9):
			var p := Vector2i(x, z)
			if occupied.has(p) or not CityDevelopment.owns(b.map, p):
				continue
			var score: int = 0
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				if occupied.get(p + d, -1) == CityEconomy.ROAD:
					score += 100
				elif occupied.has(p + d):
					score += 20
			if occupied.has(p + Vector2i(0, 1)) or occupied.has(p + Vector2i(1, 1)):
				score -= 300
			score -= absi(x) + absi(z)
			if score > best_score:
				best_score = score
				best = p
	return best


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
