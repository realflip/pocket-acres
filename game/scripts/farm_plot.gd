extends Node3D
## The tillable field: a grid of tiles over the empty vegetable bed.
## Each tile: tilled -> (seeded) -> watered daily -> grows -> ripe -> harvest.

signal tile_changed(tile: Vector2i)
signal harvested(tile: Vector2i, item: String)

const TILE := 0.5
## Bed top-left corner in Godot space (Blender x, -y). Bed soil top sits at y = 0.10.
@export var origin := Vector3(-2.9, 0.1, 0.7)
@export var cols := 4
@export var rows := 13

const COL_TILLED := Color("6e4127")
const COL_WET := Color("472816")

var tiles := {} # Vector2i -> Dictionary
var _mat_tilled: StandardMaterial3D
var _mat_wet: StandardMaterial3D
var _soil_mesh: BoxMesh
var _seed_mesh: SphereMesh
var _models := {} # path -> PackedScene


func _ready() -> void:
	_mat_tilled = _mat(COL_TILLED)
	_mat_wet = _mat(COL_WET)
	_soil_mesh = BoxMesh.new()
	_soil_mesh.size = Vector3(TILE * 0.9, 0.04, TILE * 0.9)
	_seed_mesh = SphereMesh.new()
	_seed_mesh.radius = 0.06
	_seed_mesh.height = 0.06
	_seed_mesh.material = _mat(Color("5a3520"))
	for c in cols:
		for r in rows:
			tiles[Vector2i(c, r)] = {"tilled": false, "watered": false, "crop": "", "age": 0, "node": null, "spr": 0}


## Move/resize the field (blank-canvas farms). Tiles that stay inside keep their crops;
## anything now outside is dropped. Returns how many planted tiles were lost.
func configure(new_origin: Vector3, new_cols: int, new_rows: int, move := Vector3.ZERO) -> int:
	var keep := {} # world-space key -> data
	for t in tiles:
		var d: Dictionary = tiles[t]
		if d.node:
			d.node.queue_free()
			d.node = null
		if d.tilled or d.get("spr", 0) > 0:
			var w := tile_center(t) + move # a moved field takes its crops (and sprinklers) along
			keep[Vector2i(roundi(w.x * 4.0), roundi(w.z * 4.0))] = d
	origin = new_origin
	cols = new_cols
	rows = new_rows
	tiles.clear()
	var lost := 0
	for c in cols:
		for r in rows:
			var t := Vector2i(c, r)
			var w := tile_center(t)
			var k := Vector2i(roundi(w.x * 4.0), roundi(w.z * 4.0))
			if keep.has(k):
				tiles[t] = keep[k]
				keep.erase(k)
			else:
				tiles[t] = {"tilled": false, "watered": false, "crop": "", "age": 0, "node": null, "spr": 0}
			_refresh(t)
	for k in keep:
		if keep[k].crop != "":
			lost += 1
	return lost


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


# ---------- coordinates ----------
func world_to_tile(p: Vector3) -> Vector2i:
	var t := Vector2i(floori((p.x - origin.x) / TILE), floori((p.z - origin.z) / TILE))
	return t if tiles.has(t) else Vector2i(-1, -1)


## Tile index even outside the grid (for drag rectangles that start/end off the field).
func world_to_tile_raw(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / TILE), floori((p.z - origin.z) / TILE))


func tiles_in_rect(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in range(clampi(mini(a.x, b.x), 0, cols - 1), clampi(maxi(a.x, b.x), 0, cols - 1) + 1):
		for r in range(clampi(mini(a.y, b.y), 0, rows - 1), clampi(maxi(a.y, b.y), 0, rows - 1) + 1):
			out.append(Vector2i(c, r))
	return out


func has_tile(t: Vector2i) -> bool:
	return tiles.has(t)


func tile_center(t: Vector2i) -> Vector3:
	return origin + Vector3((t.x + 0.5) * TILE, 0.0, (t.y + 0.5) * TILE)


# ---------- queries ----------
func is_ripe(t: Vector2i) -> bool:
	var d: Dictionary = tiles.get(t, {})
	return d.get("crop", "") != "" and d.age >= Game.crop_days(d.crop)


## What pressing "use" would do here with this item ("" = nothing). Used for prompts too.
func action_for(t: Vector2i, item: String) -> String:
	if not tiles.has(t):
		return ""
	var d: Dictionary = tiles[t]
	if d.get("spr", 0) > 0:
		return "pickup" if item == "sickle" else ""
	if item in Game.PLACEABLES:
		return "place" if d.crop == "" and Game.count(item) > 0 else ""
	if is_ripe(t):
		return "harvest"
	if d.crop == "withered" and item in ["hoe", "sickle"]:
		return "clear"
	match item:
		"hoe":
			return "till" if not d.tilled else ""
		"can":
			return "water" if d.tilled and not d.watered else ""
		"sickle":
			return "clear" if d.crop != "" else ""
	if Game.ITEMS.get(item, {}).has("plants"):
		return "plant" if d.tilled and d.crop == "" and Game.count(item) > 0 and Game.in_season(Game.ITEMS[item].plants) else ""
	return ""


# ---------- actions ----------
## Returns the action performed ("" if nothing happened).
## free = true: no energy (the extra tiles a copper tool works).
func use_item(t: Vector2i, item: String, free := false) -> String:
	var act := action_for(t, item)
	if act == "":
		return ""
	var d: Dictionary = tiles[t]
	if act == "harvest":
		var why := Game.can_carry(Game.CROPS[d.crop].item, 1)
		if why != "":
			Game.toast.emit(why, "wheelbarrow")
			return ""
	match act:
		"place":
			Game.remove_item(item)
			d.spr = 2 if item == "sprinkler_q" else 1
			if Game.count(item) == 0:
				Game.select_slot(0) # its hotbar slot goes away
		"pickup":
			Game.add_item("sprinkler_q" if d.spr == 2 else "sprinkler")
			d.spr = 0
			Game.hotbar_changed.emit(Game.selected_slot)
		"harvest":
			var crop: String = d.crop
			var info: Dictionary = Game.CROPS[crop]
			var item_id: String = info.item
			_pop_crop(d)
			if info.regrow > 0:
				d.age = Game.crop_days(crop) - Game.crop_regrow(crop)
			else:
				d.crop = ""
				d.age = 0
			Game.add_item(item_id)
			harvested.emit(t, item_id)
			Game.chore_event("harvest")
		"till":
			if not free and not Game.use_energy(Game.ITEMS.hoe.energy):
				return ""
			d.tilled = true
			d.watered = Game.is_wet() # rain keeps fresh soil wet too
			Game.chore_event("till")
		"water":
			if not free and not Game.use_energy(Game.ITEMS.can.energy):
				return ""
			d.watered = true
			if d.crop != "":
				Game.chore_event("water")
		"clear":
			d.crop = ""
			d.age = 0
		"plant":
			Game.remove_item(item)
			d.crop = Game.ITEMS[item].plants
			d.age = 0
			Game.chore_event("plant")
	_refresh(t)
	tile_changed.emit(t)
	return act


## Called once per night. Watered crops grow one day; soil dries.
func grow_day() -> void:
	for t in tiles:
		var d: Dictionary = tiles[t]
		if d.crop != "" and d.watered:
			d.age += 1
		d.watered = false
		_refresh(t)


## Morning after a night's sleep: rain waters every tilled tile; a new season withers
## whatever can't grow in it. Returns {"withered": n, "watered": n}.
func morning_update(new_season: bool) -> Dictionary:
	var out := {"withered": 0, "watered": 0}
	for t in tiles:
		var d: Dictionary = tiles[t]
		if new_season and d.crop != "" and d.crop != "withered" and not Game.in_season(d.crop):
			d.crop = "withered"
			d.age = 1
			out.withered += 1
		if Game.is_wet() and d.tilled and not d.watered:
			d.watered = true
			out.watered += 1
	# Sprinklers: the 4 tiles around (or all 8 for a quality one), every morning.
	out["sprinkled"] = 0
	for t in tiles:
		var spr: int = tiles[t].get("spr", 0)
		if spr == 0:
			continue
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if (dx == 0 and dz == 0) or (spr == 1 and dx != 0 and dz != 0):
					continue
				var n: Vector2i = t + Vector2i(dx, dz)
				if tiles.has(n) and tiles[n].tilled and not tiles[n].watered:
					tiles[n].watered = true
					out.sprinkled += 1
	for t in tiles:
		_refresh(t)
	return out


# ---------- visuals ----------
func _refresh(t: Vector2i) -> void:
	var d: Dictionary = tiles[t]
	if d.node:
		d.node.queue_free()
		d.node = null
	if not d.tilled and d.get("spr", 0) == 0:
		return
	var root := Node3D.new()
	root.position = tile_center(t)
	add_child(root)
	d.node = root
	if d.get("spr", 0) > 0:
		root.add_child(FarmPieces.sprinkler(d.spr == 2))
		if not d.tilled:
			return
	var soil := MeshInstance3D.new()
	soil.mesh = _soil_mesh
	soil.material_override = _mat_wet if d.watered else _mat_tilled
	soil.position.y = 0.01
	root.add_child(soil)
	if d.crop == "":
		return
	var info: Dictionary = Game.CROPS[d.crop]
	var model: Node3D
	if d.age == 0:
		model = MeshInstance3D.new()
		(model as MeshInstance3D).mesh = _seed_mesh
		model.position.y = 0.03
	else:
		var path: String
		var days := Game.crop_days(d.crop)
		if d.age >= days:
			path = info.ripe
		else:
			var stages: Array = info.stages
			var idx := mini(stages.size() - 1, int(float(d.age - 1) * stages.size() / maxf(1.0, days - 1)))
			path = stages[idx]
		model = ModelUtil.load_model(path, info.get("recolor", {}))
		model.scale = Vector3.ONE * 0.85
		model.rotation.y = float(hash(t) % 628) / 100.0
		model.position.y = 0.03
		if info.has("tint"):
			_tint(model, info.tint)
		if info.has("fruit") and d.age >= Game.crop_days(d.crop):
			_add_fruit(model, info.fruit, hash(t))
	root.add_child(model)
	d["model"] = model


static var _tint_mats := {}
static var _fruit_mats := {}


func _tint(model: Node3D, c: Color) -> void:
	if not _tint_mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		_tint_mats[c] = m
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _tint_mats[c]


## Little round fruit on a leafy plant (tomatoes on the vine, potatoes poking out of the soil).
func _add_fruit(model: Node3D, f: Dictionary, salt: int) -> void:
	var c: Color = f.color
	if not _fruit_mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.6
		_fruit_mats[c] = m
	var mesh := SphereMesh.new()
	mesh.radius = f.r
	mesh.height = f.r * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.material = _fruit_mats[c]
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for i in int(f.n):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var a := TAU * i / float(f.n) + rng.randf_range(-0.3, 0.3)
		var rr: float = f.spread * rng.randf_range(0.6, 1.0)
		mi.position = Vector3(cos(a) * rr, f.y + rng.randf_range(0.0, 0.08), sin(a) * rr) / model.scale.x
		model.add_child(mi)


func _pop_crop(d: Dictionary) -> void:
	var m: Node3D = d.get("model")
	if m == null or not is_instance_valid(m):
		return
	# Detach so the tile refresh doesn't delete it mid-animation.
	var gp := m.global_transform
	m.get_parent().remove_child(m)
	add_child(m)
	m.global_transform = gp
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "position:y", m.position.y + 0.7, 0.25)
	tw.parallel().tween_property(m, "scale", m.scale * 1.4, 0.25)
	tw.tween_property(m, "scale", Vector3.ZERO, 0.15)
	tw.tween_callback(m.queue_free)


# ---------- save/load ----------
func to_dict() -> Dictionary:
	var out := {}
	for t in tiles:
		var d: Dictionary = tiles[t]
		if d.tilled or d.get("spr", 0) > 0:
			out["%d,%d" % [t.x, t.y]] = {"watered": d.watered, "crop": d.crop, "age": d.age, "tilled": d.tilled, "spr": d.get("spr", 0)}
	return out


func from_dict(data: Dictionary) -> void:
	for t in tiles:
		var d: Dictionary = tiles[t]
		d.tilled = false
		d.watered = false
		d.crop = ""
		d.age = 0
		d.spr = 0
	for key in data:
		var parts: PackedStringArray = str(key).split(",")
		var t := Vector2i(int(parts[0]), int(parts[1]))
		if not tiles.has(t):
			continue
		var src: Dictionary = data[key]
		var d: Dictionary = tiles[t]
		d.tilled = bool(src.get("tilled", true))
		d.spr = int(src.get("spr", 0))
		d.watered = bool(src.get("watered", false))
		d.crop = str(src.get("crop", ""))
		d.age = int(src.get("age", 0))
		if d.crop != "" and not Game.CROPS.has(d.crop):
			d.crop = ""
	for t in tiles:
		_refresh(t)
