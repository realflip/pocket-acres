extends CharacterBody3D
## The farmer. Walks relative to the isometric camera (W = up the screen).

const WALK_SPEED := 3.0
const RUN_SPEED := 5.0
const GRAVITY := 20.0
const TURN_SPEED := 12.0
const MODEL_SCALE := 0.62

# Isometric camera looks from +X,+Z toward -X,-Z, so "up the screen" on the ground is (-1, 0, -1).
const SCREEN_UP := Vector3(-0.70710678, 0.0, -0.70710678)
const SCREEN_RIGHT := Vector3(0.70710678, 0.0, -0.70710678)

var model: Node3D
var anim: AnimationPlayer
var _current_anim := ""
var _action_lock := 0.0
var input_enabled := true

## Auto-walk (click-to-move). Cancelled by any manual movement.
signal manual_move
var auto_target := Vector3.INF
var auto_stop := 0.6
var _stuck_time := 0.0
var _last_dist := INF


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.1
	shape.shape = capsule
	shape.position.y = 0.55
	add_child(shape)

	model = load("res://assets/characters/Farmer_m.gltf").instantiate()
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		if anim.has_animation("Interact"):
			anim.get_animation("Interact").loop_mode = Animation.LOOP_NONE
		for n in ["Idle", "Walk", "Run"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("Idle")


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if input_enabled and _action_lock <= 0.0:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_action_lock = maxf(0.0, _action_lock - delta)
	var dir := SCREEN_RIGHT * input.x + SCREEN_UP * -input.y
	var running := Input.is_action_pressed("run")
	if input.length() > 0.1 and is_auto_walking():
		stop_walking()
		manual_move.emit()
	elif is_auto_walking() and _action_lock <= 0.0 and input_enabled:
		var to := auto_target - global_position
		to.y = 0.0
		var dist := to.length()
		if dist <= auto_stop:
			stop_walking()
		else:
			dir = to / dist
			running = dist > 3.0
			_stuck_time = _stuck_time + delta if dist > _last_dist - 0.002 else 0.0
			_last_dist = dist
			if _stuck_time > 0.6:
				stop_walking()
	var speed := RUN_SPEED if running else WALK_SPEED

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), TURN_SPEED * delta)
		_play("Run" if running else "Walk")
	elif _action_lock <= 0.0:
		_play("Idle")


## Plays the tool/interact animation and briefly roots the farmer in place.
func do_action(face_point: Vector3 = Vector3.INF) -> void:
	if face_point != Vector3.INF:
		var d := face_point - global_position
		if Vector2(d.x, d.z).length() > 0.05:
			model.rotation.y = atan2(d.x, d.z)
	_action_lock = 0.35
	_current_anim = ""
	_play("Interact")


func face_toward(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		model.rotation.y = atan2(d.x, d.z)


func walk_to(p: Vector3, stop_distance: float = 0.6) -> void:
	auto_target = p
	auto_stop = stop_distance
	_stuck_time = 0.0
	_last_dist = INF


func stop_walking() -> void:
	auto_target = Vector3.INF


func is_auto_walking() -> bool:
	return auto_target != Vector3.INF


func flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Ground position of the tile the farmer is facing (used by tools next milestone).
func facing_point(distance: float = 0.6) -> Vector3:
	var fwd := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	return global_position + fwd * distance


func _play(name: String) -> void:
	if anim == null or name == _current_anim or not anim.has_animation(name):
		return
	_current_anim = name
	anim.play(name, 0.15)
