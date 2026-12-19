extends Node3D
## build-8t: market day. Once a week (Game.MARKET_EVERY) you can rent a stall on the village
## square. Pick up to N kinds from the truck, set your own prices (50-200% of the base price),
## then watch shoppers come by for a couple of minutes: demand and your price decide whether
## each one buys. Prices can be changed while it runs. A small diorama of its own, far from
## the farm, with the camera moved over to it.

signal finished(earned: int)

const ChibiScript := preload("res://scripts/chibi.gd")
const ORIGIN := Vector3(0, 0, 300)
const OUTFITS := ["a", "b", "c", "d"]

var main: Node3D
var earned := 0
var sold := {} # id -> n
var picks: Array = [] # ids on the table
var price := {} # id -> factor 0.5..2.0
var duration: float = Game.MARKET_SECONDS
var speed := 1.0
var autoplay := false # tests: open with the default picks, no clicks
var customers := 0
var buyers := 0
var request_done := false
var rep0 := 0.0
var rent_paid := 0
var buttons := {}
var state := "" # setup, open, done

var _t := 0.0
var _next := 1.0
var _rng := RandomNumberGenerator.new()
var _shoppers: Array = []
var _anchor: Node3D
var _cam_keep := {}
var _ui: Control
var _rows := {}
var _time_fill: ColorRect
var _earned_l: Label
var _rep_l: Label
var _icons := {} # id -> Sprite3D on the table
var _setup: Control


func _ready() -> void:
	position = ORIGIN
	_rng.randomize()
	_build_square()


# ---------- the square ----------
func _build_square() -> void:
	var stone := FarmPieces.mat("cdb894")
	var grass := FarmPieces.mat("7cb35a")
	var dirt := FarmPieces.mat("8a5a3a")
	FarmPieces._box(self, Vector3(14, 0.4, 10), Vector3(0, -0.2, 0), grass)
	FarmPieces._box(self, Vector3(14.2, 1.4, 10.2), Vector3(0, -1.1, 0), dirt)
	FarmPieces._box(self, Vector3(11, 0.05, 6.5), Vector3(0, 0.02, 0.6), stone)
	# Neighbours' stalls, with crates.
	for sx in [-4.2, 4.2]:
		_stall(Vector3(sx, 0, -0.6), 1.6, ["e0607a", "f4efe6"] if sx < 0 else ["5a8fd0", "f4efe6"], true)
		FarmPieces.crate(self, Vector3(sx - 0.5, 0.78, -0.6), 0.24)
		FarmPieces.crate(self, Vector3(sx + 0.4, 0.78, -0.65), 0.24, 0.3)
	# Your stall: bigger with each upgrade.
	var lvl := int(Game.market.level)
	var w := 2.4 if lvl >= 2 else 1.8
	_stall(Vector3(0, 0, -0.4), w, ["d6452f", "f4efe6"], lvl >= 1)
	if lvl >= 3:
		var sign := Label3D.new()
		sign.text = Game.farm_title()
		sign.font = UiKit.font(true)
		sign.font_size = 48
		sign.pixel_size = 0.006
		sign.modulate = Color("5a3a22")
		sign.outline_size = 0
		sign.position = Vector3(0, 2.25, -0.38)
		add_child(sign)
		FarmPieces._box(self, Vector3(minf(2.2, 0.3 + sign.text.length() * 0.14), 0.36, 0.05), Vector3(0, 2.25, -0.42), FarmPieces.mat("f4e2b8"))
	# Trees and lamp posts round the edge.
	var tv := 0
	for p in [Vector3(-6, 0, -3.8), Vector3(6, 0, -3.8), Vector3(-6.2, 0, 3.6), Vector3(6.2, 0, 3.4)]:
		tv += 1
		var t: Node3D = FarmPieces.tree(tv)
		t.position = p
		add_child(t)
	for x in [-2.3, 2.3]:
		FarmPieces._box(self, Vector3(0.08, 1.8, 0.08), Vector3(x, 0.9, 2.6), FarmPieces.mat("3a3a3a"))
		FarmPieces._box(self, Vector3(0.22, 0.22, 0.22), Vector3(x, 1.85, 2.6), FarmPieces.mat("ffe8a0"))
	# You, behind the table.
	var me := ChibiScript.new()
	me.setup(str(Game.look.get("outfit", "a")), str(Game.look.get("gender", "m")))
	me.scale = Vector3.ONE * 0.55
	me.position = Vector3(0, 0, -1.0)
	me.name = "Farmer"
	add_child(me)
	_anchor = Node3D.new()
	_anchor.position = Vector3(0, 0, 0.6)
	add_child(_anchor)


func _stall(at: Vector3, w: float, stripes: Array, awning: bool) -> void:
	var wood := FarmPieces.mat("a8743c")
	FarmPieces._box(self, Vector3(w, 0.1, 0.7), at + Vector3(0, 0.75, 0), wood)
	FarmPieces._box(self, Vector3(w - 0.1, 0.62, 0.6), at + Vector3(0, 0.4, 0), FarmPieces.mat("8a5a36"))
	if not awning:
		return
	for x in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		FarmPieces._box(self, Vector3(0.07, 1.6, 0.07), at + Vector3(x, 0.8, -0.3), wood)
		FarmPieces._box(self, Vector3(0.07, 1.4, 0.07), at + Vector3(x, 0.7, 0.3), wood)
	var n := int(w / 0.3)
	for k in n:
		var sw := w / n
		var b := FarmPieces._box(self, Vector3(sw, 0.05, 0.9), at + Vector3(-w * 0.5 + sw * (k + 0.5), 1.58, 0.0), FarmPieces.mat(stripes[k % 2]))
		b.rotation.x = -0.25


func _put_on_table() -> void:
	for id in _icons:
		(_icons[id] as Node3D).queue_free()
	_icons.clear()
	var w := 2.4 if int(Game.market.level) >= 2 else 1.8
	for k in picks.size():
		var id: String = picks[k]
		var sp := Sprite3D.new()
		var p := "res://ui/icons/%s.png" % id
		if ResourceLoader.exists(p):
			sp.texture = load(p)
		sp.pixel_size = 0.0016
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var cols := ceili(picks.size() / 2.0)
		var row := k / cols
		var col := k % cols
		sp.position = Vector3(-w * 0.5 + (col + 0.5) * w / cols, 0.98 + row * 0.02, -0.55 + row * 0.28)
		add_child(sp)
		_icons[id] = sp


# ---------- start / stop ----------
func begin() -> void:
	var cam = main.camera
	_cam_keep = {"target": cam.target, "zoom": cam.zoom, "bounds": cam.bounds}
	cam.bounds = Rect2(ORIGIN.x - 6, ORIGIN.z - 6, 12, 12)
	cam.target = _anchor
	cam._focus = _anchor.global_position + Vector3(0, 0.5, 0)
	cam.zoom = 7.8
	cam.size = 7.8
	rep0 = float(Game.market.rep)
	_default_picks()
	if autoplay:
		open_stall()
	else:
		_show_setup()


func _restore_camera() -> void:
	var cam = main.camera
	if _cam_keep.is_empty():
		return
	cam.bounds = _cam_keep.bounds
	cam.target = _cam_keep.target
	cam.zoom = _cam_keep.zoom
	if cam.target:
		cam._focus = cam.target.global_position


## Up to the stall's number of kinds: the most valuable loads in the truck first.
func _default_picks() -> void:
	var have: Array = Game.cargo.keys().filter(func(id): return int(Game.ITEMS.get(id, {}).get("sell", 0)) > 0 and Game.cargo_count(id) > 0)
	have.sort_custom(func(a, b): return Game.cargo_count(a) * int(Game.ITEMS[a].sell) > Game.cargo_count(b) * int(Game.ITEMS[b].sell))
	picks = have.slice(0, int(Game.market_level().kinds))
	for id in picks:
		price[id] = price.get(id, 1.0)


func open_stall() -> void:
	if picks.is_empty():
		Game.toast.emit("Nothing to sell: load the truck with produce first", "truck")
		_finish(true)
		return
	rent_paid = Game.market_rent()
	Game.add_coins(-rent_paid)
	_close_setup()
	_put_on_table()
	state = "open"
	_t = 0.0
	_next = 1.0
	# A neighbour's request from last market day: they come first.
	var rq: Dictionary = Game.market.get("request", {})
	if not rq.is_empty() and rq.item in picks and Game.cargo_count(rq.item) >= int(rq.n):
		var got := Game.market_sell(str(rq.item), int(rq.n), Game.MARKET_REQUEST_BONUS)
		earned += got
		sold[rq.item] = int(sold.get(rq.item, 0)) + int(rq.n)
		Game.market.rep = minf(100.0, float(Game.market.rep) + 5.0)
		request_done = true
		Game.toast.emit("%s picked up the %s they asked for: +%d coins" % [rq.who, Game.item_name(rq.item).to_lower(), got], "heart")
		Game.market.request = {}
	_open_ui()
	Sfx.play("select", -2.0)


func _finish(skip := false) -> void:
	if state == "done":
		return
	state = "done"
	for s in _shoppers:
		if is_instance_valid(s.node):
			(s.node as Node3D).queue_free()
	_shoppers.clear()
	_close_ui()
	_close_setup()
	if skip:
		_restore_camera()
		finished.emit(0)
		return
	var next: Dictionary = Game.market_finish(_rng)
	_summary(next)


# ---------- every frame ----------
func _process(delta: float) -> void:
	if state != "open":
		return
	var dt := minf(delta, 0.05) * speed
	_t += dt
	_next -= dt
	if _next <= 0.0 and _t < duration - 6.0:
		var rep := float(Game.market.rep)
		var crowd: float = float(Game.market_level().crowd) * (0.75 + rep / 100.0 * 0.6)
		_next = _rng.randf_range(2.4, 4.6) / crowd
		_spawn_shopper()
	for s in _shoppers.duplicate():
		_step(s, dt)
	_update_ui()
	var left := 0
	for id in picks:
		left += Game.cargo_count(id)
	if _t >= duration or (left == 0 and _shoppers.is_empty()):
		if left == 0:
			Game.toast.emit("Sold out!", "coin")
		_finish()


func _spawn_shopper() -> void:
	var from_left := _rng.randf() < 0.5
	var n := ChibiScript.new()
	n.setup(OUTFITS[_rng.randi() % OUTFITS.size()], "m" if _rng.randf() < 0.5 else "f")
	n.scale = Vector3.ONE * _rng.randf_range(0.5, 0.58)
	n.state = "Walk"
	var z := _rng.randf_range(1.7, 2.6)
	n.position = Vector3(-6.5 if from_left else 6.5, 0, z)
	add_child(n)
	var front := Vector3(_rng.randf_range(-0.6, 0.6), 0, 0.45)
	var stops := _rng.randf() < 0.75 # a few just walk past
	var path: Array = []
	if stops:
		path = [Vector3(front.x, 0, z), front, Vector3(front.x, 0, z), Vector3(6.5 if from_left else -6.5, 0, z)]
	else:
		path = [Vector3(6.5 if from_left else -6.5, 0, z)]
	_shoppers.append({"node": n, "path": path, "wait": 0.0, "stops": stops, "asked": false, "speed": _rng.randf_range(0.9, 1.25)})


func _step(s: Dictionary, dt: float) -> void:
	var n: Node3D = s.node
	if float(s.wait) > 0.0:
		s.wait = float(s.wait) - dt
		n.state = "Idle"
		n.rotation.y = lerp_angle(n.rotation.y, PI, dt * 8.0) # face the stall
		return
	var path: Array = s.path
	if path.is_empty():
		n.queue_free()
		_shoppers.erase(s)
		return
	var to: Vector3 = (path[0] as Vector3) - n.position
	to.y = 0
	if to.length() < 0.05:
		path.remove_at(0)
		if s.stops and not s.asked and path.size() == 2:
			s.asked = true
			s.wait = 1.6
			_shop(n)
		return
	n.state = "Walk"
	n.position += to.normalized() * minf(to.length(), float(s.speed) * dt)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), dt * 8.0)


## A shopper at the table: picks what catches their eye (by demand), then buys if the price
## is right for how much they want it.
func _shop(n: Node3D) -> void:
	customers += 1
	var choice := ""
	var total := 0.0
	for id in picks:
		if Game.cargo_count(id) > 0:
			total += float(Game.market_demand(id))
	if total <= 0.0:
		_say(n, "Sold out?", false)
		return
	var r := _rng.randf() * total
	for id in picks:
		if Game.cargo_count(id) <= 0:
			continue
		r -= float(Game.market_demand(id))
		if r <= 0.0:
			choice = id
			break
	if choice == "":
		return
	var f: float = price.get(choice, 1.0)
	if _rng.randf() < Game.market_buy_chance(choice, f):
		var k := mini(Game.cargo_count(choice), _rng.randi_range(1, 3))
		var got := Game.market_sell(choice, k, f)
		earned += got
		buyers += 1
		sold[choice] = int(sold.get(choice, 0)) + k
		Sfx.play("coin", -6.0, 0.05)
		_say(n, "+%d" % got, true)
		if n.has_method("emote"):
			n.emote("happy")
	else:
		_say(n, "Too pricey" if f >= 1.3 else "Just looking", false)


func _say(n: Node3D, text: String, good: bool) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.font(true)
	l.font_size = 40
	l.pixel_size = 0.005
	l.modulate = Color("3f8a2e") if good else Color("8a5a36")
	l.outline_size = 10
	l.outline_modulate = Color("fff7e8")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = n.position + Vector3(0, 1.25, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.5, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1)
	tw.tween_callback(l.queue_free)


# ---------- setup card ----------
func _demand_word(id: String) -> String:
	var d := Game.market_demand(id)
	return "hot" if d >= 80 else ("good" if d >= 60 else ("slow" if d >= 35 else "cold"))


func _show_setup() -> void:
	state = "setup"
	var parts := UiKit.modal("Market day stall", 900)
	_setup = parts[0]
	var body: VBoxContainer = parts[1]
	var lv := Game.market_level()
	var rq: Dictionary = Game.market.get("request", {})
	var info := "Rent today: %d coins  ·  Reputation %d/100  ·  Stall: %s (up to %d kinds)" % [Game.market_rent(), roundi(float(Game.market.rep)), lv.name, int(lv.kinds)]
	if not rq.is_empty():
		info += "\n%s asked for %s: put them out and they'll buy them first at %d%% of the price." % [rq.who, Game.count_text(rq.item, int(rq.n)), roundi(Game.MARKET_REQUEST_BONUS * 100)]
	info += "\nPick what to put out (from your truck) and set your prices. Cheaper sells faster; hot items sell even when pricey. Fair prices build your reputation."
	var il := UiKit.label(info, 18, UiKit.MUTED, false)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	il.custom_minimum_size.x = 840
	body.add_child(il)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	body.add_child(list)
	var have: Array = Game.cargo.keys().filter(func(id): return int(Game.ITEMS.get(id, {}).get("sell", 0)) > 0 and Game.cargo_count(id) > 0)
	if have.is_empty():
		list.add_child(UiKit.label("Your truck has nothing to sell. Load produce into the truck at home first.", 18, UiKit.DARK, false))
	for id in have:
		list.add_child(_setup_row(id))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var nx: Dictionary = Game.market_next_level()
	if not nx.is_empty():
		var up := UiKit.button("Upgrade: %s (%d)" % [nx.name, int(nx.price)], "gold", 18)
		up.tooltip_text = str(nx.desc)
		up.disabled = Game.coins < int(nx.price)
		up.pressed.connect(func():
			if Game.market_upgrade():
				Sfx.play("coin", -2.0)
				_close_setup()
				for c in get_children():
					c.queue_free()
				_after_upgrade.call_deferred())
		row.add_child(up)
		buttons["upgrade"] = up
	var go := UiKit.button("Open the stall (rent %d)" % Game.market_rent(), "green", 22)
	go.disabled = have.is_empty() or Game.coins < Game.market_rent()
	go.pressed.connect(open_stall)
	row.add_child(go)
	buttons["open"] = go
	var no := UiKit.button("Not today", "tan", 20)
	no.pressed.connect(func(): _finish(true))
	row.add_child(no)
	buttons["not_today"] = no
	main.hud.open_modal(_setup)


func _after_upgrade() -> void:
	_build_square()
	main.camera.target = _anchor
	_show_setup()


func _setup_row(id: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var cb := CheckBox.new()
	cb.button_pressed = id in picks
	cb.focus_mode = Control.FOCUS_NONE
	cb.toggled.connect(func(on: bool):
		if on and not id in picks:
			if picks.size() >= int(Game.market_level().kinds):
				cb.set_pressed_no_signal(false)
				Game.toast.emit("Your stall holds %d kinds" % int(Game.market_level().kinds), "market")
				return
			picks.append(id)
			price[id] = price.get(id, 1.0)
		elif not on:
			picks.erase(id))
	h.add_child(cb)
	h.add_child(UiKit.icon(id, 30))
	var nm := UiKit.label("%s ×%d" % [Game.item_name(id), Game.cargo_count(id)], 18, UiKit.DARK)
	nm.custom_minimum_size.x = 190
	h.add_child(nm)
	var dl := UiKit.label("Demand: %s" % _demand_word(id), 16, UiKit.MUTED)
	dl.custom_minimum_size.x = 130
	h.add_child(dl)
	h.add_child(_price_slider(id, 220))
	return h


func _price_slider(id: String, w: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var s := HSlider.new()
	s.min_value = 50
	s.max_value = 200
	s.step = 10
	s.value = roundi(float(price.get(id, 1.0)) * 100.0)
	s.custom_minimum_size = Vector2(w, 28)
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var pl := UiKit.label("", 16, UiKit.DARK)
	pl.custom_minimum_size.x = 150
	h.add_child(pl)
	var upd := func(v: float):
		price[id] = v / 100.0
		pl.text = "%d each (%d%%)" % [Game.market_price(id, v / 100.0), roundi(v)]
	s.value_changed.connect(upd)
	upd.call(s.value)
	buttons["price:" + id] = s
	return h


func _close_setup() -> void:
	if _setup and is_instance_valid(_setup):
		if main.hud.modal == _setup:
			main.hud.close_modal()
		else:
			_setup.queue_free()
	_setup = null


# ---------- the panel while the stall is open ----------
func _open_ui() -> void:
	_ui = PanelContainer.new()
	_ui.name = "MarketDayPanel"
	(_ui as PanelContainer).add_theme_stylebox_override("panel", UiKit.kraft(true, 16, 12))
	_ui.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_ui.offset_left = -560
	_ui.offset_right = -20
	_ui.offset_top = -260
	_ui.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_ui.add_child(v)
	v.add_child(UiKit.label("Market day", 24, UiKit.DARK))
	var bar_bg := ColorRect.new()
	bar_bg.color = Color("e2cfae")
	bar_bg.custom_minimum_size = Vector2(500, 12)
	v.add_child(bar_bg)
	_time_fill = ColorRect.new()
	_time_fill.color = Color("f0a529")
	_time_fill.size = Vector2(0, 12)
	bar_bg.add_child(_time_fill)
	_earned_l = UiKit.label("", 18, UiKit.DARK)
	v.add_child(_earned_l)
	_rep_l = UiKit.label("", 16, UiKit.MUTED)
	v.add_child(_rep_l)
	for id in picks:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(UiKit.icon(id, 28))
		var nl := UiKit.label("", 16, UiKit.DARK)
		nl.custom_minimum_size.x = 120
		h.add_child(nl)
		h.add_child(_price_slider(id, 150))
		var dl := UiKit.label("", 15, UiKit.MUTED)
		dl.custom_minimum_size.x = 60
		h.add_child(dl)
		v.add_child(h)
		_rows[id] = {"name": nl, "demand": dl}
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	v.add_child(br)
	var sp := UiKit.button("Speed ×2", "tan", 16)
	sp.pressed.connect(func():
		speed = 2.0 if speed < 2.0 else 1.0
		sp.text = "Speed ×1" if speed >= 2.0 else "Speed ×2")
	br.add_child(sp)
	buttons["speed"] = sp
	var cl := UiKit.button("Close up early", "tan", 16)
	cl.pressed.connect(func(): _finish())
	br.add_child(cl)
	buttons["close_early"] = cl
	main.hud.add_child(_ui)
	_update_ui()


func _update_ui() -> void:
	if _ui == null or not is_instance_valid(_ui):
		return
	_time_fill.size.x = 500.0 * clampf(_t / duration, 0.0, 1.0)
	_earned_l.text = "Earned %d  ·  %d shoppers, %d bought" % [earned, customers, buyers]
	_rep_l.text = "Reputation %d/100" % roundi(float(Game.market.rep))
	for id in _rows:
		_rows[id].name.text = "%s ×%d" % [Game.item_name(id), Game.cargo_count(id)]
		_rows[id].demand.text = _demand_word(id)


func _close_ui() -> void:
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null


# ---------- the end ----------
func _summary(next: Dictionary) -> void:
	var parts := UiKit.modal("Market day is over", 640)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	var lines := PackedStringArray()
	for id in sold:
		lines.append("%s ×%d" % [Game.item_name(id), int(sold[id])])
	var dr := float(Game.market.rep) - rep0
	var t := "You earned %d coins (rent %d).\nSold: %s.\n%d shoppers stopped, %d bought. Reputation %d/100 (%s%d)." % [
		earned, rent_paid, ", ".join(lines) if not lines.is_empty() else "nothing", customers, buyers, roundi(float(Game.market.rep)), "+" if dr >= 0 else "", roundi(dr)]
	if not next.is_empty():
		t += "\n%s asks: could you bring %s next market day? They'll pay extra." % [next.who, Game.count_text(next.item, int(next.n))]
	var l := UiKit.label(t, 19, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 580
	body.add_child(l)
	var ok := UiKit.button("Back to the market", "green", 22)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		main.hud.close_modal()
		_restore_camera()
		finished.emit(earned))
	body.add_child(ok)
	buttons["summary_ok"] = ok
	main.hud.open_modal(root)
