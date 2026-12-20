extends SceneTree
## Builds the city's modern toy-style models procedurally and saves them under
## res://models/modern/. Run it after changing a model, then commit the output:
##
##   Godot --headless --path . --script res://scripts/model_forge.gd
##
## Buildings are one vertex-coloured surface each (one draw per MultiMesh) using the
## shared toy material: windows carry a glow kind and seed in UV, repaintable parts a
## palette group in UV2 (see models/modern/toy.gdshader). Every building fits one cell,
## front facing +Z, standing on y = 0. Vehicles and residents are small part scenes
## (named primitives) that ToyMesh bakes and recolours by part name at runtime.

const OUT: String = "res://models/modern/"
const MATERIAL: String = "res://models/modern/toy_material.tres"

# Fixed colours (sRGB). Groups in the shader repaint walls, roofs and doors per lot.
const LAWN := Color("8cc063")
const LAWN_DARK := Color("79b155")
const HEDGE := Color("4f8f3a")
const LEAF := Color("5f9f45")
const LEAF_LIGHT := Color("8cbf5a")
const TRUNK := Color("8a6242")
const PAVING := Color("e2dccf")
const CONCRETE := Color("cfc9bd")
const PATH := Color("d9ccb4")
const GRAVEL := Color("c9c3b5")
const TRIM := Color("fbf8f0")
const GLASS := Color("4f6f8c")
const GLASS_LIGHT := Color("a9d3e3")
const DECK := Color("a87a55")
const STUMP := Color("8d7f70")
const BRICK := Color("b5533c")
const TIMBER := Color("b98a5e")
const CHARCOAL := Color("4a5058")
const ROOF_DARK := Color("3f454c")
const ROOF_FLAT := Color("9aa09e")
const METAL := Color("c3c9ce")
const STEEL := Color("8a96a3")
const SOLAR := Color("2f4b7a")
const WATER := Color("5fa8c9")
const SHOP_GREEN := Color("2f6b5a")
const SHOP_NAVY := Color("2f4f7f")
const CREAM := Color("f6ecd2")
const SIGN_GOLD := Color("edc76a")
const RED := Color("c8553d")
const TEAL := Color("4fa6a8")

# Paint groups (see the shader's PALETTE).
const WEATHERBOARD: int = 1
const BRICKWORK: int = 2
const RENDER: int = 3
const AUS_ROOF: int = 4
const DOOR: int = 5
const UK_ROOF: int = 6
const ACCENT: int = 7

# Glow kinds.
const HOME: float = 1.0
const SHOP: float = 2.0
const LAMP: float = 3.0


class Kit:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	var xf := Transform3D.IDENTITY
	var kind: float = 0.0
	var seed: float = 0.0
	var group: int = 0
	var rng := RandomNumberGenerator.new()

	func _init(salt: int) -> void:
		rng.seed = salt

	func triangles() -> int:
		return idx.size() / 3

	## A convex polygon, faced away from `inside` (any point inside the solid).
	func poly(points: Array, color: Color, inside: Vector3) -> void:
		var p: Array[Vector3] = []
		for q: Vector3 in points:
			p.append(xf * q)
		var centre_in: Vector3 = xf * inside
		var n := Vector3.ZERO
		var centroid := Vector3.ZERO
		for i: int in range(p.size()):
			var a: Vector3 = p[i]
			var b: Vector3 = p[(i + 1) % p.size()]
			n.x += (a.y - b.y) * (a.z + b.z)
			n.y += (a.z - b.z) * (a.x + b.x)
			n.z += (a.x - b.x) * (a.y + b.y)
			centroid += a
		if n.length() < 0.0000001:
			return
		n = n.normalized()
		centroid /= p.size()
		if n.dot(centroid - centre_in) < 0.0:
			p.reverse()
			n = -n
		var base: int = verts.size()
		for q: Vector3 in p:
			verts.append(q)
			norms.append(n)
			cols.append(color)
			uvs.append(Vector2(kind, seed))
			uv2s.append(Vector2(group, 0.0))
		# Counter-clockwise seen from outside; Godot's front faces wind clockwise.
		for i: int in range(1, p.size() - 1):
			idx.append(base)
			idx.append(base + i + 1)
			idx.append(base + i)

	## Axis-aligned box from `a` (min) to `b` (max). The bottom is left out by default.
	func box(a: Vector3, b: Vector3, color: Color, top: Variant = null, bottom: bool = false) -> void:
		var c: Vector3 = (a + b) * 0.5
		# An explicit top colour is never repainted by the wall's paint group.
		var saved: int = group
		if top != null:
			group = 0
		poly([Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], color if top == null else top, c)
		group = saved
		if bottom:
			poly([Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], color, c)
		poly([Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], color, c)
		poly([Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)], color, c)
		poly([Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)], color, c)
		poly([Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)], color, c)

	## A convex (z, y) profile swept along x from x0 to x1, with end caps.
	func extrude_x(profile: Array, x0: float, x1: float, color: Color, caps: bool = true, cap_color: Variant = null) -> void:
		var centroid := Vector2.ZERO
		for q: Vector2 in profile:
			centroid += q
		centroid /= profile.size()
		var inside := Vector3((x0 + x1) * 0.5, centroid.y, centroid.x)
		for i: int in range(profile.size()):
			var a: Vector2 = profile[i]
			var b: Vector2 = profile[(i + 1) % profile.size()]
			poly([Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)], color, inside)
		if caps:
			var cc: Color = color if cap_color == null else cap_color
			for x: float in [x0, x1]:
				var cap: Array = []
				for q: Vector2 in profile:
					cap.append(Vector3(x, q.y, q.x))
				poly(cap, cc, inside)

	## A convex (x, z) footprint raised from y0 to y1, with a top.
	func prism_y(footprint: Array, y0: float, y1: float, color: Color, top: Variant = null) -> void:
		var centroid := Vector2.ZERO
		for q: Vector2 in footprint:
			centroid += q
		centroid /= footprint.size()
		var inside := Vector3(centroid.x, (y0 + y1) * 0.5, centroid.y)
		for i: int in range(footprint.size()):
			var a: Vector2 = footprint[i]
			var b: Vector2 = footprint[(i + 1) % footprint.size()]
			poly([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)], color, inside)
		var cap: Array = []
		for q: Vector2 in footprint:
			cap.append(Vector3(q.x, y1, q.y))
		var saved: int = group
		if top != null:
			group = 0
		poly(cap, color if top == null else top, inside)
		group = saved

	## Upright frustum (cylinder when r1 == r0, cone when r1 == 0).
	func cyl(base: Vector3, r0: float, r1: float, h: float, segments: int, color: Color, top: Variant = null) -> void:
		var inside: Vector3 = base + Vector3(0.0, h * 0.5, 0.0)
		for i: int in range(segments):
			var a0: float = TAU * i / segments
			var a1: float = TAU * (i + 1) / segments
			var p0: Vector3 = base + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var p1: Vector3 = base + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			var q0: Vector3 = base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
			var q1: Vector3 = base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
			if r1 > 0.0001:
				poly([p0, p1, q1, q0], color, inside)
			else:
				poly([p0, p1, q0], color, inside)
		if r1 > 0.0001:
			var cap: Array = []
			for i: int in range(segments):
				var a: float = TAU * i / segments
				cap.append(base + Vector3(cos(a) * r1, h, sin(a) * r1))
			var saved: int = group
			if top != null:
				group = 0
			poly(cap, color if top == null else top, inside)
			group = saved

	## Faceted low-poly ball (icosahedron), squashed by `squash` in y.
	func blob(centre: Vector3, r: float, color: Color, squash: float = 0.85) -> void:
		var t: float = (1.0 + sqrt(5.0)) / 2.0
		var raw: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
		var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
			[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
		var points: Array[Vector3] = []
		for v: Vector3 in raw:
			var u: Vector3 = v.normalized() * r
			points.append(centre + Vector3(u.x, u.y * squash, u.z))
		for f: Array in faces:
			poly([points[f[0]], points[f[1]], points[f[2]]], color, centre)

	## Flat rectangle centred at `c`, facing `n`, `u` its up direction.
	func rect(c: Vector3, n: Vector3, u: Vector3, w: float, h: float, color: Color) -> void:
		var r: Vector3 = u.cross(n).normalized() * (w * 0.5)
		var v: Vector3 = u * (h * 0.5)
		poly([c - r - v, c + r - v, c + r + v, c - r + v], color, c - n)

	## A window on a wall: optional trim frame and a glass pane that can light at night.
	func window(c: Vector3, n: Vector3, w: float, h: float, glow: float = HOME, frame: Variant = TRIM, glass: Color = GLASS) -> void:
		var saved: int = group
		group = 0
		if frame != null:
			rect(c + n * 0.006, n, Vector3.UP, w + 0.028, h + 0.028, frame)
		kind = glow
		seed = rng.randf()
		rect(c + n * 0.012, n, Vector3.UP, w, h, glass)
		kind = 0.0
		seed = 0.0
		group = saved

	## Two sloped slabs meeting at a ridge along x; eaves at y, ridge at y + h.
	func gable_roof(x0: float, x1: float, z0: float, z1: float, y: float, h: float, thick: float, color: Color) -> void:
		var zc: float = (z0 + z1) * 0.5
		extrude_x([Vector2(z1, y), Vector2(zc, y + h), Vector2(zc, y + h + thick), Vector2(z1, y + thick)], x0, x1, color)
		extrude_x([Vector2(z0, y), Vector2(zc, y + h), Vector2(zc, y + h + thick), Vector2(z0, y + thick)], x0, x1, color)

	## Wall triangles closing a gable roof at both x ends.
	func gable_ends(x0: float, x1: float, z0: float, z1: float, y: float, h: float, color: Color) -> void:
		var zc: float = (z0 + z1) * 0.5
		var inside := Vector3((x0 + x1) * 0.5, y, zc)
		for x: float in [x0, x1]:
			poly([Vector3(x, y, z0), Vector3(x, y, z1), Vector3(x, y + h, zc)], color, inside)

	## Hip roof over a rectangle, ridge along its longer side.
	func hip_roof(x0: float, x1: float, z0: float, z1: float, y: float, h: float, color: Color) -> void:
		var inside := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
		var top: float = y + h
		if x1 - x0 >= z1 - z0:
			var d: float = (z1 - z0) * 0.5
			var zc: float = (z0 + z1) * 0.5
			var r0 := Vector3(x0 + d, top, zc)
			var r1 := Vector3(x1 - d, top, zc)
			poly([Vector3(x0, y, z1), Vector3(x1, y, z1), r1, r0], color, inside)
			poly([Vector3(x0, y, z0), Vector3(x1, y, z0), r1, r0], color, inside)
			poly([Vector3(x1, y, z0), Vector3(x1, y, z1), r1], color, inside)
			poly([Vector3(x0, y, z0), Vector3(x0, y, z1), r0], color, inside)
		else:
			var d: float = (x1 - x0) * 0.5
			var xc: float = (x0 + x1) * 0.5
			var r0 := Vector3(xc, top, z0 + d)
			var r1 := Vector3(xc, top, z1 - d)
			poly([Vector3(x1, y, z0), Vector3(x1, y, z1), r1, r0], color, inside)
			poly([Vector3(x0, y, z0), Vector3(x0, y, z1), r1, r0], color, inside)
			poly([Vector3(x0, y, z1), Vector3(x1, y, z1), r1], color, inside)
			poly([Vector3(x0, y, z0), Vector3(x1, y, z0), r0], color, inside)

	func tree(at: Vector3, size: float, color: Color = LEAF) -> void:
		cyl(at, 0.022 * size, 0.016 * size, 0.13 * size, 5, TRUNK)
		blob(at + Vector3(0.0, 0.19 * size, 0.0), 0.105 * size, color)
		blob(at + Vector3(0.035 * size, 0.26 * size, -0.02 * size), 0.07 * size, LEAF_LIGHT)

	func commit(material: Material) -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		return mesh


var _material: Material
var _report: Array[String] = []


func _init() -> void:
	_material = load(MATERIAL)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save_building("house_a", "HouseA", _house_a())
	_save_building("house_b", "HouseB", _house_b())
	_save_building("house_c", "HouseC", _house_c())
	_save_building("house_d", "HouseD", _house_d())
	_save_building("corner_shop", "CornerShop", _corner_shop())
	_save_building("power_station", "PowerStation", _power_station())
	_save_building("water_station", "WaterStation", _water_station())
	_save_props()
	for line: String in _report:
		print(line)
	quit()


func _save_building(file: String, node_name: String, kit: Kit) -> void:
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
	_save_stable(scene, OUT + file + ".tscn")
	root.free()
	_report.append("%s: %d triangles, %s" % [file, kit.triangles(), mesh.get_aabb()])


# --- Homes ------------------------------------------------------------------------

## A: Australian weatherboard bungalow. Hip roof, front veranda, picket fence, lawn,
## driveway, a small tree, a rainwater tank and a Hills hoist out the back.
func _house_a() -> Kit:
	var k := Kit.new(11)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), LAWN)
	k.box(Vector3(0.3, 0.03, -0.12), Vector3(0.46, 0.036, 0.5), CONCRETE)
	k.box(Vector3(-0.1, 0.03, 0.31), Vector3(-0.02, 0.036, 0.5), PATH)
	# Stumps and body.
	k.box(Vector3(-0.335, 0.03, -0.315), Vector3(0.275, 0.07, 0.15), STUMP)
	k.group = WEATHERBOARD
	k.box(Vector3(-0.32, 0.07, -0.3), Vector3(0.26, 0.33, 0.14), CREAM)
	k.group = 0
	# Weatherboard lines catch the light on the front.
	for y: float in [0.13, 0.19, 0.25]:
		k.box(Vector3(-0.322, y, 0.139), Vector3(0.262, y + 0.006, 0.144), CREAM)
	k.group = AUS_ROOF
	k.hip_roof(-0.37, 0.31, -0.35, 0.19, 0.33, 0.18, RED)
	# Veranda: deck, posts, rail and a skillion roof.
	k.group = 0
	k.box(Vector3(-0.32, 0.03, 0.14), Vector3(0.26, 0.075, 0.32), DECK)
	for x: float in [-0.305, -0.13, 0.07, 0.245]:
		k.box(Vector3(x - 0.012, 0.075, 0.298), Vector3(x + 0.012, 0.29, 0.322), TRIM)
	k.box(Vector3(-0.305, 0.13, 0.304), Vector3(-0.13, 0.142, 0.316), TRIM)
	k.box(Vector3(0.0, 0.13, 0.304), Vector3(0.245, 0.142, 0.316), TRIM)
	k.group = AUS_ROOF
	k.extrude_x([Vector2(0.14, 0.318), Vector2(0.345, 0.27), Vector2(0.345, 0.288), Vector2(0.14, 0.338)], -0.345, 0.285, RED)
	k.group = DOOR
	k.rect(Vector3(-0.06, 0.16, 0.146), Vector3.BACK, Vector3.UP, 0.075, 0.17, RED)
	k.group = 0
	k.window(Vector3(-0.22, 0.2, 0.14), Vector3.BACK, 0.13, 0.11)
	k.window(Vector3(0.13, 0.2, 0.14), Vector3.BACK, 0.13, 0.11)
	k.window(Vector3(0.26, 0.2, -0.12), Vector3.RIGHT, 0.12, 0.1)
	k.window(Vector3(-0.32, 0.2, -0.12), Vector3.LEFT, 0.12, 0.1)
	k.window(Vector3(-0.15, 0.2, -0.3), Vector3.FORWARD, 0.11, 0.1)
	k.window(Vector3(0.1, 0.2, -0.3), Vector3.FORWARD, 0.11, 0.1)
	k.box(Vector3(0.08, 0.36, -0.2), Vector3(0.15, 0.54, -0.13), BRICK, CHARCOAL)
	# Picket fence with a gate gap at the path and the driveway.
	for span: Vector2 in [Vector2(-0.48, -0.11), Vector2(-0.01, 0.29)]:
		k.box(Vector3(span.x, 0.065, 0.455), Vector3(span.y, 0.077, 0.467), TRIM)
		var x: float = span.x + 0.01
		while x < span.y - 0.005:
			k.box(Vector3(x - 0.008, 0.03, 0.452), Vector3(x + 0.008, 0.11, 0.47), TRIM)
			x += 0.048
	k.tree(Vector3(-0.39, 0.03, 0.33), 1.0)
	k.blob(Vector3(0.18, 0.06, 0.37), 0.045, HEDGE)
	k.blob(Vector3(-0.24, 0.06, 0.37), 0.04, HEDGE)
	# Back yard: rainwater tank and a rotary clothesline.
	k.cyl(Vector3(0.36, 0.03, -0.36), 0.065, 0.065, 0.16, 8, Color("b7c4bd"), Color("9fb0a8"))
	k.box(Vector3(-0.27, 0.03, -0.43), Vector3(-0.258, 0.24, -0.418), METAL)
	k.box(Vector3(-0.37, 0.235, -0.43), Vector3(-0.158, 0.243, -0.418), METAL)
	k.box(Vector3(-0.27, 0.235, -0.48), Vector3(-0.258, 0.243, -0.37), METAL)
	return k


## B: UK two-storey brick semi-detached pair: bay windows, chimney stack, slate roof,
## low front wall with a hedge, and wheelie bins.
func _house_b() -> Kit:
	var k := Kit.new(23)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), LAWN)
	k.box(Vector3(-0.11, 0.03, 0.14), Vector3(0.11, 0.036, 0.5), PATH)
	k.group = BRICKWORK
	k.box(Vector3(-0.42, 0.03, -0.26), Vector3(0.42, 0.6, 0.14), BRICK)
	k.gable_ends(-0.42, 0.42, -0.26, 0.14, 0.6, 0.19, BRICK)
	k.group = 0
	# White string course between the floors.
	k.box(Vector3(-0.426, 0.318, -0.266), Vector3(0.426, 0.332, 0.146), TRIM)
	k.group = UK_ROOF
	k.gable_roof(-0.445, 0.445, -0.3, 0.18, 0.585, 0.205, 0.022, CHARCOAL)
	k.group = BRICKWORK
	k.box(Vector3(-0.055, 0.66, -0.1), Vector3(0.055, 0.9, -0.02), BRICK)
	k.group = 0
	k.box(Vector3(-0.062, 0.9, -0.107), Vector3(0.062, 0.915, -0.013), TRIM)
	for x: float in [-0.028, 0.028]:
		k.cyl(Vector3(x, 0.915, -0.06), 0.014, 0.012, 0.04, 6, Color("c4643f"))
	for side: float in [-1.0, 1.0]:
		var bx: float = 0.24 * side
		# Angled bay with a lead roof and three panes.
		k.group = BRICKWORK
		k.prism_y([Vector2(bx - 0.11, 0.14), Vector2(bx + 0.11, 0.14), Vector2(bx + 0.075, 0.225), Vector2(bx - 0.075, 0.225)], 0.03, 0.29, BRICK)
		k.group = 0
		k.prism_y([Vector2(bx - 0.12, 0.135), Vector2(bx + 0.12, 0.135), Vector2(bx + 0.082, 0.235), Vector2(bx - 0.082, 0.235)], 0.29, 0.315, Color("6a737c"))
		k.window(Vector3(bx, 0.17, 0.225), Vector3.BACK, 0.12, 0.13)
		k.window(Vector3(bx + 0.0925, 0.17, 0.1825), Vector3(0.085, 0.0, 0.035).normalized(), 0.05, 0.12, HOME, null)
		k.window(Vector3(bx - 0.0925, 0.17, 0.1825), Vector3(-0.085, 0.0, 0.035).normalized(), 0.05, 0.12, HOME, null)
		# Door by the party wall with a small canopy.
		k.group = DOOR
		k.rect(Vector3(0.075 * side, 0.135, 0.146), Vector3.BACK, Vector3.UP, 0.07, 0.19, RED)
		k.group = 0
		k.box(Vector3(0.075 * side - 0.055, 0.245, 0.14), Vector3(0.075 * side + 0.055, 0.258, 0.2), TRIM)
		k.window(Vector3(0.25 * side, 0.46, 0.14), Vector3.BACK, 0.14, 0.13)
		k.window(Vector3(0.08 * side, 0.46, 0.14), Vector3.BACK, 0.07, 0.12)
		k.window(Vector3(0.42 * side, 0.46, -0.06), Vector3.RIGHT * side, 0.1, 0.12)
		k.window(Vector3(0.25 * side, 0.18, -0.26), Vector3.FORWARD, 0.13, 0.12)
		k.window(Vector3(0.25 * side, 0.46, -0.26), Vector3.FORWARD, 0.13, 0.12)
		# Low brick wall, hedge, bins.
		var w0: float = 0.12 if side > 0.0 else -0.48
		var w1: float = 0.48 if side > 0.0 else -0.12
		k.box(Vector3(w0, 0.03, 0.44), Vector3(w1, 0.085, 0.475), Color("a54a36"), TRIM)
		k.box(Vector3(w0 + 0.01, 0.03, 0.37), Vector3(w1 - 0.01, 0.12, 0.43), HEDGE)
		k.box(Vector3(0.14 * side - 0.022, 0.03, 0.29), Vector3(0.14 * side + 0.022, 0.1, 0.33), Color("3f7f4f") if side > 0.0 else Color("3e5f8a"))
		k.tree(Vector3(0.34 * side, 0.03, -0.38), 0.95)
	return k


## C: modern three-storey townhouse row: three units with balconies, full-height
## glazing, garages and alternating skillion roofs.
func _house_c() -> Kit:
	var k := Kit.new(37)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), PAVING)
	k.box(Vector3(-0.48, 0.03, 0.36), Vector3(0.48, 0.045, 0.48), LAWN_DARK)
	k.box(Vector3(-0.48, 0.03, -0.48), Vector3(0.48, 0.045, -0.34), LAWN_DARK)
	var units: Array = [[-0.42, -0.14, 0.12], [-0.14, 0.14, 0.16], [0.14, 0.42, 0.12]]
	var storey: float = 0.3
	for u: int in range(3):
		var x0: float = units[u][0]
		var x1: float = units[u][1]
		var zf: float = units[u][2]
		var zb: float = -0.3
		var xc: float = (x0 + x1) * 0.5
		var rising_back: bool = u != 1
		var y_front: float = 0.93 if rising_back else 1.06
		var y_back: float = 1.06 if rising_back else 0.93
		if u == 1:
			k.group = 0
			var timber: Color = TIMBER
			k.extrude_x([Vector2(zb, 0.03), Vector2(zf, 0.03), Vector2(zf, y_front), Vector2(zb, y_back)], x0, x1, timber)
		else:
			k.group = RENDER
			k.extrude_x([Vector2(zb, 0.03), Vector2(zf, 0.03), Vector2(zf, y_front), Vector2(zb, y_back)], x0, x1, TRIM)
		k.group = 0
		# Skillion roof slab with a small overhang.
		var dy: float = (y_back - y_front) / (zf - zb)
		var zf2: float = zf + 0.035
		var zb2: float = zb - 0.035
		var yf2: float = y_front - dy * 0.035
		var yb2: float = y_back + dy * 0.035
		k.extrude_x([Vector2(zb2, yb2), Vector2(zf2, yf2), Vector2(zf2, yf2 + 0.025), Vector2(zb2, yb2 + 0.025)], x0 - 0.01, x1 + 0.01, ROOF_DARK)
		# Ground floor: garage and front door.
		k.rect(Vector3(xc - 0.035, 0.12, zf + 0.005), Vector3.BACK, Vector3.UP, 0.15, 0.17, Color("9aa1a8"))
		k.group = DOOR
		k.rect(Vector3(xc + 0.09, 0.125, zf + 0.005), Vector3.BACK, Vector3.UP, 0.055, 0.18, CHARCOAL)
		k.group = 0
		# Level 2: balcony and glazing. Level 3: tall window.
		k.window(Vector3(xc, 0.33 + 0.13, zf), Vector3.BACK, 0.2, 0.2, HOME, CHARCOAL)
		k.box(Vector3(x0 + 0.015, 0.33, zf), Vector3(x1 - 0.015, 0.35, zf + 0.085), TRIM)
		k.box(Vector3(x0 + 0.015, 0.35, zf + 0.075), Vector3(x1 - 0.015, 0.43, zf + 0.085), GLASS_LIGHT)
		k.window(Vector3(xc, 0.63 + 0.13, zf), Vector3.BACK, 0.2, 0.19, HOME, CHARCOAL)
		k.box(Vector3(x0 + 0.03, 0.03, zf + 0.12), Vector3(x0 + 0.1, 0.08, zf + 0.19), CHARCOAL)
		k.blob(Vector3(x0 + 0.065, 0.1, zf + 0.155), 0.045, HEDGE)
		for level: int in range(3):
			k.window(Vector3(xc, 0.18 + level * storey, zb), Vector3.FORWARD, 0.14, 0.14)
	# Fins between units, end-wall windows.
	for x: float in [-0.14, 0.14]:
		k.box(Vector3(x - 0.012, 0.03, 0.12), Vector3(x + 0.012, 1.0, 0.2), CHARCOAL)
	for level: int in range(3):
		k.window(Vector3(0.42, 0.18 + level * storey, -0.09), Vector3.RIGHT, 0.1, 0.14)
		k.window(Vector3(-0.42, 0.18 + level * storey, -0.09), Vector3.LEFT, 0.1, 0.14)
	k.tree(Vector3(0.4, 0.03, 0.42), 0.75)
	return k


## D: six-storey apartment block: glazed lobby, balconies on every floor, an accent
## column and a rooftop garden with a pergola.
func _house_d() -> Kit:
	var k := Kit.new(41)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), PAVING)
	var x0: float = -0.4
	var x1: float = 0.4
	var z0: float = -0.36
	var z1: float = 0.27
	var lobby: float = 0.3
	var storey: float = 0.235
	var top: float = lobby + storey * 5.0
	# Lobby: recessed glass box under the body.
	k.box(Vector3(x0 + 0.02, 0.03, z0 + 0.02), Vector3(x1 - 0.02, lobby, z1 - 0.03), CHARCOAL)
	for x: float in [-0.26, 0.0, 0.26]:
		k.window(Vector3(x, 0.16, z1 - 0.03), Vector3.BACK, 0.22, 0.2, SHOP, null)
	k.box(Vector3(-0.14, 0.268, z1 - 0.03), Vector3(0.14, 0.282, z1 + 0.1), TRIM)
	k.group = RENDER
	k.box(Vector3(x0, lobby, z0), Vector3(x1, top, z1), TRIM, ROOF_FLAT)
	k.group = ACCENT
	k.box(Vector3(-0.06, lobby, z1), Vector3(0.06, top + 0.06, z1 + 0.015), TEAL)
	k.group = 0
	for level: int in range(5):
		var y: float = lobby + storey * level
		k.box(Vector3(x0 - 0.006, y, z0 - 0.006), Vector3(x1 + 0.006, y + 0.014, z1 + 0.006), Color("e9e5dc"))
		var wy: float = y + 0.115
		k.window(Vector3(0.0, wy, z1 + 0.015), Vector3.BACK, 0.06, 0.15, HOME, null)
		for side: float in [-1.0, 1.0]:
			var bx: float = 0.235 * side
			k.window(Vector3(bx, wy, z1), Vector3.BACK, 0.22, 0.16, HOME, CHARCOAL)
			k.box(Vector3(bx - 0.135, y, z1), Vector3(bx + 0.135, y + 0.018, z1 + 0.085), Color("e9e5dc"))
			k.box(Vector3(bx - 0.135, y + 0.018, z1 + 0.077), Vector3(bx + 0.135, y + 0.09, z1 + 0.085), GLASS_LIGHT)
			for z: float in [-0.22, -0.02, 0.15]:
				k.window(Vector3(0.4 * side, wy, z), Vector3.RIGHT * side, 0.1, 0.15)
		for x: float in [-0.26, 0.0, 0.26]:
			k.window(Vector3(x, wy, z0), Vector3.FORWARD, 0.14, 0.15)
	# Parapet.
	var p: float = 0.025
	k.box(Vector3(x0, top, z1 - p), Vector3(x1, top + 0.05, z1), TRIM)
	k.box(Vector3(x0, top, z0), Vector3(x1, top + 0.05, z0 + p), TRIM)
	k.box(Vector3(x0, top, z0 + p), Vector3(x0 + p, top + 0.05, z1 - p), TRIM)
	k.box(Vector3(x1 - p, top, z0 + p), Vector3(x1, top + 0.05, z1 - p), TRIM)
	# Rooftop garden, plant room and a pergola over a deck.
	k.box(Vector3(-0.35, top, -0.31), Vector3(-0.06, top + 0.045, -0.02), Color("8a6a4e"), LAWN)
	k.blob(Vector3(-0.28, top + 0.07, -0.24), 0.05, HEDGE)
	k.blob(Vector3(-0.14, top + 0.065, -0.1), 0.045, LEAF_LIGHT)
	k.tree(Vector3(-0.2, top + 0.045, -0.2), 0.75)
	k.box(Vector3(0.1, top, -0.31), Vector3(0.34, top + 0.12, -0.13), METAL, Color("aab1b7"))
	k.box(Vector3(0.05, top, 0.0), Vector3(0.35, top + 0.012, 0.22), DECK)
	for corner: Vector2 in [Vector2(0.07, 0.02), Vector2(0.33, 0.02), Vector2(0.07, 0.2), Vector2(0.33, 0.2)]:
		k.box(Vector3(corner.x - 0.009, top, corner.y - 0.009), Vector3(corner.x + 0.009, top + 0.13, corner.y + 0.009), TIMBER)
	for z: float in [0.03, 0.08, 0.13, 0.18]:
		k.box(Vector3(0.055, top + 0.13, z - 0.008), Vector3(0.345, top + 0.142, z + 0.008), TIMBER)
	# Street planters.
	for x: float in [-0.4, 0.4]:
		k.box(Vector3(x - 0.05, 0.03, 0.36), Vector3(x + 0.05, 0.08, 0.46), CHARCOAL, LAWN)
		k.tree(Vector3(x, 0.08, 0.41), 0.75)
	return k


# --- Commerce and services ------------------------------------------------------------

## Corner high-street block: a café with a striped awning and street tables on one
## side, a small grocer with produce crates on the other, flats above.
func _corner_shop() -> Kit:
	var k := Kit.new(53)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), PAVING)
	var x0: float = -0.43
	var x1: float = 0.43
	var z0: float = -0.36
	var z1: float = 0.1
	k.group = BRICKWORK
	k.box(Vector3(x0, 0.33, z0), Vector3(x1, 0.64, z1), BRICK, ROOF_FLAT)
	k.group = 0
	k.box(Vector3(x0, 0.03, z0), Vector3(x1, 0.33, z1), CREAM)
	k.box(Vector3(x0 - 0.006, 0.32, z0 - 0.006), Vector3(x1 + 0.006, 0.338, z1 + 0.006), TRIM)
	# Parapet with a cornice.
	k.box(Vector3(x0 - 0.008, 0.64, z0 - 0.008), Vector3(x1 + 0.008, 0.66, z1 + 0.008), TRIM)
	k.box(Vector3(x0, 0.66, z1 - 0.025), Vector3(x1, 0.7, z1), TRIM)
	# Two shopfronts: café (green) left, grocer (navy) right.
	var fronts: Array = [[-0.43, 0.0, SHOP_GREEN, CREAM], [0.0, 0.43, SHOP_NAVY, SIGN_GOLD]]
	for f: int in range(2):
		var a: float = fronts[f][0]
		var b: float = fronts[f][1]
		var paint: Color = fronts[f][2]
		var stripe: Color = fronts[f][3]
		var c: float = (a + b) * 0.5
		k.box(Vector3(a + 0.01, 0.03, z1), Vector3(b - 0.01, 0.3, z1 + 0.012), paint)
		k.window(Vector3(c - 0.04, 0.16, z1 + 0.012), Vector3.BACK, 0.26, 0.19, SHOP, null)
		k.rect(Vector3(c + 0.145, 0.14, z1 + 0.018), Vector3.BACK, Vector3.UP, 0.06, 0.2, CHARCOAL)
		# Sign board, lit at night.
		k.kind = LAMP
		k.box(Vector3(a + 0.03, 0.345, z1), Vector3(b - 0.03, 0.4, z1 + 0.02), paint)
		k.kind = 0.0
		k.box(Vector3(c - 0.1, 0.36, z1 + 0.02), Vector3(c + 0.1, 0.385, z1 + 0.026), stripe)
		# Striped awning.
		var segments: int = 6
		for s: int in range(segments):
			var sa: float = a + 0.02 + (b - a - 0.04) * s / segments
			var sb: float = a + 0.02 + (b - a - 0.04) * (s + 1) / segments
			var color: Color = stripe if s % 2 == 0 else paint
			k.extrude_x([Vector2(z1, 0.3), Vector2(z1 + 0.15, 0.25), Vector2(z1 + 0.15, 0.262), Vector2(z1, 0.312)], sa, sb, color)
		k.box(Vector3(a + 0.02, 0.215, z1 + 0.142), Vector3(b - 0.02, 0.25, z1 + 0.152), paint)
		# Flats above.
		for x: float in [a + 0.1, b - 0.1]:
			k.window(Vector3(x, 0.49, z1), Vector3.BACK, 0.1, 0.16)
	# Corner: the grocer wraps around the side.
	k.window(Vector3(x1, 0.16, -0.08), Vector3.RIGHT, 0.24, 0.19, SHOP, SHOP_NAVY)
	for z: float in [-0.25, 0.0]:
		k.window(Vector3(x1, 0.49, z), Vector3.RIGHT, 0.1, 0.16)
		k.window(Vector3(x0, 0.49, z), Vector3.LEFT, 0.1, 0.16)
	for x: float in [-0.25, 0.0, 0.25]:
		k.window(Vector3(x, 0.49, z0), Vector3.FORWARD, 0.1, 0.16)
	k.rect(Vector3(0.2, 0.14, z0 - 0.005), Vector3.FORWARD, Vector3.UP, 0.08, 0.2, CHARCOAL)
	# Rooftop units.
	k.box(Vector3(-0.3, 0.64, -0.3), Vector3(-0.18, 0.71, -0.2), METAL)
	k.box(Vector3(0.12, 0.64, -0.3), Vector3(0.22, 0.7, -0.2), METAL)
	# Café tables with umbrellas.
	for x: float in [-0.33, -0.14]:
		k.cyl(Vector3(x, 0.03, 0.4), 0.035, 0.035, 0.06, 6, TRIM)
		k.box(Vector3(x - 0.004, 0.09, 0.396), Vector3(x + 0.004, 0.21, 0.404), CHARCOAL)
		k.cyl(Vector3(x, 0.17, 0.4), 0.085, 0.0, 0.05, 6, RED if x < -0.2 else CREAM)
	# Produce crates outside the grocer.
	var produce: Array[Color] = [Color("6aa84f"), Color("e8913a"), Color("d64933")]
	for i: int in range(3):
		var x: float = 0.1 + i * 0.075
		k.box(Vector3(x, 0.03, 0.17), Vector3(x + 0.065, 0.075, 0.23), TIMBER, produce[i])
	k.box(Vector3(0.36, 0.03, 0.34), Vector3(0.4, 0.13, 0.38), CHARCOAL, RED)
	return k


## Modern power station: a fenced substation with transformers and a gantry, a small
## control building, a solar array and one wind turbine with an aviation light.
func _power_station() -> Kit:
	var k := Kit.new(61)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), GRAVEL)
	k.box(Vector3(-0.48, 0.03, 0.2), Vector3(0.0, 0.036, 0.48), LAWN_DARK)
	# Solar rows on the west half.
	for row: int in range(3):
		var z: float = -0.4 + row * 0.18
		k.box(Vector3(-0.44, 0.03, z + 0.02), Vector3(-0.43, 0.12, z + 0.03), STEEL)
		k.box(Vector3(-0.07, 0.03, z + 0.02), Vector3(-0.06, 0.12, z + 0.03), STEEL)
		k.extrude_x([Vector2(z, 0.13), Vector2(z + 0.15, 0.06), Vector2(z + 0.15, 0.07), Vector2(z, 0.14)], -0.45, -0.05, SOLAR, true, METAL)
	# Transformers with fins and insulators.
	for x: float in [0.1, 0.3]:
		k.box(Vector3(x - 0.07, 0.03, -0.14), Vector3(x + 0.07, 0.16, 0.0), STEEL, Color("9eaab6"))
		for f: int in range(3):
			var fz: float = -0.12 + f * 0.05
			k.box(Vector3(x + 0.07, 0.05, fz), Vector3(x + 0.09, 0.14, fz + 0.012), Color("7d8995"))
		for ix: float in [-0.035, 0.0, 0.035]:
			k.cyl(Vector3(x + ix, 0.16, -0.07), 0.01, 0.006, 0.07, 5, TRIM)
	# Gantry.
	for x: float in [0.03, 0.37]:
		k.box(Vector3(x - 0.012, 0.03, -0.24), Vector3(x + 0.012, 0.38, -0.216), STEEL)
	k.box(Vector3(0.018, 0.35, -0.24), Vector3(0.382, 0.375, -0.216), STEEL)
	# Control building.
	k.box(Vector3(0.12, 0.03, 0.14), Vector3(0.44, 0.22, 0.4), TRIM, ROOF_FLAT)
	k.box(Vector3(0.11, 0.22, 0.13), Vector3(0.45, 0.235, 0.41), CHARCOAL)
	k.rect(Vector3(0.2, 0.11, 0.405), Vector3.BACK, Vector3.UP, 0.06, 0.15, TEAL)
	k.window(Vector3(0.34, 0.14, 0.4), Vector3.BACK, 0.12, 0.08, HOME, null)
	k.window(Vector3(0.12, 0.14, 0.27), Vector3.LEFT, 0.12, 0.08, HOME, null)
	# Wind turbine in the back corner.
	var base := Vector3(-0.25, 0.03, 0.34)
	k.cyl(base, 0.032, 0.018, 0.92, 7, TRIM)
	var hub: Vector3 = base + Vector3(0.0, 0.94, 0.0)
	k.box(hub + Vector3(-0.025, -0.025, -0.07), hub + Vector3(0.025, 0.025, 0.03), TRIM)
	k.kind = LAMP
	k.box(hub + Vector3(-0.008, 0.025, -0.06), hub + Vector3(0.008, 0.04, -0.045), Color("ff4a3a"))
	k.kind = 0.0
	k.blob(hub + Vector3(0.0, 0.0, 0.04), 0.022, TRIM, 1.0)
	for i: int in range(3):
		var angle: float = TAU * i / 3.0 + 0.3
		k.xf = Transform3D(Basis(Vector3.BACK, angle), hub + Vector3(0.0, 0.0, 0.045))
		k.extrude_x([Vector2(-0.006, 0.0), Vector2(0.006, 0.0), Vector2(0.004, 0.3), Vector2(-0.004, 0.3)], -0.022, 0.012, TRIM)
		k.xf = Transform3D.IDENTITY
	_fence(k, 0.46, 0.1)
	return k


## Water station: a modern water tower, two round treatment tanks and a pump house
## joined by pipes.
func _water_station() -> Kit:
	var k := Kit.new(71)
	k.box(Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.03, 0.5), LAWN)
	k.box(Vector3(-0.1, 0.03, -0.48), Vector3(0.48, 0.036, 0.48), PAVING)
	# Water tower.
	var t := Vector3(-0.24, 0.03, -0.2)
	k.cyl(t, 0.08, 0.075, 0.03, 8, CONCRETE)
	k.cyl(t + Vector3(0, 0.03, 0), 0.05, 0.045, 0.52, 8, TRIM)
	k.cyl(t + Vector3(0, 0.55, 0), 0.05, 0.19, 0.12, 10, TRIM)
	k.cyl(t + Vector3(0, 0.67, 0), 0.19, 0.19, 0.05, 10, Color("4f8fbf"))
	k.cyl(t + Vector3(0, 0.72, 0), 0.19, 0.19, 0.06, 10, TRIM)
	k.cyl(t + Vector3(0, 0.78, 0), 0.19, 0.0, 0.07, 10, Color("dfe8ee"))
	k.kind = LAMP
	k.box(t + Vector3(-0.008, 0.85, -0.008), t + Vector3(0.008, 0.87, 0.008), Color("ff4a3a"))
	k.kind = 0.0
	# Treatment tanks.
	for c: Vector3 in [Vector3(0.24, 0.03, -0.24), Vector3(0.24, 0.03, 0.17)]:
		k.cyl(c, 0.19, 0.19, 0.1, 12, CONCRETE, WATER)
		k.cyl(c + Vector3(0, 0.1, 0), 0.025, 0.025, 0.02, 6, STEEL)
		k.box(c + Vector3(-0.19, 0.1, -0.006), c + Vector3(0.19, 0.118, 0.006), STEEL)
	# Pump house with a gable roof.
	k.box(Vector3(-0.42, 0.03, 0.12), Vector3(-0.1, 0.24, 0.4), TRIM)
	k.gable_ends(-0.42, -0.1, 0.12, 0.4, 0.24, 0.09, TRIM)
	k.gable_roof(-0.43, -0.09, 0.1, 0.42, 0.235, 0.095, 0.02, TEAL)
	k.rect(Vector3(-0.2, 0.12, 0.405), Vector3.BACK, Vector3.UP, 0.07, 0.17, CHARCOAL)
	k.window(Vector3(-0.33, 0.15, 0.4), Vector3.BACK, 0.09, 0.08, HOME, null)
	# Pipes.
	k.box(Vector3(-0.1, 0.06, 0.2), Vector3(0.06, 0.085, 0.225), Color("4f8fbf"))
	k.box(Vector3(-0.24, 0.06, -0.1), Vector3(-0.215, 0.085, 0.12), Color("4f8fbf"))
	k.box(Vector3(0.03, 0.06, -0.24), Vector3(0.06, 0.085, 0.2), Color("4f8fbf"))
	k.tree(Vector3(-0.38, 0.03, -0.38), 0.9)
	k.tree(Vector3(-0.04, 0.03, 0.4), 0.75)
	return k


## A simple security fence around the lot edge with a gate gap at the front.
func _fence(k: Kit, half: float, gate: float) -> void:
	var color := Color("9aa3ab")
	var h: float = 0.13
	for side: int in range(4):
		var basis := Basis(Vector3.UP, PI * 0.5 * side)
		k.xf = Transform3D(basis, Vector3.ZERO)
		var spans: Array[Vector2] = [Vector2(-half, half)]
		if side == 0:
			spans = [Vector2(-half, -gate), Vector2(gate, half)]
		for span: Vector2 in spans:
			k.box(Vector3(span.x, 0.03 + h - 0.012, half - 0.006), Vector3(span.y, 0.03 + h, half + 0.006), color)
			k.box(Vector3(span.x, 0.06, half - 0.004), Vector3(span.y, 0.068, half + 0.004), color)
			var x: float = span.x
			while x <= span.y + 0.001:
				k.box(Vector3(x - 0.007, 0.03, half - 0.007), Vector3(x + 0.007, 0.03 + h, half + 0.007), color)
				x += (span.y - span.x) / maxf(1.0, roundf((span.y - span.x) / 0.16))
	k.xf = Transform3D.IDENTITY


# --- Vehicles and people ------------------------------------------------------------------

var _materials: Dictionary = {}


func _mat(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_materials[key] = material
	return _materials[key]


func _part(parent: Node, part_name: String, mesh: PrimitiveMesh, at: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	mesh.material = _mat(color)
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.position = at
	node.rotation = rotation
	parent.add_child(node)
	return node


static func _cube(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _wheel(radius: float, width: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


static func _ball(radius: float, hemisphere: bool = false) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius if hemisphere else radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 3 if hemisphere else 4
	mesh.is_hemisphere = hemisphere
	return mesh


func _wheels(root: Node3D, half_track: float, axles: Array, radius: float) -> void:
	for z: float in axles:
		for side: float in [-1.0, 1.0]:
			_part(root, "Wheel", _wheel(radius, 0.026), Vector3(half_track * side, radius, z), Color("23272b"), Vector3(0, 0, PI / 2.0))


func _lights(root: Node3D, half_width: float, front: float, back: float, y: float) -> void:
	for side: float in [-1.0, 1.0]:
		_part(root, "LampFront", _cube(Vector3(0.032, 0.016, 0.008)), Vector3(half_width * side, y, front), Color("fff2c4"))
		_part(root, "TailLight", _cube(Vector3(0.03, 0.016, 0.008)), Vector3(half_width * side, y, back), Color("e2402f"))


func _car(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = kind.capitalize().replace(" ", "")
	match kind:
		"hatch":
			_part(root, "Under", _cube(Vector3(0.15, 0.03, 0.24)), Vector3(0, 0.045, 0), Color("2b3035"))
			_part(root, "PaintBody", _cube(Vector3(0.16, 0.06, 0.28)), Vector3(0, 0.08, 0), Color("c8553d"))
			_part(root, "Glass", _cube(Vector3(0.142, 0.058, 0.15)), Vector3(0, 0.138, -0.03), Color("3e5568"))
			_part(root, "PaintRoof", _cube(Vector3(0.148, 0.014, 0.14)), Vector3(0, 0.172, -0.035), Color("c8553d"))
			_part(root, "Bumper", _cube(Vector3(0.164, 0.02, 0.292)), Vector3(0, 0.055, 0), Color("d5d9dc"))
			_wheels(root, 0.072, [0.09, -0.09], 0.032)
			_lights(root, 0.055, 0.142, -0.142, 0.09)
		"suv":
			_part(root, "Under", _cube(Vector3(0.16, 0.035, 0.28)), Vector3(0, 0.05, 0), Color("2b3035"))
			_part(root, "PaintBody", _cube(Vector3(0.17, 0.075, 0.32)), Vector3(0, 0.095, 0), Color("7184a5"))
			_part(root, "Glass", _cube(Vector3(0.154, 0.066, 0.21)), Vector3(0, 0.164, -0.025), Color("3e5568"))
			_part(root, "PaintRoof", _cube(Vector3(0.16, 0.016, 0.2)), Vector3(0, 0.204, -0.03), Color("7184a5"))
			_part(root, "Rails", _cube(Vector3(0.13, 0.01, 0.17)), Vector3(0, 0.217, -0.03), Color("2b3035"))
			_part(root, "Bumper", _cube(Vector3(0.174, 0.024, 0.33)), Vector3(0, 0.06, 0), Color("4a5058"))
			_wheels(root, 0.076, [0.105, -0.105], 0.038)
			_lights(root, 0.06, 0.162, -0.162, 0.11)
		"ute":
			_part(root, "Under", _cube(Vector3(0.16, 0.035, 0.3)), Vector3(0, 0.05, 0), Color("2b3035"))
			_part(root, "PaintBody", _cube(Vector3(0.17, 0.065, 0.34)), Vector3(0, 0.09, 0), Color("fffcf4"))
			_part(root, "Glass", _cube(Vector3(0.154, 0.064, 0.12)), Vector3(0, 0.154, 0.045), Color("3e5568"))
			_part(root, "PaintRoof", _cube(Vector3(0.16, 0.016, 0.11)), Vector3(0, 0.192, 0.04), Color("fffcf4"))
			_part(root, "Tray", _cube(Vector3(0.16, 0.012, 0.14)), Vector3(0, 0.128, -0.1), Color("3a3f45"))
			_part(root, "PaintTraySide", _cube(Vector3(0.01, 0.035, 0.14)), Vector3(0.078, 0.14, -0.1), Color("fffcf4"))
			_part(root, "PaintTraySide2", _cube(Vector3(0.01, 0.035, 0.14)), Vector3(-0.078, 0.14, -0.1), Color("fffcf4"))
			_part(root, "PaintTailgate", _cube(Vector3(0.16, 0.035, 0.01)), Vector3(0, 0.14, -0.168), Color("fffcf4"))
			_part(root, "Bumper", _cube(Vector3(0.174, 0.022, 0.35)), Vector3(0, 0.058, 0), Color("4a5058"))
			_wheels(root, 0.076, [0.11, -0.11], 0.036)
			_lights(root, 0.06, 0.172, -0.172, 0.1)
		"van":
			_part(root, "Under", _cube(Vector3(0.16, 0.035, 0.32)), Vector3(0, 0.05, 0), Color("2b3035"))
			_part(root, "Body", _cube(Vector3(0.17, 0.16, 0.28)), Vector3(0, 0.145, -0.04), Color("f4f4f0"))
			_part(root, "Nose", _cube(Vector3(0.17, 0.08, 0.08)), Vector3(0, 0.1, 0.14), Color("f4f4f0"))
			_part(root, "Glass", _cube(Vector3(0.156, 0.07, 0.07)), Vector3(0, 0.17, 0.11), Color("3e5568"), Vector3(-0.35, 0, 0))
			_part(root, "PaintStripe", _cube(Vector3(0.174, 0.04, 0.26)), Vector3(0, 0.15, -0.05), Color("e8913a"))
			_part(root, "Bumper", _cube(Vector3(0.174, 0.022, 0.37)), Vector3(0, 0.058, 0), Color("4a5058"))
			_wheels(root, 0.076, [0.12, -0.12], 0.036)
			_lights(root, 0.06, 0.182, -0.182, 0.1)
		"bus":
			_part(root, "Under", _cube(Vector3(0.17, 0.035, 0.48)), Vector3(0, 0.05, 0), Color("2b3035"))
			_part(root, "PaintBody", _cube(Vector3(0.18, 0.08, 0.52)), Vector3(0, 0.1, 0), Color("2f8a57"))
			_part(root, "Glass", _cube(Vector3(0.184, 0.07, 0.5)), Vector3(0, 0.175, 0.0), Color("3e5568"))
			_part(root, "Roof", _cube(Vector3(0.18, 0.03, 0.52)), Vector3(0, 0.225, 0), Color("f4f4f0"))
			_part(root, "PaintStripe", _cube(Vector3(0.186, 0.012, 0.52)), Vector3(0, 0.145, 0), Color("f4f4f0"))
			_part(root, "LampSign", _cube(Vector3(0.12, 0.022, 0.006)), Vector3(0, 0.2, 0.262), Color("ffcf5a"))
			_wheels(root, 0.082, [0.17, -0.15], 0.038)
			_lights(root, 0.065, 0.262, -0.262, 0.08)
	return root


func _bike() -> Node3D:
	var root := Node3D.new()
	root.name = "Bicycle"
	for z: float in [0.055, -0.055]:
		_part(root, "Wheel", _wheel(0.036, 0.008), Vector3(0, 0.036, z), Color("23272b"), Vector3(0, 0, PI / 2.0))
	_part(root, "PaintFrame", _cube(Vector3(0.01, 0.01, 0.11)), Vector3(0, 0.07, 0.0), Color("4fa6a8"))
	_part(root, "PaintFork", _cube(Vector3(0.01, 0.06, 0.01)), Vector3(0, 0.07, 0.05), Color("4fa6a8"), Vector3(0.3, 0, 0))
	_part(root, "Bar", _cube(Vector3(0.06, 0.008, 0.008)), Vector3(0, 0.105, 0.055), Color("23272b"))
	_part(root, "LegsRider", _cube(Vector3(0.04, 0.06, 0.03)), Vector3(0, 0.07, -0.015), Color("27384a"))
	_part(root, "ShirtTorso", _cube(Vector3(0.06, 0.08, 0.04)), Vector3(0, 0.14, -0.005), Color("c8553d"), Vector3(0.35, 0, 0))
	_part(root, "ShirtArmLeft", _cube(Vector3(0.016, 0.016, 0.06)), Vector3(0.03, 0.135, 0.03), Color("c8553d"))
	_part(root, "ShirtArmRight", _cube(Vector3(0.016, 0.016, 0.06)), Vector3(-0.03, 0.135, 0.03), Color("c8553d"))
	_part(root, "Head", _ball(0.022), Vector3(0, 0.2, 0.015), Color("dba37a"))
	_part(root, "Helmet", _ball(0.026, true), Vector3(0, 0.205, 0.012), Color("edc76a"))
	_part(root, "LampFront", _cube(Vector3(0.012, 0.012, 0.006)), Vector3(0, 0.095, 0.064), Color("fff2c4"))
	_part(root, "TailLight", _cube(Vector3(0.012, 0.012, 0.006)), Vector3(0, 0.08, -0.064), Color("e2402f"))
	return root


func _scooter() -> Node3D:
	var root := Node3D.new()
	root.name = "Scooter"
	for z: float in [0.05, -0.05]:
		_part(root, "Wheel", _wheel(0.028, 0.02), Vector3(0, 0.028, z), Color("23272b"), Vector3(0, 0, PI / 2.0))
	_part(root, "PaintBody", _cube(Vector3(0.046, 0.04, 0.13)), Vector3(0, 0.06, -0.006), Color("8fd3c1"))
	_part(root, "PaintShield", _cube(Vector3(0.052, 0.085, 0.022)), Vector3(0, 0.095, 0.055), Color("8fd3c1"))
	_part(root, "Seat", _cube(Vector3(0.042, 0.016, 0.07)), Vector3(0, 0.088, -0.03), Color("3b2a20"))
	_part(root, "Bar", _cube(Vector3(0.074, 0.01, 0.012)), Vector3(0, 0.142, 0.062), Color("8c9399"))
	_part(root, "Lap", _cube(Vector3(0.05, 0.024, 0.07)), Vector3(0, 0.104, -0.006), Color("27384a"))
	_part(root, "ShirtTorso", _cube(Vector3(0.054, 0.072, 0.04)), Vector3(0, 0.15, -0.025), Color("f0a8a0"))
	_part(root, "ShirtArmLeft", _cube(Vector3(0.016, 0.016, 0.07)), Vector3(0.03, 0.15, 0.02), Color("f0a8a0"))
	_part(root, "ShirtArmRight", _cube(Vector3(0.016, 0.016, 0.07)), Vector3(-0.03, 0.15, 0.02), Color("f0a8a0"))
	_part(root, "Head", _ball(0.022), Vector3(0, 0.2, -0.018), Color("dba37a"))
	_part(root, "Helmet", _ball(0.027, true), Vector3(0, 0.204, -0.018), Color("fffcf4"))
	_part(root, "LampFront", _cube(Vector3(0.022, 0.016, 0.006)), Vector3(0, 0.122, 0.068), Color("fff2c4"))
	_part(root, "TailLight", _cube(Vector3(0.02, 0.012, 0.006)), Vector3(0, 0.075, -0.073), Color("e2402f"))
	return root


## Resident: casual clothes. Optional parts the city varies by name: HatCap*, HairLong,
## Bag, Dog (a small dog on a lead). Legs are pivots LegLeft/LegRight for walking;
## each leg has an upper LegMesh, a lower LegShin (skin for joggers' shorts) and a shoe.
func _resident() -> Node3D:
	var root := Node3D.new()
	root.name = "Resident"
	var shirt := Color("4fa6a8")
	var skin := Color("dba37a")
	var trousers := Color("27384a")
	var hair := Color("3b2a20")
	_part(root, "ShirtBody", _cube(Vector3(0.1, 0.12, 0.066)), Vector3(0, 0.16, 0), shirt)
	_part(root, "ShirtArmLeft", _cube(Vector3(0.026, 0.1, 0.034)), Vector3(0.064, 0.165, 0), shirt)
	_part(root, "ShirtArmRight", _cube(Vector3(0.026, 0.1, 0.034)), Vector3(-0.064, 0.165, 0), shirt)
	_part(root, "HeadHandLeft", _cube(Vector3(0.022, 0.022, 0.026)), Vector3(0.064, 0.105, 0), skin)
	_part(root, "HeadHandRight", _cube(Vector3(0.022, 0.022, 0.026)), Vector3(-0.064, 0.105, 0), skin)
	_part(root, "Hip", _cube(Vector3(0.096, 0.03, 0.062)), Vector3(0, 0.103, 0), trousers)
	_part(root, "Head", _ball(0.045), Vector3(0, 0.27, 0), skin)
	_part(root, "HairTop", _ball(0.048, true), Vector3(0, 0.276, -0.004), hair)
	_part(root, "HairBack", _cube(Vector3(0.08, 0.06, 0.03)), Vector3(0, 0.262, -0.026), hair)
	_part(root, "HairLong", _cube(Vector3(0.086, 0.1, 0.032)), Vector3(0, 0.235, -0.03), hair)
	_part(root, "HatCap", _ball(0.05, true), Vector3(0, 0.28, -0.002), Color("d64933"))
	_part(root, "HatCapBrim", _cube(Vector3(0.06, 0.008, 0.05)), Vector3(0, 0.284, 0.05), Color("d64933"))
	_part(root, "Bag", _cube(Vector3(0.072, 0.09, 0.036)), Vector3(0, 0.175, -0.05), Color("e8913a"))
	var dog := Node3D.new()
	dog.name = "Dog"
	dog.position = Vector3(0.11, 0.0, 0.07)
	root.add_child(dog)
	var fur := Color("c9955c")
	_part(dog, "DogBody", _cube(Vector3(0.038, 0.036, 0.085)), Vector3(0, 0.052, 0), fur)
	_part(dog, "DogHead", _cube(Vector3(0.036, 0.034, 0.04)), Vector3(0, 0.08, 0.05), fur)
	_part(dog, "DogEars", _cube(Vector3(0.044, 0.014, 0.014)), Vector3(0, 0.1, 0.045), Color("7a5534"))
	_part(dog, "DogLegsFront", _cube(Vector3(0.032, 0.034, 0.014)), Vector3(0, 0.017, 0.03), fur)
	_part(dog, "DogLegsBack", _cube(Vector3(0.032, 0.034, 0.014)), Vector3(0, 0.017, -0.03), fur)
	_part(dog, "DogTail", _cube(Vector3(0.01, 0.03, 0.01)), Vector3(0, 0.08, -0.045), fur, Vector3(-0.5, 0, 0))
	_part(dog, "DogLead", _cube(Vector3(0.004, 0.004, 0.09)), Vector3(-0.025, 0.09, 0.005), Color("d64933"), Vector3(0.45, -0.75, 0))
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegLeft" if side < 0.0 else "LegRight"
		leg.position = Vector3(0.026 * side, 0.1, 0)
		root.add_child(leg)
		_part(leg, "LegMesh", _cube(Vector3(0.036, 0.046, 0.046)), Vector3(0, -0.023, 0), trousers)
		_part(leg, "LegShin", _cube(Vector3(0.034, 0.046, 0.044)), Vector3(0, -0.066, 0), trousers)
		_part(leg, "LegShoe", _cube(Vector3(0.038, 0.016, 0.056)), Vector3(0, -0.092, 0.006), Color("f4f4f0"))
	return root


func _save_scene(root: Node3D, file: String) -> void:
	_own(root, root)
	var scene := PackedScene.new()
	scene.pack(root)
	_save_stable(scene, file)
	root.free()
	_report.append("%s saved" % file)


## Saves a scene without the random per-node unique ids, so re-running the forge
## only changes files whose models really changed.
static func _save_stable(scene: PackedScene, path: String) -> void:
	ResourceSaver.save(scene, path)
	var text: String = FileAccess.get_file_as_string(path)
	var pattern := RegEx.create_from_string(" unique_id=\\d+")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(pattern.sub(text, "", true))
	file.close()


static func _own(node: Node, owner: Node) -> void:
	for child: Node in node.get_children():
		child.owner = owner
		_own(child, owner)


func _save_props() -> void:
	for kind: String in ["hatch", "suv", "ute", "van", "bus"]:
		_save_scene(_car(kind), OUT + "%s.tscn" % kind)
	_save_scene(_bike(), OUT + "bicycle.tscn")
	_save_scene(_scooter(), OUT + "scooter.tscn")
	_save_scene(_resident(), "res://models/resident.tscn")
