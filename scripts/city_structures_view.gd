class_name CityStructuresView
extends Node3D
## Draws what a GridMap holds, standing on the sculpted land. The GridMap stays the
## data model (cells at y = 0); its own drawing is hidden because it cannot lift a
## cell. Buildings are one MultiMesh per item at their pad height. Road tiles are
## baked into a few merged meshes, bent to the land patch under each cell, with
## bridges (deck slab, pillars, rails) over water. Nothing is rebuilt per frame or
## per simulation second: only cells, roads or land that actually changed.

const CHUNK: int = 8
const SLAB := Color("d9cfbf")
const PILLAR := Color("bdb09c")
const RAIL := Color("f4ead6")
const RAIL_CAP := Color("c8553d")

var gridmap: GridMap
var terrain: CityTerrain
var library: MeshLibrary
## Only the player's city owns `terrain.decks`; the menu backdrop only reads them.
var manage_decks: bool = true
## Mesh/MultiMesh rebuilds so far (checks use it to prove idle ticks rebuild nothing).
var rebuilds: int = 0
var _road_items: Dictionary = {}
var _cells: Dictionary = {}
var _pad_y: Dictionary = {}
var _corners: Dictionary = {}
var _items: Dictionary = {}
var _item_cells: Dictionary = {}
var _hidden: Dictionary = {}
var _chunks: Dictionary = {}
var _dirty_items: Dictionary = {}
var _dirty_chunks: Dictionary = {}
## Road cells were added, removed or retiled (bridges need redrawing).
var _roads_changed: bool = false
## Land under roads (or the water level) moved: decks need re-checking.
var _decks_stale: bool = false
var _bridges: MeshInstance3D
var _pending := Rect2i()
var _queued: bool = false


func _init() -> void:
	name = "Structures"


func configure(source: GridMap, land: CityTerrain, meshes: MeshLibrary, road_items: Array[int]) -> void:
	gridmap = source
	terrain = land
	library = meshes
	_road_items.clear()
	for item: int in road_items:
		_road_items[item] = true
	if terrain != null and not terrain.changed.is_connected(_on_terrain_changed):
		terrain.changed.connect(_on_terrain_changed)
	_bridges = MeshInstance3D.new()
	_bridges.name = "Bridges"
	add_child(_bridges)


## Bring the drawing in line with the GridMap. Cheap when nothing changed.
func sync() -> void:
	if gridmap == null:
		return
	var seen: Dictionary = {}
	for position: Vector3i in gridmap.get_used_cells():
		var cell := Vector2i(position.x, position.z)
		var key := Vector2i(gridmap.get_cell_item(position), gridmap.get_cell_item_orientation(position))
		seen[cell] = key
		var old: Variant = _cells.get(cell)
		if old == null or old != key:
			if old != null:
				_mark(cell, (old as Vector2i).x)
			_mark(cell, key.x)
	for cell: Vector2i in _cells:
		if not seen.has(cell):
			_mark(cell, (_cells[cell] as Vector2i).x)
			_pad_y.erase(cell)
			_corners.erase(cell)
	_cells = seen
	flush()


## Redraw everything from the GridMap and the land (a city was loaded or replaced).
func rebuild_all() -> void:
	_cells.clear()
	_pad_y.clear()
	_corners.clear()
	_decks_stale = true
	for item: int in _items:
		_dirty_items[item] = true
	for chunk: Vector2i in _chunks:
		_dirty_chunks[chunk] = true
	sync()


func flush() -> void:
	if _roads_changed or _decks_stale:
		var redraw: bool = _roads_changed
		_roads_changed = false
		_decks_stale = false
		if manage_decks and terrain != null and CityGroundworks.refresh_decks(terrain, road_cells()):
			_mark_all_roads()
			redraw = true
		if redraw:
			_rebuild_bridges()
	for item: int in _dirty_items.keys():
		_rebuild_item(item)
	_dirty_items.clear()
	for chunk: Vector2i in _dirty_chunks.keys():
		_rebuild_chunk(chunk)
	_dirty_chunks.clear()


func is_road(cell: Vector2i) -> bool:
	return _cells.has(cell) and _road_items.has((_cells[cell] as Vector2i).x)


func road_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in _cells:
		if _road_items.has((_cells[cell] as Vector2i).x):
			result.append(cell)
	return result


## How many copies of `item` are drawn (buildings) or baked (road tiles).
func instance_count(item: int) -> int:
	if _road_items.has(item):
		var count: int = 0
		for cell: Vector2i in _cells:
			if (_cells[cell] as Vector2i).x == item:
				count += 1
		return count
	var node: MultiMeshInstance3D = _items.get(item)
	return 0 if node == null else node.multimesh.instance_count


func road_mesh_count() -> int:
	var count: int = 0
	for chunk: Vector2i in _chunks:
		if (_chunks[chunk] as MeshInstance3D).mesh != null:
			count += 1
	return count


func bridge_mesh() -> MeshInstance3D:
	return _bridges


## Height the structure on `cell` stands at (its pad, or its road centre).
func cell_y(cell: Vector2i) -> float:
	if terrain == null:
		return 0.0
	if is_road(cell):
		return CityGroundworks.road_center(terrain, cell)
	return CityGroundworks.pad_height(terrain, cell)


## Corner heights a road cell is drawn with.
func corners(cell: Vector2i) -> PackedFloat32Array:
	if terrain == null:
		return PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	return CityGroundworks.road_corners(terrain, cell)


## Hide one building while an effect stands in for it (pop, squash). Roads ignore it.
func set_cell_hidden(cell: Vector2i, hidden: bool) -> void:
	if hidden == _hidden.has(cell):
		return
	if hidden:
		_hidden[cell] = true
	else:
		_hidden.erase(cell)
	if not _cells.has(cell):
		return
	var item: int = (_cells[cell] as Vector2i).x
	var cells: Array = _item_cells.get(item, [])
	var index: int = cells.find(cell)
	if index >= 0 and _items.has(item):
		(_items[item] as MultiMeshInstance3D).multimesh.set_instance_transform(index, _instance_transform(cell))


func clear_hidden() -> void:
	for cell: Vector2i in _hidden.keys():
		set_cell_hidden(cell, false)


func is_cell_hidden(cell: Vector2i) -> bool:
	return _hidden.has(cell)


## One cell's tile as a stand-alone mesh, for effects. Roads come bent to their patch,
## relative to cell_y(); buildings are the library mesh as is.
func cell_mesh(cell: Vector2i) -> Mesh:
	if not _cells.has(cell):
		return null
	var key: Vector2i = _cells[cell]
	var mesh: Mesh = library.get_item_mesh(key.x)
	if not _road_items.has(key.x) or terrain == null:
		return mesh
	var c: PackedFloat32Array = corners(cell)
	var surfaces: Dictionary = {}
	for entry: Dictionary in CityMeshBaker.oriented_surfaces(mesh, gridmap.get_basis_with_orthogonal_index(key.y), CityMeshBaker.is_twisted(c)):
		CityMeshBaker.append_deformed(_surface(surfaces, entry.material), entry, 0.0, 0.0, c, cell_y(cell))
	return _commit(surfaces)


# --- Change tracking ----------------------------------------------------------------

func _mark(cell: Vector2i, item: int) -> void:
	if _road_items.has(item):
		_dirty_chunks[_chunk(cell)] = true
		_roads_changed = true
	else:
		_dirty_items[item] = true


func _mark_all_roads() -> void:
	for cell: Vector2i in _cells:
		if _road_items.has((_cells[cell] as Vector2i).x):
			_dirty_chunks[_chunk(cell)] = true


static func _chunk(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK))


## Land moved (a brush, earthworks, undo, water level): re-check only the built cells
## under the touched samples, once per frame.
func _on_terrain_changed(rect: Rect2i) -> void:
	_pending = rect if not _pending.has_area() else _pending.merge(rect)
	if not _queued:
		_queued = true
		_flush_terrain.call_deferred()


func _flush_terrain() -> void:
	_queued = false
	var rect: Rect2i = _pending
	_pending = Rect2i()
	if terrain == null or not rect.has_area() or _cells.is_empty():
		return
	var whole: bool = rect.size.x >= CityTerrain.SIDE and rect.size.y >= CityTerrain.SIDE
	var res: float = float(CityTerrain.RES)
	var x0: int = maxi(ceili(rect.position.x / res - 17.0), BuildRules.MIN_CELL)
	var x1: int = mini(floori((rect.end.x - 1) / res - 16.0), BuildRules.MAX_CELL)
	var z0: int = maxi(ceili(rect.position.y / res - 17.0), BuildRules.MIN_CELL)
	var z1: int = mini(floori((rect.end.y - 1) / res - 16.0), BuildRules.MAX_CELL)
	for z: int in range(z0, z1 + 1):
		for x: int in range(x0, x1 + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			var item: int = (_cells[cell] as Vector2i).x
			if _road_items.has(item):
				if not _corners.has(cell) or _corners[cell] != corners(cell):
					_decks_stale = true
					_dirty_chunks[_chunk(cell)] = true
			elif not _pad_y.has(cell) or absf(float(_pad_y[cell]) - CityGroundworks.pad_height(terrain, cell)) > 0.0005:
				_dirty_items[item] = true
	if whole:
		# The water level may have turned land roads into bridges or back.
		_decks_stale = true
	flush()


# --- Buildings ----------------------------------------------------------------------

## The transform last uploaded for a building cell.
func drawn_transform(cell: Vector2i) -> Transform3D:
	return _instance_transform(cell) if _cells.has(cell) else Transform3D()


func _instance_transform(cell: Vector2i) -> Transform3D:
	var key: Vector2i = _cells[cell]
	var y: float = float(_pad_y.get(cell, 0.0))
	if _hidden.has(cell):
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(cell.x, y - 0.5, cell.y))
	return Transform3D(gridmap.get_basis_with_orthogonal_index(key.y), Vector3(cell.x, y, cell.y))


func _rebuild_item(item: int) -> void:
	var node: MultiMeshInstance3D = _items.get(item)
	if node == null:
		node = MultiMeshInstance3D.new()
		node.name = "Item%d" % item
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = library.get_item_mesh(item)
		node.multimesh = multimesh
		add_child(node)
		_items[item] = node
	var cells: Array = []
	for cell: Vector2i in _cells:
		if (_cells[cell] as Vector2i).x == item:
			cells.append(cell)
			_pad_y[cell] = CityGroundworks.pad_height(terrain, cell) if terrain != null else 0.0
	_item_cells[item] = cells
	node.multimesh.instance_count = cells.size()
	for i: int in range(cells.size()):
		node.multimesh.set_instance_transform(i, _instance_transform(cells[i]))
	node.visible = not cells.is_empty()
	rebuilds += 1


# --- Roads ----------------------------------------------------------------------------

static func _material_key(material: Material) -> String:
	if material is StandardMaterial3D:
		var standard := material as StandardMaterial3D
		var texture: String = standard.albedo_texture.resource_path if standard.albedo_texture != null else ""
		return "%s|%s|%d" % [texture, standard.albedo_color, standard.transparency]
	return str(material.get_instance_id()) if material != null else "none"


func _surface(surfaces: Dictionary, material: Material) -> Dictionary:
	var key: String = _material_key(material)
	if not surfaces.has(key):
		surfaces[key] = CityMeshBaker.new_target(material)
	return surfaces[key]


func _commit(surfaces: Dictionary) -> ArrayMesh:
	var mesh: ArrayMesh = null
	for key: String in surfaces:
		mesh = CityMeshBaker.commit(surfaces[key], mesh)
	return mesh


func _rebuild_chunk(chunk: Vector2i) -> void:
	var surfaces: Dictionary = {}
	for z: int in range(chunk.y * CHUNK, chunk.y * CHUNK + CHUNK):
		for x: int in range(chunk.x * CHUNK, chunk.x * CHUNK + CHUNK):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			var key: Vector2i = _cells[cell]
			if not _road_items.has(key.x):
				continue
			var c: PackedFloat32Array = corners(cell)
			_corners[cell] = c
			var mesh: Mesh = library.get_item_mesh(key.x)
			for entry: Dictionary in CityMeshBaker.oriented_surfaces(mesh, gridmap.get_basis_with_orthogonal_index(key.y), CityMeshBaker.is_twisted(c)):
				CityMeshBaker.append_deformed(_surface(surfaces, entry.material), entry, x, z, c)
	var node: MeshInstance3D = _chunks.get(chunk)
	if node == null:
		node = MeshInstance3D.new()
		node.name = "Roads%d_%d" % [chunk.x, chunk.y]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		_chunks[chunk] = node
	node.mesh = _commit(surfaces)
	rebuilds += 1


# --- Bridges --------------------------------------------------------------------------

## Deck slab, pillars down into the water and side rails where no road continues,
## in the toy kit's chunky style; one vertex-coloured mesh for every bridge.
func _rebuild_bridges() -> void:
	if terrain == null or terrain.decks.is_empty():
		if _bridges.mesh != null:
			_bridges.mesh = null
			rebuilds += 1
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 0
	for cell: Vector2i in terrain.decks:
		if not is_road(cell):
			continue
		count += 1
		var deck: float = float(terrain.decks[cell])
		var center := Vector3(cell.x, deck, cell.y)
		# Slab top a hair under the road tile, so the asphalt never flickers.
		_box(tool, center + Vector3(0.0, -0.1, 0.0), Vector3(1.0, 0.18, 1.0), SLAB)
		var along_x: bool = is_road(cell + Vector2i.LEFT) or is_road(cell + Vector2i.RIGHT)
		var bottom: float = minf(terrain.cell_range(cell).x, terrain.water_level) + CityTerrain.BASE - 0.1
		var top: float = deck - 0.19
		if top > bottom:
			for offset: float in [-0.3, 0.3]:
				var foot := Vector3(0.0, 0.0, offset) if along_x else Vector3(offset, 0.0, 0.0)
				_box(tool, Vector3(cell.x, (top + bottom) * 0.5, cell.y) + foot, Vector3(0.2, top - bottom, 0.2), PILLAR)
		for side: Vector2i in CityGroundworks.SIDES:
			if is_road(cell + side):
				continue
			var edge := Vector3(side.x * 0.46, 0.0, side.y * 0.46)
			var size := Vector3(0.06, 0.05, 1.0) if side.x != 0 else Vector3(1.0, 0.05, 0.06)
			_box(tool, center + edge + Vector3(0.0, 0.2, 0.0), size, RAIL_CAP)
			for post: float in [-0.42, 0.0, 0.42]:
				var at := Vector3(0.0, 0.0, post) if side.x != 0 else Vector3(post, 0.0, 0.0)
				_box(tool, center + edge + at + Vector3(0.0, 0.1, 0.0), Vector3(0.06, 0.16, 0.06), RAIL)
	if count == 0:
		_bridges.mesh = null
	else:
		tool.set_material(ToyMesh.material())
		_bridges.mesh = tool.commit()
	rebuilds += 1


static func _box(tool: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [
		[Vector3.UP, [Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]],
		[Vector3.DOWN, [Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(-1, -1, -1)]],
		[Vector3.RIGHT, [Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1)]],
		[Vector3.LEFT, [Vector3(-1, -1, 1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, 1, 1)]],
		[Vector3.BACK, [Vector3(1, -1, 1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1)]],
		[Vector3.FORWARD, [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]],
	]
	tool.set_color(color)
	for face: Array in faces:
		var normal: Vector3 = face[0]
		var quad: Array = face[1]
		var points: Array[Vector3] = []
		for corner: Vector3 in quad:
			points.append(center + corner * h)
		tool.set_normal(normal)
		# Quads are listed clockwise seen from outside, Godot's front-face winding.
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(points[index])
