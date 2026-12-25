class_name AnimalRig
extends Node3D
## build-9e: our own sheep and horse (tools/make_art.py: Body, Head, Tail, LegFL/FR/BL/BR as
## separate parts, each with its pivot at the joint). The legs move by how fast the animal is
## really going, so it works the same in the pen and under the farmer.

var act := "Idle" # "Eating" and "Idle_Headlow" put the head down
var stride := 0.3 # units walked per leg swing
var _head: Node3D
var _tail: Node3D
var _legs: Array = [] # [node, phase]
var _last := Vector3.INF
var _phase := 0.0
var _speed := 0.0
var _t := 0.0
var _graze := 0.0
var _low := 0.9 # how far the head goes down (radians)


## Load a model and colour it: material name -> [colour hex, roughness].
static func make(file: String, colours: Dictionary, low: float, stride_len: float) -> AnimalRig:
	var path := "res://assets/art/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	var rig := AnimalRig.new()
	var m := (load(path) as PackedScene).instantiate() as Node3D
	rig.add_child(m)
	var mats := {}
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			var nm: String = (src.resource_name if src else "").get_slice(".", 0)
			if not mats.has(nm):
				var c: Array = colours.get(nm, ["cccccc", 0.8])
				var sm := StandardMaterial3D.new()
				sm.albedo_color = Color(c[0])
				sm.roughness = c[1]
				mats[nm] = sm
			mi.set_surface_override_material(si, mats[nm])
	rig._head = m.find_child("Head", true, false)
	rig._tail = m.find_child("Tail", true, false)
	for l in [["LegFL", 0.0], ["LegBR", 0.0], ["LegFR", PI], ["LegBL", PI]]: # opposite pairs, like a trot
		var ln := m.find_child(l[0], true, false)
		if ln:
			rig._legs.append([ln, l[1]])
	rig._low = low
	rig.stride = stride_len
	rig._t = randf() * 10.0
	return rig


## Show or hide a part ("Saddle": only while you ride).
func part(name_: String, on: bool) -> void:
	var p := find_child(name_, true, false) as Node3D
	if p:
		p.visible = on


func _process(delta: float) -> void:
	_t += delta
	var p := global_position
	p.y = 0
	if _last != Vector3.INF and delta > 0.0:
		var step := p.distance_to(_last)
		if step > 1.0:
			step = 0.0 # (moved to a new spot, not walked)
		_speed = lerpf(_speed, step / delta, minf(1.0, delta * 10.0))
		_phase += step / maxf(0.05, stride) * PI
	_last = p
	var going := clampf(_speed / 0.35, 0.0, 1.0)
	var swing := going * (0.42 + 0.14 * clampf(_speed / 3.0, 0.0, 1.0))
	for l in _legs:
		(l[0] as Node3D).rotation.x = sin(_phase + l[1]) * swing
	_graze = move_toward(_graze, 1.0 if act in ["Eating", "Idle_Headlow"] and going < 0.2 else 0.0, delta * 1.3)
	if _head:
		var munch := sin(_t * 7.0) * 0.04 if act == "Eating" else 0.0
		_head.rotation.x = smoothstep(0.0, 1.0, _graze) * (_low + munch) + sin(_phase * 2.0) * 0.05 * going + sin(_t * 1.1) * 0.03
		_head.rotation.y = sin(_t * 0.43) * 0.16 * (1.0 - going) * (1.0 - _graze)
	if _tail:
		_tail.rotation.z = sin(_t * 2.3) * 0.14 + sin(_t * 6.1) * 0.12 * maxf(0.0, sin(_t * 0.37))
