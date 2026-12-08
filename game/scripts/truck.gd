extends Node3D
## The farm truck: parked at the east end of the path. Shows crates for its cargo
## and drives off the island (and back) for market trips.

const MODEL := "res://assets/vehicles/truck.glb"
## Blender (6.7, 1.6, 0.04) -> Godot (x, z, -y)
const PARK_POS := Vector3(6.7, 0.04, -1.6)
const AWAY_POS := Vector3(12.5, 0.04, -1.6)
## Where the farmer stands to use the truck (behind the tailgate, on the path).
const STAND_POS := Vector3(5.3, 0.0, -1.6)
const USE_RANGE := 0.9
const CLICK_HALF := Vector2(1.15, 0.6)

const CRATE_SLOTS := 18
const PRODUCE_COLORS := {
	"turnip": Color("c99bd6"), "carrot": Color("f28b2c"), "wheat": Color("f4c34f"),
	"pumpkin": Color("e8742c"), "potato": Color("c99a5b"), "corn": Color("f6cf3c"),
	"tomato": Color("e8483a"), "melon": Color("7cc35a"),
}

var _crates: Node3D
var _crate_mesh: BoxMesh
var _crate_mat: StandardMaterial3D
var _top_mesh: SphereMesh
var _top_mats := {}


func _ready() -> void:
	position = PARK_POS
	add_child(ModelUtil.load_model(MODEL))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.1, 1.0, 0.9)
	shape.shape = bs
	shape.position = Vector3(0.05, 0.5, 0)
	body.add_child(shape)
	add_child(body)

	_crates = Node3D.new()
	add_child(_crates)
	_crate_mesh = BoxMesh.new()
	_crate_mesh.size = Vector3(0.24, 0.17, 0.22)
	_crate_mat = StandardMaterial3D.new()
	_crate_mat.albedo_color = Color("c99560")
	_crate_mat.roughness = 0.85
	_top_mesh = SphereMesh.new()
	_top_mesh.radius = 0.08
	_top_mesh.height = 0.09
	Game.cargo_changed.connect(_refresh_crates)
	_refresh_crates()


## True if a ground point (from a mouse click) is on the truck.
func hit(p: Vector3) -> bool:
	var d := p - position
	return absf(d.x) < CLICK_HALF.x and absf(d.z) < CLICK_HALF.y


func near(p: Vector3) -> bool:
	return Vector2(p.x - STAND_POS.x, p.z - STAND_POS.z).length() < USE_RANGE


func _refresh_crates() -> void:
	for c in _crates.get_children():
		c.queue_free()
	var used := Game.cargo_used()
	if used <= 0:
		return
	# One crate per slice of capacity, coloured by what's inside (in cargo order).
	var n := clampi(ceili(float(used) / Game.truck_capacity * CRATE_SLOTS), 1, CRATE_SLOTS)
	var fill: Array[String] = []
	for id in Game.cargo:
		for i in Game.cargo[id]:
			fill.append(id)
	for i in n:
		var layer := i / 9
		var k := i % 9
		var crate := MeshInstance3D.new()
		crate.mesh = _crate_mesh
		crate.material_override = _crate_mat
		# Bed centre in truck space is (-0.5, 0.545, 0); 3 x 3 grid per layer.
		crate.position = Vector3(-0.78 + (k % 3) * 0.27, 0.635 + layer * 0.18, -0.25 + (k / 3) * 0.25)
		crate.rotation.y = randf_range(-0.08, 0.08)
		_crates.add_child(crate)
		var id: String = fill[mini(fill.size() - 1, int(float(i) / n * fill.size()))]
		var top := MeshInstance3D.new()
		top.mesh = _top_mesh
		top.material_override = _top_mat(id)
		top.position = crate.position + Vector3(0, 0.09, 0)
		_crates.add_child(top)


func _top_mat(id: String) -> StandardMaterial3D:
	if not _top_mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = PRODUCE_COLORS.get(id, Color("d8c39a"))
		m.roughness = 0.6
		_top_mats[id] = m
	return _top_mats[id]


func drive_away(time: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position", AWAY_POS, time)
	await tw.finished
	visible = false


func drive_back(time: float) -> void:
	position = AWAY_POS
	visible = true
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", PARK_POS, time)
	await tw.finished
