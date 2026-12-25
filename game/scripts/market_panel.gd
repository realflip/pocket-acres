extends Control
## Village market (build-9h, Marlon's pick: big cards, one stall at a time, and Today's deal on
## the right). Everything you sell or buy goes into the deal first; nothing changes hands until
## Make the deal. After that the same card is the receipt.

signal home_requested
signal stall_requested # build-8t: market day: rent a stall

## [tab, name on the button, sign, icon, cards a row]
const TABS := [["sell", "Sell", "Sell your harvest", "truck", 3], ["seeds", "Seeds", "Seed stall", "market", 4], ["hardware", "Hardware", "Hardware", "build", 4],
	["depot", "Depot", "Machine depot", "tractor", 3], ["ranch", "Ranch", "Animal ranch", "cow", 3]]
const PAPER := Color("fffaf0")
const EDGE := Color("dcc39c")
const TINT := Color("e6d3a6") # behind the big pictures
const LATE := Color("fbe6dc")
const RED := Color("a02c2c")
const UP := Color("1f6b2a")
const INK2 := Color("7a4f2c") # second line of text
## build-9j: who runs each stall (tools/make_portraits.py), and what they say when there's nothing
## more useful to tell you: one line a season.
const KEEPERS := {
	"hardware": {"name": "Walt", "chat": {"spring": "Good tools save you energy every single day.", "summer": "Hot one. A better watering can earns its keep this time of year.",
		"autumn": "Stock up on lumber before the snow, I always say.", "winter": "Quiet months are for building. What are you putting up?"}},
	"depot": {"name": "Dale", "chat": {"spring": "Have a look round. I buy trailers and sprinklers back at half price.", "summer": "She'll run all summer if you keep her fuelled.",
		"autumn": "Big harvest? A bigger truck saves you a trip.", "winter": "Good time for a coat of paint, with the fields asleep."}},
	"ranch": {"name": "June", "chat": {"spring": "Everybody's lively in spring.", "summer": "Keep those troughs full in this heat.", "autumn": "Put some hay by for the winter, won't you?", "winter": "They're all snug in the barn today."}},
	"seeds": {"name": "Rosa", "chat": {}},
}
## Tests set this to look at the phone version on a PC.
static var force_compact := false
const PHONE := 2.77 # the phone version is drawn for a screen 390 high

var tab := "sell"
var earned := 0 # this trip (drive_home reads it)
var spent := 0
## The deal so far.
var sell := {} # item id -> how many
var want := {} # item id -> how many
var adds := {} # offer key -> true (tools, vehicles, styles, the trailer back ...)
var animals := {} # kind -> how many
var back := {} # sprinklers sold back: item id -> how many
var receipt := {} # what the last deal was, until you start a new one
var buttons := {} # for autotest: "tab:<tab>", "qtysell:<id>", "keep:<id>", "sell_all", "qty:<id>", "fill:<id>", "<offer key>", "animal:<kind>", "deal", "clear", "home"

var compact := false
var _offers := {}
var _cards: Array = [] # [{"panel", "tone", "on": Callable, "was"}]
var _pickers: Array[QtyPicker] = []
var _sell_pick := {}
var _pages := {}
var _bars := {}
var _rail: BoxContainer
var _title: Label
var _date: Label
var _coins: Label
var _meter: ProgressBar
var _meter_label: Label
var _deal_box: VBoxContainer
var _deal_top: Control # the stamp sits here, over the title
var _deal_foot: VBoxContainer
var _deal_view: Control # the phone version's opened deal
var _mini: Label
var _mini_sub: Label
var _busy := false
## The colour picked in the machine depot (for a vehicle you buy, or a repaint).
var _pick_paint := -1
const ConfirmPanelScript := preload("res://scripts/confirm_panel.gd")
var ask: Control = null


## A size on the PC / on a phone (as drawn on a screen 390 high).
func z(pc: float, phone: float) -> int:
	return roundi(phone * PHONE) if compact else roundi(pc)


static func num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out


# ---------- the window ----------
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	compact = force_compact or OS.has_feature("mobile")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.12, 0.05, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var win := PanelContainer.new()
	win.name = "Window"
	win.add_theme_stylebox_override("panel", UiKit.wood(30))
	if compact:
		add_child(win)
		win.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_build_phone(win)
	else:
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		center.add_child(win)
		win.custom_minimum_size = Vector2(1800, 1024)
		_build_pc(win)
	UiKit.pop_in(win)
	Game.cargo_changed.connect(_outside)
	Game.coins_changed.connect(func(_c): _outside())
	_refresh()


func _build_pc(win: Control) -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	win.add_child(body)
	body.add_child(UiKit.awning(46))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	body.add_child(top)
	var sg := UiKit.title_sign("", 32)
	_title = sg.get_child(0)
	top.add_child(sg)
	top.add_child(_gap())
	_date = UiKit.label("", 20)
	top.add_child(_date)
	top.add_child(_gap())
	top.add_child(UiKit.icon("coin", 38))
	_coins = UiKit.label("", 28)
	top.add_child(_coins)
	top.add_child(UiKit.icon("truck", 44))
	_meter = UiKit.meter(0, 1, 200)
	top.add_child(_meter)
	_meter_label = UiKit.label("", 22)
	top.add_child(_meter_label)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	_rail = VBoxContainer.new()
	_rail.custom_minimum_size.x = 230
	_rail.add_theme_constant_override("separation", 18)
	cols.add_child(_rail)
	var mid := PanelContainer.new()
	mid.add_theme_stylebox_override("panel", UiKit.kraft(false, 18, 16))
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(mid)
	_add_pages(mid)
	var deal := PanelContainer.new()
	deal.add_theme_stylebox_override("panel", UiKit.kraft(true, 20, 16))
	deal.custom_minimum_size.x = 400
	cols.add_child(deal)
	_add_deal(deal)


func _build_phone(win: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", z(0, 10))
	win.add_child(row)
	_rail = VBoxContainer.new()
	_rail.custom_minimum_size.x = z(0, 94)
	_rail.add_theme_constant_override("separation", z(0, 5))
	row.add_child(_rail)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", z(0, 6))
	row.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", z(0, 6))
	v.add_child(top)
	var bar := VBoxContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(bar)
	for t in TABS:
		_bars[t[0]] = VBoxContainer.new()
		bar.add_child(_bars[t[0]])
	top.add_child(UiKit.icon("coin", z(0, 24)))
	_coins = UiKit.label("", z(0, 17))
	top.add_child(_coins)
	var mid := Control.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.clip_contents = true
	v.add_child(mid)
	for t in TABS:
		var sc := ScrollContainer.new()
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var h := HBoxContainer.new()
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", z(0, 9))
		sc.add_child(h)
		mid.add_child(sc)
		_pages[t[0]] = {"root": sc, "grid": h}
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", UiKit.box(PAPER, EDGE, 30, 5, false, z(0, 8)))
	v.add_child(foot)
	var fh := HBoxContainer.new()
	fh.add_theme_constant_override("separation", z(0, 9))
	foot.add_child(fh)
	var fv := VBoxContainer.new()
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_theme_constant_override("separation", -6)
	_mini = UiKit.label("", z(0, 19))
	_mini_sub = UiKit.label("", z(0, 14), INK2, false)
	fv.add_child(_mini)
	fv.add_child(_mini_sub)
	fh.add_child(fv)
	var see := _btn("See the deal", "tan", 0, 16, 44)
	see.pressed.connect(func(): _deal_view.visible = true)
	fh.add_child(see)
	buttons["see"] = see
	var go := _btn("Make the deal", "green", 0, 17, 44)
	go.pressed.connect(_make_deal)
	fh.add_child(go)
	buttons["deal_mini"] = go
	_deal_view = PanelContainer.new()
	_deal_view.add_theme_stylebox_override("panel", UiKit.kraft(true, z(0, 14), z(0, 8)))
	_deal_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_deal_view.visible = false
	add_child(_deal_view)
	_add_deal(_deal_view)


func _gap() -> Control:
	var g := Control.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return g


func _btn(text: String, style: String, pc_font: int, phone_font: int, phone_h := 44, pc_h := 50, icon := "") -> Button:
	var b := UiKit.button(text, style, z(pc_font, phone_font), icon)
	b.custom_minimum_size.y = z(pc_h, phone_h)
	return b


func _add_pages(mid: Control) -> void:
	for t in TABS:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		mid.add_child(v)
		var bar := VBoxContainer.new()
		v.add_child(bar)
		_bars[t[0]] = bar
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sc)
		var g := GridContainer.new()
		g.columns = t[4]
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		sc.add_child(g)
		_pages[t[0]] = {"root": v, "grid": g}
		if t[0] == "sell":
			var foot := HBoxContainer.new()
			var l := UiKit.label("Puts it all in the deal, except what neighbours asked for and what you keep.", 17, INK2, false)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			foot.add_child(l)
			foot.add_child(_sell_all_button())
			v.add_child(foot)


func _sell_all_button() -> Button:
	var all := _btn("Sell everything", "gold", 21, 16, 44, 50)
	all.pressed.connect(_sell_everything)
	buttons["sell_all"] = all
	return all


func show_tab(id: String) -> void:
	tab = id
	_show_tab()
	_update()


func _tab_list() -> Array:
	return TABS.filter(func(t): return t[0] in ["sell", "seeds"] or Game.is_blank() or (t[0] != "ranch" and _pages[t[0]].grid.get_child_count() > 0))


func _show_tab() -> void:
	for c in _rail.get_children():
		_rail.remove_child(c)
		c.queue_free()
	for t in _tab_list():
		var id: String = t[0]
		var b := UiKit.button(t[1], "green" if id == tab else "tan", z(26, 14), t[3])
		b.add_theme_constant_override("icon_max_width", z(58, 26))
		b.add_theme_constant_override("h_separation", z(12, 4))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = z(100, 40)
		if compact:
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Sfx.play("select", -6.0)
			show_tab(id))
		_rail.add_child(b)
		buttons["tab:" + id] = b
	for t in TABS:
		_pages[t[0]].root.visible = t[0] == tab
		if compact:
			_bars[t[0]].visible = t[0] == tab
		if t[0] == tab and _title:
			_title.text = t[2]


# ---------- cards ----------
## o: icon, title, subs (small lines), chips [[text, tone]], text, picture (big, tinted), price,
## act (a button beside the price), picker, foot (a line at the bottom), tone, on (is it in the deal?), dull (greyed picture)
func _card(page: String, o: Dictionary) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if compact:
		p.custom_minimum_size.x = z(0, 196)
	else:
		p.custom_minimum_size.y = 330 if page != "sell" else 296
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", z(8, 3))
	p.add_child(v)
	var pic: bool = o.get("picture", false) and not compact
	if pic:
		var bg := PanelContainer.new()
		bg.add_theme_stylebox_override("panel", UiKit.box(TINT, TINT, 12, 0, false, 14))
		var cc := CenterContainer.new()
		var ic := UiKit.icon(o.icon, int(o.get("pic_size", 104)))
		ic.modulate.a = 0.5 if o.get("dull", false) else 1.0
		cc.add_child(ic)
		bg.add_child(cc)
		v.add_child(bg)
		v.add_child(UiKit.label(o.title, 22))
	else:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", z(10, 7))
		h.add_child(UiKit.icon(o.icon, z(88, 46)))
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", z(0, -2))
		hv.alignment = BoxContainer.ALIGNMENT_CENTER
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_child(_wrap(UiKit.label(o.title, z(23, 17))))
		for s in o.get("subs", []):
			hv.add_child(_wrap(_line(s, z(16, 13))))
		h.add_child(hv)
		v.add_child(h)
	if o.has("chips"):
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", z(6, 4))
		f.add_theme_constant_override("v_separation", z(6, 3))
		for c in o.chips:
			var cp := PanelContainer.new()
			var bad: bool = c[1] == "bad"
			cp.add_theme_stylebox_override("panel", UiKit.box(RED if bad else Color("efe0bf"), RED, z(9, 7), 0, false, z(9, 6)))
			cp.add_child(UiKit.label(c[0], z(16, 13), Color.WHITE if bad else UiKit.DARK, false))
			f.add_child(cp)
		v.add_child(f)
	if o.get("text", "") != "":
		v.add_child(_wrap(UiKit.label(o.text, z(17, 13), UiKit.DARK, false)))
	if pic:
		for s in o.get("subs", []):
			v.add_child(_wrap(_line(s, 16)))
	if o.has("extra"):
		v.add_child(o.extra)
	v.add_child(_gap())
	if o.has("price") or o.has("act"):
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 6)
		if o.has("price"):
			var tag := UiKit.price_tag(o.price, z(20, 16))
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pr.add_child(tag)
		pr.add_child(_gap())
		if o.has("act"):
			pr.add_child(o.act)
		v.add_child(pr)
	if o.has("picker"):
		(o.picker as QtyPicker).alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(o.picker)
		_pickers.append(o.picker)
	if o.has("foot"):
		v.add_child(o.foot)
	_pages[page].grid.add_child(p)
	_cards.append({"panel": p, "tone": o.get("tone", ""), "on": o.get("on", func(): return false), "was": null})


## A line is a text, or [text, colour].
func _line(s, size: int) -> Label:
	return UiKit.label(s, size, INK2, false) if s is String else UiKit.label(s[0], size, s[1], true)


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 40
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _picker(n: int, limit: Callable, change: Callable) -> QtyPicker:
	return QtyPicker.make(n, 0, limit, change, false, z(46, 44) / 40.0)


func _pick(d: Dictionary, id: String, n: int) -> void:
	if n > 0:
		d[id] = n
	else:
		d.erase(id)
	receipt = {}
	_update()


# ---------- filling the stalls ----------
func _refresh() -> void:
	if not is_inside_tree():
		return
	_offers = _make_offers()
	for k in adds.keys():
		if not _offers.has(k) or _offers[k].get("lock", "") != "":
			adds.erase(k)
	for id in sell.keys():
		sell[id] = mini(int(sell[id]), Game.cargo_count(id))
		if int(sell[id]) <= 0:
			sell.erase(id)
	_cards.clear()
	_pickers.clear()
	_sell_pick.clear()
	for t in TABS:
		for c in _pages[t[0]].grid.get_children():
			_pages[t[0]].grid.remove_child(c)
			c.queue_free()
	for k in buttons.keys():
		if not k in ["sell_all", "see", "deal_mini"]:
			buttons.erase(k)
	_fill_sell()
	_fill_seeds()
	_fill_hardware()
	_fill_depot()
	if Game.is_blank():
		_fill_ranch()
	_fill_bars()
	_show_tab()
	_update()


func _fill_sell() -> void:
	var any := false
	if compact:
		var all := _sell_all_button()
		all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_pages.sell.grid.add_child(all)
	for id in Game.PRODUCE:
		var n := Game.cargo_count(id)
		var price := Game.sell_price(id)
		if n <= 0 or price <= 0:
			continue
		any = true
		var kept := Game.is_kept(id)
		var asks: Array = Game.asked_for(id)
		var subs: Array = ["%s each" % num(price)]
		var tr := Game.price_trend(id)
		if tr != 0:
			subs.append(["▲ up today" if tr > 0 else "▼ down today", UP if tr > 0 else RED])
		var note := VBoxContainer.new()
		note.add_theme_constant_override("separation", 0)
		if kept:
			note.add_child(_line("Kept: never sold by mistake", z(17, 13)))
		for a in asks.slice(0, 1 if compact else 2):
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 5)
			h.add_child(UiKit.icon("heart", z(22, 14)))
			h.add_child(UiKit.label("%s wants %d" % a, z(17, 13), RED))
			note.add_child(h)
		var gets := UiKit.label("", z(22, 17))
		var iid: String = id
		var q := _picker(int(sell.get(id, 0)), func(): return 0 if Game.is_kept(iid) else Game.cargo_count(iid), func(k):
			gets.text = "+" + num(k * price)
			_pick(sell, iid, k))
		gets.text = "+" + num(int(sell.get(id, 0)) * price)
		gets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gets.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gets.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if kept:
			q.field.editable = false
		var keep := _btn("Kept" if kept else "Keep", "gold" if kept else "tan", 17, 14, 40, 46)
		keep.pressed.connect(func():
			Game.toggle_kept(iid)
			sell.erase(iid)
			receipt = {}
			_refresh())
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 6)
		foot.add_child(keep)
		foot.add_child(gets)
		buttons["qtysell:" + id] = q.field
		buttons["keep:" + id] = keep
		_sell_pick[id] = q
		_card("sell", {"icon": id, "title": "%s ×%d" % [Game.item_name(id), n], "subs": subs, "extra": note, "picker": q, "foot": foot,
			"tone": "kept" if kept else "", "on": func(): return sell.has(iid)})
	if not any:
		var l := _wrap(UiKit.label("Your truck has no produce to sell. Load it at home: click the truck.", z(21, 16), INK2, false))
		l.custom_minimum_size = Vector2(z(600, 420), z(120, 60))
		_pages.sell.grid.add_child(l)
	buttons["sell_all"].disabled = not any


## Empty soil for a seed, less the seeds you already have for it: {"n", "where"}.
func fill_for(id: String) -> int:
	var plot = get_tree().current_scene.get("plot") if get_tree().current_scene else null
	if plot == null:
		return 0
	var crop: String = Game.ITEMS[id].plants
	var out_ok: bool = Game.in_season(crop) and not Game.late_for(crop)
	var kind := "" if out_ok else "greenhouse"
	var n := 0
	for t in plot.tiles:
		var d: Dictionary = plot.tiles[t]
		if d.crop != "" or int(d.get("spr", 0)) > 0 or plot.plant_refusal(t, id) != "":
			continue
		if (plot.kind_at(t) == "greenhouse") == (kind == "greenhouse"):
			n += 1
	n -= Game.count(id) + Game.cargo_count(id)
	for k in want:
		if k != id and Game.ITEMS[k].has("plants") and Game.seed_group(k) == Game.seed_group(id):
			n -= int(want[k])
	return maxi(0, n)


func _fill_seeds() -> void:
	var stock: Array = Game.shop_items()
	var seeds: Array = stock.filter(func(id): return Game.ITEMS[id].has("plants"))
	var ok: Array = seeds.filter(func(id): return Game.in_season(Game.ITEMS[id].plants) and not Game.late_for(Game.ITEMS[id].plants))
	for id in ok + seeds.filter(func(s): return not s in ok):
		var crop: String = Game.ITEMS[id].plants
		var item: String = Game.CROPS[crop].item
		var tr := Game.price_trend(item)
		var chips: Array = [["%d day%s" % [Game.crop_days(crop), "" if Game.crop_days(crop) == 1 else "s"], ""],
			["sells %d%s" % [Game.sell_price(item), " ▲" if tr > 0 else (" ▼" if tr < 0 else "")], ""]]
		if Game.crop_regrow(crop) > 0:
			chips.append(["regrows in %d" % Game.crop_regrow(crop), ""])
		var late: bool = not id in ok
		if late:
			chips.append(["Won't ripen outside" if Game.in_season(crop) else "Greenhouse only", "bad"])
		var iid: String = id
		var o := _goods(id, chips, "", ["Garden" if Game.seed_group(id) == "garden" else "Big field", "you have %d" % (Game.count(id) + Game.cargo_count(id))])
		o.title = Game.item_name(item)
		o.tone = "late" if late else ""
		var fb := _btn("Fill", "tan", 17, 14, 40, 44)
		fb.pressed.connect(func(): (o.picker as QtyPicker).set_value(fill_for(iid)))
		o["act"] = fb
		buttons["fill:" + id] = fb
		_card("seeds", o)
	for id in stock:
		if not id in seeds:
			var o := _goods(id, [], "One a day for each animal.", ["For the animals", "you have %d" % (Game.count(id) + Game.cargo_count(id) + Game.silo_hay)])
			_card("seeds", o)


## A card for something you buy by the piece.
func _goods(id: String, chips: Array, text: String, subs: Array) -> Dictionary:
	var q := _picker(int(want.get(id, 0)), func(): return _can_buy(id), func(n): _pick(want, id, n))
	buttons["qty:" + id] = q.field
	buttons["plus:" + id] = q.plus
	buttons["minus:" + id] = q.minus
	var o := {"icon": id, "title": Game.item_name(id), "subs": subs, "text": text, "price": num(int(Game.ITEMS[id].buy)), "picker": q, "on": func(): return want.has(id)}
	if not chips.is_empty():
		o["chips"] = chips
	return o


func _shared(id: String) -> Label:
	var per := Game.per_space(id)
	var l := UiKit.label("%d share a space" % per if per > 1 else "1 space each", z(16, 13), INK2, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _fill_hardware() -> void:
	if Game.is_blank():
		for d in [["lumber", "For buildings and upgrades."], ["stone", "For buildings and upgrades."], ["glass", "Panes for the greenhouse."], ["sapling", "A tree in 6 days. Chop it for lumber."]]:
			var o := _goods(d[0], [], d[1], ["you have %d" % (Game.material_count(d[0]) + Game.cargo_count(d[0]))])
			o["act"] = _shared(d[0])
			_card("hardware", o)
	_offer_cards("hardware")


func _fill_depot() -> void:
	_offer_cards("depot")
	if Game.has_tractor():
		var f := _goods("fuel", [], "%d fuel a can. Your tank is at %d of %d." % [Game.FUEL_PER_CAN, int(Game.tractor.fuel), int(Game.TRACTOR.tank)], ["you have %d" % (Game.count("fuel") + Game.cargo_count("fuel"))])
		f["act"] = _shared("fuel")
		_card("depot", f)
		if "spreader" in Game.tractor.atts:
			var fe := _goods("fertilizer", [], "A bag does %d tiles with the spreader." % Game.SPREAD_PER_BAG, ["you have %d" % (Game.count("fertilizer") + Game.cargo_count("fertilizer"))])
			fe["act"] = _shared("fertilizer")
			_card("depot", fe)
	for id in Game.PLACEABLES:
		var s := _goods(id, [], "Waters the tiles around it every morning. For gardens and the greenhouse.", ["you have %d" % Game.count(id)])
		s["act"] = _shared(id)
		_card("depot", s)
	for id in Game.PLACEABLES:
		if Game.count(id) <= 0:
			continue
		var iid: String = id
		var q := _picker(int(back.get(id, 0)), func(): return Game.count(iid), func(n): _pick(back, iid, n))
		buttons["qtyback:" + id] = q.field
		_card("depot", {"icon": id, "title": "Sell back: " + Game.item_name(id).to_lower(), "subs": ["you have %d" % Game.count(id)], "text": "The depot pays half what it cost.",
			"price": "+" + num(_back_price(id)), "picker": q, "on": func(): return back.has(iid)})
	_paint_card()


func _offer_cards(page: String) -> void:
	for key in _offers:
		var of: Dictionary = _offers[key]
		if of.tab != page or key == "repaint":
			continue
		var b := _btn("", "gold", 18, 14, 42, 48)
		b.pressed.connect(func(): toggle_offer(key))
		buttons[key] = b
		_card(page, {"icon": of.icon, "title": of.title, "text": of.desc, "subs": [of.sub] if of.get("sub", "") != "" else [], "picture": true, "pic_size": 104 if page == "depot" else 76,
			"price": ("+" if int(of.price) < 0 else "") + num(absi(int(of.price))), "act": b, "dull": of.get("lock", "") != "", "on": func(): return adds.has(key)})


func _paint_card() -> void:
	if not _offers.has("repaint"):
		return
	var sw := HFlowContainer.new()
	sw.add_theme_constant_override("h_separation", z(8, 6))
	sw.add_theme_constant_override("v_separation", z(8, 4))
	for i in Game.VEHICLE_PAINTS.size():
		var hx: String = Game.VEHICLE_PAINTS[i][1]
		var c := Button.new()
		c.focus_mode = Control.FOCUS_NONE
		c.custom_minimum_size = Vector2.ONE * z(44, 26)
		c.tooltip_text = Game.VEHICLE_PAINTS[i][0]
		var st := StyleBoxFlat.new()
		st.bg_color = Color(hx) if hx != "" else Color("d8cfc0")
		st.set_corner_radius_all(z(22, 13))
		st.border_color = UiKit.DARK if i == _pick_paint else Color(0, 0, 0, 0.15)
		st.set_border_width_all(z(4, 2) if i == _pick_paint else 1)
		for state in ["normal", "hover", "pressed", "focus"]:
			c.add_theme_stylebox_override(state, st)
		var idx: int = i
		c.pressed.connect(func():
			_pick_paint = idx
			if idx == Game.truck_paint:
				adds.erase("repaint")
			Sfx.play("select", -6.0)
			_refresh())
		buttons["paint:%d" % i] = c
		sw.add_child(c)
	var b := _btn("", "gold", 18, 14, 42, 48)
	b.pressed.connect(func(): toggle_offer("repaint"))
	buttons["repaint"] = b
	var pick: String = str(Game.VEHICLE_PAINTS[_pick_paint][0]).to_lower() if _pick_paint >= 0 else "pick one"
	_card("depot", {"icon": "paint", "title": "Vehicle colour", "subs": ["yours: %s" % str(Game.VEHICLE_PAINTS[Game.truck_paint][0]).to_lower(), "new: " + pick], "text": "" if compact else "A vehicle you buy comes in the colour you pick.",
		"extra": sw, "price": num(Game.VEHICLE_REPAINT), "act": b, "on": func(): return adds.has("repaint")})


func _fill_ranch() -> void:
	var facts := {"chicken": "An egg every morning.", "duck": "A duck egg every morning.", "cow": "Milk every day.", "sheep": "Wool every 3 days.", "horse": "Ride it: nearly twice walking speed."}
	for kind in Game.RANCH:
		var info: Dictionary = Game.RANCH[kind]
		var k: String = kind
		var made: String = {"chicken": "egg", "cow": "milk", "duck": "duck_egg", "sheep": "wool"}.get(kind, "")
		var o := {"icon": kind, "title": info.name, "text": facts.get(kind, "") + (" Sells for %d." % Game.sell_price(made) if made != "" else ""), "subs": ["lives in the " + str(info.home)],
			"picture": true, "price": num(int(info.price)), "on": func(): return animals.has(k)}
		var why := Game.ranch_no_room(kind)
		if why != "":
			o.subs = [why]
			o["dull"] = true
			o["act"] = _btn("No room", "tan", 17, 13, 40, 46)
			o.act.disabled = true
			buttons["animal:" + kind] = o.act
		else:
			var q := _picker(int(animals.get(kind, 0)), func(): return _can_house(k), func(n): _pick(animals, k, n))
			o["act"] = q
			_pickers.append(q)
			buttons["animal:" + kind] = q.plus
			buttons["qtyanimal:" + kind] = q.field
		_card("ranch", o)
	var room := VBoxContainer.new()
	for home in ["coop", "barn", "stable"]:
		var have := 0
		var most := 0
		for p in Game.layout.get("pieces", []):
			if p.kind == home and Game.piece_done(p):
				most += Game.piece_room(p)
				have += Game.piece_room(p) - Game.piece_free(p)
		room.add_child(_pair(home.capitalize(), "%d of %d%s" % [have, most, ", full" if have >= most else ""] if most > 0 else "none yet", z(19, 14)))
	_card("ranch", {"icon": "coop", "title": "Room at home", "subs": [], "extra": room, "text": "Upgrade a building or draw its pen bigger for more.", "tone": "kept"})


## The line above the cards: what this stall has to say today.
func _fill_bars() -> void:
	for t in TABS:
		var bar: VBoxContainer = _bars[t[0]]
		for c in bar.get_children():
			bar.remove_child(c)
			c.queue_free()
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.box(PAPER, EDGE, 16, 0 if compact else 3, false, z(16, 4)))
		if compact:
			p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var who: Dictionary = KEEPERS.get(t[0], {})
		var l := _wrap(UiKit.label(stall_line(t[0]), z(20, 14), UiKit.DARK, false))
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.max_lines_visible = 2
		l.custom_minimum_size.y = z(46, 20)
		p.add_child(l)
		if who.is_empty():
			bar.add_child(p)
		else:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", z(10, 5))
			var face := UiKit.icon("portrait_" + str(who.name).to_lower(), z(92, 36))
			face.tooltip_text = who.name
			h.add_child(face)
			var said := VBoxContainer.new()
			said.add_theme_constant_override("separation", 0)
			said.alignment = BoxContainer.ALIGNMENT_CENTER
			said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not compact:
				said.add_child(UiKit.label(who.name, 18, INK2))
			said.add_child(p)
			h.add_child(said)
			bar.add_child(h)
		if t[0] == "sell" and Game.dlc:
			bar.add_child(_stall_row())


## build-8t: market day banner (or when the next one is). Part of the DLC.
func _stall_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if Game.market_open_today():
		row.add_child(UiKit.label("It's market day! Rent a stall on the square and set your own prices.", z(18, 13)))
		var sb := _btn("Rent a stall (%d)" % Game.market_rent(), "gold", 18, 13, 40, 46)
		sb.pressed.connect(func(): stall_requested.emit())
		row.add_child(sb)
		buttons["stall"] = sb
	else:
		var dm := Game.days_to_market()
		var mt := "Market day was today: see you next week." if Game.is_market_day() else ("Next market day: tomorrow" if dm == 1 else "Next market day in %d days" % dm)
		mt += "  ·  Stall: %s, reputation %d" % [Game.market_level().name, roundi(float(Game.market.rep))]
		if not Game.market.get("request", {}).is_empty():
			mt += "  ·  %s wants %s" % [Game.market.request.who, Game.count_text(Game.market.request.item, int(Game.market.request.n))]
		row.add_child(UiKit.label(mt, z(16, 12), INK2))
	return row


static func _names(ids: Array) -> String:
	var n: Array = ids.slice(0, 2).map(func(id): return Game.many_name(Game.CROPS[Game.ITEMS[id].plants].item))
	return " and ".join(n)


func stall_line(which: String) -> String:
	var left := Game.season_days - Game.day_of_season()
	match which:
		"sell":
			return Game.price_line()
		"seeds":
			if Game.season_seeds().is_empty():
				return "Nothing grows outside till spring. The greenhouse never minds." if Game.has_greenhouse() else "Nothing grows outside till spring. Come back when it thaws."
			var good: Array = Game.season_seeds().filter(func(id): return not Game.late_for(Game.ITEMS[id].plants))
			var bad: Array = Game.season_seeds().filter(func(id): return Game.late_for(Game.ITEMS[id].plants))
			var when := "Last day of %s." % Game.season() if left == 0 else "%d day%s left in %s." % [left, "" if left == 1 else "s", Game.season()]
			if bad.is_empty():
				return when + " Everything on the shelf has time to ripen."
			if good.is_empty():
				return when + " Too late to plant outside now."
			return "%s There's still time for %s, but not for %s." % [when, _names(good), _names(bad)]
		"hardware":
			var lvl := Game.shed_level
			if Game.is_blank() and not Game.done_piece("shed").is_empty() and lvl - 1 < Game.SHED_UPGRADES.size():
				var need: Dictionary = Game.upgrade_left(Game.done_piece("shed"), Game.SHED_UPGRADES[lvl - 1])
				for id in need:
					if int(need[id]) > Game.material_count(id) + Game.cargo_count(id):
						return "Your shed's next upgrade still takes %d %s. You have %d." % [int(need[id]), Game.item_name(id).to_lower(), Game.material_count(id) + Game.cargo_count(id)]
			return KEEPERS.hardware.chat[Game.season()]
		"depot":
			if _offers.has("van") and _offers.van.get("lock", "") == "" and Game.trade_in_value() > 0:
				return "That pickup's bed and trailer are worth %s to me if you want the van." % num(Game.trade_in_value())
			if Game.has_tractor() and int(Game.tractor.fuel) < 30:
				return "Your tractor's down to %d fuel. Take a can or two." % int(Game.tractor.fuel)
			return KEEPERS.depot.chat[Game.season()]
		"ranch":
			var can: Array = Game.RANCH.keys().filter(func(k): return Game.ranch_no_room(k) == "")
			if can.is_empty():
				return KEEPERS.ranch.chat[Game.season()] + " You've no room at home for more just now."
			var nm: Array = can.map(func(k): return "a " + str(Game.RANCH[k].name).to_lower())
			return "You've room for %s. Whoever you pick moves in tomorrow." % (nm[0] if nm.size() == 1 else ", ".join(nm.slice(0, -1)) + " or " + nm[-1])
	return ""


# ---------- one-off things: tools, vehicles, styles ----------
func _make_offers() -> Dictionary:
	var o := {}
	if not Game.has_rod:
		o["rod"] = {"tab": "hardware", "icon": "rod", "title": Game.ITEMS.rod.name, "desc": "Fish the lane pond and your duck ponds.", "price": Game.ROD_PRICE, "buy": Game.buy_rod}
	for t in Game.TOOL_UPGRADES:
		var up: Dictionary = Game.next_tool_upgrade(t)
		if not up.is_empty():
			var tool: String = t
			o["upgrade:" + t] = {"tab": "hardware", "icon": Game.TOOL_METALS[Game.tool_level(t) + 1] + "_" + t, "title": up.name, "desc": str(up.desc) + ".", "price": int(up.price),
				"sub": "replaces your " + (Game.TOOL_METALS[Game.tool_level(t)] + " one" if Game.tool_level(t) > 0 else "old one"), "buy": func(): return Game.buy_tool_upgrade(tool)}
	if Game.is_blank() and Game.house_level() >= 2 and not Game.big_bed:
		o["bed"] = {"tab": "hardware", "icon": "bed", "title": Game.BIG_BED.name, "desc": str(Game.BIG_BED.desc) + ".", "price": int(Game.BIG_BED.price), "sub": "for your house", "buy": Game.buy_big_bed}
	if Game.is_blank() and Game.house_level() >= 3 and not Game.kitchen:
		o["kitchen"] = {"tab": "hardware", "icon": "soup", "title": Game.KITCHEN.name, "desc": str(Game.KITCHEN.desc) + ".", "price": int(Game.KITCHEN.price), "sub": "for your house", "buy": Game.buy_kitchen}
	if Game.is_blank() and not Game.has_tractor():
		o["tractor"] = {"tab": "depot", "icon": "tractor", "title": Game.TRACTOR.name, "desc": str(Game.TRACTOR.desc) + ".", "price": int(Game.TRACTOR.price), "sub": "comes with a full tank",
			"lock": "" if Game.tractor_unlocked() else "Locked", "buy": Game.buy_tractor}
		if not Game.tractor_unlocked():
			o.tractor.sub = "own %d fields beyond your starting land first" % Game.TRACTOR_PARCELS
	if Game.has_tractor():
		for a in Game.ATTACHMENTS:
			if not a in Game.tractor.atts:
				var att: String = a
				o["att:" + a] = {"tab": "depot", "icon": a, "title": Game.ATTACHMENTS[a].name, "desc": str(Game.ATTACHMENTS[a].desc) + ".", "price": int(Game.ATTACHMENTS[a].price), "sub": "for your tractor",
					"buy": func(): return Game.buy_attachment(att)}
	if Game.truck_level() < Game.TRUCK_UPGRADES.size():
		var tu: Dictionary = Game.TRUCK_UPGRADES[Game.truck_level()]
		o["truck_upgrade"] = {"tab": "depot", "icon": tu.icon, "title": tu.name, "desc": str(tu.desc) + ".", "price": int(tu.price), "sub": "for your pickup", "buy": Game.buy_truck_upgrade}
	for vk in ["van", "roadster"]:
		if Game.truck_kind == vk or (vk == "van" and Game.truck_kind == "pickup" and Game.truck_level() < Game.TRUCK_UPGRADES.size()) or (vk == "roadster" and not Game.is_blank()):
			continue
		var vn: Dictionary = Game.VEHICLES[vk]
		var kind: String = vk
		var young: bool = vk == "roadster" and Game.year() < 2
		o[vk] = {"tab": "depot", "icon": "truck" if vk == "van" else "roadster", "title": vn.name, "price": Game.vehicle_price(vk), "desc": "Room: %d → %d spaces\nTrip: %d → %d minutes" % [Game.truck_capacity, int(vn.cap), Game.travel_minutes(), int(vn.minutes)],
			"sub": "on sale from year 2" if young else ("%s, less %s for yours" % [num(int(vn.price)), num(Game.trade_in_value())] if Game.trade_in_value() > 0 else ""), "lock": "Year 2" if young else "",
			"buy": func(): return Game.buy_vehicle(kind, maxi(_pick_paint, 0))}
	if not Game.barrow_tray:
		o["tray"] = {"tab": "depot", "icon": "wheelbarrow", "title": Game.BARROW_TRAY.name, "desc": str(Game.BARROW_TRAY.desc) + ".", "price": int(Game.BARROW_TRAY.price), "buy": Game.buy_barrow_tray}
	if Game.truck_kind == "pickup":
		for sk in Game.TRUCK_STYLES:
			if Game.has_style(sk):
				continue
			var key: String = sk
			var si: Dictionary = Game.TRUCK_STYLES[sk]
			o["style:" + sk] = {"tab": "depot", "icon": "truck", "title": si.name, "desc": str(si.desc) + ".", "price": int(si.price), "buy": func(): return Game.buy_style(key),
				"sub": "replaces the one you have" if ":" in key and str(Game.truck_style.get(key.split(":")[0], "")) != "" else "for your pickup"}
	if Game.has_trailer():
		o["sell_back:trailer"] = {"tab": "depot", "icon": "trailer", "title": "Sell back: trailer", "desc": "The depot pays half what it cost.", "price": -_back_price("trailer"), "buy": func(): return Game.sell_back("trailer")}
	o["repaint"] = {"tab": "depot", "icon": "paint", "title": "New paint", "price": Game.VEHICLE_REPAINT, "desc": "", "lock": "Pick one" if _pick_paint < 0 or _pick_paint == Game.truck_paint else "",
		"buy": func(): return Game.repaint_vehicle(_pick_paint)}
	return o


func _back_price(id: String) -> int:
	return int(Game.TRUCK_UPGRADES[1].price if id == "trailer" else Game.ITEMS[id].buy) * Game.TRADE_BACK / 100


## Two offers that can't be in one deal: a new vehicle and work on the old one, two decals...
static func clash(a: String, b: String) -> bool:
	for p in [[a, b], [b, a]]:
		if p[0] in ["van", "roadster"] and (p[1] in ["van", "roadster", "truck_upgrade", "repaint", "sell_back:trailer"] or p[1].begins_with("style:")):
			return true
	if a.begins_with("style:") and b.begins_with("style:"):
		return a.count(":") > 1 and b.count(":") > 1 and a.get_slice(":", 1) == b.get_slice(":", 1)
	return a in ["truck_upgrade", "sell_back:trailer"] and b in ["truck_upgrade", "sell_back:trailer"]


func toggle_offer(key: String) -> void:
	if not _offers.has(key) or _offers[key].get("lock", "") != "":
		return
	if adds.has(key):
		adds.erase(key)
	else:
		for k in adds.keys():
			if clash(k, key):
				adds.erase(k)
		adds[key] = true
	Sfx.play("select", -6.0)
	receipt = {}
	_update()


# ---------- what the deal comes to ----------
func _capacity() -> int:
	var cap := Game.truck_capacity
	for v in ["van", "roadster"]:
		if adds.has(v):
			return int(Game.VEHICLES[v].cap)
	if adds.has("truck_upgrade"):
		cap = int(Game.TRUCK_UPGRADES[Game.truck_level()].cap) + Game.rack_bonus()
	elif adds.has("sell_back:trailer"):
		cap = int(Game.TRUCK_UPGRADES[0].cap) + Game.rack_bonus()
	return cap + (Game.RACK_CAP if adds.has("style:rack") else 0)


func _load_after() -> Dictionary:
	var c := Game.cargo.duplicate()
	for id in sell:
		c[id] = int(c.get(id, 0)) - int(sell[id])
	for id in want:
		c[id] = int(c.get(id, 0)) + int(want[id])
	return c


func _spaces_after(skip := "") -> int:
	var n := 0
	var c := _load_after()
	for id in c:
		if id != skip:
			n += Game.spaces(str(id), int(c[id]))
	return n


## Coins the deal brings in (above 0) or costs.
func _net() -> int:
	var n := 0
	for id in sell:
		n += int(sell[id]) * Game.sell_price(id)
	for id in back:
		n += int(back[id]) * _back_price(id)
	for k in adds:
		n -= int(_offers[k].price)
	for k in animals:
		n -= int(animals[k]) * int(Game.RANCH[k].price)
	for id in want:
		n -= int(want[id]) * int(Game.ITEMS[id].buy)
	return n


## The most of this that fits the truck and the purse, next to the rest of the deal.
func _can_buy(id: String) -> int:
	var price := int(Game.ITEMS[id].buy)
	var coins_left := Game.coins + _net() + int(want.get(id, 0)) * price
	var room := (_capacity() - _spaces_after(id)) * Game.per_space(id) - (Game.cargo_count(id) - int(sell.get(id, 0)))
	return maxi(0, mini(room, coins_left / price))


func _can_house(kind: String) -> int:
	var price := int(Game.RANCH[kind].price)
	var purse := (Game.coins + _net() + int(animals.get(kind, 0)) * price) / price
	var t := animals.duplicate()
	var n := 0
	while n < purse and n < 12:
		t[kind] = n + 1
		if not Game.ranch_fits(t):
			break
		n += 1
	return n


func is_empty_deal() -> bool:
	return sell.is_empty() and want.is_empty() and adds.is_empty() and animals.is_empty() and back.is_empty()


## Why the deal can't go through ("" = it can).
func problem() -> String:
	if is_empty_deal():
		return "Nothing in it yet"
	if Game.coins + _net() < 0:
		return "You need %s more coins" % num(-(Game.coins + _net()))
	var over := _spaces_after() - _capacity()
	if over > 0:
		return "%d space%s too much for the truck" % [over, "" if over == 1 else "s"]
	return ""


## [[what, coins], ...] for the two halves of the card.
func deal_lines() -> Array:
	var a := []
	var b := []
	for id in Game.PRODUCE:
		if sell.has(id):
			a.append([Game.count_text(id, int(sell[id])), int(sell[id]) * Game.sell_price(id)])
	for id in back:
		a.append([Game.count_text(id, int(back[id])) + " (back)", int(back[id]) * _back_price(id)])
	for id in want:
		b.append([Game.count_text(id, int(want[id])), int(want[id]) * int(Game.ITEMS[id].buy)])
	for k in adds:
		var pr := int(_offers[k].price)
		(a if pr < 0 else b).append([str(_offers[k].title).replace("Sell back: ", "").capitalize() if pr < 0 else _offers[k].title, absi(pr)])
	for k in animals:
		var nm := str(Game.RANCH[k].name).to_lower()
		b.append(["%d %s" % [animals[k], nm if int(animals[k]) == 1 or nm == "sheep" else nm + "s"], int(animals[k]) * int(Game.RANCH[k].price)])
	return [a, b]


## "4 turnips (Taro), 12 wheat": what Sell everything leaves in the truck.
func _held_text() -> String:
	var out := PackedStringArray()
	for id in Game.PRODUCE:
		var left := Game.cargo_count(id) - int(sell.get(id, 0))
		if left <= 0:
			continue
		if Game.is_kept(id):
			out.append(Game.count_text(id, left))
		elif Game.hold_back(id) > 0:
			out.append("%s (%s)" % [Game.count_text(id, mini(left, Game.hold_back(id))), Game.asked_for(id)[0][0]])
	return ", ".join(out)


# ---------- the deal card ----------
func _add_deal(into: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", z(6, 4))
	into.add_child(v)
	if compact:
		var h := HBoxContainer.new()
		h.add_child(UiKit.title_sign("Today's deal", z(0, 19)))
		h.add_child(_gap())
		var bk := _btn("Back", "tan", 0, 15, 42)
		bk.pressed.connect(func(): _deal_view.visible = false)
		h.add_child(bk)
		v.add_child(h)
	else:
		v.add_child(UiKit.title_sign("Today's deal", 24))
	_deal_top = Control.new()
	_deal_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(_deal_top)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	_deal_box = VBoxContainer.new()
	_deal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deal_box.add_theme_constant_override("separation", z(3, 2))
	sc.add_child(_deal_box)
	_deal_foot = VBoxContainer.new()
	_deal_foot.add_theme_constant_override("separation", z(7, 4))
	v.add_child(_deal_foot)


func _pair(a: String, b: String, size: int, col := UiKit.DARK, bold := false) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UiKit.label(a, size, col, bold)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	h.add_child(UiKit.label(b, size, col, bold))
	return h


func _dashes() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = z(5, 3)
	c.draw.connect(func():
		var y := c.size.y * 0.5
		c.draw_dashed_line(Vector2(0, y), Vector2(c.size.x, y), UiKit.TAN_DARK, z(3, 1), z(8, 4)))
	return c


func _half(into: Control, title: String, lines: Array, sign_: String, empty: String) -> void:
	into.add_child(UiKit.label(title, z(19, 16)))
	into.add_child(_dashes())
	for l in lines:
		into.add_child(_pair(l[0], sign_ + num(l[1]), z(18, 15)))
	if lines.is_empty():
		into.add_child(UiKit.label(empty, z(17, 14), INK2, false))


func _update_deal() -> void:
	for box in [_deal_box, _deal_foot]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var done := not receipt.is_empty()
	for c in _deal_top.get_children():
		c.queue_free()
	if done:
		_stamp()
	var lines: Array = receipt.lines if done else deal_lines()
	var left: Control = _deal_box
	var right: Control = _deal_box
	if compact:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", z(0, 24))
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left = VBoxContainer.new()
		right = VBoxContainer.new()
		for s in [left, right]:
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s.add_theme_constant_override("separation", 0)
			h.add_child(s)
		_deal_box.add_child(h)
	_half(left, "You sold" if done else "You sell", lines[0], "+", "Nothing" if done else "Nothing yet")
	var held := _held_text()
	if held != "" and not (lines[0] as Array).is_empty():
		left.add_child(_wrap(UiKit.label("Kept back: " + held, z(16, 13), INK2, false)))
	if not compact:
		var sp := Control.new()
		sp.custom_minimum_size.y = 6
		_deal_box.add_child(sp)
	_half(right, "You bought" if done else "You buy", lines[1], "\u2212", "Nothing" if done else "Nothing yet. Visit a stall.")
	var net: int = receipt.net if done else _net()
	var gain := net >= 0
	_deal_foot.add_child(_dashes())
	_deal_foot.add_child(_pair(("You earned" if gain else "You paid") if done else ("You earn" if gain else "You pay"), ("+" if gain else "") + num(absi(net)), z(28, 21), UP if gain else RED, true))
	var why := "" if done else problem()
	var bad := why != "" and not is_empty_deal()
	_deal_foot.add_child(UiKit.label(why if bad else "Coins %s: %s  ·  truck %d / %d" % ["now" if done else "after", num(Game.coins + (0 if done else net)), _spaces_after(), _capacity()], z(18, 14), RED if bad else INK2, bad))
	if done:
		if receipt.best != "":
			_deal_foot.add_child(_note(receipt.best_icon, receipt.best))
		if receipt.waiting != "":
			_deal_foot.add_child(_note("heart", receipt.waiting))
	var go := _btn("Drive home" if done else "Make the deal", "green", 26, 18, 46, 62)
	go.disabled = not done and why != ""
	go.pressed.connect(_go_home if done else _make_deal)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if compact:
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
	else:
		_deal_foot.add_child(go)
	buttons["home" if done else "deal"] = go
	buttons.erase("deal" if done else "home")
	if done:
		var more := _btn("Keep shopping", "tan", 20, 15, 46, 52)
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.pressed.connect(func():
			receipt = {}
			if _deal_view:
				_deal_view.visible = false
			_update())
		row.add_child(more)
		buttons["more"] = more
	else:
		var clear := _btn("Clear", "tan", 20, 15, 46, 52)
		clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear.disabled = is_empty_deal()
		clear.pressed.connect(clear_deal)
		row.add_child(clear)
		buttons["clear"] = clear
		var home := _btn("Drive home", "tan", 20, 15, 46, 52)
		home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		home.pressed.connect(_go_home)
		row.add_child(home)
		buttons["home"] = home
	_deal_foot.add_child(row)
	if _mini:
		_mini.text = "%s %s%s" % [("You earned" if gain else "You paid") if done else ("You earn" if gain else "You pay"), "+" if gain else "", num(absi(net))]
		_mini.add_theme_color_override("font_color", UP if gain else RED)
		_mini_sub.text = why if bad else "truck %d / %d" % [_spaces_after(), _capacity()]
		buttons.deal_mini.disabled = why != "" or done


func _note(icon: String, text: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(PAPER, EDGE, 14, 2, false, z(12, 6)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(UiKit.icon(icon, z(38, 20)))
	var l := _wrap(UiKit.label(text, z(16, 13), UiKit.DARK, false))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	p.add_child(h)
	return p


## Everything that follows the deal, without rebuilding the cards (so a held + keeps counting and
## a number you're typing stays put).
func _update() -> void:
	if _busy or not is_inside_tree():
		return
	_coins.text = num(Game.coins)
	if _date:
		var left := Game.season_days - Game.day_of_season()
		_date.text = "%s, day %d  ·  %s" % [Game.season().capitalize(), Game.day_of_season(), "last day to grow" if left == 0 else "%d day%s left to grow" % [left, "" if left == 1 else "s"]]
		if Game.season_seeds().is_empty():
			_date.text = "%s, day %d" % [Game.season().capitalize(), Game.day_of_season()]
		_meter.max_value = Game.truck_capacity
		_meter.value = Game.cargo_used()
		_meter_label.text = "%d / %d" % [Game.cargo_used(), Game.truck_capacity]
	for q in _pickers:
		if q.is_visible_in_tree():
			q.sync()
	for c in _cards:
		var on: bool = c.on.call()
		if c.was != on:
			c.was = on
			(c.panel as PanelContainer).add_theme_stylebox_override("panel", UiKit.box({"late": LATE, "kept": Color("eadfc8")}.get(c.tone, PAPER), UiKit.GREEN_DARK if on else EDGE, z(14, 12), 4 if on else 2, false, z(12, 8)))
	for key in _offers:
		if buttons.has(key):
			var b: Button = buttons[key]
			var lock: String = _offers[key].get("lock", "")
			b.text = lock if lock != "" else ("In the deal" if adds.has(key) else "Add")
			b.disabled = lock != ""
	if tab == "seeds":
		for k in buttons:
			if str(k).begins_with("fill:"):
				var id := str(k).trim_prefix("fill:")
				var n := fill_for(id)
				buttons[k].text = "Fill %d" % n
				buttons[k].visible = n > 0
	_update_deal()


## Coins or cargo changed from outside (a bonus, a milestone).
func _outside() -> void:
	if not _busy:
		_update()


func clear_deal() -> void:
	sell = {}
	want = {}
	adds = {}
	animals = {}
	back = {}
	receipt = {}
	_refresh()


func _sell_everything() -> void:
	for id in _sell_pick:
		if not Game.is_kept(id):
			(_sell_pick[id] as QtyPicker).set_value(maxi(int(sell.get(id, 0)), Game.cargo_count(id) - Game.hold_back(id)))


## Sell first (that pays for the rest and makes room), then vehicles and tools, then what rides
## home in the truck.
func _make_deal() -> void:
	if problem() != "":
		return
	_busy = true
	var lines := deal_lines()
	var before := Game.coins
	var best := ""
	var best_n := 0
	var got := 0
	for id in sell:
		var c := Game.sell_cargo(id, int(sell[id]))
		got += c
		if c > best_n:
			best_n = c
			best = id
	for id in back:
		for i in int(back[id]):
			if Game.sell_back(id):
				got += _back_price(id)
	if adds.has("sell_back:trailer") and Game.sell_back("trailer"):
		got += _back_price("trailer")
	for k in adds:
		if k != "sell_back:trailer" and not _offers[k].buy.call():
			Game.toast.emit("The %s didn't go through" % str(_offers[k].title).to_lower(), _offers[k].icon)
	for k in animals:
		for i in int(animals[k]):
			var why := Game.buy_animal(k)
			if why != "":
				Game.toast.emit(why, k)
	for id in want:
		Game.buy_to_cargo(id, int(want[id]))
	earned += got
	# (Shipping-log bonuses land in your purse too: they aren't part of the deal.)
	var net := 0
	for l in lines[0]:
		net += int(l[1])
	for l in lines[1]:
		net -= int(l[1])
	spent += got - net
	var waiting := PackedStringArray()
	for id in Game.PRODUCE:
		if Game.cargo_count(id) > 0:
			for a in Game.asked_for(id):
				if not a[0] in waiting:
					waiting.append(a[0])
	receipt = {"lines": lines, "net": net, "before": before, "best": "Best seller: %s, %s coins%s" % [Game.item_name(best).to_lower(), num(best_n), ", on a good day for it" if Game.price_trend(best) > 0 else ""] if best != "" else "", "best_icon": best,
		"waiting": "%s %s still waiting. You kept what they need." % [" and ".join(waiting), "is" if waiting.size() == 1 else "are"] if not waiting.is_empty() else ""}
	sell = {}
	want = {}
	adds = {}
	animals = {}
	back = {}
	_busy = false
	_stamped = false
	Sfx.play("coin", -2.0)
	Sfx.play("chores_done", -6.0)
	_refresh()
	if _deal_view:
		_deal_view.visible = true


## "DEAL!" on the finished card: it thumps down the first time.
var _stamped := false


func _stamp() -> void:
	var p := PanelContainer.new()
	p.name = "Stamp"
	p.add_theme_stylebox_override("panel", UiKit.box(Color("fff7e8"), UP, 12, z(4, 2), false, z(9, 6)))
	p.add_child(UiKit.label("DEAL!", z(24, 17), UP))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deal_top.add_child(p)
	p.position = Vector2(z(286, 200), z(2, 4))
	p.rotation = 0.17
	if _stamped:
		return
	_stamped = true
	p.scale = Vector2.ONE * 1.8
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Driving off with a deal that isn't made: ask first.
func _go_home() -> void:
	if is_empty_deal() or Settings.skip_ask:
		home_requested.emit()
		return
	_close_ask()
	var p := ConfirmPanelScript.new()
	p.title = "Leave without the deal?"
	p.text = "You picked things but haven't pressed Make the deal."
	p.yes_text = "Drive home"
	p.no_text = "Stay"
	p.confirmed.connect(func():
		_close_ask()
		home_requested.emit())
	p.closed.connect(_close_ask)
	add_child(p)
	ask = p


func _close_ask() -> void:
	if ask != null and is_instance_valid(ask):
		ask.queue_free()
	ask = null
