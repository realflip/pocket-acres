extends Node3D
## The little farm tractor: big rear wheels, a red bonnet, a seat and an exhaust, with the
## attachment in use hitched on behind. Local +X is forward. Used two ways: parked on the farm
## (a clickable node in the world), and as the ride under the farmer while driving.

const CLICK_HALF := Vector2(0.95, 0.55)

var _att := "?"
var _body: Node3D
var _hitch: Node3D


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_build(_body)
	_hitch = Node3D.new()
	_hitch.position = Vector3(-0.72, 0, 0)
	add_child(_hitch)
	refresh()


## Rebuild the attachment if it changed.
func refresh() -> void:
	var att: String = Game.tractor.get("att", "")
	if att == _att:
		return
	_att = att
	for c in _hitch.get_children():
		c.queue_free()
	match att:
		"tiller": _tiller(_hitch)
		"seeder": _seeder(_hitch)
		"harvester": _harvester(_hitch)
		"plow": _plow(_hitch)
		"spreader": _spreader(_hitch)


func hit(p: Vector3) -> bool:
	var d := (p - global_position).rotated(Vector3.UP, -rotation.y)
	return absf(d.x + 0.2) < CLICK_HALF.x + 0.2 and absf(d.z) < CLICK_HALF.y


static func _build(root: Node3D) -> void:
	var art := FarmPieces.art_model("tractor")
	if art:
		root.add_child(art)
		return
	var red := FarmPieces.mat("c8423a", 0.5)
	var dark := FarmPieces.mat("33302d", 0.8)
	var hub := FarmPieces.mat("f2c94c", 0.5)
	var grey := FarmPieces.mat("6b6b6b", 0.5)
	FarmPieces._box(root, Vector3(1.1, 0.16, 0.36), Vector3(0.05, 0.38, 0), dark) # frame
	FarmPieces._box(root, Vector3(0.62, 0.36, 0.42), Vector3(0.35, 0.6, 0), red) # bonnet
	FarmPieces._box(root, Vector3(0.1, 0.3, 0.38), Vector3(0.68, 0.58, 0), grey) # grille
	for sz in [-0.12, 0.12]:
		FarmPieces._ball(root, 0.045, Vector3(0.73, 0.66, sz), FarmPieces.mat("fff3c4", 0.2))
	FarmPieces._cyl(root, 0.035, 0.035, 0.42, Vector3(0.45, 0.96, 0.13), dark) # exhaust
	FarmPieces._box(root, Vector3(0.4, 0.12, 0.5), Vector3(-0.2, 0.56, 0), red) # rear body
	FarmPieces._box(root, Vector3(0.26, 0.06, 0.3), Vector3(-0.25, 0.68, 0), FarmPieces.mat("3a3a3a", 0.7)) # seat
	FarmPieces._box(root, Vector3(0.06, 0.24, 0.3), Vector3(-0.38, 0.8, 0), FarmPieces.mat("3a3a3a", 0.7))
	var sw := FarmPieces._cyl(root, 0.09, 0.09, 0.02, Vector3(0.02, 0.86, 0), dark) # steering wheel
	sw.rotation.z = 0.9
	FarmPieces._cyl(root, 0.015, 0.015, 0.2, Vector3(0.08, 0.76, 0), dark).rotation.z = 0.9
	for sz in [-1, 1]:
		# Rear: big wheels with mudguards. Front: small ones.
		var w := FarmPieces._cyl(root, 0.32, 0.32, 0.16, Vector3(-0.25, 0.32, sz * 0.36), dark)
		w.rotation.x = PI / 2.0
		var h := FarmPieces._cyl(root, 0.13, 0.13, 0.17, Vector3(-0.25, 0.32, sz * 0.36), hub)
		h.rotation.x = PI / 2.0
		FarmPieces._box(root, Vector3(0.62, 0.05, 0.2), Vector3(-0.25, 0.66, sz * 0.36), red)
		var f := FarmPieces._cyl(root, 0.17, 0.17, 0.11, Vector3(0.5, 0.17, sz * 0.27), dark)
		f.rotation.x = PI / 2.0
		var fh := FarmPieces._cyl(root, 0.07, 0.07, 0.12, Vector3(0.5, 0.17, sz * 0.27), hub)
		fh.rotation.x = PI / 2.0


## build-9d: fertilizer spreader: a yellow funnel over a spinning disc, on two wheels.
static func _spreader(root: Node3D) -> void:
	var yellow := FarmPieces.mat("e8b83a", 0.5)
	var steel := FarmPieces.mat("8a8f96", 0.4)
	var dark := FarmPieces.mat("33302d", 0.8)
	FarmPieces._box(root, Vector3(0.36, 0.06, 0.06), Vector3(0.14, 0.32, 0), steel)
	FarmPieces._box(root, Vector3(0.44, 0.06, 0.62), Vector3(-0.22, 0.3, 0), steel)
	FarmPieces._cyl(root, 0.36, 0.13, 0.42, Vector3(-0.22, 0.58, 0), yellow)
	FarmPieces._cyl(root, 0.38, 0.38, 0.04, Vector3(-0.22, 0.79, 0), FarmPieces.mat("c98f22", 0.5))
	FarmPieces._cyl(root, 0.32, 0.32, 0.03, Vector3(-0.22, 0.8, 0), FarmPieces.mat("efe8d2", 0.95))
	FarmPieces._cyl(root, 0.2, 0.2, 0.025, Vector3(-0.34, 0.2, 0), steel)
	for sz in [-1, 1]:
		FarmPieces._cyl(root, 0.17, 0.17, 0.09, Vector3(-0.2, 0.17, sz * 0.38), dark).rotation.x = PI / 2.0
		FarmPieces._cyl(root, 0.07, 0.07, 0.1, Vector3(-0.2, 0.17, sz * 0.38), yellow).rotation.x = PI / 2.0


## build-9c: plow: a blue beam with four curved shares and a little land wheel.
static func _plow(root: Node3D) -> void:
	var blue := FarmPieces.mat("3f78a8", 0.5)
	var steel := FarmPieces.mat("a9aeb5", 0.35)
	FarmPieces._box(root, Vector3(0.36, 0.06, 0.06), Vector3(0.14, 0.32, 0), steel)
	FarmPieces._box(root, Vector3(0.1, 0.1, 1.42), Vector3(-0.08, 0.36, 0), blue)
	FarmPieces._box(root, Vector3(0.5, 0.07, 0.07), Vector3(-0.26, 0.4, 0), blue)
	for k in 4:
		var z := -0.54 + k * 0.36
		FarmPieces._box(root, Vector3(0.06, 0.3, 0.06), Vector3(-0.12, 0.24, z), blue).rotation.z = 0.2
		var share := FarmPieces._box(root, Vector3(0.05, 0.24, 0.26), Vector3(-0.16, 0.13, z + 0.04), steel)
		share.rotation = Vector3(0.25, 0.55, 0.35)
		FarmPieces._box(root, Vector3(0.18, 0.03, 0.07), Vector3(-0.07, 0.03, z - 0.04), steel).rotation.y = 0.4
	var w := FarmPieces._cyl(root, 0.13, 0.13, 0.07, Vector3(-0.48, 0.13, 0.0), FarmPieces.mat("33302d", 0.8))
	w.rotation.x = PI / 2.0


## Tiller: a frame with a spinning drum of curved tines.
static func _tiller(root: Node3D) -> void:
	var steel := FarmPieces.mat("8a8f96", 0.4)
	var orange := FarmPieces.mat("e0913a", 0.6)
	FarmPieces._box(root, Vector3(0.36, 0.06, 0.06), Vector3(0.14, 0.32, 0), steel)
	FarmPieces._box(root, Vector3(0.36, 0.22, 1.4), Vector3(-0.12, 0.3, 0), orange) # hood
	var drum := FarmPieces._cyl(root, 0.1, 0.1, 1.36, Vector3(-0.12, 0.14, 0), steel)
	drum.rotation.x = PI / 2.0
	for k in 7:
		FarmPieces._box(root, Vector3(0.04, 0.2, 0.03), Vector3(-0.12, 0.08, -0.6 + k * 0.2), steel).rotation.z = 0.5


## Seeder: a green seed hopper over a row of drop tubes.
static func _seeder(root: Node3D) -> void:
	var green := FarmPieces.mat("5f9a4a", 0.6)
	var steel := FarmPieces.mat("8a8f96", 0.4)
	FarmPieces._box(root, Vector3(0.36, 0.06, 0.06), Vector3(0.14, 0.32, 0), steel)
	FarmPieces._box(root, Vector3(0.1, 0.06, 1.4), Vector3(-0.1, 0.2, 0), steel)
	FarmPieces._box(root, Vector3(0.36, 0.3, 1.2), Vector3(-0.14, 0.5, 0), green)
	FarmPieces._box(root, Vector3(0.38, 0.04, 1.22), Vector3(-0.14, 0.66, 0), FarmPieces.mat("f2c94c", 0.5))
	for k in 5:
		FarmPieces._cyl(root, 0.025, 0.025, 0.3, Vector3(-0.1, 0.12, -0.5 + k * 0.25), steel)


## Harvester: a reel with yellow bats and a hopper box behind it.
static func _harvester(root: Node3D) -> void:
	var yellow := FarmPieces.mat("f2c94c", 0.5)
	var steel := FarmPieces.mat("8a8f96", 0.4)
	var green := FarmPieces.mat("4f8a3f", 0.6)
	FarmPieces._box(root, Vector3(0.36, 0.06, 0.06), Vector3(0.14, 0.32, 0), steel)
	FarmPieces._box(root, Vector3(0.42, 0.42, 0.8), Vector3(-0.2, 0.5, 0), green) # hopper
	FarmPieces._box(root, Vector3(0.44, 0.04, 0.82), Vector3(-0.2, 0.72, 0), yellow)
	FarmPieces._box(root, Vector3(0.2, 0.08, 1.45), Vector3(-0.5, 0.12, 0), steel) # cutter bar
	var reel := FarmPieces._cyl(root, 0.04, 0.04, 1.4, Vector3(-0.56, 0.3, 0), steel)
	reel.rotation.x = PI / 2.0
	for k in 4:
		var a := k * PI / 2.0
		FarmPieces._box(root, Vector3(0.03, 0.03, 1.36), Vector3(-0.56 + cos(a) * 0.14, 0.3 + sin(a) * 0.14, 0), yellow)
