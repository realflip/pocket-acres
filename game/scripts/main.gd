extends Node3D
## Builds the farm scene: world, lighting, player, camera, and a small debug HUD.

const FARM_SCENE := preload("res://assets/farm/farm.glb")
const PlayerScript := preload("res://scripts/player.gd")
const CameraScript := preload("res://scripts/camera_rig.gd")

const BACKDROP_COLOR := Color("f4e7cb")
const SUN_COLOR := Color("fff0d6")
const AMBIENT_COLOR := Color("fff1dc")
## Blender world (x, y, z) -> Godot (x, z, -y). Start on the main path, west of the cross.
const PLAYER_START := Vector3(-1.5, 0.2, -1.6)

var player: CharacterBody3D
var camera: Camera3D


func _ready() -> void:
	_build_environment()
	add_child(FARM_SCENE.instantiate())
	_build_backdrop()

	player = PlayerScript.new()
	player.name = "Player"
	player.position = PLAYER_START
	add_child(player)

	camera = CameraScript.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)
	camera.make_current()

	_build_debug_hud()


func _build_environment() -> void:
	var env := Environment.new()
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

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN_COLOR
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	# Same direction as the Blender sun: high, from the left of the screen.
	sun.look_at_from_position(Vector3.ZERO, Vector3(1.0, -1.5, -0.35), Vector3.UP)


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


func _build_debug_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "Pocket Acres prototype  |  WASD / stick: walk   Shift: run   Mouse wheel or +/-: zoom"
	label.position = Vector2(24, 20)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("5a3a22"))
	label.add_theme_color_override("font_outline_color", Color("fff7e8"))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
