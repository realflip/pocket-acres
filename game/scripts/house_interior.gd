extends Node3D
## build-8u: inside your house. A cutaway diorama of its own (back walls only), far from the
## farm, with its own camera bounds, like market day. It grows with the house: the cabin is one
## room, the cottage two, the farmhouse three (bedroom, kitchen, living room).
## Click / tap furniture to use it: bed (sleep), wardrobe (change outfit), stove (cook),
## sofa (rest), radio (music on/off), doormat (go outside). Decorate: buy furniture
## (Kenney Furniture Kit, CC0) and place, turn or store it; saved in Game.interior.

signal left_house(action: String) # "" or "sleep"

const ChibiScript := preload("res://scripts/chibi.gd")
const ORIGIN := Vector3(300, 0, 0)
const DIR := "res://assets/furniture/"
const SCALE := 1.25
const DEPTH := 5.0
const WALK := 1.8
## Decor you can buy: id -> [model, price, name].
const DECOR := {
	"plant": ["pottedPlant", 120, "Potted plant"],
	"plant_small": ["plantSmall1", 60, "Little plant"],
	"lamp": ["lampRoundFloor", 180, "Floor lamp"],
	"rug": ["rugRounded", 150, "Round rug"],
	"rug_long": ["rugRectangle", 200, "Long rug"],
	"bookcase": ["bookcaseOpen", 300, "Bookcase"],
	"table": ["tableRound", 250, "Round table"],
	"chair": ["chairCushion", 120, "Chair"],
	"armchair": ["loungeChairRelax", 400, "Armchair"],
	"side_table": ["sideTableDrawers", 160, "Side table"],
	"tv": ["televisionVintage", 600, "Old television"],
	"bench": ["benchCushion", 220, "Cushioned bench"],
	"coat_rack": ["coatRackStanding", 80, "Coat rack"],
	"bear": ["bear", 90, "Teddy bear"],
}

var main: Node3D
var width := 6.0
var me: Node3D
var buttons := {}
var decorating := false
var holding := "" # decor id in hand while decorating
var hold_rot := 0
var uses := {} # action -> Vector3 spot (local)

var _goal := Vector3.INF
var _then := ""
var _cam_keep := {}
var _bar: Control
var _ghost: Node3D
var _decor_root: Node3D


func _ready() -> void:
	position = ORIGIN
	var lvl := Game.house_level() if Game.has_method("house_level") else 1
	width = 6.0 if lvl <= 1 else (8.0 if lvl == 2 else 10.0)
	_build_rooms(lvl)
	_decor_root = Node3D.new()
	add_child(_decor_root)
	_place_decor()
	me = ChibiScript.new()
	me.setup(str(Game.look.get("outfit", "a")), str(Game.look.get("gender", "m")))
	me.scale = Vector3.ONE * 0.55
	me.position = Vector3(0, 0, 1.8)
	me.rotation.y = PI
	add_child(me)


# ---------- building the rooms ----------
func _model(file: String) -> Node3D:
	var pivot := Node3D.new()
	var p := DIR + file + ".glb"
	if not ResourceLoader.exists(p):
		return pivot
	var m: Node3D = ModelUtil.load_model(p)
	m.scale = Vector3.ONE * SCALE
	pivot.add_child(m)
	# Centre its footprint on the pivot, bottom on the floor.
	var box := _aabb(m)
	m.position = Vector3(-(box.position.x + box.size.x * 0.5), -box.position.y, -(box.position.z + box.size.z * 0.5))
	return pivot


func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var n: Node = mi
		while n != null and n != root.get_parent() and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _put(file: String, at: Vector3, rot := 0.0, use := "") -> Node3D:
	var n := _model(file)
	n.position = at
	n.rotation.y = rot
	add_child(n)
	if use != "":
		uses[use] = at + Vector3(0, 0, 0.75).rotated(Vector3.UP, rot)
		n.set_meta("use", use)
	return n


func _build_rooms(lvl: int) -> void:
	var floor_m := FarmPieces.mat("c9965e")
	var board_m := FarmPieces.mat("b9874f")
	var wall_m := FarmPieces.mat("f1e4c8")
	var trim_m := FarmPieces.mat("8a5a36")
	var hw := width * 0.5
	var hd := DEPTH * 0.5
	# Base block, like the farm's island, so the room floats nicely.
	FarmPieces._box(self, Vector3(width + 0.6, 0.6, DEPTH + 0.6), Vector3(0, -0.32, 0), FarmPieces.mat("7cb35a"))
	FarmPieces._box(self, Vector3(width, 0.06, DEPTH), Vector3(0, -0.01, 0), floor_m)
	for k in int(width / 0.5):
		if k % 2 == 1:
			FarmPieces._box(self, Vector3(0.5, 0.062, DEPTH), Vector3(-hw + 0.25 + k * 0.5, -0.008, 0), board_m)
	# Back and left walls (the front and right are cut away so you can see in).
	FarmPieces._box(self, Vector3(width, 1.7, 0.12), Vector3(0, 0.85, -hd), wall_m)
	FarmPieces._box(self, Vector3(0.12, 1.7, DEPTH), Vector3(-hw, 0.85, 0), wall_m)
	FarmPieces._box(self, Vector3(width, 0.08, 0.14), Vector3(0, 0.04, -hd + 0.01), trim_m)
	# A window on the back wall of each room.
	var rooms := 1 if lvl <= 1 else (2 if lvl == 2 else 3)
	var rw := width / rooms
	for r in rooms:
		var cx := -hw + rw * (r + 0.5)
		FarmPieces._box(self, Vector3(0.8, 0.6, 0.02), Vector3(cx, 1.05, -hd + 0.07), FarmPieces.mat("a9d6ea"))
		FarmPieces._box(self, Vector3(0.9, 0.06, 0.06), Vector3(cx, 0.73, -hd + 0.08), trim_m)
		if r > 0:
			# Low partition with a doorway gap at the front.
			var px := -hw + rw * r
			FarmPieces._box(self, Vector3(0.1, 1.0, DEPTH * 0.55), Vector3(px, 0.5, -hd + DEPTH * 0.275), wall_m)
	# Furniture you use.
	var bx := -hw + 0.9
	_put("bedDouble" if lvl >= 3 else "bedSingle", Vector3(bx, 0, -hd + 0.75), 0.0, "bed")
	_put("bookcaseClosedDoors", Vector3(bx + 1.35, 0, -hd + 0.35), 0.0, "wardrobe")
	var kx := -hw + rw * (1.5 if rooms >= 2 else 0.5) + (0.0 if rooms >= 2 else 0.6)
	_put("kitchenStove", Vector3(kx - 0.35, 0, -hd + 0.4), 0.0, "stove")
	_put("kitchenCabinet", Vector3(kx + 0.3, 0, -hd + 0.4))
	_put("kitchenFridgeSmall", Vector3(kx + 0.9, 0, -hd + 0.4))
	_put("table", Vector3(kx + 0.2, 0, 0.1))
	var lx := (-hw + rw * 2.5) if rooms >= 3 else (hw - 1.3)
	_put("loungeSofa", Vector3(lx, 0, -hd + 0.6), 0.0, "sofa")
	_put("sideTable", Vector3(lx + 1.05, 0, -hd + 0.45))
	_put("radio", Vector3(lx + 1.05, 0.48, -hd + 0.45), 0.0, "radio")
	_put("rugDoormat", Vector3(0, 0, hd - 0.35), 0.0, "door")
	uses["door"] = Vector3(0, 0, hd - 0.35)


# ---------- decor ----------
func _place_decor() -> void:
	for c in _decor_root.get_children():
		c.queue_free()
	for e in Game.interior.get("placed", []):
		if not DECOR.has(str(e.id)):
			continue
		var n := _model(DECOR[str(e.id)][0])
		n.position = Vector3(float(e.x), 0, float(e.z))
		n.rotation.y = int(e.r) * PI / 2.0
		n.set_meta("decor", e)
		_decor_root.add_child(n)


func buy(id: String) -> bool:
	if not DECOR.has(id) or Game.coins < int(DECOR[id][1]):
		return false
	Game.add_coins(-int(DECOR[id][1]))
	_hold(id)
	return true


func _hold(id: String) -> void:
	holding = id
	hold_rot = 0
	if _ghost:
		_ghost.queue_free()
	_ghost = _model(DECOR[id][0])
	add_child(_ghost)
	_ghost.position = Vector3(0, 0, 0.6)
	_refresh_bar()


## Put what you hold down at local point p (snapped to a 0.25 grid, inside the room).
func place_at(p: Vector3) -> bool:
	if holding == "":
		return false
	var x := snappedf(clampf(p.x, -width * 0.5 + 0.3, width * 0.5 - 0.3), 0.25)
	var z := snappedf(clampf(p.z, -DEPTH * 0.5 + 0.3, DEPTH * 0.5 - 0.6), 0.25)
	var placed: Array = Game.interior.get("placed", [])
	placed.append({"id": holding, "x": x, "z": z, "r": hold_rot})
	Game.interior["placed"] = placed
	holding = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	Sfx.play("select", -4.0)
	_place_decor()
	_refresh_bar()
	main.save_game()
	return true


## While decorating, clicking a piece picks it up again.
func pick_up_at(p: Vector3) -> bool:
	var best := -1
	var best_d := 0.6
	var placed: Array = Game.interior.get("placed", [])
	for i in placed.size():
		var d := Vector2(float(placed[i].x) - p.x, float(placed[i].z) - p.z).length()
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return false
	var e: Dictionary = placed[best]
	placed.remove_at(best)
	_hold(str(e.id))
	hold_rot = int(e.r)
	_place_decor()
	return true


func store_held() -> void:
	if holding == "":
		return
	var st: Dictionary = Game.interior.get("stock", {})
	st[holding] = int(st.get(holding, 0)) + 1
	Game.interior["stock"] = st
	holding = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_refresh_bar()


func take_from_stock(id: String) -> void:
	var st: Dictionary = Game.interior.get("stock", {})
	if int(st.get(id, 0)) <= 0:
		return
	st[id] = int(st[id]) - 1
	if int(st[id]) <= 0:
		st.erase(id)
	_hold(id)


# ---------- start / leave ----------
func begin() -> void:
	var cam = main.camera
	_cam_keep = {"target": cam.target, "zoom": cam.zoom, "bounds": cam.bounds}
	cam.bounds = Rect2(ORIGIN.x - width * 0.5, ORIGIN.z - 3.0, width, 6.0)
	cam.target = me
	cam._focus = me.global_position + Vector3(0, 0.5, 0)
	cam.zoom = 6.5 + (width - 6.0) * 0.35
	cam.size = cam.zoom
	_open_bar()


func leave(action := "") -> void:
	if _bar and is_instance_valid(_bar):
		_bar.queue_free()
	var cam = main.camera
	if not _cam_keep.is_empty():
		cam.bounds = _cam_keep.bounds
		cam.target = _cam_keep.target
		cam.zoom = _cam_keep.zoom
		if cam.target:
			cam._focus = cam.target.global_position
	left_house.emit(action)


# ---------- every frame ----------
func _process(delta: float) -> void:
	if main and main.player:
		main.player.input_enabled = false # stays put outside while you're in here
	if _goal != Vector3.INF and me:
		var to := _goal - me.position
		to.y = 0
		if to.length() < 0.06:
			_goal = Vector3.INF
			me.state = "Idle"
			var act := _then
			_then = ""
			if act != "":
				use(act)
		else:
			me.state = "Walk"
			me.position += to.normalized() * minf(to.length(), WALK * delta)
			me.rotation.y = lerp_angle(me.rotation.y, atan2(to.x, to.z), delta * 10.0)
	if _ghost and holding != "":
		var p := _mouse_floor()
		if p != Vector3.INF:
			_ghost.position = Vector3(snappedf(p.x, 0.25), 0, snappedf(p.z, 0.25))
		_ghost.rotation.y = hold_rot * PI / 2.0


func _mouse_floor() -> Vector3:
	var vp := get_viewport()
	if vp == null:
		return Vector3.INF
	return _floor_at(vp.get_mouse_position())


func _floor_at(screen: Vector2) -> Vector3:
	var cam: Camera3D = main.camera
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector3.INF
	var t := (global_position.y - from.y) / dir.y
	return to_local(from + dir * t)


func _unhandled_input(event: InputEvent) -> void:
	var pos := Vector2.INF
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and holding != "":
		hold_rot = (hold_rot + 1) % 4
		get_viewport().set_input_as_handled()
		return
	if pos == Vector2.INF:
		return
	if main.hud.is_modal_open():
		return
	get_viewport().set_input_as_handled()
	click_floor(_floor_at(pos))


## A click on the floor at local point p (tests call this directly).
func click_floor(p: Vector3) -> void:
	if p == Vector3.INF:
		return
	if decorating:
		if holding != "":
			place_at(p)
		else:
			pick_up_at(p)
		return
	# The nearest thing you can use, else just walk there.
	var best := ""
	var best_d := 0.8
	for k in uses:
		var d := Vector2(uses[k].x - p.x, uses[k].z - p.z).length()
		var d2 := d
		for c in get_children():
			if c.has_meta("use") and c.get_meta("use") == k:
				d2 = minf(d, Vector2(c.position.x - p.x, c.position.z - p.z).length())
		if d2 < best_d:
			best_d = d2
			best = k
	walk_to(uses[best] if best != "" else p, best)


func walk_to(p: Vector3, then := "") -> void:
	_goal = Vector3(clampf(p.x, -width * 0.5 + 0.3, width * 0.5 - 0.3), 0, clampf(p.z, -DEPTH * 0.5 + 0.3, DEPTH * 0.5 - 0.2))
	_then = then


func use(act: String) -> void:
	match act:
		"door":
			leave("")
		"bed":
			var p = main.ConfirmPanelScript.new()
			p.title = "Go to bed?"
			p.text = "It's %s. Sleeping ends the day; you'll wake up at 6 AM with full energy." % Game.time_text(Game.minutes)
			p.yes_text = "Sleep"
			p.yes_icon = "bed"
			p.confirmed.connect(func():
				main.hud.close_modal()
				leave("sleep"))
			p.closed.connect(func(): main.hud.close_modal())
			main.hud.open_modal(p)
		"stove":
			main.open_kitchen()
		"sofa":
			var why := Game.rest_block()
			if why != "":
				Game.toast.emit(why, "bench")
				return
			await main.hud.fade_to(0.6, "Resting on the sofa...", 0.4)
			var got := Game.rest()
			await get_tree().create_timer(0.4).timeout
			await main.hud.fade_to(0.0, "", 0.4)
			Game.toast.emit("A good rest on the sofa: +%d energy (it's %s)" % [got, Game.time_text()], "bench")
		"radio":
			var bus := AudioServer.get_bus_index("Music")
			if bus >= 0:
				var mute := not AudioServer.is_bus_mute(bus)
				AudioServer.set_bus_mute(bus, mute)
				Game.toast.emit("Radio off" if mute else "Radio on: a little country tune", "music" if ResourceLoader.exists("res://ui/icons/music.png") else "heart")
		"wardrobe":
			_wardrobe()


func _wardrobe() -> void:
	var parts := UiKit.modal("Wardrobe", 620)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	body.add_child(UiKit.label("Pick an outfit.", 20, UiKit.MUTED))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var names := {"a": "Sprout", "b": "Haru", "c": "Mochi", "d": "Pip"}
	for o in names:
		var b := UiKit.button(names[o], "green" if Game.look.get("outfit", "a") == o else "tan", 20)
		var oo: String = o
		b.pressed.connect(func():
			Game.set_look(oo, str(Game.look.get("gender", "m")))
			_redress()
			main.hud.close_modal())
		row.add_child(b)
		buttons["outfit:" + o] = b
	var done := UiKit.button("Done", "tan", 20)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(func(): main.hud.close_modal())
	body.add_child(done)
	main.hud.open_modal(root)


func _redress() -> void:
	var at := me.position
	var rot := me.rotation.y
	me.queue_free()
	me = ChibiScript.new()
	me.setup(str(Game.look.get("outfit", "a")), str(Game.look.get("gender", "m")))
	me.scale = Vector3.ONE * 0.55
	me.position = at
	me.rotation.y = rot
	add_child(me)
	main.camera.target = me
	if me.has_method("emote"):
		me.emote("happy")


# ---------- the bar at the top ----------
func _open_bar() -> void:
	_bar = PanelContainer.new()
	_bar.name = "InsideBar"
	(_bar as PanelContainer).add_theme_stylebox_override("panel", UiKit.kraft(true, 16, 10))
	# Just above the hotbar, so it doesn't cover the rooms (the bedroom sits at the top).
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -150
	main.hud.add_child(_bar)
	_refresh_bar()


func _refresh_bar() -> void:
	if _bar == null or not is_instance_valid(_bar):
		return
	for c in _bar.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_bar.add_child(v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var title := "Decorating: %s" % ("click to place it, right-click or Turn to rotate" if holding != "" else "click a piece to move it, or buy one") if decorating \
		else "Inside: click the bed, wardrobe, stove, sofa or radio"
	h.add_child(UiKit.label(title, 18, UiKit.DARK))
	var dec := UiKit.button("Done decorating" if decorating else "Decorate", "gold" if not decorating else "green", 18)
	dec.pressed.connect(func():
		decorating = not decorating
		if not decorating:
			store_held()
		_refresh_bar())
	h.add_child(dec)
	buttons["decorate"] = dec
	if holding != "":
		var tb := UiKit.button("Turn", "tan", 18)
		tb.pressed.connect(func(): hold_rot = (hold_rot + 1) % 4)
		h.add_child(tb)
		var sb := UiKit.button("Store it", "tan", 18)
		sb.pressed.connect(store_held)
		h.add_child(sb)
		buttons["store"] = sb
	var out := UiKit.button("Go outside", "green", 18)
	out.pressed.connect(func(): leave(""))
	h.add_child(out)
	buttons["outside"] = out
	if decorating and holding == "":
		var shop := HFlowContainer.new()
		shop.custom_minimum_size.x = 900
		shop.add_theme_constant_override("h_separation", 8)
		shop.add_theme_constant_override("v_separation", 6)
		v.add_child(shop)
		var st: Dictionary = Game.interior.get("stock", {})
		for id in DECOR:
			var have := int(st.get(id, 0))
			var b := UiKit.button("%s %s" % [DECOR[id][2], ("(stored ×%d)" % have) if have > 0 else ("%d" % int(DECOR[id][1]))], "tan", 15)
			var iid: String = id
			if have > 0:
				b.pressed.connect(func(): take_from_stock(iid))
			else:
				b.disabled = Game.coins < int(DECOR[id][1])
				b.pressed.connect(func():
					if buy(iid):
						Sfx.play("coin", -4.0))
			shop.add_child(b)
			buttons["buy:" + id] = b
