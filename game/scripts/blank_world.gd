extends Node3D
## The blank-canvas farm: a square of land the player lays out in Build mode.
## Everything here is drawn from Game.layout; call the refresh_* functions after changing it.

const HOUSE_SIZE := 3 # build tiles

var size := Game.LAND_SIZE
var _ground: Node3D
var _roads: Node3D
var _props: Node3D
var _prop_nodes := {} # id -> Node3D
var house_node: Node3D
var stop_node: Node3D
var field_node: Node3D
var _parcels: Node3D
var _parcel_nodes := {} # parcel id -> Node3D (crop cover + blocker + price label)


func _ready() -> void:
	_build_ground()
	_roads = Node3D.new()
	_roads.name = "Roads"
	add_child(_roads)
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	for p in Game.layout.get("props", []):
		if Game.owned(Vector2i(p.x, p.z)):
			_add_prop(p)
	_parcels = Node3D.new()
	_parcels.name = "ParcelsForSale"
	add_child(_parcels)
	for pc in Game.parcels():
		if not pc.id in Game.layout.get("owned", []):
			_add_parcel(pc)
	_build_lane()
	refresh_roads()
	refresh_house()
	refresh_stop()
	refresh_field()


func _build_ground() -> void:
	_ground = Node3D.new()
	_ground.name = "Ground"
	add_child(_ground)
	FarmLook._build_table()
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	top.mesh = pm
	top.material_override = FarmLook._table.get("M_Grass")
	_ground.add_child(top)
	var side := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size, 1.6, size)
	side.mesh = bm
	side.material_override = FarmLook._table.get("M_SoilSide")
	side.position.y = -0.81
	_ground.add_child(side)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size, 1.0, size)
	cs.shape = bs
	cs.position.y = -0.5
	body.add_child(cs)
	_ground.add_child(body)
	# Low invisible walls so the farmer can't walk off the edge.
	for i in 4:
		var w := StaticBody3D.new()
		var wc := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(size + 2, 2.0, 0.4) if i < 2 else Vector3(0.4, 2.0, size + 2)
		wc.shape = wb
		var h := size * 0.5 + 0.2
		wc.position = [Vector3(0, 1, -h), Vector3(0, 1, h), Vector3(-h, 1, 0), Vector3(h, 1, 0)][i]
		w.add_child(wc)
		_ground.add_child(w)


# ---------- land for sale ----------
func _add_parcel(pc: Dictionary) -> void:
	var r: Rect2i = pc.rect
	var root := Node3D.new()
	root.name = "Parcel%d" % pc.id
	root.position = Vector3(-size * 0.5 + r.position.x, 0, -size * 0.5 + r.position.y)
	_parcels.add_child(root)
	var w := float(r.size.x)
	var h := float(r.size.y)
	if pc.kind == "wheat":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w - 0.2, 0.34, h - 0.2)
		bm.material = FarmLook._table.get("M_WheatMass") # surface material, so seasons find it
		mi.mesh = bm
		mi.position = Vector3(w * 0.5, 0.17, h * 0.5)
		root.add_child(mi)
	else:
		# Rice paddy: shallow water with rows of green shoots, inside a low earth bund.
		var bund := FarmPieces.mat("8a6a44", 0.95)
		for e in [[Vector3(w, 0.1, 0.16), Vector3(w * 0.5, 0.05, 0.08)], [Vector3(w, 0.1, 0.16), Vector3(w * 0.5, 0.05, h - 0.08)],
				[Vector3(0.16, 0.1, h), Vector3(0.08, 0.05, h * 0.5)], [Vector3(0.16, 0.1, h), Vector3(w - 0.08, 0.05, h * 0.5)]]:
			FarmPieces._box(root, e[0], e[1], bund)
		var water := StandardMaterial3D.new()
		water.albedo_color = Color("7fb9b8")
		water.roughness = 0.08
		water.metallic_specular = 0.8
		FarmPieces._box(root, Vector3(w - 0.3, 0.03, h - 0.3), Vector3(w * 0.5, 0.03, h * 0.5), water)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var blade := BoxMesh.new()
		blade.size = Vector3(0.05, 0.26, 0.05)
		blade.material = FarmPieces.mat("6cbf45", 0.8, "grass")
		mm.mesh = blade
		var nx := int((w - 0.5) / 0.33)
		var nz := int((h - 0.5) / 0.33)
		mm.instance_count = nx * nz
		var k := 0
		for i in nx:
			for j in nz:
				var jitter := Vector3(sin(i * 12.9 + j * 4.1) * 0.04, 0, cos(i * 7.3 + j * 9.7) * 0.04)
				mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, i * 0.7 + j), Vector3(0.4 + i * 0.33, 0.15, 0.4 + j * 0.33) + jitter))
				k += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		root.add_child(mmi)
	# You can't walk into land you don't own.
	FarmPieces._body(root, Vector3(w, 1.4, h), Vector3(w * 0.5, 0.7, h * 0.5))
	var label := Label3D.new()
	label.text = "For sale\n%s coins" % _fmt(pc.price)
	label.font = UiKit.font(true)
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.006
	label.modulate = Color("fff7e8")
	label.outline_modulate = Color("8a5a36")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(w * 0.5, 0.9, h * 0.5)
	label.visible = false
	label.name = "PriceLabel"
	root.add_child(label)
	_parcel_nodes[pc.id] = root


static func _fmt(n: int) -> String:
	var t := str(n)
	return t if t.length() <= 3 else t.substr(0, t.length() - 3) + "," + t.substr(t.length() - 3)


func show_parcel_labels(on: bool) -> void:
	for id in _parcel_nodes:
		var l: Label3D = _parcel_nodes[id].get_node_or_null("PriceLabel")
		if l:
			l.visible = on


## Buy a parcel: the crops go, it becomes yours (with whatever trees and rocks were there).
func buy_parcel(id: int) -> void:
	var owned: Array = Game.layout.get("owned", [])
	if id in owned:
		return
	owned.append(id)
	Game.layout.owned = owned
	if _parcel_nodes.has(id):
		_parcel_nodes[id].queue_free()
		_parcel_nodes.erase(id)
	for p in Game.layout.get("props", []):
		if not _prop_nodes.has(p.id) and Game.owned(Vector2i(p.x, p.z)):
			_add_prop(p)


## The country lane from your gate south to the village, plus two gate posts.
func _build_lane() -> void:
	var lane := Node3D.new()
	lane.name = "Lane"
	add_child(lane)
	for z in range(Game.GATE.y + 1, size):
		var n := FarmPieces.road_tile("road", z)
		n.position = Game.tile_world(Game.LANE_X, z)
		lane.add_child(n)
	var post := FarmPieces.mat("8a5a36")
	var gp := Game.tile_world(Game.GATE.x, Game.GATE.y) + Vector3(0, 0, 0.5)
	for sx in [-0.55, 0.55]:
		FarmPieces._box(lane, Vector3(0.12, 0.7, 0.12), gp + Vector3(sx, 0.35, 0), post)
		FarmPieces._box(lane, Vector3(0.2, 0.06, 0.2), gp + Vector3(sx, 0.72, 0), FarmPieces.mat("f0a529"))


# ---------- props (trees, rocks) ----------
func _add_prop(p: Dictionary) -> void:
	var n: Node3D = FarmPieces.tree(p.v) if p.kind == "tree" else FarmPieces.rock(p.v)
	n.position = Game.tile_world(p.x, p.z)
	n.rotation.y = p.v * 1.7
	_props.add_child(n)
	_prop_nodes[p.id] = n


func prop_at(t: Vector2i) -> Dictionary:
	if not Game.owned(t):
		return {}
	for p in Game.layout.get("props", []):
		if p.x == t.x and p.z == t.y:
			return p
	return {}


func remove_prop(id: int) -> void:
	var list: Array = Game.layout.props
	for i in list.size():
		if list[i].id == id:
			list.remove_at(i)
			break
	if _prop_nodes.has(id):
		_prop_nodes[id].queue_free()
		_prop_nodes.erase(id)


# ---------- roads ----------
func refresh_roads() -> void:
	for c in _roads.get_children():
		c.queue_free()
	var roads: Dictionary = Game.layout.get("roads", {})
	for key in roads:
		var t := key_tile(key)
		var n := FarmPieces.road_tile(roads[key], t.x * 131 + t.y)
		n.position = Game.tile_world(t.x, t.y)
		_roads.add_child(n)


static func key_tile(key: String) -> Vector2i:
	var parts := key.split(",")
	return Vector2i(int(parts[0]), int(parts[1]))


static func tile_key(t: Vector2i) -> String:
	return "%d,%d" % [t.x, t.y]


# ---------- house ----------
func refresh_house() -> void:
	if house_node:
		house_node.queue_free()
		house_node = null
	var h: Dictionary = Game.layout.get("house", {})
	if h.is_empty():
		return
	house_node = FarmPieces.cabin()
	house_node.position = Game.tile_world(h.x, h.z)
	house_node.rotation.y = h.rot
	add_child(house_node)


static func house_tiles(h: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if h.is_empty():
		return out
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append(Vector2i(h.x + dx, h.z + dz))
	return out


static func house_front(h: Dictionary) -> Vector3:
	var r: float = h.get("rot", 0.0)
	return Vector3(sin(r), 0, cos(r))


## Where the farmer walks to go to bed: just outside the front door.
func door_point() -> Vector3:
	var h: Dictionary = Game.layout.get("house", {})
	if h.is_empty():
		return Vector3.INF
	return Game.tile_world(h.x, h.z) + house_front(h) * 1.7


func wake_point() -> Vector3:
	var d := door_point()
	if d == Vector3.INF:
		return Game.tile_world(Game.GATE.x - 1, Game.GATE.y - 1) + Vector3(0, 0.05, 0)
	return d + house_front(Game.layout.house) * 0.5 + Vector3(0, 0.05, 0)


# ---------- truck stop ----------
func refresh_stop() -> void:
	if stop_node:
		stop_node.queue_free()
		stop_node = null
	var s: Dictionary = Game.layout.get("stop", {})
	if s.is_empty():
		return
	stop_node = FarmPieces.truck_stop()
	stop_node.position = Game.tile_world(s.x, s.z)
	var route := road_route(Vector2i(s.x, s.z))
	if route.size() > 1:
		var d: Vector2i = route[1] - route[0]
		stop_node.rotation.y = atan2(float(d.x), float(d.y))
	add_child(stop_node)


## Road tiles from the stop to your gate (shortest), or [] if not connected.
func road_route(from: Vector2i) -> Array[Vector2i]:
	var roads: Dictionary = Game.layout.get("roads", {})
	var out: Array[Vector2i] = []
	if roads.get(tile_key(from), "") != "road":
		return out
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var goal := Vector2i(-1, -1)
	while not queue.is_empty():
		var t: Vector2i = queue.pop_front()
		if t == Game.GATE:
			goal = t
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if not prev.has(n) and roads.get(tile_key(n), "") == "road":
				prev[n] = t
				queue.append(n)
	if goal == Vector2i(-1, -1):
		return out
	var t := goal
	while t != from:
		out.push_front(t)
		t = prev[t]
	out.push_front(from)
	return out


## The truck's drive: world points from the stop, along the road, off the land's edge.
func truck_path() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var s: Dictionary = Game.layout.get("stop", {})
	if s.is_empty():
		return pts
	var route := road_route(Vector2i(s.x, s.z))
	for t in route:
		pts.append(Game.tile_world(t.x, t.y) + Vector3(0, 0.04, 0))
	if route.size() >= 1:
		# Out through the gate and down the lane to the village.
		pts.append(Game.tile_world(Game.LANE_X, size - 1) + Vector3(0, 0.04, 0))
		pts.append(Game.tile_world(Game.LANE_X, size - 1) + Vector3(0, 0.04, 7.0))
	return pts


# ---------- field ----------
func refresh_field() -> void:
	if field_node:
		field_node.queue_free()
		field_node = null
	var f: Dictionary = Game.layout.get("field", {})
	if f.is_empty():
		return
	field_node = FarmPieces.field_bed(f.w, f.h)
	field_node.position = field_origin(f) - Vector3(0, 0.1, 0)
	add_child(field_node)


## Top-left corner of a field zone, at soil height (what FarmPlot uses as its origin).
static func field_origin(f: Dictionary) -> Vector3:
	return Vector3(-Game.LAND_SIZE * 0.5 + f.x, 0.1, -Game.LAND_SIZE * 0.5 + f.z)


static func field_tiles(f: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if f.is_empty():
		return out
	for i in f.w:
		for j in f.h:
			out.append(Vector2i(f.x + i, f.z + j))
	return out


# ---------- occupancy ----------
## What's on each build tile: "house", "road", "path", "stop", "field", "tree", "rock".
func occupancy(skip := "") -> Dictionary:
	var occ := {}
	for p in Game.layout.get("props", []):
		if Game.owned(Vector2i(p.x, p.z)):
			occ[Vector2i(p.x, p.z)] = p.kind
	var roads: Dictionary = Game.layout.get("roads", {})
	for key in roads:
		occ[key_tile(key)] = roads[key]
	if skip != "field":
		for t in field_tiles(Game.layout.get("field", {})):
			occ[t] = "field"
	if skip != "house":
		for t in house_tiles(Game.layout.get("house", {})):
			occ[t] = "house"
	var s: Dictionary = Game.layout.get("stop", {})
	if not s.is_empty() and skip != "stop":
		occ[Vector2i(s.x, s.z)] = "stop"
	return occ
