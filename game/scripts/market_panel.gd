extends Control
## Village market: sell what's in the truck, buy seeds into the truck, drive home.

signal home_requested
signal stall_requested # build-8t: market day: rent a stall

var _sell_rows: VBoxContainer
var _buy_rows: VBoxContainer # the section rows are being added to
## The shop column is tabs (seed stall, hardware store, machine depot, animal ranch): one shows
## at a time. All are built, so every row's button exists; only the open one is visible.
const TABS := [["seeds", "Seed stall", "market"], ["hardware", "Hardware", "build"], ["depot", "Machine depot", "truck"], ["ranch", "Animal ranch", "cow"]]
var tab := "seeds"
var _sections := {}
var _tab_bar: HBoxContainer
var _shop_title: Label
var _shop_sub: Label
var _meter: ProgressBar
var _meter_label: Label
var _coins: Label
var _earned_label: Label
var earned := 0
var spent := 0
## The colour picked in the machine depot (for a vehicle you buy, or a repaint).
var _pick_paint := -1
var buttons := {} # for autotest: "sell_all", "sell:<id>", "qtysell:<id>", "qty:<id>", "purchase", "cancel", "home"
## build-9g (Marlon): set how many of each thing you want, then Purchase once.
var want := {} # item id -> how many
var _pickers: Array[QtyPicker] = []
var _want_label: Label
var _want_sub: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Village Market", 1180)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	# A striped awning over the stalls.
	var aw := UiKit.awning(46)
	body.add_child(aw)
	body.move_child(aw, 0)
	var topp := PanelContainer.new()
	topp.add_theme_stylebox_override("panel", UiKit.kraft(true, 22, 8))
	topp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	topp.add_child(top)
	top.add_child(UiKit.icon("coin", 40))
	_coins = UiKit.label("", 30)
	top.add_child(_coins)
	var gap := Control.new()
	gap.custom_minimum_size.x = 60
	top.add_child(gap)
	top.add_child(UiKit.icon("truck", 44))
	_meter = UiKit.meter(0, Game.truck_capacity, 260)
	top.add_child(_meter)
	_meter_label = UiKit.label("", 24)
	top.add_child(_meter_label)
	body.add_child(topp)
	# build-8t: market day banner (or when the next one is).
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	mrow.add_theme_constant_override("separation", 12)
	body.add_child(mrow)
	if not Game.dlc:
		mrow.visible = false # build-8z: the market day stall is part of the DLC
	elif Game.market_open_today():
		mrow.add_child(UiKit.label("It's market day! Rent a stall on the square and set your own prices.", 19, UiKit.DARK))
		var sb := UiKit.button("Rent a stall (%d)" % Game.market_rent(), "gold", 20)
		sb.pressed.connect(func(): stall_requested.emit())
		mrow.add_child(sb)
		buttons["stall"] = sb
	else:
		var dm := Game.days_to_market()
		var mt := "Market day was today: see you next week." if Game.is_market_day() else ("Next market day: tomorrow" if dm == 1 else "Next market day in %d days" % dm)
		mt += "  ·  Stall: %s, reputation %d" % [Game.market_level().name, roundi(float(Game.market.rep))]
		if not Game.market.get("request", {}).is_empty():
			mt += "  ·  %s wants %s" % [Game.market.request.who, Game.count_text(Game.market.request.item, int(Game.market.request.n))]
		mrow.add_child(UiKit.label(mt, 17, UiKit.MUTED))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	body.add_child(cols)
	cols.add_child(_column("Sell your harvest", "Prices today", true))
	cols.add_child(_column("Seed stall", "Goes into your truck", false))

	var ep := UiKit.price_tag("", 20)
	ep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_earned_label = ep.get_child(0)
	body.add_child(ep)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var home := UiKit.button("  Drive home", "green", 26, "truck")
	home.pressed.connect(_go_home)
	foot.add_child(home)
	body.add_child(foot)
	buttons["home"] = home

	Game.cargo_changed.connect(_refresh)
	Game.coins_changed.connect(_on_coins)
	_refresh()


## Each shop row sits on its own little paper card.
func _card(row: Control) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UiKit.box(Color("fffaf0"), Color("dcc39c"), 12, 2, false, 10))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(row as BoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.add_child(row)
	return c


## A price on a little chalkboard.
func _price(text: String) -> Control:
	var t := UiKit.price_tag(text, 17)
	t.custom_minimum_size.x = 78
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## build-9a (tester): "Buy this for that much?" with Yes / No before any purchase. Settings has a
## switch for it (Ask before buying).
const ConfirmPanelScript := preload("res://scripts/confirm_panel.gd")
var ask: Control = null


func _confirm(what: String, price: int, icon: String, go: Callable) -> void:
	if not Settings.confirm_buy or Settings.skip_ask:
		go.call()
		return
	_close_ask()
	var p := ConfirmPanelScript.new()
	p.title = "Buy this?"
	p.text = "%s for %d coins.\nYou have %d, so you'll have %d left." % [what, price, Game.coins, Game.coins - price]
	p.yes_text = "Yes, buy"
	p.no_text = "No"
	p.yes_icon = icon if ResourceLoader.exists("res://ui/icons/%s.png" % icon) else "check"
	p.confirmed.connect(func():
		_close_ask()
		go.call())
	p.closed.connect(func():
		_close_ask()
		Sfx.play("close", -8.0))
	add_child(p)
	ask = p
	Sfx.play("open", -8.0)


func _close_ask() -> void:
	if ask != null and is_instance_valid(ask):
		ask.queue_free()
	ask = null


func _on_coins(_c: int) -> void:
	_refresh()


func _column(title: String, sub: String, sell: bool) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.kraft(false, 20, 16))
	p.custom_minimum_size = Vector2(540, 380)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var h := UiKit.title_sign(title, 24)
	var tl: Label = h.get_child(0)
	v.add_child(h)
	var sl := UiKit.label(sub, 17, UiKit.MUTED, false)
	v.add_child(sl)
	if not sell:
		_shop_title = tl
		_shop_sub = sl
		h.visible = false # the tabs say which shop it is
		_tab_bar = HBoxContainer.new()
		_tab_bar.add_theme_constant_override("separation", 6)
		v.add_child(_tab_bar)
		v.move_child(_tab_bar, 0)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	if sell:
		v.add_child(rows)
	else:
		# The shop list is long (seeds, hardware, depot, ranch): it scrolls.
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(0, 336)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(rows)
		v.add_child(sc)
		v.add_child(_want_bar())
	if sell:
		_sell_rows = rows
		var all := UiKit.button("Sell everything", "gold", 22, "coin")
		all.pressed.connect(_sell_everything)
		all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(all)
		buttons["sell_all"] = all
	else:
		for t in TABS:
			var sec := VBoxContainer.new()
			sec.add_theme_constant_override("separation", 6)
			sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rows.add_child(sec)
			_sections[t[0]] = sec
		_buy_rows = _sections.seeds
	return p


func show_tab(id: String) -> void:
	tab = id
	_refresh()


func _refresh_tabs() -> void:
	for c in _tab_bar.get_children():
		c.queue_free()
	for t in TABS:
		if t[0] == "ranch" and not Game.is_blank():
			continue
		if t[0] == "hardware" and not Game.is_blank() and _sections.hardware.get_child_count() == 0:
			continue
		var b := UiKit.button(t[1], "green" if t[0] == tab else "tan", 17, t[2])
		b.custom_minimum_size.y = 44
		var tid: String = t[0]
		b.pressed.connect(func():
			Sfx.play("select", -6.0)
			show_tab(tid))
		_tab_bar.add_child(b)
		buttons["tab:" + tid] = b
	for k in _sections:
		_sections[k].visible = k == tab
	_shop_sub.text = {"seeds": "They go into your truck. Seeds come in sacks: %d seeds take 1 space" % Game.SEED_SACK, "hardware": "Materials ride home in the truck; upgrades are yours at once",
		"depot": "Vehicles, machines and farm equipment", "ranch": "Animals arrive tomorrow morning, if there's room"}.get(tab, "")


func _refresh() -> void:
	if not is_inside_tree():
		return
	_coins.text = str(Game.coins)
	_meter.max_value = Game.truck_capacity
	_meter.value = Game.cargo_used()
	_meter_label.text = "%d / %d" % [Game.cargo_used(), Game.truck_capacity]
	var worth := 0
	for id in Game.PRODUCE:
		worth += Game.cargo_count(id) * int(Game.ITEMS[id].sell)
	_earned_label.text = "In the truck: worth %d   ·   Earned %d   ·   Spent %d" % [worth, earned, spent]

	for c in _sell_rows.get_children():
		c.queue_free()
	var any := false
	for id in Game.PRODUCE:
		var n := Game.cargo_count(id)
		if n == 0:
			continue
		any = true
		var price: int = Game.ITEMS[id].sell
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon(id, 46))
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.custom_minimum_size.x = 150
		nv.add_child(UiKit.label("%s ×%d" % [Game.item_name(id), n], 20))
		nv.add_child(UiKit.label("%d each" % price, 15, UiKit.MUTED, false))
		row.add_child(nv)
		var b := UiKit.button("Sell  +%d" % (price * n), "gold", 18)
		b.custom_minimum_size.x = 130
		var q := QtyPicker.make(n, 1, func(): return n, func(k): b.text = "Sell  +%d" % (price * k), false)
		row.add_child(q)
		buttons["qtysell:" + id] = q.field
		b.pressed.connect(func(): _sell(id, q.value))
		row.add_child(b)
		buttons["sell:" + id] = b
		_sell_rows.add_child(_card(row))
	if not any:
		_sell_rows.add_child(UiKit.label("Your truck has no produce.", 20, UiKit.MUTED, false))
	buttons["sell_all"].disabled = not any

	for k in _sections:
		for c in _sections[k].get_children():
			_sections[k].remove_child(c)
			c.queue_free()
	_pickers.clear()
	var wanted := want
	want = {}
	for id in wanted: # (coins or room may have changed: keep what's still possible)
		var n := mini(int(wanted[id]), _can_buy(id))
		if n > 0:
			want[id] = n
	_buy_rows = _sections.seeds
	if Game.season_seeds().is_empty() and not Game.has_greenhouse():
		var w := UiKit.label("No seeds in winter: nothing grows outside until spring.", 19, UiKit.MUTED, false)
		_buy_rows.add_child(w)
	# build-8f+: seeds grouped by the kind of field they grow in (garden, big field).
	var shop: Array = []
	var stock: Array = Game.shop_items()
	for g in Game.SEED_GROUPS:
		var ids := stock.filter(func(id): return Game.ITEMS.get(id, {}).has("plants") and Game.seed_group(id) == g)
		if not ids.is_empty():
			shop.append("#" + g)
			shop.append_array(ids)
	var rest := stock.filter(func(id): return not Game.ITEMS.get(id, {}).has("plants"))
	if not rest.is_empty():
		shop.append("#other")
		shop.append_array(rest)
	shop.append("-hardware")
	if Game.is_blank():
		shop = shop + ["lumber", "stone", "glass", "sapling"]
	if not Game.has_rod:
		shop.append("*rod")
	for t in Game.TOOL_UPGRADES:
		if not Game.next_tool_upgrade(t).is_empty():
			shop.append("+" + t)
	if Game.is_blank() and Game.house_level() >= 2 and not Game.big_bed:
		shop.append("*bed")
	if Game.is_blank() and Game.house_level() >= 3 and not Game.kitchen:
		shop.append("*kitchen")
	shop.append("-depot")
	if Game.truck_level() < Game.TRUCK_UPGRADES.size():
		shop.append("*truck")
	if Game.truck_kind != "van" and (Game.truck_kind != "pickup" or Game.truck_level() >= Game.TRUCK_UPGRADES.size()):
		shop.append("*van")
	if Game.is_blank() and Game.truck_kind != "roadster" and Game.year() >= 2:
		shop.append("*roadster")
	if Game.is_blank() and not Game.has_tractor():
		shop.append("*tractor")
	if Game.has_tractor():
		shop.append("fuel")
		if "spreader" in Game.tractor.atts:
			shop.append("fertilizer")
		for a in Game.ATTACHMENTS:
			if not a in Game.tractor.atts:
				shop.append("*att:" + a)
	if not Game.barrow_tray:
		shop.append("*tray")
	shop.append_array(Game.PLACEABLES)
	for o in Game.sell_back_offers():
		shop.append("$" + str(o[0]))
	if Game.is_blank():
		shop.append("-ranch")
		for k in Game.RANCH:
			shop.append("@" + k)
	for id in shop:
		if id == "-hardware":
			_buy_rows = _sections.hardware
			continue
		if id.begins_with("#"):
			var head := UiKit.label({"#garden": "Garden seeds  ·  small fields, planted by hand", "#field": "Big field seeds  ·  big fields, tractor work", "#other": "For the animals"}[id], 19, UiKit.MUTED)
			head.name = "Head_" + id.substr(1)
			_buy_rows.add_child(head)
			continue
		if id.begins_with("+"):
			_upgrade_row(id.substr(1))
			continue
		if id == "-depot":
			_buy_rows = _sections.depot
			_paint_row()
			# build-8o: styles for the pickup (decals, wheels, roof rack, bull bar).
			if Game.truck_kind == "pickup":
				for sk in Game.TRUCK_STYLES:
					if Game.has_style(sk):
						continue
					var si: Dictionary = Game.TRUCK_STYLES[sk]
					var key: String = sk
					_offer_row("truck", si.name, si.desc + (" (replaces your current one)" if ":" in key and str(Game.truck_style.get(key.split(":")[0], "")) != "" else ""), int(si.price), "style:" + key, func():
						if Game.buy_style(key):
							Game.toast.emit("%s for your pickup!" % si.name, "truck")
							Sfx.play("chores_done", -6.0)
							return true
						return false)
			continue
		if id == "*truck":
			_truck_row()
			continue
		if id == "*kitchen":
			var kt: Dictionary = Game.KITCHEN
			_offer_row("soup", kt.name, kt.desc, int(kt.price), "kitchen", func():
				if Game.buy_kitchen():
					Game.toast.emit("Your kitchen is in! Click your house to cook", "soup")
					return true
				return false)
			continue
		if id == "*rod":
			_offer_row("rod", Game.ITEMS.rod.name, "Fish the lane pond and your duck ponds", Game.ROD_PRICE, "rod", func():
				if Game.buy_rod():
					Game.toast.emit("A fishing rod! Pick it on the hotbar and click the water", "rod")
					return true
				return false)
			continue
		if id == "*bed":
			var bd: Dictionary = Game.BIG_BED
			_offer_row("bed", bd.name, bd.desc, int(bd.price), "bed", func():
				if Game.buy_big_bed():
					Game.toast.emit("A bigger bed! You'll wake up with %d energy" % Game.max_energy(), "bed")
					return true
				return false)
			continue
		if id == "*tractor":
			var tr0: Dictionary = Game.TRACTOR
			var locked := not Game.tractor_unlocked()
			_offer_row("tractor", tr0.name, ("Own %d fields beyond your starting land to unlock it" % Game.TRACTOR_PARCELS) if locked else tr0.desc + ", 100 fuel", int(tr0.price), "tractor", func():
				if Game.buy_tractor():
					Game.toast.emit("Your tractor will be waiting by the truck when you get home", "tractor")
					return true
				return false)
			if locked:
				buttons["tractor"].disabled = true
			continue
		if id.begins_with("*att:"):
			var aid: String = id.substr(5)
			var ai: Dictionary = Game.ATTACHMENTS[aid]
			_offer_row(aid, ai.name, ai.desc, int(ai.price), "att:" + aid, func():
				if Game.buy_attachment(aid):
					Game.toast.emit("%s bought: pick it in the tractor's window" % ai.name, aid)
					return true
				return false)
			continue
		if id == "*van" or id == "*roadster":
			var vk: String = id.substr(1)
			var vn: Dictionary = Game.VEHICLES[vk]
			var ti := Game.trade_in_value()
			var why := Game.vehicle_block(vk)
			_offer_row("truck" if vk == "van" else "roadster", vn.name, "%s. Your %s counts %d toward it (list price %d)%s" % [vn.desc, "pickup's bed and trailer" if Game.truck_kind == "pickup" else "old " + str(Game.VEHICLES[Game.truck_kind].name).to_lower(), ti, int(vn.price), ("  · " + why) if why != "" else ""], Game.vehicle_price(vk), vk, func():
				if Game.buy_vehicle(vk, maxi(_pick_paint, 0)):
					Game.toast.emit("Your new %s holds %d, and the trip takes %d minutes" % [str(vn.name).to_lower(), Game.truck_capacity, Game.travel_minutes()], "truck")
					return true
				return false)
			if why != "":
				buttons[vk].disabled = true
			continue
		if id.begins_with("$"):
			var sid: String = id.substr(1)
			var back := 0
			for o in Game.sell_back_offers():
				if o[0] == sid:
					back = o[1]
			var sname: String = "Trailer" if sid == "trailer" else Game.item_name(sid)
			_sell_back_row(sid, sname, back)
			continue
		if id == "*tray":
			var tr: Dictionary = Game.BARROW_TRAY
			_offer_row("wheelbarrow", tr.name, tr.desc, int(tr.price), "tray", func():
				if Game.buy_barrow_tray():
					Game.toast.emit("New wheelbarrow tray! It carries %d now" % Game.barrow_capacity(), "wheelbarrow")
					return true
				return false)
			continue
		if id == "-ranch":
			_buy_rows = _sections.ranch
			continue
		if id.begins_with("@"):
			_animal_row(id.substr(1))
			continue
		var price: int = Game.ITEMS[id].buy
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon(id, 46))
		var nl := UiKit.label(Game.item_name(id), 22)
		nl.custom_minimum_size.x = 170
		row.add_child(nl)
		row.add_child(_price("%d each" % price))
		var in_truck := Game.cargo_count(id)
		var tl := UiKit.label("in truck %d" % in_truck if in_truck > 0 else "", 17, UiKit.MUTED, false)
		tl.custom_minimum_size.x = 80
		row.add_child(tl)
		var q := QtyPicker.make(int(want.get(id, 0)), 0, func(): return _can_buy(id), func(n): _set_want(id, n), false)
		row.add_child(q)
		_pickers.append(q)
		buttons["qty:" + id] = q.field
		buttons["plus:" + id] = q.plus
		buttons["minus:" + id] = q.minus
		_buy_rows.add_child(_card(row))
	_refresh_tabs()
	_update_want()


## The most of this you can buy, next to everything else you've set.
func _can_buy(id: String) -> int:
	var left := Game.coins
	for k in want:
		if k != id:
			left -= int(want[k]) * int(Game.ITEMS[k].buy)
	return maxi(0, mini(Game.cargo_room(id, want), left / int(Game.ITEMS[id].buy)))


func _set_want(id: String, n: int) -> void:
	if n > 0:
		want[id] = n
	else:
		want.erase(id)
	_update_want()


func _want_bar() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color("fffaf0"), Color("dcc39c"), 12, 3, false, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_want_label = UiKit.label("", 20)
	_want_sub = UiKit.label("", 15, UiKit.MUTED, false)
	v.add_child(_want_label)
	v.add_child(_want_sub)
	h.add_child(v)
	var go := UiKit.button("Purchase", "green", 20, "coin")
	go.pressed.connect(_purchase)
	h.add_child(go)
	var no := UiKit.button("Cancel", "tan", 20)
	no.pressed.connect(func():
		want = {}
		_refresh())
	h.add_child(no)
	buttons["purchase"] = go
	buttons["cancel"] = no
	return p


func _update_want() -> void:
	var n := 0
	var cost := 0
	var fits := Game.cargo.duplicate()
	for id in want:
		n += int(want[id])
		cost += int(want[id]) * int(Game.ITEMS[id].buy)
		fits[id] = int(fits.get(id, 0)) + int(want[id])
	var used := 0
	for id in fits:
		used += Game.spaces(id, int(fits[id]))
	_want_label.text = "%d thing%s for %d coins" % [n, "" if n == 1 else "s", cost] if n > 0 else "Nothing picked yet"
	_want_sub.text = "Leaves %d coins  ·  truck %d / %d" % [Game.coins - cost, used, Game.truck_capacity] if n > 0 else "Set how many you want, then Purchase"
	buttons["purchase"].disabled = n == 0
	buttons["cancel"].disabled = n == 0
	for q in _pickers:
		q.sync()


func _purchase() -> void:
	var buying := want
	want = {}
	var n := 0
	var before := spent
	for id in buying:
		n += _buy(id, int(buying[id]))
	if n > 0:
		Sfx.play("coin", -4.0)
		Game.toast.emit("Bought %d thing%s for %d coins" % [n, "" if n == 1 else "s", spent - before], "truck")


## Driving off with things picked but not bought: ask first.
func _go_home() -> void:
	if want.is_empty() or Settings.skip_ask:
		home_requested.emit()
		return
	_close_ask()
	var p := ConfirmPanelScript.new()
	p.title = "Leave without buying?"
	p.text = "You picked things at the shop but haven't pressed Purchase."
	p.yes_text = "Drive home"
	p.no_text = "Stay"
	p.confirmed.connect(func():
		_close_ask()
		home_requested.emit())
	p.closed.connect(_close_ask)
	add_child(p)
	ask = p


func _sell(id: String, n: int) -> void:
	var got := Game.sell_cargo(id, n)
	if got > 0:
		earned += got
		Game.toast.emit("Sold %d %s  +%d" % [n, Game.item_name(id), got], "coin")
	_refresh()


func _sell_everything() -> void:
	for id in Game.PRODUCE:
		var n := Game.cargo_count(id)
		if n > 0:
			_sell(id, n)


func _buy(id: String, n: int) -> int:
	var price: int = Game.ITEMS[id].buy
	var got := Game.buy_to_cargo(id, n)
	if got > 0:
		spent += got * price
	_refresh()
	return got


## A tool upgrade at the hardware store (replaces your tool; no truck space needed).
func _upgrade_row(tool: String) -> void:
	var info: Dictionary = Game.next_tool_upgrade(tool)
	var metal: String = Game.TOOL_METALS[Game.tool_level(tool) + 1]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon(metal + "_" + tool, 46))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var nl := UiKit.label(info.name, 21)
	v.add_child(nl)
	v.add_child(UiKit.label(info.desc, 15, UiKit.MUTED, false))
	v.custom_minimum_size.x = 260
	row.add_child(v)
	row.add_child(_price("%d" % info.price))
	var b := UiKit.button("Buy", "green", 18)
	b.disabled = Game.coins < int(info.price)
	b.pressed.connect(func(): _confirm(info.name, int(info.price), metal + "_" + tool, func():
		if Game.buy_tool_upgrade(tool):
			spent += int(info.price)
			Game.toast.emit("New %s! %s" % [str(info.name).to_lower(), info.desc], metal + "_" + tool)
			Sfx.play("chores_done", -4.0)
		_refresh()))
	row.add_child(b)
	buttons["upgrade:" + tool] = b
	_buy_rows.add_child(_card(row))


func _truck_row() -> void:
	var up: Dictionary = Game.TRUCK_UPGRADES[Game.truck_level()]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon(up.icon, 46))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.label(up.name, 21))
	v.add_child(UiKit.label(up.desc, 15, UiKit.MUTED, false))
	v.custom_minimum_size.x = 260
	row.add_child(v)
	row.add_child(_price("%d" % up.price))
	var b := UiKit.button("Buy", "green", 18)
	b.disabled = Game.coins < int(up.price)
	b.pressed.connect(func(): _confirm(up.name, int(up.price), up.icon, func():
		if Game.buy_truck_upgrade():
			spent += int(up.price)
			Game.toast.emit("%s! The truck holds %d now" % [up.name, Game.truck_capacity], up.icon)
			Sfx.play("truck", -4.0)
		_refresh()))
	row.add_child(b)
	buttons["truck_upgrade"] = b
	_buy_rows.add_child(_card(row))


## A one-off purchase row: icon, name, a line of detail, price and a Buy button.
## buy() returns true when it went through.
func _offer_row(icon: String, title: String, desc: String, price: int, key: String, buy: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon(icon, 46))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.label(title, 21))
	v.add_child(UiKit.label(desc, 15, UiKit.MUTED, false))
	v.custom_minimum_size.x = 260
	row.add_child(v)
	row.add_child(_price("%d" % price))
	var b := UiKit.button("Buy", "green", 18)
	b.disabled = Game.coins < price
	b.pressed.connect(func(): _confirm(title, price, icon, func():
		if buy.call():
			spent += price
			Sfx.play("chores_done", -4.0)
		_refresh()))
	row.add_child(b)
	buttons[key] = b
	_buy_rows.add_child(_card(row))


## Vehicle colours: pick one, then buy a vehicle in it, or repaint the one you have.
func _paint_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon("paint" if ResourceLoader.exists("res://ui/icons/paint.png") else "truck", 38))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var cur: String = Game.VEHICLE_PAINTS[Game.truck_paint][0]
	var pick: String = Game.VEHICLE_PAINTS[_pick_paint][0] if _pick_paint >= 0 else "none picked"
	v.add_child(UiKit.label("Vehicle colour", 21))
	v.add_child(UiKit.label("Yours: %s · picked: %s. A vehicle you buy comes in the picked colour" % [cur.to_lower(), pick.to_lower()], 15, UiKit.MUTED, false))
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 6)
	for i in Game.VEHICLE_PAINTS.size():
		var hx: String = Game.VEHICLE_PAINTS[i][1]
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 34)
		b.tooltip_text = Game.VEHICLE_PAINTS[i][0]
		var st := StyleBoxFlat.new()
		st.bg_color = Color(hx) if hx != "" else Color("d8cfc0")
		st.set_corner_radius_all(17)
		st.border_color = UiKit.DARK if i == _pick_paint else Color(0, 0, 0, 0.15)
		st.set_border_width_all(3 if i == _pick_paint else 1)
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		if hx == "":
			b.text = "—"
		var idx := i
		b.pressed.connect(func():
			_pick_paint = idx
			Sfx.play("select", -6.0)
			_refresh())
		sw.add_child(b)
	v.add_child(sw)
	v.custom_minimum_size.x = 340
	row.add_child(v)
	row.add_child(_price("%d" % Game.VEHICLE_REPAINT))
	var rb := UiKit.button("Repaint", "tan", 18)
	rb.disabled = _pick_paint < 0 or _pick_paint == Game.truck_paint or Game.coins < Game.VEHICLE_REPAINT
	rb.pressed.connect(func(): _confirm("A coat of %s paint" % str(Game.VEHICLE_PAINTS[_pick_paint][0]).to_lower(), Game.VEHICLE_REPAINT, "paint", func():
		if Game.repaint_vehicle(_pick_paint):
			spent += Game.VEHICLE_REPAINT
			Sfx.play("water", -4.0)
			Game.toast.emit("Your %s is %s now" % ["pickup" if Game.truck_kind == "pickup" else str(Game.VEHICLES[Game.truck_kind].name).to_lower(), str(Game.VEHICLE_PAINTS[Game.truck_paint][0]).to_lower()], "truck")
		_refresh()))
	row.add_child(rb)
	buttons["repaint"] = rb
	_buy_rows.add_child(_card(row))


## The depot buys a trailer or a sprinkler back at half what it cost.
func _sell_back_row(id: String, title: String, back: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon(id, 46))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.label("Sell back: " + title, 21))
	v.add_child(UiKit.label("The depot pays half what it cost" + (" (you have %d)" % Game.count(id) if id != "trailer" else ""), 15, UiKit.MUTED, false))
	v.custom_minimum_size.x = 260
	row.add_child(v)
	row.add_child(_price("+%d" % back))
	var b := UiKit.button("Sell", "tan", 18)
	b.pressed.connect(func():
		if Game.sell_back(id):
			spent -= back
			Sfx.play("coin", -4.0)
			Game.toast.emit("Sold back the %s: +%d coins" % [title.to_lower(), back], "coin")
		_refresh())
	row.add_child(b)
	buttons["sell_back:" + id] = b
	_buy_rows.add_child(_card(row))


func _animal_row(kind: String) -> void:
	var info: Dictionary = Game.RANCH[kind]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.icon(kind, 46))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.label(info.name, 21))
	var home := Game.home_with_room(kind)
	var room_text := ""
	var lq := Game.loose_pen_for(kind) if home.is_empty() else {}
	if not lq.is_empty():
		room_text = "Lives in your pen: it keeps %d animals without a %s" % [Game.PEN_LOOSE, info.home]
	elif home.is_empty():
		room_text = Game.ranch_no_room(kind)
	else:
		room_text = "Room in your %s: %d" % [info.home, Game.piece_free(home)]
		var pk := Game.piece_pen_key(home)
		if Game.is_blank() and pk != "":
			var free := Game.pen_area(Game.pen_by_id(int(pk))) - Game.pen_used(pk)
			room_text += "  ·  pen: %d tile%s free (needs %d)" % [free, "" if free == 1 else "s", int(Game.SPACE.get(kind, 1))]
	v.add_child(UiKit.label(room_text, 15, UiKit.MUTED, false))
	v.custom_minimum_size.x = 260
	row.add_child(v)
	row.add_child(_price("%d" % info.price))
	var b := UiKit.button("Buy", "green", 18)
	b.disabled = (home.is_empty() and lq.is_empty()) or Game.coins < int(info.price)
	b.pressed.connect(func(): _confirm("A %s" % str(info.name).to_lower(), int(info.price), kind, func():
		var why := Game.buy_animal(kind)
		if why == "":
			spent += int(info.price)
			Game.toast.emit("A new %s arrives tomorrow morning" % str(info.name).to_lower(), kind)
			Sfx.play({"cow": "moo", "sheep": "baa", "horse": "neigh", "duck": "quack"}.get(kind, "cluck"), -4.0)
		else:
			Game.toast.emit(why, kind)
		_refresh()))
	row.add_child(b)
	buttons["animal:" + kind] = b
	_buy_rows.add_child(_card(row))
