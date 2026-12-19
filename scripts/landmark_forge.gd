extends SceneTree
## Builds the world-landmark miniatures procedurally and saves them under
## res://models/landmarks/. Run it after changing a landmark, then commit the output:
##
##   Godot --headless --path . --script res://scripts/landmark_forge.gd
##
## Same toy language as scripts/model_forge.gd (its Kit does the geometry): flat
## vertex colours, soft chunky shapes, one surface per landmark, front facing +Z,
## standing on y = 0 inside one cell. Landmarks use models/landmarks/landmark.gdshader,
## which keeps the toy glow kinds (windows, lamps) and adds kind 4, a warm floodlight
## wash whose strength rides in UV.y, all driven by the shared `city_night` global.

const Forge = preload("res://scripts/model_forge.gd")
const OUT: String = "res://models/landmarks/"
const MATERIAL: String = "res://models/landmarks/landmark_material.tres"

## Landmark id (structures/landmark-<id>.tres) -> scene root name.
const MODELS: Dictionary = {
	"windmill": "Windmill", "pagoda": "Pagoda", "brandenburg": "BrandenburgGate",
	"pisa": "LeaningTower", "bigben": "ClockTower", "arc": "TriumphalArch",
	"liberty": "LibertyStatue", "pyramids": "Pyramids", "colosseum": "Colosseum",
	"basil": "OnionDomes", "redeemer": "RedeemerStatue", "taj": "TajMahal",
	"opera": "OperaHouse", "eiffel": "EiffelTower",
}

# Glow kinds (see landmark.gdshader).
const WINDOW: float = 2.0
const LAMP: float = 3.0
const FLOOD: float = 4.0

const LAWN := Color("8cc063")
const LAWN_DARK := Color("79b155")
const HEDGE := Color("4f8f3a")
const LEAF := Color("5f9f45")
const LEAF_LIGHT := Color("8cbf5a")
const TRUNK := Color("8a6242")
const PAVING := Color("e2dccf")
const PAVING_WARM := Color("e8dcc4")
const GRAVEL := Color("d3cbbb")
const CHARCOAL := Color("4a5058")
const WATER := Color("5fa8c9")
const WATER_DEEP := Color("4b93b8")
const LAMP_LIGHT := Color("fff0c4")
const GOLD := Color("e2b24f")
const MARBLE := Color("f6f2e8")
const MARBLE_SHADE := Color("ddd3c0")
const SANDSTONE := Color("e8d6ae")
const LIMESTONE := Color("dcc08a")
const LIMESTONE_RIB := Color("c7a66b")
const SLATE := Color("3f5566")
const COPPER := Color("7cc0a6")
const COPPER_DARK := Color("5a9f88")
const GRANITE := Color("ddd1b8")
const GRANITE_DARK := Color("c3b598")
const IRON := Color("9c7656")
const IRON_DARK := Color("6f5442")
const SHELL_A := Color("fbfaf4")
const SHELL_B := Color("ecebe2")
const SHELL_IN := Color("d8d3c4")
const BRONZE_GLASS := Color("c49a66")
const PODIUM := Color("c99a7e")
const TRAVERTINE := Color("e6d1a4")
const TRAVERTINE_SHADE := Color("cdb184")
const ARCH_DARK := Color("7a6249")
const SAND := Color("ead39c")
const PYRAMID := Color("dbb672")
const CAPSTONE := Color("f3e7c8")
const SPHINX := Color("c9a066")
const VERMILION := Color("cf4a32")
const ROOF_GREY := Color("444a52")
const TULIPS: Array = [Color("e0413a"), Color("f4c430"), Color("f08aa8"), Color("f08a2e"), Color("f7f3ea")]
const SOIL := Color("8a6a4c")
const BRICK := Color("b5533c")
const THATCH := Color("6f6656")
const SAIL := Color("f1e8d4")

var _material: Material
var _report: Array[String] = []
var _problems: Array[String] = []


func _init() -> void:
	_material = load(MATERIAL)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id: String in MODELS:
		var kit: Variant = call("_" + id)
		_save(id, str(MODELS[id]), kit)
	for line: String in _report:
		print(line)
	for line: String in _problems:
		printerr("PROBLEM ", line)
	quit(1 if not _problems.is_empty() else 0)


func _save(file: String, node_name: String, kit: Variant) -> void:
	var mesh: ArrayMesh = kit.commit(_material)
	var mesh_path: String = OUT + file + ".res"
	ResourceSaver.save(mesh, mesh_path, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(mesh_path)
	var root := Node3D.new()
	root.name = node_name
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	root.add_child(visual)
	visual.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	Forge._save_stable(scene, OUT + file + ".tscn")
	root.free()
	var box: AABB = mesh.get_aabb()
	_report.append("%s: %d triangles, %s" % [file, kit.triangles(), box])
	if box.position.x < -0.5001 or box.end.x > 0.5001 or box.position.z < -0.5001 or box.end.z > 0.5001:
		_problems.append("%s leaves its cell: %s" % [file, box])
	if absf(box.position.y) > 0.0005 or box.end.y > 2.5:
		_problems.append("%s does not stand on y = 0 under 2.5: %s" % [file, box])
	if kit.triangles() > 2500:
		_problems.append("%s is over 2.5k triangles: %d" % [file, kit.triangles()])


# --- Shared helpers -------------------------------------------------------------

## Floodlit from here on (0 switches it off).
static func _flood(k: Variant, strength: float) -> void:
	k.kind = FLOOD if strength > 0.0 else 0.0
	k.seed = strength


## Draws with a lamp or window glow, then restores the floodlight state.
static func _glowing(k: Variant, kind: float, draw: Callable) -> void:
	var saved_kind: float = k.kind
	var saved_seed: float = k.seed
	k.kind = kind
	k.seed = k.rng.randf()
	draw.call()
	k.kind = saved_kind
	k.seed = saved_seed


static func _ground(k: Variant, color: Color) -> void:
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), color)


## Regular polygon points (x, z) around `centre`.
static func _ngon(radius: float, sides: int, phase: float = 0.0, centre: Vector2 = Vector2.ZERO) -> Array:
	var points: Array = []
	for i: int in range(sides):
		var a: float = phase + TAU * i / sides
		points.append(centre + Vector2(cos(a), sin(a)) * radius)
	return points


## A solid between two axis-aligned rectangles (planar sloped sides). A zero top
## half-size makes a pyramid.
static func _frustum(k: Variant, c0: Vector3, h0: Vector2, c1: Vector3, h1: Vector2, color: Color, top: Variant = null, bottom: bool = false) -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for c: Vector2 in corners:
		low.append(c0 + Vector3(c.x * h0.x, 0.0, c.y * h0.y))
		high.append(c1 + Vector3(c.x * h1.x, 0.0, c.y * h1.y))
	var inside: Vector3 = (c0 + c1) * 0.5
	var apex: bool = h1.length() < 0.0001
	for i: int in range(4):
		var j: int = (i + 1) % 4
		if apex:
			k.poly([low[i], low[j], c1], color, inside)
		else:
			k.poly([low[i], low[j], high[j], high[i]], color, inside)
	if not apex:
		k.poly(high, color if top == null else top, inside)
	if bottom:
		k.poly(low, color, inside)


## A solid between two similar regular polygons (planar sides), e.g. a tapering
## octagonal tower or a lopsided hill. r1 = 0 makes a cone to c1.
static func _loft(k: Variant, c0: Vector3, r0: float, c1: Vector3, r1: float, sides: int, color: Color, phase: float = 0.0, top: Variant = null) -> void:
	var inside: Vector3 = (c0 + c1) * 0.5
	var high: Array[Vector3] = []
	for i: int in range(sides):
		var a0: float = phase + TAU * i / sides
		var a1: float = phase + TAU * (i + 1) / sides
		var p0: Vector3 = c0 + Vector3(cos(a0), 0.0, sin(a0)) * r0
		var p1: Vector3 = c0 + Vector3(cos(a1), 0.0, sin(a1)) * r0
		var q0: Vector3 = c1 + Vector3(cos(a0), 0.0, sin(a0)) * r1
		var q1: Vector3 = c1 + Vector3(cos(a1), 0.0, sin(a1)) * r1
		if r1 < 0.0001:
			k.poly([p0, p1, c1], color, inside)
		else:
			k.poly([p0, p1, q1, q0], color, inside)
			high.append(q0)
	if r1 >= 0.0001:
		k.poly(high, color if top == null else top, inside)


## Surface of revolution around `centre`. `profile` is [Vector2(radius, height)] from
## the bottom up; a zero radius closes it. Colours cycle by segment (+ ring * twist),
## so domes can be striped or spiralled.
static func _lathe(k: Variant, centre: Vector3, profile: Array, segments: int, colors: Array, twist: int = 0, phase: float = 0.0) -> void:
	for j: int in range(profile.size() - 1):
		var a: Vector2 = profile[j]
		var b: Vector2 = profile[j + 1]
		var mid: float = (a.y + b.y) * 0.5
		if absf(a.y - b.y) < 0.0001:
			mid = a.y + (-0.01 if b.x < a.x else 0.01)
		var inside: Vector3 = centre + Vector3(0.0, mid, 0.0)
		for i: int in range(segments):
			var t0: float = phase + TAU * i / segments
			var t1: float = phase + TAU * (i + 1) / segments
			var p0: Vector3 = centre + Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p1: Vector3 = centre + Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var q0: Vector3 = centre + Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var q1: Vector3 = centre + Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			var color: Color = colors[(i + j * twist) % colors.size()]
			if a.x < 0.0001:
				k.poly([p0, q1, q0], color, inside)
			elif b.x < 0.0001:
				k.poly([p0, p1, q0], color, inside)
			else:
				k.poly([p0, p1, q1, q0], color, inside)


## A convex (x, y) outline pushed through from z0 to z1 (both faces and the sides).
static func _prism_z(k: Variant, outline: Array, z0: float, z1: float, color: Color) -> void:
	var centroid := Vector2.ZERO
	for p: Vector2 in outline:
		centroid += p
	centroid /= outline.size()
	var inside := Vector3(centroid.x, centroid.y, (z0 + z1) * 0.5)
	var front: Array = []
	var back: Array = []
	for i: int in range(outline.size()):
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		front.append(Vector3(a.x, a.y, z1))
		back.append(Vector3(a.x, a.y, z0))
		k.poly([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], color, inside)
	k.poly(front, color, inside)
	k.poly(back, color, inside)


## A flat shape drawn on a wall: `outline` in (right, up) wall units around `origin`,
## lifted a hair off the wall along `normal` so it never z-fights.
static func _decal(k: Variant, origin: Vector3, right: Vector3, normal: Vector3, outline: Array, color: Color, lift: float = 0.004) -> void:
	var points: Array = []
	var up: Vector3 = normal.cross(right).normalized()
	if up.y < 0.0:
		up = -up
	for p: Vector2 in outline:
		points.append(origin + right * p.x + up * p.y + normal * lift)
	k.poly(points, color, origin - normal)


## Arch outline (right, up) with its sill at y = 0: round, or pointed when `pointed`.
static func _arch(width: float, spring: float, pointed: bool = false, steps: int = 4) -> Array:
	var r: float = width * 0.5
	var points: Array = [Vector2(-r, 0.0), Vector2(r, 0.0)]
	if pointed:
		points.append(Vector2(r, spring))
		points.append(Vector2(r * 0.72, spring + r * 0.72))
		points.append(Vector2(0.0, spring + r * 1.45))
		points.append(Vector2(-r * 0.72, spring + r * 0.72))
		points.append(Vector2(-r, spring))
		return points
	for i: int in range(steps + 1):
		var a: float = PI * i / steps
		points.append(Vector2(cos(a) * r, spring + sin(a) * r))
	return points


static func _disc(k: Variant, centre: Vector3, normal: Vector3, radius: float, sides: int, color: Color, phase: float = 0.0) -> void:
	var right: Vector3 = Vector3.UP.cross(normal).normalized()
	if right.length() < 0.5:
		right = Vector3.RIGHT
	var up: Vector3 = normal.cross(right).normalized()
	var points: Array = []
	for i: int in range(sides):
		var a: float = phase + TAU * i / sides
		points.append(centre + right * cos(a) * radius + up * sin(a) * radius)
	k.poly(points, color, centre - normal)


## A thin flat piece seen from both sides (leaves, sails).
static func _two_sided(k: Variant, points: Array, color: Color, back_color: Variant = null) -> void:
	var centroid := Vector3.ZERO
	for p: Vector3 in points:
		centroid += p
	centroid /= points.size()
	var n: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	k.poly(points, color, centroid - n * 0.05)
	k.poly(points, color if back_color == null else back_color, centroid + n * 0.05)


## Runs `draw` with the kit's transform set to `xf` (composed onto any outer one).
static func _with(k: Variant, xf: Transform3D, draw: Callable) -> void:
	var saved: Transform3D = k.xf
	k.xf = saved * xf
	draw.call()
	k.xf = saved


## Basis turning +Y to `direction`.
static func _aim(direction: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, direction.normalized()))


static func _lamp(k: Variant, at: Vector3, height: float = 0.17) -> void:
	k.box(at + Vector3(-0.008, 0.0, -0.008), at + Vector3(0.008, height, 0.008), CHARCOAL)
	_glowing(k, LAMP, func() -> void:
		k.box(at + Vector3(-0.02, height, -0.02), at + Vector3(0.02, height + 0.035, 0.02), LAMP_LIGHT)
	)
	k.box(at + Vector3(-0.025, height + 0.035, -0.025), at + Vector3(0.025, height + 0.045, 0.025), CHARCOAL)


static func _bench(k: Variant, at: Vector3, along_x: bool) -> void:
	var h := Vector3(0.05, 0.0, 0.016) if along_x else Vector3(0.016, 0.0, 0.05)
	k.box(at - h + Vector3(0, 0.025, 0), at + h + Vector3(0, 0.035, 0), Color("a87a55"))
	k.box(at - h * 0.8, at + h * 0.8 + Vector3(0, 0.025, 0), CHARCOAL)


static func _tree(k: Variant, at: Vector3, size: float, color: Color = LEAF) -> void:
	k.cyl(at, 0.022 * size, 0.016 * size, 0.13 * size, 5, TRUNK)
	k.blob(at + Vector3(0.0, 0.19 * size, 0.0), 0.105 * size, color)
	k.blob(at + Vector3(0.035 * size, 0.26 * size, -0.02 * size), 0.07 * size, LEAF_LIGHT)


static func _cypress(k: Variant, at: Vector3, height: float) -> void:
	k.cyl(at, 0.01, 0.01, 0.02, 4, TRUNK)
	k.cyl(at + Vector3(0, 0.02, 0), height * 0.2, 0.0, height, 6, Color("3f6e3a"))


static func _palm(k: Variant, at: Vector3, height: float) -> void:
	var lean := Vector3(0.02, 0.0, 0.015)
	k.cyl(at, 0.014, 0.012, height * 0.5, 5, Color("a07a52"))
	k.cyl(at + Vector3(0, height * 0.5, 0), 0.012, 0.01, height * 0.5, 5, Color("a07a52"))
	var top: Vector3 = at + Vector3(0, height, 0) + lean * 0.5
	for i: int in range(6):
		var a: float = TAU * i / 6.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.016
		var tip: Vector3 = top + out * 0.1 + Vector3(0, -0.045, 0)
		var mid: Vector3 = top + out * 0.055 + Vector3(0, 0.012, 0)
		_two_sided(k, [top, mid - side, tip, mid + side], Color("5f9f45"), Color("4f8f3a"))


static func _umbrella_pine(k: Variant, at: Vector3, size: float) -> void:
	k.cyl(at, 0.014 * size, 0.01 * size, 0.2 * size, 5, TRUNK)
	k.blob(at + Vector3(0, 0.22 * size, 0), 0.09 * size, HEDGE, 0.45)


# --- Netherlands: windmill and tulip beds -----------------------------------------

func _windmill() -> Variant:
	var k: Variant = Forge.Kit.new(201)
	_ground(k, LAWN)
	# Canal along the east edge with grassy banks.
	k.box(Vector3(0.36, 0.0, -0.5), Vector3(0.5, 0.018, 0.5), WATER)
	k.box(Vector3(0.34, 0.03, -0.5), Vector3(0.36, 0.04, 0.5), Color("c9b48f"))
	# Tulip beds: soil rows with dense stripes of colour.
	for row: int in range(5):
		var z: float = 0.1 + row * 0.075
		var color: Color = TULIPS[row % TULIPS.size()]
		k.box(Vector3(-0.46, 0.03, z), Vector3(0.3, 0.04, z + 0.05), SOIL)
		k.box(Vector3(-0.45, 0.04, z + 0.008), Vector3(0.29, 0.055, z + 0.042), Color("4f8f3a"))
		k.box(Vector3(-0.445, 0.055, z + 0.01), Vector3(0.285, 0.075, z + 0.04), color)
	# Path from the field to the mill door.
	k.box(Vector3(-0.06, 0.03, -0.06), Vector3(0.02, 0.036, 0.1), Color("d9ccb4"))
	var c := Vector3(-0.02, 0.03, -0.2)
	_flood(k, 0.4)
	# Brick base, octagonal thatched body, white trims.
	_loft(k, c, 0.17, c + Vector3(0, 0.13, 0), 0.165, 8, BRICK, PI / 8.0)
	_loft(k, c + Vector3(0, 0.13, 0), 0.15, c + Vector3(0, 0.92, 0), 0.09, 8, THATCH, PI / 8.0)
	_loft(k, c + Vector3(0, 0.9, 0), 0.098, c + Vector3(0, 0.925, 0), 0.098, 8, Color("f4efe2"), PI / 8.0)
	# Stage (gallery) round the body with posts and a rail.
	_loft(k, c + Vector3(0, 0.3, 0), 0.25, c + Vector3(0, 0.32, 0), 0.25, 8, Color("7a5a3e"), PI / 8.0)
	for i: int in range(8):
		var a: float = PI / 8.0 + TAU * i / 8.0
		var p: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * 0.235
		k.box(p + Vector3(-0.006, 0.32, -0.006), p + Vector3(0.006, 0.39, 0.006), Color("f4efe2"))
		k.box(c + Vector3(-0.006, 0.0, -0.006) + Vector3(cos(a), 0, sin(a)) * 0.2, c + Vector3(0.006, 0.3, 0.006) + Vector3(cos(a), 0, sin(a)) * 0.2, Color("7a5a3e"))
	_loft(k, c + Vector3(0, 0.38, 0), 0.24, c + Vector3(0, 0.392, 0), 0.24, 8, Color("f4efe2"), PI / 8.0)
	# Door and windows (lit at night).
	k.box(c + Vector3(-0.035, 0.0, 0.15), c + Vector3(0.035, 0.1, 0.165), Color("2f6b5a"))
	for y: float in [0.5, 0.7]:
		var face: float = cos(PI / 8.0) * (0.15 - 0.06 * (y - 0.13) / 0.79) + 0.004
		_glowing(k, 1.0, func() -> void:
			k.rect(c + Vector3(0, y, face), Vector3(0, 0.07, 1).normalized(), Vector3.UP, 0.045, 0.06, Color("4f6f8c"))
		)
	# Cap: a rounded thatch hood, the windshaft poking out front.
	_lathe(k, c + Vector3(0, 0.925, 0), [Vector2(0.11, 0.0), Vector2(0.105, 0.05), Vector2(0.08, 0.1), Vector2(0.04, 0.135), Vector2(0.0, 0.145)], 8, [Color("4b4a46")])
	var hub: Vector3 = c + Vector3(0, 0.98, 0.15)
	_with(k, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c + Vector3(0, 0.98, 0.05)), func() -> void:
		k.cyl(Vector3.ZERO, 0.022, 0.022, 0.11, 6, Color("5b4a3a"))
	)
	k.blob(hub, 0.03, Color("5b4a3a"), 1.0)
	# Four lattice sails in an X, leaning back a touch.
	for i: int in range(4):
		var a: float = PI / 4.0 + i * PI / 2.0
		var basis := Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, -0.12)
		_with(k, Transform3D(basis, hub + Vector3(0, 0, 0.012)), func() -> void:
			k.box(Vector3(-0.011, 0.02, -0.008), Vector3(0.011, 0.5, 0.008), Color("6b4f3a"))
			k.box(Vector3(0.011, 0.11, -0.004), Vector3(0.095, 0.5, 0.0), SAIL)
			k.box(Vector3(0.095, 0.11, -0.009), Vector3(0.107, 0.5, 0.005), Color("c8553d"))
			for j: int in range(5):
				var y: float = 0.13 + j * 0.088
				k.box(Vector3(0.011, y, -0.008), Vector3(0.1, y + 0.012, 0.004), Color("c8553d"))
		)
	_flood(k, 0.0)
	_tree(k, Vector3(0.22, 0.03, -0.38), 0.85)
	_tree(k, Vector3(-0.42, 0.03, -0.42), 0.7)
	_bench(k, Vector3(0.05, 0.03, -0.03), true)
	return k


# --- Japan: five-storey pagoda and torii ------------------------------------------

func _pagoda() -> Variant:
	var k: Variant = Forge.Kit.new(202)
	_ground(k, GRAVEL)
	k.box(Vector3(-0.48, 0.03, -0.48), Vector3(-0.2, 0.04, -0.2), Color("6f9f4f"))
	k.box(Vector3(0.26, 0.03, 0.2), Vector3(0.48, 0.04, 0.48), Color("6f9f4f"))
	# Stepping-stone path from the torii.
	for i: int in range(4):
		var z: float = 0.42 - i * 0.07
		k.box(Vector3(-0.04, 0.03, z - 0.022), Vector3(0.04, 0.038, z + 0.022), Color("b9b2a3"))
	var c := Vector3(0.03, 0.03, -0.14)
	_flood(k, 0.45)
	k.box(c + Vector3(-0.2, 0.0, -0.2), c + Vector3(0.2, 0.045, 0.2), Color("bfb6a5"))
	var y: float = 0.045
	for storey: int in range(5):
		var half: float = 0.12 - storey * 0.014
		var h: float = 0.17 if storey == 0 else 0.135
		k.box(c + Vector3(-half, y, -half), c + Vector3(half, y + h, half), VERMILION)
		# White panel band and a dark doorway on the ground storey.
		k.box(c + Vector3(-half - 0.003, y + h * 0.35, -half - 0.003), c + Vector3(half + 0.003, y + h * 0.7, half + 0.003), Color("f4ecd8"))
		if storey == 0:
			_glowing(k, WINDOW, func() -> void:
				k.rect(c + Vector3(0, y + 0.065, half + 0.008), Vector3.BACK, Vector3.UP, 0.06, 0.11, Color("6b4a32"))
			)
		y += h
		_eave_roof(k, c + Vector3(0, y, 0), half + 0.085 - storey * 0.006, half * 0.9, 0.05, ROOF_GREY)
		y += 0.035
	# Sorin spire: rings on a mast, a jewel on top.
	k.cyl(c + Vector3(0, y, 0), 0.03, 0.025, 0.04, 6, ROOF_GREY)
	k.cyl(c + Vector3(0, y + 0.04, 0), 0.009, 0.007, 0.3, 6, Color("a8813e"))
	for i: int in range(7):
		k.cyl(c + Vector3(0, y + 0.07 + i * 0.03, 0), 0.026 - i * 0.002, 0.026 - i * 0.002, 0.01, 6, GOLD)
	k.blob(c + Vector3(0, y + 0.35, 0), 0.018, GOLD, 1.2)
	_flood(k, 0.35)
	# Torii gate at the front.
	var t := Vector3(0.0, 0.03, 0.36)
	for side: float in [-1.0, 1.0]:
		k.cyl(t + Vector3(0.17 * side, 0.0, 0), 0.022, 0.018, 0.4, 8, VERMILION)
		k.cyl(t + Vector3(0.17 * side, 0.0, 0), 0.026, 0.026, 0.04, 8, Color("2d2d2d"))
	k.box(t + Vector3(-0.22, 0.3, -0.014), t + Vector3(0.22, 0.33, 0.014), VERMILION)
	k.box(t + Vector3(-0.012, 0.33, -0.012), t + Vector3(0.012, 0.37, 0.012), VERMILION)
	for side: float in [-1.0, 1.0]:
		_with(k, Transform3D(Basis(Vector3.BACK, 0.16 * side), t + Vector3(0.0, 0.37, 0)), func() -> void:
			k.box(Vector3(-0.27 if side < 0.0 else 0.0, 0.0, -0.02), Vector3(0.0 if side < 0.0 else 0.27, 0.03, 0.02), VERMILION)
			k.box(Vector3(-0.28 if side < 0.0 else 0.0, 0.03, -0.024), Vector3(0.0 if side < 0.0 else 0.28, 0.05, 0.024), Color("2d2d2d"))
		)
	_flood(k, 0.0)
	# Stone lanterns.
	for side: float in [-1.0, 1.0]:
		var p := Vector3(0.3 * side, 0.03, 0.12)
		k.box(p + Vector3(-0.025, 0.0, -0.025), p + Vector3(0.025, 0.02, 0.025), Color("a9a296"))
		k.cyl(p + Vector3(0, 0.02, 0), 0.011, 0.011, 0.07, 6, Color("a9a296"))
		_glowing(k, LAMP, func() -> void:
			k.box(p + Vector3(-0.022, 0.09, -0.022), p + Vector3(0.022, 0.135, 0.022), LAMP_LIGHT)
		)
		_frustum(k, p + Vector3(0, 0.135, 0), Vector2(0.04, 0.04), p + Vector3(0, 0.17, 0), Vector2.ZERO, Color("a9a296"))
	# Cherry blossom and a pine.
	var cherry := Vector3(-0.36, 0.03, 0.3)
	k.cyl(cherry, 0.02, 0.014, 0.16, 5, Color("6b4a3a"))
	k.blob(cherry + Vector3(0, 0.2, 0), 0.1, Color("f3b5c6"))
	k.blob(cherry + Vector3(0.05, 0.26, -0.03), 0.07, Color("f8cfda"))
	k.blob(cherry + Vector3(-0.05, 0.23, 0.04), 0.06, Color("eea2b6"))
	_umbrella_pine(k, Vector3(0.38, 0.03, -0.38), 0.9)
	return k


## Square roof with wide eaves whose corners turn up, closed underneath.
static func _eave_roof(k: Variant, centre: Vector3, half: float, inner: float, rise: float, color: Color) -> void:
	var lift: float = 0.03
	var thick: float = 0.018
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var inside: Vector3 = centre + Vector3(0, rise * 0.4, 0)
	for i: int in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var oa: Vector3 = centre + Vector3(a.x * half, lift, a.y * half)
		var ob: Vector3 = centre + Vector3(b.x * half, lift, b.y * half)
		var om: Vector3 = centre + Vector3((a.x + b.x) * 0.5 * half, 0.0, (a.y + b.y) * 0.5 * half)
		var ia: Vector3 = centre + Vector3(a.x * inner, rise, a.y * inner)
		var ib: Vector3 = centre + Vector3(b.x * inner, rise, b.y * inner)
		var im: Vector3 = centre + Vector3((a.x + b.x) * 0.5 * inner, rise, (a.y + b.y) * 0.5 * inner)
		for tri: Array in [[oa, om, im], [oa, im, ia], [om, ob, ib], [om, ib, im]]:
			k.poly(tri, color, inside - Vector3(0, 0.2, 0))
		var down := Vector3(0, -thick, 0)
		for tri: Array in [[oa + down, om + down, im + down], [oa + down, im + down, ia + down], [om + down, ob + down, ib + down], [om + down, ib + down, im + down]]:
			k.poly(tri, Color("2f3338"), inside + Vector3(0, 0.3, 0))
		# Fascia between the two layers.
		k.poly([oa, om, om + down, oa + down], color, centre)
		k.poly([om, ob, ob + down, om + down], color, centre)
	k.box(centre + Vector3(-inner, rise - 0.001, -inner), centre + Vector3(inner, rise + 0.012, inner), color)


# --- Germany: Brandenburg Gate -----------------------------------------------------

func _brandenburg() -> Variant:
	var k: Variant = Forge.Kit.new(203)
	_ground(k, PAVING_WARM)
	for x: float in [-0.38, 0.38]:
		_tree(k, Vector3(x, 0.03, -0.38), 0.8)
	_lamp(k, Vector3(-0.3, 0.03, 0.3))
	_lamp(k, Vector3(0.3, 0.03, 0.3))
	_flood(k, 0.55)
	k.box(Vector3(-0.45, 0.03, -0.14), Vector3(0.45, 0.06, 0.12), Color("d9c9a6"))
	var xs: Array[float] = [-0.37, -0.22, -0.075, 0.075, 0.22, 0.37]
	for x: float in xs:
		for z: float in [-0.085, 0.07]:
			k.box(Vector3(x - 0.03, 0.06, z - 0.03), Vector3(x + 0.03, 0.08, z + 0.03), SANDSTONE)
			k.cyl(Vector3(x, 0.08, z), 0.024, 0.021, 0.33, 8, SANDSTONE)
			k.box(Vector3(x - 0.03, 0.41, z - 0.03), Vector3(x + 0.03, 0.43, z + 0.03), SANDSTONE)
		# Dividing walls between front and back columns.
		k.box(Vector3(x - 0.016, 0.06, -0.08), Vector3(x + 0.016, 0.41, 0.065), Color("dcc9a2"))
	# Entablature with triglyph marks, cornice, and the stepped attic.
	k.box(Vector3(-0.43, 0.43, -0.12), Vector3(0.43, 0.5, 0.1), SANDSTONE)
	for i: int in range(17):
		var x: float = -0.4 + i * 0.05
		k.rect(Vector3(x, 0.465, 0.104), Vector3.BACK, Vector3.UP, 0.012, 0.04, Color("c9b48a"))
	k.box(Vector3(-0.44, 0.5, -0.13), Vector3(0.44, 0.52, 0.11), Color("efe3c6"))
	k.box(Vector3(-0.3, 0.52, -0.1), Vector3(0.3, 0.56, 0.08), SANDSTONE)
	k.box(Vector3(-0.17, 0.56, -0.08), Vector3(0.17, 0.62, 0.06), SANDSTONE)
	k.box(Vector3(-0.175, 0.62, -0.085), Vector3(0.175, 0.632, 0.065), Color("efe3c6"))
	k.rect(Vector3(0.0, 0.59, 0.064), Vector3.BACK, Vector3.UP, 0.24, 0.035, Color("d8c7a2"))
	# Quadriga: four horses abreast, the chariot and Victoria with her standard.
	_flood(k, 0.45)
	var q := Vector3(0.0, 0.632, -0.01)
	for i: int in range(4):
		var x: float = -0.06 + i * 0.04
		k.box(q + Vector3(x - 0.011, 0.03, -0.01), q + Vector3(x + 0.011, 0.058, 0.06), COPPER)
		for lz: float in [0.0, 0.045]:
			k.box(q + Vector3(x - 0.006, 0.0, lz - 0.004), q + Vector3(x + 0.006, 0.03, lz + 0.006), COPPER_DARK)
		_with(k, Transform3D(Basis(Vector3.RIGHT, -0.6), q + Vector3(x, 0.05, 0.058)), func() -> void:
			k.box(Vector3(-0.008, 0.0, -0.01), Vector3(0.008, 0.045, 0.012), COPPER)
		)
	k.box(q + Vector3(-0.05, 0.0, -0.06), q + Vector3(0.05, 0.05, -0.015), COPPER_DARK)
	k.cyl(q + Vector3(0, 0.05, -0.04), 0.016, 0.012, 0.07, 6, COPPER)
	k.blob(q + Vector3(0, 0.13, -0.04), 0.014, COPPER, 1.0)
	for side: float in [-1.0, 1.0]:
		_two_sided(k, [q + Vector3(0.01 * side, 0.1, -0.05), q + Vector3(0.06 * side, 0.15, -0.06), q + Vector3(0.03 * side, 0.08, -0.05)], COPPER)
	k.box(q + Vector3(0.022, 0.06, -0.045), q + Vector3(0.03, 0.2, -0.037), COPPER_DARK)
	k.cyl(q + Vector3(0.026, 0.2, -0.041), 0.016, 0.016, 0.008, 6, COPPER)
	_flood(k, 0.0)
	return k


# --- Italy: Leaning Tower of Pisa --------------------------------------------------

func _pisa() -> Variant:
	var k: Variant = Forge.Kit.new(204)
	_ground(k, LAWN)
	k.box(Vector3(-0.5, 0.03, 0.3), Vector3(0.5, 0.036, 0.42), PAVING)
	k.box(Vector3(0.28, 0.03, -0.5), Vector3(0.38, 0.036, 0.3), PAVING)
	for z: float in [-0.4, -0.2, 0.0]:
		_cypress(k, Vector3(0.44, 0.03, z), 0.16)
	_bench(k, Vector3(-0.3, 0.036, 0.36), true)
	_lamp(k, Vector3(0.2, 0.036, 0.36))
	var base := Vector3(-0.09, 0.03, -0.04)
	_flood(k, 0.5)
	_lathe(k, base, [Vector2(0.21, 0.0), Vector2(0.21, 0.03), Vector2(0.0, 0.03)], 14, [GRANITE])
	var lean := Transform3D(Basis(Vector3.BACK, -deg_to_rad(7.0)), base + Vector3(0, 0.03, 0))
	_with(k, lean, func() -> void:
		var segments: int = 14
		# Ground storey: blind arcade on a solid drum.
		_lathe(k, Vector3.ZERO, [Vector2(0.145, -0.03), Vector2(0.145, 0.22), Vector2(0.0, 0.22)], segments, [MARBLE])
		for i: int in range(segments):
			var a: float = TAU * (i + 0.5) / segments
			var n := Vector3(cos(a), 0, sin(a))
			var right := Vector3(-sin(a), 0, cos(a))
			_decal(k, n * 0.141 + Vector3(0, 0.03, 0), right, n, _arch(0.042, 0.11), MARBLE_SHADE)
		var y: float = 0.22
		for level: int in range(7):
			var belfry: bool = level == 6
			var h: float = 0.16 if belfry else 0.13
			var core: float = 0.095 if belfry else 0.112
			var ring: float = 0.105 if belfry else 0.142
			_lathe(k, Vector3(0, y, 0), [Vector2(ring + 0.012, 0.0), Vector2(ring + 0.012, 0.018), Vector2(0.0, 0.018)], segments, [Color("faf7ef")])
			_lathe(k, Vector3(0, y + 0.018, 0), [Vector2(core, 0.0), Vector2(core, h - 0.018)], segments, [Color("cbbfa6") if not belfry else MARBLE])
			var columns: int = segments if not belfry else 8
			for i: int in range(columns):
				var a: float = TAU * i / columns
				var p := Vector3(cos(a), 0, sin(a)) * (ring - 0.004)
				k.box(p + Vector3(-0.007, y + 0.018, -0.007), p + Vector3(0.007, y + h, 0.007), MARBLE)
			if belfry:
				for i: int in range(6):
					var a: float = TAU * (i + 0.5) / 6.0
					var n := Vector3(cos(a), 0, sin(a))
					_glowing(k, WINDOW, func() -> void:
						_decal(k, n * (core - 0.004) + Vector3(0, y + 0.04, 0), Vector3(-sin(a), 0, cos(a)), n, _arch(0.04, 0.05), Color("8a7a62"))
					)
			y += h
		_lathe(k, Vector3(0, y, 0), [Vector2(0.12, 0.0), Vector2(0.12, 0.018), Vector2(0.1, 0.018), Vector2(0.06, 0.06), Vector2(0.0, 0.07)], segments, [Color("faf7ef")])
	)
	_flood(k, 0.0)
	return k


# --- UK: the clock tower -----------------------------------------------------------

func _bigben() -> Variant:
	var k: Variant = Forge.Kit.new(205)
	_ground(k, PAVING)
	k.box(Vector3(-0.47, 0.03, 0.06), Vector3(-0.02, 0.04, 0.47), LAWN)
	_tree(k, Vector3(-0.36, 0.04, 0.34), 0.85)
	_tree(k, Vector3(-0.14, 0.04, 0.36), 0.7)
	_lamp(k, Vector3(0.08, 0.03, 0.4))
	_lamp(k, Vector3(0.42, 0.03, 0.4))
	_bench(k, Vector3(0.25, 0.03, 0.4), true)
	_flood(k, 0.5)
	# Parliament wing behind: gothic windows, pinnacles, slate roof.
	k.box(Vector3(-0.47, 0.03, -0.44), Vector3(0.06, 0.3, -0.18), LIMESTONE)
	for i: int in range(7):
		var x: float = -0.42 + i * 0.07
		k.box(Vector3(x - 0.008, 0.03, -0.18), Vector3(x + 0.008, 0.36, -0.172), LIMESTONE_RIB)
		k.cyl(Vector3(x, 0.36, -0.176), 0.012, 0.0, 0.05, 4, LIMESTONE_RIB)
		if i < 6:
			for y: float in [0.08, 0.19]:
				_glowing(k, WINDOW, func() -> void:
					_decal(k, Vector3(x + 0.035, y, -0.18), Vector3.RIGHT, Vector3.BACK, _arch(0.03, 0.045, true), Color("5a6878"))
				)
	k.gable_roof(-0.48, 0.07, -0.45, -0.17, 0.3, 0.09, 0.014, SLATE)
	k.gable_ends(-0.47, 0.06, -0.44, -0.18, 0.3, 0.09, LIMESTONE)
	# The tower.
	var c := Vector3(0.2, 0.03, -0.02)
	var half: float = 0.105
	k.box(c + Vector3(-half, 0.0, -half), c + Vector3(half, 1.08, half), LIMESTONE)
	for side: int in range(4):
		var basis := Basis(Vector3.UP, side * PI / 2.0)
		_with(k, Transform3D(basis, c), func() -> void:
			for x: float in [-0.07, 0.0, 0.07]:
				k.box(Vector3(x - 0.007, 0.05, half), Vector3(x + 0.007, 1.06, half + 0.008), LIMESTONE_RIB)
			for y: float in [0.38, 0.72]:
				k.box(Vector3(-half - 0.004, y, -half - 0.004), Vector3(half + 0.004, y + 0.018, half + 0.004), LIMESTONE_RIB)
			for y: float in [0.2, 0.52, 0.86]:
				for x: float in [-0.035, 0.035]:
					_glowing(k, WINDOW, func() -> void:
						_decal(k, Vector3(x, y, half), Vector3.RIGHT, Vector3.BACK, _arch(0.03, 0.06, true), Color("5a6878"))
					)
		)
	# Clock stage: four glowing dials in gold frames.
	var stage: float = 0.13
	k.box(c + Vector3(-stage, 1.08, -stage), c + Vector3(stage, 1.42, stage), Color("e3c993"))
	k.box(c + Vector3(-stage - 0.006, 1.08, -stage - 0.006), c + Vector3(stage + 0.006, 1.1, stage + 0.006), LIMESTONE_RIB)
	k.box(c + Vector3(-stage - 0.006, 1.4, -stage - 0.006), c + Vector3(stage + 0.006, 1.425, stage + 0.006), LIMESTONE_RIB)
	for side: int in range(4):
		var a: float = side * PI / 2.0
		var n := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		var centre: Vector3 = c + Vector3(0, 1.25, 0) + n * stage
		_disc(k, centre + n * 0.003, n, 0.112, 16, GOLD)
		_glowing(k, LAMP, func() -> void:
			_disc(k, centre + n * 0.006, n, 0.094, 16, Color("fff4d2"))
		)
		# Hands at ten to two.
		_decal(k, centre, right, n, [Vector2(-0.006, 0.0), Vector2(0.006, 0.0), Vector2(0.006, 0.075), Vector2(-0.006, 0.075)], Color("2c2f33"), 0.01)
		_decal(k, centre, right, n, [Vector2(-0.004, -0.004), Vector2(0.004, 0.004), Vector2(-0.05, 0.035), Vector2(-0.056, 0.029)], Color("2c2f33"), 0.011)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = c + Vector3(corner.x * stage, 0, corner.y * stage)
		k.box(p + Vector3(-0.018, 1.08, -0.018), p + Vector3(0.018, 1.47, 0.018), LIMESTONE)
		_frustum(k, p + Vector3(0, 1.47, 0), Vector2(0.02, 0.02), p + Vector3(0, 1.55, 0), Vector2.ZERO, GOLD)
	# Belfry with open arches, then the steep spire.
	k.box(c + Vector3(-half - 0.01, 1.425, -half - 0.01), c + Vector3(half + 0.01, 1.6, half + 0.01), LIMESTONE)
	for side: int in range(4):
		var a: float = side * PI / 2.0
		var n := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		for x: float in [-0.045, 0.045]:
			_decal(k, c + Vector3(0, 1.45, 0) + n * (half + 0.01) + right * x, right, n, _arch(0.05, 0.07, true), Color("4a4036"))
	_frustum(k, c + Vector3(0, 1.6, 0), Vector2(0.125, 0.125), c + Vector3(0, 1.95, 0), Vector2(0.045, 0.045), SLATE)
	k.box(c + Vector3(-0.115, 1.66, -0.115), c + Vector3(0.115, 1.675, 0.115), GOLD)
	k.box(c + Vector3(-0.05, 1.95, -0.05), c + Vector3(0.05, 2.03, 0.05), GOLD)
	_frustum(k, c + Vector3(0, 2.03, 0), Vector2(0.04, 0.04), c + Vector3(0, 2.28, 0), Vector2.ZERO, SLATE)
	k.cyl(c + Vector3(0, 2.25, 0), 0.008, 0.0, 0.1, 4, GOLD)
	_flood(k, 0.0)
	return k


# --- France: Arc de Triomphe -------------------------------------------------------

func _arc() -> Variant:
	var k: Variant = Forge.Kit.new(206)
	_ground(k, Color("bfb8ab"))
	k.prism_y(_ngon(0.46, 16, PI / 16.0), 0.03, 0.036, PAVING)
	for corner: Vector2 in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		k.blob(Vector3(corner.x, 0.08, corner.y), 0.05, LEAF)
	for p: Vector2 in [Vector2(-0.38, 0.22), Vector2(0.38, 0.22), Vector2(-0.38, -0.22), Vector2(0.38, -0.22)]:
		_lamp(k, Vector3(p.x, 0.036, p.y))
	_flood(k, 0.6)
	var stone := Color("ece2ca")
	var w: float = 0.31
	var d: float = 0.16
	var opening: float = 0.12
	var spring: float = 0.38
	var top: float = 0.62
	# Piers either side of the great arch.
	k.box(Vector3(-w, 0.036, -d), Vector3(-opening, top, d), stone)
	k.box(Vector3(opening, 0.036, -d), Vector3(w, top, d), stone)
	# Over the arch: spandrels on both faces and the barrel vault inside.
	var steps: int = 8
	for i: int in range(steps):
		var a0: float = PI * i / steps
		var a1: float = PI * (i + 1) / steps
		var p0 := Vector2(cos(a0) * opening, spring + sin(a0) * opening)
		var p1 := Vector2(cos(a1) * opening, spring + sin(a1) * opening)
		for z: float in [d, -d]:
			var n: float = signf(z)
			k.poly([Vector3(p0.x, p0.y, z), Vector3(p1.x, p1.y, z), Vector3(p1.x, top, z), Vector3(p0.x, top, z)], stone, Vector3((p0.x + p1.x) * 0.5, top - 0.02, z - n * 0.05))
		k.poly([Vector3(p0.x, p0.y, -d), Vector3(p1.x, p1.y, -d), Vector3(p1.x, p1.y, d), Vector3(p0.x, p0.y, d)], Color("cfc3a8"), Vector3(0, top, 0))
	# Small side arches (blind) and relief panels on the piers.
	for side: float in [-1.0, 1.0]:
		_decal(k, Vector3(side * w, 0.036, 0), Vector3(0, 0, side), Vector3(side, 0, 0), _arch(0.11, 0.17), Color("bcae92"))
		for z: float in [d, -d]:
			_decal(k, Vector3(side * (w + opening) * 0.5, 0.12, z), Vector3(signf(z), 0, 0), Vector3(0, 0, signf(z)), [Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.18), Vector2(-0.07, 0.18)], Color("d9cdb1"))
	# Cornice, attic with its shields, and the top cornice.
	k.box(Vector3(-w - 0.012, top, -d - 0.012), Vector3(w + 0.012, top + 0.025, d + 0.012), Color("f6eedc"))
	k.box(Vector3(-w, top + 0.025, -d), Vector3(w, top + 0.13, d), stone)
	for i: int in range(9):
		var x: float = -0.26 + i * 0.065
		for z: float in [d, -d]:
			_decal(k, Vector3(x, top + 0.06, z), Vector3(signf(z), 0, 0), Vector3(0, 0, signf(z)), _ngon(0.018, 6, PI / 6.0), Color("d6c9ab"))
	k.box(Vector3(-w - 0.008, top + 0.13, -d - 0.008), Vector3(w + 0.008, top + 0.15, d + 0.008), Color("f6eedc"))
	_flood(k, 0.0)
	# The eternal flame under the arch.
	_glowing(k, LAMP, func() -> void:
		k.blob(Vector3(0, 0.05, 0), 0.02, Color("ffb347"), 1.3)
	)
	return k


# --- USA: Statue of Liberty --------------------------------------------------------

func _liberty() -> Variant:
	var k: Variant = Forge.Kit.new(207)
	_ground(k, LAWN)
	k.box(Vector3(-0.05, 0.03, 0.3), Vector3(0.05, 0.036, 0.5), PAVING)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_tree(k, Vector3(corner.x * 0.4, 0.03, corner.y * 0.4), 0.75)
	_flood(k, 0.35)
	# Star-shaped fort.
	var fort := Color("cdbf9f")
	k.prism_y(_ngon(0.29, 8, PI / 8.0), 0.03, 0.11, fort)
	for i: int in range(8):
		var a: float = TAU * i / 8.0
		k.prism_y([Vector2(cos(a - 0.32), sin(a - 0.32)) * 0.26, Vector2(cos(a), sin(a)) * 0.42, Vector2(cos(a + 0.32), sin(a + 0.32)) * 0.26], 0.03, 0.1, fort)
	# Granite pedestal.
	_flood(k, 0.45)
	k.box(Vector3(-0.165, 0.11, -0.165), Vector3(0.165, 0.2, 0.165), GRANITE_DARK)
	_frustum(k, Vector3(0, 0.2, 0), Vector2(0.135, 0.135), Vector3(0, 0.58, 0), Vector2(0.118, 0.118), GRANITE)
	k.box(Vector3(-0.128, 0.58, -0.128), Vector3(0.128, 0.61, 0.128), GRANITE_DARK)
	k.box(Vector3(-0.116, 0.61, -0.116), Vector3(0.116, 0.74, 0.116), GRANITE)
	for side: int in range(4):
		var a: float = side * PI / 2.0
		var n := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		_glowing(k, WINDOW, func() -> void:
			_decal(k, n * 0.116 + Vector3(0, 0.63, 0), right, n, [Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.085), Vector2(-0.07, 0.085)], Color("9d8f74"))
		)
		for x: float in [-0.035, 0.035]:
			_decal(k, n * 0.116 + Vector3(0, 0.63, 0) + right * x, right, n, [Vector2(-0.006, 0.0), Vector2(0.006, 0.0), Vector2(0.006, 0.085), Vector2(-0.006, 0.085)], GRANITE, 0.007)
	k.box(Vector3(-0.124, 0.74, -0.124), Vector3(0.124, 0.77, 0.124), GRANITE_DARK)
	# The copper figure.
	_flood(k, 0.6)
	var y0: float = 0.77
	_lathe(k, Vector3(0, y0, 0), [Vector2(0.088, 0.0), Vector2(0.095, 0.05), Vector2(0.085, 0.26), Vector2(0.072, 0.46), Vector2(0.06, 0.54), Vector2(0.03, 0.57), Vector2(0.0, 0.575)], 9, [COPPER, COPPER_DARK, COPPER])
	# Robe folds: a diagonal drape across the front.
	_with(k, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.0, y0 + 0.36, 0.07)), func() -> void:
		k.box(Vector3(-0.085, -0.016, -0.012), Vector3(0.085, 0.016, 0.012), COPPER_DARK)
	)
	k.cyl(Vector3(0, y0 + 0.56, 0), 0.022, 0.022, 0.04, 6, COPPER)
	var head := Vector3(0, y0 + 0.635, 0.004)
	k.blob(head, 0.045, COPPER, 1.05)
	k.cyl(head + Vector3(0, 0.012, 0), 0.05, 0.048, 0.022, 9, COPPER_DARK)
	for i: int in range(7):
		var a: float = deg_to_rad(-90.0 + i * 30.0)
		var dir := Vector3(sin(a), 0.42, cos(a)).normalized()
		_with(k, Transform3D(_aim(dir), head + Vector3(0, 0.024, 0) + dir * 0.04), func() -> void:
			k.cyl(Vector3.ZERO, 0.012, 0.0, 0.085, 3, COPPER)
		)
	# Raised right arm and the torch (her right is our left).
	var shoulder := Vector3(-0.055, y0 + 0.5, 0.0)
	var arm_dir := Vector3(-0.22, 1.0, 0.06).normalized()
	_with(k, Transform3D(_aim(arm_dir), shoulder), func() -> void:
		k.box(Vector3(-0.021, -0.02, -0.021), Vector3(0.021, 0.3, 0.021), COPPER)
		k.blob(Vector3(0, 0.31, 0), 0.03, COPPER, 1.0)
		k.cyl(Vector3(0, 0.31, 0), 0.02, 0.016, 0.07, 6, COPPER_DARK)
		k.cyl(Vector3(0, 0.38, 0), 0.026, 0.04, 0.03, 8, GOLD)
	)
	var flame: Vector3 = shoulder + arm_dir * 0.44
	_glowing(k, LAMP, func() -> void:
		k.blob(flame, 0.034, Color("ffbe4d"), 1.3)
		k.cyl(flame + Vector3(0, 0.02, 0), 0.02, 0.0, 0.05, 5, Color("ffd27a"))
	)
	# Left arm cradling the tablet.
	_with(k, Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0.085, y0 + 0.3, 0.03)), func() -> void:
		k.box(Vector3(-0.03, -0.065, -0.012), Vector3(0.03, 0.075, 0.016), COPPER_DARK)
	)
	k.box(Vector3(0.05, y0 + 0.3, -0.02), Vector3(0.09, y0 + 0.47, 0.03), COPPER)
	_flood(k, 0.0)
	return k


# --- Egypt: pyramids and the Sphinx ------------------------------------------------

func _pyramids() -> Variant:
	var k: Variant = Forge.Kit.new(208)
	_ground(k, SAND)
	k.blob(Vector3(0.34, 0.03, 0.2), 0.09, Color("e3c98f"), 0.35)
	k.blob(Vector3(-0.36, 0.03, 0.26), 0.08, Color("e3c98f"), 0.35)
	# The rocky plateau and a camel pair.
	k.box(Vector3(-0.47, 0.03, -0.47), Vector3(0.46, 0.05, 0.1), Color("dcc086"))
	_camel(k, Vector3(0.12, 0.03, 0.3), 0.4)
	_camel(k, Vector3(0.24, 0.03, 0.24), 0.2)
	_flood(k, 0.45)
	_pyramid(k, Vector3(-0.17, 0.05, -0.17), 0.28, 0.5)
	_pyramid(k, Vector3(0.27, 0.05, -0.28), 0.16, 0.29)
	_pyramid(k, Vector3(0.35, 0.05, 0.0), 0.085, 0.15)
	for x: float in [0.18, 0.28]:
		_frustum(k, Vector3(x, 0.05, 0.05), Vector2(0.035, 0.035), Vector3(x, 0.1, 0.05), Vector2.ZERO, PYRAMID)
	_with(k, Transform3D(Basis().scaled(Vector3(1.45, 1.45, 1.45)), Vector3(-0.14, 0.03, 0.24)), func() -> void:
		var s := Vector3.ZERO
		k.box(s + Vector3(-0.045, 0.0, -0.13), s + Vector3(0.045, 0.07, 0.04), SPHINX)
		k.box(s + Vector3(-0.04, 0.0, -0.15), s + Vector3(0.04, 0.06, -0.11), SPHINX)
		for x: float in [-0.04, 0.012]:
			k.box(s + Vector3(x, 0.0, 0.02), s + Vector3(x + 0.028, 0.024, 0.13), SPHINX)
		k.box(s + Vector3(-0.035, 0.0, 0.0), s + Vector3(0.035, 0.12, 0.06), SPHINX)
		_frustum(k, s + Vector3(0, 0.085, 0.015), Vector2(0.05, 0.03), s + Vector3(0, 0.185, 0.03), Vector2(0.032, 0.026), Color("e0c27e"))
		k.box(s + Vector3(-0.024, 0.11, 0.05), s + Vector3(0.024, 0.165, 0.075), SPHINX)
		k.box(s + Vector3(-0.026, 0.155, 0.04), s + Vector3(0.026, 0.19, 0.072), Color("e0c27e"))
	)
	_flood(k, 0.0)
	for p: Vector3 in [Vector3(-0.36, 0.03, 0.2), Vector3(0.06, 0.03, 0.2)]:
		_lamp(k, p, 0.12)
	_palm(k, Vector3(0.36, 0.03, 0.34), 0.22)
	_palm(k, Vector3(0.2, 0.03, 0.39), 0.17)
	_palm(k, Vector3(-0.38, 0.03, 0.38), 0.19)
	return k


static func _camel(k: Variant, at: Vector3, turn: float) -> void:
	var fur := Color("b98a52")
	_with(k, Transform3D(Basis(Vector3.UP, turn), at), func() -> void:
		for x: float in [-0.022, 0.022]:
			for z: float in [-0.006, 0.006]:
				k.box(Vector3(x - 0.004, 0.0, z - 0.004), Vector3(x + 0.004, 0.04, z + 0.004), fur)
		k.box(Vector3(-0.032, 0.04, -0.012), Vector3(0.032, 0.062, 0.012), fur)
		k.blob(Vector3(0.0, 0.068, 0.0), 0.016, fur, 1.0)
		k.box(Vector3(0.028, 0.05, -0.005), Vector3(0.04, 0.085, 0.005), fur)
		k.box(Vector3(0.034, 0.08, -0.006), Vector3(0.054, 0.092, 0.006), fur)
	)


static func _pyramid(k: Variant, c: Vector3, half: float, h: float) -> void:
	var cap: float = 0.82
	_frustum(k, c, Vector2(half, half), c + Vector3(0, h * cap, 0), Vector2(half, half) * (1.0 - cap), PYRAMID)
	_frustum(k, c + Vector3(0, h * cap, 0), Vector2(half, half) * (1.0 - cap), c + Vector3(0, h, 0), Vector2.ZERO, CAPSTONE)
	# A few courses catch the light.
	for f: float in [0.25, 0.5]:
		var y: float = h * f
		var e: float = half * (1.0 - f)
		_frustum(k, c + Vector3(0, y, 0), Vector2(e, e) + Vector2(0.004, 0.004), c + Vector3(0, y + 0.012, 0), Vector2(e, e) * (1.0 - 0.012 / (h * (1.0 - f))) + Vector2(0.004, 0.004), Color("c9a462"))


# --- Italy: Colosseum --------------------------------------------------------------

func _colosseum() -> Variant:
	var k: Variant = Forge.Kit.new(209)
	_ground(k, Color("d8cdb8"))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_umbrella_pine(k, Vector3(corner.x * 0.42, 0.03, corner.y * 0.41), 0.85)
	var a: float = 0.43
	var b: float = 0.34
	var n: int = 28
	var levels: Array[float] = [0.03, 0.17, 0.3, 0.43, 0.55]
	var inner: float = 0.8
	_flood(k, 0.5)
	var ellipse := func(t: float, s: float, y: float) -> Vector3:
		return Vector3(a * s * cos(t), y, b * s * sin(t))
	var tiers_of := func(i: int) -> int:
		# The broken side faces the front left: two storeys, stepping up at its ends.
		var mid: float = rad_to_deg(TAU * (i + 0.5) / n)
		if mid > 112.0 and mid < 205.0:
			return 2
		if mid > 98.0 and mid < 220.0:
			return 3
		return 4
	for i: int in range(n):
		var t0: float = TAU * i / n
		var t1: float = TAU * (i + 1) / n
		var tiers: int = tiers_of.call(i)
		var top: float = levels[tiers]
		var centre: Vector3 = ellipse.call((t0 + t1) * 0.5, 0.9, top * 0.5)
		var o0: Vector3 = ellipse.call(t0, 1.0, 0.0)
		var o1: Vector3 = ellipse.call(t1, 1.0, 0.0)
		var i0: Vector3 = ellipse.call(t0, inner, 0.0)
		var i1: Vector3 = ellipse.call(t1, inner, 0.0)
		var up := Vector3(0, 1, 0)
		var right: Vector3 = (o1 - o0).normalized()
		var out: Vector3 = up.cross(right).normalized()
		if out.dot(o0) < 0.0:
			out = -out
		for tier: int in range(tiers):
			var y0: float = levels[tier] if tier > 0 else 0.03
			var y1: float = levels[tier + 1]
			k.poly([o0 + up * y0, o1 + up * y0, o1 + up * y1, o0 + up * y1], TRAVERTINE, centre)
			var mid: Vector3 = (o0 + o1) * 0.5 + up * y0
			var width: float = (o1 - o0).length()
			if tier < 3:
				_glowing(k, WINDOW, func() -> void:
					_decal(k, mid, right, out, _arch(width * 0.56, (y1 - y0) * 0.5), ARCH_DARK)
				)
			elif i % 2 == 0:
				_decal(k, mid + up * 0.05, right, out, [Vector2(-0.012, 0.0), Vector2(0.012, 0.0), Vector2(0.012, 0.03), Vector2(-0.012, 0.03)], ARCH_DARK)
			if tier > 0:
				# Cornice: a lip that catches the light.
				var l0: Vector3 = ellipse.call(t0, 1.035, y0)
				var l1: Vector3 = ellipse.call(t1, 1.035, y0)
				k.poly([o0 + up * (y0 - 0.008), o1 + up * (y0 - 0.008), l1 - up * 0.008, l0 - up * 0.008], Color("efdfba"), centre)
				k.poly([l0 - up * 0.008, l1 - up * 0.008, l1 + up * 0.006, l0 + up * 0.006], Color("efdfba"), centre)
				k.poly([o0 + up * (y0 + 0.006), o1 + up * (y0 + 0.006), l1 + up * 0.006, l0 + up * 0.006], Color("efdfba"), centre - up)
		k.poly([i0 + up * top, i1 + up * top, i1 + up * 0.03, i0 + up * 0.03], TRAVERTINE_SHADE, centre)
		k.poly([o0 + up * top, o1 + up * top, i1 + up * top, i0 + up * top], Color("ecdcb5"), centre - up)
		# Exposed ends where the outer ring steps down.
		for end: int in [0, 1]:
			var neighbour: int = tiers_of.call((i - 1 + n) % n if end == 0 else (i + 1) % n)
			if neighbour < tiers:
				var low: float = levels[neighbour]
				var o: Vector3 = o0 if end == 0 else o1
				var e: Vector3 = i0 if end == 0 else i1
				k.poly([o + up * low, e + up * low, e + up * top, o + up * top], TRAVERTINE_SHADE, centre)
	# The inner arcade ring shows above the broken side.
	for i: int in range(n):
		if tiers_of.call(i) > 2:
			continue
		var t0: float = TAU * i / n
		var t1: float = TAU * (i + 1) / n
		var o0: Vector3 = ellipse.call(t0, inner, 0.3)
		var o1: Vector3 = ellipse.call(t1, inner, 0.3)
		var centre: Vector3 = ellipse.call((t0 + t1) * 0.5, 0.6, 0.3)
		k.poly([o0, o1, o1 + Vector3(0, 0.08, 0), o0 + Vector3(0, 0.08, 0)], TRAVERTINE, centre)
		var right: Vector3 = (o1 - o0).normalized()
		var out: Vector3 = Vector3.UP.cross(right).normalized()
		if out.dot(o0) < 0.0:
			out = -out
		_decal(k, (o0 + o1) * 0.5, right, out, _arch((o1 - o0).length() * 0.5, 0.035), ARCH_DARK)
	_flood(k, 0.25)
	# Seating bowl, arena floor and the exposed underground walls.
	var bowl: Array = [Vector2(inner, 0.38), Vector2(0.68, 0.24), Vector2(0.56, 0.1)]
	for j: int in range(bowl.size() - 1):
		var p: Vector2 = bowl[j]
		var q: Vector2 = bowl[j + 1]
		for i: int in range(n):
			var t0: float = TAU * i / n
			var t1: float = TAU * (i + 1) / n
			var top: float = minf(p.y, levels[tiers_of.call(i)] - 0.02) if j == 0 else p.y
			k.poly([ellipse.call(t0, p.x, top), ellipse.call(t1, p.x, top), ellipse.call(t1, q.x, q.y), ellipse.call(t0, q.x, q.y)], Color("c9ae84") if j == 0 else Color("bfa278"), Vector3(0, -1, 0))
	var floor_points: Array = []
	for i: int in range(n):
		floor_points.append(ellipse.call(TAU * i / n, 0.56, 0.1))
	k.poly(floor_points, Color("8f7759"), Vector3(0, 0, 0))
	k.box(Vector3(-0.2, 0.1, -0.03), Vector3(0.02, 0.105, 0.11), Color("dcc59a"))
	for z: float in [-0.1, -0.05, 0.0, 0.05, 0.1]:
		k.box(Vector3(0.03, 0.1, z - 0.006), Vector3(0.2, 0.125, z + 0.006), TRAVERTINE_SHADE)
	_flood(k, 0.0)
	return k


# --- Russia: onion domes -----------------------------------------------------------

func _basil() -> Variant:
	var k: Variant = Forge.Kit.new(210)
	_ground(k, Color("c9b9a6"))
	for x: float in [-0.42, 0.42]:
		_lamp(k, Vector3(x, 0.03, 0.42))
	_flood(k, 0.5)
	var red := Color("b9493a")
	var white := Color("f4ede0")
	k.box(Vector3(-0.38, 0.03, -0.38), Vector3(0.38, 0.06, 0.36), Color("e6dccb"))
	k.box(Vector3(-0.385, 0.06, -0.385), Vector3(0.385, 0.072, 0.365), white)
	# Central tower: octagon, drum and a tall patterned tent roof.
	var c := Vector3(0, 0.072, -0.02)
	_loft(k, c, 0.12, c + Vector3(0, 0.36, 0), 0.12, 8, red, PI / 8.0)
	_loft(k, c + Vector3(0, 0.36, 0), 0.128, c + Vector3(0, 0.38, 0), 0.128, 8, white, PI / 8.0)
	_loft(k, c + Vector3(0, 0.38, 0), 0.1, c + Vector3(0, 0.54, 0), 0.085, 8, red, PI / 8.0)
	_loft(k, c + Vector3(0, 0.54, 0), 0.1, c + Vector3(0, 0.56, 0), 0.1, 8, white, PI / 8.0)
	_lathe(k, c + Vector3(0, 0.56, 0), [Vector2(0.1, 0.0), Vector2(0.06, 0.22), Vector2(0.0, 0.44)], 8, [Color("4f8f5a"), Color("f2c94c")], 0, PI / 8.0)
	for i: int in range(8):
		var a: float = PI / 8.0 + TAU * (i + 0.5) / 8.0
		var nrm := Vector3(cos(a), 0, sin(a))
		_glowing(k, WINDOW, func() -> void:
			_decal(k, c + nrm * 0.111 + Vector3(0, 0.15, 0), Vector3(-sin(a), 0, cos(a)), nrm, _arch(0.035, 0.05), Color("5a6878"))
		)
	_onion(k, c + Vector3(0, 0.98, 0), 0.045, 0.11, [GOLD])
	# Four big chapels with famous striped and spiralled domes, four small between.
	var domes: Array = [[Color("2f8a57"), Color("f2c94c")], [Color("c8453a"), white], [Color("2f5fa8"), white], [Color("f2c94c"), Color("2f8a57")]]
	for i: int in range(4):
		var a: float = PI / 2.0 + i * PI / 2.0
		var p: Vector3 = Vector3(cos(a) * 0.24, 0.072, sin(a) * 0.24 - 0.02)
		_loft(k, p, 0.08, p + Vector3(0, 0.26, 0), 0.08, 8, red, PI / 8.0)
		_loft(k, p + Vector3(0, 0.26, 0), 0.087, p + Vector3(0, 0.28, 0), 0.087, 8, white, PI / 8.0)
		_loft(k, p + Vector3(0, 0.28, 0), 0.058, p + Vector3(0, 0.36, 0), 0.055, 8, red, PI / 8.0)
		_onion(k, p + Vector3(0, 0.36, 0), 0.105, 0.22, domes[i], 1 if i % 2 == 0 else 0)
		var front := Vector3(cos(a), 0, sin(a))
		_glowing(k, WINDOW, func() -> void:
			_decal(k, p + front * 0.074 + Vector3(0, 0.1, 0), Vector3(-sin(a), 0, cos(a)), front, _arch(0.04, 0.06), Color("5a6878"))
		)
	for i: int in range(4):
		var a: float = PI / 4.0 + i * PI / 2.0
		var p: Vector3 = Vector3(cos(a) * 0.29, 0.072, sin(a) * 0.29 - 0.02)
		_loft(k, p, 0.055, p + Vector3(0, 0.2, 0), 0.055, 8, red, PI / 8.0)
		_loft(k, p + Vector3(0, 0.2, 0), 0.038, p + Vector3(0, 0.25, 0), 0.035, 8, white, PI / 8.0)
		_onion(k, p + Vector3(0, 0.25, 0), 0.065, 0.14, [GOLD, Color("2f8a57")] if i % 2 == 0 else [Color("2f8a57"), white], 1)
	_flood(k, 0.0)
	return k


static func _onion(k: Variant, base: Vector3, radius: float, height: float, colors: Array, twist: int = 0) -> void:
	var r: float = radius
	var h: float = height
	_lathe(k, base, [Vector2(0.6 * r, 0.0), Vector2(0.95 * r, 0.14 * h), Vector2(r, 0.3 * h), Vector2(0.86 * r, 0.5 * h),
		Vector2(0.55 * r, 0.67 * h), Vector2(0.24 * r, 0.82 * h), Vector2(0.08 * r, 0.93 * h), Vector2(0.0, h)], 8, colors, twist)
	k.cyl(base + Vector3(0, h * 0.93, 0), 0.006, 0.0, h * 0.3, 4, GOLD)


# --- Brazil: the Redeemer on his hill ----------------------------------------------

func _redeemer() -> Variant:
	var k: Variant = Forge.Kit.new(211)
	_ground(k, LAWN_DARK)
	var forest := Color("5e9a4c")
	var forest_high := Color("4f8a42")
	var rock := Color("a49d8f")
	_loft(k, Vector3(0.0, 0.03, 0.01), 0.47, Vector3(0.02, 0.2, -0.02), 0.36, 9, forest, 0.1)
	_loft(k, Vector3(0.02, 0.2, -0.02), 0.36, Vector3(0.0, 0.34, -0.04), 0.22, 9, forest_high, 0.1)
	_loft(k, Vector3(0.0, 0.34, -0.04), 0.22, Vector3(-0.01, 0.4, -0.05), 0.13, 9, rock, 0.1)
	# Granite cliffs breaking through the forest, tree clumps on the slopes.
	for p: Vector3 in [Vector3(0.2, 0.24, -0.18), Vector3(-0.22, 0.2, -0.16), Vector3(0.15, 0.3, 0.1), Vector3(-0.08, 0.32, -0.22)]:
		k.blob(p, 0.09, rock, 0.75)
	for i: int in range(9):
		var a: float = TAU * i / 9.0 + 0.4
		var r: float = 0.37 + 0.03 * sin(i * 2.3)
		k.blob(Vector3(cos(a) * r, 0.11 + 0.03 * cos(i * 1.7), sin(a) * r), 0.075, LEAF if i % 2 == 0 else HEDGE)
	# Summit terrace and the pedestal.
	var top := Vector3(-0.01, 0.4, -0.05)
	k.box(top + Vector3(-0.13, 0.0, -0.12), top + Vector3(0.13, 0.03, 0.13), PAVING)
	k.box(top + Vector3(-0.13, 0.03, 0.12), top + Vector3(0.13, 0.05, 0.13), Color("f4efe2"))
	for x: float in [-0.1, 0.1]:
		_lamp(k, top + Vector3(x, 0.03, 0.09), 0.08)
	_flood(k, 0.7)
	var white := Color("eeeae0")
	k.box(top + Vector3(-0.055, 0.03, -0.055), top + Vector3(0.055, 0.17, 0.055), Color("dcd5c3"))
	k.box(top + Vector3(-0.06, 0.15, -0.06), top + Vector3(0.06, 0.17, 0.06), white)
	var y0: Vector3 = top + Vector3(0, 0.17, 0)
	_with(k, Transform3D(Basis().scaled(Vector3(1.3, 1.3, 1.3)), y0), func() -> void:
		_lathe(k, Vector3.ZERO, [Vector2(0.05, 0.0), Vector2(0.056, 0.04), Vector2(0.042, 0.24), Vector2(0.05, 0.36), Vector2(0.034, 0.4), Vector2(0.0, 0.405)], 8, [white, Color("e2ddcf")])
		# Arms wide open, sleeves draping below them.
		var shoulder_y: float = 0.355
		k.box(Vector3(-0.25, shoulder_y - 0.022, -0.02), Vector3(0.25, shoulder_y + 0.018, 0.02), white)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(0.25 * side - 0.012, shoulder_y - 0.028, -0.024), Vector3(0.25 * side + 0.012, shoulder_y + 0.008, 0.024), white)
			var drape: Array = [Vector2(0.03 * side, shoulder_y - 0.02), Vector2(0.17 * side, shoulder_y - 0.02), Vector2(0.06 * side, shoulder_y - 0.16)]
			if side < 0.0:
				drape.reverse()
			_prism_z(k, drape, -0.014, 0.014, Color("e2ddcf"))
		k.cyl(Vector3(0, 0.4, 0), 0.016, 0.016, 0.02, 6, white)
		k.blob(Vector3(0, 0.445, 0.004), 0.032, white, 1.1)
	)
	_flood(k, 0.0)
	return k


# --- India: Taj Mahal --------------------------------------------------------------

func _taj() -> Variant:
	var k: Variant = Forge.Kit.new(212)
	_ground(k, LAWN)
	# Garden causeway with the reflecting pool and rows of cypress.
	k.box(Vector3(-0.1, 0.03, 0.13), Vector3(-0.045, 0.04, 0.5), Color("c98a6a"))
	k.box(Vector3(0.045, 0.03, 0.13), Vector3(0.1, 0.04, 0.5), Color("c98a6a"))
	k.box(Vector3(-0.045, 0.0, 0.13), Vector3(0.045, 0.033, 0.5), WATER_DEEP)
	for z: float in [0.19, 0.28, 0.37, 0.46]:
		for x: float in [-0.15, 0.15]:
			_cypress(k, Vector3(x, 0.03, z), 0.13)
	for x: float in [-0.36, 0.36]:
		k.box(Vector3(x - 0.08, 0.03, 0.2), Vector3(x + 0.08, 0.04, 0.42), Color("6fa84f"))
	var c := Vector3(0, 0.0, -0.17)
	_flood(k, 0.35)
	k.box(c + Vector3(-0.3, 0.03, -0.29), c + Vector3(0.3, 0.09, 0.3), MARBLE)
	k.box(c + Vector3(-0.305, 0.085, -0.295), c + Vector3(0.305, 0.095, 0.305), Color("ece4d2"))
	# Main hall: a chamfered square with a great arch on every side.
	var s: float = 0.17
	var ch: float = 0.055
	var hall: Array = [Vector2(-s + ch, -s), Vector2(s - ch, -s), Vector2(s, -s + ch), Vector2(s, s - ch), Vector2(s - ch, s), Vector2(-s + ch, s), Vector2(-s, s - ch), Vector2(-s, -s + ch)]
	var footprint: Array = []
	for p: Vector2 in hall:
		footprint.append(p + Vector2(c.x, c.z))
	k.prism_y(footprint, 0.095, 0.4, MARBLE)
	for side: int in range(4):
		var a: float = side * PI / 2.0
		var nrm := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		_with(k, Transform3D(Basis(Vector3.UP, a), c), func() -> void:
			k.box(Vector3(-0.075, 0.095, s - 0.004), Vector3(0.075, 0.43, s + 0.012), MARBLE)
		)
		_decal(k, c + nrm * (s + 0.012) + Vector3(0, 0.12, 0), right, nrm, _arch(0.1, 0.17, true), MARBLE_SHADE)
		_glowing(k, WINDOW, func() -> void:
			_decal(k, c + nrm * (s + 0.012) + Vector3(0, 0.125, 0), right, nrm, _arch(0.06, 0.1, true), Color("9b8f7a"), 0.007)
		)
	for side: int in range(4):
		var a: float = PI / 4.0 + side * PI / 2.0
		var nrm := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		var centre: Vector3 = c + nrm * ((2.0 * s - ch) / sqrt(2.0))
		for y: float in [0.13, 0.27]:
			_decal(k, centre + Vector3(0, y, 0), right, nrm, _arch(0.04, 0.05, true), MARBLE_SHADE)
	# Drum, the onion dome and its finial.
	_flood(k, 0.42)
	k.cyl(c + Vector3(0, 0.4, 0), 0.088, 0.088, 0.06, 12, MARBLE)
	_lathe(k, c + Vector3(0, 0.46, 0), [Vector2(0.088, 0.0), Vector2(0.112, 0.03), Vector2(0.128, 0.08), Vector2(0.13, 0.12), Vector2(0.118, 0.17),
		Vector2(0.092, 0.215), Vector2(0.056, 0.25), Vector2(0.022, 0.278), Vector2(0.0, 0.292)], 12, [Color("faf7f0"), Color("f1ece1")])
	k.cyl(c + Vector3(0, 0.74, 0), 0.007, 0.004, 0.1, 5, GOLD)
	k.blob(c + Vector3(0, 0.79, 0), 0.012, GOLD, 1.0)
	# Four chattris on the roof.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = c + Vector3(corner.x * 0.115, 0.4, corner.y * 0.115)
		k.cyl(p, 0.032, 0.032, 0.05, 6, MARBLE)
		_lathe(k, p + Vector3(0, 0.05, 0), [Vector2(0.036, 0.0), Vector2(0.036, 0.02), Vector2(0.018, 0.045), Vector2(0.0, 0.055)], 6, [Color("faf7f0")])
	# Minarets at the plinth corners.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = c + Vector3(corner.x * 0.27, 0.095, corner.y * 0.27)
		k.cyl(p, 0.026, 0.02, 0.52, 8, MARBLE)
		for y: float in [0.18, 0.36]:
			k.cyl(p + Vector3(0, y, 0), 0.036, 0.036, 0.014, 8, Color("ece4d2"))
		k.cyl(p + Vector3(0, 0.52, 0), 0.03, 0.03, 0.012, 6, Color("ece4d2"))
		_lathe(k, p + Vector3(0, 0.532, 0), [Vector2(0.028, 0.0), Vector2(0.026, 0.022), Vector2(0.012, 0.042), Vector2(0.0, 0.05)], 6, [Color("faf7f0")])
	_flood(k, 0.0)
	return k


# --- Australia: the harbour opera house --------------------------------------------

func _opera() -> Variant:
	var k: Variant = Forge.Kit.new(213)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.018, 0.5), WATER)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.4, 0.03, 0.42), PAVING)
	k.box(Vector3(0.4, 0.0, -0.5), Vector3(0.41, 0.032, 0.43), Color("bfb6a6"))
	k.box(Vector3(-0.5, 0.0, 0.42), Vector3(0.41, 0.032, 0.43), Color("bfb6a6"))
	for x: float in [-0.46, 0.37]:
		_lamp(k, Vector3(x, 0.03, 0.39), 0.14)
	_flood(k, 0.35)
	# Granite podium with the grand stairs at the landward end.
	k.box(Vector3(-0.4, 0.03, -0.36), Vector3(0.36, 0.13, 0.37), PODIUM)
	k.box(Vector3(-0.405, 0.12, -0.365), Vector3(0.365, 0.135, 0.375), Color("dcb69c"))
	for i: int in range(3):
		k.box(Vector3(-0.48 + i * 0.025, 0.03, -0.3), Vector3(-0.4, 0.06 + i * 0.03, 0.3), Color("d9b39a"))
	_flood(k, 0.6)
	# Main hall shells (bigger, behind) and the smaller hall in front.
	_shell(k, Vector3(0.08, 0.135, -0.13), 1.0, 0.17, 0.24, 0.64, 0.18)
	_shell(k, Vector3(-0.13, 0.135, -0.13), 1.0, 0.15, 0.18, 0.5, 0.14)
	_shell(k, Vector3(-0.3, 0.135, -0.13), -1.0, 0.12, 0.1, 0.3, 0.08)
	_shell(k, Vector3(0.06, 0.135, 0.21), 1.0, 0.13, 0.2, 0.48, 0.15)
	_shell(k, Vector3(-0.12, 0.135, 0.21), 1.0, 0.115, 0.15, 0.38, 0.11)
	_shell(k, Vector3(-0.28, 0.135, 0.21), -1.0, 0.095, 0.08, 0.24, 0.06)
	_flood(k, 0.0)
	return k


## One shell: ribs fan from the ground behind and beside `foot` up to a tip that leans
## out over the mouth (towards `dir` on x). Two whites alternate rib by rib; the
## mouth is bronze glass that glows amber at night.
static func _shell(k: Variant, foot: Vector3, dir: float, w: float, l: float, h: float, o: float) -> void:
	var ribs: int = 8
	var steps: int = 6
	var tip: Vector3 = foot + Vector3(o * dir, h, 0.0)
	var grid: Array = []
	for i: int in range(ribs + 1):
		var phi: float = lerpf(-PI / 2.0, PI / 2.0, float(i) / ribs)
		var g: Vector3 = foot + Vector3(-cos(phi) * l * dir, 0.0, sin(phi) * w)
		var c: Vector3 = foot + Vector3((-cos(phi) * l * 1.05 + o * 0.1) * dir, h * 0.92, sin(phi) * w * 1.12)
		var row: Array = []
		for j: int in range(steps + 1):
			var t: float = float(j) / steps
			row.append(g.lerp(c, t).lerp(c.lerp(tip, t), t))
		grid.append(row)
	var inside: Vector3 = foot + Vector3(-l * 0.35 * dir, h * 0.3, 0.0)
	for i: int in range(ribs):
		for j: int in range(steps):
			var points: Array = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			if j == steps - 1:
				points = [grid[i][j], grid[i + 1][j], tip]
			var centroid := Vector3.ZERO
			for p: Vector3 in points:
				centroid += p
			centroid /= points.size()
			k.poly(points, SHELL_A if i % 2 == 0 else SHELL_B, inside)
			k.poly(points, SHELL_IN, centroid + (centroid - inside).normalized() * 0.2)
	var saved_kind: float = k.kind
	var saved_seed: float = k.seed
	# Always lit (a lamp glow), so no pane of the mouth ever stays dark.
	k.kind = LAMP
	for j: int in range(steps):
		k.seed = k.rng.randf()
		var points: Array = [grid[0][j], grid[ribs][j], grid[ribs][j + 1], grid[0][j + 1]]
		if j == steps - 1:
			points = [grid[0][j], grid[ribs][j], tip]
		k.poly(points, BRONZE_GLASS, foot + Vector3(-l * dir, h * 0.2, 0.0))
	k.kind = saved_kind
	k.seed = saved_seed


# --- France: the iron tower --------------------------------------------------------

func _eiffel() -> Variant:
	var k: Variant = Forge.Kit.new(214)
	_ground(k, LAWN)
	k.box(Vector3(-0.46, 0.03, -0.46), Vector3(0.46, 0.036, 0.46), GRAVEL)
	k.box(Vector3(-0.08, 0.03, 0.46), Vector3(0.08, 0.036, 0.5), GRAVEL)
	for x: float in [-0.47, 0.47]:
		for z: float in [-0.2, 0.0, 0.2]:
			k.blob(Vector3(x, 0.06, z), 0.03, HEDGE, 1.0)
	_flood(k, 0.8)
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	# Stone piers and the four splayed legs up to the first floor.
	for s: Vector2 in corners:
		k.box(Vector3(s.x * 0.34 - 0.09, 0.036, s.y * 0.34 - 0.09), Vector3(s.x * 0.34 + 0.09, 0.06, s.y * 0.34 + 0.09), Color("c9bba0"))
		_frustum(k, Vector3(s.x * 0.34, 0.06, s.y * 0.34), Vector2(0.072, 0.072), Vector3(s.x * 0.2, 0.47, s.y * 0.2), Vector2(0.05, 0.05), IRON)
		# Bracing rings round each leg.
		for y: float in [0.16, 0.32]:
			var t: float = (y - 0.06) / 0.41
			var centre := Vector3(s.x * lerpf(0.34, 0.2, t), y, s.y * lerpf(0.34, 0.2, t))
			var half: float = lerpf(0.072, 0.05, t)
			k.box(centre + Vector3(-half - 0.004, -0.008, -half - 0.004), centre + Vector3(half + 0.004, 0.008, half + 0.004), IRON_DARK)
	# Arches between the legs on all four sides.
	for side: int in range(4):
		_with(k, Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO), func() -> void:
			var steps: int = 8
			for i: int in range(steps):
				var a0: float = PI * i / steps
				var a1: float = PI * (i + 1) / steps
				var ring: Array = []
				for a: float in [a0, a1]:
					ring.append(Vector3(cos(a) * 0.25, 0.08 + sin(a) * 0.3, 0.0))
				for a: float in [a1, a0]:
					ring.append(Vector3(cos(a) * 0.27, 0.11 + sin(a) * 0.3, 0.0))
				var outer: Array = []
				var back: Array = []
				for p: Vector3 in ring:
					var z: float = 0.3 - (p.y - 0.08) * 0.32
					outer.append(Vector3(p.x, p.y, z))
					back.append(Vector3(p.x, p.y, z - 0.025))
				var centre := Vector3.ZERO
				for p: Vector3 in outer + back:
					centre += p
				centre /= 8.0
				k.poly(outer, IRON, centre)
				k.poly(back, IRON_DARK, centre)
				k.poly([outer[0], outer[1], back[1], back[0]], IRON_DARK, centre)
				k.poly([outer[3], outer[2], back[2], back[3]], IRON, centre)
		)
	# First floor, second-stage legs, second floor.
	k.box(Vector3(-0.25, 0.45, -0.25), Vector3(0.25, 0.53, 0.25), IRON_DARK)
	k.box(Vector3(-0.255, 0.53, -0.255), Vector3(0.255, 0.55, 0.255), IRON)
	for s: Vector2 in corners:
		_frustum(k, Vector3(s.x * 0.165, 0.55, s.y * 0.165), Vector2(0.048, 0.048), Vector3(s.x * 0.088, 0.98, s.y * 0.088), Vector2(0.032, 0.032), IRON)
	_frustum(k, Vector3(0, 0.55, 0), Vector2(0.12, 0.12), Vector3(0, 0.98, 0), Vector2(0.06, 0.06), IRON_DARK)
	k.box(Vector3(-0.14, 0.96, -0.14), Vector3(0.14, 1.03, 0.14), IRON_DARK)
	k.box(Vector3(-0.145, 1.03, -0.145), Vector3(0.145, 1.045, 0.145), IRON)
	# Upper shaft: four corner girders round a darker core, with rings.
	for s: Vector2 in corners:
		_frustum(k, Vector3(s.x * 0.075, 1.045, s.y * 0.075), Vector2(0.024, 0.024), Vector3(s.x * 0.018, 2.0, s.y * 0.018), Vector2(0.012, 0.012), IRON)
	_frustum(k, Vector3(0, 1.045, 0), Vector2(0.065, 0.065), Vector3(0, 2.0, 0), Vector2(0.016, 0.016), IRON_DARK)
	for y: float in [1.3, 1.58, 1.82]:
		var t: float = (y - 1.045) / 0.955
		var e: float = lerpf(0.075, 0.018, t) + lerpf(0.026, 0.014, t)
		k.box(Vector3(-e, y, -e), Vector3(e, y + 0.02, e), IRON)
	k.box(Vector3(-0.04, 2.0, -0.04), Vector3(0.04, 2.08, 0.04), IRON_DARK)
	k.box(Vector3(-0.045, 2.08, -0.045), Vector3(0.045, 2.095, 0.045), IRON)
	k.cyl(Vector3(0, 2.095, 0), 0.02, 0.012, 0.05, 6, IRON)
	k.cyl(Vector3(0, 2.145, 0), 0.007, 0.004, 0.2, 4, Color("c8c4bc"))
	_flood(k, 0.0)
	_glowing(k, LAMP, func() -> void:
		k.blob(Vector3(0, 2.115, 0), 0.016, Color("ffe7a8"), 1.0)
	)
	return k
