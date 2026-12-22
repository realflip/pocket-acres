extends Node3D
## The farm truck: parked at the east end of the path. Shows crates for its cargo
## and drives off the island (and back) for market trips.

const MODEL := "res://assets/vehicles/truck.glb" # the old boxy pickup, only if art/truck.glb is missing
const BODY_HEX := "86aecb" # our pickup's original paint (TruckBody in tools/make_art.py)
## Blender (6.7, 1.6, 0.04) -> Godot (x, z, -y)
const PARK_POS := Vector3(6.7, 0.04, -1.6)
const AWAY_POS := Vector3(12.5, 0.04, -1.6)
## Where the farmer stands to use the truck (behind the tailgate, on the path).
const STAND_POS := Vector3(5.3, 0.0, -1.6)
const USE_RANGE := 0.9
const CLICK_HALF := Vector2(1.15, 0.6)

const CRATE_SLOTS := 18
const PRODUCE_COLORS := {
	"turnip": Color("c99bd6"), "carrot": Color("f28b2c"), "wheat": Color("f4c34f"),
	"pumpkin": Color("e8742c"), "potato": Color("c99a5b"), "corn": Color("f6cf3c"),
	"tomato": Color("e8483a"), "melon": Color("7cc35a"),
	"rice": Color("efe6c8"), "barley": Color("e2c06a"), "oats": Color("e6d9a8"), "soybeans": Color("c9b26a"),
	"sunflower": Color("f5c628"), "canola": Color("2e2a24"),
}

## Where it parks / where you stand to use it / its drive off the land. Set by set_layout()
## on blank-canvas farms; the defaults are the hand-built farm's.
var park_pos := PARK_POS
var stand_pos := STAND_POS
var drive_path: Array[Vector3] = [PARK_POS, AWAY_POS]
var _crates: Node3D
var _trailer_crates: Node3D # build-8z: what's in the trailer
var _crate_mesh: BoxMesh
var _crate_mat: StandardMaterial3D
var _top_mesh: SphereMesh
var _top_mats := {}
var _extras: Node3D
var _level := "" # truck kind + upgrade level the model was built for
var _model: Node3D


func _ready() -> void:
	position = park_pos
	_model = FarmPieces.art_model("truck")
	if _model == null:
		_model = ModelUtil.load_model(MODEL)
	_model.name = "Pickup"
	add_child(_model)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.1, 1.0, 0.9)
	shape.shape = bs
	shape.position = Vector3(0.05, 0.5, 0)
	body.add_child(shape)
	add_child(body)

	_crates = Node3D.new()
	add_child(_crates)
	_trailer_crates = Node3D.new()
	_trailer_crates.name = "TrailerCrates"
	add_child(_trailer_crates)
	_crate_mesh = BoxMesh.new()
	_crate_mesh.size = Vector3(0.24, 0.17, 0.22)
	_crate_mat = StandardMaterial3D.new()
	_crate_mat.albedo_color = Color("c99560")
	_crate_mat.roughness = 0.85
	_top_mesh = SphereMesh.new()
	_top_mesh.radius = 0.08
	_top_mesh.height = 0.09
	Game.cargo_changed.connect(_refresh_crates)
	Game.farm_name_changed.connect(_paint_name)
	_refresh_crates()
	_refresh_upgrades()


## How far behind the truck you stand to load it (further with a trailer).
func stand_back() -> float:
	return 2.75 if Game.has_trailer() else ({"van": 1.55, "roadster": 1.3}.get(Game.truck_kind, 1.35))


## Bigger bed: plank sides on the truck bed. Trailer: a little trailer hitched on behind.
func _refresh_upgrades() -> void:
	var lvl := Game.truck_level()
	var key := "%s%d/%d/%s" % [Game.truck_kind, lvl, Game.truck_paint, str(Game.truck_style)]
	if key == _level:
		return
	_level = key
	_apply_paint()
	if _extras:
		_extras.queue_free()
	_extras = Node3D.new()
	_extras.name = "Upgrades"
	add_child(_extras)
	var plank := FarmPieces.mat("b27a48")
	var dark := FarmPieces.mat("8a5a36")
	_model.visible = Game.truck_kind == "pickup"
	_crates.visible = Game.truck_kind == "pickup"
	if Game.truck_kind == "van":
		_build_van(_extras)
	elif Game.truck_kind == "roadster":
		_build_roadster(_extras)
	elif lvl >= 1:
		for sz in [-0.43, 0.43]:
			FarmPieces._box(_extras, Vector3(1.04, 0.24, 0.04), Vector3(-0.5, 0.86, sz), plank)
			for x in [-0.98, -0.5, -0.02]:
				FarmPieces._box(_extras, Vector3(0.05, 0.3, 0.06), Vector3(x, 0.84, sz), dark)
		FarmPieces._box(_extras, Vector3(0.04, 0.24, 0.9), Vector3(-1.0, 0.86, 0), plank)
	if lvl >= 2 and Game.has_trailer():
		var t := Node3D.new()
		t.position = Vector3(-1.95, 0, 0)
		_extras.add_child(t)
		FarmPieces._box(t, Vector3(0.6, 0.05, 0.05), Vector3(0.62, 0.32, 0), FarmPieces.mat("4a4a4f", 0.5))
		FarmPieces._box(t, Vector3(1.05, 0.08, 0.82), Vector3(0, 0.42, 0), dark)
		for sz in [-0.41, 0.41]:
			FarmPieces._box(t, Vector3(1.05, 0.26, 0.04), Vector3(0, 0.58, sz), plank)
		for sx in [-0.52, 0.52]:
			FarmPieces._box(t, Vector3(0.04, 0.26, 0.82), Vector3(sx, 0.58, 0), plank)
		for sz in [-0.47, 0.47]:
			var w := FarmPieces._cyl(t, 0.17, 0.17, 0.1, Vector3(0, 0.17, sz), FarmPieces.mat("3a3330", 0.8))
			w.rotation.x = PI / 2.0
			var hub := FarmPieces._cyl(t, 0.07, 0.07, 0.11, Vector3(0, 0.17, sz), FarmPieces.mat("d8d2c6", 0.5))
			hub.rotation.x = PI / 2.0
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.1, 0.8, 0.95)
		cs.shape = bs
		cs.position = Vector3(0, 0.4, 0)
		body.add_child(cs)
		t.add_child(body)
	_paint_name()
	if Game.truck_kind == "pickup":
		_add_styles(_extras)
	# Where you stand moves back with a trailer.
	var fwd := Vector3(cos(rotation.y), 0, -sin(rotation.y))
	stand_pos = park_pos - fwd * stand_back()
	stand_pos.y = 0.0


## build-8k+: the farm's name on both doors (pickup, van and roadster), like a company truck.
var _names: Node3D


func _paint_name() -> void:
	if _names:
		_names.get_parent().remove_child(_names)
		_names.queue_free()
	_names = Node3D.new()
	_names.name = "DoorNames"
	(_extras if _extras else self).add_child(_names)
	# Door centre (x, y) and the body's half width, per truck kind.
	# (build-8o: on the pickup's cab door, from tools/make_art.py: cab centre x 0.23, sides at ±0.34)
	var at: Vector3 = {"van": Vector3(0.68, 0.72, 0.44), "roadster": Vector3(0.05, 0.48, 0.42)}.get(Game.truck_kind, Vector3(0.22, 0.68, 0.347))
	for side in [1.0, -1.0]:
		var lb: Label3D = UiKit.name_labels(Game.farm_title(), 0.42, 0.1, 0.0016)[0]
		lb.modulate = Color("fff7e8")
		lb.outline_size = 8
		lb.outline_modulate = Color("5a3a22")
		lb.position = Vector3(at.x, at.y, at.z * side)
		lb.rotation.y = 0.0 if side > 0.0 else PI
		lb.name = "FarmName" if side > 0.0 else "FarmNameBack"
		_names.add_child(lb)


## build-8o: the pickup's styles (Game.truck_style), placed from the pickup's shape in
## tools/make_art.py (Blender x, y, z -> here x, z, -y): wheels at x 0.7 / -0.58, z ±0.4, radius
## 0.21 (outer face ±0.475); bed sides' outer face ±0.435; cab roof top ~1.07; front bumper x 1.13.
func _add_styles(root: Node3D) -> void:
	var st := Node3D.new()
	st.name = "Styles"
	root.add_child(st)
	var cream := FarmPieces.mat("f4efe6", 0.6)
	var red := FarmPieces.mat("c8423a", 0.5)
	var chrome := FarmPieces.mat("d9dcdf", 0.25)
	match str(Game.truck_style.get("decal", "")):
		"stripe":
			for s in [1.0, -1.0]:
				FarmPieces._box(st, Vector3(1.0, 0.06, 0.012), Vector3(-0.5, 0.6, 0.452 * s), cream)
				FarmPieces._box(st, Vector3(0.4, 0.06, 0.012), Vector3(0.23, 0.56, 0.356 * s), cream)
		"pinstripe":
			for s in [1.0, -1.0]:
				for y in [0.58, 0.68]:
					FarmPieces._box(st, Vector3(1.0, 0.014, 0.012), Vector3(-0.5, y, 0.452 * s), red)
		"badge":
			for s in [1.0, -1.0]:
				var d: MeshInstance3D = FarmPieces._cyl(st, 0.085, 0.085, 0.008, Vector3(-0.5, 0.64, 0.44 * s), red)
				d.rotation.x = PI / 2.0
				var d2: MeshInstance3D = FarmPieces._cyl(st, 0.07, 0.07, 0.009, Vector3(-0.5, 0.64, 0.441 * s), cream)
				d2.rotation.x = PI / 2.0
				var lb := Label3D.new()
				lb.text = Game.farm_title().left(1).to_upper()
				lb.font = UiKit.font(true)
				lb.font_size = 64
				lb.pixel_size = 0.0018
				lb.outline_size = 0
				lb.modulate = Color("c8423a")
				lb.position = Vector3(-0.5, 0.64, 0.447 * s)
				lb.rotation.y = 0.0 if s > 0.0 else PI
				st.add_child(lb)
	var wheels := str(Game.truck_style.get("wheels", ""))
	if wheels != "":
		for x in [0.7, -0.58]:
			for s in [1.0, -1.0]:
				var face: float = 0.478 * s
				var discs: Array = []
				match wheels:
					"whitewall": discs = [[0.17, cream], [0.12, FarmPieces.mat("2b2b2e", 0.9)], [0.09, FarmPieces.mat("e8dcc8", 0.6)]]
					"chrome": discs = [[0.15, chrome], [0.06, FarmPieces.mat("9aa0a6", 0.3)]]
					"spokes": discs = [[0.15, FarmPieces.mat("8a5a36", 0.8)], [0.05, cream]]
				var k := 0
				for dd in discs:
					var c: MeshInstance3D = FarmPieces._cyl(st, dd[0], dd[0], 0.008, Vector3(x, 0.21, face + 0.003 * k * s), dd[1])
					c.rotation.x = PI / 2.0
					k += 1
				if wheels == "spokes":
					for a in 6:
						var sp: MeshInstance3D = FarmPieces._box(st, Vector3(0.022, 0.26, 0.006), Vector3(x, 0.21, face + 0.004 * s), cream)
						sp.rotation.z = a * PI / 6.0
	if bool(Game.truck_style.get("rack", false)):
		var dark := FarmPieces.mat("3a3330", 0.6)
		for s in [1.0, -1.0]:
			FarmPieces._box(st, Vector3(0.5, 0.03, 0.03), Vector3(0.21, 1.12, 0.3 * s), dark)
			for x in [0.0, 0.42]:
				FarmPieces._box(st, Vector3(0.03, 0.06, 0.03), Vector3(x, 1.09, 0.3 * s), dark)
		for x in [0.04, 0.21, 0.38]:
			FarmPieces._box(st, Vector3(0.03, 0.03, 0.62), Vector3(x, 1.12, 0), dark)
		FarmPieces.crate(st, Vector3(0.21, 1.14, 0.08), 0.2, 0.2)
	if bool(Game.truck_style.get("bumper", false)):
		for s in [1.0, -1.0]:
			FarmPieces._box(st, Vector3(0.04, 0.34, 0.04), Vector3(1.2, 0.42, 0.24 * s), chrome)
			var fog: MeshInstance3D = FarmPieces._ball(st, 0.045, Vector3(1.19, 0.3, 0.3 * s), FarmPieces.mat("ffe9a0", 0.3))
			fog.scale = Vector3(0.6, 1, 1)
		FarmPieces._box(st, Vector3(0.04, 0.04, 0.52), Vector3(1.2, 0.6, 0), chrome)
		FarmPieces._box(st, Vector3(0.04, 0.04, 0.52), Vector3(1.2, 0.44, 0), chrome)


## The body colour you picked (Game.truck_paint), or `orig` if it's the original.
func _paint_color(orig: String) -> String:
	var hx: String = Game.VEHICLE_PAINTS[clampi(Game.truck_paint, 0, Game.VEHICLE_PAINTS.size() - 1)][1]
	return orig if hx == "" else hx


## Pickup: recolour its body panels (TruckBody on our model, M_TruckBlue on the old one).
func _apply_paint() -> void:
	if _model == null:
		return
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for si in m3.mesh.get_surface_count():
			var base: Material = m3.mesh.surface_get_material(si)
			if base == null:
				continue
			if base.resource_name.begins_with("TruckBody"):
				m3.set_surface_override_material(si, FarmPieces.mat(_paint_color(BODY_HEX), 0.5))
				continue
			if base.resource_name != "M_TruckBlue":
				continue
			var matte := ModelUtil._matte(base as BaseMaterial3D, {})
			if Game.truck_paint == 0:
				m3.set_surface_override_material(si, matte)
			else:
				var m := matte.duplicate() as BaseMaterial3D
				m.albedo_color = Color(_paint_color(""))
				m3.set_surface_override_material(si, m)


## The box van: a rounded cab up front and a tall cream cargo box with a green stripe.
func _build_van(root: Node3D) -> void:
	var body_m := FarmPieces.mat("f3ead8", 0.6)
	var cab_m := FarmPieces.mat(_paint_color("6aa56a"), 0.55)
	var stripe := FarmPieces.mat("3f8f2e", 0.6)
	var dark := FarmPieces.mat("3a3330", 0.8)
	var glass := FarmPieces.mat("9fd3e8", 0.15)
	FarmPieces._box(root, Vector3(2.2, 0.16, 0.86), Vector3(0.0, 0.3, 0), dark) # chassis
	FarmPieces._box(root, Vector3(1.45, 1.05, 0.9), Vector3(-0.38, 0.9, 0), body_m) # cargo box
	FarmPieces._box(root, Vector3(1.47, 0.1, 0.92), Vector3(-0.38, 0.86, 0), stripe)
	FarmPieces._box(root, Vector3(1.47, 0.05, 0.92), Vector3(-0.38, 1.44, 0), cab_m)
	FarmPieces._box(root, Vector3(0.7, 0.72, 0.86), Vector3(0.7, 0.74, 0), cab_m) # cab
	FarmPieces._box(root, Vector3(0.36, 0.3, 0.84), Vector3(0.96, 0.5, 0), cab_m) # bonnet
	FarmPieces._box(root, Vector3(0.05, 0.3, 0.72), Vector3(1.06, 0.92, 0), glass) # windscreen
	for sz in [-1, 1]:
		FarmPieces._box(root, Vector3(0.4, 0.26, 0.04), Vector3(0.72, 0.92, sz * 0.44), glass)
		FarmPieces._ball(root, 0.05, Vector3(1.14, 0.52, sz * 0.3), FarmPieces.mat("fff3c4", 0.2))
	FarmPieces._box(root, Vector3(0.06, 0.08, 0.86), Vector3(1.15, 0.34, 0), FarmPieces.mat("d8d2c6", 0.4)) # bumper
	# Rear doors.
	FarmPieces._box(root, Vector3(0.03, 0.95, 0.04), Vector3(-1.11, 0.9, 0), FarmPieces.mat("c9bfa9"))
	for sz in [-0.12, 0.12]:
		FarmPieces._box(root, Vector3(0.04, 0.05, 0.08), Vector3(-1.12, 0.85, sz), FarmPieces.mat("8a8a8a", 0.4))
	for x in [0.72, -0.68]:
		for sz in [-0.43, 0.43]:
			var w := FarmPieces._cyl(root, 0.2, 0.2, 0.12, Vector3(x, 0.2, sz), dark)
			w.rotation.x = PI / 2.0
			var hub := FarmPieces._cyl(root, 0.08, 0.08, 0.13, Vector3(x, 0.2, sz), FarmPieces.mat("d8d2c6", 0.5))
			hub.rotation.x = PI / 2.0


## The vintage roadster: a cream two-seater with rounded wings, chrome, red seats and a
## little luggage rack with a crate strapped on.
func _build_roadster(root: Node3D) -> void:
	var body_m := FarmPieces.mat("efe3c4", 0.35)
	var wing := FarmPieces.mat(_paint_color("7a2e2a"), 0.4)
	var chrome := FarmPieces.mat("d8d8d8", 0.15)
	var dark := FarmPieces.mat("2a2624", 0.8)
	var seat := FarmPieces.mat("b8473a", 0.7)
	FarmPieces._box(root, Vector3(1.9, 0.3, 0.66), Vector3(0.0, 0.42, 0), body_m)
	FarmPieces._box(root, Vector3(0.7, 0.22, 0.6), Vector3(0.6, 0.62, 0), body_m) # bonnet
	FarmPieces._box(root, Vector3(0.04, 0.26, 0.3), Vector3(0.97, 0.52, 0), chrome) # grille
	for sz in [-1, 1]:
		FarmPieces._box(root, Vector3(0.6, 0.12, 0.18), Vector3(0.62, 0.36, sz * 0.4), wing) # front wing
		FarmPieces._box(root, Vector3(0.55, 0.12, 0.18), Vector3(-0.6, 0.36, sz * 0.4), wing)
		FarmPieces._box(root, Vector3(0.6, 0.03, 0.12), Vector3(0.0, 0.28, sz * 0.4), wing) # running board
		FarmPieces._ball(root, 0.07, Vector3(0.95, 0.62, sz * 0.22), FarmPieces.mat("fff3c4", 0.2)) # headlamps
		for x in [0.62, -0.6]:
			var wh := FarmPieces._cyl(root, 0.19, 0.19, 0.1, Vector3(x, 0.19, sz * 0.36), dark)
			wh.rotation.x = PI / 2.0
			var hub := FarmPieces._cyl(root, 0.1, 0.1, 0.11, Vector3(x, 0.19, sz * 0.36), chrome)
			hub.rotation.x = PI / 2.0
	FarmPieces._box(root, Vector3(0.5, 0.1, 0.56), Vector3(-0.15, 0.6, 0), seat)
	FarmPieces._box(root, Vector3(0.1, 0.3, 0.56), Vector3(-0.42, 0.72, 0), seat)
	var screen := FarmPieces._box(root, Vector3(0.03, 0.22, 0.56), Vector3(0.24, 0.82, 0), FarmPieces.mat("9fd3e8", 0.1))
	screen.rotation.z = 0.25
	var sw := FarmPieces._cyl(root, 0.08, 0.08, 0.02, Vector3(0.12, 0.75, 0.13), dark)
	sw.rotation.z = 1.1
	FarmPieces._box(root, Vector3(0.36, 0.04, 0.5), Vector3(-0.85, 0.62, 0), chrome) # luggage rack
	FarmPieces.crate(root, Vector3(-0.85, 0.76, 0.0), 0.24, 0.1)


## True if a ground point (from a mouse click) is on the truck.
func hit(p: Vector3) -> bool:
	var d := (p - position).rotated(Vector3.UP, -rotation.y)
	var back := CLICK_HALF.x + (1.6 if Game.has_trailer() else 0.0)
	return d.x < CLICK_HALF.x and d.x > -back and absf(d.z) < CLICK_HALF.y


func near(p: Vector3) -> bool:
	for s in use_spots():
		if Vector2(p.x - s.x, p.z - s.z).length() < USE_RANGE:
			return true
	return false


## build-8i: where the farmer can stand to use the truck: behind the tailgate first, then
## beside the bed on either side, then in front. Spots the farmer can't stand on (a fence,
## a building) are left out when main sets spot_ok, so a truck parked along a fence still works.
var spot_ok: Callable = Callable()


func all_spots() -> Array[Vector3]:
	var fwd := Vector3(cos(rotation.y), 0, -sin(rotation.y))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var mid := park_pos - fwd * (0.8 if Game.has_trailer() else 0.3)
	mid.y = 0.0
	var front := park_pos + fwd * 1.75
	front.y = 0.0
	return [stand_pos, mid + side * 1.3, mid - side * 1.3, front]


func use_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in all_spots():
		if spot_ok.is_null() or spot_ok.call(s):
			out.append(s)
	if out.is_empty():
		out.append(stand_pos)
	return out


## The usable spot nearest to `from` (where to walk to use the truck).
func best_spot(from: Vector3) -> Vector3:
	var best := stand_pos
	var bd := INF
	for s in use_spots():
		var d := Vector2(from.x - s.x, from.z - s.z).length()
		if d < bd:
			bd = d
			best = s
	return best


## Blank-canvas farms: park at the truck stop, facing along the road toward the edge.
## path = world points from the stop to just off the land.
func set_layout(path: Array[Vector3], fallback_pos: Vector3, fallback_dir: Vector3) -> void:
	var fwd := fallback_dir
	if path.size() >= 2:
		park_pos = path[0]
		fwd = (path[1] - path[0]).normalized()
		drive_path = path
	else:
		park_pos = fallback_pos
		drive_path = [fallback_pos, fallback_pos + fallback_dir * 7.0]
	rotation.y = atan2(-fwd.z, fwd.x)
	position = park_pos
	stand_pos = park_pos - fwd * stand_back()
	stand_pos.y = 0.0
	visible = true


func _refresh_crates() -> void:
	if _level != "" and _level != "%s%d/%d" % [Game.truck_kind, Game.truck_level(), Game.truck_paint]:
		_refresh_upgrades()
	for c in _crates.get_children() + _trailer_crates.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var used := Game.cargo_used()
	if used <= 0:
		return
	# One crate per slice of capacity, coloured by what's inside (in cargo order).
	# build-8z: with a trailer the load goes on past the bed into the trailer (as many again).
	var slots := CRATE_SLOTS * (2 if Game.has_trailer() else 1)
	var n := clampi(ceili(float(used) / Game.truck_capacity * slots), 1, slots)
	var fill: Array[String] = []
	for id in Game.cargo:
		for i in Game.cargo[id]:
			fill.append(id)
	for i in n:
		var in_trailer := i >= CRATE_SLOTS
		var layer := (i % CRATE_SLOTS) / 9
		var k := i % 9
		var crate := MeshInstance3D.new()
		crate.mesh = _crate_mesh
		crate.material_override = _crate_mat
		# Bed centre in truck space is (-0.5, 0.545, 0); 3 x 3 grid per layer.
		crate.position = Vector3(-0.78 + (k % 3) * 0.27, 0.635 + layer * 0.18, -0.25 + (k / 3) * 0.25)
		if in_trailer: # its floor is lower, centred 1.95 behind the truck (see _refresh_upgrades)
			crate.position = Vector3(-2.24 + (k % 3) * 0.29, 0.55 + layer * 0.18, -0.25 + (k / 3) * 0.25)
		crate.rotation.y = randf_range(-0.08, 0.08)
		(_trailer_crates if in_trailer else _crates).add_child(crate)
		var id: String = fill[mini(fill.size() - 1, int(float(i) / n * fill.size()))]
		var top := MeshInstance3D.new()
		top.mesh = _top_mesh
		top.material_override = _top_mat(id)
		top.position = crate.position + Vector3(0, 0.09, 0)
		crate.get_parent().add_child(top)


func _top_mat(id: String) -> StandardMaterial3D:
	if not _top_mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = PRODUCE_COLORS.get(id, Color("d8c39a"))
		m.roughness = 0.6
		_top_mats[id] = m
	return _top_mats[id]


func drive_away(time: float) -> void:
	await _drive(drive_path, time)
	visible = false


func drive_back(time: float) -> void:
	var back := drive_path.duplicate()
	back.reverse()
	position = back[0]
	visible = true
	await _drive(back, time, true)


## Follow the points, turning to face each leg.
func _drive(pts: Array, time: float, reverse := false) -> void:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] - pts[i - 1]).length()
	if total <= 0.0:
		return
	var tw := create_tween()
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var dir := (b - a).normalized()
		var leg := (b - a).length() / total * time
		tw.tween_property(self, "rotation:y", atan2(-dir.z, dir.x), minf(0.25, leg * 0.5)).set_trans(Tween.TRANS_SINE)
		var t := tw.parallel().tween_property(self, "position", b, leg)
		if i == 1 and not reverse:
			t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif i == pts.size() - 1 and reverse:
			t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if reverse and pts.size() >= 2:
		# Turn around at the stop so it's ready to head out again.
		var out: Vector3 = (pts[pts.size() - 2] - pts[pts.size() - 1]).normalized()
		tw.tween_property(self, "rotation:y", atan2(-out.z, out.x), 0.35).set_trans(Tween.TRANS_SINE)
	await tw.finished
