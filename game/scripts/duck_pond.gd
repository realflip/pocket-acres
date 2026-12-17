class_name DuckPond
extends Node3D
## build-8d: the duck pond you can place from Build mode → Decor (a 2 × 2 piece bought with coins,
## like the machines). A muddy bank and a ring of stones round still water, reeds and cattails at
## the back, lily pads, and two wild ducks paddling slow circles. In winter it freezes over and
## the ducks are away.

const R_WATER := 0.74
const DUCK_R := 0.38
const DUCK_SPEED := 0.22 # radians per second round the pond

var _water: MeshInstance3D
var _water_mat: StandardMaterial3D
var _ducks: Array[Node3D] = []
var _pads: Array[Node3D] = []
var _t := 0.0
var _frozen := false


func _init() -> void:
	name = "DuckPond"
	var rng := RandomNumberGenerator.new()
	rng.seed = 8128
	# Bank: a slightly darker, muddy ring of ground under the stones.
	_disc(0.93, 0.012, 0.008, FarmPieces.mat("7f8a43", 0.95))
	_disc(0.84, 0.014, 0.016, FarmPieces.mat("8a6a44", 0.95))
	# Water.
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color("5fa9c6")
	_water_mat.roughness = 0.06
	_water_mat.metallic_specular = 0.8
	_water = _disc(R_WATER, 0.02, 0.03, _water_mat)
	_water.name = "Water"
	# A darker middle so it reads as deeper.
	_disc(R_WATER * 0.55, 0.004, 0.041, FarmPieces.mat("4b8fae", 0.08)).name = "Deep"
	# Stones round the rim.
	var stone := FarmPieces.mat("a39b90", 0.95)
	var stone2 := FarmPieces.mat("8f877c", 0.95)
	var n := 18
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.08, 0.08)
		var r := R_WATER + 0.06
		var s := FarmPieces._ball(self, rng.randf_range(0.07, 0.1), Vector3(cos(a) * r, 0.04, sin(a) * r), stone if i % 3 else stone2)
		s.scale = Vector3(1.3, 0.55, 1.0)
		s.rotation.y = -a
	# Reeds and cattails at the back (north-west) of the pond.
	var reed := FarmPieces.mat("5a8f2e", 0.9)
	var cat := FarmPieces.mat("7a4e2e", 0.9)
	for k in 9:
		var a := deg_to_rad(205.0 + k * 9.0 + rng.randf_range(-4, 4))
		var r := R_WATER - 0.05 + rng.randf_range(-0.05, 0.06)
		var h := rng.randf_range(0.35, 0.6)
		var base := Vector3(cos(a) * r, 0.03, sin(a) * r)
		var stem := FarmPieces._cyl(self, 0.012, 0.016, h, base + Vector3(0, h * 0.5, 0), reed)
		stem.rotation.z = rng.randf_range(-0.12, 0.12)
		stem.add_to_group("sway")
		if k % 2 == 0:
			FarmPieces._cyl(self, 0.03, 0.03, 0.1, base + Vector3(0, h + 0.02, 0), cat)
	# Lily pads (one with a flower).
	var pad := FarmPieces.mat("5fae3d", 0.7)
	for p in [Vector3(0.3, 0, 0.32), Vector3(-0.38, 0, 0.18), Vector3(0.45, 0, -0.15), Vector3(0.05, 0, 0.5)]:
		var m := _disc(rng.randf_range(0.07, 0.1), 0.006, 0.045, pad)
		m.position = Vector3(p.x, 0.045, p.z)
		_pads.append(m)
	FarmPieces._ball(self, 0.035, Vector3(0.3, 0.06, 0.32), FarmPieces.mat("f6c2d4", 0.6))
	# Two wild ducks.
	for k in 2:
		var d := _duck(k == 1)
		add_child(d)
		_ducks.append(d)
	FarmPieces._body(self, Vector3(1.8, 0.4, 1.8), Vector3(0, 0.2, 0))


func _ready() -> void:
	if not Game.day_started.is_connected(_on_day):
		Game.day_started.connect(_on_day)
	_on_day(0)


func _on_day(_d) -> void:
	_frozen = Game.season() == "winter"
	_water_mat.albedo_color = Color("cfe3ec") if _frozen else Color("5fa9c6")
	_water_mat.roughness = 0.3 if _frozen else 0.06
	var deep := get_node_or_null("Deep") as MeshInstance3D
	if deep:
		deep.visible = not _frozen
	for d in _ducks:
		d.visible = not _frozen
	for p in _pads:
		p.visible = not _frozen


## How many ducks are out on the water (for tests).
func ducks_out() -> int:
	var c := 0
	for d in _ducks:
		c += 1 if d.visible else 0
	return c


func is_frozen() -> bool:
	return _frozen


func _process(delta: float) -> void:
	if _frozen:
		return
	_t += delta
	for k in _ducks.size():
		var d := _ducks[k]
		# The second duck trails the first a little way behind, on a slightly smaller loop.
		var a := _t * DUCK_SPEED + k * 0.9
		var r := DUCK_R - k * 0.08 + sin(_t * 0.4 + k) * 0.04
		d.position = Vector3(cos(a) * r, 0.035 + sin(_t * 2.2 + k * 1.7) * 0.008, sin(a) * r)
		d.rotation.y = -a # facing along the loop
		d.rotation.z = sin(_t * 1.8 + k) * 0.05


func _disc(r: float, h: float, y: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 28
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position.y = y
	add_child(mi)
	return mi


## A small wild duck (a mallard drake with a green head, or a brown hen) sitting on the water.
func _duck(hen: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Duck"
	var body := FarmPieces.mat("8a6a4a" if hen else "b8b0a2", 0.8)
	var head := FarmPieces.mat("7a5a3e" if hen else "2f6b3a", 0.6)
	var bill := FarmPieces.mat("d9a441", 0.6)
	var parts := [
		[0.1, Vector3(0.85, 0.6, 1.4), Vector3(0, 0.03, 0), body],
		[0.055, Vector3.ONE, Vector3(0, 0.12, 0.1), head],
		[0.03, Vector3(1.1, 0.45, 1.5), Vector3(0, 0.11, 0.16), bill],
		[0.045, Vector3(0.7, 0.6, 1.0), Vector3(0, 0.07, -0.14), body],
	]
	if not hen:
		parts.append([0.03, Vector3(1.6, 0.4, 1.0), Vector3(0, 0.07, 0.08), FarmPieces.mat("f4efe6", 0.8)]) # white collar
	for p in parts:
		var b := FarmPieces._ball(root, p[0], p[2], p[3])
		b.scale = p[1]
	for sx in [-0.028, 0.028]:
		FarmPieces._ball(root, 0.009, Vector3(sx, 0.135, 0.145), FarmPieces.mat("222222"))
	# The head points along +Z, which _process lines up with the way round the loop.
	return root
