extends Node3D
## Your farm dog or cat. Trots after you, sits when you stop, wags its tail, and naps on the
## porch at night (or while you're away). Click it for a pat.
## build-8o: hearts (the first pat each day adds one), digs something up once a day from 2 hearts,
## naps in the sun when you stay put at midday, hides from storms, runs to greet you when you get
## back from town, and sits beside you while you fish.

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
var _still_t := 0.0 # how long you've stayed put (for sun naps)
var _dig_t := 0.0 # > 0 while digging
var _dig_at := 99.0 # the hour (today) it means to dig
var _dig_day := -1
var _away := false # you were in town
var _greet_t := 0.0
## build-8v: tricks, fetch, the bowl, the collar.
var trick := "" # the trick being shown
var _trick_t := 0.0
var fetch_state := "" # "", out, back
var _fetch_at := Vector3.ZERO
var _stick: Node3D
var _collar: Node3D
var _bowl: Node3D
var _bowl_food: Node3D
var _eat_t := 0.0
var _aside := Vector3.INF # build-9a: the tile it's stepping off, until it's clear of it
var _aside_to := Vector3.ZERO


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
	refresh_collar()


## build-8v: a collar round the neck (and a gold name tag), as bought.
func refresh_collar() -> void:
	if _collar:
		_collar.queue_free()
		_collar = null
	var c := str(Game.pet.get("collar", ""))
	if c == "" or not Game.PET_COLLARS.has(c):
		return
	_collar = Node3D.new()
	_collar.position = Vector3(0, 0.24, 0.12)
	_body.add_child(_collar)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.065
	tm.outer_radius = 0.085
	ring.mesh = tm
	ring.material_override = _mat(Color(Game.PET_COLLARS[c]))
	ring.rotation.x = PI / 2.0 - 0.5
	_collar.add_child(ring)
	if bool(Game.pet.get("tag", false)):
		_ball(_collar, 0.022, Vector3(0, -0.06, 0.06), _mat(Color("e8c040")), Vector3(1.0, 1.0, 0.4))


func _exit_tree() -> void:
	for n in [_bowl, _stick]:
		if n and is_instance_valid(n):
			n.queue_free()


func do_trick(id: String) -> void:
	trick = id
	_trick_t = 2.2
	_state = "idle"
	_heart_t = 1.0


## Run out to p for the stick, then bring it back to the farmer.
func fetch(p: Vector3) -> void:
	fetch_state = "out"
	_fetch_at = p
	if _stick == null:
		_stick = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 0.26
		(_stick as MeshInstance3D).mesh = cm
		(_stick as MeshInstance3D).material_override = _mat(Color("8a5a36"))
		_stick.rotation.z = PI / 2.0
		get_parent().add_child(_stick)
	_stick.position = p + Vector3(0, 0.03, 0)
	_stick.visible = true


## The bowl by its bed (pet house, or the porch). Full today = food in it until it eats.
func refresh_bowl() -> void:
	if _bowl == null:
		_bowl = Node3D.new()
		_bowl.name = "PetBowl"
		get_parent().add_child(_bowl)
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.075
		cm.height = 0.06
		b.mesh = cm
		b.material_override = _mat(Color("c0392b") if kind == "dog" else Color("3d6fd1"))
		b.position.y = 0.03
		_bowl.add_child(b)
		_bowl_food = _ball(_bowl, 0.07, Vector3(0, 0.065, 0), _mat(Color("b07a3c")), Vector3(1.0, 0.35, 1.0))
	var at := _porch() + Vector3(0.35, 0, 0.15)
	if not at.is_finite(): # no house yet (first setup)
		_bowl.visible = false
		return
	_bowl.visible = true
	_bowl.position = at
	_bowl_food.visible = Game.pet_bowl_full() and _eat_t <= 0.0 and int(Game.pet.get("ate_day", -1)) != Game.day


func bowl_pos() -> Vector3:
	refresh_bowl()
	return _bowl.position


func eat() -> void:
	_eat_t = 3.0
	Game.pet["ate_day"] = Game.day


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
	# build-8o: storms send it to shelter (the pet house, or the porch).
	if Game.weather == "storm" and not main.get("_on_trip") == true:
		return true
	# build-8k+: with a pet house it also shelters there when it rains.
	if pet_house_door() != Vector3.INF and Game.is_wet() and not main.get("_on_trip") == true:
		return true
	return h >= 21.0 or h < 6.0 or p == null or not p.visible or main.get("_on_trip") == true or main.get("_sleeping") == true


func hit(p: Vector3) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < 0.3


func _float_icon(icon: String, rise := 0.5) -> void:
	var s := Sprite3D.new()
	s.texture = load("res://ui/icons/%s.png" % icon)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.004
	s.no_depth_test = true
	s.position = position + Vector3(0, 0.55, 0)
	get_parent().add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "position:y", s.position.y + rise, 0.9)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.tween_callback(s.queue_free)


## Dig something up (once a day). Returns what it found, or {}.
func dig() -> Dictionary:
	var got := Game.pet_dig(_rng)
	if got.is_empty():
		return got
	_dig_t = 1.6
	_state = "idle"
	var nm := str(Game.pet.get("name", "Your pet"))
	if got.id == "coins":
		Game.toast.emit("%s dug up an old coin purse: +%d" % [nm, int(got.n)], "coin")
	else:
		Game.toast.emit("%s dug up %s%s!" % [nm, "" if int(got.n) == 1 else "%d " % int(got.n), Game.item_name(got.id).to_lower()], "heart")
	return got


func pat() -> void:
	var before := Game.pet_love()
	var love := Game.pet_pat()
	if love > before:
		Game.toast.emit("%s: %s" % [str(Game.pet.get("name", "")), "♥".repeat(love) + "♡".repeat(Game.PET_LOVE_MAX - love)], "heart")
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


## build-9a: the nearest spot clear of the tile at `work` that's still close to the farmer at
## `pp` (else it would trot straight back over the tile to catch up).
func _beside(work: Vector3, pp: Vector3) -> Vector3:
	var best := work + Vector3(0.75, 0, 0)
	var best_d := INF
	for k in 12:
		var q := work + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * 0.75
		var d := Vector2(q.x - pp.x, q.z - pp.z).length()
		var cost := Vector2(q.x - position.x, q.z - position.z).length() + maxf(0.0, 0.45 - d) * 6.0 + maxf(0.0, d - 1.3) * 6.0
		if cost < best_d:
			best_d = cost
			best = q
	return best


func _process(delta: float) -> void:
	_t += delta
	if (_bowl == null or Engine.get_process_frames() % 30 == 0) and is_inside_tree() and main:
		refresh_bowl()
	# build-8v: a trick: stand still and show it.
	if _trick_t > 0.0:
		_trick_t -= delta
		_show_trick(delta)
		if _trick_t <= 0.0:
			trick = ""
			_body.rotation = Vector3.ZERO
			_body.position.y = 0.0
		return
	var target := position
	var trip: bool = main.get("_on_trip") == true
	if trip:
		_away = true
	var sun_nap := false
	if _napping():
		_state = "nap"
		target = _porch()
	else:
		var pp: Vector3 = main.player.global_position
		var d := Vector2(pp.x - position.x, pp.z - position.z).length()
		if _state == "nap":
			_state = "idle"
		# Back from town: run up with a heart.
		if _away:
			_away = false
			_greet_t = 2.5
		var fishing: bool = main.get("fishing") != null and main.fishing.get("state") != null and str(main.fishing.state) != ""
		var near := 0.55 if fishing else 0.9
		if _greet_t > 0.0:
			_greet_t -= delta
			_state = "follow"
			near = 0.5
			if d < 0.7 and _heart_t <= 0.0:
				_heart_t = 1.2
				_float_icon("heart")
				_greet_t = 0.0
		elif d > (1.0 if fishing else 1.6):
			_state = "follow"
		elif d < (0.7 if fishing else 1.0) and _state == "follow":
			_state = "idle"
		if _state == "follow":
			var side := Vector3(position.x - pp.x, 0, position.z - pp.z).normalized()
			target = pp + side * near
		# build-8v: fetch: out to the stick, then back with it.
		if fetch_state == "out":
			_state = "follow"
			target = _fetch_at
			if Vector2(_fetch_at.x - position.x, _fetch_at.z - position.z).length() < 0.15:
				fetch_state = "back"
		elif fetch_state == "back":
			_state = "follow"
			target = pp + Vector3(position.x - pp.x, 0, position.z - pp.z).normalized() * 0.45
			if _stick:
				_stick.position = position + Basis(Vector3.UP, rotation.y) * Vector3(0, 0.3, 0.26)
			if d < 0.6:
				fetch_state = ""
				_state = "idle"
				_heart_t = 1.2
				_float_icon("heart")
				if _stick:
					_stick.visible = false
		# build-8v: a full bowl: trot over and eat.
		elif _bowl and Game.pet_bowl_full() and int(Game.pet.get("ate_day", -1)) != Game.day and _eat_t <= 0.0:
			_state = "follow"
			target = _bowl.position + Vector3(-0.22, 0, 0)
			if Vector2(target.x - position.x, target.z - position.z).length() < 0.12:
				eat()
		if _eat_t > 0.0:
			_eat_t -= delta
			_state = "idle"
			target = position
		# build-9a (tester): it doesn't sit on the tile you're about to work.
		var work: Vector3 = main.pet_in_way(position) if main.has_method("pet_in_way") else Vector3.INF
		if work == Vector3.INF and _aside != Vector3.INF and Vector2(position.x - _aside_to.x, position.z - _aside_to.z).length() > 0.12:
			work = _aside # finish stepping off
		if work != _aside and work != Vector3.INF:
			_aside_to = _beside(work, pp)
		_aside = work
		if work != Vector3.INF and fetch_state == "" and _eat_t <= 0.0 and _dig_t <= 0.0:
			_state = "follow"
			target = _aside_to
		# Staying put at midday on a dry day: it lies down in the sun.
		var pv: Vector3 = main.player.velocity if "velocity" in main.player else Vector3.ZERO
		_still_t = _still_t + delta if pv.length() < 0.05 and _state == "idle" else 0.0
		var h := Game.hour()
		sun_nap = _still_t > 25.0 and h >= 11.0 and h < 16.0 and not Game.is_wet() and not fishing
		# Once a day it digs something up, at an hour of its choosing.
		if _dig_day != Game.day:
			_dig_day = Game.day
			_dig_at = _rng.randf_range(8.0, 16.0) if int(Game.pet.get("dug_day", -1)) != Game.day else 99.0
		if h >= _dig_at and _state == "idle" and _dig_t <= 0.0 and not fishing:
			if dig().is_empty():
				_dig_at = 99.0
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
	var asleep := (_state == "nap" and dist < 0.15) or sun_nap
	_body.position.y = (absf(sin(_phase)) * 0.025 if moving else 0.0) - (0.07 if asleep else 0.0)
	_body.rotation.x = 0.0 if moving or asleep else -0.25 # sitting
	_head.rotation.x = 0.5 if asleep else sin(_t * 1.3) * 0.08
	if _dig_t > 0.0:
		_dig_t -= delta
		_body.rotation.x = 0.35 # nose down, paws going
		_head.rotation.x = 0.7
		var kk := 0
		for leg in _legs:
			if kk % 2 == 1: # front paws, in turn
				leg.rotation.x = sin(_t * 26.0 + kk) * 0.9
			kk += 1
	var wag := 14.0 if _heart_t > 0.0 else (9.0 if not asleep else 1.0)
	_tail.rotation.z = sin(_t * wag) * (0.7 if not asleep else 0.1)
	_bubble.visible = asleep and not sun_nap
	if _heart_t > 0.0:
		_heart_t -= delta
	if _eat_t > 0.0:
		_body.rotation.x = 0.3
		_head.rotation.x = 0.8 + sin(_t * 12.0) * 0.1


func _show_trick(delta: float) -> void:
	var k := 1.0 - _trick_t / 2.2
	_tail.rotation.z = sin(_t * 14.0) * 0.7
	match trick:
		"sit":
			_body.rotation.x = -0.45
			_head.rotation.x = -0.2
		"roll":
			_body.rotation.z = k * TAU
			_body.position.y = 0.06 * sin(k * PI)
		"spin":
			rotation.y += delta * 9.0
		"paw":
			_body.rotation.x = -0.5
			if _legs.size() > 3:
				_legs[3].rotation.x = -1.4 + sin(_t * 10.0) * 0.2
		"dead":
			_body.rotation.z = minf(1.0, k * 3.0) * PI / 2.0
			_body.position.y = -0.05
