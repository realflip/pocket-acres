extends Node3D
## Builds the farm scene and runs the moment-to-moment loop:
## pick a tool, act on the tile in front of the farmer, sleep to advance the day.

const FARM_SCENE := preload("res://assets/farm/farm.glb")
const PlayerScript := preload("res://scripts/player.gd")
const CameraScript := preload("res://scripts/camera_rig.gd")
const PlotScript := preload("res://scripts/farm_plot.gd")
const CursorScript := preload("res://scripts/tile_cursor.gd")
const HudScript := preload("res://scripts/hud.gd")

const BACKDROP_COLOR := Color("f4e7cb")
const AMBIENT_COLOR := Color("fff1dc")
## Blender (x, y, z) -> Godot (x, z, -y). The farmhouse front steps.
const HOUSE_DOOR := Vector3(1.7, 0.0, -4.05)
const WAKE_POS := Vector3(1.6, 0.05, -2.95)
const SLEEP_RANGE := 0.9
const REACH := 0.5

var player: CharacterBody3D
var camera: Camera3D
var plot: Node3D
var cursor: Node3D
var hud: CanvasLayer
var sun: DirectionalLight3D
var env: Environment
var _target := Vector2i(-1, -1)
var _sleeping := false


func _ready() -> void:
	_build_environment()
	add_child(FARM_SCENE.instantiate())
	_build_backdrop()

	plot = PlotScript.new()
	plot.name = "FarmPlot"
	add_child(plot)

	cursor = CursorScript.new()
	cursor.name = "TileCursor"
	cursor.visible = false
	add_child(cursor)

	player = PlayerScript.new()
	player.name = "Player"
	player.position = WAKE_POS
	add_child(player)

	camera = CameraScript.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)
	camera.make_current()

	hud = HudScript.new()
	hud.name = "HUD"
	add_child(hud)

	Game.sleep_requested.connect(func(passed_out): sleep(passed_out))
	Game.toast.emit("Good morning! Your field is ready to plant.", "sun")


func _process(_delta: float) -> void:
	_update_lighting()
	if _sleeping:
		return
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if _sleeping:
		return
	if event.is_action_pressed("use"):
		use_pressed()
	elif event.is_action_pressed("tool_next"):
		Game.select_slot(Game.selected_slot + 1)
	elif event.is_action_pressed("tool_prev"):
		Game.select_slot(Game.selected_slot - 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			Game.select_slot(Game.selected_slot + 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			Game.select_slot(Game.selected_slot - 1)
	else:
		for i in Game.HOTBAR.size():
			if event.is_action_pressed("slot_%d" % (i + 1)):
				Game.select_slot(i)


# ---------- interaction ----------
func _near_door() -> bool:
	var d := player.global_position - HOUSE_DOOR
	return Vector2(d.x, d.z).length() < SLEEP_RANGE


func _update_target() -> void:
	_target = plot.world_to_tile(player.facing_point(REACH))
	if _target == Vector2i(-1, -1):
		_target = plot.world_to_tile(player.global_position)
	var item := Game.selected_item()
	if _near_door():
		cursor.visible = false
		hud.set_prompt("Go to bed")
		return
	if plot.has_tile(_target):
		var act: String = plot.action_for(_target, item)
		cursor.visible = true
		cursor.global_position = plot.tile_center(_target) + Vector3(0, 0.07, 0)
		cursor.set_state(act != "")
		hud.set_prompt(_prompt_text(act, item))
	else:
		cursor.visible = false
		hud.set_prompt("")


func _prompt_text(act: String, item: String) -> String:
	match act:
		"harvest": return "Harvest"
		"till": return "Till soil"
		"water": return "Water"
		"plant": return "Plant " + Game.item_name(item).replace(" Seeds", "").to_lower()
		"clear": return "Clear plant"
	return ""


func use_pressed() -> void:
	if _near_door():
		sleep(false)
		return
	if not plot.has_tile(_target):
		return
	var done: String = plot.use_item(_target, Game.selected_item())
	if done != "":
		player.do_action(plot.tile_center(_target))


# ---------- day cycle ----------
func sleep(passed_out: bool) -> void:
	if _sleeping:
		return
	_sleeping = true
	Game.clock_running = false
	player.input_enabled = false
	hud.set_prompt("")
	cursor.visible = false
	await hud.fade_to(1.0, "", 0.8)
	plot.grow_day()
	Game.start_next_day()
	Game.clock_running = false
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
