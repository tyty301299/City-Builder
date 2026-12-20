class_name SceneryMesh
extends RefCounted
## Tiny flat-shaded low-poly mesh writer for the decorative countryside.
## Colours are given in sRGB and stored linear in UV (r, g) and UV2 (b, tint mask), so
## the vertex COLOR stays free for the MultiMesh instance colour on every renderer.
## The tint mask marks parts an instance may tint (1) or must keep (0); see
## sprites/scenery.gdshader.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
## Interior point of the convex part being written: faces are wound to face away from it.
var _pivot := Vector3.ZERO


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, tint: float = 0.0) -> void:
	var normal: Vector3 = (c - a).cross(b - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - _pivot) < 0.0:
		var swap: Vector3 = b
		b = c
		c = swap
		normal = -normal
	var linear: Color = color.srgb_to_linear()
	var rg := Vector2(linear.r, linear.g)
	var ba := Vector2(linear.b, tint)
	_vertices.append_array([a, b, c])
	_normals.append_array([normal, normal, normal])
	_uv.append_array([rg, rg, rg])
	_uv2.append_array([ba, ba, ba])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, tint: float = 0.0) -> void:
	triangle(a, b, c, color, tint)
	triangle(a, c, d, color, tint)


## Axis-aligned box in the frame `t`, centred on `center`.
func box(t: Transform3D, center: Vector3, size: Vector3, color: Color, tint: float = 0.0, bottom: bool = false) -> void:
	var h: Vector3 = size * 0.5
	_pivot = t * center
	var p: Array[Vector3] = []
	for i: int in range(8):
		p.append(t * (center + Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)))
	quad(p[2], p[3], p[7], p[6], color, tint) # top
	quad(p[4], p[5], p[7], p[6], color, tint) # +z
	quad(p[0], p[1], p[3], p[2], color, tint) # -z
	quad(p[1], p[5], p[7], p[3], color, tint) # +x
	quad(p[0], p[2], p[6], p[4], color, tint) # -x
	if bottom:
		quad(p[0], p[4], p[5], p[1], color, tint)


## Tapered prism around the local Y axis: `sides` faces from `r0` at y0 to `r1` at y0 + height.
func cylinder(t: Transform3D, base: Vector3, r0: float, r1: float, height: float, sides: int, color: Color, tint: float = 0.0, cap: bool = true) -> void:
	_pivot = t * (base + Vector3(0, height * 0.5, 0))
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var b0: Vector3 = t * (base + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0))
		var b1: Vector3 = t * (base + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0))
		var u0: Vector3 = t * (base + Vector3(cos(a0) * r1, height, sin(a0) * r1))
		var u1: Vector3 = t * (base + Vector3(cos(a1) * r1, height, sin(a1) * r1))
		if r1 > 0.0001:
			quad(b0, u0, u1, b1, color, tint)
			if cap:
				triangle(t * (base + Vector3(0, height, 0)), u1, u0, color, tint)
		else:
			triangle(b0, u0, b1, color, tint)


## Low-poly blob: icosahedron (optionally subdivided once) with deterministic jitter.
func blob(t: Transform3D, center: Vector3, radii: Vector3, color: Color, tint: float = 0.0, subdivide: bool = false, seed_value: int = 0, flatten_bottom: float = -1.0) -> void:
	var golden: float = (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [
		Vector3(-1, golden, 0), Vector3(1, golden, 0), Vector3(-1, -golden, 0), Vector3(1, -golden, 0),
		Vector3(0, -1, golden), Vector3(0, 1, golden), Vector3(0, -1, -golden), Vector3(0, 1, -golden),
		Vector3(golden, 0, -1), Vector3(golden, 0, 1), Vector3(-golden, 0, -1), Vector3(-golden, 0, 1)]
	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)]
	for i: int in range(points.size()):
		points[i] = points[i].normalized()
	if subdivide:
		var cache := {}
		var next: Array[Vector3i] = []
		for face: Vector3i in faces:
			var ab: int = _midpoint(points, cache, face.x, face.y)
			var bc: int = _midpoint(points, cache, face.y, face.z)
			var ca: int = _midpoint(points, cache, face.z, face.x)
			next.append_array([Vector3i(face.x, ab, ca), Vector3i(face.y, bc, ab), Vector3i(face.z, ca, bc), Vector3i(ab, bc, ca)])
		faces = next
	var world: Array[Vector3] = []
	_pivot = t * center
	for i: int in range(points.size()):
		var jitter: float = 1.0 + 0.16 * (_hash(seed_value * 131 + i * 17) - 0.5)
		var local: Vector3 = points[i] * jitter
		if flatten_bottom > -1.0 and local.y < flatten_bottom:
			local.y = flatten_bottom
		world.append(t * (center + local * radii))
	for face: Vector3i in faces:
		triangle(world[face.x], world[face.z], world[face.y], color, tint)


## Gable roof whose ridge runs along local X. Eaves overhang is included in `size`.
func gable(t: Transform3D, center: Vector3, size: Vector3, color: Color, end_color: Color, tint: float = 0.0) -> void:
	var h: Vector3 = size * 0.5
	_pivot = t * (center + Vector3(0, size.y * 0.3, 0))
	var a := t * (center + Vector3(-h.x, 0, -h.z))
	var b := t * (center + Vector3(h.x, 0, -h.z))
	var c := t * (center + Vector3(h.x, 0, h.z))
	var d := t * (center + Vector3(-h.x, 0, h.z))
	var r0 := t * (center + Vector3(-h.x, size.y, 0))
	var r1 := t * (center + Vector3(h.x, size.y, 0))
	quad(d, c, r1, r0, color)
	quad(b, a, r0, r1, color)
	triangle(a, d, r0, end_color, tint)
	triangle(c, b, r1, end_color, tint)
	quad(a, b, c, d, color.darkened(0.35))


func is_empty() -> bool:
	return _vertices.is_empty()


func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _midpoint(points: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var key: int = mini(a, b) * 4096 + maxi(a, b)
	if cache.has(key):
		return int(cache[key])
	points.append(((points[a] + points[b]) * 0.5).normalized())
	cache[key] = points.size() - 1
	return points.size() - 1


static func _hash(value: int) -> float:
	var x: int = (value * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x & 0xffff) / 65535.0


## For hand-written faces: the interior point used to wind the following triangles.
func pivot(point: Vector3) -> void:
	_pivot = point
