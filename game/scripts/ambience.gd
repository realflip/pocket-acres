extends Node3D
## Things that make the farm feel alive without you doing anything:
## cloud shadows drifting over the land, wind in the trees and crops, butterflies by day,
## fireflies on summer nights, birds on the fences (they fly off when you come close),
## chimney smoke, windows lit at dusk, puddles after rain, cherry petals in spring and
## falling leaves in autumn, a snowman in winter, and the miniature (tilt-shift) blur.

var main: Node3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()

# clouds
var _clouds: Array[Decal] = []
# wind
var _sway_scan := 0.0
var _swayers: Array[Node3D] = []
# critters
var _butterflies: Array[Dictionary] = []
var _fireflies: Array[Dictionary] = []
var _ff_mats: Array[StandardMaterial3D] = []
var _birds: Array[Dictionary] = []
# chimneys, windows
var _smoke := {} # Marker3D -> CPUParticles3D
var _smoke_scan := 0.0
var _window_mats: Array[BaseMaterial3D] = []
# puddles
var _puddles: Array[Decal] = []
var _wet_from_yesterday := false
var _last_weather := ""
# seasonal bits
var _petals: CPUParticles3D
var _leaves: CPUParticles3D
var _snowman: Node3D
# miniature blur
var _attrs: CameraAttributesPractical

const LAND := 24.0


func setup(m: Node3D) -> void:
	main = m
	_rng.randomize()
	_make_clouds()
	_make_butterflies()
	_make_fireflies()
	_make_birds()
	_make_seasonal()
	_make_puddles()
	_scan_windows()
	_attrs = CameraAttributesPractical.new()
	main.camera.attributes = _attrs
	_last_weather = Game.weather
	Game.day_started.connect(_on_new_day)
	_on_new_day(Game.day)


func _on_new_day(_d: int) -> void:
	_wet_from_yesterday = _last_weather in ["rain", "storm"]
	_last_weather = Game.weather
	_place_puddles()
	_place_snowman()


# ---------- helpers ----------
func _is_blank() -> bool:
	return Game.is_blank()


## A random spot on the land (your own land on a blank farm), at ground level.
func _random_ground(margin := 0.5) -> Vector3:
	if _is_blank():
		for i in 30:
			var t := Vector2i(_rng.randi_range(0, Game.LAND_SIZE - 1), _rng.randi_range(0, Game.LAND_SIZE - 1))
			if Game.owned(t):
				return Game.tile_world(t.x, t.y) + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
	return Vector3(_rng.randf_range(-7.0 + margin, 7.0 - margin), 0, _rng.randf_range(-7.0 + margin, 7.0 - margin))


func _daytime() -> bool:
	var h := Game.hour()
	return h >= 6.5 and h < 18.5


func _wet_weather() -> bool:
	return Game.weather in ["rain", "storm", "snow"]


func _unshaded(c: Color, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _lit(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


# ---------- clouds ----------
func _make_clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 1))
	g.set_offset(0, 0.52)
	g.set_offset(1, 0.72)
	tex.color_ramp = g
	for i in 3:
		var d := Decal.new()
		d.size = Vector3(16, 12, 16)
		d.texture_albedo = tex
		d.modulate = Color(0.25, 0.27, 0.35, 0.0)
		d.albedo_mix = 1.0
		d.upper_fade = 0.1
		d.lower_fade = 0.1
		d.position = Vector3(-14.0 + i * 12.0, 2.0, -6.0 + i * 7.0)
		d.rotation.y = i * 1.3
		add_child(d)
		_clouds.append(d)


func _update_clouds(delta: float) -> void:
	var want := 0.0
	if _daytime():
		want = {"sunny": 0.22, "cloudy": 0.32, "rain": 0.0, "storm": 0.0, "snow": 0.0}.get(Game.weather, 0.15)
	for d in _clouds:
		d.position += Vector3(0.22, 0, -0.12) * delta
		if d.position.x > 22.0:
			d.position.x = -22.0
		if d.position.z < -22.0:
			d.position.z = 22.0
		d.modulate.a = move_toward(d.modulate.a, want, delta * 0.1)
		d.visible = d.modulate.a > 0.01


# ---------- wind ----------
func _rescan_swayers() -> void:
	_swayers.clear()
	for n in get_tree().get_nodes_in_group("sway"):
		if n is Node3D and n.is_inside_tree():
			_swayers.append(n)
	for n in get_tree().get_nodes_in_group("sway_crop"):
		if n is Node3D and n.is_inside_tree():
			_swayers.append(n)


func _update_wind(delta: float) -> void:
	_sway_scan -= delta
	if _sway_scan <= 0.0:
		_sway_scan = 2.0
		_rescan_swayers()
	var strength: float = {"storm": 3.0, "rain": 1.8, "cloudy": 1.3}.get(Game.weather, 1.0)
	var gust := 0.6 + 0.4 * sin(_t * 0.37) * sin(_t * 0.23 + 1.0)
	for n in _swayers:
		if not is_instance_valid(n):
			continue
		if not n.has_meta("sway0"):
			n.set_meta("sway0", n.rotation)
			n.set_meta("sway_ph", n.global_position.x * 0.7 + n.global_position.z * 0.5)
		var base: Vector3 = n.get_meta("sway0")
		var ph: float = n.get_meta("sway_ph")
		var crop := n.is_in_group("sway_crop")
		var amp := (0.07 if crop else 0.025) * strength * gust
		var w := sin(_t * (2.6 if crop else 1.4) + ph)
		n.rotation = base + Vector3(w * amp * 0.6, 0, w * amp)


# ---------- butterflies ----------
func _make_butterflies() -> void:
	var cols := [Color("fff6e0"), Color("ffd94a"), Color("ffa24a"), Color("9cc8ff"), Color("ffb3d1")]
	for i in 7:
		var root := Node3D.new()
		var m := _unshaded(cols[i % cols.size()])
		var wings: Array[Node3D] = []
		for s in [-1, 1]:
			var piv := Node3D.new()
			root.add_child(piv)
			var w := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.09, 0.08)
			w.mesh = q
			w.material_override = m
			w.rotation.x = -PI / 2.0
			w.position = Vector3(s * 0.045, 0, 0)
			piv.add_child(w)
			wings.append(piv)
		var body := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.008
		cm.height = 0.06
		body.mesh = cm
		body.rotation.x = PI / 2.0
		body.material_override = _unshaded(Color("3a2a22"))
		root.add_child(body)
		add_child(root)
		root.position = _random_ground() + Vector3(0, 0.6, 0)
		_butterflies.append({"node": root, "wings": wings, "target": root.position, "speed": _rng.randf_range(0.5, 0.9), "ph": _rng.randf() * TAU})


func _update_butterflies(delta: float) -> void:
	var on := _daytime() and Game.season() != "winter" and not _wet_weather()
	for b in _butterflies:
		var n: Node3D = b.node
		n.visible = on
		if not on:
			continue
		var to: Vector3 = b.target - n.position
		if to.length() < 0.15:
			b.target = _random_ground() + Vector3(0, _rng.randf_range(0.3, 1.1), 0)
			to = b.target - n.position
		var flutter := Vector3(0, sin(_t * 6.0 + b.ph) * 0.25, 0)
		n.position += (to.normalized() * float(b.speed) + flutter) * delta
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), delta * 3.0)
		var flap := sin(_t * 22.0 + b.ph) * 1.1
		(b.wings[0] as Node3D).rotation.z = flap
		(b.wings[1] as Node3D).rotation.z = -flap


# ---------- fireflies ----------
func _make_fireflies() -> void:
	for k in 3:
		var m := _unshaded(Color(0.85, 1.0, 0.45, 1.0), true)
		m.emission_enabled = true
		m.emission = Color(0.8, 1.0, 0.35)
		m.emission_energy_multiplier = 3.0
		_ff_mats.append(m)
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 6
	sm.rings = 3
	for i in 30:
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = _ff_mats[i % 3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var home := _random_ground()
		mi.position = home + Vector3(0, 0.5, 0)
		_fireflies.append({"node": mi, "home": home, "ph": _rng.randf() * TAU})


func _update_fireflies(_delta: float) -> void:
	var h := Game.hour()
	var on := Game.season() == "summer" and (h >= 20.0 or h < 4.5) and not _wet_weather()
	for k in _ff_mats.size():
		_ff_mats[k].albedo_color.a = 0.35 + 0.65 * maxf(0.0, sin(_t * 2.2 + k * 2.1))
	for f in _fireflies:
		var n: MeshInstance3D = f.node
		n.visible = on
		if not on:
			continue
		var ph: float = f.ph
		n.position = (f.home as Vector3) + Vector3(sin(_t * 0.4 + ph) * 0.8, 0.45 + sin(_t * 0.9 + ph * 2.0) * 0.3, cos(_t * 0.33 + ph) * 0.8)


# ---------- birds ----------
func _bird_model() -> Node3D:
	var root := Node3D.new()
	var body_c: Color = [Color("8a5a3a"), Color("5a6a7a"), Color("b8743a")][_rng.randi() % 3]
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.06
	bm.height = 0.1
	body.mesh = bm
	body.scale = Vector3(1.0, 0.9, 1.3)
	body.position = Vector3(0, 0.06, 0)
	body.material_override = _lit(body_c)
	root.add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.04
	hm.height = 0.08
	head.mesh = hm
	head.position = Vector3(0, 0.12, 0.06)
	head.material_override = _lit(body_c.lightened(0.15))
	root.add_child(head)
	var beak := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.012
	cm.height = 0.04
	beak.mesh = cm
	beak.rotation.x = PI / 2.0
	beak.position = Vector3(0, 0.12, 0.11)
	beak.material_override = _lit(Color("f0b040"))
	root.add_child(beak)
	var belly := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.045
	em.height = 0.07
	belly.mesh = em
	belly.position = Vector3(0, 0.05, 0.03)
	belly.material_override = _lit(Color("f2e6d0"))
	root.add_child(belly)
	for s in [-1, 1]:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.1, 0.012, 0.07)
		w.mesh = wm
		w.position = Vector3(s * 0.06, 0.08, -0.01)
		w.material_override = _lit(body_c.darkened(0.2))
		w.name = "Wing%d" % (0 if s < 0 else 1)
		root.add_child(w)
	return root


## Fence-top spots birds can sit on.
func _perches() -> Array:
	if _is_blank() and main.world:
		var fp: Array = main.world.get("fence_posts") if main.world.get("fence_posts") != null else []
		if not fp.is_empty():
			return fp.map(func(p): return (p as Vector3) + Vector3(0, 0.68, 0))
	var out := []
	for i in 12:
		var a := i * TAU / 12.0
		out.append(Vector3(cos(a) * 8.5, 0.68, sin(a) * 8.5))
	return out


func _make_birds() -> void:
	for i in 5:
		var n := _bird_model()
		n.visible = false
		add_child(n)
		_birds.append({"node": n, "state": "away", "t": _rng.randf_range(1.0, 10.0), "vel": Vector3.ZERO, "peck": 0.0})


func _update_birds(delta: float) -> void:
	var on := _daytime() and not Game.weather in ["rain", "storm"]
	var pp: Vector3 = main.player.global_position if main.player else Vector3.INF
	for b in _birds:
		var n: Node3D = b.node
		match str(b.state):
			"away":
				n.visible = false
				b.t = float(b.t) - delta
				if b.t <= 0.0 and on:
					var ps := _perches()
					if ps.is_empty():
						continue
					var spot: Vector3 = ps[_rng.randi() % ps.size()]
					if spot.distance_to(pp) < 4.0:
						b.t = 3.0
						continue
					n.position = spot
					n.rotation.y = _rng.randf() * TAU
					n.visible = true
					b.state = "perched"
					b.t = _rng.randf_range(20.0, 60.0)
			"perched":
				b.t = float(b.t) - delta
				b.peck = float(b.peck) - delta
				if b.peck <= 0.0:
					b.peck = _rng.randf_range(0.8, 3.0)
					n.rotation.y += _rng.randf_range(-1.2, 1.2)
				var near_player := Vector2(n.position.x - pp.x, n.position.z - pp.z).length() < 2.0
				if near_player or b.t <= 0.0 or not on:
					b.state = "flying"
					var away := Vector3(n.position.x - pp.x, 0, n.position.z - pp.z).normalized()
					if away == Vector3.ZERO:
						away = Vector3(1, 0, 0)
					b.vel = away * 3.2 + Vector3(0, 2.2, 0)
					n.rotation.y = atan2(away.x, away.z)
					b.t = 2.5
					if near_player:
						Sfx.play("select", -22.0, 0.3)
			"flying":
				b.t = float(b.t) - delta
				n.position += (b.vel as Vector3) * delta
				var flap := sin(_t * 30.0) * 0.9
				var w0 := n.get_node_or_null("Wing0") as Node3D
				var w1 := n.get_node_or_null("Wing1") as Node3D
				if w0:
					w0.rotation.z = flap
				if w1:
					w1.rotation.z = -flap
				if b.t <= 0.0:
					b.state = "away"
					b.t = _rng.randf_range(15.0, 40.0)


# ---------- chimney smoke ----------
func _smoke_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 3.2
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 8
	sm.rings = 4
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.93, 0.95, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	p.direction = Vector3(0.25, 1, -0.15)
	p.spread = 12.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.45
	p.gravity = Vector3(0.12, 0.05, -0.06)
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.7))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _update_smoke(delta: float) -> void:
	_smoke_scan -= delta
	if _smoke_scan <= 0.0:
		_smoke_scan = 3.0
		for k in _smoke.keys():
			if not is_instance_valid(k):
				var old = _smoke[k]
				if is_instance_valid(old):
					old.queue_free()
				_smoke.erase(k)
		for mk in get_tree().root.find_children("ChimneyTop", "Marker3D", true, false):
			if not _smoke.has(mk):
				var np := _smoke_particles()
				mk.add_child(np)
				_smoke[mk] = np
	var h := Game.hour()
	var on := Game.season() == "winter" or (h >= 5.0 and h < 10.0) or (h >= 17.0 and h < 23.5)
	for k in _smoke:
		var p = _smoke[k]
		if is_instance_valid(p):
			# build-9e: the oven and the smokehouse smoke while they're working.
			p.emitting = bool(k.get_meta("job")) if is_instance_valid(k) and k.has_meta("job") else on


# ---------- lit windows ----------
func _scan_windows() -> void:
	_window_mats.clear()
	var glass: Variant = FarmPieces._mats.get("9fd3e8")
	if glass:
		_window_mats.append(glass)
	# The starter farm's model: anything called window / glass.
	if not _is_blank() and main.farm:
		for mi in main.farm.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for si in m3.mesh.get_surface_count():
				var m := m3.get_active_material(si) as BaseMaterial3D
				if m and (m.resource_name.to_lower().contains("window") or m.resource_name.to_lower().contains("glass")) and not m in _window_mats:
					_window_mats.append(m)


func _update_windows() -> void:
	if _window_mats.is_empty() or Engine.get_process_frames() % 120 == 0:
		_scan_windows()
	var h := Game.hour()
	var glow := 0.0
	if h >= 18.0:
		glow = clampf((h - 18.0) / 1.2, 0.0, 1.0)
	elif h < 6.5:
		glow = clampf((6.5 - h) / 1.0, 0.0, 1.0)
	if h >= 23.5 or (h >= 1.0 and h < 5.0):
		glow *= 0.35 # most lights out at night
	for m in _window_mats:
		m.emission_enabled = glow > 0.0
		m.emission = Color("ffcf7a")
		m.emission_energy_multiplier = glow * 1.6


# ---------- puddles ----------
func _make_puddles() -> void:
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(0.42, 0.5, 0.58, 0.75))
	g.set_color(1, Color(0.42, 0.5, 0.58, 0.0))
	g.add_point(0.7, Color(0.42, 0.5, 0.58, 0.6))
	gt.gradient = g
	var orm := GradientTexture2D.new()
	orm.width = 8
	orm.height = 8
	var og := Gradient.new()
	og.set_color(0, Color(1.0, 0.1, 0.0))
	og.set_color(1, Color(1.0, 0.1, 0.0))
	orm.gradient = og
	for i in 12:
		var d := Decal.new()
		d.texture_albedo = gt
		d.texture_orm = orm
		d.size = Vector3(1.0, 0.6, 0.7)
		d.visible = false
		add_child(d)
		_puddles.append(d)


func _place_puddles() -> void:
	for d in _puddles:
		var p := _random_ground()
		if _is_blank() and main.world:
			# Not on the field beds or under buildings: on grass and paths.
			for k in 10:
				var t := Game.world_tile(p)
				var occ: Dictionary = main.world.occupancy("", false)
				if not occ.get(t, "") in ["field", "house", "coop", "barn", "shed", "silo", "greenhouse", "stable", "mill", "pond"]:
					break
				p = _random_ground()
		d.position = p + Vector3(0, 0.1, 0)
		d.rotation.y = _rng.randf() * TAU
		var s := _rng.randf_range(0.6, 1.3)
		d.size = Vector3(s, 0.6, s * _rng.randf_range(0.5, 0.8))


func _update_puddles() -> void:
	var a := 0.0
	if Game.weather in ["rain", "storm"]:
		a = 1.0
	elif _wet_from_yesterday:
		a = clampf((12.0 - Game.hour()) / 5.0, 0.0, 1.0) # dry up by noon
	for d in _puddles:
		d.visible = a > 0.02
		d.modulate.a = a


# ---------- petals, leaves, snowman ----------
func _drift_particles(colors: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.05)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	p.material_override = m
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 0.5, 9)
	p.direction = Vector3(1, -0.3, -0.5)
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0.1, -0.22, -0.05)
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.angle_max = 360.0
	p.particle_flag_rotate_y = true
	var g := Gradient.new()
	g.set_color(0, colors[0])
	g.set_color(1, colors[colors.size() - 1])
	if colors.size() > 2:
		g.add_point(0.5, colors[1])
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _make_seasonal() -> void:
	_petals = _drift_particles([Color("ffd3e2"), Color("ffb7cf"), Color("fff0f4")])
	_leaves = _drift_particles([Color("e8892c"), Color("c25a24"), Color("f2c14e")])
	(_leaves.mesh as QuadMesh).size = Vector2(0.09, 0.07)


func _update_seasonal() -> void:
	var s := Game.season()
	var calm := not Game.weather in ["rain", "storm", "snow"]
	_petals.emitting = s == "spring" and calm
	_leaves.emitting = s == "autumn" and calm
	var f: Vector3 = main.camera._focus if main.camera else Vector3.ZERO
	for p in [_petals, _leaves]:
		p.global_position = Vector3(f.x, 3.2, f.z)


func _snowman_model() -> Node3D:
	var root := Node3D.new()
	root.name = "Snowman"
	var snow := _lit(Color("f6f8fb"))
	for k in 3:
		var r: float = [0.28, 0.2, 0.14][k]
		var y: float = [0.24, 0.62, 0.9][k]
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		mi.mesh = sm
		mi.position = Vector3(0, y, 0)
		mi.material_override = snow
		root.add_child(mi)
	var coal := _lit(Color("2a2624"))
	for s in [-1, 1]:
		var e := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.018
		em.height = 0.036
		e.mesh = em
		e.position = Vector3(s * 0.05, 0.94, 0.125)
		e.material_override = coal
		root.add_child(e)
	var nose := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.0
	nm.bottom_radius = 0.025
	nm.height = 0.13
	nose.mesh = nm
	nose.rotation.x = PI / 2.0
	nose.position = Vector3(0, 0.9, 0.19)
	nose.material_override = _lit(Color("f08a24"))
	root.add_child(nose)
	var scarf := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.13
	tm.outer_radius = 0.19
	scarf.mesh = tm
	scarf.position = Vector3(0, 0.78, 0)
	scarf.material_override = _lit(Color("c4483e"))
	root.add_child(scarf)
	var hat := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.09
	hm.bottom_radius = 0.1
	hm.height = 0.14
	hat.mesh = hm
	hat.position = Vector3(0, 1.08, 0)
	hat.material_override = coal
	root.add_child(hat)
	for s in [-1, 1]:
		var arm := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.01
		am.bottom_radius = 0.015
		am.height = 0.32
		arm.mesh = am
		arm.rotation.z = s * 1.0
		arm.position = Vector3(s * 0.28, 0.7, 0)
		arm.material_override = _lit(Color("7a4e2e"))
		root.add_child(arm)
	return root


func _place_snowman() -> void:
	var winter := Game.season() == "winter"
	if not winter:
		if _snowman:
			_snowman.queue_free()
			_snowman = null
		return
	if _snowman:
		return
	var spot := Vector3(2.0, 0, 3.5)
	if _is_blank() and main.world:
		var occ: Dictionary = main.world.occupancy()
		var door: Vector3 = main.house_door if main.get("house_door") != null else Vector3.ZERO
		var best := Vector3.INF
		for i in Game.LAND_SIZE:
			for j in Game.LAND_SIZE:
				var t := Vector2i(i, j)
				if not Game.owned(t) or occ.has(t) or t == Game.GATE:
					continue
				var w := Game.tile_world(i, j)
				var d := w.distance_to(door)
				if d > 1.8 and d < 4.5 and (best == Vector3.INF or d < best.distance_to(door)):
					best = w
		if best != Vector3.INF:
			spot = best
	_snowman = _snowman_model()
	_snowman.position = spot
	_snowman.rotation.y = 0.6
	add_child(_snowman)


## For the save comparison and tests: is there a snowman out?
func has_snowman() -> bool:
	return _snowman != null


# ---------- miniature blur ----------
func _update_blur() -> void:
	if _attrs == null or main.camera == null:
		return
	var on: bool = Settings.miniature
	_attrs.dof_blur_far_enabled = on
	_attrs.dof_blur_near_enabled = on
	if not on:
		return
	var cam: Camera3D = main.camera
	var d: float = cam.global_position.distance_to(cam._focus)
	var band: float = cam.size * 0.55
	_attrs.dof_blur_far_distance = d + band
	_attrs.dof_blur_far_transition = band * 1.5
	_attrs.dof_blur_near_distance = d - band
	_attrs.dof_blur_near_transition = band * 1.2
	_attrs.dof_blur_amount = 0.06


func _process(delta: float) -> void:
	_t += delta
	_update_clouds(delta)
	_update_wind(delta)
	_update_butterflies(delta)
	_update_fireflies(delta)
	_update_birds(delta)
	_update_smoke(delta)
	_update_windows()
	_update_puddles()
	_update_seasonal()
	_update_blur()
