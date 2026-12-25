extends Node3D
## The blank-canvas farm: a square of land the player lays out in Build mode.
## Everything here is drawn from Game.layout; call the refresh_* functions after changing it.

const HOUSE_SIZE := 3 # build tiles
## Countryside around your land (looks only): this many tiles on each side.
const RING := 5
var yard_drawn := false # build-8x: for tests
## The country road along the south edge of the board: its tile row (your lane meets it here).
var ROAD_ROW: int = Game.LAND_SIZE + 2

var size := Game.LAND_SIZE
var _ground: Node3D
var _roads: Node3D
var _ornaments: Node3D
var _lamp_t := 0.0
var _props: Node3D
var _prop_nodes := {} # id -> Node3D
var house_node: Node3D
var stop_node: Node3D
var field_node: Node3D
var _parcels: Node3D
var _parcel_nodes := {} # parcel id -> Node3D (crop cover + blocker + price label)
var _fence: Node3D
## Fence post tops (world space), for the birds to sit on.
var fence_posts: Array = []
## Life beyond the fence (see CountrysideLife): the pond, the railway, the village, the mailbox.
var pond_center := Vector3.INF
## The fishing dock on the pond's farm side (build-8b) and where the rowboat ties up beside it.
var dock_pos := Vector3.INF
var dock_yaw := 0.0
var boat_mooring := Vector3.INF
const DOCK_ANGLE := 0.75 * PI # round the pond's rim, towards your farm
var track_z := 0.0
var road_z_world := 0.0
var village_houses: Array = [] # world positions
var mailbox_pos := Vector3.INF
## The village notice board beside the lane, next to your mailbox (click either one).
var notice_pos := Vector3.INF
var stall_pos := Vector3.INF # build-8o: your roadside stall (the honesty stand at the lane corner)
var _notes: Node3D
var _notice_mark: Label3D
var _notes_sig := ""
var _decor: Node3D
var _decor_queued := false
## The fields for sale share a few materials so the seasons can recolour them in one go.
var _parcel_mats := {}
var _rice_nodes: Array = []
var _crop_nodes: Array = [] # wheat and corn on the fields for sale
const PARCEL_LOOK := {
	"spring": {"verge": "6aa344", "soil": "8a5f3c", "bund": "8a6a44", "water": "7fb9b8", "rice": "7cc24e"},
	"summer": {"verge": "5f9e3c", "soil": "8a5f3c", "bund": "8a6a44", "water": "7fb9b8", "rice": "5aa83a"},
	"autumn": {"verge": "a8a04a", "soil": "86603d", "bund": "8a6a44", "water": "8db8ae", "rice": "d8b84e"},
	"winter": {"verge": "e3e9eb", "soil": "e8eef0", "bund": "d9e0e2", "water": "c9dde3", "rice": "c9b98a"},
}
signal props_added
var pen_node: Node3D
var _piece_nodes := {} # piece id -> Node3D
var _nav: AStarGrid2D
var _nav_dirty := true
const NAV := 4 # walking-grid cells per build tile
## Offsets checked around each point of a straightened path (about the farmer's width).
const CLEARANCE := [Vector3(0.12, 0, 0), Vector3(-0.12, 0, 0), Vector3(0, 0, 0.12), Vector3(0, 0, -0.12),
	Vector3(0.09, 0, 0.09), Vector3(-0.09, 0, 0.09), Vector3(0.09, 0, -0.09), Vector3(-0.09, 0, -0.09)]
## Buildings, props and decor are padded by this much on the walking grid: the farmer is
## 0.22 wide, so a route through the cell right beside a box would rub against it and stick.
## (Pen fences and greenhouse walls aren't padded, so gates and doors stay open.)
const BODY_PAD := 0.16
const _PAD2 := Vector2(BODY_PAD, BODY_PAD)
## Other things in the way that aren't part of the layout (the parked truck): [centre, half size, rot].
var nav_blockers: Array = []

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
	refresh_ornaments()
	refresh_house()
	refresh_stop()
	refresh_field()
	refresh_pen()
	refresh_pieces()
	refresh_fence()
	refresh_decor()
	Game.day_started.connect(func(_d):
		queue_decor()
		_season_parcels())
	_season_parcels()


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
		# build-8m: at the outer rim of the countryside (you can walk out to the lane pond now).
		wb.size = Vector3(size + RING * 2, 2.0, 0.4) if i < 2 else Vector3(0.4, 2.0, size + RING * 2)
		wc.shape = wb
		var h := size * 0.5 + RING - 0.2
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
	# The crop sits inside a grass verge (meadow between the plots) and a low fence.
	const INSET := 0.45
	var cw := w - INSET * 2
	var ch := h - INSET * 2
	var plot := Node3D.new()
	plot.position = Vector3(INSET, 0, INSET)
	root.add_child(plot)
	FarmPieces.plot_fence(plot, Vector3(-0.1, 0, -0.1), cw + 0.2, ch + 0.2, false)
	if pc.kind == "wheat":
		# Rows of wheat over bare soil (the soil shows between the rows, and all winter).
		FarmPieces._box(plot, Vector3(cw, 0.05, ch), Vector3(cw * 0.5, 0.025, ch * 0.5), _pmat("soil"))
		var along_x: bool = pc.id % 2 == 0
		# Rows of full, tall wheat: clumps of stalks with ears, swaying.
		var crop := CropFields.plant_rows("wheat", cw, ch, along_x, pc.id * 977, Settings.high_graphics())
		crop.position.y = 0.04
		plot.add_child(crop)
		_crop_nodes.append(crop)
		# A couple of round bales left on the headland.
		if pc.id % 3 != 1:
			var hb := Node3D.new()
			hb.name = "A_crops_wheatStage_bales" # hidden in winter like the decorative wheat
			root.add_child(hb)
			FarmPieces.hay_bale(hb, Vector3(0.22, 0, h * 0.5), 0.3, 0.2)
			FarmPieces.hay_bale(hb, Vector3(0.24, 0, h * 0.5 + 0.45), -0.2, 0.19)
	else:
		# A rice paddy (build-8a; these grew corn before rice existed): rows of rice standing
		# in shallow water over the soil.
		FarmPieces._box(plot, Vector3(cw, 0.05, ch), Vector3(cw * 0.5, 0.025, ch * 0.5), _pmat("soil"))
		var water := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(cw, 0.01, ch)
		water.mesh = wm
		water.position = Vector3(cw * 0.5, 0.055, ch * 0.5)
		water.material_override = _paddy_mat()
		water.name = "Paddy"
		plot.add_child(water)
		var crop := CropFields.plant_rows("rice", cw, ch, pc.id % 2 == 1, pc.id * 613, Settings.high_graphics())
		crop.position.y = 0.04
		plot.add_child(crop)
		_crop_nodes.append(crop)
	# You can't walk into land you don't own.
	FarmPieces._body(root, Vector3(w, 1.4, h), Vector3(w * 0.5, 0.7, h * 0.5))
	var label := Label3D.new()
	label.text = parcel_label(pc)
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


## "For sale / 2,100 coins", plus the price with its crop in summer and autumn.
static func parcel_label(pc: Dictionary) -> String:
	if Game.parcel_crop_on_sale():
		return "For sale\n%s coins\nwith its %s %s" % [_fmt(pc.price), Game.parcel_crop(pc), _fmt(Game.parcel_crop_price(pc))]
	return "For sale\n%s coins" % _fmt(pc.price)


static func _fmt(n: int) -> String:
	var t := str(n)
	return t if t.length() <= 3 else t.substr(0, t.length() - 3) + "," + t.substr(t.length() - 3)


func show_parcel_labels(on: bool) -> void:
	for id in _parcel_nodes:
		var l: Label3D = _parcel_nodes[id].get_node_or_null("PriceLabel")
		if l:
			l.visible = on


## Buy a parcel: it becomes yours. Bare: the crop goes (whatever trees and rocks were there
## show up). with_crop: the whole parcel becomes a big field (the crop is planted by
## main.plant_bought_crop once the plot knows the new field); anything in it is cleared.
func buy_parcel(id: int, with_crop := false) -> void:
	var owned: Array = Game.layout.get("owned", [])
	if id in owned:
		return
	owned.append(id)
	Game.layout.owned = owned
	if with_crop:
		var r: Rect2i = Game.parcels()[id].rect
		Game.layout.props = (Game.layout.get("props", []) as Array).filter(func(p): return not r.has_point(Vector2i(p.x, p.z)))
		Game.layout.fields.append({"x": r.position.x, "z": r.position.y, "w": r.size.x, "h": r.size.y, "kind": "big"})
		refresh_field()
	if _parcel_nodes.has(id):
		_parcel_nodes[id].queue_free()
		_parcel_nodes.erase(id)
	for p in Game.layout.get("props", []):
		if not _prop_nodes.has(p.id) and Game.owned(Vector2i(p.x, p.z)):
			_add_prop(p)
	refresh_fence()
	_nav_dirty = true
	queue_decor()


## The country lane from your gate south to the village, plus two gate posts.
func _build_lane() -> void:
	var lane := Node3D.new()
	lane.name = "Lane"
	add_child(lane)
	# The lane itself is painted into the grass (see _paint_paths).
	# A farm gate: two tall posts, a beam across and a little sign.
	var post := FarmPieces.mat("8a5a36")
	var gp := Game.tile_world(Game.GATE.x, Game.GATE.y) + Vector3(0, 0, 0.5)
	for sx in [-0.52, 0.52]:
		FarmPieces._box(lane, Vector3(0.16, 1.9, 0.16), gp + Vector3(sx, 0.95, 0), post)
		FarmPieces._box(lane, Vector3(0.22, 0.06, 0.22), gp + Vector3(sx, 1.92, 0), FarmPieces.mat("6b4428"))
	FarmPieces._box(lane, Vector3(1.4, 0.14, 0.14), gp + Vector3(0, 1.78, 0), post)
	# build-8k+: the sign carries your farm's name (both faces), and is as wide as the name needs.
	var sign := Node3D.new()
	sign.name = "GateSign"
	sign.position = gp + Vector3(0, 1.52, 0.12) # in front of the posts, so they don't hide the name
	lane.add_child(sign)
	_fill_name_board(sign)
	# build-8p: the lane/gate can be rebuilt while the farm stays loaded; skip a sign that's gone.
	Game.farm_name_changed.connect(func():
		if is_instance_valid(sign):
			_fill_name_board(sign))


# ---------- props (trees, rocks) ----------
func _add_prop(p: Dictionary) -> void:
	var n: Node3D
	match p.kind:
		"tree": n = FarmPieces.tree(p.v)
		"well": n = FarmPieces.well()
		"stump": n = FarmPieces.stump(p.v)
		"weed": n = FarmPieces.weed(p.v)
		"young_tree":
			# build-8l: a planted tree, growing: a little sapling, then a young tree.
			# build-9a (tester): it used to be a small copy of the full tree; now it starts as a twig.
			n = FarmPieces.young_tree(p.v, clampf(float(p.get("age", 0)) / float(Game.TREE_GROW_DAYS), 0.0, 1.0))
		"forage": n = FarmPieces.forage(Game.FORAGE_ITEMS[clampi(int(p.v), 0, Game.FORAGE_ITEMS.size() - 1)])
		_: n = FarmPieces.rock(p.v)
	n.position = Game.tile_world(p.x, p.z)
	n.rotation.y = p.v * 1.7 if p.kind != "well" else 0.4
	_props.add_child(n)
	_prop_nodes[p.id] = n


## The gate sign: an orange board with the farm's name on both faces, between the posts.
func _fill_name_board(sign: Node3D) -> void:
	for c in sign.get_children():
		sign.remove_child(c)
		c.queue_free()
	var nm := Game.farm_title()
	var lbls := UiKit.name_labels(nm, 0.92, 0.2, 0.0032)
	var bw: float = clampf(lbls[1] + 0.14, 0.7, 1.08)
	(lbls[0] as Node).free()
	FarmPieces._box(sign, Vector3(bw, 0.26, 0.05), Vector3.ZERO, FarmPieces.mat("f0a529"))
	for sx in [-0.2, 0.2]:
		FarmPieces._box(sign, Vector3(0.03, 0.14, 0.03), Vector3(sx, 0.14, 0), FarmPieces.mat("8a5a36"))
	for face in [1.0, -1.0]:
		var lb: Label3D = UiKit.name_labels(nm, 0.92, 0.2, 0.0032)[0]
		lb.position = Vector3(0, 0, 0.027 * face)
		lb.rotation.y = 0.0 if face > 0.0 else PI
		lb.name = "FarmName" if face > 0.0 else "FarmNameBack"
		lb.modulate = Color("5a3a22")
		sign.add_child(lb)


## Put a new prop on the land (the starting well you place in setup).
func add_prop(p: Dictionary) -> void:
	Game.layout.props.append(p)
	_add_prop(p)
	_nav_dirty = true
	queue_decor()


## Move a prop to another tile.
func move_prop(id: int, t: Vector2i) -> void:
	for p in Game.layout.get("props", []):
		if p.id == id:
			p.x = t.x
			p.z = t.y
			if _prop_nodes.has(id):
				_prop_nodes[id].position = Game.tile_world(t.x, t.y)
	_nav_dirty = true
	queue_decor()


## Weeds can't stay under anything you build: cut them away (no hay) when that happens.
func purge_weeds() -> void:
	var occ := occupancy()
	var gone: Array = []
	for p in Game.layout.get("props", []):
		if (p.kind == "weed" or p.kind == "forage") and occ.has(Vector2i(p.x, p.z)):
			gone.append(p.id)
	for id in gone:
		remove_prop(id)


## A couple of new weeds each morning on free land you own (up to Game.WEEDS_MAX).
func grow_weeds(day: int) -> void:
	var props: Array = Game.layout.get("props", [])
	var have := props.filter(func(p): return p.kind == "weed").size()
	if have >= Game.WEEDS_MAX:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7349 + 11
	var occ := occupancy()
	var taken := {}
	for p in props:
		taken[Vector2i(p.x, p.z)] = true
	var worn := door_path(occ)
	var next_id := 0
	for p in props:
		next_id = maxi(next_id, int(p.id) + 1)
	var added := 0
	for _t in 80:
		if added >= rng.randi_range(1, 2) or have + added >= Game.WEEDS_MAX:
			break
		var t := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		if not Game.owned(t) or occ.has(t) or taken.has(t) or worn.has(t) or t == Game.GATE:
			continue
		var p := {"id": next_id, "kind": "weed", "x": t.x, "z": t.y, "v": rng.randi_range(0, 3)}
		next_id += 1
		props.append(p)
		taken[t] = true
		_add_prop(p)
		added += 1
	if added > 0:
		queue_decor()
		props_added.emit()


# ---------- build-8l: planted trees and wild finds ----------
func _next_prop_id() -> int:
	var next_id := 0
	for p in Game.layout.get("props", []):
		next_id = maxi(next_id, int(p.id) + 1)
	return next_id


## Can a sapling go on tile t? "" if yes, else why not.
func sapling_problem(t: Vector2i) -> String:
	if not Game.owned(t):
		return "Plant it on your own land"
	var occ := occupancy()
	if occ.has(t) or not prop_at(t).is_empty():
		return "Plant it on open ground (not on a road, field or building)"
	if t == Game.GATE or t == Game.world_tile(get_parent().house_door) or t == Game.world_tile(get_parent().truck.stand_pos):
		return "Keep that spot clear: it's the way in"
	return ""


func plant_sapling(t: Vector2i) -> bool:
	if sapling_problem(t) != "":
		return false
	var p := {"id": _next_prop_id(), "kind": "young_tree", "x": t.x, "z": t.y, "v": randi_range(0, 11), "age": 0}
	Game.layout.props.append(p)
	_add_prop(p)
	_nav_dirty = true
	queue_decor()
	return true


## Each morning: planted trees grow a day (not in winter); grown ones become trees to chop.
func grow_trees() -> int:
	var grown := 0
	if Game.season() == "winter":
		return 0
	for p in Game.layout.get("props", []):
		# build-8z (Marlon): a stump you leave alone sprouts again after a few days.
		if p.kind == "stump" and Game.owned(Vector2i(p.x, p.z)):
			p["age"] = int(p.get("age", 0)) + 1
			if int(p.age) >= Game.STUMP_SPROUT_DAYS:
				p.kind = "young_tree"
				p["age"] = 0
				if _prop_nodes.has(p.id):
					_prop_nodes[p.id].queue_free()
					_prop_nodes.erase(p.id)
				_add_prop(p)
			continue
		if p.kind != "young_tree":
			continue
		p["age"] = int(p.get("age", 0)) + 1
		if int(p.age) >= Game.TREE_GROW_DAYS:
			p.kind = "tree"
			p.erase("age")
			grown += 1
		if _prop_nodes.has(p.id):
			_prop_nodes[p.id].queue_free()
			_prop_nodes.erase(p.id)
		_add_prop(p)
	return grown


## Each morning: yesterday's wild finds are gone and a few new ones appear on open ground near
## the edge of your land (this season's kinds).
func spawn_forage(day: int) -> int:
	var props: Array = Game.layout.get("props", [])
	for p in props.filter(func(q): return q.kind == "forage"):
		remove_prop(p.id)
	var kinds: Array = Game.FORAGE.get(Game.season(), [])
	if kinds.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 9157 + 3
	var occ := occupancy()
	var worn := door_path(occ)
	var taken := {}
	for p in props:
		taken[Vector2i(p.x, p.z)] = true
	var want := rng.randi_range(2, Game.FORAGE_MAX)
	var added := 0
	for _t in 200:
		if added >= want:
			break
		var t := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		if not Game.owned(t) or occ.has(t) or taken.has(t) or worn.has(t) or t == Game.GATE:
			continue
		# Near the edge: a tile you don't own (or the map edge) within 2 tiles.
		var edge := false
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var q := t + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= size or q.y >= size or not Game.owned(q):
					edge = true
		if not edge:
			continue
		var item: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		var p := {"id": _next_prop_id(), "kind": "forage", "x": t.x, "z": t.y, "v": Game.FORAGE_ITEMS.find(item)}
		props.append(p)
		taken[t] = true
		_add_prop(p)
		added += 1
	_nav_dirty = true
	return added


## One swing of the right tool. Returns true when the thing is done for (see finish_prop).
var _hits := {} # prop id -> swings so far today
func hit_prop(p: Dictionary) -> bool:
	var need: int = Game.CLEARING[p.kind].hits
	_hits[p.id] = int(_hits.get(p.id, 0)) + 1
	var n: Node3D = _prop_nodes.get(p.id)
	if n:
		var tw := create_tween()
		var base := n.rotation
		tw.tween_property(n, "rotation", base + Vector3(0.12, 0, 0.08), 0.06)
		tw.tween_property(n, "rotation", base - Vector3(0.06, 0, 0.04), 0.08)
		tw.tween_property(n, "rotation", base, 0.1)
	return _hits[p.id] >= need


## Done clearing: a tree falls and leaves a stump; everything else is gone.
func finish_prop(p: Dictionary) -> void:
	_hits.erase(p.id)
	if p.kind == "tree":
		var n: Node3D = _prop_nodes.get(p.id)
		if n:
			_prop_nodes.erase(p.id)
			var tw := create_tween()
			tw.tween_property(n, "rotation:z", PI / 2.0 * (1.0 if p.v % 2 == 0 else -1.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.25)
			tw.tween_callback(n.queue_free)
		p.kind = "stump"
		p["age"] = 0
		_add_prop(p)
		_nav_dirty = true
		return
	remove_prop(p.id)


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
	_nav_dirty = true
	queue_decor()


# ---------- roads ----------
func refresh_roads() -> void:
	_nav_dirty = true
	for c in _roads.get_children():
		c.queue_free()
	var roads: Dictionary = Game.layout.get("roads", {})
	for key in roads:
		var t := key_tile(key)
		if roads[key] == "road":
			continue # painted into the grass (see _paint_paths)
		var n := FarmPieces.road_tile(roads[key], t.x * 131 + t.y)
		n.position = Game.tile_world(t.x, t.y)
		n.rotation.y = path_angle(int(Game.layout.get("path_rot", {}).get(key, 0))) # build-9a
		_roads.add_child(n)
	_paint_paths()
	queue_decor()


## build-9a (tester): which way a path tile's stones run: 0 up-down, 1 diagonal, 2 across, 3 the
## other diagonal.
static func path_angle(step: int) -> float:
	return posmod(step, 4) * PI / 4.0


## Flower beds, hedges, benches, lamps and friends (Build mode's Decor tools).
func refresh_ornaments() -> void:
	_nav_dirty = true
	if _ornaments == null:
		_ornaments = Node3D.new()
		_ornaments.name = "Ornaments"
		add_child(_ornaments)
	for c in _ornaments.get_children():
		c.queue_free()
	var dec: Dictionary = Game.layout.get("decor", {})
	for key in dec:
		var t := key_tile(key)
		var n := FarmPieces.ornament(dec[key].kind, t.x * 97 + t.y * 13)
		n.position = Game.tile_world(t.x, t.y)
		n.rotation.y = float(dec[key].get("rot", 0.0))
		_ornaments.add_child(n)
		if int(dec[key].get("apples", 0)) > 0: # build-9d: ripe apples to pick
			var ab := WorldBubble.make("apple", "×%d" % int(dec[key].apples), "ready", "Apples to pick", true)
			ab.position = Vector3(0, 1.75, 0)
			n.add_child(ab)
	_lamp_t = 0.0
	queue_decor()


## Lamp posts light up in the evening.
func _process(delta: float) -> void:
	# Windmill sails turn.
	for n in get_tree().get_nodes_in_group("spin"):
		(n as Node3D).rotate_object_local(Vector3.BACK, delta * 0.7)
	if _notice_mark and _notice_mark.visible:
		_notice_mark.position.y = 1.62 + sin(Time.get_ticks_msec() / 260.0) * 0.06
	_lamp_t -= delta
	if _lamp_t > 0.0 or _ornaments == null:
		return
	_lamp_t = 1.0
	refresh_notice_board()
	var h := Game.hour()
	var on := 1.4 if (h >= 18.5 or h < 6.0) else 0.0
	for l in _ornaments.find_children("LampLight", "OmniLight3D", true, false):
		(l as OmniLight3D).light_energy = on


static func key_tile(key: String) -> Vector2i:
	var parts := key.split(",")
	return Vector2i(int(parts[0]), int(parts[1]))


static func tile_key(t: Vector2i) -> String:
	return "%d,%d" % [t.x, t.y]


# ---------- house ----------
func refresh_house() -> void:
	_nav_dirty = true
	if house_node:
		house_node.queue_free()
		house_node = null
	var h: Dictionary = Game.layout.get("house", {})
	if h.is_empty():
		return
	house_node = FarmPieces.house(int(h.get("level", 1)))
	var hp := int(h.get("paint", 0))
	if hp > 0:
		FarmPieces.apply_paint(house_node, ["siding", Game.WALL_HEX.cottage, Game.WALL_HEX.farmhouse][clampi(int(h.get("level", 1)) - 1, 0, 2)], Game.PAINTS[hp][1])
	if int(h.get("up", -1)) >= 0:
		_house_scaffold(house_node, int(h.up))
	var yd := yard_depth(h)
	yard_drawn = yd > 0
	if yard_drawn:
		FarmPieces.front_yard(house_node, int(h.get("level", 1)), yd)
	house_node.position = Game.tile_world(h.x, h.z)
	house_node.rotation.y = h.rot
	add_child(house_node)
	queue_decor()


## Scaffolding around the house while it's being upgraded, with a stack of planks.
func _house_scaffold(root: Node3D, done: int) -> void:
	var pole := FarmPieces.mat("b08a5a")
	var h := 2.4 + done * 0.15
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			FarmPieces._box(root, Vector3(0.05, h, 0.05), Vector3(sx * 1.42, h * 0.5, sz * 1.15 - 0.1), pole)
	var y := 0.6
	while y < h - 0.1:
		for sx in [-1, 1]:
			FarmPieces._box(root, Vector3(0.14, 0.03, 2.3), Vector3(sx * 1.4, y, -0.1), pole)
		y += 0.7
	var plank := FarmPieces.mat("c9a06a")
	for k in 4:
		FarmPieces._box(root, Vector3(0.9, 0.06, 0.16), Vector3(-1.0, 0.04 + k * 0.065, 1.42 - (k % 2) * 0.05), plank)


static func house_tiles(h: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if h.is_empty():
		return out
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append(Vector2i(h.x + dx, h.z + dz))
	return out


## build-8x (Marlon): the front yard: 2 rows of 3 tiles in front of the house, reserved so the
## yard (and later upgrades) always has room.
const YARD_DEPTH := 2
static func yard_tiles(h: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if h.is_empty():
		return out
	var r: float = h.get("rot", 0.0)
	var f := Vector2i(roundi(sin(r)), roundi(cos(r)))
	var side := Vector2i(f.y, -f.x)
	for k in range(2, 2 + YARD_DEPTH):
		for sd in [-1, 0, 1]:
			out.append(Vector2i(h.x, h.z) + f * k + side * sd)
	return out


## How many yard rows can be drawn (0-2): rows whose 3 tiles are yours and free, from the
## house outward (the first cabin's second row is often land you haven't bought yet).
func yard_depth(h: Dictionary) -> int:
	if h.is_empty():
		return 0
	var occ := occupancy("yard_check", false)
	var tiles := yard_tiles(h)
	var d := 0
	for row in YARD_DEPTH:
		for k in 3:
			var t: Vector2i = tiles[row * 3 + k]
			if not Game.owned(t) or (occ.has(t) and occ[t] != "yard"):
				return d
		d += 1
	return d


func yard_ok(h: Dictionary) -> bool:
	return yard_depth(h) == YARD_DEPTH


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
		# Out through the gate, down the lane, then east along the country road to the village.
		var road_z := Game.tile_world(0, ROAD_ROW).z
		pts.append(Game.tile_world(Game.LANE_X, size - 1) + Vector3(0, 0.04, 0))
		pts.append(Vector3(Game.tile_world(Game.LANE_X, 0).x, 0.04, road_z - 0.25))
		pts.append(Vector3(Game.tile_world(Game.LANE_X, 0).x + 0.6, 0.04, road_z + 0.15))
		pts.append(Vector3(size * 0.5 + RING + 3.0, 0.04, road_z + 0.15))
	return pts


# ---------- field ----------
func refresh_field() -> void:
	_nav_dirty = true
	refresh_irrigation()
	if field_node:
		field_node.queue_free()
		field_node = null
	if Game.fields().is_empty():
		return
	field_node = Node3D.new()
	field_node.name = "Fields"
	add_child(field_node)
	for f in Game.fields():
		var bed := FarmPieces.field_bed(f.w, f.h, Game.field_kind(f) == "big", f.get("fence", []))
		bed.position = field_origin(f) - Vector3(0, 0.1, 0)
		field_node.add_child(bed)
	queue_decor()


## Which field (index in Game.fields()) covers build tile t, or -1.
static func field_index_at(t: Vector2i) -> int:
	var fl: Array = Game.fields()
	for k in fl.size():
		var f: Dictionary = fl[k]
		if Rect2i(f.x, f.z, f.w, f.h).has_point(t):
			return k
	return -1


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
## What's on each tile. with_props = false leaves out trees, stumps, rocks and the well
## (Build mode clears those out of the way when you place something).
func occupancy(skip := "", with_props := true) -> Dictionary:
	var occ := {}
	for p in Game.layout.get("props", []):
		if with_props and Game.owned(Vector2i(p.x, p.z)) and p.kind != "weed" and p.kind != "forage": # weeds and wild finds don't stop you building
			occ[Vector2i(p.x, p.z)] = p.kind
	var roads: Dictionary = Game.layout.get("roads", {})
	for key in roads:
		occ[key_tile(key)] = roads[key]
	var fl: Array = Game.fields()
	for k in fl.size():
		if skip != "field" and skip != "field:%d" % k:
			for t in field_tiles(fl[k]):
				occ[t] = "field"
	if skip != "house":
		for t in house_tiles(Game.layout.get("house", {})):
			occ[t] = "house"
	var s: Dictionary = Game.layout.get("stop", {})
	if not s.is_empty() and skip != "stop":
		occ[Vector2i(s.x, s.z)] = "stop"
	for q in Game.pens():
		if skip != "pen" and skip != "pen:%d" % int(q.id):
			for t in pen_tiles(q):
				occ[t] = "pen"
	for p in Game.layout.get("pieces", []):
		if skip == "piece:%d" % int(p.id):
			continue
		for t in piece_tiles(p):
			occ[t] = p.kind
	for key in Game.layout.get("decor", {}):
		occ[key_tile(key)] = "decor"
	# build-8x: the front yard (2 rows of 3 tiles in front of the house), kept free. Only tiles
	# nothing else uses (an old save may have built there: the yard just isn't drawn then).
	if skip != "house":
		for t in yard_tiles(Game.layout.get("house", {})):
			if not occ.has(t):
				occ[t] = "yard"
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
	var drawn := {} # posts we draw (fence_posts keeps them all, pens' too)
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
				# build-8z: a pen on the edge of your land has its own white fence there; drawing
				# both in the same place made a double, flickering fence.
				var pen_here := pen_index_at(t) >= 0
				if not pen_here:
					(rails_x if d.y != 0 else rails_z).append(mid)
				for e in [mid - along * 0.5, mid + along * 0.5]:
					posts["%.2f,%.2f" % [e.x, e.z]] = e
					if not pen_here:
						drawn["%.2f,%.2f" % [e.x, e.z]] = e
	var wood := FarmPieces.mat("a8754a")
	var rail := FarmPieces.mat("c08a58")
	fence_posts = posts.values()
	_multi(_fence, _box_mesh(Vector3(0.1, 0.62, 0.1), wood), drawn.values().map(func(p): return p + Vector3(0, 0.31, 0)))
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
			if (i == Game.LANE_X and j >= size) or j == ROAD_ROW:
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


var _worn_tiles := {}
const MASK_PPT := 6 # mask pixels per tile


## Paint dirt roads, the lane and the worn path to your door into the grass, as a soft
## mask the grass shader reads (edges come out uneven and worn, not square).
func _paint_paths() -> void:
	var m: ShaderMaterial = FarmLook._table.get("M_Grass")
	if m == null:
		return
	var total := size + RING * 2
	var px := total * MASK_PPT
	var img := Image.create(px, px, false, Image.FORMAT_L8)
	img.fill(Color.BLACK)
	var mark := func(t: Vector2i, v: float) -> void:
		var x0 := (t.x + RING) * MASK_PPT
		var y0 := (t.y + RING) * MASK_PPT
		if x0 < 0 or y0 < 0 or x0 >= px or y0 >= px:
			return
		img.fill_rect(Rect2i(x0, y0, MASK_PPT, MASK_PPT), Color(v, v, v))
	var roads: Dictionary = Game.layout.get("roads", {})
	for key in roads:
		if roads[key] == "road":
			mark.call(key_tile(key), 1.0)
	for z in range(Game.GATE.y + 1, ROAD_ROW + 1):
		mark.call(Vector2i(Game.LANE_X, z), 1.0)
	for t in _worn_tiles:
		mark.call(t, 0.62)
	# Soften: shrink and grow back (a cheap blur).
	img.resize(px / 3, px / 3, Image.INTERPOLATE_BILINEAR)
	img.resize(px, px, Image.INTERPOLATE_CUBIC)
	m.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	m.set_shader_parameter("mask_rect", Vector4(-total * 0.5, -total * 0.5, total, total))
	m.set_shader_parameter("mask_on", 1.0)
	m.set_shader_parameter("path_a", Color("b08a5c"))
	m.set_shader_parameter("path_b", Color("d6b68a"))


func _draw_worn(tiles: Dictionary) -> void:
	if tiles.keys() != _worn_tiles.keys():
		_worn_tiles = tiles.duplicate()
		_paint_paths()


# ---------- the village notice board ----------
func _build_notice_board(parent: Node3D) -> void:
	# On the edge of the lane, a step past the mailbox, facing the lane.
	notice_pos = Game.tile_world(Game.LANE_X, Game.GATE.y + 2) + Vector3(-0.46, 0, 0.1)
	var b := Node3D.new()
	b.name = "NoticeBoard"
	b.position = notice_pos
	b.rotation.y = PI / 2.0
	parent.add_child(b)
	var wood := FarmPieces.mat("8a5a36")
	for sx in [-0.42, 0.42]:
		FarmPieces._box(b, Vector3(0.08, 1.25, 0.08), Vector3(sx, 0.625, 0), wood)
	FarmPieces._box(b, Vector3(0.92, 0.62, 0.06), Vector3(0, 0.86, 0), FarmPieces.mat("c99a62"))
	FarmPieces._box(b, Vector3(1.0, 0.06, 0.1), Vector3(0, 0.53, 0.0), wood)
	FarmPieces._box(b, Vector3(1.0, 0.06, 0.1), Vector3(0, 1.19, 0.0), wood)
	# a little pitched roof
	for side in [-1.0, 1.0]:
		var r := FarmPieces._box(b, Vector3(1.12, 0.05, 0.22), Vector3(0, 1.3, side * 0.08), FarmPieces.mat("5d5650"))
		r.rotation.x = side * 0.55
	_notes = Node3D.new()
	_notes.position = Vector3(0, 0, 0.035)
	b.add_child(_notes)
	_notice_mark = Label3D.new()
	_notice_mark.text = "!"
	_notice_mark.font = UiKit.font(true)
	_notice_mark.font_size = 120
	_notice_mark.pixel_size = 0.005
	_notice_mark.outline_size = 22
	_notice_mark.modulate = Color("ffd43b")
	_notice_mark.outline_modulate = Color("7a4a1e")
	_notice_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_notice_mark.no_depth_test = true
	_notice_mark.position = Vector3(0, 1.62, 0)
	b.add_child(_notice_mark)
	_notes_sig = "-"
	refresh_notice_board()


## Pin a paper note for each neighbour's request (a coloured poster when a festival is near),
## and bob a "!" over the board while there's something to read.
func refresh_notice_board() -> void:
	if _notes == null or not Game.has_village():
		return
	var reqs := []
	for id in Game.VILLAGERS:
		if not Game.villager(id).request.is_empty():
			reqs.append(id)
	var dt := Game.days_to_festival()
	var fest := dt >= 0 and dt <= 3 and Game.festival_entered != Game.festival_key()
	var sig := "%s|%s" % [reqs, fest]
	if sig == _notes_sig:
		return
	_notes_sig = sig
	for c in _notes.get_children():
		c.queue_free()
	var spots := [Vector3(-0.27, 0.95, 0), Vector3(0.0, 0.98, 0), Vector3(0.26, 0.94, 0)]
	for k in reqs.size():
		var paper := FarmPieces._box(_notes, Vector3(0.2, 0.24, 0.01), spots[k % 3], FarmPieces.mat("fff6e0"))
		paper.rotation.z = [0.08, -0.05, 0.1][k % 3]
		FarmPieces._box(_notes, Vector3(0.04, 0.04, 0.02), spots[k % 3] + Vector3(0, 0.1, 0.01), FarmPieces.mat("d23a32"))
		for line in 3:
			FarmPieces._box(_notes, Vector3(0.13, 0.012, 0.012), spots[k % 3] + Vector3(0, 0.03 - line * 0.05, 0.008), FarmPieces.mat("9a8a72"))
	if fest:
		var poster := FarmPieces._box(_notes, Vector3(0.26, 0.2, 0.01), Vector3(0.1, 0.7, 0), FarmPieces.mat("f2c14e"))
		poster.rotation.z = -0.06
		FarmPieces._box(_notes, Vector3(0.18, 0.05, 0.012), Vector3(0.1, 0.73, 0.008), FarmPieces.mat("d9574a"))
	_notice_mark.visible = not reqs.is_empty() or fest


# ---------- countryside around your land (looks only) ----------
func _near_dock(a: float) -> bool:
	return absf(wrapf(a - DOCK_ANGLE, -PI, PI)) < 0.32


## A little wooden fishing dock (our own model, tools/make_art.py "dock") running from the bank
## out over the water; the rowboat ties up along its side when nobody is out fishing.
func _build_dock(cs: Node3D, pc: Vector3) -> void:
	var shore := Vector3(cos(DOCK_ANGLE) * 1.6, 0, sin(DOCK_ANGLE) * 1.12) * 1.08
	var out := -shore.normalized()
	dock_yaw = atan2(-out.z, out.x)
	dock_pos = pc + shore
	var turn := Basis(Vector3.UP, dock_yaw)
	boat_mooring = dock_pos + turn * Vector3(0.8, 0.02, -0.34) # beside the rope post, clear of the bank
	var dock := FarmPieces.art_model("dock")
	if dock == null: # model not built yet: a plain plank deck
		dock = Node3D.new()
		FarmPieces._box(dock, Vector3(0.78, 0.035, 0.36), Vector3(0.39, 0.125, 0), FarmPieces.mat("b58a5e", 0.88))
	dock.name = "Dock"
	dock.position = dock_pos
	dock.rotation.y = dock_yaw
	cs.add_child(dock)


func _build_countryside() -> void:
	var cs := Node3D.new()
	cs.name = "Countryside"
	add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var half := size * 0.5
	var hx := Game.tile_world(Game.LANE_X, 0).x
	# A pond in the north-east corner.
	var pc := Vector3(half + 3.0, 0, -half - 2.3)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("6fb3c4")
	water.roughness = 0.05
	water.metallic_specular = 0.9
	FarmPieces._cyl(cs, 1.6, 1.6, 0.04, pc + Vector3(0, 0.01, 0), water).scale = Vector3(1.0, 1.0, 0.7)
	# (Stones and reeds where the dock meets the bank are left out; the random draws stay the
	# same so the rest of the countryside doesn't shift.)
	for k in 14:
		var a := k * TAU / 14.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(0.1, 0.17)
		if not _near_dock(a):
			FarmPieces._ball(cs, r, pc + Vector3(cos(a) * 1.65, 0.03, sin(a) * 1.15), FarmPieces.mat("a39b90", 0.95))
	for k in 5:
		var a := rng.randf() * TAU
		if not _near_dock(a):
			FarmPieces._cyl(cs, 0.012, 0.015, 0.5, pc + Vector3(cos(a) * 1.4, 0.25, sin(a) * 0.95), FarmPieces.mat("5f8f3a", 0.9))
	_build_dock(cs, pc)
	var lane_x := hx
	var road_z := Game.tile_world(0, ROAD_ROW).z
	_build_country_road(cs, lane_x, road_z)
	pond_center = pc
	road_z_world = road_z
	# A railway along the far north edge (a little train goes by now and then).
	track_z = -half - RING + 0.55
	var total := float(size + RING * 2)
	var rail := FarmPieces.mat("8a8d93", 0.4)
	var sleeper := FarmPieces.mat("6b4a32", 0.9)
	FarmPieces._box(cs, Vector3(total, 0.03, 0.9), Vector3(0, 0.015, track_z), FarmPieces.mat("a99a86", 0.95))
	if not _build_track_tiles(cs, total):
		for dz in [-0.22, 0.22]:
			FarmPieces._box(cs, Vector3(total, 0.05, 0.05), Vector3(0, 0.07, track_z + dz), rail)
		var sl: Array = []
		var x := -total * 0.5
		while x < total * 0.5:
			sl.append(Vector3(x, 0.035, track_z))
			x += 0.35
		_multi(cs, _box_mesh(Vector3(0.12, 0.04, 0.7), sleeper), sl)
	# A little village across the road to the south-east, chimneys and all.
	village_houses = []
	for k in 3:
		var vp := Vector3(lane_x + 4.5 + k * 3.6, 0, road_z + 2.2 + (k % 2) * 0.3)
		var vh := FarmPieces.house([1, 2, 1][k])
		for b in vh.find_children("*", "StaticBody3D", true, false):
			b.queue_free()
		vh.scale = Vector3.ONE * 0.62
		vh.position = vp
		vh.rotation.y = PI
		if k == 1:
			FarmPieces.apply_paint(vh, Game.WALL_HEX.cottage, "b9a3d6")
		cs.add_child(vh)
		village_houses.append(vp)
	# Your mailbox, just outside the gate.
	mailbox_pos = Game.tile_world(Game.LANE_X, Game.GATE.y + 1) + Vector3(0.44, 0, -0.1)
	var mb := FarmPieces.art_model("mailbox")
	if mb:
		mb.name = "Mailbox"
		mb.position = mailbox_pos
		mb.rotation.y = -PI / 2.0 # its door faces the lane
		cs.add_child(mb)
	else:
		FarmPieces._box(cs, Vector3(0.07, 0.7, 0.07), mailbox_pos + Vector3(0, 0.35, 0), FarmPieces.mat("8a5a36"))
		FarmPieces._box(cs, Vector3(0.18, 0.16, 0.3), mailbox_pos + Vector3(0, 0.76, 0), FarmPieces.mat("c4483e", 0.5))
		FarmPieces._box(cs, Vector3(0.02, 0.1, 0.05), mailbox_pos + Vector3(0.1, 0.86, -0.08), FarmPieces.mat("f0d37a"))
	_build_notice_board(cs)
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
			if absf(p.z - road_z) < 1.3:
				continue # keep the country road clear
			if absf(p.x - lane_x) < 3.0 and p.z > half:
				continue # and the corner where the lane meets it
			if absf(p.z - track_z) < 1.0:
				continue # the railway
			if village_houses.any(func(v): return (v as Vector3).distance_to(p) < 1.9):
				continue # the village
			var rim := mini(mini(i + RING, j + RING), mini(size + RING - 1 - i, size + RING - 1 - j))
			if rng.randf() > (0.34 if rim <= 1 else 0.1):
				continue
			var tr := FarmPieces.tree(rng.randi_range(0, 7))
			for b in tr.find_children("*", "StaticBody3D", true, false):
				b.queue_free()
			tr.position = p + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			tr.rotation.y = rng.randf() * TAU
			cs.add_child(tr)
			ring_trees.append(tr.position)


## Shallow paddy water: a muddy, slightly shiny blue-green.
var _paddy: StandardMaterial3D
func _paddy_mat() -> StandardMaterial3D:
	if _paddy == null:
		_paddy = StandardMaterial3D.new()
		_paddy.albedo_color = Color("6f8f86")
		_paddy.roughness = 0.12
		_paddy.metallic_specular = 0.8
	return _paddy


# ---------- animal pen ----------
static func pen_rect(pen: Dictionary) -> Rect2i:
	return Rect2i() if pen.is_empty() else Rect2i(pen.x, pen.z, pen.w, pen.h)


static func pen_tiles(pen: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := pen_rect(pen)
	for i in r.size.x:
		for j in r.size.y:
			if Game.pen_has(pen, r.position + Vector2i(i, j)):
				out.append(r.position + Vector2i(i, j))
	return out


## North, south, west, east: the order of a pen's gate sides, and of the side a trough or feeder
## stands against ("trough_at" / "feeder_at": [x, z, side]).
const DIRS := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]


## Which side of pen tile t has a fence: the first of `prefs` that does, else the first of prefs.
static func fence_side(cells: Dictionary, t: Vector2i, prefs: Array) -> int:
	for s in prefs:
		if not cells.has(t + DIRS[s]):
			return s
	return prefs[0]


## Where the pen's gate, trough and feeder go, and the barn door tile (if there's a barn).
## The gate goes on the side nearest your cabin (or your land's gate), where the tile outside
## is free; the trough and feeder take corners that aren't in the way.
## (A barn's or stable's door counts when it opens into this pen.)
func pen_parts(pen: Dictionary = first_pen(), pieces: Array = Game.layout.get("pieces", [])) -> Dictionary:
	if pen.is_empty():
		return {}
	var r := pen_rect(pen)
	var cells := Game.pen_cells(pen) # (build-9a: any shape, so ask the tiles, not the box)
	var barn_door := Vector2i(-99, -99)
	var barn_out := Vector2i(-99, -99)
	var doors: Array = [] # [door tile inside, tile outside] for each barn / stable opening in
	var under := {} # pen tiles a building stands on (a barn or stable inside the pen)
	for p in pieces:
		if p.kind in ["barn", "stable"] and cells.has(piece_door_tile(p)):
			if cells.has(Vector2i(p.x, p.z)):
				for t in piece_tiles(p):
					under[t] = true
			var dt := piece_door_tile(p)
			doors.append([dt, dt - piece_dir(p)])
			if barn_door == Vector2i(-99, -99):
				barn_door = dt
				barn_out = dt - piece_dir(p)
	var occ := occupancy("pen:%d" % int(pen.get("id", -1)))
	var goal: Vector3 = door_point() if not Game.layout.get("house", {}).is_empty() else Game.tile_world(Game.GATE.x, Game.GATE.y)
	var sides := [
		[Vector2i(0, -1), Vector2i(r.position.x + r.size.x / 2, r.position.y)],
		[Vector2i(0, 1), Vector2i(r.position.x + r.size.x / 2, r.end.y - 1)],
		[Vector2i(-1, 0), Vector2i(r.position.x, r.position.y + r.size.y / 2)],
		[Vector2i(1, 0), Vector2i(r.end.x - 1, r.position.y + r.size.y / 2)],
	]
	var best: Array = sides[1]
	var best_d := INF
	var valid: Array = [] # side indices a gate could go on
	# build-8z: only when no side has its middle free does the gate look further along the sides, so
	# gates that were fine stay where they are.
	var lines := [] # the fence tiles of each side, the nearest to its middle first
	for sd in sides:
		var line: Array = cells.keys().filter(func(t): return not cells.has(t + sd[0]))
		var mid: Vector2i = sd[1]
		line.sort_custom(func(a, b):
			var da: int = absi(a.x - mid.x) + absi(a.y - mid.y)
			var db: int = absi(b.x - mid.x) + absi(b.y - mid.y)
			return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
		sd[1] = line[0]
		lines.append(line)
	var middles := sides.any(func(s): return gate_spot_ok(pen, s[1], s[0], occ, doors, under))
	for si in sides.size():
		var sd: Array = sides[si]
		# build-8z: the middle of the side if it's free, else the nearest free tile along it. (A barn
		# over the middles used to push the gate onto the edge of your land, facing the hedge.)
		var line: Array = lines[si]
		var spot := Vector2i(-99, -99)
		for c in ([line[0]] if middles else line):
			if gate_spot_ok(pen, c, sd[0], occ, doors, under):
				spot = c
				break
		if spot.x == -99:
			continue
		sd[1] = spot
		var outside: Vector2i = spot + sd[0]
		valid.append(si)
		var d := Game.tile_world(outside.x, outside.y).distance_to(goal)
		if d < best_d:
			best_d = d
			best = sd
	# You can choose the side in Build mode (Pen tool, R): use it while it's still possible.
	var want := int(pen.get("gate", -1))
	if want in valid:
		best = sides[want]
	# Or exactly where you put it (Pen tool: click a fence tile of the pen).
	var ga: Array = pen.get("gate_at", [])
	if ga.size() >= 2:
		var gt := Vector2i(int(ga[0]), int(ga[1]))
		var ds := DIRS.duplicate()
		if ga.size() > 2: # build-9a: on a corner tile, the side you clicked
			ds.push_front(DIRS[clampi(int(ga[2]), 0, 3)])
		for d in ds:
			if cells.has(gt) and not cells.has(gt + d) and gate_spot_ok(pen, gt, d, occ, doors, under):
				best = [d, gt]
				break
	var gate_in: Vector2i = best[1]
	var taken := [gate_in]
	for dd in doors:
		taken.append(dd[0])
	taken.append_array(under.keys())
	var ne := Vector2i(r.end.x - 1, r.position.y)
	var nw := r.position
	var se := r.end - Vector2i.ONE
	var sw := Vector2i(r.position.x, r.end.y - 1)
	# build-9a (tester): where you put them (Pen: Trough / Feeder), while that spot is still free.
	var put := {}
	for f in ["trough_at", "feeder_at"]:
		var at: Array = pen.get(f, [])
		if at.size() == 3:
			var pt := Vector2i(int(at[0]), int(at[1]))
			if cells.has(pt) and not pt in taken:
				put[f] = [pt, clampi(int(at[2]), 0, 3)]
				taken.append(pt)
	# Else a corner that isn't in the way (in an odd-shaped pen, any tile along its fence).
	var edge: Array = [] if not pen.has("off") else cells.keys().filter(func(t): return DIRS.any(func(d): return not cells.has(t + d)))
	if not put.has("trough_at"):
		put["trough_at"] = [ne, 0]
		for c in [ne, nw, se, sw] + edge:
			if cells.has(c) and not c in taken:
				put["trough_at"] = [c, fence_side(cells, c, [0, 1, 3, 2])]
				break
		taken.append(put.trough_at[0])
	if not put.has("feeder_at"):
		put["feeder_at"] = [sw, 2]
		for c in [sw, se, nw, ne] + edge:
			if cells.has(c) and not c in taken:
				put["feeder_at"] = [c, fence_side(cells, c, [2, 3, 1, 0])]
				break
	# Trough and feeder: the long side along the fence they stand against.
	var trough_t: Vector2i = put.trough_at[0]
	var feeder_t: Vector2i = put.feeder_at[0]
	var ts := fixture_spot("trough", trough_t, put.trough_at[1], cells)
	var fs := fixture_spot("feeder", feeder_t, put.feeder_at[1], cells)
	return {
		"rect": r, "gate_dir": best[0], "gate_in": gate_in, "gate_out": gate_in + best[0],
		"gate_side": sides.find(best), "gate_sides": valid,
		"barn_door": barn_door, "barn_out": barn_out, "doors": doors, "id": int(pen.get("id", -1)),
		"trough_tile": trough_t, "trough": ts.pos, "trough_stand": ts.stand, "trough_rot": ts.rot, "trough_side": put.trough_at[1],
		"feeder_tile": feeder_t, "feeder": fs.pos, "feeder_stand": fs.stand, "feeder_rot": fs.rot, "feeder_side": put.feeder_at[1],
		"cells": cells,
	}


## build-9a: where a trough or feeder stands on tile t against side `side` (DIRS), how it's turned,
## and where the farmer stands to use it.
static func fixture_spot(what: String, t: Vector2i, side: int, cells := {}) -> Dictionary:
	var c := Game.tile_world(t.x, t.y)
	var d := Vector3(DIRS[side].x, 0, DIRS[side].y)
	var turned := side >= 2 if what == "trough" else side < 2 # (the models lie along x and z)
	# In an arm of the pen one tile wide there's a fence right behind you: stand closer.
	var back := 0.42 if cells.is_empty() or cells.has(t - DIRS[side]) else 0.13
	return {"pos": c + d * (0.22 if what == "trough" else 0.25), "stand": c - d * back, "rot": PI / 2.0 if turned else 0.0}


## Can the gate go on pen tile gt, opening in direction d (out of the pen)?
func gate_spot_ok(_pen: Dictionary, gt: Vector2i, d: Vector2i, occ: Dictionary, doors: Array, under: Dictionary) -> bool:
	var outside := gt + d
	if doors.any(func(dd): return dd[0] == gt) or under.has(gt) or not Game.owned(outside):
		return false
	if occ.has(outside) and not occ[outside] in ["road", "path"]:
		return false
	return not _blocked_by_extra(Game.tile_world(outside.x, outside.y))


## The first pen ({} if none): older code paths and tests that think of one pen.
func first_pen() -> Dictionary:
	return {} if Game.pens().is_empty() else Game.pens()[0]


## Which pen (index in Game.pens()) covers build tile t, or -1.
static func pen_index_at(t: Vector2i) -> int:
	var pl: Array = Game.pens()
	for k in pl.size():
		if Game.pen_has(pl[k], t):
			return k
	return -1


## Which pen each coop (inside it), barn or stable (door opening into it) belongs to: sets
## each animal building's "pen" to that pen's id (-1 = none).
func assign_pens() -> void:
	for p in Game.layout.get("pieces", []):
		if not p.kind in Game.HOMES:
			continue
		var found := -1
		var probe: Vector2i = Vector2i(p.x, p.z) if p.kind == "coop" else piece_door_tile(p)
		for q in Game.pens():
			if Game.pen_has(q, probe):
				found = int(q.id)
				break
		p["pen"] = found


func refresh_pen() -> void:
	_nav_dirty = true
	assign_pens()
	if _fence:
		refresh_fence()
	if pen_node:
		pen_node.queue_free()
		pen_node = null
	gates.clear()
	if Game.pens().is_empty():
		return
	pen_node = Node3D.new()
	pen_node.name = "Pens"
	add_child(pen_node)
	for q in Game.pens():
		_build_pen(q)
	queue_decor()


func _build_pen(pen: Dictionary) -> void:
	var parts := pen_parts(pen)
	var r: Rect2i = parts.rect
	var holder := pen_node
	pen_node = Node3D.new()
	pen_node.name = "Pen%d" % int(pen.id)
	holder.add_child(pen_node)
	# Trampled ground.
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r.size.x - 0.06, r.size.y - 0.06)
	if not FarmPieces._mats.has("pen_floor"):
		FarmPieces._mats["pen_floor"] = FarmLook._noise_mat("9aa85c", "bba673", 0.35, 0.35, 0.7, {"detail": 0.5, "detail_scale": 2.0, "roughness_v": 0.98})
	pm.material = FarmPieces._mats["pen_floor"]
	floor_mi.mesh = pm
	floor_mi.position = Vector3(-size * 0.5 + r.position.x + r.size.x * 0.5, 0.006, -size * 0.5 + r.position.y + r.size.y * 0.5)
	if pen.has("off"):
		# build-9a: an odd shape gets its ground tile by tile.
		floor_mi.free()
		pm.size = Vector2.ONE
		_multi(pen_node, pm, parts.cells.keys().map(func(t): return Game.tile_world(t.x, t.y) + Vector3(0, 0.006, 0)))
	else:
		pen_node.add_child(floor_mi)
	# Fence: posts and three rails, open at the gate and at the barn door.
	var posts := {}
	var rx: Array = []
	var rz: Array = []
	var segs := pen_fence_segments(parts)
	for sg in segs:
		var mid: Vector3 = sg[0]
		var along_x: bool = sg[1]
		var along := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		for e in [mid - along * 0.5, mid + along * 0.5]:
			posts["%.2f,%.2f" % [e.x, e.z]] = e
		for y in [0.18, 0.36, 0.54]:
			(rx if along_x else rz).append(mid + Vector3(0, y, 0))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.0, 0.7, 0.1) if along_x else Vector3(0.1, 0.7, 1.0)
		cs.shape = bs
		cs.position = mid + Vector3(0, 0.35, 0)
		body.add_child(cs)
		pen_node.add_child(body)
	var wood := FarmPieces.mat("f3ead8")
	var rail := FarmPieces.mat("efe4cf")
	_multi(pen_node, _box_mesh(Vector3(0.09, 0.68, 0.09), wood), posts.values().map(func(p): return p + Vector3(0, 0.34, 0)))
	_multi(pen_node, _box_mesh(Vector3(1.0, 0.06, 0.045), rail), rx)
	_multi(pen_node, _box_mesh(Vector3(0.045, 0.06, 1.0), rail), rz)
	# The gate: taller posts and a little gate swung open inwards.
	var gd: Vector2i = parts.gate_dir
	var gin: Vector2i = parts.gate_in
	var gmid := Game.tile_world(gin.x, gin.y) + Vector3(gd.x, 0, gd.y) * 0.5
	var gal := Vector3(absf(gd.y), 0, absf(gd.x))
	for sgn in [-1, 1]:
		FarmPieces._box(pen_node, Vector3(0.12, 0.85, 0.12), gmid + gal * 0.5 * sgn + Vector3(0, 0.42, 0), FarmPieces.mat("c98a4b"))
	var leaf := Node3D.new()
	leaf.position = gmid - gal * 0.45
	var swing := gal * 0.34 - Vector3(gd.x, 0, gd.y) * 0.94 # swung open, into the pen
	var g := {"leaf": leaf, "open": atan2(-swing.z, swing.x), "shut": atan2(-gal.z, gal.x), "mid": gmid, "along": gal, "leaf_mid": leaf.position + swing * 0.43}
	leaf.name = "GateLeaf"
	leaf.rotation.y = g.open if Game.gate_mode(pen) == "open" else g.shut
	# build-9g: a closed gate is a wall (switched on by update_gates once nobody stands in it).
	var gb := StaticBody3D.new()
	var gc := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = gal * 1.0 + Vector3(0.1, 0.7, 0.1)
	gc.shape = gs
	gc.position = gmid + Vector3(0, 0.35, 0)
	gc.disabled = true
	gb.add_child(gc)
	pen_node.add_child(gb)
	g["wall"] = gc
	gates[int(pen.id)] = g
	pen_node.add_child(leaf)
	for y in [0.2, 0.42]:
		FarmPieces._box(leaf, Vector3(0.85, 0.07, 0.05), Vector3(0.43, y, 0), FarmPieces.mat("c98a4b"))
	var brace := FarmPieces._box(leaf, Vector3(0.9, 0.05, 0.04), Vector3(0.43, 0.31, 0), FarmPieces.mat("a8754a"))
	brace.rotation.z = 0.28
	# Trough and feeder.
	var tr := FarmPieces.trough_base()
	tr.position = parts.trough
	tr.rotation.y = parts.trough_rot
	pen_node.add_child(tr)
	var fd := FarmPieces.feeder()
	fd.position = parts.feeder
	fd.rotation.y = parts.feeder_rot
	pen_node.add_child(fd)
	if pen.has("redo"): # build-9b: a pen you moved: put it back up before using it
		var bb := WorldBubble.make("build", "%d/%d" % [int(pen.redo.n), int(pen.redo.of)], "plain", "Put the pen back up  %d/%d" % [int(pen.redo.n), int(pen.redo.of)])
		bb.position = gmid + Vector3(0, 1.15, 0)
		pen_node.add_child(bb)
	pen_node = holder


## build-9a: can the farmer get from this pen's gate to its trough and its feeder?
func pen_usable(pen: Dictionary) -> bool:
	var pp := pen_parts(pen)
	var from := Game.tile_world(pp.gate_in.x, pp.gate_in.y)
	for s in [pp.trough_stand, pp.feeder_stand]:
		var pts := find_path(from, s)
		if pts.is_empty() or Vector2(pts[-1].x - s.x, pts[-1].z - s.z).length() > 0.45:
			return false
	return true


## build-9a: each pen's gate: pen id -> {"leaf", "open", "shut" (leaf angles), "mid", ...}.
var gates := {}
const GATE_NEAR := 1.05


## Swing the gates. who: where the farmer (and any horse walking home) is; an auto gate opens for
## them and shuts behind them.
func update_gates(who: Array, delta: float) -> void:
	for id in gates:
		var g: Dictionary = gates[id]
		if not is_instance_valid(g.leaf):
			continue
		var mode := Game.gate_mode(Game.pen_by_id(id))
		var near := false
		var in_way := false
		for w in who:
			var off: Vector3 = w - g.mid
			off.y = 0.0
			near = near or off.length() <= GATE_NEAR
			in_way = in_way or (absf(off.dot(g.along)) < 0.75 and (off - g.along * off.dot(g.along)).length() < 0.26)
		# Closed while someone stands in the gateway: it waits until they've stepped out, then it's shut.
		g["barred"] = mode == "closed" and (bool(g.get("barred", false)) or not in_way)
		var open: bool = mode == "open" or (mode == "auto" and near) or (mode == "closed" and not g.barred)
		g.wall.disabled = not g.barred
		g.leaf.rotation.y = lerp_angle(g.leaf.rotation.y, g.open if open else g.shut, minf(1.0, delta * 7.0))


## The closed gate between a and b (pen id), or -1: a is in a pen b isn't in, or the other way.
func closed_gate_between(a: Vector3, b: Vector3) -> int:
	for q in Game.pens():
		if Game.gate_mode(q) == "closed" and Game.pen_has(q, Game.world_tile(a)) != Game.pen_has(q, Game.world_tile(b)):
			return int(q.id)
	return -1


## Where to wait at a gate, on the side `from` is on.
func gate_side_spot(id: int, from: Vector3) -> Vector3:
	var pp := pen_parts(Game.pen_by_id(id))
	var t: Vector2i = pp.gate_in if Game.pen_has(Game.pen_by_id(id), Game.world_tile(from)) else pp.gate_out
	return Game.tile_world(t.x, t.y)


## build-9g: a bubble over a gate for a moment, naming its new setting.
func show_gate_mode(id: int) -> void:
	if not gates.has(id):
		return
	var g: Dictionary = gates[id]
	if is_instance_valid(g.get("bubble")):
		g.bubble.queue_free()
	var mode := Game.gate_mode(Game.pen_by_id(id))
	var b := WorldBubble.make("pen", mode.capitalize(), {"auto": "ready", "open": "plain", "closed": "alert"}[mode])
	b.position = g.mid + Vector3(0, 1.0, 0)
	pen_node.add_child(b)
	g["bubble"] = b
	var tw := b.create_tween()
	tw.tween_interval(2.6)
	tw.tween_callback(b.queue_free)


## Which pen's gate is at p (pen id, or -1)? The gateway itself, or the leaf standing open.
func gate_at(p: Vector3) -> int:
	for id in gates:
		var g: Dictionary = gates[id]
		var off: Vector3 = p - g.mid
		var along: float = absf(off.dot(g.along))
		var across := Vector2(off.x, off.z).length_squared() - along * along
		if along < 0.5 and across < 0.05:
			return id
		if Game.gate_mode(Game.pen_by_id(id)) == "open" and Vector2(p.x - g.leaf_mid.x, p.z - g.leaf_mid.z).length() < 0.25:
			return id
	return -1


## Fence segments around the pen: [midpoint, along_x], leaving out the gate and the barn door.
func pen_fence_segments(parts: Dictionary) -> Array:
	var out := []
	for t in parts.cells:
		for d in DIRS:
			if parts.cells.has(t + d):
				continue
			if t == parts.gate_in and d == parts.gate_dir:
				continue
			if parts.get("doors", []).any(func(dd): return dd[0] == t and dd[1] == t + d):
				continue
			out.append([Game.tile_world(t.x, t.y) + Vector3(d.x, 0, d.y) * 0.5, d.y != 0])
	return out


# ---------- placed buildings (coop, barn) ----------
static func piece_size(p: Dictionary) -> int:
	return int(Game.PIECES[p.kind].size)


static func piece_tiles(p: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := piece_size(p)
	for i in n:
		for j in n:
			out.append(Vector2i(p.x + i, p.z + j))
	return out


static func piece_center(p: Dictionary) -> Vector3:
	var n := piece_size(p)
	return Game.tile_world(p.x, p.z) + Vector3(n - 1, 0, n - 1) * 0.5


## Which way a piece's door faces, as a tile step.
static func piece_dir(p: Dictionary) -> Vector2i:
	var r: float = p.get("rot", 0.0)
	return Vector2i(roundi(sin(r)), roundi(cos(r)))


## The tile just outside a piece's door (the middle of its front side).
static func piece_door_tile(p: Dictionary) -> Vector2i:
	var n := piece_size(p)
	var d := piece_dir(p)
	var x := int(p.x)
	var z := int(p.z)
	if d.x > 0:
		return Vector2i(x + n, z + n / 2)
	if d.x < 0:
		return Vector2i(x - 1, z + n / 2)
	if d.y < 0:
		return Vector2i(x + n / 2, z - 1)
	return Vector2i(x + n / 2, z + n)


## build-9c: a riser (a little standpipe with a spray head) at each corner of the big fields the
## water tower waters, so you can see which ones have water. The pipes themselves are underground.
var _risers: Node3D
var _pipe_view: Node3D


func refresh_irrigation() -> void:
	if _risers:
		_risers.queue_free()
		_risers = null
	if not Game.is_blank():
		return
	var spots: Array = []
	for k in Game.irrigated_fields():
		var f: Dictionary = Game.fields()[k]
		for cx in [0.0, 1.0]:
			for cz in [0.0, 1.0]:
				var a := Game.tile_world(int(f.x), int(f.z)) + Vector3(-0.5, 0, -0.5)
				spots.append(a + Vector3(cx * int(f.w), 0, cz * int(f.h)))
	if spots.is_empty():
		return
	_risers = Node3D.new()
	_risers.name = "Risers"
	add_child(_risers)
	var steel := FarmPieces.mat("7f8a92", 0.4)
	var brass := FarmPieces.mat("d8b25a", 0.35)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.03
	pole.bottom_radius = 0.035
	pole.height = 0.62
	pole.radial_segments = 8
	pole.material = steel
	_multi(_risers, pole, spots.map(func(p): return p + Vector3(0, 0.31, 0)))
	_multi(_risers, _box_mesh(Vector3(0.3, 0.035, 0.035), brass), spots.map(func(p): return p + Vector3(0, 0.63, 0)))
	_multi(_risers, _box_mesh(Vector3(0.035, 0.035, 0.3), brass), spots.map(func(p): return p + Vector3(0, 0.655, 0)))


## Build mode's Pipe tool: the pipes drawn over everything, blue where water runs, grey where not.
func show_pipes(on: bool) -> void:
	if _pipe_view:
		_pipe_view.queue_free()
		_pipe_view = null
	if not on or Game.pipes().is_empty():
		return
	_pipe_view = Node3D.new()
	_pipe_view.name = "PipeView"
	add_child(_pipe_view)
	var wet := {}
	for t in Game.wet_pipes():
		wet[t] = true
	var spots := {true: [[], [], []], false: [[], [], []]} # joints, runs along x, runs along z
	var pp := Game.pipes()
	for k in pp:
		var t: Vector2i = key_tile(k)
		var w: bool = wet.has(t)
		var c := Game.tile_world(t.x, t.y) + Vector3(0, 0.12, 0)
		spots[w][0].append(c)
		if pp.has(tile_key(t + Vector2i(1, 0))):
			spots[w][1].append(c + Vector3(0.5, 0, 0))
		if pp.has(tile_key(t + Vector2i(0, 1))):
			spots[w][2].append(c + Vector3(0, 0, 0.5))
	for w in [true, false]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("3f9fe0") if w else Color("8d9298")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.render_priority = 4
		for part in [[Vector3(0.3, 0.1, 0.3), 0], [Vector3(1.0, 0.08, 0.16), 1], [Vector3(0.16, 0.08, 1.0), 2]]:
			if not spots[w][part[1]].is_empty():
				_multi(_pipe_view, _box_mesh(part[0], m), spots[w][part[1]]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func refresh_pieces() -> void:
	refresh_irrigation()
	_nav_dirty = true
	for id in _piece_nodes:
		_piece_nodes[id].queue_free()
	_piece_nodes.clear()
	for p in Game.layout.get("pieces", []):
		var n: Node3D = _piece_model(p.kind)
		if int(p.get("paint", 0)) > 0 and Game.WALL_HEX.has(p.kind):
			FarmPieces.apply_paint(n, Game.WALL_HEX[p.kind], Game.PAINTS[int(p.paint)][1])
		if not Game.piece_done(p):
			n = _site(p, n)
		elif p.get("repair", false):
			_add_repair_sign(n, p)
		elif Game.MACHINES.has(p.kind) and not p.get("job", {}).is_empty():
			_add_machine_sign(n, p)
		if p.kind in ["oven", "smokehouse"]:
			for mk in n.find_children("ChimneyTop", "Marker3D", true, false):
				mk.set_meta("job", not p.get("job", {}).is_empty() and not Game.machine_ready(p) and Game.piece_done(p))
		n.position = piece_center(p)
		n.rotation.y = p.rot
		add_child(n)
		_piece_nodes[int(p.id)] = n
	queue_decor()


## A building under construction: stakes and string around the footprint, a sign, the
## materials stacked up once delivered, and the building itself rising session by session
## (everything above the finished height is hidden) inside scaffolding.
func _site(p: Dictionary, model: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Site"
	var info: Dictionary = Game.PIECES[p.kind]
	var n: int = info.size
	var half := n * 0.5 - 0.08
	var built: int = Game.site_progress(p)[0]
	var sessions: int = Game.site_progress(p)[1]
	var redo: bool = p.has("redo") # build-9b: moved, being put back together (no new materials)
	var f := float(built) / sessions
	var stake := FarmPieces.mat("c98a4b")
	var string_m := FarmPieces.mat("f3ead8", 0.6)
	# Cleared, levelled ground; a pale blueprint outline until work starts.
	var ground := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(half * 2.0, half * 2.0)
	gp.material = FarmLook._table.get("M_Path") if FarmLook._table.has("M_Path") else FarmPieces.mat("cfa66e")
	ground.mesh = gp
	ground.position.y = 0.01
	root.add_child(ground)
	if built == 0:
		var bp := StandardMaterial3D.new()
		bp.albedo_color = Color(0.55, 0.78, 0.95, 0.35)
		bp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var inner := half - 0.15
		for k in 4:
			var ax := k < 2
			var o := inner * (1 if k % 2 == 0 else -1)
			FarmPieces._box(root, Vector3(inner * 2.0, 0.01, 0.06) if ax else Vector3(0.06, 0.01, inner * 2.0), Vector3(0 if ax else o, 0.02, o if ax else 0), bp)
		FarmPieces._box(root, Vector3(0.06, 0.01, inner * 2.0), Vector3(0, 0.02, 0), bp)
		FarmPieces._box(root, Vector3(inner * 2.0, 0.01, 0.06), Vector3(0, 0.02, 0), bp)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			FarmPieces._box(root, Vector3(0.06, 0.4, 0.06), Vector3(sx * half, 0.2, sz * half), stake)
	for k in 4:
		var along_x := k < 2
		var off := half * (1 if k % 2 == 0 else -1)
		var sz := Vector3(half * 2.0, 0.015, 0.015) if along_x else Vector3(0.015, 0.015, half * 2.0)
		FarmPieces._box(root, sz, Vector3(0 if along_x else off, 0.32, off if along_x else 0), string_m)
	# The building so far.
	if built > 0:
		var top := _model_top(model)
		_hide_above(model, model, Transform3D(), top * f + 0.02)
		for b in model.find_children("*", "CollisionObject3D", true, false):
			b.queue_free()
		root.add_child(model)
		# Scaffolding poles and planks around it.
		var sh := top * f + 0.35
		var pole := FarmPieces.mat("b08a5a")
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				FarmPieces._box(root, Vector3(0.05, sh, 0.05), Vector3(sx * (half - 0.05), sh * 0.5, sz * (half - 0.05)), pole)
		var lvl := 0.55
		while lvl < sh - 0.1:
			for sz in [-1, 1]:
				FarmPieces._box(root, Vector3(half * 2.0 - 0.1, 0.03, 0.14), Vector3(0, lvl, sz * (half - 0.08)), pole)
			lvl += 0.6
	else:
		model.queue_free()
	# Materials: a lumber stack and a stone pile in a corner, once they've been brought.
	var have: Dictionary = {"lumber": 1} if redo else Game.site_have(p, info.cost)
	var any_have := false
	for k in have:
		any_have = any_have or int(have[k]) > 0
	if any_have and built < sessions:
		var c := Vector3(-half + 0.35, 0, half - 0.3)
		var plank := FarmPieces.mat("d9a066")
		for k in 4:
			FarmPieces._box(root, Vector3(0.5, 0.06, 0.1), c + Vector3(0, 0.03 + (k / 2) * 0.06, -0.06 + (k % 2) * 0.12), plank)
		for k in 5:
			FarmPieces._ball(root, 0.07, c + Vector3(0.38 + (k % 3) * 0.1, 0.05 + (k / 3) * 0.08, -0.05 + (k % 2) * 0.1), FarmPieces.mat("a39b90", 0.95))
	# A calm sign (build-8d): a hammer and how far along it is, or a crate while materials are
	# missing; the full text shows when the farmer walks up.
	var stocked: bool = redo or p.get("stocked", false)
	var full := "%s%s  %d/%d" % ["Rebuild: " if redo else "", info.name, built, sessions]
	if not stocked:
		full += "\nNeeds %s" % Game.cost_text(Game.site_missing(p, info.cost))
	var bb := WorldBubble.make("build" if stocked else "crate", "%d/%d" % [built, sessions], "plain" if stocked else "warn", full)
	bb.position = Vector3(0, maxf(1.0, _model_top(model) * f + 0.4) if built > 0 else 0.75, 0)
	root.add_child(bb)
	return root


func _model_top(model: Node3D) -> float:
	var top := 0.0
	for vi in model.find_children("*", "VisualInstance3D", true, false):
		var xf := _xf_to(vi, model)
		var bb: AABB = xf * (vi as VisualInstance3D).get_aabb()
		top = maxf(top, bb.end.y)
	return top


func _xf_to(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _hide_above(node: Node, root: Node3D, _xf: Transform3D, h: float) -> void:
	for vi in root.find_children("*", "VisualInstance3D", true, false):
		var bb: AABB = _xf_to(vi, root) * (vi as VisualInstance3D).get_aabb()
		if bb.get_center().y > h:
			(vi as VisualInstance3D).visible = false


func piece_at(t: Vector2i) -> Dictionary:
	for p in Game.layout.get("pieces", []):
		if t in piece_tiles(p):
			return p
	return {}


## Positions the animals of one pen need on a blank farm (all in world space).
func pen_spec(pen: Dictionary = first_pen()) -> Dictionary:
	var parts := pen_parts(pen)
	if parts.is_empty():
		return {}
	var r: Rect2i = parts.rect
	var rect := Rect2(-size * 0.5 + r.position.x + 0.3, -size * 0.5 + r.position.y + 0.3, r.size.x - 0.6, r.size.y - 0.6)
	var avoid := [[parts.trough, 0.75], [parts.feeder, 0.65]]
	var eggs := Vector3.INF
	var coop_c := Vector3.INF
	for p in Game.layout.get("pieces", []):
		if p.kind in ["barn", "stable"] and parts.cells.has(Vector2i(p.x, p.z)):
			avoid.append([piece_center(p), float(Game.PIECES[p.kind].size) * 0.62])
		if p.kind == "coop" and parts.cells.has(Vector2i(p.x, p.z)):
			coop_c = piece_center(p)
			var d := piece_dir(p)
			eggs = coop_c + Vector3(d.x, 0, d.y) * 0.95
			avoid.append([coop_c, 0.85])
	var gi: Vector2i = parts.gate_in
	var go: Vector2i = parts.gate_out
	# build-9b: hens in a pen without a coop lay in a straw nest, in the free tile farthest from the gate.
	var nest := false
	if coop_c == Vector3.INF and Game.pen_loose(pen, false).has("chicken"):
		var far := -1.0
		for t in parts.cells:
			var c := Game.tile_world(t.x, t.y)
			if t in [gi, parts.trough_tile, parts.feeder_tile] or avoid.any(func(a): return Vector2(a[0].x - c.x, a[0].z - c.z).length() < float(a[1])):
				continue
			var dg := Vector2(t.x - gi.x, t.y - gi.y).length()
			if dg > far:
				far = dg
				eggs = c
				nest = true
		if nest:
			avoid.append([eggs, 0.4])
	return {"nest": nest, "rect": rect, "trough": parts.trough, "trough_stand": parts.trough_stand,
		"feeder": parts.feeder, "feeder_stand": parts.feeder_stand, "eggs": eggs, "coop": coop_c,
		"avoid": avoid, "gate_in": Game.tile_world(gi.x, gi.y), "gate_out": Game.tile_world(go.x, go.y),
		"key": str(int(pen.get("id", 0))), "trough_rot": parts.trough_rot, "feeder_rot": parts.feeder_rot,
		"cells": parts.cells if pen.has("off") else {}, # (only an odd shape needs them)
		# Where they go in for the night: the coop's front, or the barn / stable door.
		"home": eggs if coop_c != Vector3.INF else (Game.tile_world(parts.doors[0][0].x, parts.doors[0][0].y) if not parts.doors.is_empty() else Vector3.INF)}


# ---------- walking grid (pathfinding for the farmer) ----------
## build-8m: the walking grid also covers the countryside ring around your land (RING tiles each
## side), so the farmer can walk out of the gate and round to the lane pond to fish. The hedgerow
## round your land walls it off except at the lane; the pond, the railway, the ring's trees and the
## village houses are solid.
func nav_cells() -> int:
	return (size + RING * 2) * NAV


func _tile_cells(i: int, j: int) -> Rect2i:
	return Rect2i((i + RING) * NAV, (j + RING) * NAV, NAV, NAV)


func _build_nav() -> void:
	_nav = AStarGrid2D.new()
	var n := nav_cells()
	_nav.region = Rect2i(0, 0, n, n)
	_nav.cell_size = Vector2(1.0 / NAV, 1.0 / NAV)
	_nav.offset = Vector2(-size * 0.5 - RING, -size * 0.5 - RING) + _nav.cell_size * 0.5
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	for i in size:
		for j in size:
			# Land you don't own is off limits, but the public lane outside your gate isn't:
			# the mailbox and notice board stand on it.
			if not Game.owned(Vector2i(i, j)) and not Game.on_lane(Vector2i(i, j)):
				_nav.fill_solid_region(_tile_cells(i, j), true)
	# Pad the edge of land you don't own by the farmer's width too, as buildings are: without it
	# a building next to the edge left a sliver one walking cell wide that the farmer can't
	# fit through (build-7k: stuck by the silo on the way to the greenhouse site).
	for i in size:
		for j in size:
			var t := Vector2i(i, j)
			if Game.owned(t) or Game.on_lane(t):
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var u: Vector2i = t + d
				if u.x >= 0 and u.y >= 0 and u.x < size and u.y < size and (Game.owned(u) or Game.on_lane(u)):
					_solid_box(Game.tile_world(i, j), Vector2(0.5, 0.5) + _PAD2, 0.0)
					break
	var hs: Dictionary = Game.layout.get("house", {})
	if not hs.is_empty():
		# The cottage and farmhouse sit a little back from the cabin's spot and are wider.
		var lv := int(hs.get("level", 1))
		var off: Vector3 = Vector3(0, 0, [0.0, -0.1, -0.2][clampi(lv - 1, 0, 2)]).rotated(Vector3.UP, hs.rot)
		_solid_box(Game.tile_world(hs.x, hs.z) + off, [Vector2(1.3, 1.1), Vector2(1.38, 1.08), Vector2(1.42, 1.06)][clampi(lv - 1, 0, 2)] + _PAD2, hs.rot)
	for p in Game.layout.get("props", []):
		if Game.owned(Vector2i(p.x, p.z)) and p.kind != "weed" and p.kind != "forage": # (build-8l: you walk onto wild finds)
			_solid_box(Game.tile_world(p.x, p.z), (Vector2(0.25, 0.25) if p.kind != "well" else Vector2(0.4, 0.4)) + _PAD2, 0.0)
	var dec: Dictionary = Game.layout.get("decor", {})
	for key in dec:
		if Game.DECOR.get(dec[key].kind, {}).get("solid", false):
			var dt := key_tile(key)
			_solid_box(Game.tile_world(dt.x, dt.y), (Vector2(0.42, 0.42) if dec[key].kind in ["hedge", "bench"] else Vector2(0.2, 0.2)) + _PAD2, float(dec[key].get("rot", 0.0)))
	for p in Game.layout.get("pieces", []):
		if p.kind == "greenhouse" and not Game.piece_done(p):
			_solid_box(piece_center(p), Vector2(1.8, 1.8), p.rot) # the building site
			continue
		if p.kind == "greenhouse":
			# Only its walls: you walk in through the door and work the beds inside.
			for w in FarmPieces.GREENHOUSE_WALLS:
				var o: Vector3 = (w[0] as Vector3).rotated(Vector3.UP, p.rot)
				_solid_box(piece_center(p) + o, w[1] + Vector2(0.05, 0.05), p.rot)
			continue
		_solid_box(piece_center(p), {"coop": Vector2(0.65, 0.52), "shed": Vector2(0.8, 0.65), "silo": Vector2(0.66, 0.66),
			"preserves": Vector2(0.4, 0.3), "press": Vector2(0.36, 0.3), "mill": Vector2(0.78, 0.78), "granary": Vector2(1.2, 1.0), "churn": Vector2(0.3, 0.3), "oilpress": Vector2(0.4, 0.36), "hive": Vector2(0.32, 0.3),
			"ciderpress": Vector2(0.38, 0.36), "loom": Vector2(0.42, 0.34), "smokehouse": Vector2(0.66, 0.66), "oven": Vector2(0.76, 0.72), "sawmill": Vector2(0.88, 0.62), "tower": Vector2(0.72, 0.72), "stable": Vector2(0.9, 0.75), "well": Vector2(0.4, 0.4)}.get(p.kind, Vector2(1.32, 1.22)) + _PAD2, p.rot)
	for b in nav_blockers:
		_solid_box(b[0], b[1] + _PAD2, b[2])
	_ring_solids()
	for q in Game.pens():
		var parts := pen_parts(q)
		for sg in pen_fence_segments(parts):
			var mid: Vector3 = sg[0]
			# Thick enough to catch the walking cells either side of the fence line.
			_solid_box(mid, Vector2(0.56, 0.14) if sg[1] else Vector2(0.14, 0.56), 0.0)
		if Game.gate_mode(q) == "closed":
			var gm: Vector3 = Game.tile_world(parts.gate_in.x, parts.gate_in.y) + Vector3(parts.gate_dir.x, 0, parts.gate_dir.y) * 0.5
			_solid_box(gm, Vector2(0.56, 0.14) if parts.gate_dir.y != 0 else Vector2(0.14, 0.56), 0.0)
		_solid_box(parts.trough, Vector2(0.58, 0.2), parts.trough_rot)
		_solid_box(parts.feeder, Vector2(0.2, 0.5), parts.feeder_rot)
	_nav_dirty = false


## build-8m: what blocks walking out in the countryside ring.
var ring_trees: Array[Vector3] = [] # set by _build_countryside
func _ring_solids() -> void:
	var hh := size * 0.5 + 0.6 # the hedgerow line (see the decor)
	var lane_x := Game.tile_world(Game.LANE_X, 0).x
	var span := size * 0.5 + 1.2
	# The hedgerow on all four sides, open where the lane leaves (south).
	for side in 4:
		var c: Vector3 = [Vector3(0, 0, -hh), Vector3(0, 0, hh), Vector3(-hh, 0, 0), Vector3(hh, 0, 0)][side]
		var half := Vector2(span, 0.42) if side < 2 else Vector2(0.42, span)
		if side == 1:
			# Two pieces either side of the lane gap.
			var lo := -span
			var hi := span
			var gl := lane_x - 0.75
			var gr := lane_x + 0.75
			_solid_box(Vector3((lo + gl) * 0.5, 0, hh), Vector2((gl - lo) * 0.5, 0.42), 0.0)
			_solid_box(Vector3((gr + hi) * 0.5, 0, hh), Vector2((hi - gr) * 0.5, 0.42), 0.0)
		else:
			_solid_box(c, half, 0.0)
	# The pond's water (the bank stays walkable), the railway, trees and village houses.
	if pond_center != Vector3.INF:
		var a := _cell(pond_center - Vector3(1.8, 0, 1.4))
		var b := _cell(pond_center + Vector3(1.8, 0, 1.4))
		for i in range(a.x, b.x + 1):
			for j in range(a.y, b.y + 1):
				var q := Vector2i(i, j)
				if _nav.is_in_boundsv(q):
					var w := _cell_world(q)
					var dx := (w.x - pond_center.x) / 1.55
					var dz := (w.z - pond_center.z) / 1.08
					if dx * dx + dz * dz <= 1.0:
						_nav.set_point_solid(q, true)
	if track_z != 0.0:
		_solid_box(Vector3(0, 0, track_z), Vector2(size * 0.5 + RING, 0.5), 0.0)
	for t in ring_trees:
		_solid_box(t, Vector2(0.22, 0.22) + _PAD2, 0.0)
	for v in village_houses:
		_solid_box(v, Vector2(0.9, 0.9), 0.0)


## Is this spot inside one of the nav_blockers (the parked truck), with a little margin?
func _blocked_by_extra(w: Vector3) -> bool:
	for b in nav_blockers:
		var c: Vector3 = b[0]
		var half: Vector2 = b[1]
		var rot: float = b[2]
		var lx := (w.x - c.x) * cos(rot) - (w.z - c.z) * sin(rot)
		var lz := (w.x - c.x) * sin(rot) + (w.z - c.z) * cos(rot)
		if absf(lx) <= half.x + 0.3 and absf(lz) <= half.y + 0.3:
			return true
	return false


## Mark walking cells whose centre falls inside a (rotated) box as blocked.
func _solid_box(c: Vector3, half: Vector2, rot: float) -> void:
	var ex := absf(cos(rot)) * half.x + absf(sin(rot)) * half.y
	var ez := absf(sin(rot)) * half.x + absf(cos(rot)) * half.y
	var a := _cell(c - Vector3(ex, 0, ez))
	var b := _cell(c + Vector3(ex, 0, ez))
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			if _nav.is_in_boundsv(Vector2i(i, j)):
				var w := _cell_world(Vector2i(i, j))
				var lx := (w.x - c.x) * cos(rot) - (w.z - c.z) * sin(rot)
				var lz := (w.x - c.x) * sin(rot) + (w.z - c.z) * cos(rot)
				if absf(lx) <= half.x and absf(lz) <= half.y:
					_nav.set_point_solid(Vector2i(i, j), true)


## build-8i: can the farmer stand at p (on the walking grid, not in a fence or building)?
func walkable(p: Vector3) -> bool:
	if _nav == null or _nav_dirty:
		_build_nav()
	var c := _cell(p)
	return _nav.is_in_boundsv(c) and not _nav.is_point_solid(c)


## build-8i: does a walk from a to b actually get to b (not just to the nearest open ground)?
func reaches(a: Vector3, b: Vector3) -> bool:
	if not walkable(b):
		return false
	var pts := find_path(a, b)
	return not pts.is_empty() and Vector2(pts[-1].x - b.x, pts[-1].z - b.z).length() < 0.3


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + size * 0.5 + RING) * NAV), floori((p.z + size * 0.5 + RING) * NAV))


func _cell_world(c: Vector2i) -> Vector3:
	return Vector3(-size * 0.5 - RING + (c.x + 0.5) / NAV, 0, -size * 0.5 - RING + (c.y + 0.5) / NAV)


func _free_cell_near(c: Vector2i) -> Vector2i:
	if _nav.is_in_boundsv(c) and not _nav.is_point_solid(c):
		return c
	for r in range(1, 14):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var q := c + Vector2i(i, j)
				if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
					var d := Vector2(i, j).length()
					if d < best_d:
						best_d = d
						best = q
		if best.x >= 0:
			return best
	return c


## A walking route from a to b around buildings, fences, trees and the trough: a short list
## of waypoints (straight stretches merged). Empty if there's no way through.
func find_path(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _nav == null or _nav_dirty:
		_build_nav()
	var lim := nav_cells() - 1
	var ca := _free_cell_near(_cell(a).clamp(Vector2i.ZERO, Vector2i(lim, lim)))
	var cb_raw := _cell(b).clamp(Vector2i.ZERO, Vector2i(lim, lim))
	var cb := _free_cell_near(cb_raw)
	var ids := _nav.get_id_path(ca, cb)
	if ids.is_empty():
		return out
	# Keep only the cells where we must turn (line of sight between kept points).
	var pts: Array[Vector3] = []
	for c in ids:
		pts.append(_cell_world(c))
	var keep: Array[Vector3] = []
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear_line(pts[i], pts[j]):
			j -= 1
		keep.append(pts[j])
		i = j
	if not keep.is_empty():
		keep.remove_at(keep.size() - 1)
	for p in keep:
		out.append(p)
	out.append(b if cb == cb_raw else _cell_world(cb))
	return out


func _clear_line(a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	var steps := int(d * NAV * 2.0) + 1
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		var c := _cell(p)
		if not _nav.is_in_boundsv(c) or _nav.is_point_solid(c):
			return false
		# Keep a little clearance either side (solids are already padded, see BODY_PAD).
		for o in CLEARANCE:
			var c2 := _cell(p + o)
			if _nav.is_in_boundsv(c2) and _nav.is_point_solid(c2):
				return false
	return true


## build-8c: the railway is laid with the Kenney Train Kit's track tiles (CC0), scaled to the
## Kenney trains in CountrysideLife (TRAIN_SCALE). False if the model is missing.
const TRACK_MODEL := "res://assets/train/track-detailed.glb"
const TRACK_SCALE := 0.6 # one 1x1 Kenney tile -> 0.6; its rails sit 0.18 either side of the middle


func _build_track_tiles(cs: Node3D, total: float) -> bool:
	if not ResourceLoader.exists(TRACK_MODEL):
		return false
	var m := ModelUtil.load_model(TRACK_MODEL)
	var src: MeshInstance3D = null
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		src = mi
		break
	if src == null or src.mesh == null:
		m.free()
		return false
	var mesh := src.mesh.duplicate() as Mesh
	for i in mesh.get_surface_count():
		var mat = src.get_surface_override_material(i)
		if mat == null:
			mat = mesh.surface_get_material(i)
		mesh.surface_set_material(i, mat)
	m.free()
	var items: Array = []
	var basis := Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * TRACK_SCALE)
	var x := -total * 0.5 + TRACK_SCALE * 0.5
	while x < total * 0.5:
		items.append(Transform3D(basis, Vector3(x, 0.03, track_z)))
		x += TRACK_SCALE
	var mmi := _multi(cs, mesh, items)
	mmi.name = "Track"
	return true


## A dirt country road across the south of the board: wheel ruts with grass between them,
## utility poles with sagging wires, a signpost where your lane joins, a little farm stand,
## and wildflowers along the verges. Looks only.
func _build_country_road(cs: Node3D, lane_x: float, road_z: float) -> void:
	var road := Node3D.new()
	road.name = "CountryRoad"
	cs.add_child(road)
	var total := size + RING * 2
	var w := 1.25
	var dirt: Material = FarmLook._table.get("M_Path")
	if dirt == null:
		dirt = FarmPieces.mat("d8b582")
	var x0 := -total * 0.5
	var bed := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(total, w)
	pm.material = dirt
	bed.mesh = pm
	bed.position = Vector3(0, 0.012, road_z)
	road.add_child(bed)
	# The lane widens into the road with a little apron.
	FarmPieces._box(road, Vector3(1.6, 0.006, 0.5), Vector3(lane_x, 0.014, road_z - w * 0.5 - 0.05), dirt)
	# Ruts: darker wheel tracks, and a grassy hump down the middle.
	var rut := FarmPieces.mat("b48f5d", 0.98)
	for dz in [-0.26, 0.26]:
		FarmPieces._box(road, Vector3(total, 0.008, 0.2), Vector3(0, 0.016, road_z + dz), rut)
	var median: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var x := x0 + 0.2
	while x < -x0 - 0.2:
		if absf(x - lane_x) > 0.7:
			median.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.7, 1.3), 1.0)),
				Vector3(x, 0.05, road_z + rng.randf_range(-0.05, 0.05))))
		x += rng.randf_range(0.12, 0.22)
	var blade := PrismMesh.new()
	blade.size = Vector3(0.08, 0.12, 0.02)
	blade.material = FarmPieces.mat("7cb84a", 0.9)
	_multi(road, blade, median).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Grass banks along both edges.
	var bank := _pmat("verge")
	for dz in [-1, 1]:
		FarmPieces._box(road, Vector3(total, 0.05, 0.12), Vector3(0, 0.025, road_z + dz * (w * 0.5 + 0.03)), bank)
	# Utility poles along the far side, wires sagging between them.
	var wood := FarmPieces.mat("7a5232")
	var pole_z := road_z + w * 0.5 + 0.45
	var poles: Array[Vector3] = []
	var px := x0 + 1.5
	while px < -x0 - 0.5:
		poles.append(Vector3(px, 0, pole_z))
		px += 4.2
	for pp in poles:
		FarmPieces._cyl(road, 0.05, 0.065, 2.3, pp + Vector3(0, 1.15, 0), wood)
		FarmPieces._box(road, Vector3(0.7, 0.07, 0.07), pp + Vector3(0, 2.12, 0), wood)
		for sx in [-0.28, 0.28]:
			FarmPieces._cyl(road, 0.025, 0.025, 0.07, pp + Vector3(sx, 2.19, 0), FarmPieces.mat("e8e2d6", 0.4))
	var wire := FarmPieces.mat("3a3330", 0.6)
	for k in poles.size() - 1:
		var a: Vector3 = poles[k]
		var b: Vector3 = poles[k + 1]
		for sx in [-0.28, 0.28]:
			var segs := 6
			for q in segs:
				var t0 := float(q) / segs
				var t1 := float(q + 1) / segs
				var p0 := a.lerp(b, t0) + Vector3(sx, 2.22 - 0.28 * 4.0 * t0 * (1.0 - t0), 0)
				var p1 := a.lerp(b, t1) + Vector3(sx, 2.22 - 0.28 * 4.0 * t1 * (1.0 - t1), 0)
				var mid := (p0 + p1) * 0.5
				var seg := FarmPieces._box(road, Vector3(p0.distance_to(p1) + 0.01, 0.015, 0.015), mid, wire)
				seg.rotation.z = atan2(p1.y - p0.y, p1.x - p0.x)
	# Signpost at the corner of the lane: two arrow boards.
	var sp := Vector3(lane_x - 0.95, 0, road_z - w * 0.5 - 0.35)
	FarmPieces._box(road, Vector3(0.1, 1.35, 0.1), sp + Vector3(0, 0.67, 0), wood)
	FarmPieces._box(road, Vector3(0.14, 0.06, 0.14), sp + Vector3(0, 1.37, 0), FarmPieces.mat("5e3d24"))
	var signs := [["Village  →", Vector3(0.38, 1.12, 0.0), 0.0], [Game.farm_title(), Vector3(0.0, 0.86, 0.36), -PI / 2.0]]
	for sg in signs:
		var board := Node3D.new()
		board.position = sp + sg[1]
		board.rotation.y = sg[2]
		road.add_child(board)
		FarmPieces._box(board, Vector3(0.78, 0.2, 0.04), Vector3.ZERO, FarmPieces.mat("e2c08c"))
		var tip := FarmPieces._box(board, Vector3(0.15, 0.15, 0.04), Vector3(0.39, 0, 0), FarmPieces.mat("e2c08c"))
		tip.rotation.z = PI / 4.0
		var lb := Label3D.new()
		lb.text = sg[0]
		lb.font = UiKit.font(true)
		lb.font_size = 40
		lb.pixel_size = minf(0.0028, 0.7 / maxf(1.0, UiKit.font(true).get_string_size(str(sg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x))
		if sg[0] != "Village  →":
			lb.name = "FarmName"
			Game.farm_name_changed.connect(func():
				# build-8p: the signpost may have been rebuilt (freed): Marlon's rename crashed here.
				if not is_instance_valid(lb):
					return
				lb.text = Game.farm_title()
				lb.pixel_size = minf(0.0028, 0.7 / maxf(1.0, UiKit.font(true).get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x)))
		lb.modulate = Color("5a3a22")
		lb.outline_size = 0
		lb.position = Vector3(0, 0, 0.025)
		board.add_child(lb)
	# A little honesty farm stand on the other corner: crates of veg under a striped awning.
	var st := Vector3(lane_x + 1.15, 0, road_z - w * 0.5 - 0.42)
	stall_pos = st
	FarmPieces._box(road, Vector3(0.9, 0.06, 0.42), st + Vector3(0, 0.45, 0), FarmPieces.mat("c98a4b"))
	for sx in [-0.4, 0.4]:
		FarmPieces._box(road, Vector3(0.06, 1.0, 0.06), st + Vector3(sx, 0.5, -0.16), wood)
		FarmPieces._box(road, Vector3(0.06, 0.45, 0.06), st + Vector3(sx, 0.22, 0.16), wood)
	for k in 4:
		var aw := FarmPieces._box(road, Vector3(0.24, 0.03, 0.5), st + Vector3(-0.36 + k * 0.24, 1.02, 0.02), FarmPieces.mat("e86a5a" if k % 2 == 0 else "f6f1e7"))
		aw.rotation.x = 0.35
	FarmPieces.crate(road, st + Vector3(-0.22, 0.6, 0), 0.24, 0.1)
	FarmPieces.crate(road, st + Vector3(0.2, 0.6, 0), 0.24, -0.15)
	for k in 5:
		FarmPieces._ball(road, 0.055, st + Vector3(-0.3 + (k % 3) * 0.08, 0.75, -0.04 + (k / 3) * 0.08), FarmPieces.mat("f08a4b", 0.7))
		FarmPieces._ball(road, 0.05, st + Vector3(0.14 + (k % 3) * 0.07, 0.75, -0.04 + (k / 3) * 0.08), FarmPieces.mat("e8505a", 0.6))
	FarmPieces.barrel(road, st + Vector3(0.62, 0, 0.1), 0.13)
	FarmPieces.hay_bale(road, Vector3(lane_x + 2.4, 0, road_z - w * 0.5 - 0.55), 0.6, 0.27)
	# Wildflowers along the verges.
	var cols := ["f6f1e7", "f2c94c", "e86a8a", "b49be0"]
	var heads := {}
	for k in 70:
		var fx := rng.randf_range(x0 + 0.3, -x0 - 0.3)
		if absf(fx - lane_x) < 1.8:
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var fz := road_z + side * (w * 0.5 + rng.randf_range(0.12, 0.35))
		var col: String = cols[rng.randi() % cols.size()]
		if not heads.has(col):
			heads[col] = []
		for q in 3:
			heads[col].append(Transform3D(Basis(), Vector3(fx + rng.randf_range(-0.08, 0.08), rng.randf_range(0.1, 0.16), fz + rng.randf_range(-0.06, 0.06))))
	for col in heads:
		var hm := SphereMesh.new()
		hm.radius = 0.04
		hm.height = 0.07
		hm.radial_segments = 6
		hm.rings = 3
		hm.material = FarmPieces.mat(col, 0.7)
		_multi(road, hm, heads[col]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _piece_model(kind: String) -> Node3D:
	match kind:
		"coop": return FarmPieces.coop()
		"shed": return FarmPieces.shed()
		"silo": return FarmPieces.silo()
		"greenhouse": return FarmPieces.greenhouse()
		"preserves": return FarmPieces.preserves()
		"stable": return FarmPieces.stable()
		"well": return FarmPieces.well()
		"mill": return FarmPieces.mill()
		"press": return FarmPieces.press()
		"pond": return DuckPond.new()
		"granary": return FarmPieces.granary()
		"churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom": return FarmPieces.machine(kind)
		"tower": return FarmPieces.water_tower()
	return FarmPieces.barn()


## A machine at work (build-8d bubble): a clock while it works; when it's ready, what came out
## and how many, bobbing. The full line shows when the farmer is close.
func _add_machine_sign(n: Node3D, p: Dictionary) -> void:
	var ready := Game.machine_ready(p)
	var j: Dictionary = p.job
	var out: String = Game.job_output(p)
	var bb: WorldBubble
	if ready:
		bb = WorldBubble.make(out if ResourceLoader.exists("res://ui/icons/%s.png" % out) else "check", "×%d" % j.n, "ready",
			"Ready! %d %s" % [j.n, Game.item_name(out)], true)
	else:
		bb = WorldBubble.make("clock", "", "plain", "Working…\nready tomorrow")
	bb.position = Vector3(0, _model_top(n) + 0.25, 0)
	n.add_child(bb)


## Upkeep due: a red hammer bubble over the building (the cost when you walk up) and a loose
## plank leaning on it.
func _add_repair_sign(n: Node3D, p: Dictionary) -> void:
	var bb := WorldBubble.make("build", "", "alert", "Needs upkeep\n%s" % Game.cost_text(Game.REPAIR[p.kind]))
	bb.position = Vector3(0, _model_top(n) + 0.3, 0)
	n.add_child(bb)
	var half: float = Game.PIECES[p.kind].size * 0.5
	var plank := FarmPieces._box(n, Vector3(0.12, 0.8, 0.04), Vector3(half - 0.35, 0.38, half - 0.25), FarmPieces.mat("d9a066"))
	plank.rotation.z = 0.35


func _pmat(kind: String) -> StandardMaterial3D:
	if not _parcel_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.roughness = 0.08 if kind == "water" else 0.95
		if kind == "water":
			m.metallic_specular = 0.8
		m.albedo_color = Color(PARCEL_LOOK["spring"][kind])
		_parcel_mats[kind] = m
	return _parcel_mats[kind]


## Snow on the fields for sale in winter, golden rice in autumn, icy paddies (no shoots) in winter.
func _season_parcels() -> void:
	for pc in Game.parcels():
		if _parcel_nodes.has(pc.id):
			var l: Label3D = _parcel_nodes[pc.id].get_node_or_null("PriceLabel")
			if l:
				l.text = parcel_label(pc)
	var look: Dictionary = PARCEL_LOOK[Game.season()]
	for k in look:
		_pmat(k).albedo_color = Color(look[k])
	for n in _rice_nodes:
		if is_instance_valid(n):
			n.visible = Game.season() != "winter"
	# Harvested by winter: only snow-covered soil is left.
	CropFields.set_season(Game.season())
	for n in _crop_nodes:
		if is_instance_valid(n):
			n.visible = Game.season() != "winter"
