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
const ToolMotion := preload("res://scripts/tool_motion.gd")
const PoseModScript := preload("res://scripts/tool_pose_mod.gd")
## build-7n: the tool motion playing ("" = none), its time so far, and the classic farmer's
## bone layer that plays it (the chibi plays it on its pivots).
var motion := ""
var _motion_t := 0.0
var _pose_mod: SkeletonModifier3D = null
## Seconds from the start of the last action until its tool landed (the tests use it).
var last_impact := 0.0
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

## build-7m: the selected tool sits in the farmer's right hand (models from tools/make_art.py).
const HELD_MODELS := {"hoe": "tool_hoe", "can": "tool_can", "sickle": "tool_sickle", "axe": "tool_axe",
	"pickaxe": "tool_pickaxe", "shovel": "tool_shovel", "scythe": "tool_scythe", "seeds": "tool_seeds"}
## How far each tool leans forward in the hand (radians).
const HELD_TILT := {"hoe": 0.45, "shovel": 0.35, "scythe": 0.25, "axe": 0.3, "pickaxe": 0.3, "sickle": 0.3}
## Upgraded tools: the metal turns copper (1) or iron (2).
const HELD_METAL := {1: "c27a45", 2: "aeb7c2"}
## How far the palm is past the classic farmer's wrist bone (metres).
const PALM_OFFSET := 0.05
## The chibis have big heads and small hands: their tools are a size up so they read.
const CHIBI_TOOL_SCALE := 1.2
var _hand: Node3D = null # marker at the right hand; follows the chibi's arm or the classic's wrist bone
var _hand_wait := 0 # frames until the classic farmer is posed and the marker can be placed
var _held: Node3D = null
## build-8l: where the fishing line leaves the rod (world), or INF when the rod isn't in hand.
func rod_tip() -> Vector3:
	if held_id != "rod" or _held == null or not _held.is_visible_in_tree():
		return Vector3.INF
	return _held.to_global(Vector3(0, 0, FarmPieces.ROD_LEN))


## What's in the farmer's hand: a HELD_MODELS key, or "" (nothing, or something not shown).
var held_id := ""
var _held_level := 0
var _held_check := 0.0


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
	Game.hotbar_changed.connect(func(_slot: int): _refresh_held())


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
	_hand = null
	_held = null
	held_id = ""
	_pose_mod = null
	motion = ""
	var look: Dictionary = Game.look
	if false: # build-8o: the classic farmer (Farmer_m.gltf) was removed; kept so the code below still reads
		model = Node3D.new()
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
	_make_hand()


## A marker at the right hand for the held tool. Its axes are the farmer's own (Y up, Z forward)
## while the arm hangs at rest, so the tool models (grip at the origin, shaft up, working end
## forward) sit right; after that it moves with the arm.
func _make_hand() -> void:
	_hand = Node3D.new()
	_hand.name = "HandMount"
	if chibi:
		var arm: Node3D = chibi._arm_r
		if arm == null:
			_hand = null
			return
		arm.add_child(_hand)
		var at := arm.global_transform * Vector3(0.13, -0.27, 0.045)
		for n in arm.find_children("*hand*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			at = mi.global_transform * mi.get_aabb().get_center()
			break
		_hand.global_transform = Transform3D(model.global_basis.orthonormalized(), at)
		_hand_wait = 0
	else:
		var sks := model.find_children("*", "Skeleton3D", true, false)
		var sk: Skeleton3D = sks[0] if not sks.is_empty() else null
		if sk == null or sk.find_bone("Wrist.R") < 0:
			_hand = null
			return
		_pose_mod = PoseModScript.new()
		_pose_mod.name = "ToolPose"
		_pose_mod.model = model
		sk.add_child(_pose_mod)
		var ba := BoneAttachment3D.new()
		ba.bone_name = "Wrist.R"
		sk.add_child(ba)
		ba.add_child(_hand)
		_hand_wait = 4
	_refresh_held()


## Show the selected tool in the hand (or nothing). Seeds of any kind show the seed sack.
var force_tool := "": # build-8y: "hammer" while building (set by main)
	set(v):
		if v != force_tool:
			force_tool = v
			_refresh_held()
func _refresh_held() -> void:
	var item := Game.selected_item()
	var id := "seeds" if item.begins_with("seed_") else (item if HELD_MODELS.has(item) or item == "rod" else "")
	if force_tool != "":
		id = force_tool
	# build-8z (Marlon): no tool in hand, but you're carrying things: a basket with them in it.
	var held_load: Array = []
	if id == "" and Game.carried_count() > 0:
		id = "basket"
		held_load = _basket_load()
	if _hand == null or _hand_wait > 0:
		id = ""
	var lvl := int(Game.tools_up.get(id, 0)) if id != "basket" else hash(held_load)
	if id == held_id and lvl == _held_level and (_held != null) == (id != ""):
		return
	if _held:
		_held.get_parent().remove_child(_held) # (so the new one gets the name)
		_held.queue_free()
		_held = null
	held_id = id
	_held_level = lvl
	if id == "":
		return
	if id == "hammer":
		_held = FarmPieces.hammer()
	elif id == "basket":
		_held = FarmPieces.basket(held_load)
	else:
		_held = FarmPieces.fishing_rod() if id == "rod" else FarmPieces.art_model(HELD_MODELS[id]) # build-8l: the rod is built in code
	if _held == null:
		held_id = ""
		return
	_held.name = "HeldTool"
	_held.rotation.x = HELD_TILT.get(id, 0.0)
	if chibi:
		_held.scale = Vector3.ONE * CHIBI_TOOL_SCALE
	if HELD_METAL.has(lvl):
		for n in _held.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(si)
				if m and m.resource_name == "ART_Metal":
					mi.set_surface_override_material(si, FarmPieces.mat(HELD_METAL[lvl], 0.4))
	_hand.add_child(_held)
	_held.visible = _hands_free()


## Colours of what's in the basket: up to 7 pieces, shared out over the kinds you carry.
const TruckScript := preload("res://scripts/truck.gd")
func _basket_load() -> Array:
	var ids := Game.inventory.keys().filter(func(i): return Game.is_carried_item(str(i)) and Game.count(str(i)) > 0)
	var left := {}
	for i in ids:
		left[i] = Game.count(str(i))
	var out: Array = []
	while out.size() < 7:
		var any := false
		for i in ids:
			if int(left[i]) > 0 and out.size() < 7:
				left[i] = int(left[i]) - 1
				out.append(TruckScript.PRODUCE_COLORS.get(i, Color("ead9b8")))
				any = true
		if not any:
			break
	return out


## The tool is tucked away while you drive or push the barrow. (build-7o: not for heavy loads
## carried by hand any more: nothing shows the load, so the tool just seemed to vanish,
## e.g. after the scythe gave a bundle of hay.)
func _hands_free() -> bool:
	return ride == null and not Game.barrow.held


func _process(delta: float) -> void:
	if _hand_wait > 0 and _hand:
		_hand_wait -= 1
		if _hand_wait == 0:
			var ba := _hand.get_parent() as Node3D
			var fingers := ba.global_basis.y.normalized()
			_hand.global_transform = Transform3D(model.global_basis.orthonormalized(), ba.global_position + fingers * PALM_OFFSET)
			_refresh_held()
	_held_check -= delta
	if _held_check <= 0.0:
		_held_check = 0.25 # the hotbar can change under you (seeds run out, the season turns)
		_refresh_held()
	if _held:
		_held.visible = _hands_free()
	_update_motion(delta)


## Step the tool motion and pose the farmer (and the tool in his hand) for this frame.
func _update_motion(delta: float) -> void:
	var p := {}
	if motion != "":
		_motion_t += delta
		var dur := ToolMotion.duration(motion)
		if _motion_t >= dur or ride:
			motion = ""
		else:
			p = ToolMotion.sample(motion, _motion_t / dur)
	if chibi:
		chibi.pose = p
	if _pose_mod:
		_pose_mod.pose = p
	if _held:
		_held.rotation.x = HELD_TILT.get(held_id, 0.0) + (float(p.wrist) if not p.is_empty() else 0.0)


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
			if ride == null:
				Sfx.step()
			elif ride.get_child_count() > 0 and ride.get_child(0) is AnimalRig: # (the tractor has no feet)
				Sfx.hoof()
			if running:
				Vfx.dust(get_parent(), global_position, 3, Color("c9a77c"))
	elif _action_lock <= 0.0:
		_play("Idle")


## Plays a tool motion (ToolMotion id; "" = the held tool's, or a reach) and roots the farmer
## in place while it plays. Returns the seconds until the tool lands (0 while driving).
func do_action(face_point: Vector3 = Vector3.INF, kind := "") -> float:
	if face_point != Vector3.INF:
		var d := face_point - global_position
		if Vector2(d.x, d.z).length() > 0.05:
			model.rotation.y = atan2(d.x, d.z)
	if ride:
		last_impact = 0.0
		return 0.0
	motion = motion_for(kind)
	_motion_t = 0.0
	_action_lock = ToolMotion.duration(motion)
	last_impact = ToolMotion.impact_time(motion)
	_current_anim = ""
	if chibi:
		chibi.action()
	else:
		_play("Idle") # the bone layer does the moving
	return last_impact


## Which motion an action plays.
func motion_for(kind := "") -> String:
	if ToolMotion.has(kind):
		return kind
	return ToolMotion.FOR_HELD.get(held_id, "reach")


## Seconds until an action of this kind would land (0 while driving).
func impact_of(kind := "") -> float:
	return 0.0 if ride else ToolMotion.impact_time(motion_for(kind))


## Seconds left of the motion playing now.
func action_left() -> float:
	return maxf(0.0, ToolMotion.duration(motion) - _motion_t) if motion != "" else 0.0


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
