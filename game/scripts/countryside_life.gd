extends Node3D
## Life beyond your fence (blank-canvas farms): villagers strolling along the country road,
## the mail carrier coming up the lane to your mailbox each morning, a little train on the
## far railway now and then, and someone out fishing in a rowboat on the pond.

const ChibiScript := preload("res://scripts/chibi.gd")

var main: Node3D
var world: Node3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _walkers: Array[Dictionary] = []
var _next_walker := 6.0
var _mail: Dictionary = {}
var _mail_day := -1
var _train: Node3D
var _train_x := 99.0
var _next_train := 25.0
var _train_smoke: CPUParticles3D
var _boat: Node3D
var _boat_t := 0.0
# A neighbour dropping by your mailbox (one a day), and festival days.
var _visit: Dictionary = {}
var _visit_day := -1
var _fest_key := ""
var _fest_deco: Node3D = null
var _fest_people := {} # villager id -> chibi
var _next_firework := 0.0


func setup(m: Node3D) -> void:
	main = m
	world = m.world
	_rng.randomize()
	_make_train()
	_make_boat()


func _daytime() -> bool:
	var h := Game.hour()
	return h >= 7.0 and h < 19.5


func _calm() -> bool:
	return not Game.weather in ["storm"]


# ---------- people ----------
func _person(outfit: String, gender: String, scale_by := 0.55) -> Node3D:
	var c := ChibiScript.new()
	c.setup(outfit, gender)
	c.scale = Vector3.ONE * scale_by
	c.state = "Walk"
	add_child(c)
	return c


func _road_points(from_east: bool) -> Array[Vector3]:
	var z: float = world.road_z_world + _rng.randf_range(-0.25, 0.25)
	var edge := float(Game.LAND_SIZE) * 0.5 + 5.5
	var out: Array[Vector3] = []
	out.append(Vector3(edge if from_east else -edge, 0, z))
	out.append(Vector3(-edge if from_east else edge, 0, z))
	return out


func _spawn_walker() -> void:
	var pts := _road_points(_rng.randf() < 0.5)
	var n := _person(["a", "b", "c", "d"][_rng.randi() % 4], "m" if _rng.randf() < 0.5 else "f")
	n.position = pts[0]
	_walkers.append({"node": n, "path": [pts[1]], "speed": _rng.randf_range(0.7, 1.0), "wait": 0.0})


func _update_walkers(delta: float) -> void:
	_next_walker -= delta
	if _next_walker <= 0.0:
		_next_walker = _rng.randf_range(25.0, 55.0)
		if _daytime() and _calm() and _walkers.size() < 3:
			_spawn_walker()
	for w in _walkers.duplicate():
		if _step(w, delta):
			(w.node as Node3D).queue_free()
			_walkers.erase(w)


## Move a person along their path. Returns true when they've reached the end.
func _step(w: Dictionary, delta: float) -> bool:
	var n: Node3D = w.node
	if float(w.wait) > 0.0:
		w.wait = float(w.wait) - delta
		n.state = "Idle"
		return false
	var path: Array = w.path
	if path.is_empty():
		return true
	var to: Vector3 = (path[0] as Vector3) - n.position
	to.y = 0
	if to.length() < 0.05:
		path.remove_at(0)
		if w.has("pause_at") and path.size() == int(w.pause_at):
			w.wait = 3.0
			w.erase("pause_at")
			if w.has("on_pause"):
				(w.on_pause as Callable).call()
		return path.is_empty()
	n.state = "Walk"
	n.position += to.normalized() * minf(to.length(), float(w.speed) * delta)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), delta * 8.0)
	return false


## Each morning around ten the mail carrier walks up the lane to your mailbox and back.
func _update_mail(delta: float) -> void:
	if _mail.is_empty():
		if _mail_day != Game.day and Game.minutes >= 10 * 60 and Game.minutes < 12 * 60 and world.mailbox_pos != Vector3.INF:
			_mail_day = Game.day
			var pts := _road_points(true)
			var lane := Vector3(Game.tile_world(Game.LANE_X, 0).x, 0, world.road_z_world - 0.3)
			var box: Vector3 = world.mailbox_pos + Vector3(-0.1, 0, 0.45)
			var n := _person("a", "f" if Game.day % 2 == 0 else "m", 0.56)
			# A satchel, so you can tell it's the mail.
			var bag := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.22, 0.24, 0.1)
			bag.mesh = bm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("3f6fb0")
			bag.material_override = m
			bag.position = Vector3(0.28, 0.55, 0)
			n.add_child(bag)
			n.position = pts[0]
			var hello := func() -> void:
				var p: Node3D = main.player
				if p and p.global_position.distance_to(box) < 9.0:
					Game.toast.emit("The mail carrier waves hello", "heart")
			_mail = {"node": n, "path": [lane, box, lane, pts[0]], "speed": 1.1, "wait": 0.0, "pause_at": 2, "on_pause": hello}
		return
	if _step(_mail, delta):
		(_mail.node as Node3D).queue_free()
		_mail = {}


# ---------- the train ----------
func _make_train() -> void:
	_train = Node3D.new()
	_train.name = "Train"
	add_child(_train)
	var red := FarmPieces.mat("c4483e", 0.5)
	var dark := FarmPieces.mat("2a2624", 0.6)
	var cream := FarmPieces.mat("f4efe6", 0.6)
	var green := FarmPieces.mat("4f8a5a", 0.6)
	var glass := FarmPieces.mat("9fd3e8", 0.15)
	# Engine (front is +X): boiler, cab, chimney, wheels.
	FarmPieces._cyl(_train, 0.22, 0.22, 0.8, Vector3(0.3, 0.38, 0), red).rotation.z = PI / 2.0
	FarmPieces._box(_train, Vector3(0.45, 0.55, 0.5), Vector3(-0.25, 0.45, 0), red)
	FarmPieces._box(_train, Vector3(0.5, 0.06, 0.56), Vector3(-0.25, 0.75, 0), dark)
	FarmPieces._box(_train, Vector3(0.3, 0.2, 0.52), Vector3(-0.25, 0.56, 0), glass)
	FarmPieces._cyl(_train, 0.06, 0.08, 0.22, Vector3(0.55, 0.68, 0), dark)
	FarmPieces._box(_train, Vector3(1.25, 0.1, 0.5), Vector3(0.05, 0.16, 0), dark)
	var smoke_at := Marker3D.new()
	smoke_at.position = Vector3(0.55, 0.8, 0)
	_train.add_child(smoke_at)
	_train_smoke = CPUParticles3D.new()
	_train_smoke.amount = 18
	_train_smoke.lifetime = 2.0
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	_train_smoke.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.95, 0.95, 0.97, 0.6)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.vertex_color_use_as_albedo = true
	_train_smoke.material_override = mm
	_train_smoke.direction = Vector3(0, 1, 0)
	_train_smoke.initial_velocity_min = 0.6
	_train_smoke.initial_velocity_max = 0.9
	_train_smoke.gravity = Vector3(-0.6, 0.1, 0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0))
	_train_smoke.color_ramp = g
	_train_smoke.local_coords = false
	smoke_at.add_child(_train_smoke)
	# Two carriages.
	for k in 2:
		var cx := -1.05 - k * 1.05
		FarmPieces._box(_train, Vector3(0.95, 0.45, 0.48), Vector3(cx, 0.45, 0), green if k == 0 else cream)
		FarmPieces._box(_train, Vector3(1.0, 0.06, 0.54), Vector3(cx, 0.7, 0), dark)
		for wx in [-0.25, 0.0, 0.25]:
			FarmPieces._box(_train, Vector3(0.16, 0.14, 0.5), Vector3(cx + wx, 0.52, 0), glass)
		FarmPieces._box(_train, Vector3(0.95, 0.1, 0.44), Vector3(cx, 0.16, 0), dark)
	for wx in [0.45, 0.1, -0.25, -0.8, -1.3, -1.85, -2.35]:
		for sz in [-0.24, 0.24]:
			var w := FarmPieces._cyl(_train, 0.09, 0.09, 0.05, Vector3(wx, 0.1, sz), dark)
			w.rotation.x = PI / 2.0
	_train.visible = false


func _update_train(delta: float) -> void:
	var edge := float(Game.LAND_SIZE) * 0.5 + 9.0
	if _train.visible:
		_train_x += 2.4 * delta
		_train.position = Vector3(_train_x, 0.05, world.track_z)
		_train_smoke.emitting = true
		if _train_x > edge:
			_train.visible = false
			_train_smoke.emitting = false
		return
	_next_train -= delta
	if _next_train <= 0.0:
		_next_train = _rng.randf_range(70.0, 140.0)
		if Game.hour() >= 6.0 and Game.hour() < 22.0:
			_train_x = -edge
			_train.visible = true
			Sfx.play("truck", -20.0, 0.1)


# ---------- the boat ----------
const BOAT_MODEL := "res://assets/watercraft/boat-row-small.glb" # Kenney Watercraft Kit (CC0)
const BOAT_SCALE := 0.28 # the model is 2.4 long; ~0.66 on the pond
var _boat_out := 0.0 # 0 = tied up at the dock, 1 = out on the water (eases between)
var _fisher: Node3D
var _oars: Node3D # the Kenney model's paddles: stowed (hidden) while tied up


func _make_boat() -> void:
	if world.pond_center == Vector3.INF:
		return
	_boat = Node3D.new()
	_boat.name = "Rowboat"
	add_child(_boat)
	var dark := FarmPieces.mat("7a4e2e", 0.8)
	if ResourceLoader.exists(BOAT_MODEL):
		var m := ModelUtil.load_model(BOAT_MODEL)
		m.name = "Hull"
		m.scale = Vector3.ONE * BOAT_SCALE
		m.rotation.y = PI / 2.0 # its length runs along +X like the rest of the boat
		_boat.add_child(m)
		_oars = m.find_child("paddles", true, false)
	else:
		var wood := FarmPieces.mat("a8754a", 0.8)
		FarmPieces._box(_boat, Vector3(0.62, 0.12, 0.3), Vector3(0, 0.06, 0), wood)
		FarmPieces._box(_boat, Vector3(0.06, 0.04, 0.28), Vector3(-0.05, 0.13, 0), dark)
	_fisher = Node3D.new()
	_fisher.name = "Fisher"
	_boat.add_child(_fisher)
	var fisher := ChibiScript.new()
	fisher.setup("b", "m")
	fisher.scale = Vector3.ONE * 0.33
	fisher.position = Vector3(-0.08, 0.05, 0)
	fisher.rotation.y = PI / 2.0
	fisher.riding = true
	_fisher.add_child(fisher)
	var rod := FarmPieces._cyl(_fisher, 0.006, 0.008, 0.6, Vector3(0.12, 0.36, 0.05), dark)
	rod.rotation.z = -0.9
	_boat_out = 1.0 if _fishing_weather() else 0.0
	_place_boat(0.0)


## Someone rows out to fish on calm days outside winter; otherwise the boat stays tied up.
func _fishing_weather() -> bool:
	return _daytime() and Game.season() != "winter" and not Game.weather in ["rain", "storm"]


func _update_boat(delta: float) -> void:
	if _boat == null:
		return
	_boat_out = move_toward(_boat_out, 1.0 if _fishing_weather() else 0.0, delta * 0.12)
	_place_boat(delta)


func _place_boat(delta: float) -> void:
	_boat_t += delta * 0.08
	var c: Vector3 = world.pond_center
	# The fishing loop sits a little off the dock side of the pond so the boat clears the dock.
	var loop := c + Vector3(0.15 + cos(_boat_t) * 0.55, 0.02, -0.1 + sin(_boat_t) * 0.32)
	var moor: Vector3 = world.boat_mooring if world.boat_mooring != Vector3.INF else loop
	var w := smoothstep(0.0, 1.0, _boat_out)
	var p := moor.lerp(loop, w)
	p.y = 0.02 + sin(_t * 1.6) * (0.004 + 0.006 * w)
	var d := p - _boat.position
	_boat.position = p
	# Heading: along the dock when tied up (or nearly), else the way it's going.
	var head: float = world.dock_yaw
	if w > 0.15 and d.length() > 0.0001:
		head = atan2(-d.z, d.x)
	_boat.rotation.y = lerp_angle(_boat.rotation.y, head, minf(1.0, delta * 2.0) if delta > 0.0 else 1.0)
	_boat.rotation.z = sin(_t * 1.3) * (0.015 + 0.025 * w)
	_fisher.visible = _boat_out > 0.0 or _fishing_weather()
	if _oars:
		_oars.visible = _fisher.visible


# ---------- neighbours ----------
const VISIT_WAIT := 75.0 # seconds a visitor lingers by the mailbox


func _villager_scale(id: String) -> float:
	return 0.46 if id == "taro" else 0.56


## Where a visitor stands: on the lane just past your mailbox, facing the farm.
func _visit_spot() -> Vector3:
	return Game.tile_world(Game.LANE_X, Game.GATE.y + 1) + Vector3(0.0, 0, 0.42)


## Which neighbour drops by today, and when (12:00 to 15:30).
func visit_plan(d: int) -> Array:
	var ids := Game.VILLAGERS.keys()
	return [ids[d % ids.size()], (12 * 60) + ((d * 47) % 8) * 30]


func _update_visit(delta: float) -> void:
	if _visit.is_empty():
		if not Game.has_village() or _visit_day == Game.day or Game.is_festival_day() or not _calm() \
				or world.mailbox_pos == Vector3.INF:
			return
		var plan := visit_plan(Game.day)
		if Game.minutes < int(plan[1]) or Game.minutes > 17 * 60:
			return
		_visit_day = Game.day
		start_visit(str(plan[0]))
		return
	var n: Node3D = _visit.node
	if _visit.stage == "wait":
		_visit.wait = float(_visit.wait) - delta
		n.state = "Idle"
		var p: Node3D = main.player
		var face := Vector3(n.position.x, 0, n.position.z - 1.0)
		if p and p.global_position.distance_to(n.position) < 3.0:
			face = p.global_position
		var to := face - n.position
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), delta * 5.0)
		if float(_visit.wait) <= 0.0:
			_visit.stage = "out"
			_visit.path = _visit.back
		return
	if _step(_visit, delta):
		if _visit.stage == "in":
			_visit.stage = "wait"
			_visit.wait = VISIT_WAIT
			Game.toast.emit("%s dropped by your mailbox. Say hello over the fence!" % Game.VILLAGERS[_visit.id].name, "heart")
		else:
			n.queue_free()
			_visit = {}


func start_visit(id: String) -> void:
	if not _visit.is_empty():
		(_visit.node as Node3D).queue_free()
	var info: Dictionary = Game.VILLAGERS[id]
	var from_east := Game.day % 2 == 0
	var pts := _road_points(from_east)
	var lane := Vector3(Game.tile_world(Game.LANE_X, 0).x, 0, world.road_z_world - 0.3)
	var n := _person(info.outfit, info.gender, _villager_scale(id))
	n.position = pts[0]
	_visit = {"node": n, "id": id, "stage": "in", "path": [lane, _visit_spot()], "back": [lane, pts[1]], "speed": 1.0, "wait": 0.0}


## The neighbour you just spoke to stays a little longer and waves.
func visitor_greet(_from: Vector3) -> void:
	if not _visit.is_empty() and _visit.stage == "wait":
		_visit.wait = maxf(float(_visit.wait), 12.0)
		if _visit.node.has_method("emote"):
			_visit.node.emote("wave")


func visitor_pos(id: String) -> Vector3:
	if not _visit.is_empty() and str(_visit.id) == id:
		return (_visit.node as Node3D).global_position
	if _fest_people.has(id):
		return (_fest_people[id] as Node3D).global_position
	return Vector3.INF


func visitor_id() -> String:
	return "" if _visit.is_empty() or _visit.stage != "wait" else str(_visit.id)


## A neighbour under the click (a visitor by the mailbox, or the festival crowd), or "".
func visitor_hit(p: Vector3) -> String:
	var flat := func(a: Vector3) -> float: return Vector2(a.x - p.x, a.z - p.z).length()
	if visitor_id() != "" and flat.call((_visit.node as Node3D).position) < 0.38:
		return visitor_id()
	for id in _fest_people:
		if flat.call((_fest_people[id] as Node3D).position) < 0.38:
			return id
	return ""


# ---------- festival days ----------
const FEST_COLORS := {
	"spring": ["f4a6c0", "fff3f6", "f7c6d6", "b5e0a0"],
	"summer": ["f2c14e", "e8604c", "6fa8c8", "fff7e8"],
	"autumn": ["e08a3c", "c4483e", "f2c14e", "8a5a36"],
	"winter": ["e8604c", "fff7e8", "6fa8c8", "f2c14e"],
}


func _update_festival(delta: float) -> void:
	var on := Game.is_festival_day()
	var key := Game.festival_key() if on else ""
	if key != _fest_key:
		_fest_key = key
		_clear_festival()
		if on:
			_build_festival()
	if not on:
		return
	# The village gathers on the lane from 8 am to 6 pm.
	var h := Game.hour()
	var crowd := h >= 8.0 and h < 18.0
	for id in _fest_people:
		(_fest_people[id] as Node3D).visible = crowd
	if crowd:
		var p: Node3D = main.player
		for id in _fest_people:
			var c: Node3D = _fest_people[id]
			var face := Vector3(c.position.x, 0, c.position.z - 1.0)
			if p and p.global_position.distance_to(c.position) < 3.0:
				face = p.global_position
			var to := face - c.position
			c.rotation.y = lerp_angle(c.rotation.y, atan2(to.x, to.z), delta * 4.0)
	# Fireworks on the night of the Firefly Festival.
	if Game.season() == "summer" and h >= 19.5 and h < 23.5:
		_next_firework -= delta
		if _next_firework <= 0.0:
			_next_firework = _rng.randf_range(0.9, 1.8)
			var at := Vector3(_rng.randf_range(-7.0, 7.0), _rng.randf_range(5.0, 7.0), world.road_z_world + _rng.randf_range(3.0, 7.0))
			var cols: Array = FEST_COLORS.summer
			Vfx.sparkle(self, at, Color(cols[_rng.randi() % cols.size()]), 46)


func _clear_festival() -> void:
	if _fest_deco:
		_fest_deco.queue_free()
		_fest_deco = null
	for id in _fest_people:
		(_fest_people[id] as Node3D).queue_free()
	_fest_people.clear()


func _build_festival() -> void:
	_fest_deco = Node3D.new()
	_fest_deco.name = "FestivalDeco"
	add_child(_fest_deco)
	var cols: Array = FEST_COLORS.get(Game.season(), FEST_COLORS.spring)
	var x := Game.tile_world(Game.LANE_X, 0).x
	var pole_m := FarmPieces.mat("8a5a36")
	# Two banner arches across the lane, with bunting and paper lanterns.
	for row in [Game.GATE.y + 2, Game.GATE.y + 5]:
		var z := Game.tile_world(Game.LANE_X, row).z
		if z > world.road_z_world - 0.6:
			continue
		for sx in [-0.62, 0.62]:
			FarmPieces._box(_fest_deco, Vector3(0.07, 1.6, 0.07), Vector3(x + sx, 0.8, z), pole_m)
		var n := 9
		for k in n:
			var t := float(k) / float(n - 1)
			var px := lerpf(x - 0.62, x + 0.62, t)
			var sag := 1.52 - sin(t * PI) * 0.16
			var flag := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.12, 0.14, 0.01)
			flag.mesh = pm
			flag.rotation.z = PI
			flag.position = Vector3(px, sag - 0.07, z)
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color(cols[k % cols.size()])
			flag.material_override = fm
			_fest_deco.add_child(flag)
		for sx in [-0.62, 0.62]:
			var lan := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.2
			lan.mesh = sm
			lan.position = Vector3(x + sx, 1.38, z + 0.08)
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color("ffb04a") if Game.season() != "spring" else Color("f7c6d6")
			lm.emission_enabled = true
			lm.emission = lm.albedo_color
			lm.emission_energy_multiplier = 1.4
			lan.material_override = lm
			_fest_deco.add_child(lan)
	# A table with a cloth by the mailbox, where baskets are judged.
	var tc := Game.tile_world(Game.LANE_X, Game.GATE.y + 3) + Vector3(0.55, 0, 0)
	FarmPieces._box(_fest_deco, Vector3(0.5, 0.36, 0.34), tc + Vector3(0, 0.18, 0), FarmPieces.mat("a37a50"))
	FarmPieces._box(_fest_deco, Vector3(0.54, 0.03, 0.38), tc + Vector3(0, 0.375, 0), FarmPieces.mat(str(cols[0])))
	# The neighbours, gathered on the lane.
	var ids := Game.VILLAGERS.keys()
	var spots := [Vector3(-0.42, 0, 0.0), Vector3(0.05, 0, 0.25), Vector3(-0.1, 0, 0.75)]
	for i in ids.size():
		var id: String = ids[i]
		var info: Dictionary = Game.VILLAGERS[id]
		var c := _person(info.outfit, info.gender, _villager_scale(id))
		c.state = "Idle"
		c.position = Game.tile_world(Game.LANE_X, Game.GATE.y + 2) + spots[i % spots.size()]
		c.rotation.y = PI
		_fest_people[id] = c


func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	_update_walkers(delta)
	_update_mail(delta)
	_update_visit(delta)
	_update_festival(delta)
	_update_train(delta)
	_update_boat(delta)
