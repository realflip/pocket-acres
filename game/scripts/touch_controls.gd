extends CanvasLayer
## On-screen controls for phones/tablets: virtual joystick (bottom-left), USE + CART
## buttons (bottom-right), zoom buttons, and two-finger pinch zoom.
## Turns on automatically on touch screens; force it on a PC with:  -- --touch
## Taps on the world still work as clicks (Godot turns the first finger into a mouse);
## long-press + drag selects many tiles (handled in main.gd).

const STICK_RADIUS := 110.0
const DEADZONE := 0.2

var main: Node
var enabled := false
var stick_base: TextureRect
var stick_knob: TextureRect
var buttons := {} # name -> TextureRect
var _root: Control
var _stick_finger := -1
var _fingers := {} # finger index -> position (fingers not on the stick / buttons)
var _pinch_dist := 0.0
var _stick_vec := Vector2.ZERO


func _ready() -> void:
	layer = 12
	enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or "--touch" in OS.get_cmdline_user_args()
	visible = enabled
	if not enabled:
		set_process_input(false)
		return
	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	stick_base = _tex("touch_stick_base", Vector2(300, 300))
	stick_base.anchor_top = 1.0
	stick_base.anchor_bottom = 1.0
	stick_base.offset_left = 40
	stick_base.offset_top = -340
	stick_base.offset_right = 340
	stick_base.offset_bottom = -40
	_root.add_child(stick_base)
	stick_knob = _tex("touch_stick_knob", Vector2(130, 130))
	stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_base.add_child(stick_knob)
	_center_knob()

	_button("use", "touch_use", Vector2(-230, -250), 180)
	_button("barrow", "touch_barrow", Vector2(-420, -190), 140)
	_button("zoom_in", "touch_zoom_in", Vector2(-130, 300), 96)
	_button("zoom_out", "touch_zoom_out", Vector2(-130, 410), 96)


func _tex(name: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://ui/icons/%s.png" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	t.size = size
	# STOP so the emulated mouse click from this finger doesn't also hit the world.
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	return t


## pos is the top-left offset from the bottom-right (or top-right for y > 0) corner.
func _button(name: String, icon: String, pos: Vector2, size: float) -> void:
	var b := _tex(icon, Vector2(size, size))
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	var from_top := pos.y > 0
	b.anchor_top = 0.0 if from_top else 1.0
	b.anchor_bottom = b.anchor_top
	b.offset_left = pos.x
	b.offset_right = pos.x + size
	b.offset_top = pos.y
	b.offset_bottom = pos.y + size
	b.pivot_offset = Vector2(size, size) * 0.5
	_root.add_child(b)
	buttons[name] = b


func _center_knob() -> void:
	stick_knob.position = stick_base.size * 0.5 - stick_knob.size * 0.5 + _stick_vec * STICK_RADIUS


# ---------- input ----------
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _stick_finger == -1 and _stick_hit(event.position):
				_stick_finger = event.index
				_update_stick(event.position)
				get_viewport().set_input_as_handled()
				return
			for n in buttons:
				if (buttons[n] as Control).get_global_rect().has_point(event.position):
					_press(n)
					get_viewport().set_input_as_handled()
					return
			_fingers[event.index] = event.position
			if _fingers.size() == 2:
				_pinch_dist = _two_finger_dist()
				if main:
					main.cancel_touch()
		else:
			if event.index == _stick_finger:
				_stick_finger = -1
				_set_stick(Vector2.ZERO)
				get_viewport().set_input_as_handled()
				return
			_fingers.erase(event.index)
			_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			_update_stick(event.position)
			get_viewport().set_input_as_handled()
		elif _fingers.has(event.index):
			_fingers[event.index] = event.position
			if _fingers.size() == 2 and _pinch_dist > 0.0 and main:
				var d := _two_finger_dist()
				main.camera.zoom = clampf(main.camera.zoom * _pinch_dist / maxf(d, 1.0), main.camera.min_zoom, main.camera.max_zoom)
				_pinch_dist = d


func _stick_hit(p: Vector2) -> bool:
	var r := stick_base.get_global_rect()
	return r.grow(40).has_point(p)


func _update_stick(p: Vector2) -> void:
	var c := stick_base.get_global_rect().get_center()
	var v := (p - c) / STICK_RADIUS
	if v.length() > 1.0:
		v = v.normalized()
	_set_stick(v)


func _set_stick(v: Vector2) -> void:
	_stick_vec = v
	var x := v.x if absf(v.x) > DEADZONE else 0.0
	var y := v.y if absf(v.y) > DEADZONE else 0.0
	_axis("move_right", maxf(x, 0.0))
	_axis("move_left", maxf(-x, 0.0))
	_axis("move_down", maxf(y, 0.0))
	_axis("move_up", maxf(-y, 0.0))
	_center_knob()


func _axis(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _two_finger_dist() -> float:
	var pts: Array = _fingers.values()
	return (pts[0] as Vector2).distance_to(pts[1])


func _press(name: String) -> void:
	var b: Control = buttons[name]
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(0.88, 0.88), 0.05)
	tw.tween_property(b, "scale", Vector2.ONE, 0.1)
	match name:
		"use", "barrow":
			for pressed in [true, false]:
				var ev := InputEventAction.new()
				ev.action = name
				ev.pressed = pressed
				Input.parse_input_event(ev)
		"zoom_in":
			main.camera.zoom = clampf(main.camera.zoom - 1.2, main.camera.min_zoom, main.camera.max_zoom)
		"zoom_out":
			main.camera.zoom = clampf(main.camera.zoom + 1.2, main.camera.min_zoom, main.camera.max_zoom)
