class_name Vfx
## Small one-shot effects: dust puffs, water splashes, sparkles and floating "+1" text.
## All CPU particles so they run on the mobile renderer. Each effect frees itself.

static var _mats := {}
static var _shrink: Curve


static func _mat(unshaded: bool) -> StandardMaterial3D:
	var key := "u" if unshaded else "s"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.roughness = 1.0
		_mats[key] = m
	return _mats[key]


static func _curve() -> Curve:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0, 0.6))
		_shrink.add_point(Vector2(0.25, 1.0))
		_shrink.add_point(Vector2(1, 0.0))
	return _shrink


static func _ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c, 0.0))
	return g


static func _burst(parent: Node, pos: Vector3, color: Color, amount: int, size: float, life: float,
		speed: Vector2, gravity: float, spread: float = 60.0, unshaded: bool = false, box := Vector3.ZERO) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _mat(unshaded)
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _curve()
	p.color = color
	p.color_ramp = _ramp(color)
	if box != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = box
	# Place it before it joins the scene: particles moved after they start can flash a puff
	# at the middle of the world for a frame.
	if parent is Node3D and (parent as Node3D).is_inside_tree():
		p.position = (parent as Node3D).global_transform.affine_inverse() * pos
	else:
		p.position = pos
	p.emitting = false
	parent.add_child(p)
	p.global_position = pos
	p.restart()
	p.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)
	return p


## Brown soil puff (tilling, running).
static func dust(parent: Node, pos: Vector3, amount: int = 14, color := Color("b08458")) -> void:
	_burst(parent, pos + Vector3(0, 0.05, 0), color, amount, 0.07, 0.7, Vector2(0.8, 1.6), 2.5, 70.0, false, Vector3(0.15, 0.02, 0.15))


## Water droplets spraying onto a tile.
static func splash(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos + Vector3(0, 0.45, 0), Color("7cc4f0"), 18, 0.05, 0.6, Vector2(0.4, 1.0), 6.0, 35.0, true, Vector3(0.12, 0.02, 0.12))
	_burst(parent, pos + Vector3(0, 0.04, 0), Color(0.55, 0.78, 0.95, 0.8), 8, 0.06, 0.5, Vector2(0.3, 0.7), 3.0, 80.0, true)


## Little green bits when planting.
static func leaves(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos + Vector3(0, 0.08, 0), Color("8fd16a"), 10, 0.05, 0.6, Vector2(0.6, 1.1), 4.0, 50.0)
	dust(parent, pos, 5)


## Golden sparkles (harvest, collecting, chores done).
static func sparkle(parent: Node, pos: Vector3, color := Color("ffe27a"), amount: int = 16) -> void:
	_burst(parent, pos + Vector3(0, 0.25, 0), color, amount, 0.055, 0.9, Vector2(0.8, 1.8), 1.5, 80.0, true)


## Text that floats up and fades (e.g. "+1 Turnip").
static func float_text(parent: Node, pos: Vector3, text: String, color := Color("fff7e8"), size: int = 56) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.005
	l.font = UiKit.font(true)
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color("8a5a36")
	l.render_priority = 10
	l.outline_render_priority = 9
	parent.add_child(l)
	l.global_position = pos + Vector3(0, 0.6, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.7, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## build-8d: a calm "+n" pop-up: the item's icon and a short number that float up and fade
## (falls back to the "+1 Turnip" text when the item has no icon).
static func float_item(parent: Node, pos: Vector3, item: String, n: int = 1) -> void:
	var path := "res://ui/icons/%s.png" % item
	if not ResourceLoader.exists(path):
		float_text(parent, pos, "+%d %s" % [n, Game.item_name(item)])
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.6, 0)
	var ic := Sprite3D.new()
	ic.texture = load(path)
	ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ic.no_depth_test = true
	ic.shaded = false
	ic.pixel_size = 0.26 / 128.0
	ic.render_priority = 10
	ic.position.x = -0.13
	root.add_child(ic)
	var l := Label3D.new()
	l.text = "+%d" % n
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.0045
	l.font = UiKit.font(true)
	l.font_size = 48
	l.outline_size = 12
	l.modulate = Color("fff7e8")
	l.outline_modulate = Color("8a5a36")
	l.render_priority = 11
	l.outline_render_priority = 10
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.position.x = 0.02
	root.add_child(l)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "global_position:y", root.global_position.y + 0.6, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ic, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(root.queue_free)
