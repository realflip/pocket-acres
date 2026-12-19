extends Node3D
## Your farm dog or cat. Trots after you, sits when you stop, wags its tail, and naps on the
## porch at night (or while you're away). Click it for a pat.

var kind := "dog"
var main: Node3D
var _body: Node3D
var _tail: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _bubble: Sprite3D
var _t := 0.0
var _state := "idle" # follow, idle, nap
var _phase := 0.0
var _speed := 0.0
var _heart_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D, k: String) -> void:
	main = m
	kind = k
	_rng.randomize()
	_build()
	position = _porch()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	m.rim_enabled = true
	m.rim = 0.2
	return m


func _ball(parent: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _build() -> void:
	var dog := kind == "dog"
	var coat := _mat(Color("d9a066") if dog else Color("9a9aa3"))
	var light := _mat(Color("fbf2e2") if dog else Color("e9e6e2"))
	var dark := _mat(Color("3a2a22"))
	_body = Node3D.new()
	add_child(_body)
	_ball(_body, 0.13, Vector3(0, 0.17, 0), coat, Vector3(0.95, 0.9, 1.35))
	_ball(_body, 0.08, Vector3(0, 0.15, 0.07), light, Vector3(1.0, 0.9, 1.2))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.3, 0.16)
	_body.add_child(_head)
	_ball(_head, 0.11, Vector3.ZERO, coat)
	_ball(_head, 0.06, Vector3(0, -0.03, 0.08), light, Vector3(1.0, 0.8, 1.0)) # muzzle
	_ball(_head, 0.018, Vector3(0, -0.01, 0.14), dark) # nose
	for s in [-1, 1]:
		var eye := _ball(_head, 0.018, Vector3(s * 0.045, 0.025, 0.095), dark)
		eye.scale = Vector3(1.0, 1.3, 0.6)
		if dog:
			var ear := _ball(_head, 0.05, Vector3(s * 0.1, 0.0, -0.01), _mat(Color("a86b3c")), Vector3(0.5, 1.3, 0.8))
			ear.rotation.z = s * 0.4
		else:
			var ear := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.04
			cm.height = 0.08
			ear.mesh = cm
			ear.material_override = coat
			ear.position = Vector3(s * 0.065, 0.1, -0.01)
			ear.rotation.z = -s * 0.25
			_head.add_child(ear)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Node3D.new()
			leg.position = Vector3(sx * 0.07, 0.12, sz * 0.09)
			_body.add_child(leg)
			_ball(leg, 0.035, Vector3(0, -0.06, 0), light if sz > 0 else coat, Vector3(1.0, 1.8, 1.0))
			_legs.append(leg)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.22, -0.16)
	_body.add_child(_tail)
	var tail := _ball(_tail, 0.03, Vector3(0, 0.06, -0.03), coat, Vector3(1.0, 2.6, 1.0))
	tail.rotation.x = -0.5
	_bubble = Sprite3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.pixel_size = 0.003
	_bubble.no_depth_test = true
	_bubble.position = Vector3(0, 0.55, 0)
	_bubble.texture = load("res://ui/icons/moon.png")
	_bubble.visible = false
	add_child(_bubble)


func _porch() -> Vector3:
	var ph := pet_house_door()
	if ph != Vector3.INF:
		return ph
	var door: Vector3 = main.house_door if main.get("house_door") != null and main.house_door != Vector3.ZERO else Vector3(0, 0, 2)
	return door + Vector3(0.7, 0, 0.35)


## build-8k+: the pet house's doorstep (it curls up in the doorway), or INF if there's none.
static func pet_house_door() -> Vector3:
	var dec: Dictionary = Game.layout.get("decor", {}) if Game.is_blank() else {}
	for k in dec:
		if str(dec[k].get("kind", "")) == "pethouse":
			var xz: PackedStringArray = str(k).split(",")
			if xz.size() == 2:
				var base := Game.tile_world(int(xz[0]), int(xz[1]))
				return base + Basis(Vector3.UP, float(dec[k].get("rot", 0.0))) * Vector3(0, 0, 0.18)
	return Vector3.INF


func _napping() -> bool:
	var h := Game.hour()
	var p: Node3D = main.player
	# build-8k+: with a pet house it also shelters there when it rains.
	if pet_house_door() != Vector3.INF and Game.is_wet() and not main.get("_on_trip") == true:
		return true
	return h >= 21.0 or h < 6.0 or p == null or not p.visible or main.get("_on_trip") == true or main.get("_sleeping") == true


func hit(p: Vector3) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < 0.3


func pat() -> void:
	_heart_t = 1.2
	var s := Sprite3D.new()
	s.texture = load("res://ui/icons/heart.png")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.004
	s.no_depth_test = true
	s.position = position + Vector3(0, 0.55, 0)
	get_parent().add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "position:y", s.position.y + 0.5, 0.8)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(s.queue_free)
	_state = "idle"


func _process(delta: float) -> void:
	_t += delta
	var target := position
	if _napping():
		_state = "nap"
		target = _porch()
	else:
		var pp: Vector3 = main.player.global_position
		var d := Vector2(pp.x - position.x, pp.z - position.z).length()
		if _state == "nap":
			_state = "idle"
		if d > 1.6:
			_state = "follow"
		elif d < 1.0 and _state == "follow":
			_state = "idle"
		if _state == "follow":
			var side := Vector3(position.x - pp.x, 0, position.z - pp.z).normalized()
			target = pp + side * 0.9
	var to := target - position
	to.y = 0
	var dist := to.length()
	var want := 0.0
	if dist > 0.08 and (_state == "follow" or _state == "nap"):
		var run: bool = dist > 3.0
		want = (4.2 if run else 2.6) if _state == "follow" else 1.2
	_speed = move_toward(_speed, want, delta * 8.0)
	if _speed > 0.01 and dist > 0.05:
		position += to.normalized() * minf(dist, _speed * delta)
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), delta * 8.0)
	# Pose: trot, sit, or curl up asleep.
	var moving := _speed > 0.2
	if moving:
		_phase += delta * (10.0 + _speed * 3.0)
	var k := 0
	for leg in _legs:
		leg.rotation.x = sin(_phase + (PI if k % 2 == 0 else 0.0) + (PI * 0.5 if k >= 2 else 0.0)) * 0.6 if moving else 0.0
		k += 1
	var asleep := _state == "nap" and dist < 0.15
	_body.position.y = (absf(sin(_phase)) * 0.025 if moving else 0.0) - (0.07 if asleep else 0.0)
	_body.rotation.x = 0.0 if moving or asleep else -0.25 # sitting
	_head.rotation.x = 0.5 if asleep else sin(_t * 1.3) * 0.08
	var wag := 14.0 if _heart_t > 0.0 else (9.0 if not asleep else 1.0)
	_tail.rotation.z = sin(_t * wag) * (0.7 if not asleep else 0.1)
	_bubble.visible = asleep
	if _heart_t > 0.0:
		_heart_t -= delta
