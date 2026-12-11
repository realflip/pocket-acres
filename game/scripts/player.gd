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
## The chibi farmer (null with the classic model). Game.look picks which.
var chibi: Node3D = null
var _heavy_walk := 0.0
const ChibiScript := preload("res://scripts/chibi.gd")
const CHIBI_SCALE := 0.64
var _current_anim := ""
var _action_lock := 0.0
var input_enabled := true
## The tractor you're driving (null on foot). It turns with you; you sit on its seat.
var ride: Node3D = null
const RIDE_SPEED := 1.3
var _ride_speed := RIDE_SPEED
var _ride_seat := Vector3(-0.25, 0.42, 0.0)
var _shape: CollisionShape3D

## Auto-walk (click-to-move). Cancelled by any manual movement.
signal manual_move
var auto_target := Vector3.INF
var auto_stop := 0.6
var _path: Array[Vector3] = []
var _final_stop := 0.6
var _detours := 0
var _detour_side := 1.0
var _stuck_time := 0.0
var _last_dist := INF
var _step_t := 0.0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	_shape = shape
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.1
	shape.shape = capsule
	shape.position.y = 0.55
	add_child(shape)

	_build_model()
	Game.look_changed.connect(_build_model)


## (Re)build the farmer's model from Game.look: the classic farmer or a chibi outfit.
func _build_model() -> void:
	var rot := 0.0
	var pos := Vector3.ZERO
	if model:
		rot = model.rotation.y
		pos = model.position
		model.queue_free()
	anim = null
	chibi = null
	_current_anim = ""
	var look: Dictionary = Game.look
	if str(look.get("outfit", "a")) == "classic":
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
	else:
		chibi = ChibiScript.new()
		chibi.name = "Chibi"
		chibi.setup(str(look.get("outfit", "a")), str(look.get("gender", "m")))
		chibi.scale = Vector3.ONE * CHIBI_SCALE
		model = chibi
		add_child(model)
	model.rotation.y = rot
	model.position = pos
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
			if _path.is_empty():
				stop_walking()
			else:
				_next_waypoint()
		else:
			dir = to / dist
			running = dist > 3.0
			_stuck_time = _stuck_time + delta if dist > _last_dist - 0.002 else 0.0
			_last_dist = dist
			if _stuck_time > 0.35:
				_try_detour(to / dist)
	var speed := RUN_SPEED if running else WALK_SPEED
	var heavy_by_hand: bool = not Game.barrow.held and not ride and Game.heavy_carried() > 0
	if Game.barrow.held:
		speed *= 0.85
	elif heavy_by_hand:
		speed *= 0.8
		# Lugging hay or a pumpkin by hand tires you as you walk.
		if dir != Vector3.ZERO:
			_heavy_walk += speed * delta
			if _heavy_walk >= Game.HEAVY_WALK:
				_heavy_walk = 0.0
				Game.use_energy(1)
	if ride:
		speed = WALK_SPEED * _ride_speed

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if ride:
		if dir.length() > 0.1:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), TURN_SPEED * 0.5 * delta)
		_seat()
		_play("Idle")
		return
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), TURN_SPEED * delta)
		_play("Run" if running else "Walk")
		_step_t -= delta
		if _step_t <= 0.0 and visible:
			_step_t = 0.27 if running else 0.38
			Sfx.step()
			if running:
				Vfx.dust(get_parent(), global_position, 3, Color("c9a77c"))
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
	if chibi:
		chibi.action()
		return
	_play("Interact")


func face_toward(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		model.rotation.y = atan2(d.x, d.z)


func walk_to(p: Vector3, stop_distance: float = 0.6) -> void:
	_path.clear()
	_detours = 0
	auto_target = p
	auto_stop = stop_distance
	_stuck_time = 0.0
	_last_dist = INF


## Climb onto (node) or off (null) the tractor.
func mount(node: Node3D, speed_mult := RIDE_SPEED, seat := Vector3(-0.25, 0.42, 0.0), radius := 0.45) -> void:
	if ride:
		ride.queue_free()
	ride = node
	_ride_speed = speed_mult
	_ride_seat = seat
	(_shape.shape as CapsuleShape3D).radius = radius if node else 0.22
	if chibi:
		chibi.riding = node != null
	if node:
		add_child(node)
		_seat()
	else:
		model.position = Vector3.ZERO


## Keep the tractor turned with the farmer, and the farmer on its seat.
func _seat() -> void:
	var th := model.rotation.y - PI / 2.0
	ride.rotation.y = th
	model.position = Vector3(_ride_seat.x, 0.0, _ride_seat.z).rotated(Vector3.UP, th) + Vector3(0, _ride_seat.y, 0)


## Walk through waypoints (e.g. the pen gate); stop_distance applies to the last one.
func walk_path(points: Array[Vector3], stop_distance: float = 0.6) -> void:
	_detours = 0
	_path = points.duplicate()
	_final_stop = stop_distance
	_next_waypoint()


## Blocked by something small (lamp post, tree, fence corner): sidestep and carry on.
func _try_detour(dir: Vector3) -> void:
	if _detours >= 4:
		stop_walking()
		return
	_detours += 1
	var side := Vector3(-dir.z, 0.0, dir.x) * _detour_side
	_detour_side = -_detour_side if _detours % 2 == 0 else _detour_side
	var keep_stop := auto_stop
	_path.push_front(auto_target)
	auto_target = global_position + side * 0.55 - dir * 0.1
	auto_stop = 0.1
	_stuck_time = 0.0
	_last_dist = INF
	if _path.size() == 1:
		_final_stop = keep_stop


func _next_waypoint() -> void:
	auto_target = _path.pop_front()
	auto_stop = _final_stop if _path.is_empty() else 0.15
	_stuck_time = 0.0
	_last_dist = INF


func stop_walking() -> void:
	auto_target = Vector3.INF
	_path.clear()


func is_auto_walking() -> bool:
	return auto_target != Vector3.INF


func flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Ground position of the tile the farmer is facing (used by tools next milestone).
func facing_point(distance: float = 0.6) -> Vector3:
	var fwd := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	return global_position + fwd * distance


func _play(name: String) -> void:
	if chibi:
		chibi.state = name
		return
	if anim == null or name == _current_anim or not anim.has_animation(name):
		return
	_current_anim = name
	anim.play(name, 0.15)
