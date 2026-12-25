extends Node3D
## The animal pen: wandering cows (Quaternius model) and chickens (built from spheres),
## the feed trough, and eggs waiting by the coop. Pure visuals + hit-testing;
## the state lives in Game.animals and Game.pen(pen_key) (hay, water, eggs). One of these per
## pen: it shows the animals that live there.

## Where things are. These are the starter farm's spots (Godot space, Blender x, -y; the
## gate is on the west fence); on a blank-canvas farm `configure()` sets them from the pen
## you've built.
var PEN := Rect2(1.65, 2.75, 5.45, 4.3)
## build-9a: the tiles of an odd-shaped pen (empty = the whole PEN box).
var CELLS := {}
var TROUGH_ROT := 0.0
var FEEDER_ROT := 0.0
var GATE_OUT := Vector3(0.75, 0.0, 4.6)
var GATE_IN := Vector3(2.05, 0.0, 4.6)
var TROUGH := Vector3(2.6, 0.0, 2.95)
var TROUGH_STAND := Vector3(2.6, 0.0, 3.55)
var COOP_EGGS := Vector3(5.45, 0.0, 3.45)
## Hay feeder along the west fence (long axis along Z).
var FEEDER := Vector3(2.02, 0.0, 6.2)
var FEEDER_STAND := Vector3(2.6, 0.0, 5.55)
var AVOID := [ # [centre, radius] spots animals shouldn't wander into
	[Vector3(6.4, 0, 3.3), 0.85], [Vector3(2.6, 0, 2.95), 0.7], [Vector3(4.6, 0, 3.1), 0.6],
	[Vector3(3.0, 0, 6.2), 0.55], [Vector3(4.1, 0, 6.6), 0.55], [Vector3(2.02, 0, 6.2), 0.65],
]
var EGG_SPOTS := [Vector3(5.35, 0, 3.15), Vector3(5.5, 0, 3.6), Vector3(5.2, 0, 3.45),
	Vector3(5.6, 0, 3.0), Vector3(5.25, 0, 3.8), Vector3(5.65, 0, 3.85)]
## True on a blank farm: the trough base and feeder are part of the pen the player built.
var _placed := false
## Where the animals go in for the night (INF: they lie down where they are).
var HOME := Vector3.INF
## build-9b: the eggs lie in a straw nest in the open (hens in a pen without a coop).
var NEST := false
## The farmer (hens scatter when you run past; hungry cows follow you).
var player: Node3D
## Which pen this is (Game.pen_state key); the starter farm's one pen is "0".
var pen_key := "0"


## Blank-canvas farm: take positions from the pen (see BlankWorld.pen_spec). Call before
## adding to the tree.
func configure(spec: Dictionary) -> void:
	if spec.is_empty():
		return
	_placed = true
	pen_key = str(spec.get("key", "0"))
	HOME = spec.get("home", Vector3.INF)
	PEN = spec.rect
	CELLS = spec.get("cells", {})
	TROUGH_ROT = float(spec.get("trough_rot", 0.0))
	FEEDER_ROT = float(spec.get("feeder_rot", 0.0))
	TROUGH = spec.trough
	TROUGH_STAND = spec.trough_stand
	FEEDER = spec.feeder
	FEEDER_STAND = spec.feeder_stand
	GATE_IN = spec.gate_in
	GATE_OUT = spec.gate_out
	AVOID = spec.avoid
	COOP_EGGS = spec.eggs
	NEST = bool(spec.get("nest", false))
	EGG_SPOTS = []
	if spec.eggs != Vector3.INF:
		for k in 6:
			var a := k * TAU / 6.0
			EGG_SPOTS.append(spec.eggs + Vector3(cos(a), 0, sin(a)) * (0.08 + 0.06 * (k % 2)))

var critters := {} # id -> Critter
var _eggs: Node3D
var _water: MeshInstance3D
var _water_marker: Sprite3D
var _feeder_hay: Node3D
var _feeder_marker: Sprite3D
var _marker_t := 0.0
var _rng := RandomNumberGenerator.new()


class Critter:
	var id: String
	var kind: String
	var node: Node3D
	var model: Node3D
	var anim: AnimationPlayer
	var target := Vector3.INF
	var wait := 0.0
	var speed := 0.5
	var bubble: Sprite3D
	var t := 0.0
	var asleep := false
	var flee := 0.0
	var follow_t := 0.0


## False on a blank-canvas farm with no animals yet (no pen, trough or feeder to show).
var active := true


func _ready() -> void:
	_rng.seed = 42 + pen_key.hash() % 1000
	var mine: Array = Game.herd(pen_key)
	if mine.is_empty():
		active = false
		visible = false
		set_process(false)
		return
	for id in mine:
		var kind: String = Game.animals[id].kind
		var c := Critter.new()
		c.id = id
		c.kind = kind
		c.node = Node3D.new()
		c.node.name = id
		add_child(c.node)
		if kind == "cow":
			c.model = ModelUtil.load_model("res://assets/animals/Cow.gltf")
			c.model.scale = Vector3.ONE * 0.19
			c.anim = c.model.find_child("AnimationPlayer", true, false)
			if c.anim:
				for n in ["Walk", "Idle", "Eating", "Idle_Headlow"]:
					if c.anim.has_animation(n):
						c.anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				c.anim.play("Idle")
			c.speed = 0.45
		elif kind == "horse":
			c.model = build_horse(id.hash() % 2 == 0)
			c.speed = 0.6
		elif kind == "sheep":
			c.model = _build_sheep(id.hash() % 4 == 0)
			c.speed = 0.4
		elif kind == "duck":
			c.model = _build_duck()
			c.speed = 0.55
		else:
			c.model = _build_chicken(id.hash() % 3 == 0)
			c.speed = 0.7
		c.node.add_child(c.model)
		if int(Game.animals[id].get("baby", 0)) > 0:
			c.model.scale *= 0.55
			c.speed *= 1.2
		c.node.position = _random_spot()
		var out: Dictionary = Game.animals[id].get("out", {})
		if not out.is_empty(): # build-9g: a horse left outside
			c.node.position = Vector3(float(out.x), 0, float(out.z))
			c.node.rotation.y = float(out.rot)
			_play(c, "Eating")
		c.wait = _rng.randf_range(0.0, 2.0)
		c.bubble = _make_bubble()
		c.bubble.position.y = {"cow": 1.25, "sheep": 0.95, "horse": 1.6}.get(kind, 0.55)
		c.node.add_child(c.bubble)
		critters[id] = c

	_eggs = Node3D.new()
	add_child(_eggs)
	if NEST:
		var straw := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.13
		tm.outer_radius = 0.3
		tm.rings = 18
		tm.ring_segments = 8
		straw.mesh = tm
		straw.material_override = _mat(Color("e2bd62"))
		straw.position = COOP_EGGS + Vector3(0, 0.05, 0)
		add_child(straw)
		var bed := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2
		cm.bottom_radius = 0.2
		cm.height = 0.04
		bed.mesh = cm
		bed.material_override = _mat(Color("cfa54e"))
		bed.position = COOP_EGGS + Vector3(0, 0.025, 0)
		add_child(bed)
	# Water trough (from the farm model): water surface whose level follows Game.water.
	var inside := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.98, 0.012, 0.24)
	inside.mesh = im
	inside.material_override = _mat(Color("6b4528"))
	inside.position = TROUGH + Vector3(0, 0.281, 0)
	inside.rotation.y = TROUGH_ROT
	add_child(inside)
	# Raised rim so the trough reads as a basin the water can sit in.
	var rim_mat := _mat(Color("a8754a"))
	var rim := Node3D.new()
	rim.position = TROUGH
	rim.rotation.y = TROUGH_ROT
	add_child(rim)
	for sz in [-1, 1]:
		_box(rim, Vector3(1.1, 0.09, 0.05), Vector3(0, 0.32, sz * 0.155), rim_mat)
	for sx in [-1, 1]:
		_box(rim, Vector3(0.05, 0.09, 0.36), Vector3(sx * 0.53, 0.32, 0), rim_mat)
	_water = MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(1.0, 1.0, 0.26)
	_water.mesh = wm
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color("5fb8dc")
	water_mat.roughness = 0.08
	water_mat.metallic_specular = 0.8
	_water.material_override = water_mat
	_water.rotation.y = TROUGH_ROT
	add_child(_water)
	_water_marker = _marker("water", TROUGH + Vector3(0, 0.95, 0))

	# Hay feeder: wooden manger on legs with slatted sides; hay lumps show how full it is.
	var feeder := Node3D.new()
	feeder.position = FEEDER
	feeder.rotation.y = FEEDER_ROT
	add_child(feeder)
	if _placed:
		_feeder_hay = Node3D.new()
		feeder.add_child(_feeder_hay)
		_feeder_marker = _marker("hay", FEEDER + Vector3(0, 1.0, 0))
		refresh()
		return
	var wood := _mat(Color("a8754a"))
	var dark := _mat(Color("6b4528"))
	_box(feeder, Vector3(0.36, 0.06, 0.95), Vector3(0, 0.3, 0), wood)
	for sx in [-1, 1]:
		var side := _box(feeder, Vector3(0.04, 0.2, 0.95), Vector3(sx * 0.18, 0.42, 0), wood)
		side.rotation.z = sx * -0.35
		for sz in [-1, 1]:
			_box(feeder, Vector3(0.06, 0.32, 0.06), Vector3(sx * 0.14, 0.14, sz * 0.4), dark)
	for sz in [-1, 1]:
		_box(feeder, Vector3(0.4, 0.2, 0.04), Vector3(0, 0.4, sz * 0.46), wood)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.45, 0.6, 1.0)
	cs.shape = bs
	cs.position.y = 0.3
	body.add_child(cs)
	feeder.add_child(body)
	_feeder_hay = Node3D.new()
	feeder.add_child(_feeder_hay)
	_feeder_marker = _marker("hay", FEEDER + Vector3(0, 1.0, 0))
	refresh()


# ---------- building ----------
## A horse (local +Z forward, like the other animals): chestnut or grey, dark mane and tail.
## Also used, turned to face +X, as the ride under the farmer.
static func build_horse(grey: bool) -> Node3D:
	var rig := AnimalRig.make("horse", {"Coat": ["b7b1a8" if grey else "a35f34", 0.8], "CoatLight": ["e9e4da" if grey else "f3e7d3", 0.85],
		"Muzzle": ["7d766e" if grey else "6b4030", 0.85], "Mane": ["6a645e" if grey else "3b2719", 0.9], "Hoof": ["35302c", 0.7], "Eye": ["1d1714", 0.2],
		"Leather": ["8a4f2a", 0.6], "Blanket": ["b8453a" if grey else "3f6f8f", 0.95], "BlanketTrim": ["f3e6c8", 0.95], "Brass": ["d8b25a", 0.35]}, 1.0, 0.42)
	if rig:
		rig.part("Saddle", false)
		return rig
	var root := Node3D.new()
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("b9b2a6") if grey else Color("9a5a32")
	coat.roughness = 0.8
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a2a22")
	dark.roughness = 0.8
	var hoof := StandardMaterial3D.new()
	hoof.albedo_color = Color("2a2420")
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.2
	bm.height = 0.85
	body.mesh = bm
	body.rotation.x = PI / 2.0
	body.position = Vector3(0, 0.72, 0)
	body.material_override = coat
	root.add_child(body)
	var neck := MeshInstance3D.new()
	var nm := CapsuleMesh.new()
	nm.radius = 0.1
	nm.height = 0.5
	neck.mesh = nm
	neck.rotation.x = 0.6
	neck.position = Vector3(0, 0.98, 0.36)
	neck.material_override = coat
	root.add_child(neck)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.14, 0.15, 0.32)
	head.mesh = hb
	head.rotation.x = 0.35
	head.position = Vector3(0, 1.14, 0.56)
	head.material_override = coat
	root.add_child(head)
	var mane := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.05, 0.08, 0.42)
	mane.mesh = mm
	mane.rotation.x = 0.95
	mane.position = Vector3(0, 1.08, 0.3)
	mane.material_override = dark
	root.add_child(mane)
	for sx in [-0.05, 0.05]:
		var ear := MeshInstance3D.new()
		var em := PrismMesh.new()
		em.size = Vector3(0.05, 0.08, 0.03)
		ear.mesh = em
		ear.position = Vector3(sx, 1.26, 0.45)
		ear.material_override = coat
		root.add_child(ear)
	var tail := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.04
	tm.height = 0.42
	tail.mesh = tm
	tail.rotation.x = -0.4
	tail.position = Vector3(0, 0.62, -0.5)
	tail.material_override = dark
	root.add_child(tail)
	for sx in [-0.11, 0.11]:
		for sz in [-0.28, 0.28]:
			var leg := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.045
			lm.bottom_radius = 0.035
			lm.height = 0.55
			leg.mesh = lm
			leg.position = Vector3(sx, 0.29, sz)
			leg.material_override = coat
			root.add_child(leg)
			var h := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.04
			hm.bottom_radius = 0.045
			hm.height = 0.05
			h.mesh = hm
			h.position = Vector3(sx, 0.025, sz)
			h.material_override = hoof
			root.add_child(h)
	return root


## A round, fluffy sheep: a cloud of wool balls, a dark face and little legs.
func _build_sheep(black: bool) -> Node3D:
	var rig := AnimalRig.make("sheep", {"Wool": ["4a4340" if black else "f5efe2", 0.98], "Face": ["efe7da" if black else "3a3230", 0.85],
		"Muzzle": ["d9c7b8" if black else "5a4c48", 0.85], "Eye": ["1d1714" if black else "f7f3ea", 0.3], "Pupil": ["1d1714", 0.2], "Hoof": ["26211f", 0.7]}, 0.75, 0.2)
	if rig:
		return rig
	var root := Node3D.new()
	var wool := _mat(Color("3a3533") if black else Color("f4efe6"))
	var face := _mat(Color("2e2a28") if not black else Color("f4efe6"))
	var body := Node3D.new()
	body.position.y = 0.34
	root.add_child(body)
	for p in [Vector3(0, 0, 0), Vector3(0.1, 0.05, 0.12), Vector3(-0.1, 0.05, 0.12), Vector3(0.1, 0.05, -0.12),
			Vector3(-0.1, 0.05, -0.12), Vector3(0, 0.1, 0), Vector3(0, 0.02, 0.2), Vector3(0, 0.02, -0.2)]:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.3
		sm.radial_segments = 10
		sm.rings = 5
		mi.mesh = sm
		mi.position = p
		mi.material_override = wool
		body.add_child(mi)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.09
	hm.height = 0.2
	head.mesh = hm
	head.scale = Vector3(0.9, 1.0, 1.2)
	head.position = Vector3(0, 0.42, 0.32)
	head.material_override = face
	root.add_child(head)
	for sx in [-0.08, 0.08]:
		var ear := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.04
		em.height = 0.05
		ear.mesh = em
		ear.position = Vector3(sx * 1.3, 0.46, 0.28)
		ear.material_override = face
		root.add_child(ear)
		for sz in [-0.13, 0.13]:
			var leg := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.025
			cm.height = 0.22
			leg.mesh = cm
			leg.position = Vector3(sx, 0.11, sz)
			leg.material_override = _mat(Color("2e2a28"))
			root.add_child(leg)
	return root


## A white duck with an orange bill and feet.
func _build_duck() -> Node3D:
	var root := Node3D.new()
	var white := _mat(Color("fbfaf4"))
	var orange := _mat(Color("f39b2b"))
	var parts := [
		[0.11, Vector3(1.0, 0.85, 1.4), Vector3(0, 0.13, 0), white],
		[0.065, Vector3.ONE, Vector3(0, 0.29, 0.1), white],
		[0.035, Vector3(1.2, 0.5, 1.6), Vector3(0, 0.27, 0.18), orange],
		[0.05, Vector3(0.8, 0.6, 1.0), Vector3(0, 0.18, -0.16), white],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = p[0]
		sm.height = p[0] * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.scale = p[1]
		mi.position = p[2]
		mi.material_override = p[3]
		root.add_child(mi)
	for sx in [-0.035, 0.035]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.012
		es.height = 0.024
		eye.mesh = es
		eye.position = Vector3(sx, 0.31, 0.15)
		eye.material_override = _mat(Color("222222"))
		root.add_child(eye)
		var foot := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.05, 0.015, 0.06)
		foot.mesh = fb
		foot.position = Vector3(sx, 0.008, 0.03)
		foot.material_override = orange
		root.add_child(foot)
	return root


func _build_chicken(brown: bool) -> Node3D:
	var root := Node3D.new()
	var body_col := Color("c9773c") if brown else Color("fdfbf6")
	var parts := [
		# mesh radius, scale, position, colour
		[0.1, Vector3(1.0, 1.0, 1.25), Vector3(0, 0.14, 0), body_col],
		[0.06, Vector3.ONE, Vector3(0, 0.26, 0.09), body_col],
		[0.03, Vector3(0.5, 1.0, 1.2), Vector3(0, 0.32, 0.09), Color("e5392e")],
		[0.022, Vector3.ONE, Vector3(0, 0.25, 0.15), Color("f39b2b")],
		[0.05, Vector3(0.6, 1.2, 0.7), Vector3(0, 0.2, -0.12), body_col],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = p[0]
		sm.height = p[0] * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.scale = p[1]
		mi.position = p[2]
		var m := StandardMaterial3D.new()
		m.albedo_color = p[3]
		m.roughness = 0.7
		mi.material_override = m
		root.add_child(mi)
	for sx in [-0.03, 0.03]:
		var leg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 0.07
		leg.mesh = cm
		leg.position = Vector3(sx, 0.035, 0)
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("f39b2b")
		leg.material_override = lm
		root.add_child(leg)
	return root


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _marker(icon: String, pos: Vector3) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load("res://ui/icons/%s.png" % icon)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.0042
	s.no_depth_test = true
	s.render_priority = 5
	s.position = pos
	add_child(s)
	return s


func _make_bubble() -> Sprite3D:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.0035
	s.no_depth_test = true
	s.render_priority = 5
	s.visible = false
	return s


func _random_spot() -> Vector3:
	for i in 30:
		var p := Vector3(_rng.randf_range(PEN.position.x, PEN.end.x), 0.0, _rng.randf_range(PEN.position.y, PEN.end.y))
		var ok := true
		for a in AVOID:
			if Vector2(p.x - a[0].x, p.z - a[0].z).length() < a[1]:
				ok = false
				break
		if ok and inside(p):
			return p
	if not CELLS.is_empty():
		var t: Vector2i = CELLS.keys()[_rng.randi() % CELLS.size()]
		return Game.tile_world(t.x, t.y)
	return Vector3(PEN.get_center().x, 0, PEN.get_center().y)


## build-9a: is p inside the pen, a little clear of its fence? (Any shape.)
func inside(p: Vector3) -> bool:
	if not PEN.has_point(Vector2(p.x, p.z)):
		return false
	if CELLS.is_empty():
		return true
	for o in [Vector3(0.3, 0, 0.3), Vector3(-0.3, 0, 0.3), Vector3(0.3, 0, -0.3), Vector3(-0.3, 0, -0.3)]:
		if not CELLS.has(Game.world_tile(p + o)):
			return false
	return true


## build-9a: where to head next from a to get to b without cutting across a corner that isn't
## part of the pen: b itself if the straight line stays inside, else the next tile of the way round.
func _next_step(a: Vector3, b: Vector3) -> Vector3:
	if CELLS.is_empty():
		return b
	var ta := Game.world_tile(a)
	var tb := Game.world_tile(b)
	if ta == tb or not CELLS.has(ta) or not CELLS.has(tb):
		return b
	var n := int(a.distance_to(b) / 0.15) + 1
	var clear := true
	for k in n + 1:
		if not CELLS.has(Game.world_tile(a.lerp(b, float(k) / n))):
			clear = false
			break
	if clear:
		return b
	var prev := {tb: tb} # breadth-first from the goal back to here
	var queue: Array[Vector2i] = [tb]
	while not queue.is_empty() and not prev.has(ta):
		var t: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if CELLS.has(t + d) and not prev.has(t + d):
				prev[t + d] = t
				queue.append(t + d)
	if not prev.has(ta):
		return b
	return Game.tile_world(prev[ta].x, prev[ta].y)


# ---------- behaviour ----------
var _voice_t := 8.0


## Bedtime 21:00 to 5:30.
func _night() -> bool:
	var h := Game.hour()
	return h >= 21.0 or h < 5.5


func _home_for(c: Critter) -> Vector3:
	if HOME != Vector3.INF:
		return HOME
	if not _placed and c.kind in ["chicken", "duck"]:
		return COOP_EGGS # the starter farm's coop
	return Vector3.INF


## Night: walk home and go in (or lie down); morning: come back out.
func _update_sleep(c: Critter, delta: float) -> bool:
	if _night():
		var home := _home_for(c)
		if c.asleep:
			return true
		if home == Vector3.INF:
			# Lie down where they stand.
			c.asleep = true
			c.model.rotation.z = 0.0
			c.model.position.y = -0.05
			c.model.scale = c.model.scale * Vector3(1.0, 0.8, 1.0)
			_play(c, "Idle_Headlow")
			c.bubble.texture = load("res://ui/icons/moon.png")
			c.bubble.visible = true
			return true
		var to := home - c.node.position
		to.y = 0
		if to.length() < 0.15:
			c.asleep = true
			c.node.visible = false
			return true
		var step := minf(to.length(), c.speed * delta)
		to = _next_step(c.node.position, home) - c.node.position
		to.y = 0
		c.node.position += to.normalized() * step
		c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(to.x, to.z), 8.0 * delta)
		_play(c, "Walk")
		return true
	if c.asleep:
		c.asleep = false
		if not c.node.visible:
			c.node.visible = true
			c.node.position = _random_spot() # out and about (not on the egg spot)
		else:
			c.model.position.y = 0.0
			c.model.scale = c.model.scale / Vector3(1.0, 0.8, 1.0)
		c.target = _random_spot()
		c.wait = 0.0
		refresh()
	return false


static func voice_of(kind: String) -> String:
	return {"cow": "moo", "sheep": "baa", "horse": "neigh", "duck": "quack"}.get(kind, "cluck")


## Hens and ducks dash away from a running farmer; hungry cows and sheep come to you.
func _react(c: Critter, delta: float) -> void:
	if player == null or not player.visible:
		return
	var pp := player.global_position
	var away := c.node.position - pp
	away.y = 0
	var d := away.length()
	if c.kind in ["chicken", "duck"]:
		var fast: bool = player.velocity.length() > 3.5
		if d < (1.1 if fast else 0.55) and c.flee <= 0.0:
			c.flee = 0.7
			var dir := away.normalized() if d > 0.01 else Vector3(1, 0, 0)
			var goal := c.node.position + dir * 1.3
			goal.x = clampf(goal.x, PEN.position.x, PEN.end.x)
			goal.z = clampf(goal.z, PEN.position.y, PEN.end.y)
			c.target = goal if inside(goal) else _near_spot(c.node.position, 1.3)
			c.wait = 0.0
			_play(c, "Walk")
			if _rng.randf() < 0.5:
				Sfx.play(voice_of(c.kind), -10.0, 0.2)
	elif c.kind in ["cow", "sheep", "horse"] and int(Game.pen(pen_key).hay) == 0 and in_pen(pp) and d < 3.5:
		c.follow_t -= delta
		if c.follow_t <= 0.0:
			c.follow_t = 1.0
			if d > 1.0 and inside(pp + away.normalized() * 0.9):
				c.target = pp + away.normalized() * 0.9
				c.wait = 0.0
				_play(c, "Walk")


func _process(delta: float) -> void:
	_marker_t += delta
	# Now and then someone in the pen says something.
	_voice_t -= delta
	if _voice_t <= 0.0:
		_voice_t = _rng.randf_range(10.0, 22.0)
		if Game.clock_running and Game.hour() >= 6.0 and Game.hour() < 20.0:
			if not critters.is_empty(): # build-9e: someone who really lives here
				Sfx.play(voice_of(critters.values()[_rng.randi() % critters.size()].kind), _rng.randf_range(-18.0, -12.0), 0.12)
	_water_marker.position.y = TROUGH.y + 0.95 + sin(_marker_t * 3.0) * 0.08
	_feeder_marker.position.y = FEEDER.y + 1.0 + sin(_marker_t * 3.0 + 1.0) * 0.08
	for id in critters:
		var c: Critter = critters[id]
		c.t += delta
		if not c.node.visible and not c.asleep:
			continue # being ridden
		if Game.animals.has(id) and Game.animals[id].has("out"):
			continue # build-9g: outside its pen (main._update_horses walks it home)
		if _update_sleep(c, delta):
			continue
		_react(c, delta)
		if c.flee > 0.0:
			c.flee -= delta
		if c.wait > 0.0:
			c.wait -= delta
			if c.kind == "chicken":
				# peck
				c.model.rotation.x = maxf(0.0, sin(c.t * 9.0)) * 0.5 if fmod(c.t, 3.0) < 1.0 else 0.0
			if c.wait <= 0.0:
				c.target = _random_spot() if c.kind in ["cow", "sheep", "horse"] else _near_spot(c.node.position, 1.2)
				_play(c, "Walk")
			continue
		if c.target == Vector3.INF:
			c.wait = 1.0
			continue
		var to := c.target - c.node.position
		to.y = 0
		var d := to.length()
		if d < 0.05:
			c.target = Vector3.INF
			c.wait = _rng.randf_range(2.0, 6.0) if c.kind in ["cow", "sheep", "horse"] else _rng.randf_range(0.6, 2.5)
			_play(c, "Eating" if _rng.randf() < 0.5 else "Idle")
			c.model.position.y = 0.0
			continue
		if not CELLS.is_empty():
			to = _next_step(c.node.position, c.target) - c.node.position
			to.y = 0
			d = maxf(to.length(), 0.001)
		var step := minf(d, c.speed * (3.0 if c.flee > 0.0 else 1.0) * delta)
		c.node.position += to / d * step
		c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(to.x, to.z), 8.0 * delta)
		if c.kind == "chicken":
			c.model.position.y = absf(sin(c.t * 14.0)) * 0.04 # little hops
			c.model.rotation.x = 0.0
		elif c.kind == "duck":
			c.model.rotation.z = sin(c.t * 10.0) * 0.12 # waddle
		elif c.kind == "sheep":
			c.model.position.y = 0.0 if c.model is AnimalRig else absf(sin(c.t * 8.0)) * 0.02


func _near_spot(from: Vector3, r: float) -> Vector3:
	for i in 10:
		var p := from + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
		if inside(p):
			var ok := true
			for a in AVOID:
				if Vector2(p.x - a[0].x, p.z - a[0].z).length() < a[1]:
					ok = false
			if ok:
				return p
	return _random_spot()


func _play(c: Critter, n: String) -> void:
	if c.model is AnimalRig:
		(c.model as AnimalRig).act = n
	if c.anim and c.anim.has_animation(n) and c.anim.current_animation != n:
		c.anim.play(n, 0.2)


## Called by the farmer when interacting: the animal stops and looks at him.
func hold(id: String, look_at_pos: Vector3, seconds: float = 2.0) -> void:
	var c: Critter = critters[id]
	c.target = Vector3.INF
	c.wait = seconds
	var to := look_at_pos - c.node.position
	c.node.rotation.y = atan2(to.x, to.z)
	_play(c, "Idle")


func heart_pop(id: String) -> void:
	var c: Critter = critters[id]
	var s := Sprite3D.new()
	s.texture = load("res://ui/icons/heart.png")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.004
	s.no_depth_test = true
	s.position = c.node.position + Vector3(0, c.bubble.position.y, 0)
	add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "position:y", s.position.y + 0.6, 0.9)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.tween_callback(s.queue_free)


# ---------- state -> visuals ----------
func refresh() -> void:
	if not active:
		return
	var st: Dictionary = Game.pen(pen_key)
	for id in critters:
		var c: Critter = critters[id]
		if c.asleep:
			continue
		var a: Dictionary = Game.animals[id]
		var icon := ""
		if Game.pen_paused(pen_key):
			icon = "" # (being rebuilt after a move: the building's own bubble says so)
		elif a.product_ready and Game.product_of(c.kind) != "":
			icon = Game.product_of(c.kind)
		elif int(st.hay) == 0:
			icon = "hay"
		elif int(st.water) == 0:
			icon = "water"
		c.bubble.visible = icon != ""
		if icon != "":
			c.bubble.texture = load("res://ui/icons/%s.png" % icon)
	for e in _eggs.get_children():
		e.queue_free()
	for i in mini(int(st.eggs), EGG_SPOTS.size()):
		var egg := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.045
		sm.height = 0.11
		egg.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fff3dc")
		m.roughness = 0.5
		egg.material_override = m
		egg.position = EGG_SPOTS[i] + Vector3(0, 0.05, 0)
		egg.rotation.z = 0.3 * (i % 2)
		_eggs.add_child(egg)
	var n := maxi(1, critters.size())
	var level := clampf(float(st.water) / n, 0.0, 1.0)
	_water.visible = level > 0.0
	_water.scale.y = 0.075 * maxf(level, 0.1)
	_water.position = TROUGH + Vector3(0, 0.282 + 0.0375 * maxf(level, 0.1), 0)
	_water_marker.visible = int(st.water) == 0
	for h in _feeder_hay.get_children():
		h.queue_free()
	# build-9a (tester): full has to look full. It used to be one lump per animal, so a pen of two
	# hens showed a lump at each end and nothing between. Now the hay lies along the whole manger
	# and gets lower as they eat.
	var fill := hay_level()
	if fill > 0.0:
		for i in HAY_LUMPS:
			var lump := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.15
			sm.height = 0.3
			sm.radial_segments = 12
			sm.rings = 6
			lump.mesh = sm
			lump.material_override = _mat(Color("e9c15a") if i % 2 == 0 else Color("f2cf6a"))
			lump.scale = Vector3(1.0 + 0.15 * fill, lerpf(0.35, 1.0, fill), 1.0)
			lump.position = Vector3(0.03 * (1 if i % 2 == 0 else -1), lerpf(0.27, 0.45, fill), -0.34 + i * 0.68 / (HAY_LUMPS - 1))
			_feeder_hay.add_child(lump)
	_feeder_marker.visible = int(st.hay) == 0


const HAY_LUMPS := 7


## How full the feeder looks, 0 to 1 (1 = one hay for each animal, which is when it says full).
func hay_level() -> float:
	return clampf(float(int(Game.pen(pen_key).hay)) / maxi(1, critters.size()), 0.0, 1.0)


# ---------- hit-testing & helpers ----------
func animal_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for id in critters:
		var c: Critter = critters[id]
		if not c.node.visible:
			continue # being ridden
		var r: float = {"cow": 0.5, "sheep": 0.4, "horse": 0.55}.get(c.kind, 0.28)
		var d := Vector2(p.x - c.node.position.x, p.z - c.node.position.z).length()
		if d < r and d < best_d:
			best = id
			best_d = d
	return best


func water_hit(p: Vector3) -> bool:
	var q := (p - TROUGH).rotated(Vector3.UP, -TROUGH_ROT)
	return active and absf(q.x) < 0.65 and absf(q.z) < 0.35


func feeder_hit(p: Vector3) -> bool:
	var q := (p - FEEDER).rotated(Vector3.UP, -FEEDER_ROT)
	return active and absf(q.x) < 0.35 and absf(q.z) < 0.6


func eggs_hit(p: Vector3) -> bool:
	return active and int(Game.pen(pen_key).eggs) > 0 and COOP_EGGS != Vector3.INF and Vector2(p.x - COOP_EGGS.x, p.z - COOP_EGGS.z).length() < 0.6


func position_of(id: String) -> Vector3:
	return critters[id].node.position


func in_pen(p: Vector3) -> bool:
	return PEN.grow(0.25).has_point(Vector2(p.x, p.z)) and (CELLS.is_empty() or CELLS.has(Game.world_tile(p)))


## Path from a to b that goes through the gate if one is inside the pen and the other isn't.
func route(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var ia := in_pen(a)
	var ib := in_pen(b)
	if ia and not ib:
		out.append(GATE_IN)
		out.append(GATE_OUT)
	elif ib and not ia:
		out.append(GATE_OUT)
		out.append(GATE_IN)
	out.append(b)
	return out
