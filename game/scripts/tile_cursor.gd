extends Node3D
## Rounded-square outline that marks the tile the farmer will act on.

const SIZE := 0.5
const THICK := 0.045

var _mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(1, 1, 1, 0.95)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var half := SIZE * 0.5 - THICK * 0.5
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(SIZE - THICK * 2.0, 0.02, THICK)
		bar.mesh = bm
		bar.material_override = _mat
		bar.rotation.y = i * PI * 0.5
		bar.position = Vector3(0, 0, half).rotated(Vector3.UP, i * PI * 0.5)
		add_child(bar)
	for i in 4:
		var dot := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = THICK * 0.5
		cm.bottom_radius = THICK * 0.5
		cm.height = 0.02
		cm.radial_segments = 10
		dot.mesh = cm
		dot.material_override = _mat
		dot.position = Vector3(half, 0, half).rotated(Vector3.UP, i * PI * 0.5)
		add_child(dot)


## build-8q: warn = amber (e.g. a seed that won't ripen before its season ends).
func set_state(ok: bool, warn := false) -> void:
	_mat.albedo_color = Color(1.0, 0.71, 0.23, 0.95) if warn else (Color(1, 1, 1, 0.95) if ok else Color(1, 1, 1, 0.35))


func _process(delta: float) -> void:
	_t += delta
	var s := 1.0 + sin(_t * 5.0) * 0.04
	scale = Vector3(s, 1, s)
