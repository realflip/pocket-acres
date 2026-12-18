extends Node3D
## The wheelbarrow: park it anywhere, or push it in front of the farmer to carry
## heavy things (pumpkins, hay) and more stuff (40 instead of 12).
## State lives in Game.barrow; the load shown in the tray mirrors what you're carrying.

const MODEL := "res://assets/vehicles/wheelbarrow.glb"
const HOLD_DIST := 0.62
const CLICK_RADIUS := 0.5
const USE_RANGE := 0.85

var player: CharacterBody3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _load: Node3D
var _hay_mat: StandardMaterial3D
var _crate_mat: StandardMaterial3D
var _crate_mesh: BoxMesh
var _hay_mesh: SphereMesh


func _ready() -> void:
	var art := FarmPieces.art_model("wheelbarrow")
	add_child(art if art else ModelUtil.load_model(MODEL))
	_body = StaticBody3D.new()
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 0.5, 0.5)
	_shape.shape = bs
	_shape.position = Vector3(0, 0.25, 0)
	_body.add_child(_shape)
	add_child(_body)
	_load = Node3D.new()
	add_child(_load)
	_hay_mat = StandardMaterial3D.new()
	_hay_mat.albedo_color = Color("ecc65a")
	_hay_mat.roughness = 0.9
	_crate_mat = StandardMaterial3D.new()
	_crate_mat.albedo_color = Color("c99560")
	_crate_mat.roughness = 0.85
	_crate_mesh = BoxMesh.new()
	_crate_mesh.size = Vector3(0.13, 0.1, 0.13)
	_hay_mesh = SphereMesh.new()
	_hay_mesh.radius = 0.08
	_hay_mesh.height = 0.11
	Game.inventory_changed.connect(_refresh_load)
	snap_to_state()


func snap_to_state() -> void:
	if not Game.barrow.held:
		position = Vector3(Game.barrow.x, 0.0, Game.barrow.z)
		rotation.y = Game.barrow.rot
	_shape.disabled = Game.barrow.held
	_refresh_load()


func _process(delta: float) -> void:
	if not Game.barrow.held or player == null:
		return
	var r: float = player.model.rotation.y
	var fwd := Vector3(sin(r), 0.0, cos(r))
	var goal := player.global_position + fwd * HOLD_DIST
	goal.y = 0.0
	position = position.lerp(goal, 1.0 - exp(-18.0 * delta))
	rotation.y = lerp_angle(rotation.y, r - PI / 2.0, 1.0 - exp(-14.0 * delta))


func hit(p: Vector3) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < CLICK_RADIUS


func near(p: Vector3) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < USE_RANGE


func grab() -> void:
	_shape.disabled = true
	Game.grab_barrow()


## Park it where it stands. Whatever you're carrying stays in it. Returns how many things it holds.
func park() -> int:
	_shape.disabled = false
	return Game.park_barrow(position.x, position.z, rotation.y)


## Show what's being carried: hay lumps for hay, crates for everything else.
func _refresh_load() -> void:
	for c in _load.get_children():
		c.queue_free()
	var hay := Game.count("hay")
	var other := Game.carried_count() - hay
	if not Game.barrow.held:
		var load: Dictionary = Game.barrow.get("load", {})
		hay = int(load.get("hay", 0))
		other = Game.barrow_load_count() - hay
	var spots := 8
	var n_hay := ceili(float(hay) / Game.barrow_capacity() * spots * 1.6)
	var n_crate := ceili(float(other) / Game.barrow_capacity() * spots * 1.6)
	if n_hay + n_crate > 0:
		# Fill the tub up to near its rim, so the load sits on a heap and not on the floor.
		var fill := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.44, 0.12, 0.36)
		fill.mesh = fb
		fill.material_override = _hay_mat if n_hay >= n_crate else _crate_mat
		fill.position = Vector3(0.03, 0.48, 0.0)
		_load.add_child(fill)
	var i := 0
	for k in mini(n_hay + n_crate, spots):
		var m := MeshInstance3D.new()
		var is_hay := k < n_hay
		m.mesh = _hay_mesh if is_hay else _crate_mesh
		m.material_override = _hay_mat if is_hay else _crate_mat
		# 4 x 2 grid heaped on top of the fill (8e tub: floor ~0.36, rim 0.56)
		m.position = Vector3(-0.13 + (i % 4) * 0.085, 0.53 + (i / 4) * 0.07, -0.07 + ((i / 2) % 2) * 0.14)
		m.rotation.y = 0.3 * (i % 3)
		_load.add_child(m)
		i += 1
