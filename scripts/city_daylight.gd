class_name CityDaylight
extends Node
## Time of day and weather over the whole world. Purely visual: it moves the Sun (and
## the moon at night), grades the sky, ambient light and fog, sets the shared
## `city_night` shader global (windows and lamps glow with it), lights the street
## lamps, and makes rain, wet ground and ripples. It never reads or writes DataMap,
## never touches the economy and never changes gameplay.
##
## CityGame adds it as $Daylight. The clock only runs while the city is being played
## (not in the menu or while paused); photo mode and settings drive it through
## set_hour(), auto_cycle and set_weather().

signal hour_changed(hour: float)

const WEATHERS: Array[String] = ["clear", "cloudy", "rain"]
## A pleasant afternoon: the look the game has always had.
const DEFAULT_HOUR: float = 15.5
## Real seconds per game hour: a full day is about eight minutes, the night (20:30 to
## 05:30) about one and a half of them.
const DAY_SECONDS_PER_HOUR: float = 26.0
const NIGHT_SECONDS_PER_HOUR: float = 10.0
const NIGHT_FROM: float = 20.5
const NIGHT_TO: float = 5.5
const SUNRISE: float = 6.0
const SUNSET: float = 19.8
## Highest sun of the day, in degrees, and the sun's compass sweep from rise to set.
const NOON_ELEVATION: float = 50.0
const AZIMUTH_NOON: float = 16.8
const AZIMUTH_SWEEP: float = 90.0
## Visual updates are throttled to this much game time (about 1/4 s by day), and the
## sky (which re-bakes its small radiance map) to a coarser step.
const APPLY_STEP: float = 0.01
const SKY_STEP: float = 0.05
## Seconds to blend between weathers.
const WEATHER_BLEND_SECONDS: float = 5.0
const RAIN_DROPS: int = 700

## Key moments of the day: hour, sun colour, sun energy, ambient colour, ambient
## energy, sky top, sky horizon, fog. Interpolated smoothly and wrapping at midnight.
const KEYS: Array = [
	[0.0, Color(0.62, 0.72, 1.0), 0.0, Color(0.40, 0.46, 0.64), 0.55, Color(0.03, 0.05, 0.13), Color(0.10, 0.13, 0.25), Color(0.13, 0.16, 0.27)],
	[4.8, Color(0.62, 0.72, 1.0), 0.0, Color(0.42, 0.46, 0.64), 0.55, Color(0.05, 0.07, 0.17), Color(0.20, 0.20, 0.34), Color(0.18, 0.19, 0.30)],
	[6.2, Color(1.0, 0.62, 0.42), 0.75, Color(0.66, 0.62, 0.74), 0.46, Color(0.36, 0.48, 0.72), Color(1.0, 0.72, 0.56), Color(0.92, 0.76, 0.66)],
	[8.5, Color(1.0, 0.86, 0.70), 1.4, Color(0.68, 0.77, 0.90), 0.5, Color(0.40, 0.62, 0.86), Color(0.95, 0.88, 0.76), Color(0.92, 0.88, 0.80)],
	[12.5, Color(1.0, 0.95, 0.88), 1.65, Color(0.70, 0.80, 0.92), 0.52, Color(0.36, 0.60, 0.88), Color(0.90, 0.90, 0.86), Color(0.88, 0.89, 0.86)],
	[15.5, Color(1.0, 0.84, 0.64), 1.6, Color(0.68, 0.78, 0.90), 0.5, Color(0.42, 0.62, 0.84), Color(0.97, 0.86, 0.70), Color(0.93, 0.86, 0.74)],
	[18.2, Color(1.0, 0.66, 0.38), 2.0, Color(0.82, 0.70, 0.64), 0.6, Color(0.38, 0.50, 0.76), Color(1.0, 0.70, 0.46), Color(0.98, 0.76, 0.58)],
	[19.5, Color(1.0, 0.5, 0.32), 0.8, Color(0.64, 0.56, 0.72), 0.58, Color(0.22, 0.27, 0.50), Color(0.88, 0.52, 0.46), Color(0.62, 0.48, 0.55)],
	[20.6, Color(0.62, 0.72, 1.0), 0.0, Color(0.42, 0.47, 0.68), 0.56, Color(0.07, 0.10, 0.25), Color(0.26, 0.28, 0.48), Color(0.20, 0.22, 0.38)],
	[24.0, Color(0.62, 0.72, 1.0), 0.0, Color(0.40, 0.46, 0.64), 0.55, Color(0.03, 0.05, 0.13), Color(0.10, 0.13, 0.25), Color(0.13, 0.16, 0.27)],
]
const MOON_COLOR := Color(0.76, 0.83, 1.0)
const MOON_ENERGY: float = 0.42

var hour: float = DEFAULT_HOUR:
	set(value):
		hour = fposmod(value, 24.0)
var auto_cycle: bool = true
## The chosen weather; the look eases toward it (see set_weather).
var weather: String = "clear":
	set(value):
		if WEATHERS.has(value):
			weather = value
			_forced = true
## How many times the street lamps were rebuilt (for checks).
var lamps: CityStreetLamps
## Last value sent to the `city_night` global.
var sent_night: float = -1.0
## Blend amounts actually shown (0..1); they ease toward the chosen weather.
var cloud_amount: float = 0.0
var rain_amount: float = 0.0
var wetness: float = 0.0

var _builder: Node3D
var _view: Node3D
var _sun: DirectionalLight3D
var _scenery: CityScenery
var _environment: Environment
var _sky: ProceduralSkyMaterial
var _base_saturation: float = 1.16
var _base_shadow: float = 0.72
var _rain: MultiMeshInstance3D
var _rain_material: ShaderMaterial
var _forced: bool = true
var _applied_hour: float = -100.0
var _sky_hour: float = -100.0
var _sky_cloud: float = -1.0
var _applied_cloud: float = -1.0
var _applied_rain: float = -1.0
var _applied_wet: float = -1.0
var _weather_clock: float = 90.0
var _rng := RandomNumberGenerator.new()
var _reduced: bool = false
var _showcase: bool = false


func _ready() -> void:
	_rng.seed = 20261220
	_builder = get_node_or_null("../Builder")
	_view = get_node_or_null("../View")
	_sun = get_node_or_null("../Sun")
	_scenery = get_node_or_null("../Scenery") as CityScenery
	var camera := get_node_or_null("../View/Camera") as Camera3D
	if camera != null and camera.environment != null:
		_environment = camera.environment
		_base_saturation = _environment.adjustment_saturation
		if _environment.sky != null:
			# Our own sky, so menu and game instances never grade each other.
			_environment.sky = _environment.sky.duplicate(true) as Sky
			_sky = _environment.sky.sky_material as ProceduralSkyMaterial
	if _sun != null:
		_base_shadow = _sun.shadow_opacity
	lamps = CityStreetLamps.new()
	lamps.name = "StreetLamps"
	add_child(lamps)
	if _builder != null and _builder.get("structures_view") != null:
		lamps.watch(_builder, _builder.structures_view)
	_rain = _make_rain()
	add_child(_rain)
	get_parent().child_entered_tree.connect(_on_sibling_changed)
	get_parent().child_exiting_tree.connect(_on_sibling_changed.bind(true))
	_showcase = get_node_or_null("../MenuShowcase") != null
	_sync_lamp_source.call_deferred()
	_apply(true)


func _exit_tree() -> void:
	# Leave the shared global at day for whatever renders next (menus, other scenes).
	RenderingServer.global_shader_parameter_set("city_night", 0.0)


func set_hour(h: float) -> void:
	hour = h
	_apply(true)


## 0 by day, 1 at full night; eases through dusk and dawn.
func night_amount() -> float:
	return night_at(hour)


static func night_at(h: float) -> float:
	h = fposmod(h, 24.0)
	if h >= 12.0:
		return smoothstep(18.6, 20.4, h)
	return 1.0 - smoothstep(4.8, 6.8, h)


## "clear", "cloudy" or "rain". The look eases over a few seconds unless `instant`.
func set_weather(kind: String, instant: bool = false) -> void:
	if not WEATHERS.has(kind):
		return
	weather = kind
	# A chosen weather holds for a while before the sky changes it again.
	_weather_clock = _rng.randf_range(120.0, 180.0)
	if instant:
		cloud_amount = _cloud_target()
		rain_amount = _rain_target()
		wetness = rain_amount
	_apply(true)


func _cloud_target() -> float:
	return {"clear": 0.0, "cloudy": 0.6, "rain": 1.0}.get(weather, 0.0)


func _rain_target() -> float:
	return 1.0 if weather == "rain" else 0.0


func _process(delta: float) -> void:
	var reduced: bool = _builder != null and _builder.feedback != null and _builder.feedback.reduced_motion
	if reduced != _reduced:
		_reduced = reduced
		_forced = true
	if _running():
		var rate: float = NIGHT_SECONDS_PER_HOUR if (hour >= NIGHT_FROM or hour < NIGHT_TO) else DAY_SECONDS_PER_HOUR
		hour = hour + delta / rate
		_auto_weather(delta)
	# Weather and wet ground ease toward the chosen weather; the ground dries slowly.
	var step: float = delta / WEATHER_BLEND_SECONDS
	cloud_amount = move_toward(cloud_amount, _cloud_target(), step)
	rain_amount = move_toward(rain_amount, _rain_target(), step)
	wetness = move_toward(wetness, rain_amount, delta / (WEATHER_BLEND_SECONDS if rain_amount > wetness else 40.0))
	_apply(false)
	if _rain.visible and _view != null:
		_rain.global_position = _view.global_position
		var zoom: float = float(_view.get("zoom")) if _view.get("zoom") != null else 30.0
		_rain.scale = Vector3.ONE * clampf(zoom / 30.0, 0.5, 3.0)


## The clock runs only while the city is being played.
func _running() -> bool:
	if not auto_cycle or _builder == null:
		return false
	var life: Variant = _builder.get("life")
	return life != null and bool(life.active)


func _auto_weather(delta: float) -> void:
	_weather_clock -= delta
	if _weather_clock > 0.0:
		return
	var roll: float = _rng.randf()
	var next: String = weather
	match weather:
		"clear":
			next = "cloudy" if roll < 0.25 else "clear"
		"cloudy":
			next = "clear" if roll < 0.5 else ("rain" if roll < 0.68 else "cloudy")
		"rain":
			next = "cloudy"
	weather = next
	# Rain is short; fair weather lasts.
	_weather_clock = _rng.randf_range(35.0, 60.0) if next == "rain" else _rng.randf_range(70.0, 130.0)


func _on_sibling_changed(node: Node, leaving: bool = false) -> void:
	if node.name == &"MenuShowcase":
		_showcase = not leaving
		_sync_lamp_source.call_deferred()


## Lamps follow the menu backdrop city while it is shown, the player's city otherwise.
func _sync_lamp_source() -> void:
	if lamps == null or _builder == null:
		return
	var showcase := get_node_or_null("../MenuShowcase")
	var drawing: CityStructuresView = null
	if _showcase and showcase != null:
		for child: Node in showcase.get_children():
			if child is CityStructuresView:
				drawing = child
	lamps.watch(_builder, drawing if drawing != null else _builder.structures_view)


# --- Look -------------------------------------------------------------------------

func _apply(force: bool) -> void:
	force = force or _forced
	var weather_moved: bool = absf(cloud_amount - _applied_cloud) > 0.01 or absf(rain_amount - _applied_rain) > 0.01 or absf(wetness - _applied_wet) > 0.01
	if not force and not weather_moved and absf(_hour_gap(hour, _applied_hour)) < APPLY_STEP:
		return
	_forced = false
	_applied_hour = hour
	_applied_cloud = cloud_amount
	_applied_rain = rain_amount
	_applied_wet = wetness
	var key: Array = _sample(hour)
	var night: float = night_amount()
	var overcast: float = cloud_amount
	# Sun by day, moon by night: each fades out just before the light swaps sides.
	var elevation_raw: float = _sun_height(hour)
	var sun_part: float = smoothstep(-0.01, 0.07, elevation_raw)
	var moon_part: float = smoothstep(0.0, -0.1, elevation_raw)
	if _sun != null:
		var direction: Vector3 = _sun_direction(hour) if elevation_raw >= 0.0 else _moon_direction(hour)
		_sun.global_transform = Transform3D(Basis.looking_at(-direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD), Vector3.ZERO)
		var color: Color = (key[1] as Color) if elevation_raw >= 0.0 else MOON_COLOR
		_sun.light_color = color.lerp(Color(0.86, 0.88, 0.92), overcast * 0.5)
		var energy: float = float(key[2]) * sun_part + MOON_ENERGY * moon_part
		_sun.light_energy = energy * (1.0 - 0.55 * overcast) * (1.0 - 0.4 * rain_amount)
		_sun.shadow_opacity = _base_shadow * (1.0 - 0.55 * overcast) * (1.0 - 0.3 * night)
	if _environment != null:
		var bright: float = (key[7] as Color).get_luminance()
		var grey := Color(0.70, 0.73, 0.77) * clampf(bright * 1.15, 0.12, 1.0)
		grey.a = 1.0
		_environment.ambient_light_color = (key[3] as Color).lerp(Color(0.72, 0.76, 0.82) * clampf(bright * 1.2, 0.3, 1.0), overcast * 0.55)
		_environment.ambient_light_energy = float(key[4]) * (1.0 + 0.3 * overcast) * (1.0 - 0.12 * rain_amount)
		_environment.fog_light_color = (key[7] as Color).lerp(grey, overcast * 0.7)
		_environment.fog_density = 0.75 + 0.17 * rain_amount
		_environment.adjustment_saturation = _base_saturation * (1.0 - 0.16 * overcast) * (1.0 - 0.12 * rain_amount) * (1.0 - 0.22 * night)
		if _sky != null and (force or absf(_hour_gap(hour, _sky_hour)) >= SKY_STEP or absf(overcast - _sky_cloud) > 0.04):
			_sky_hour = hour
			_sky_cloud = overcast
			_sky.sky_top_color = (key[5] as Color).lerp(grey * 0.9, overcast * 0.75)
			_sky.sky_horizon_color = (key[6] as Color).lerp(grey, overcast * 0.75)
			_sky.ground_horizon_color = (key[6] as Color).lerp(grey, overcast * 0.75).darkened(0.03)
			_sky.ground_bottom_color = Color(0.55, 0.62, 0.42).darkened(0.75 * night)
			_sky.sun_curve = 0.1 if elevation_raw >= 0.0 else 0.02
	if absf(night - sent_night) > 0.002:
		sent_night = night
		RenderingServer.global_shader_parameter_set("city_night", night)
	if lamps != null:
		lamps.set_night(night)
	_apply_weather()
	_apply_ambient(night)
	hour_changed.emit(hour)


func _apply_weather() -> void:
	var show_rain: bool = rain_amount > 0.01 and not _reduced
	_rain.visible = show_rain
	_rain_material.set_shader_parameter("amount", rain_amount)
	if _scenery != null:
		_scenery.haze = rain_amount
		for material: ShaderMaterial in _scenery.ground_materials():
			material.set_shader_parameter("wetness", wetness)
		var world: Dictionary = CityScenery._world()
		(world.water_material as ShaderMaterial).set_shader_parameter("rain", rain_amount)
	var land: CityTerrain = _builder.get("terrain") as CityTerrain if _builder != null else null
	if land != null:
		land.lake_material.set_shader_parameter("rain", rain_amount)


func _apply_ambient(night: float) -> void:
	if _builder == null:
		return
	var life: Variant = _builder.get("life")
	if life == null:
		return
	var ambient: Variant = life.get("ambient")
	if ambient != null and ambient.has_method("set_daylight"):
		ambient.set_daylight(night, cloud_amount, rain_amount)


## Signed shortest distance between two hours on the clock.
static func _hour_gap(a: float, b: float) -> float:
	return fposmod(a - b + 12.0, 24.0) - 12.0


static func _sample(h: float) -> Array:
	h = fposmod(h, 24.0)
	for i: int in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var t: float = smoothstep(0.0, 1.0, (h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001))
			var result: Array = [h]
			for k: int in range(1, a.size()):
				if a[k] is Color:
					result.append((a[k] as Color).lerp(b[k], t))
				else:
					result.append(lerpf(float(a[k]), float(b[k]), t))
			return result
	return KEYS[0]


## Sine of the sun's elevation: positive by day, negative at night.
static func _sun_height(h: float) -> float:
	var day_length: float = SUNSET - SUNRISE
	var t: float = fposmod(h - SUNRISE, 24.0)
	if t <= day_length:
		return sin(deg_to_rad(NOON_ELEVATION)) * sin(PI * t / day_length)
	return -0.5 * sin(PI * (t - day_length) / (24.0 - day_length))


## Direction toward the sun: rises in one corner, highest at midday, sets low and
## golden across the default camera's view.
static func _sun_direction(h: float) -> Vector3:
	var s: float = clampf((fposmod(h, 24.0) - SUNRISE) / (SUNSET - SUNRISE), 0.0, 1.0)
	var noon: float = (12.9 - SUNRISE) / (SUNSET - SUNRISE)
	var azimuth: float = deg_to_rad(AZIMUTH_NOON - (s - noon) / 0.5 * AZIMUTH_SWEEP)
	# Never quite at the horizon: very low light would streak shadows across the map.
	var elevation: float = asin(clampf(_sun_height(h), 0.0, 1.0))
	elevation = maxf(elevation, deg_to_rad(10.0))
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation)).normalized()


## The moon: high and to the camera's right, drifting slowly through the night.
static func _moon_direction(h: float) -> Vector3:
	var night: float = fposmod(h - SUNSET, 24.0) / (24.0 - (SUNSET - SUNRISE))
	var azimuth: float = deg_to_rad(80.0 - night * 60.0)
	var elevation: float = deg_to_rad(48.0)
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation)).normalized()


# --- Rain ---------------------------------------------------------------------------

func _make_rain() -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = "Rain"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = RAIN_DROPS
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(RAIN_DROPS):
		var spot := Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.0, spot.y)))
		multimesh.set_instance_color(i, Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
	node.multimesh = multimesh
	_rain_material = ShaderMaterial.new()
	_rain_material.shader = preload("res://sprites/rain.gdshader")
	node.material_override = _rain_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-16.0, -1.0, -16.0), Vector3(32.0, 20.0, 32.0))
	node.visible = false
	return node
