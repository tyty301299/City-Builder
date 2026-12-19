extends Node
## Visual review of the city's own look (buildings, people, vehicles): a suburb street,
## the housing upgrade sequence, downtown apartments, services, the same town at night
## (city_night forced to 1 here, by hand) and the bundled sample city. Uses its own save
## directory; never the player's saves.
##
##   Godot --path . --rendering-method mobile --resolution 1560x720 \
##       res://scenes/look_review.tscn -- --capture-dir=<dir>

const HOUSE_A: int = 7
const HOUSE_B: int = 8
const HOUSE_C: int = 9
const HOUSE_D: int = 10
const SHOP: int = 11
const POWER: int = 15
const WATER: int = 16
const PARK: int = 13

var _directory: String
var _game: Node


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("look-evidence")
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
	b._apply_map(town(b))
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
		_look(view, Vector3(-5.5, 0.0, 0.0), 11.0, Vector3(-32.0, 28.0, 0.0))
		await _capture("look-suburb-street")
		_look(view, Vector3(-5.5, 0.0, 0.0), 6.5, Vector3(-24.0, 10.0, 0.0))
		await _capture("look-suburb-close")
		_look(view, Vector3(3.5, 0.4, -1.0), 6.5, Vector3(-18.0, 8.0, 0.0))
		await _capture("look-upgrade-sequence")
		_look(view, Vector3(5.0, 0.4, 0.0), 13.0, Vector3(-34.0, -30.0, 0.0))
		await _capture("look-downtown")
		_look(view, Vector3(-10.5, 0.2, 1.0), 5.0, Vector3(-28.0, 200.0, 0.0))
		await _capture("look-services")
		_look(view, Vector3(12.0, 0.3, -1.0), 4.5, Vector3(-34.0, 12.0, 0.0))
		await _capture("look-shopfront")
		_look(view, Vector3(0.0, 0.0, 0.0), 30.0, Vector3(-45.0, 45.0, 0.0))
		await _capture("look-town-overview")
		_look(view, Vector3(-4.0, 0.1, 0.0), 3.6, Vector3(-20.0, 72.0, 0.0))
		await _capture("look-street-life")
	if only.is_empty() or only == "night":
		_night(true)
		_look(view, Vector3(5.0, 0.4, 0.0), 13.0, Vector3(-34.0, -30.0, 0.0))
		await _capture("look-night-downtown")
		_look(view, Vector3(-5.5, 0.0, 0.0), 11.0, Vector3(-32.0, 28.0, 0.0))
		await _capture("look-night-suburb")
		_night(false)
	if only.is_empty() or only == "sample":
		_game.hud.visible = true
		b.load_sample()
		b.economy.step(b.map)
		b.simulation_enabled = false
		_game.hud._toast.hide()
		_game.view.frame_cells(b.gridmap.get_used_cells(), true)
		await _capture("look-sample-overview")
		_game.hud.visible = false
		_look(view, Vector3(0.0, 0.0, 0.0), 12.0, Vector3(-35.0, 45.0, 0.0))
		await _capture("look-sample-close")
	b._dirty = false
	b._save_debounce.stop()
	get_tree().quit()


## Review-only night: the shared global at 1, the sun and sky turned down by hand
## (the daylight system owns this in the game).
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


## A flat town: a main street east-west with a cross street; a weatherboard suburb to
## the west, the upgrade sequence and downtown apartments to the east, services at the
## far west end.
static func town(b: Node3D) -> DataMap:
	var map: DataMap = b._fresh_city("campaign")
	map.structures.clear()
	map.terrain_heights = PackedFloat32Array()
	map.plot_tier = CityDevelopment.max_tier()
	map.population = 400
	map.peak_population = 400
	map.cash = 100000
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		map.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		map.seen_stories.append(str(story.id))
	var along_x: int = _orient(b, PI / 2.0)
	var north: int = _orient(b, 0.0)
	var south: int = _orient(b, PI)
	var east: int = _orient(b, PI / 2.0)
	var west: int = _orient(b, -PI / 2.0)
	for x: int in range(-12, 13):
		if x != 0:
			_put(map, Vector2i(x, 0), 0, along_x)
	_put(map, Vector2i(0, 0), 4, 0)
	for z: int in range(-7, 8):
		if z != 0:
			_put(map, Vector2i(0, z), 0, 0)
	# Suburb, west of the cross street.
	var row_north: Array[int] = [HOUSE_A, HOUSE_A, HOUSE_B, HOUSE_A, HOUSE_A, HOUSE_B, HOUSE_A, HOUSE_B, HOUSE_A, SHOP]
	var row_south: Array[int] = [HOUSE_B, HOUSE_A, HOUSE_A, PARK, HOUSE_A, HOUSE_B, HOUSE_A, HOUSE_A]
	for i: int in range(row_north.size()):
		_put(map, Vector2i(-10 + i, -1), row_north[i], north)
	for i: int in range(row_south.size()):
		_put(map, Vector2i(-8 + i, 1), row_south[i], south)
	for z: int in [-3, -2, 2, 3, 4]:
		_put(map, Vector2i(-1, z), [HOUSE_A, HOUSE_B][absi(z) % 2], west)
	_put(map, Vector2i(-11, 1), POWER, south)
	_put(map, Vector2i(-10, 1), WATER, south)
	# Upgrade sequence and downtown, east of the cross street.
	var sequence: Array[int] = [HOUSE_A, HOUSE_B, HOUSE_C, HOUSE_D]
	for i: int in range(4):
		_put(map, Vector2i(2 + i, -1), sequence[i], north)
	_put(map, Vector2i(1, -1), SHOP, north)
	var downtown: Array[int] = [HOUSE_D, SHOP, HOUSE_D, HOUSE_C, HOUSE_D, HOUSE_D, SHOP]
	for i: int in range(downtown.size()):
		_put(map, Vector2i(6 + i, -1), downtown[i], north)
	var across: Array[int] = [HOUSE_D, HOUSE_D, HOUSE_C, HOUSE_D, SHOP, HOUSE_D, HOUSE_C]
	for i: int in range(across.size()):
		_put(map, Vector2i(6 + i, 1), across[i], south)
	_put(map, Vector2i(1, 1), SHOP, south)
	for z: int in [-3, -2, 2, 3]:
		_put(map, Vector2i(1, z), [HOUSE_D, HOUSE_C][absi(z) % 2], east)
	return map


static func _orient(b: Node3D, angle: float) -> int:
	return b.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, angle))


static func _look(view: Node3D, centre: Vector3, distance: float, rotation: Vector3) -> void:
	view.stop_motion()
	view.camera_position = centre
	view.position = centre
	view.camera_rotation = rotation
	view.rotation_degrees = rotation
	view.zoom = distance
	view.camera.position = Vector3(0, 0, distance)


static func _put(map: DataMap, point: Vector2i, item: int, orientation: int) -> void:
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	cell.orientation = orientation
	map.structures.append(cell)


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
