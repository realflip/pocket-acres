extends Node3D
## The blank-canvas farm: a square of land the player lays out in Build mode.
## Everything here is drawn from Game.layout; call the refresh_* functions after changing it.

const HOUSE_SIZE := 3 # build tiles
## Countryside around your land (looks only): this many tiles on each side.
const RING := 5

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
var _fence: Node3D
var _decor: Node3D
var _decor_queued := false

## Decor colours by season: grass tufts, bushes.
const TUFT := {"spring": "6cbd45", "summer": "5aa83a", "autumn": "b5a64a", "winter": "e6ecef"}
const BUSH := {"spring": ["4f9a3a", "6cbd45"], "summer": ["3f8a30", "5aa83a"],
	"autumn": ["b9772e", "d39a3c"], "winter": ["cfdad5", "e6ecef"]}
const FLOWERS := {"spring": ["f6f1e7", "f2c94c", "e86a8a", "b49be0"], "summer": ["f6f1e7", "f2c94c", "e86a8a", "f08a4b"],
	"autumn": ["f2c94c", "f08a4b"], "winter": []}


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
	_build_countryside()
	refresh_roads()
	refresh_house()
	refresh_stop()
	refresh_field()
	refresh_fence()
	refresh_decor()
	Game.day_started.connect(func(_d): queue_decor())


func _build_ground() -> void:
	_ground = Node3D.new()
	_ground.name = "Ground"
	add_child(_ground)
	FarmLook._build_table()
	var total := size + RING * 2
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(total, total)
	top.mesh = pm
	top.material_override = FarmLook._table.get("M_Grass")
	_ground.add_child(top)
	# A diorama slab: a grass lip that overhangs a little, a thick soil layer, then stone.
	var lip := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(total + 0.12, 0.16, total + 0.12)
	lip.mesh = lm
	lip.material_override = FarmLook._table.get("M_Grass")
	lip.position.y = -0.085
	_ground.add_child(lip)
	var side := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(total, 1.2, total)
	side.mesh = bm
	side.material_override = FarmLook._table.get("M_SoilSide")
	side.position.y = -0.76
	_ground.add_child(side)
	var base := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(total - 0.1, 0.55, total - 0.1)
	base.mesh = rm
	base.material_override = FarmPieces.mat("8f8274", 0.95)
	base.position.y = -1.6
	_ground.add_child(base)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(total, 1.0, total)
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
		# Rows of wheat over bare soil (the soil shows between the rows, and all winter).
		FarmPieces._box(root, Vector3(w - 0.16, 0.05, h - 0.16), Vector3(w * 0.5, 0.025, h * 0.5), FarmPieces.mat("8a5f3c", 0.98))
		var along_x: bool = pc.id % 2 == 0
		var length := (w if along_x else h) - 0.5
		var across := h if along_x else w
		var n := int((across - 0.3) / 0.55)
		var off := (across - n * 0.55) * 0.5
		# Each row is a soft, rounded hedge of wheat (a capsule lying on its side).
		var cap := CapsuleMesh.new()
		cap.radius = 0.21
		cap.height = length
		cap.radial_segments = 10
		cap.rings = 3
		cap.material = FarmLook._table.get("M_WheatMass") # surface material, so seasons find it
		for k in n:
			var mi := MeshInstance3D.new()
			mi.mesh = cap
			var c := off + 0.275 + k * 0.55
			mi.position = Vector3(w * 0.5, 0.2, c) if along_x else Vector3(c, 0.2, h * 0.5)
			mi.rotation = Vector3(0, 0, PI / 2.0) if along_x else Vector3(PI / 2.0, 0, 0)
			mi.scale = Vector3(1.15, 1.0, 1.0) if along_x else Vector3(1.0, 1.0, 1.15)
			root.add_child(mi)
		# A couple of round bales left on the headland.
		if pc.id % 3 != 1:
			var hb := Node3D.new()
			hb.name = "A_crops_wheatStage_bales" # hidden in winter like the decorative wheat
			root.add_child(hb)
			FarmPieces.hay_bale(hb, Vector3(0.35, 0, 0.35), 0.3)
			FarmPieces.hay_bale(hb, Vector3(0.85, 0, 0.3), -0.2, 0.27)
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
		blade.size = Vector3(0.05, 0.34, 0.05)
		blade.material = FarmPieces.mat("6cbf45", 0.8, "grass")
		mm.mesh = blade
		var nx := int((w - 0.5) / 0.33)
		var nz := int((h - 0.5) / 0.33)
		mm.instance_count = nx * nz
		var k := 0
		for i in nx:
			for j in nz:
				var jitter := Vector3(sin(i * 12.9 + j * 4.1) * 0.04, 0, cos(i * 7.3 + j * 9.7) * 0.04)
				var tilt := Basis(Vector3.UP, i * 0.7 + j) * Basis(Vector3.RIGHT, sin(i * 3.1 + j * 1.7) * 0.18)
				mm.set_instance_transform(k, Transform3D(tilt, Vector3(0.4 + i * 0.33, 0.19, 0.4 + j * 0.33) + jitter))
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
	refresh_fence()
	queue_decor()


## The country lane from your gate south to the village, plus two gate posts.
func _build_lane() -> void:
	var lane := Node3D.new()
	lane.name = "Lane"
	add_child(lane)
	for z in range(Game.GATE.y + 1, size + RING):
		var n := FarmPieces.road_tile("road", z)
		n.position = Game.tile_world(Game.LANE_X, z)
		lane.add_child(n)
	# A farm gate: two tall posts, a beam across and a little sign.
	var post := FarmPieces.mat("8a5a36")
	var gp := Game.tile_world(Game.GATE.x, Game.GATE.y) + Vector3(0, 0, 0.5)
	for sx in [-0.52, 0.52]:
		FarmPieces._box(lane, Vector3(0.16, 1.9, 0.16), gp + Vector3(sx, 0.95, 0), post)
		FarmPieces._box(lane, Vector3(0.22, 0.06, 0.22), gp + Vector3(sx, 1.92, 0), FarmPieces.mat("6b4428"))
	FarmPieces._box(lane, Vector3(1.4, 0.14, 0.14), gp + Vector3(0, 1.78, 0), post)
	FarmPieces._box(lane, Vector3(0.7, 0.26, 0.05), gp + Vector3(0, 1.52, 0.04), FarmPieces.mat("f0a529"))
	for sx in [-0.2, 0.2]:
		FarmPieces._box(lane, Vector3(0.03, 0.14, 0.03), gp + Vector3(sx, 1.66, 0.04), post)
	# Grass verges along the lane.
	for z in range(Game.GATE.y + 1, size + RING):
		for sx in [-0.46, 0.46]:
			FarmPieces._box(lane, Vector3(0.08, 0.04, 1.0), Game.tile_world(Game.LANE_X, z) + Vector3(sx, 0.02, 0), FarmPieces.mat("6aa344"))


# ---------- props (trees, rocks) ----------
func _add_prop(p: Dictionary) -> void:
	var n: Node3D
	match p.kind:
		"tree": n = FarmPieces.tree(p.v)
		"well": n = FarmPieces.well()
		_: n = FarmPieces.rock(p.v)
	n.position = Game.tile_world(p.x, p.z)
	n.rotation.y = p.v * 1.7 if p.kind != "well" else 0.4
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
	queue_decor()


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
	queue_decor()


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
	queue_decor()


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
	queue_decor()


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
		pts.append(Game.tile_world(Game.LANE_X, size - 1) + Vector3(0, 0.04, RING + 3.0))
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
	queue_decor()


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


# ---------- fence around your land ----------
## A wooden rail fence along the edge of the land you own, open at the gate.
func refresh_fence() -> void:
	if _fence:
		_fence.queue_free()
	_fence = Node3D.new()
	_fence.name = "Fence"
	add_child(_fence)
	var posts := {}
	var rails_x: Array[Vector3] = []
	var rails_z: Array[Vector3] = []
	for i in size:
		for j in size:
			var t := Vector2i(i, j)
			if not Game.owned(t):
				continue
			var c := Game.tile_world(i, j)
			for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if Game.owned(t + d):
					continue
				if t == Game.GATE and d == Vector2i(0, 1):
					continue # the gate opening
				var mid := c + Vector3(d.x, 0, d.y) * 0.5
				var along := Vector3(1, 0, 0) if d.y != 0 else Vector3(0, 0, 1)
				(rails_x if d.y != 0 else rails_z).append(mid)
				for e in [mid - along * 0.5, mid + along * 0.5]:
					posts["%.2f,%.2f" % [e.x, e.z]] = e
	var wood := FarmPieces.mat("a8754a")
	var rail := FarmPieces.mat("c08a58")
	_multi(_fence, _box_mesh(Vector3(0.1, 0.62, 0.1), wood), posts.values().map(func(p): return p + Vector3(0, 0.31, 0)))
	var rx: Array = []
	var rz: Array = []
	for m in rails_x:
		rx.append(m + Vector3(0, 0.24, 0))
		rx.append(m + Vector3(0, 0.46, 0))
	for m in rails_z:
		rz.append(m + Vector3(0, 0.24, 0))
		rz.append(m + Vector3(0, 0.46, 0))
	_multi(_fence, _box_mesh(Vector3(1.0, 0.07, 0.05), rail), rx)
	_multi(_fence, _box_mesh(Vector3(0.05, 0.07, 1.0), rail), rz)


static func _box_mesh(sz: Vector3, m: Material) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	b.material = m
	return b


## One MultiMesh of `mesh` at each position (Vector3) or transform (Transform3D) in `items`.
static func _multi(parent: Node3D, mesh: Mesh, items: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = items.size()
	for k in items.size():
		var it = items[k]
		mm.set_instance_transform(k, it if it is Transform3D else Transform3D(Basis(), it))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)
	return mmi


# ---------- little things: grass tufts, flowers, bushes ----------
func queue_decor() -> void:
	if _decor_queued or not is_inside_tree():
		return
	_decor_queued = true
	refresh_decor.call_deferred()


## Scatter grass tufts, flowers and the odd bush on free land you own. They're only looks:
## building over them is fine (they're re-scattered around whatever you build).
func refresh_decor() -> void:
	_decor_queued = false
	if _decor:
		_decor.queue_free()
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	var season := Game.season()
	var occ := occupancy()
	var door: Vector2i = Game.world_tile(door_point()) if not Game.layout.get("house", {}).is_empty() else Vector2i(-9, -9)
	var tufts: Array = []
	var heads := {} # colour -> Array[Transform3D]
	var leaves: Array = []
	var bush_a: Array = []
	var bush_b: Array = []
	var cols: Array = FLOWERS[season]
	var worn := door_path(occ)
	if not worn.is_empty():
		_draw_worn(worn)
	for i in size:
		for j in size:
			var t := Vector2i(i, j)
			if not Game.owned(t) or occ.has(t) or worn.has(t) or t == Game.GATE:
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = i * 7919 + j * 104729 + 17
			var c := Game.tile_world(i, j)
			for _k in rng.randi_range(2, 4):
				var p := c + Vector3(rng.randf_range(-0.42, 0.42), 0.0, rng.randf_range(-0.42, 0.42))
				for b in 3:
					var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
					basis = basis.scaled(Vector3.ONE * rng.randf_range(0.7, 1.2))
					tufts.append(Transform3D(basis, p + Vector3(rng.randf_range(-0.04, 0.04), 0.07, rng.randf_range(-0.04, 0.04))))
			var edge := false
			for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if not Game.owned(t + d):
					edge = true
			var roll := rng.randf()
			if edge and roll < 0.16:
				# A round bush against the fence.
				var bp := c + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
				var r0 := rng.randf_range(0.26, 0.34)
				bush_a.append(Transform3D(Basis().scaled(Vector3(r0, r0 * 0.85, r0) * 2.0), bp + Vector3(0, r0 * 0.7, 0)))
				for q in 2:
					var r1 := r0 * rng.randf_range(0.65, 0.8)
					var o := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
					bush_b.append(Transform3D(Basis().scaled(Vector3(r1, r1 * 0.85, r1) * 2.0), bp + o + Vector3(0, r1 * 0.6, 0)))
			elif roll < 0.3 and not cols.is_empty():
				# A little patch of flowers.
				var fp := c + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
				var col: String = cols[rng.randi() % cols.size()]
				if not heads.has(col):
					heads[col] = []
				for q in rng.randi_range(3, 6):
					var o := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
					heads[col].append(Transform3D(Basis(), fp + o + Vector3(0, rng.randf_range(0.12, 0.18), 0)))
					leaves.append(Transform3D(Basis().scaled(Vector3(1.0, 0.5, 1.0)), fp + o + Vector3(0, 0.05, 0)))
	# Sparser, taller grass out in the countryside.
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 4242
	for i in range(-RING, size + RING):
		for j in range(-RING, size + RING):
			if i >= 0 and j >= 0 and i < size and j < size:
				continue
			if i == Game.LANE_X and j >= size:
				continue
			for _k in rng2.randi_range(1, 3):
				var p := Game.tile_world(i, j) + Vector3(rng2.randf_range(-0.45, 0.45), 0.08, rng2.randf_range(-0.45, 0.45))
				for b in 3:
					var basis := Basis(Vector3.UP, rng2.randf() * TAU) * Basis(Vector3.RIGHT, rng2.randf_range(-0.35, 0.35))
					tufts.append(Transform3D(basis.scaled(Vector3.ONE * rng2.randf_range(0.9, 1.4)), p))
	var blade := PrismMesh.new()
	blade.size = Vector3(0.07, 0.16, 0.015)
	blade.material = FarmPieces.mat(TUFT[season], 0.9)
	_multi(_decor, blade, tufts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not leaves.is_empty():
		var leaf := SphereMesh.new()
		leaf.radius = 0.06
		leaf.height = 0.12
		leaf.radial_segments = 6
		leaf.rings = 3
		leaf.material = FarmPieces.mat(TUFT[season], 0.9)
		_multi(_decor, leaf, leaves).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for col in heads:
		var head := SphereMesh.new()
		head.radius = 0.045
		head.height = 0.08
		head.radial_segments = 6
		head.rings = 3
		head.material = FarmPieces.mat(col, 0.7)
		_multi(_decor, head, heads[col]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A hedgerow just outside your land (round bushes in a row), open where the lane leaves.
	var hrng := RandomNumberGenerator.new()
	hrng.seed = 99
	var hh := size * 0.5 + 0.6
	var lane_x := Game.tile_world(Game.LANE_X, 0).x
	var step := 0.42
	var count := int((size + 1.4) / step)
	for side in 4:
		for k in count + 1:
			var u := -hh + k * step
			var p: Vector3 = [Vector3(u, 0, -hh), Vector3(u, 0, hh), Vector3(-hh, 0, u), Vector3(hh, 0, u)][side]
			if side == 1 and absf(u - lane_x) < 0.75:
				continue
			var r := hrng.randf_range(0.27, 0.34)
			var o := Vector3(hrng.randf_range(-0.06, 0.06), 0, hrng.randf_range(-0.06, 0.06))
			(bush_a if k % 2 == 0 else bush_b).append(Transform3D(Basis().scaled(Vector3(r, r * 0.95, r) * 2.0), p + o + Vector3(0, r * 0.8, 0)))
	for pair in [[bush_a, 0], [bush_b, 1]]:
		if (pair[0] as Array).is_empty():
			continue
		var puff := SphereMesh.new()
		puff.radius = 0.5
		puff.height = 1.0
		puff.radial_segments = 9
		puff.rings = 5
		puff.material = FarmPieces.mat(BUSH[season][pair[1]], 0.9)
		_multi(_decor, puff, pair[0])


# ---------- a worn path to the front door ----------
## Tiles of a worn footpath from the cabin door to the nearest road or path (shortest, over
## free land). Just the door tile if nothing's reachable; empty without a cabin.
func door_path(occ: Dictionary) -> Dictionary:
	var out := {}
	var h: Dictionary = Game.layout.get("house", {})
	if h.is_empty():
		return out
	var start := Game.world_tile(door_point())
	if not Game.owned(start) or occ.has(start):
		return out
	var prev := {start: start}
	var queue: Array[Vector2i] = [start]
	var goal := Vector2i(-1, -1)
	while not queue.is_empty():
		var t: Vector2i = queue.pop_front()
		var done := false
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if occ.get(n, "") in ["road", "path", "stop"]:
				goal = t
				done = true
				break
		if done:
			break
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if not prev.has(n) and Game.owned(n) and not occ.has(n) and prev.size() < 120:
				prev[n] = t
				queue.append(n)
	if goal == Vector2i(-1, -1):
		out[start] = true
		return out
	var t := goal
	while true:
		out[t] = true
		if t == start:
			break
		t = prev[t]
	return out


func _draw_worn(tiles: Dictionary) -> void:
	var m: Material = FarmLook._table.get("M_Path")
	var parts: Array = []
	for t in tiles:
		var c := Game.tile_world(t.x, t.y)
		parts.append(Transform3D(Basis().scaled(Vector3(0.62, 1, 0.62)), c + Vector3(0, 0.008, 0)))
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			var occ_n: bool = tiles.has(n) or Game.layout.get("roads", {}).has(tile_key(n))
			if occ_n:
				var half := Vector3(d.x, 0, d.y) * 0.3
				var sz := Vector3(0.6 if d.x != 0 else 0.5, 1, 0.6 if d.y != 0 else 0.5)
				parts.append(Transform3D(Basis().scaled(sz), c + half + Vector3(0, 0.008, 0)))
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	pm.material = m if m else FarmPieces.mat("cfa66e")
	_multi(_decor, pm, parts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------- countryside around your land (looks only) ----------
func _build_countryside() -> void:
	var cs := Node3D.new()
	cs.name = "Countryside"
	add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var half := size * 0.5
	var hx := Game.tile_world(Game.LANE_X, 0).x
	# A pond in the north-east corner.
	var pc := Vector3(half + 3.0, 0, -half - 3.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("6fb3c4")
	water.roughness = 0.05
	water.metallic_specular = 0.9
	FarmPieces._cyl(cs, 1.6, 1.6, 0.04, pc + Vector3(0, 0.01, 0), water).scale = Vector3(1.0, 1.0, 0.7)
	for k in 14:
		var a := k * TAU / 14.0 + rng.randf_range(-0.1, 0.1)
		FarmPieces._ball(cs, rng.randf_range(0.1, 0.17), pc + Vector3(cos(a) * 1.65, 0.03, sin(a) * 1.15), FarmPieces.mat("a39b90", 0.95))
	for k in 5:
		var a := rng.randf() * TAU
		FarmPieces._cyl(cs, 0.012, 0.015, 0.5, pc + Vector3(cos(a) * 1.4, 0.25, sin(a) * 0.95), FarmPieces.mat("5f8f3a", 0.9))
	# Village cottages by the lane, at the far south edge.
	var lane_x := hx
	for v in 3:
		var c := FarmPieces.cottage(v)
		c.position = Vector3(lane_x + [-2.2, 2.3, -4.6][v], 0, half + [3.0, 3.4, 3.6][v])
		c.rotation.y = [0.0, PI, 0.2][v]
		cs.add_child(c)
	# Trees scattered around the outer edge, thicker towards the rim.
	for i in range(-RING, size + RING):
		for j in range(-RING, size + RING):
			if i >= -1 and j >= -1 and i <= size and j <= size:
				continue
			if absi(i - Game.LANE_X) <= 1 and j >= size:
				continue
			var p := Game.tile_world(i, j)
			if p.distance_to(pc) < 2.4:
				continue
			if p.z > half + 1.5 and absf(p.x - lane_x) < 6.0:
				continue # leave the village clear
			var rim := mini(mini(i + RING, j + RING), mini(size + RING - 1 - i, size + RING - 1 - j))
			if rng.randf() > (0.34 if rim <= 1 else 0.1):
				continue
			var tr := FarmPieces.tree(rng.randi_range(0, 7))
			for b in tr.find_children("*", "StaticBody3D", true, false):
				b.queue_free()
			tr.position = p + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			tr.rotation.y = rng.randf() * TAU
			cs.add_child(tr)
