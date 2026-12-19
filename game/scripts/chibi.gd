extends Node3D
## The chibi farmer: one of four outfits, male or female. The model (assets/characters/
## chibi_<outfit>.glb, made in Blender) has pivots for the body, head, arms and legs; this
## script moves them: walk, run, idle breathing, blinking, tool swings, riding, and little
## moments (a stretch, wiping the brow, a yawn, a happy hop).

const OUTFITS := {"a": "Sprout", "b": "Haru", "c": "Mochi", "d": "Pip"}

var outfit := "a"
var gender := "m"
## "Idle", "Walk", "Run", "Interact" (set by the player script), plus "Ride" while mounted.
var state := "Idle"
var riding := false

var _root: Node3D
var _body: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _rest := {} # pivot -> rest position
var _eyes: Array[Node3D] = []
var _eye_rest := {}
var _shine: Array[Node3D] = []
var _t := 0.0
var _phase := 0.0
## build-7n: the tool motion this frame (ToolMotion channels, set by player.gd); empty = none.
var pose := {}
var _blink := 2.5
var _blink_t := 0.0
var _emote := ""
var _emote_t := 0.0
var _rng := RandomNumberGenerator.new()
## Standing still for a while: now and then a little moment of its own.
var _idle_t := 0.0
var _next_idle := 9.0
var _queued := ""

func setup(o: String, g: String) -> void:
	outfit = o if OUTFITS.has(o) else "a"
	gender = "f" if g == "f" else "m"
	var scene: PackedScene = load("res://assets/characters/chibi_%s.glb" % outfit)
	_root = scene.instantiate()
	add_child(_root)
	_body = _root.find_child("Pivot_Body_*", true, false)
	_head = _root.find_child("Pivot_Head_*", true, false)
	_arm_l = _root.find_child("Pivot_ArmL_*", true, false)
	_arm_r = _root.find_child("Pivot_ArmR_*", true, false)
	_leg_l = _root.find_child("Pivot_LegL_*", true, false)
	_leg_r = _root.find_child("Pivot_LegR_*", true, false)
	for p in [_body, _head, _arm_l, _arm_r, _leg_l, _leg_r]:
		if p:
			_rest[p] = p.position
	var hm: Node3D = _root.find_child("Hair_M_*", true, false)
	var hf: Node3D = _root.find_child("Hair_F_*", true, false)
	if hm:
		hm.visible = gender == "m"
	if hf:
		hf.visible = gender == "f"
	_fit_hat()
	for mi in _root.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if "_eye" in n and not "_eyearc" in n:
			_eyes.append(mi)
			_eye_rest[mi] = mi.scale
		elif "_hl" in n:
			_shine.append(mi)
		_style(mi as MeshInstance3D)
	_rng.randomize()


## From the game's camera, looking down, a wide brim hid the face. Brimmed hats (Sprout's
## straw hat, Haru's kasa, Pip's rain hat) get a narrower brim and sit tipped back a little.
const HAT_FIT := {"a": [0.8, -0.2], "b": [0.82, -0.12], "d": [0.86, -0.16]} # brim scale, tilt
func _fit_hat() -> void:
	if not HAT_FIT.has(outfit) or _head == null:
		return
	var parts: Array[Node3D] = []
	for mi in _head.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).to_lower()
		if ("brim" in n or "crown" in n or "kasa" in n or "seam" in n) and not "hair" in String(mi.get_parent().name).to_lower():
			parts.append(mi)
	if parts.is_empty():
		return
	# The hat's middle (in the head's space), and a hinge at the back of the crown.
	var mid := Vector3.ZERO
	for mi in parts:
		mid += _in_head(mi).origin
	mid /= parts.size()
	var hat := Node3D.new()
	hat.name = "HatPivot"
	hat.position = Vector3(mid.x, mid.y - 0.05, mid.z - 0.3)
	_head.add_child(hat)
	var k: float = HAT_FIT[outfit][0]
	for mi in parts:
		var xf := _in_head(mi)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		hat.add_child(mi)
		mi.transform = Transform3D(Basis(), -hat.position) * xf
		var n := String(mi.name).to_lower()
		if "brim" in n or n.ends_with("kasa") or "kasarim" in n:
			# Narrower, about the hat's own centre line.
			var o := mi.position
			mi.transform = Transform3D(Basis.from_scale(Vector3(k, 1.0, k)), Vector3(mid.x - hat.position.x, 0, mid.z - hat.position.z) * (1.0 - k)) * mi.transform
			mi.position.y = o.y
	hat.rotation.x = HAT_FIT[outfit][1]


# ---------- build-8w: weather clothes (Marlon picked it with the farmer's personality) ----------
## "" (the outfit as is), "rain" (yellow slicker and sou'wester) or "cold" (knit sweater, scarf
## and a bobble hat). Drawn over the outfit; the outfit's own hat hides while one is on.
var wear := ""
var _wear_nodes: Array[Node3D] = []
var _hat_parts: Array[Node3D] = []


func set_wear(kind: String) -> void:
	if kind == wear or _body == null or _head == null:
		return
	wear = kind
	for n in _wear_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_wear_nodes.clear()
	if _hat_parts.is_empty():
		for mi in _head.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name).to_lower()
			if "brim" in nm or "crown" in nm or "kasa" in nm or "seam" in nm or "hat" in nm or "band" in nm:
				_hat_parts.append(mi)
	for h in _hat_parts:
		h.visible = kind == ""
	if kind == "":
		return
	# Measure the farmer only: not a tool in hand (a fishing rod made a giant sleeve), a carried load or anything else added at runtime.
	var torso := _local_box(_body, [_head, _arm_l, _arm_r, _leg_l, _leg_r] + _extras(_body))
	var head := _local_box(_head, _hat_parts + _extras(_head))
	var coat_c := Color("f2c230") if kind == "rain" else Color("b8473a")
	var hat_c := Color("f2c230") if kind == "rain" else Color("3d6fd1")
	# The coat: a rounded shell a little bigger than the torso.
	var coat := MeshInstance3D.new()
	var cm := CylinderMesh.new() # a slicker / sweater: narrower at the shoulders
	cm.top_radius = torso.size.x * 0.4
	cm.bottom_radius = torso.size.x * 0.53
	cm.height = torso.size.y * 0.92
	cm.radial_segments = 20
	coat.mesh = cm
	coat.material_override = _wear_mat(coat_c, 0.45 if kind == "rain" else 0.9)
	coat.position = torso.get_center() + Vector3(0, -torso.size.y * 0.02, 0)
	coat.scale = Vector3(1.0, 1.0, torso.size.z / maxf(0.001, torso.size.x) * 1.05)
	_body.add_child(coat)
	_wear_nodes.append(coat)
	# Sleeves on the arms.
	for arm in [_arm_l, _arm_r]:
		if arm == null:
			continue
		var ab := _local_box(arm, _extras(arm))
		var sl := MeshInstance3D.new()
		var sm := CapsuleMesh.new()
		sm.radius = maxf(ab.size.x, ab.size.z) * 0.6
		sm.height = maxf(ab.size.y * 0.75, sm.radius * 2.0 + 0.01)
		sl.mesh = sm
		sl.material_override = coat.material_override
		sl.position = ab.get_center() + Vector3(0, ab.size.y * 0.12, 0)
		arm.add_child(sl)
		_wear_nodes.append(sl)
	# The hat: a dome on top of the head (+ a wide back brim for rain, a bobble for cold).
	var r := minf(head.size.x, head.size.z) * 0.44
	var top := head.position.y + head.size.y
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = r
	dm.height = r * 2.0
	dome.mesh = dm
	dome.material_override = _wear_mat(hat_c, 0.5)
	# A flattened cap over the top of the head.
	dome.scale = Vector3(1.05, 0.62, 1.05)
	dome.position = Vector3(head.get_center().x, top - r * 0.5, head.get_center().z)
	_head.add_child(dome)
	_wear_nodes.append(dome)
	if kind == "rain":
		var brim := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = r * 1.35
		bm.bottom_radius = r * 1.45
		bm.height = r * 0.08
		brim.mesh = bm
		brim.material_override = dome.material_override
		brim.position = dome.position + Vector3(0, -r * 0.12, -r * 0.12)
		brim.rotation.x = 0.18
		_head.add_child(brim)
		_wear_nodes.append(brim)
	else:
		var bob := MeshInstance3D.new()
		var sb := SphereMesh.new()
		sb.radius = r * 0.28
		sb.height = r * 0.56
		bob.mesh = sb
		bob.material_override = _wear_mat(Color("f6f2ea"), 0.9)
		bob.position = dome.position + Vector3(0, r * 0.5, 0)
		_head.add_child(bob)
		_wear_nodes.append(bob)
		# Scarf: a ring round the neck.
		var sc := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = cm.top_radius * 0.7
		tm.outer_radius = cm.top_radius * 1.15
		sc.mesh = tm
		sc.material_override = _wear_mat(Color("f6f2ea"), 0.9)
		sc.position = Vector3(torso.get_center().x, torso.position.y + torso.size.y * 0.95, torso.get_center().z)
		sc.scale = Vector3(1.0, 0.55, 1.0)
		_body.add_child(sc)
		_wear_nodes.append(sc)


## Children of a pivot that aren't part of the chibi model (its parts are CH_*, Hair_*, Pivot_*).
func _extras(pivot: Node3D) -> Array:
	var out := []
	for c in pivot.get_children():
		var nm := String(c.name)
		if not (nm.begins_with("CH_") or nm.begins_with("Hair_") or nm.begins_with("Pivot_")):
			out.append(c)
	return out


func _wear_mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## The meshes under pivot (not under any skipped node) as one box in pivot space.
func _local_box(pivot: Node3D, skip: Array) -> AABB:
	var out := AABB()
	var first := true
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		var inside_skip := false
		var xf := Transform3D()
		var n: Node = mi
		while n != null and n != pivot:
			if n in skip:
				inside_skip = true
				break
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		if inside_skip or mi in _wear_nodes or not (mi as MeshInstance3D).is_visible_in_tree():
			continue
		var b: AABB = xf * (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out if not first else AABB(Vector3(-0.1, 0, -0.1), Vector3(0.2, 0.3, 0.2))


## A node's transform in the head pivot's space (works before we're in the scene tree).
func _in_head(n: Node3D) -> Transform3D:
	var t := Transform3D()
	var c: Node = n
	while c != null and c != _head:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## Outlines are flat (no light on them); everything else gets a soft, slightly toony look.
static func _style(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for si in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(si) as BaseMaterial3D
		if m == null:
			continue
		if m.resource_name == "CH_outline":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_BACK
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif m.resource_name.begins_with("CH_white"):
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			m.roughness = maxf(m.roughness, 0.55)
			m.rim_enabled = true
			m.rim = 0.25
			m.rim_tint = 0.6


## A tool motion starts (player.gd drives `pose` through it).
func action() -> void:
	_emote = ""


## Little moments: "stretch", "wipe", "yawn", "happy", and (build-8o) "shiver", "sigh". `queue`: play it as soon as the
## farmer stands still (e.g. a happy hop after a big harvest).
func emote(kind: String, queue := false) -> void:
	if not pose.is_empty() or state in ["Walk", "Run"]:
		if queue:
			_queued = kind
		return
	_emote = kind
	_emote_t = {"stretch": 1.6, "wipe": 1.2, "yawn": 1.8, "happy": 0.9, "wave": 1.5, "shiver": 1.4, "sigh": 1.6}.get(kind, 1.0)


func is_emoting() -> bool:
	return _emote != ""


func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta
	var moving := state in ["Walk", "Run"] and not riding
	var run := state == "Run"
	if moving:
		_phase += delta * (13.0 if run else 9.5)
		_emote = ""
	# Defaults this frame (then each state adds to them).
	var leg := 0.0
	var arm_l := 0.0
	var arm_r := 0.0
	var arm_l_side := 0.0
	var arm_r_side := 0.0
	var lean := 0.0
	var bob := 0.0
	var head_x := 0.0
	var head_z := sin(_t * 0.8) * 0.035
	var twist := 0.0
	var crouch := 0.0
	var snap := 0.35 # how fast the pivots follow (quicker during a tool motion)
	var breathe := 1.0 + sin(_t * 2.2) * 0.012
	if riding:
		leg = -1.25
		arm_l = -0.6
		arm_r = -0.6
		bob = absf(sin(_t * 9.0)) * 0.03
	elif moving:
		var s := sin(_phase)
		leg = s * (0.75 if run else 0.55)
		arm_l = -s * (0.7 if run else 0.5)
		arm_r = s * (0.7 if run else 0.5)
		lean = 0.16 if run else 0.06
		bob = absf(cos(_phase)) * (0.05 if run else 0.035)
		head_z = sin(_phase) * 0.04
	if not pose.is_empty() and not riding:
		arm_r = pose.ar
		arm_l = pose.al
		arm_r_side = pose.ars
		arm_l_side = pose.als
		lean = pose.lean
		twist = pose.twist
		crouch = pose.crouch
		head_x = pose.head
		snap = 0.7
	if pose.is_empty() and _emote != "":
		_emote_t -= delta
		var e := _emote
		if _emote_t <= 0.0:
			_emote = ""
		match e:
			"stretch":
				arm_l = -2.8
				arm_r = -2.8
				arm_l_side = -0.25
				arm_r_side = 0.25
				lean = -0.12
				head_x = -0.2
				breathe = 1.04
			"wipe":
				arm_r = -2.2 + sin(_t * 10.0) * 0.12
				arm_r_side = -0.5
				head_x = 0.1
			"yawn":
				arm_l = -2.5
				arm_r = -0.4
				arm_l_side = 0.4
				head_x = -0.25
				breathe = 1.05
			"wave":
				arm_r = -2.7
				arm_r_side = 0.35 + sin(_t * 12.0) * 0.35
				head_z = 0.08
			"shiver":
				arm_l = -0.9
				arm_r = -0.9
				arm_l_side = 0.55
				arm_r_side = -0.55
				twist = sin(_t * 40.0) * 0.06
				crouch = 0.02
			"sigh":
				lean = 0.12
				head_x = 0.3
				breathe = 1.0 + sin(clampf(_emote_t / 1.6, 0.0, 1.0) * PI) * 0.05
				arm_l_side = 0.1
				arm_r_side = -0.1
			"happy":
				bob = absf(sin(_emote_t * 10.0)) * 0.12
				arm_l = -2.6
				arm_r = -2.6
				arm_l_side = -0.5
				arm_r_side = 0.5
	_set_x(_leg_l, leg)
	_set_x(_leg_r, -leg if not riding else leg)
	_set_x(_arm_l, arm_l, arm_l_side, snap)
	_set_x(_arm_r, arm_r, arm_r_side, snap)
	if _body:
		_body.rotation.x = lerpf(_body.rotation.x, lean, minf(1.0, delta * (24.0 if snap > 0.5 else 10.0)))
		_body.rotation.y = lerpf(_body.rotation.y, twist, minf(1.0, delta * 18.0))
		_body.position = _rest[_body] + Vector3(0, bob - crouch, 0)
		_body.scale = Vector3(1.0, breathe, 1.0)
	if _head:
		_head.rotation.x = lerpf(_head.rotation.x, head_x, minf(1.0, delta * 8.0))
		_head.rotation.z = head_z
	_update_blink(delta)
	_update_idle(delta)


func _update_idle(delta: float) -> void:
	var still := state == "Idle" and not riding and pose.is_empty() and _emote == ""
	if not still:
		_idle_t = 0.0
		return
	if _queued != "":
		var q := _queued
		_queued = ""
		emote(q)
		return
	_idle_t += delta
	if _idle_t < _next_idle:
		return
	_idle_t = 0.0
	_next_idle = _rng.randf_range(8.0, 16.0)
	var h := Game.hour()
	if h >= 21.0 or h < 6.0:
		emote("yawn")
	elif Game.season() == "winter" or Game.weather in ["snow", "storm"]:
		emote("shiver" if _rng.randf() < 0.6 else "stretch")
	elif Game.energy < Game.max_energy() * 0.3 or (Game.season() == "summer" and h >= 11.0 and h < 16.0):
		emote("wipe")
	else:
		emote("stretch" if _rng.randf() < 0.7 else "happy")


func _set_x(p: Node3D, x: float, z := 0.0, snap := 0.35) -> void:
	if p == null:
		return
	p.rotation.x = lerpf(p.rotation.x, x, snap)
	p.rotation.z = lerpf(p.rotation.z, z, snap)


func _update_blink(delta: float) -> void:
	if _eyes.is_empty():
		return
	if _blink_t > 0.0:
		_blink_t -= delta
		if _blink_t <= 0.0:
			for e in _eyes:
				e.scale = _eye_rest[e]
			for h in _shine:
				h.visible = true
		return
	_blink -= delta
	var sleepy := _emote == "yawn"
	if _blink <= 0.0 or sleepy:
		_blink = _rng.randf_range(2.0, 5.0)
		_blink_t = 0.4 if sleepy else 0.12
		for e in _eyes:
			var r: Vector3 = _eye_rest[e]
			e.scale = Vector3(r.x, r.y * 0.12, r.z)
		for h in _shine:
			h.visible = false
