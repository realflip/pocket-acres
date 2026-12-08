extends Camera3D
## Orthographic isometric camera that follows a target. Same angle as the Blender renders.

@export var target: Node3D
@export var zoom := 7.5
@export var min_zoom := 4.5
@export var max_zoom := 17.0
@export var follow_speed := 6.0
## Camera focus is kept inside the island so we never look into the void.
@export var bounds := Rect2(-6.5, -6.5, 13.0, 13.0)

const VIEW_DIR := Vector3(1.0, 1.05, 1.0)
const DISTANCE := 40.0

var _focus := Vector3.ZERO
## Temporary look-at (e.g. clicking a chore). Released by moving or clicking.
var _hold_point := Vector3.INF
var _hold_time := 0.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = zoom
	near = 0.1
	far = 200.0
	if target:
		_focus = target.global_position
	_place()


func _process(delta: float) -> void:
	if _hold_point != Vector3.INF:
		_hold_time -= delta
		var moving := Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.1
		if _hold_time <= 0.0 or moving:
			release()
	if _hold_point != Vector3.INF:
		_focus = _focus.lerp(_hold_point, 1.0 - exp(-4.0 * delta))
	elif target:
		var goal := target.global_position + Vector3(0, 0.5, 0)
		goal.x = clampf(goal.x, bounds.position.x, bounds.end.x)
		goal.z = clampf(goal.z, bounds.position.y, bounds.end.y)
		_focus = _focus.lerp(goal, 1.0 - exp(-follow_speed * delta))
	if Input.is_action_pressed("zoom_in"):
		zoom -= 6.0 * delta
	if Input.is_action_pressed("zoom_out"):
		zoom += 6.0 * delta
	zoom = clampf(zoom, min_zoom, max_zoom)
	size = lerpf(size, zoom, 1.0 - exp(-10.0 * delta))
	_place()


func focus_on(p: Vector3, seconds: float = 4.0) -> void:
	_hold_point = p + Vector3(0, 0.4, 0)
	_hold_time = seconds


func release() -> void:
	_hold_point = Vector3.INF


func _unhandled_input(event: InputEvent) -> void:
	# Mouse wheel zooms; hold Shift (or Ctrl) and scroll to pick tools instead.
	if event is InputEventMouseButton and event.pressed and not (event.shift_pressed or event.ctrl_pressed) \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom - 0.8, min_zoom, max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom + 0.8, min_zoom, max_zoom)
		get_viewport().set_input_as_handled()


func _place() -> void:
	global_position = _focus + VIEW_DIR.normalized() * DISTANCE
	look_at(_focus, Vector3.UP)
