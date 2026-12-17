extends SkeletonModifier3D
## build-7n: the classic farmer's tool motions. Sits on his Skeleton3D after the
## AnimationPlayer and turns the torso, head and arms on top of whatever pose the
## animation gave (player.gd sets `pose` each frame from ToolMotion).
## Axes are the farmer's own (X = his side axis, Y = up), turned into skeleton space.

var pose := {} # ToolMotion channels; empty = leave the animation alone
var model: Node3D # the farmer model (its basis gives the farmer's own axes)
var _bones := {}


func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		for n in ["Torso", "Head", "UpperArm.R", "UpperArm.L"]:
			_bones[n] = sk.find_bone(n)


func _process_modification() -> void:
	if pose.is_empty():
		return
	var sk := get_skeleton()
	if sk == null or model == null:
		return
	# The farmer's axes in skeleton space.
	var to_sk := sk.global_basis.orthonormalized().inverse() * model.global_basis.orthonormalized()
	var side := (to_sk * Vector3.RIGHT).normalized()
	var up := (to_sk * Vector3.UP).normalized()
	var fwd := (to_sk * Vector3.BACK).normalized()
	_turn(sk, "Torso", side, float(pose.lean) * 0.8)
	_turn(sk, "Torso", up, float(pose.twist))
	_turn(sk, "Head", side, float(pose.head))
	_turn(sk, "UpperArm.R", side, float(pose.ar))
	_turn(sk, "UpperArm.R", fwd, float(pose.ars))
	_turn(sk, "UpperArm.L", side, float(pose.al))
	_turn(sk, "UpperArm.L", fwd, float(pose.als))


## Turn one bone (and everything below it) about an axis through its joint.
func _turn(sk: Skeleton3D, bone: String, axis: Vector3, ang: float) -> void:
	var i: int = _bones.get(bone, -1)
	if i < 0 or absf(ang) < 0.0005:
		return
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(axis, ang) * g.basis
	sk.set_bone_global_pose(i, g)
