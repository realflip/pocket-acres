extends Node3D
## The animal pen: wandering cows (Quaternius model) and chickens (built from spheres),
## the feed trough, and eggs waiting by the coop. Pure visuals + hit-testing;
## the state lives in Game.animals / Game.trough / Game.eggs_waiting.

## Pen interior in Godot space (Blender x, -y). The gate is on the west fence.
const PEN := Rect2(1.65, 2.75, 5.45, 4.3)
const GATE_OUT := Vector3(0.75, 0.0, 4.6)
const GATE_IN := Vector3(2.05, 0.0, 4.6)
const TROUGH := Vector3(2.6, 0.0, 2.95)
const TROUGH_STAND := Vector3(2.6, 0.0, 3.55)
const COOP_EGGS := Vector3(5.45, 0.0, 3.45)
const AVOID := [ # [centre, radius] spots animals shouldn't wander into
	[Vector3(6.4, 0, 3.3), 0.85], [Vector3(2.6, 0, 2.95), 0.7], [Vector3(4.6, 0, 3.1), 0.6],
	[Vector3(3.0, 0, 6.2), 0.55], [Vector3(4.1, 0, 6.6), 0.55],
]
const EGG_SPOTS := [Vector3(5.35, 0, 3.15), Vector3(5.5, 0, 3.6), Vector3(5.2, 0, 3.45),
	Vector3(5.6, 0, 3.0), Vector3(5.25, 0, 3.8), Vector3(5.65, 0, 3.85)]

var critters := {} # id -> Critter
var _eggs: Node3D
var _trough_hay: Node3D
var _trough_marker: Sprite3D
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


func _ready() -> void:
	_rng.seed = 42
	for id in Game.animals:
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
		else:
			c.model = _build_chicken(id.hash() % 3 == 0)
			c.speed = 0.7
		c.node.add_child(c.model)
		c.node.position = _random_spot()
		c.wait = _rng.randf_range(0.0, 2.0)
		c.bubble = _make_bubble()
		c.bubble.position.y = 1.25 if kind == "cow" else 0.55
		c.node.add_child(c.bubble)
		critters[id] = c

	_eggs = Node3D.new()
	add_child(_eggs)
	# Feeding trough: dark empty inside + one hay lump per unit of feed.
	var inside := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.98, 0.012, 0.24)
	inside.mesh = im
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("6b4528")
	dm.roughness = 1.0
	inside.material_override = dm
	inside.position = TROUGH + Vector3(0, 0.278, 0)
	add_child(inside)
	_trough_hay = Node3D.new()
	add_child(_trough_hay)
	# Bobbing "put hay here" marker while the trough isn't full.
	_trough_marker = Sprite3D.new()
	_trough_marker.texture = load("res://ui/icons/hay.png")
	_trough_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_trough_marker.pixel_size = 0.0042
	_trough_marker.no_depth_test = true
	_trough_marker.render_priority = 5
	_trough_marker.position = TROUGH + Vector3(0, 0.95, 0)
	add_child(_trough_marker)
	refresh()


# ---------- building ----------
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
		if ok:
			return p
	return Vector3(4.0, 0, 5.0)


# ---------- behaviour ----------
func _process(delta: float) -> void:
	_marker_t += delta
	if _trough_marker.visible:
		_trough_marker.position.y = TROUGH.y + 0.95 + sin(_marker_t * 3.0) * 0.08
	for id in critters:
		var c: Critter = critters[id]
		c.t += delta
		if c.wait > 0.0:
			c.wait -= delta
			if c.kind == "chicken":
				# peck
				c.model.rotation.x = maxf(0.0, sin(c.t * 9.0)) * 0.5 if fmod(c.t, 3.0) < 1.0 else 0.0
			if c.wait <= 0.0:
				c.target = _random_spot() if c.kind == "cow" else _near_spot(c.node.position, 1.2)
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
			c.wait = _rng.randf_range(2.0, 6.0) if c.kind == "cow" else _rng.randf_range(0.6, 2.5)
			_play(c, "Eating" if _rng.randf() < 0.5 else "Idle")
			c.model.position.y = 0.0
			continue
		var step := minf(d, c.speed * delta)
		c.node.position += to / d * step
		c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(to.x, to.z), 8.0 * delta)
		if c.kind == "chicken":
			c.model.position.y = absf(sin(c.t * 14.0)) * 0.04 # little hops
			c.model.rotation.x = 0.0


func _near_spot(from: Vector3, r: float) -> Vector3:
	for i in 10:
		var p := from + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
		if PEN.has_point(Vector2(p.x, p.z)):
			var ok := true
			for a in AVOID:
				if Vector2(p.x - a[0].x, p.z - a[0].z).length() < a[1]:
					ok = false
			if ok:
				return p
	return _random_spot()


func _play(c: Critter, n: String) -> void:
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
	for id in critters:
		var c: Critter = critters[id]
		var a: Dictionary = Game.animals[id]
		var icon := ""
		if c.kind == "cow" and a.product_ready:
			icon = "milk"
		elif not a.fed and Game.trough == 0 and Game.day > 1:
			icon = "hay"
		c.bubble.visible = icon != ""
		if icon != "":
			c.bubble.texture = load("res://ui/icons/%s.png" % icon)
	for e in _eggs.get_children():
		e.queue_free()
	for i in mini(Game.eggs_waiting, EGG_SPOTS.size()):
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
	for h in _trough_hay.get_children():
		h.queue_free()
	var n := Game.animals.size()
	for i in mini(Game.trough, n):
		var lump := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.12
		lump.mesh = sm
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color("e9c15a") if i % 2 == 0 else Color("f2cf6a")
		hm.roughness = 0.9
		lump.material_override = hm
		lump.position = TROUGH + Vector3(-0.41 + i * (0.82 / maxf(1, n - 1)), 0.3, 0.0)
		lump.scale = Vector3(1.0, 0.8, 1.0)
		_trough_hay.add_child(lump)
	_trough_marker.visible = Game.trough < n


# ---------- hit-testing & helpers ----------
func animal_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for id in critters:
		var c: Critter = critters[id]
		var r := 0.5 if c.kind == "cow" else 0.28
		var d := Vector2(p.x - c.node.position.x, p.z - c.node.position.z).length()
		if d < r and d < best_d:
			best = id
			best_d = d
	return best


func trough_hit(p: Vector3) -> bool:
	return absf(p.x - TROUGH.x) < 0.65 and absf(p.z - TROUGH.z) < 0.35


func eggs_hit(p: Vector3) -> bool:
	return Game.eggs_waiting > 0 and Vector2(p.x - COOP_EGGS.x, p.z - COOP_EGGS.z).length() < 0.6


func position_of(id: String) -> Vector3:
	return critters[id].node.position


static func in_pen(p: Vector3) -> bool:
	return PEN.grow(0.25).has_point(Vector2(p.x, p.z))


## Path from a to b that goes through the gate if one is inside the pen and the other isn't.
static func route(a: Vector3, b: Vector3) -> Array[Vector3]:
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
