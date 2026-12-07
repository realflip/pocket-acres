extends Node3D
## Builds the farm scene and runs the moment-to-moment loop.
## Mouse: hover shows the action, click a tile = walk there and do it,
## Shift+drag = select a rectangle of tiles and work through them, right-click cancels.
## Keyboard/controller: E acts on the tile in front of the farmer.

const FARM_SCENE := preload("res://assets/farm/farm.glb")
const PlayerScript := preload("res://scripts/player.gd")
const CameraScript := preload("res://scripts/camera_rig.gd")
const PlotScript := preload("res://scripts/farm_plot.gd")
const CursorScript := preload("res://scripts/tile_cursor.gd")
const HudScript := preload("res://scripts/hud.gd")
const TruckScript := preload("res://scripts/truck.gd")
const TruckPanelScript := preload("res://scripts/truck_panel.gd")
const MarketPanelScript := preload("res://scripts/market_panel.gd")

const BACKDROP_COLOR := Color("f4e7cb")
const AMBIENT_COLOR := Color("fff1dc")
## Blender (x, y, z) -> Godot (x, z, -y). The farmhouse front steps.
const HOUSE_DOOR := Vector3(1.7, 0.0, -4.05)
const WAKE_POS := Vector3(1.6, 0.05, -2.95)
const SLEEP_RANGE := 0.9
const DOOR_CLICK_RANGE := 1.1
const REACH := 0.5 # keyboard: distance in front of the farmer
const WORK_RANGE := 0.75 # mouse jobs: how close the farmer must be to a tile
const GROUND_Y := 0.1

var player: CharacterBody3D
var camera: Camera3D
var plot: Node3D
var cursor: Node3D
var markers: Node3D
var hud: CanvasLayer
var truck: Node3D
var sun: DirectionalLight3D
var env: Environment

var _target := Vector2i(-1, -1) # keyboard target (in front of farmer)
var hover_tile := Vector2i(-1, -1) # mouse target
var _mouse_pos := Vector2(-1, -1)
var _mouse_ground := Vector3.INF
var _selecting := false
var _sel_a := Vector2i.ZERO
var _sel_b := Vector2i.ZERO
var _sleeping := false

## Job queue for mouse actions.
var job_queue: Array[Vector2i] = []
var job_item := ""
var _job_walk_tile := Vector2i(-99, -99)
var _job_cooldown := 0.0
var _going_to_bed := false
var _going_to_truck := false
var _on_trip := false

var _marker_mesh: BoxMesh
var _marker_mat: StandardMaterial3D


func _ready() -> void:
	_build_environment()
	add_child(FARM_SCENE.instantiate())
	_build_backdrop()

	plot = PlotScript.new()
	plot.name = "FarmPlot"
	add_child(plot)

	truck = TruckScript.new()
	truck.name = "Truck"
	add_child(truck)

	cursor = CursorScript.new()
	cursor.name = "TileCursor"
	cursor.visible = false
	add_child(cursor)

	markers = Node3D.new()
	markers.name = "JobMarkers"
	add_child(markers)
	_marker_mesh = BoxMesh.new()
	_marker_mesh.size = Vector3(0.4, 0.01, 0.4)
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.albedo_color = Color(1.0, 0.84, 0.35, 0.55)

	player = PlayerScript.new()
	player.name = "Player"
	player.position = WAKE_POS
	add_child(player)
	player.manual_move.connect(cancel_jobs)

	camera = CameraScript.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)
	camera.make_current()

	hud = HudScript.new()
	hud.name = "HUD"
	add_child(hud)

	Game.sleep_requested.connect(func(passed_out): sleep(passed_out))
	if "--new-game" in OS.get_cmdline_user_args():
		Game.delete_save()
	var saved := Game.load_game() if Game.has_save() else {}
	if Game.has_save():
		plot.from_dict(saved)
		Game.toast.emit("Welcome back! Day %d" % Game.day, "sun")
	else:
		Game.toast.emit("Good morning! Click the field to farm.", "sun")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _on_trip and not _sleeping:
		save_game()


func save_game() -> void:
	Game.save_game(plot.to_dict())


func _process(delta: float) -> void:
	_update_lighting()
	if _sleeping or _on_trip:
		return
	if hud.is_modal_open():
		cursor.visible = false
		hud.set_prompt("")
		return
	_update_mouse_ground()
	_process_jobs(delta)
	_update_target()


# ---------- input ----------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		if _selecting:
			_update_mouse_ground()
			if _mouse_ground != Vector3.INF:
				_sel_b = plot.world_to_tile_raw(_mouse_ground)
			_refresh_markers()


func _unhandled_input(event: InputEvent) -> void:
	if _sleeping or _on_trip or hud.is_modal_open():
		return
	if event is InputEventMouseButton:
		_mouse_pos = event.position
		_update_mouse_ground()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_left_press(event.shift_pressed)
			elif _selecting:
				_on_select_release()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel_jobs()
			_selecting = false
			_refresh_markers()
			return
		if event.pressed and not event.ctrl_pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				Game.select_slot(Game.selected_slot + 1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				Game.select_slot(Game.selected_slot - 1)
		return
	if event.is_action_pressed("use"):
		use_pressed()
	elif event.is_action_pressed("tool_next"):
		Game.select_slot(Game.selected_slot + 1)
	elif event.is_action_pressed("tool_prev"):
		Game.select_slot(Game.selected_slot - 1)
	else:
		for i in Game.HOTBAR.size():
			if event.is_action_pressed("slot_%d" % (i + 1)):
				Game.select_slot(i)


func _on_left_press(shift: bool) -> void:
	if _mouse_ground == Vector3.INF:
		return
	var raw: Vector2i = plot.world_to_tile_raw(_mouse_ground)
	if shift:
		_selecting = true
		_sel_a = raw
		_sel_b = raw
		_refresh_markers()
		return
	if plot.has_tile(raw):
		start_jobs([raw] as Array[Vector2i], Game.selected_item())
	elif truck.hit(_mouse_ground):
		cancel_jobs()
		if truck.near(player.global_position):
			open_truck()
		else:
			_going_to_truck = true
			player.walk_to(truck.STAND_POS, 0.3)
	elif _flat(_mouse_ground - HOUSE_DOOR) < DOOR_CLICK_RANGE:
		cancel_jobs()
		_going_to_bed = true
		player.walk_to(HOUSE_DOOR, SLEEP_RANGE * 0.6)
	else:
		# Plain click on the ground: walk there.
		cancel_jobs()
		player.walk_to(_mouse_ground, 0.15)


func _on_select_release() -> void:
	_selecting = false
	var item := Game.selected_item()
	var tiles: Array[Vector2i] = []
	for t in plot.tiles_in_rect(_sel_a, _sel_b):
		if plot.action_for(t, item) != "":
			tiles.append(t)
	if tiles.is_empty():
		Game.toast.emit("Nothing to do there with the " + Game.item_name(item), item)
	start_jobs(tiles, item)


func use_pressed() -> void:
	if truck.near(player.global_position):
		open_truck()
		return
	if _near_door():
		sleep(false)
		return
	if not plot.has_tile(_target):
		return
	var done: String = plot.use_item(_target, Game.selected_item())
	if done != "":
		player.do_action(plot.tile_center(_target))


# ---------- job queue ----------
func start_jobs(tiles: Array[Vector2i], item: String) -> void:
	cancel_jobs()
	job_item = item
	# Greedy nearest-first ordering from where the farmer stands.
	var pos: Vector3 = player.global_position
	var left := tiles.duplicate()
	while not left.is_empty():
		var best := 0
		var best_d := INF
		for i in left.size():
			var d := _flat(plot.tile_center(left[i]) - pos)
			if d < best_d:
				best_d = d
				best = i
		var t: Vector2i = left[best]
		left.remove_at(best)
		job_queue.append(t)
		pos = plot.tile_center(t)
	_refresh_markers()


func cancel_jobs() -> void:
	if job_queue.is_empty() and not _going_to_bed and not _going_to_truck:
		return
	job_queue.clear()
	_going_to_bed = false
	_going_to_truck = false
	_job_walk_tile = Vector2i(-99, -99)
	player.stop_walking()
	_refresh_markers()


func _process_jobs(delta: float) -> void:
	if _going_to_truck:
		if truck.near(player.global_position):
			_going_to_truck = false
			player.stop_walking()
			open_truck()
		elif not player.is_auto_walking():
			_going_to_truck = false
		return
	if _going_to_bed:
		if _near_door():
			_going_to_bed = false
			player.stop_walking()
			sleep(false)
		elif not player.is_auto_walking():
			_going_to_bed = false
		return
	if _job_cooldown > 0.0:
		_job_cooldown -= delta
		return
	if job_queue.is_empty():
		return
	var t: Vector2i = job_queue[0]
	if plot.action_for(t, job_item) == "":
		job_queue.pop_front()
		_refresh_markers()
		if Game.ITEMS.get(job_item, {}).has("plants") and Game.count(job_item) == 0:
			Game.toast.emit("Out of " + Game.item_name(job_item), job_item)
			cancel_jobs()
		return
	var c: Vector3 = plot.tile_center(t)
	if player.flat_dist(c) > WORK_RANGE:
		if _job_walk_tile != t:
			_job_walk_tile = t
			player.walk_to(c, WORK_RANGE - 0.15)
		elif not player.is_auto_walking():
			Game.toast.emit("Can't reach that spot", "")
			cancel_jobs()
		return
	player.stop_walking()
	var done: String = plot.use_item(t, job_item)
	if done == "":
		cancel_jobs() # e.g. out of energy
		return
	player.do_action(c)
	job_queue.pop_front()
	_job_walk_tile = Vector2i(-99, -99)
	_job_cooldown = 0.3
	_refresh_markers()


func _refresh_markers() -> void:
	for c in markers.get_children():
		c.queue_free()
	var tiles: Array[Vector2i] = plot.tiles_in_rect(_sel_a, _sel_b) if _selecting else job_queue
	for t in tiles:
		var m := MeshInstance3D.new()
		m.mesh = _marker_mesh
		m.material_override = _marker_mat
		m.position = plot.tile_center(t) + Vector3(0, 0.06, 0)
		markers.add_child(m)


# ---------- targeting / prompts ----------
func _update_mouse_ground() -> void:
	_mouse_ground = Vector3.INF
	if _mouse_pos.x < 0.0 or camera == null:
		return
	var from := camera.project_ray_origin(_mouse_pos)
	var dir := camera.project_ray_normal(_mouse_pos)
	var hit = Plane(Vector3.UP, GROUND_Y).intersects_ray(from, dir)
	if hit != null:
		_mouse_ground = hit


func _near_door() -> bool:
	return _flat(player.global_position - HOUSE_DOOR) < SLEEP_RANGE


func _update_target() -> void:
	var item := Game.selected_item()
	_target = plot.world_to_tile(player.facing_point(REACH))
	if _target == Vector2i(-1, -1):
		_target = plot.world_to_tile(player.global_position)
	hover_tile = plot.world_to_tile(_mouse_ground) if _mouse_ground != Vector3.INF else Vector2i(-1, -1)

	if _selecting:
		cursor.visible = false
		var n := 0
		var act := ""
		for t in plot.tiles_in_rect(_sel_a, _sel_b):
			var a: String = plot.action_for(t, item)
			if a != "":
				n += 1
				act = a
		var verb := _prompt_text(act, item) if act != "" else "Nothing to do on"
		hud.set_prompt("%s %d tile%s" % [verb, n, "" if n == 1 else "s"], "Release")
		return
	if plot.has_tile(hover_tile):
		var act: String = plot.action_for(hover_tile, item)
		_show_cursor(hover_tile, act != "")
		hud.set_prompt(_prompt_text(act, item), "Click")
		return
	if _mouse_ground != Vector3.INF and truck.hit(_mouse_ground):
		cursor.visible = false
		hud.set_prompt("Farm truck (%d/%d)" % [Game.cargo_used(), Game.truck_capacity], "Click")
		return
	if truck.near(player.global_position):
		cursor.visible = false
		hud.set_prompt("Farm truck", "E")
		return
	if _mouse_ground != Vector3.INF and _flat(_mouse_ground - HOUSE_DOOR) < DOOR_CLICK_RANGE:
		cursor.visible = false
		hud.set_prompt("Go to bed", "Click")
		return
	if _near_door():
		cursor.visible = false
		hud.set_prompt("Go to bed", "E")
		return
	if plot.has_tile(_target):
		var act: String = plot.action_for(_target, item)
		_show_cursor(_target, act != "")
		hud.set_prompt(_prompt_text(act, item), "E")
	else:
		cursor.visible = false
		hud.set_prompt("")


func _show_cursor(t: Vector2i, ok: bool) -> void:
	cursor.visible = true
	cursor.global_position = plot.tile_center(t) + Vector3(0, 0.07, 0)
	cursor.set_state(ok)


func _prompt_text(act: String, item: String) -> String:
	match act:
		"harvest": return "Harvest"
		"till": return "Till soil"
		"water": return "Water"
		"plant": return "Plant " + Game.item_name(item).replace(" Seeds", "").to_lower()
		"clear": return "Clear plant"
	return ""


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# ---------- truck & market ----------
func open_truck() -> void:
	player.face_toward(truck.position)
	var p := TruckPanelScript.new()
	p.drive_requested.connect(drive_to_market)
	p.closed.connect(close_panels)
	hud.open_modal(p)
	player.input_enabled = false


func close_panels() -> void:
	hud.close_modal()
	player.input_enabled = true


func drive_to_market() -> void:
	if Game.market_open_reason() != "" or _on_trip:
		return
	_on_trip = true
	hud.close_modal()
	cancel_jobs()
	Game.clock_running = false
	player.visible = false
	player.input_enabled = false
	camera.target = truck
	truck.drive_away(1.6)
	await get_tree().create_timer(0.8).timeout
	await hud.fade_to(1.0, "Driving to the village...", 0.6)
	Game.advance_minutes(Game.TRAVEL_MINUTES)
	await get_tree().create_timer(0.6).timeout
	var m := MarketPanelScript.new()
	m.home_requested.connect(drive_home)
	hud.open_modal(m)
	await hud.fade_to(0.0, "", 0.5)
	Game.chore_event("market")


func drive_home() -> void:
	var m = hud.modal
	var earned: int = m.earned if m else 0
	await hud.fade_to(1.0, "Heading home...", 0.5)
	hud.close_modal()
	Game.advance_minutes(Game.TRAVEL_MINUTES)
	await get_tree().create_timer(0.5).timeout
	hud.fade_to(0.0, "", 0.6)
	await truck.drive_back(1.6)
	player.global_position = truck.STAND_POS + Vector3(-0.2, 0.05, 0.0)
	player.visible = true
	player.input_enabled = true
	camera.target = player
	var moved := Game.unload_purchases()
	for id in moved:
		Game.toast.emit("Unloaded %d %s" % [moved[id], Game.item_name(id)], id)
	if earned > 0:
		Game.toast.emit("Market trip: earned %d coins" % earned, "coin")
	Game.clock_running = true
	_on_trip = false


# ---------- day cycle ----------
func sleep(passed_out: bool) -> void:
	if _sleeping:
		return
	_sleeping = true
	cancel_jobs()
	_selecting = false
	_refresh_markers()
	Game.clock_running = false
	player.input_enabled = false
	hud.set_prompt("")
	cursor.visible = false
	await hud.fade_to(1.0, "", 0.8)
	plot.grow_day()
	Game.start_next_day()
	Game.clock_running = false
	save_game()
	player.global_position = WAKE_POS
	player.velocity = Vector3.ZERO
	await hud.fade_to(1.0, "Day %d" % Game.day, 0.2)
	await get_tree().create_timer(0.9).timeout
	await hud.fade_to(0.0, "Day %d" % Game.day, 0.8)
	if passed_out:
		Game.toast.emit("You passed out... get to bed before 2 AM!", "moon")
	Game.clock_running = true
	player.input_enabled = true
	_sleeping = false


# ---------- world ----------
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKDROP_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.25
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	_update_lighting()


## Sun colour/height/brightness follow the clock: morning -> noon -> golden hour -> night.
const LIGHT_KEYS := [
	# hour, sun color, sun energy, ambient color, ambient energy, sun elevation
	[5.0, Color("ffb27a"), 0.6, Color("b9b3e0"), 0.45, 0.25],
	[8.0, Color("fff0d6"), 1.5, Color("fff1dc"), 0.55, 0.9],
	[16.0, Color("fff0d6"), 1.5, Color("fff1dc"), 0.55, 0.9],
	[18.5, Color("ffa860"), 1.1, Color("e8c4b0"), 0.5, 0.35],
	[20.0, Color("8f86d0"), 0.35, Color("7f7ab8"), 0.4, 0.3],
	[26.0, Color("6d68b0"), 0.25, Color("5d5a96"), 0.35, 0.3],
]


func _update_lighting() -> void:
	if sun == null:
		return
	var h := Game.hour()
	var a: Array = LIGHT_KEYS[0]
	var b: Array = LIGHT_KEYS[LIGHT_KEYS.size() - 1]
	for i in LIGHT_KEYS.size() - 1:
		if h >= LIGHT_KEYS[i][0] and h <= LIGHT_KEYS[i + 1][0]:
			a = LIGHT_KEYS[i]
			b = LIGHT_KEYS[i + 1]
			break
	var t := 0.0 if b[0] == a[0] else clampf((h - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	sun.light_color = (a[1] as Color).lerp(b[1], t)
	sun.light_energy = lerpf(a[2], b[2], t)
	env.ambient_light_color = (a[3] as Color).lerp(b[3], t)
	env.ambient_light_energy = lerpf(a[4], b[4], t)
	var elev := lerpf(a[5], b[5], t)
	var dir := Vector3(1.0, -1.0, -0.35).normalized()
	dir.y = -elev * 1.6
	sun.look_at_from_position(Vector3.ZERO, dir.normalized(), Vector3.UP)
	env.background_color = BACKDROP_COLOR.lerp(Color("3b3560"), clampf((h - 19.0) / 2.0, 0.0, 0.85))


func _build_backdrop() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BACKDROP_COLOR
	mat.roughness = 1.0
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = -1.7
	add_child(mi)
