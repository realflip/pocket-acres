extends Control
## The village notice board by your mailbox: your neighbours' requests (bring what they ask
## for, they pay and become friends), and this season's festival, with a basket to enter on
## the day.

signal closed

var buttons := {} # autotest: "deliver:<id>", "enter", "plus:<item>", "minus:<item>", "close"
var _body: VBoxContainer
var _basket := {} # item -> n for the festival basket
var _result := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Village notice board", 860)
	add_child(parts[0])
	_body = parts[1]
	_refresh()


func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()
	buttons.clear()


func _refresh() -> void:
	_clear()
	_festival_box()
	_body.add_child(UiKit.heading("Requests from the village", 20, "heart"))
	for id in Game.VILLAGERS:
		_body.add_child(_villager_row(id))
	var close := UiKit.button("Close", "tan", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	_body.add_child(close)
	buttons["close"] = close


func _hearts_text(id: String) -> String:
	var h := Game.villager_hearts(id)
	return "♥".repeat(h) + "♡".repeat(10 - h)


func _villager_row(id: String) -> Control:
	var info: Dictionary = Game.VILLAGERS[id]
	var v := Game.villager(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var pic := UiKit.icon("portrait_" + id, 64)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.custom_minimum_size.x = 560
	col.add_child(UiKit.label("%s, %s" % [info.name, info.role], 20))
	var hl := UiKit.label(_hearts_text(id), 18, Color("e0607a"), false)
	hl.tooltip_text = "%d / 10 hearts. Bring what they ask for, and say hello when they drop by the mailbox. Gifts at 3, 6 and 10 hearts." % Game.villager_hearts(id)
	col.add_child(hl)
	var r: Dictionary = v.request
	var txt := ""
	if r.is_empty():
		txt = "Nothing pinned up right now."
	else:
		var left := int(r.due) - Game.day
		txt = "Would love %s (you have %d). Pays %d coins. %s" % [Game.count_text(r.item, int(r.n)), Game.count(r.item), int(r.reward),
			"Last day today!" if left <= 0 else "%d day%s left." % [left, "" if left == 1 else "s"]]
	var t := UiKit.label(txt, 17, UiKit.MUTED, false)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 560
	col.add_child(t)
	row.add_child(col)
	if not r.is_empty():
		# build-8r: say so when it can't be met any more (it's dropped tomorrow morning).
		var mn = get_tree().current_scene if is_inside_tree() else null
		var possible := Game.request_possible(r, mn.get("plot") if mn else null)
		var b := UiKit.button("Deliver" if possible else "Can't make it", "green" if possible else "tan", 18)
		b.disabled = Game.count(r.item) < int(r.n)
		if not possible:
			b.tooltip_text = "Not enough time left to grow it. The request goes away tomorrow."
			t.text += " Not enough time left to grow it."
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func():
			var pay := Game.deliver_village(id)
			if pay > 0:
				Sfx.play("coin", -2.0)
				Game.toast.emit("%s: Thank you so much! +%d coins" % [info.name, pay], "heart")
			_refresh())
		row.add_child(b)
		buttons["deliver:" + id] = b
	return row


# ---------- the festival ----------
func _festival_box() -> void:
	var f: Dictionary = Game.festival()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.kraft(true, 22, 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	_body.add_child(box)
	var head := "%s  ·  day %d of %s" % [f.name, Game.festival_day(), Game.season().capitalize()]
	v.add_child(UiKit.label(head, 22))
	var blurb := UiKit.label(f.blurb + "  Favourites this time count double: %s." % ", ".join(PackedStringArray(f.favor.map(func(x): return Game.item_name(x).to_lower()))), 16, UiKit.MUTED, false)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 780
	v.add_child(blurb)
	var dt := Game.days_to_festival()
	if not Game.is_festival_day():
		v.add_child(UiKit.label("Today! (6 am to 6 pm)" if dt == 0 else ("In %d day%s." % [dt, "" if dt == 1 else "s"] if dt > 0 else "That's over for this season: next season brings the next one."), 18))
		return
	if Game.festival_entered == Game.festival_key():
		var won := ""
		for rb in Game.ribbons:
			if rb.fest == f.name and int(rb.year) == Game.year():
				won = rb.ribbon
		var msg := "You entered your basket. " + ("You won a %s ribbon!" % won if won != "" else "No ribbon this time, but everyone loved it.")
		if not _result.is_empty():
			msg += "  (Score %d.)" % int(_result.score)
		v.add_child(UiKit.label(msg, 18))
		return
	if Game.hour() >= 18.0:
		v.add_child(UiKit.label("The judging's over for today.", 18))
		return
	# Basket builder: up to 10 things from what you carry.
	var n_in := 0
	for k in _basket:
		n_in += int(_basket[k])
	v.add_child(UiKit.label("Your basket (%d / %d): pick from what you're carrying" % [n_in, Game.FESTIVAL_BASKET], 18))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	v.add_child(grid)
	var any := false
	for id in Game.inventory:
		if not Game.is_carried_item(str(id)) or int(Game.ITEMS.get(id, {}).get("sell", 0)) <= 0 or Game.count(id) <= 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(UiKit.icon(id, 32))
		var nm := UiKit.label("%s (%d)" % [Game.item_name(id), Game.count(id)], 17, UiKit.DARK, false)
		nm.custom_minimum_size.x = 170
		row.add_child(nm)
		var cur := int(_basket.get(id, 0))
		var minus := UiKit.button("-", "tan", 18)
		minus.custom_minimum_size = Vector2(36, 36)
		minus.disabled = cur <= 0
		minus.pressed.connect(func():
			_basket[id] = maxi(0, int(_basket.get(id, 0)) - 1)
			if int(_basket[id]) == 0:
				_basket.erase(id)
			_refresh())
		row.add_child(minus)
		buttons["minus:" + str(id)] = minus
		var nl := UiKit.label(str(cur), 18)
		nl.custom_minimum_size.x = 26
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(nl)
		var plus := UiKit.button("+", "tan", 18)
		plus.custom_minimum_size = Vector2(36, 36)
		plus.disabled = cur >= Game.count(id) or n_in >= Game.FESTIVAL_BASKET
		plus.pressed.connect(func():
			_basket[id] = int(_basket.get(id, 0)) + 1
			_refresh())
		row.add_child(plus)
		buttons["plus:" + str(id)] = plus
		grid.add_child(row)
	if not any:
		v.add_child(UiKit.label("Bring some produce from your farm (eggs, milk, crops, jars...) and pick the best.", 16, UiKit.MUTED, false))
	var sc := Game.basket_score(_basket)
	var tier := "no ribbon yet"
	for pz in Game.FESTIVAL_PRIZES:
		if sc >= int(pz[0]):
			tier = "%s ribbon, %d coins" % [pz[1], pz[2]]
			break
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	foot.add_child(UiKit.label("Score %d: %s  (bronze 150 · silver 400 · gold 800)" % [sc, tier], 17, UiKit.MUTED, false))
	var enter := UiKit.button("Enter basket", "gold", 20, "heart")
	enter.disabled = n_in == 0
	enter.pressed.connect(func():
		_result = Game.enter_festival(_basket)
		if not _result.is_empty():
			_basket.clear()
			Sfx.play("coin", -2.0)
			if str(_result.ribbon) != "":
				Game.toast.emit("%s: a %s ribbon! +%d coins" % [Game.festival().name, _result.ribbon, _result.coins], "heart")
			else:
				Game.toast.emit("%s: thanks for taking part!" % Game.festival().name, "heart")
		_refresh())
	foot.add_child(enter)
	buttons["enter"] = enter
	v.add_child(foot)
