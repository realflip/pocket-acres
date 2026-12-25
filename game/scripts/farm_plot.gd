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
## Greenhouse beds: extra tiles whose x starts at GH (so they never clash with the field's),
## laid out from gh_origin. Any crop grows there in any season; rain doesn't reach them.
const GH := 1000
var gh_origin := Vector3.ZERO
var gh_cols := 0
var gh_rows := 0
## More fields (blank farms): field k ≥ 1 is laid out from extra[k - 1].origin and its
## tiles' x starts at (k + 1) * GH. Field 0 uses origin / cols / rows with x from 0.
var extra: Array = [] # [{origin, cols, rows}]
## Each field's kind, by index: "garden" or "big" (build 7j). Missing = garden.
var field_kinds: Array = []
var _mat_tilled: Material
var _mat_wet: Material
var _soil_mesh: BoxMesh
var _seed_mesh: SphereMesh
var _models := {} # path -> PackedScene


func _ready() -> void:
	Settings.changed.connect(_on_settings)
	_bars_shown = Settings.crop_bars
	FarmLook._build_table()
	_mat_tilled = FarmLook.soil_mat(false)
	_mat_wet = FarmLook.soil_mat(true)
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
	return configure_fields([{"origin": new_origin, "cols": new_cols, "rows": new_rows}], move, 0)


## Lay out every field (blank farms). Crops keep their spot in the world, so a field can
## be reshaped, removed or re-ordered; `move` shifts field `moved`'s crops with it.
func configure_fields(list: Array, move := Vector3.ZERO, moved := -1) -> int:
	var keep := {} # world-space key -> data
	var gh_tiles := {}
	for t in tiles:
		if in_greenhouse(t):
			gh_tiles[t] = tiles[t]
			continue
		var d: Dictionary = tiles[t]
		if d.node:
			d.node.queue_free()
			d.node = null
		if d.tilled or d.get("spr", 0) > 0:
			var w := tile_center(t) + (move if field_of(t) == moved else Vector3.ZERO) # a moved field takes its crops (and sprinklers) along
			keep[Vector2i(roundi(w.x * 4.0), roundi(w.z * 4.0))] = d
	if list.is_empty():
		list = [{"origin": Vector3.ZERO, "cols": 0, "rows": 0}]
	origin = list[0].origin
	cols = list[0].cols
	rows = list[0].rows
	extra = list.slice(1)
	field_kinds = list.map(func(e): return str(e.get("kind", "garden")))
	tiles = gh_tiles
	var lost := 0
	for k in list.size():
		var b := field_base(k)
		for c in int(list[k].cols):
			for r in int(list[k].rows):
				var t := Vector2i(b + c, r)
				var w := tile_center(t)
				var key := Vector2i(roundi(w.x * 4.0), roundi(w.z * 4.0))
				if keep.has(key):
					tiles[t] = keep[key]
					keep.erase(key)
				else:
					tiles[t] = {"tilled": false, "watered": false, "crop": "", "age": 0, "node": null, "spr": 0}
				_refresh(t)
	for key in keep:
		if keep[key].crop != "":
			lost += 1
	return lost


## First tile x of field k.
static func field_base(k: int) -> int:
	return 0 if k == 0 else (k + 1) * GH


## Which field a tile belongs to (-1 = the greenhouse).
static func field_of(t: Vector2i) -> int:
	var b := floori(t.x / float(GH))
	if b <= 0:
		return 0
	return -1 if b == 1 else b - 1


## [origin, cols, rows, first x] of field k (k = -1: the greenhouse).
func _region(k: int) -> Array:
	if k == -1:
		return [gh_origin, gh_cols, gh_rows, GH]
	if k == 0:
		return [origin, cols, rows, 0]
	if k - 1 < extra.size():
		var e: Dictionary = extra[k - 1]
		return [e.origin, int(e.cols), int(e.rows), field_base(k)]
	return [Vector3.ZERO, 0, 0, field_base(k)]


## "garden", "big", "greenhouse" (or "any" on the starter farm): what kind of bed tile t is in.
func kind_at(t: Vector2i) -> String:
	var k := field_of(t)
	if k < 0:
		return "greenhouse"
	if not Game.is_blank():
		return "any" # the starter farm keeps its one all-purpose field
	return field_kinds[k] if k < field_kinds.size() else "garden"


## Why this seed can't be planted on tile t ("" = it can, or it isn't a planting question).
func plant_refusal(t: Vector2i, item: String) -> String:
	if tiles.has(t) and item in Game.PLACEABLES and kind_at(t) == "big":
		return "Sprinklers are for gardens and the greenhouse. A big field gets its water from a water tower and pipes"
	if not tiles.has(t) or not Game.ITEMS.get(item, {}).has("plants"):
		return ""
	return Game.crop_refusal(Game.ITEMS[item].plants, kind_at(t))


func field_count() -> int:
	return 1 + extra.size()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


# ---------- coordinates ----------
func world_to_tile(p: Vector3) -> Vector2i:
	var t := world_to_tile_raw(p)
	return t if tiles.has(t) else Vector2i(-1, -1)


func _in_region(k: int, p: Vector3) -> bool:
	var g := _region(k)
	var o: Vector3 = g[0]
	return g[1] > 0 and p.x >= o.x and p.z >= o.z and p.x < o.x + g[1] * TILE and p.z < o.z + g[2] * TILE


## Tile index even outside the grid (for drag rectangles that start/end off the field).
## `near`: a tile whose field (or greenhouse) to measure from, for drags that leave it.
func world_to_tile_raw(p: Vector3, near := Vector2i(-99999, 0)) -> Vector2i:
	var k := 0
	if near.x != -99999:
		k = field_of(near)
	elif _in_region(-1, p):
		k = -1
	else:
		for e in extra.size():
			if _in_region(e + 1, p):
				k = e + 1
				break
	var g := _region(k)
	var o: Vector3 = g[0]
	var x: int = g[3] + floori((p.x - o.x) / TILE)
	if k != 0: # stay inside this field's index range so a drag off its edge still counts
		x = clampi(x, g[3], g[3] + GH - 1)
	return Vector2i(x, floori((p.z - o.z) / TILE))


static func in_greenhouse(t: Vector2i) -> bool:
	return field_of(t) == -1


func tiles_in_rect(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var k := field_of(a)
	if field_of(b) != k:
		return out # a drag from one field into another: nothing
	var g := _region(k)
	var x0: int = g[3]
	var nc: int = g[1]
	var nr: int = g[2]
	if nc <= 0 or nr <= 0:
		return out
	for c in range(clampi(mini(a.x, b.x) - x0, 0, nc - 1), clampi(maxi(a.x, b.x) - x0, 0, nc - 1) + 1):
		for r in range(clampi(mini(a.y, b.y), 0, nr - 1), clampi(maxi(a.y, b.y), 0, nr - 1) + 1):
			out.append(Vector2i(c + x0, r))
	return out


## Lay out (or remove, with cols = 0) the greenhouse beds. Crops already there stay.
func set_greenhouse(new_origin: Vector3, new_cols: int, new_rows: int) -> void:
	if new_origin.is_equal_approx(gh_origin) and new_cols == gh_cols and new_rows == gh_rows:
		return
	var keep := {}
	for t in tiles.keys():
		if in_greenhouse(t):
			var d: Dictionary = tiles[t]
			if d.node:
				d.node.queue_free()
				d.node = null
			keep[Vector2i(t.x - GH, t.y)] = d
			tiles.erase(t)
	gh_origin = new_origin
	gh_cols = new_cols
	gh_rows = new_rows
	for c in gh_cols:
		for r in gh_rows:
			var t := Vector2i(GH + c, r)
			tiles[t] = keep.get(Vector2i(c, r), {"tilled": false, "watered": false, "crop": "", "age": 0, "node": null, "spr": 0})
			_refresh(t)


func has_tile(t: Vector2i) -> bool:
	return tiles.has(t)


func tile_center(t: Vector2i) -> Vector3:
	var g := _region(field_of(t))
	return (g[0] as Vector3) + Vector3((t.x - int(g[3]) + 0.5) * TILE, 0.0, (t.y + 0.5) * TILE)


# ---------- queries ----------
func is_ripe(t: Vector2i) -> bool:
	var d: Dictionary = tiles.get(t, {})
	return d.get("crop", "") != "" and d.age >= Game.crop_days(d.crop)


## What pressing "use" would do here with this item ("" = nothing). Used for prompts too.
func action_for(t: Vector2i, item: String) -> String:
	if not tiles.has(t):
		return ""
	if in_greenhouse(t) and Game.greenhouse_closed():
		return "" # build-9b: moved, and not rebuilt yet
	var d: Dictionary = tiles[t]
	if d.get("spr", 0) > 0:
		return "pickup" if item == "sickle" else ""
	if item == "spreader": # build-9d: once per crop, while it's growing
		return "feed" if d.crop != "" and d.crop != "withered" and not is_ripe(t) and not d.get("fert", false) else ""
	if item in Game.PLACEABLES:
		return "place" if d.crop == "" and Game.count(item) > 0 and kind_at(t) != "big" else "" # (9c: big fields have pipes)
	if is_ripe(t):
		# build-8k (Marlon, Dec 18): picking needs the sickle (or the tractor's harvester).
		if item == "harvester":
			return "harvest" if Game.hopper_used() < Game.HOPPER_CAP else ""
		return "harvest" if item == "sickle" else ""
	if item == "harvester":
		return ""
	# build-8q: harvest early, only while main runs a job you said yes to (allow_early).
	if item == "sickle" and allow_early and early_ok(t):
		return "harvest"
	# build-8f: the sickle only harvests. Dead plants go with the shovel or the hoe; the shovel
	# also digs up growing plants you don't want (on purpose, never by a harvest drag).
	if d.crop == "withered" and item in ["hoe", "shovel"]:
		return "clear"
	match item:
		"hoe":
			return "till" if not d.tilled else ""
		"can":
			return "water" if d.tilled and not d.watered else ""
		"shovel":
			return "clear" if d.crop != "" else ""
	if Game.ITEMS.get(item, {}).has("plants"):
		return "plant" if d.tilled and d.crop == "" and Game.count(item) > 0 and (in_greenhouse(t) or Game.in_season(Game.ITEMS[item].plants)) \
			and Game.crop_fits(Game.ITEMS[item].plants, kind_at(t)) else ""
	return ""


# ---------- build-8q: harvest early ----------
## A growing crop can be cut early from half grown; you get growth × the crop, rounded
## (EARLY_ROUND carries the leftover from tile to tile, so a field gives "about" its share).
const EARLY_MIN := 0.5
const EARLY_ROUND := 0.4999
var allow_early := false
var early_acc := 0.0


func growth(t: Vector2i) -> float:
	var d: Dictionary = tiles.get(t, {})
	if d.get("crop", "") in ["", "withered"]:
		return 0.0
	return clampf(float(d.age) / float(maxi(1, Game.crop_days(d.crop))), 0.0, 1.0)


func early_ok(t: Vector2i) -> bool:
	var d: Dictionary = tiles.get(t, {})
	return not d.is_empty() and d.get("spr", 0) == 0 and not d.crop in ["", "withered"] and not is_ripe(t) and growth(t) >= EARLY_MIN


## [what you'd get, what it would be when ripe] for harvesting these tiles early.
func early_preview(ts: Array) -> Array:
	var acc := EARLY_ROUND
	var got := 0
	for t in ts:
		acc += growth(t)
		got += floori(acc)
		acc -= floori(acc)
	return [got, ts.size()]


## Growing crops left dry overnight and not watered yet today.
func wilting_count() -> int:
	var n := 0
	for t in tiles:
		var d: Dictionary = tiles[t]
		if int(d.get("dry", 0)) > 0 and not d.crop in ["", "withered"] and not d.watered:
			n += 1
	return n


func withered_count() -> int:
	var n := 0
	for t in tiles:
		if tiles[t].crop == "withered":
			n += 1
	return n


# ---------- actions ----------
## build-7n: seconds until the farmer's tool lands. While main sets it, use_item changes the
## tile's state at once but shows the change (new soil, the crop popping) only then.
var fx_delay := 0.0
## Returns the action performed ("" if nothing happened).
## free = true: no energy (the extra tiles a copper tool works).
func use_item(t: Vector2i, item: String, free := false) -> String:
	var act := action_for(t, item)
	if act == "":
		return ""
	var d: Dictionary = tiles[t]
	if act == "harvest" and item != "harvester":
		var why := Game.can_carry(Game.CROPS[d.crop].item, 1)
		if why != "":
			Game.toast.emit(why, "wheelbarrow")
			return ""
	# A big field by hand: planting and picking cost energy too, and tools cost double.
	var big_hand := not free and kind_at(t) == "big"
	if big_hand and act in ["plant", "harvest"] and not Game.use_energy(Game.BIG_HAND_PICK):
		return ""
	# build-8i: planting in a garden (or greenhouse bed) costs half an energy a seed.
	if act == "plant" and not free and not big_hand and not Game.plant_energy(false):
		return ""
	if act == "feed" and not Game.use_fertilizer():
		return ""
	if act in ["harvest", "clear", "plant"]:
		d.erase("fert")
	match act:
		"feed":
			d["fert"] = true
			d.age = int(d.age) + 1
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
			if fx_delay <= 0.01:
				_pop_crop(d)
			if not is_ripe(t):
				# build-8q: early: the plant is used up (no regrow, no seed), and you get its
				# share of a crop (carried over from tile to tile).
				early_acc += growth(t)
				var got := floori(early_acc)
				early_acc -= got
				d.crop = ""
				d.age = 0
				if got > 0:
					Game.add_item(item_id, got)
					harvested.emit(t, item_id)
				Game.chore_event("harvest")
				if fx_delay > 0.01:
					get_tree().create_timer(fx_delay).timeout.connect(func():
						if tiles.has(t):
							_refresh(t))
				else:
					_refresh(t)
				tile_changed.emit(t)
				return act
			if info.regrow > 0:
				d.age = Game.crop_days(crop) - Game.crop_regrow(crop)
			else:
				d.crop = ""
				d.age = 0
			if item == "harvester":
				Game.hopper_add(item_id)
			else:
				Game.add_item(item_id)
			# build-8f+: now and then a seed comes up with the crop (Marlon's idea).
			var seed_id := "seed_" + crop
			if Game.ITEMS.has(seed_id) and randf() < Game.SEED_DROP_CHANCE:
				Game.add_item(seed_id)
				Game.toast.emit("Lucky! A free %s" % Game.item_name(seed_id).to_lower().trim_suffix("s"), seed_id)
			harvested.emit(t, item_id)
			Game.chore_event("harvest")
		"till":
			if not free and not Game.use_energy(Game.tool_energy("hoe") * (Game.BIG_HAND_ENERGY if big_hand else 1)):
				return ""
			d.tilled = true
			d.watered = Game.is_wet() # rain keeps fresh soil wet too
			Game.chore_event("till")
		"water":
			if Game.can_needs_water() and Game.can_water <= 0:
				Game.toast.emit("Your watering can is empty: fill it at a well", "can")
				return ""
			if not free and not Game.use_energy(Game.tool_energy("can") * (Game.BIG_HAND_ENERGY if big_hand else 1)):
				return ""
			if Game.can_needs_water():
				Game.can_water -= 1
				Game.hotbar_changed.emit(Game.selected_slot)
			d.watered = true
			if d.crop != "":
				Game.chore_event("water")
		"clear":
			# build-8r: digging up costs the tool's energy like tilling (it was free).
			if not free and not Game.use_energy(Game.tool_energy(item) * (Game.BIG_HAND_ENERGY if big_hand else 1)):
				return ""
			d.crop = ""
			d.age = 0
		"plant":
			Game.remove_item(item)
			d.crop = Game.ITEMS[item].plants
			d.age = 0
			d["dry"] = 0
			Game.chore_event("plant")
	if fx_delay > 0.01:
		var pop := act == "harvest" and item != "harvester"
		get_tree().create_timer(fx_delay).timeout.connect(func():
			if not tiles.has(t):
				return
			if pop:
				_pop_crop(tiles[t])
			_refresh(t))
	else:
		_refresh(t)
	tile_changed.emit(t)
	return act


## Called once per night. Watered crops grow one day; soil dries.
## Overnight: watered crops grow a day. A growing crop left dry wilts, and after DRY_DAYS dry
## nights in a row it dies (ripe crops waiting to be picked don't mind). Returns how many died.
const DRY_DAYS := 3


func grow_day() -> int:
	var died := 0
	var gh_waits: bool = Game.greenhouse_closed()
	for t in tiles:
		if gh_waits and in_greenhouse(t):
			continue # build-9b: the crops wait while the greenhouse is being rebuilt
		var d: Dictionary = tiles[t]
		if d.crop != "" and d.crop != "withered" and not is_ripe(t):
			if d.watered:
				d.age += 1
				d["dry"] = 0
			else:
				d["dry"] = int(d.get("dry", 0)) + 1
				if int(d.dry) >= DRY_DAYS:
					d["why"] = "dry" # build-8p: why it died, for the bubble and the tile text
					d["was"] = d.crop
					d.crop = "withered"
					d.age = 1
					d.dry = 0
					died += 1
		else:
			d["dry"] = 0
		d.watered = false
		_refresh(t)
	return died


## How many growing crops went without water last night (they're wilting).
func thirsty_count() -> int:
	var n := 0
	for t in tiles:
		if int(tiles[t].get("dry", 0)) > 0 and tiles[t].crop != "" and tiles[t].crop != "withered":
			n += 1
	return n


## Morning after a night's sleep: rain waters every tilled tile; a new season withers
## whatever can't grow in it. Returns {"withered": n, "watered": n}.
func morning_update(new_season: bool) -> Dictionary:
	var out := {"withered": 0, "watered": 0, "lost": {}}
	for t in tiles:
		var d: Dictionary = tiles[t]
		if new_season and d.crop != "" and d.crop != "withered" and not Game.in_season(d.crop) and not in_greenhouse(t):
			# build-8p: remember why and what it was, so the bubble and the morning card can say.
			out.lost[d.crop] = int(out.lost.get(d.crop, 0)) + 1
			d["why"] = "season"
			d["was"] = d.crop
			d.crop = "withered"
			d.age = 1
			out.withered += 1
		if Game.is_wet() and d.tilled and not d.watered and not in_greenhouse(t):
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
	# build-9c: the water tower waters whole big fields.
	out["piped"] = 0
	var wet: Array = Game.irrigated_fields() if Game.is_blank() else []
	if not wet.is_empty():
		for t in tiles:
			if field_of(t) in wet and tiles[t].tilled and not tiles[t].watered:
				tiles[t].watered = true
				out.piped += 1
	for t in tiles:
		_refresh(t)
	return out


# ---------- visuals ----------
var _fert_mesh: Mesh


static func _make_fert_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radius = 0.016
	ball.height = 0.026
	ball.radial_segments = 5
	ball.rings = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 14:
		st.append_from(ball, 0, Transform3D(Basis(), Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("e9e2cc")
	m.roughness = 0.9
	st.set_material(m)
	return st.commit()


func _refresh(t: Vector2i) -> void:
	_bubbles_dirty = true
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
	if d.get("fert", false): # build-9d: a few pale grains of fertilizer on the soil
		if _fert_mesh == null:
			_fert_mesh = _make_fert_mesh()
		var fm := MeshInstance3D.new()
		fm.mesh = _fert_mesh
		fm.position.y = 0.03
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fm)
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
	elif d.crop in Game.FIELD_CROPS:
		# build-8a: field crops are dense rows drawn in code, growing from green shoots to ripe.
		var days := Game.crop_days(d.crop)
		var ripe: bool = d.age >= days
		var g := 1.0 if ripe else lerpf(0.25, 0.85, float(d.age) / maxf(1.0, days))
		model = CropFields.tile_patch(d.crop, g, ripe, hash(t), Settings.high_graphics())
		model.position.y = 0.03
	elif GardenPlants.has(d.crop) and (d.age < Game.crop_days(d.crop) or d.crop in ["tomato", "potato"]):
		# build-8j: garden crops look like themselves while they grow (GardenPlants).
		model = GardenPlants.plant(d.crop, GardenPlants.stage_for(int(d.age), Game.crop_days(d.crop)), hash(t))
		model.position.y = 0.03
		var info_g: Dictionary = Game.CROPS[d.crop]
		if info_g.has("fruit") and d.age >= Game.crop_days(d.crop):
			_add_fruit(model, info_g.fruit, hash(t))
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
	if d.crop == "withered":
		# build-8f: plainly dead: grey-brown, squashed flat and flopped over, no swaying.
		model.scale *= Vector3(1.15, 0.45, 1.15)
		model.rotation.x = 0.45 if hash(t) % 2 == 0 else -0.45
		_tint(model, Color("6e6356"))
		root.add_child(model)
		d["model"] = model
		return
	var dry := int(d.get("dry", 0))
	if dry > 0 and d.crop != "withered" and d.age > 0:
		# Wilting: droops, and goes straw-coloured on its last day.
		model.scale *= Vector3(1.0, 0.8, 1.0)
		if dry >= DRY_DAYS - 1:
			_tint(model, Color("c9ad6a"))
	root.add_child(model)
	model.add_to_group("sway_crop")
	d["model"] = model
	# build-8f: no bar per plant any more; each field gets one calm bubble (see _rebuild_bubbles).


static var _bars := {}
var _bars_shown := true


## The crop-label setting changed: redraw the field bubbles.
func _on_settings() -> void:
	if Settings.crop_bars == _bars_shown:
		return
	_bars_shown = Settings.crop_bars
	_bubbles_dirty = true


# ---------- field bubbles (build-8f, Marlon's option C) ----------
## One bubble per field, shown only while the farmer is near it: the crop's icon and
## "2/4" (days grown / days to ripe), orange when it needs water today, a green bobbing
## "Ready" when something is ripe, red "Dead" when only dead plants are left. Walk right up
## and the full text shows (WorldBubble).
const BUBBLE_NEAR := 2.6 # metres from the field's edge
var _bubbles_dirty := true
var _bubbles: Node3D
var _bubble_check := 0.0
var field_bubbles := {} # field index (-1 = greenhouse) -> WorldBubble, for tests


func _process(delta: float) -> void:
	if _bubbles_dirty:
		_bubbles_dirty = false
		_rebuild_bubbles()
	_bubble_check -= delta
	if _bubble_check > 0.0 or crop_bubbles.is_empty():
		return
	_bubble_check = 0.2
	var sc := get_tree().current_scene
	var p: Node3D = sc.get("player") if sc and "player" in sc else null
	for key in crop_bubbles:
		var b: WorldBubble = crop_bubbles[key]
		b.visible = p != null and is_instance_valid(p) and _dist_to_field(int(b.get_meta("field")), p.global_position) < BUBBLE_NEAR


func _dist_to_field(k: int, at: Vector3) -> float:
	var g := _region(k)
	var o: Vector3 = g[0]
	var dx := maxf(maxf(o.x - at.x, 0.0), at.x - (o.x + g[1] * TILE))
	var dz := maxf(maxf(o.z - at.z, 0.0), at.z - (o.z + g[2] * TILE))
	return Vector2(dx, dz).length()


## What field k looks like: {"ripe", "grow", "thirsty", "dead", "crop", "age", "days", "ripe_crop"}.
func field_summary(k: int) -> Dictionary:
	var out := {"ripe": 0, "grow": 0, "thirsty": 0, "dead": 0, "crop": "", "age": 0, "days": 0, "ripe_crop": ""}
	var per := crop_summary(k)
	var best_g := 0
	var best_r := 0
	for c in per:
		var e: Dictionary = per[c]
		if c == "withered":
			out.dead += int(e.dead)
			continue
		out.ripe += int(e.ripe)
		out.grow += int(e.grow)
		out.thirsty += int(e.thirsty)
		if int(e.grow) > best_g:
			best_g = int(e.grow)
			out.crop = c
			out.age = int(e.age)
			out.days = int(e.days)
		if int(e.ripe) > best_r:
			best_r = int(e.ripe)
			out.ripe_crop = c
	return out


## build-8p: crops still in the ground outside a greenhouse that can't grow in season s
## (they'll wither the morning it starts): crop -> count.
func at_risk(s: String) -> Dictionary:
	var out := {}
	for t in tiles:
		var d: Dictionary = tiles[t]
		if d.crop != "" and d.crop != "withered" and not Game.in_season(d.crop, s) and not in_greenhouse(t):
			out[d.crop] = int(out.get(d.crop, 0)) + 1
	return out


## build-8p: "turnips, carrots and potatoes" for a crop -> count dictionary.
static func crop_list_text(per: Dictionary) -> String:
	var names := PackedStringArray()
	for c in per:
		var it: String = Game.CROPS.get(c, {}).get("item", c)
		var t := Game.count_text(it, 2).trim_prefix("2 ")
		if " of " in t: # "bundles of wheat" -> "wheat", "ears of corn" -> "corn"
			t = t.split(" of ")[1]
		names.append(t)
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]


## build-8i: field k crop by crop: crop -> {"ripe", "grow", "thirsty", "dead", "age", "days",
## "center"} ("withered" holds the dead plants). center = the middle of that crop's tiles.
func crop_summary(k: int) -> Dictionary:
	var per := {}
	for t in tiles:
		if field_of(t) != k:
			continue
		var d: Dictionary = tiles[t]
		if d.crop == "":
			continue
		var c: String = d.crop
		if not per.has(c):
			per[c] = {"ripe": 0, "grow": 0, "thirsty": 0, "dead": 0, "age": 0, "days": Game.crop_days(c) if c != "withered" else 0,
				"center": Vector3.ZERO, "ripe_at": Vector3.ZERO, "n": 0, "why": {}}
		var e: Dictionary = per[c]
		e.center += tile_center(t)
		e.n += 1
		if c == "withered":
			e.dead += 1
			var w := "%s:%s" % [d.get("why", ""), d.get("was", "")]
			e.why[w] = int(e.why.get(w, 0)) + 1
		elif is_ripe(t):
			e.ripe += 1
			e.ripe_at += tile_center(t)
		else:
			e.grow += 1
			e.age = maxi(int(e.age), int(d.age))
			if not d.watered:
				e.thirsty += 1
	for c in per:
		per[c].center /= float(per[c].n)
		# build-8z: part of the crop is ripe: the bubble stands over that part, not the middle.
		if int(per[c].ripe) > 0:
			per[c].center = per[c].ripe_at / float(per[c].ripe)
	return per


## build-8i: every bubble, "field:crop" -> WorldBubble (field_bubbles keeps one per field for tests).
var crop_bubbles := {}


func _rebuild_bubbles() -> void:
	if _bubbles == null:
		_bubbles = Node3D.new()
		_bubbles.name = "FieldBubbles"
		add_child(_bubbles)
	for c in _bubbles.get_children():
		c.queue_free()
	field_bubbles.clear()
	crop_bubbles.clear()
	if not Settings.crop_bars:
		return
	var ks: Array = range(field_count())
	if gh_cols > 0:
		ks.append(-1)
	for k in ks:
		var per := crop_summary(k)
		if per.is_empty():
			continue
		var g := _region(k)
		var lift := 0.75 if kind_at(Vector2i(g[3], 0)) == "big" else 0.6
		# One bubble per crop (Marlon, Dec 17), each over its own crop; ripe ones first.
		var order: Array = per.keys()
		order.sort_custom(func(a, b): return (int(per[a].ripe) > 0 and int(per[b].ripe) == 0) or (int(per[a].ripe) > 0) == (int(per[b].ripe) > 0) and str(a) < str(b))
		for c in order:
			var e: Dictionary = per[c]
			var icon := ""
			var short := ""
			var tone := "plain"
			var lines := PackedStringArray()
			if c == "withered":
				icon = "shovel"
				short = "Dead"
				tone = "alert"
				lines.append("%d dead: dig up with the shovel or hoe" % e.dead)
				# build-8p: say why (out of season / no water), most common reason first.
				var season_lost := {}
				var dried := 0
				for w in e.why:
					var parts: PackedStringArray = str(w).split(":")
					if parts[0] == "season" and parts[1] != "":
						season_lost[parts[1]] = int(season_lost.get(parts[1], 0)) + int(e.why[w])
					elif parts[0] == "dry":
						dried += int(e.why[w])
				if not season_lost.is_empty():
					lines.append("Out of season: %s can't grow in %s" % [crop_list_text(season_lost), Game.season()])
				if dried > 0:
					lines.append("%d dried out (%d days without water)" % [dried, DRY_DAYS])
			else:
				icon = Game.CROPS[c].item
				var nm := Game.item_name(icon)
				if e.ripe > 0:
					short = "Ready" if e.grow == 0 else "%d ready" % e.ripe
					tone = "ready"
					lines.append("%d %s ready to harvest" % [e.ripe, nm.to_lower()])
				if e.grow > 0:
					lines.append(("%s: day %d of %d" % [nm, e.age, e.days]) if e.ripe == 0 else "%d more still growing (day %d of %d)" % [e.grow, e.age, e.days])
					if e.thirsty > 0:
						lines.append("%d need%s water today" % [e.thirsty, "s" if e.thirsty == 1 else ""])
					if short == "":
						short = "%d/%d" % [e.age, e.days]
						tone = "warn" if e.thirsty > 0 else "plain"
			var b := WorldBubble.make(icon, short, tone, "\n".join(lines), tone == "ready")
			b.position = Vector3(e.center.x, g[0].y + lift, e.center.z)
			b.visible = false
			b.set_meta("field", k)
			_bubbles.add_child(b)
			crop_bubbles["%d:%s" % [k, c]] = b
			if not field_bubbles.has(k):
				field_bubbles[k] = b
		_bubble_check = 0.0
	_spread_bubbles()


## Bubbles over neighbouring crops can touch: nudge them apart sideways.
func _spread_bubbles() -> void:
	var bs: Array = crop_bubbles.values()
	for pass_i in 4:
		for i in bs.size():
			for j in range(i + 1, bs.size()):
				var a: WorldBubble = bs[i]
				var b: WorldBubble = bs[j]
				var need := (a.width() + b.width()) * 0.5 + 0.06
				var dx := b.position.x - a.position.x
				var dz := b.position.z - a.position.z
				# The camera looks along -x/-z diagonally: screen-sideways is (1, 0, -1).
				var side := (dx - dz) * 0.7071
				var depth := (dx + dz) * 0.7071
				if absf(depth) < 0.5 and absf(side) < need:
					var push := (need - absf(side)) * 0.5 * (1.0 if side >= 0.0 else -1.0)
					var v := Vector3(0.7071, 0, -0.7071) * push
					b.position += v
					a.position -= v


static func _bar_texture(step: int, state: String) -> Texture2D:
	var key := "%d%s" % [step, state]
	if _bars.has(key):
		return _bars[key]
	var w := 44
	var h := 10
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("5a3a22"))
	img.fill_rect(Rect2i(2, 2, w - 4, h - 4), Color("fff7e8"))
	var fill: Color = {"ok": Color("5fae3d"), "thirsty": Color("f0a529"), "dry": Color("d9503f")}[state]
	var fw := int(round((w - 4) * step / 10.0))
	if fw > 0:
		img.fill_rect(Rect2i(2, 2, fw, h - 4), fill)
	var tex := ImageTexture.create_from_image(img)
	_bars[key] = tex
	return tex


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
	if model is MultiMeshInstance3D: # a field-crop patch (build-8a)
		(model as MultiMeshInstance3D).material_override = _tint_mats[c]
	if model is MeshInstance3D: # a garden plant drawn in code (build-8j)
		(model as MeshInstance3D).material_override = _tint_mats[c]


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
	m.remove_from_group("sway_crop")
	Vfx.sparkle(self, m.global_position + Vector3(0, 0.3, 0), Color("fff3b0"), 10)
	Vfx.leaves(self, m.global_position + Vector3(0, 0.15, 0))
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
			out["%d,%d" % [t.x, t.y]] = {"watered": d.watered, "crop": d.crop, "age": d.age, "tilled": d.tilled, "spr": d.get("spr", 0), "dry": d.get("dry", 0)}
			if d.get("fert", false):
				out["%d,%d" % [t.x, t.y]]["fert"] = true
			if d.crop == "withered" and d.get("why", "") != "":
				out["%d,%d" % [t.x, t.y]]["why"] = d.why
				out["%d,%d" % [t.x, t.y]]["was"] = d.get("was", "")
	return out


## build-9c: sprinklers a save had in big fields, now back in your bag: item -> n.
var sent_back := {}


func from_dict(data: Dictionary) -> void:
	sent_back = {}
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
		if d.spr > 0 and kind_at(t) == "big":
			var sid := "sprinkler_q" if d.spr == 2 else "sprinkler"
			sent_back[sid] = int(sent_back.get(sid, 0)) + 1
			Game.add_item(sid)
			d.spr = 0
		d.watered = bool(src.get("watered", false))
		d.crop = str(src.get("crop", ""))
		d.age = int(src.get("age", 0))
		d["dry"] = int(src.get("dry", 0))
		d["why"] = str(src.get("why", ""))
		d["was"] = str(src.get("was", ""))
		if bool(src.get("fert", false)):
			d["fert"] = true
		else:
			d.erase("fert")
		if d.crop != "" and not Game.CROPS.has(d.crop):
			d.crop = ""
	for t in tiles:
		_refresh(t)
