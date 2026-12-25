extends Control
## build-8o: your roadside stall at the corner of the lane. Put out up to 6 kinds of what you
## carry; passers-by buy some now and then between 7 AM and 7 PM, at 70% of the market price.
## Coins come to you as things sell; what's left stays out for tomorrow.

signal closed

var buttons := {} # for tests: "put:<id>", "take:<id>", "qty:<id>", "qtyback:<id>", "close"
var _amt := {}
var _back := {}
var _left: VBoxContainer
var _right: VBoxContainer
var _note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Roadside stall", 1180)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	var l := UiKit.label("Passers-by buy now and then from 7 AM to 7 PM, at 70%% of the market price. Up to %d kinds; what's left stays out for tomorrow." % Game.STALL_KINDS, 18, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1120
	body.add_child(l)
	_note = UiKit.label("", 19, UiKit.DARK)
	body.add_child(_note)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	var a := VBoxContainer.new()
	a.custom_minimum_size.x = 550
	a.add_child(UiKit.label("YOU'RE CARRYING", 17, UiKit.MUTED))
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 6)
	a.add_child(_left)
	cols.add_child(a)
	var b := VBoxContainer.new()
	b.custom_minimum_size.x = 550
	b.add_child(UiKit.label("ON THE STALL", 17, UiKit.MUTED))
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 6)
	b.add_child(_right)
	cols.add_child(b)
	var close := UiKit.button("Close", "green", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close
	_refresh()


func _row(id: String, n: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UiKit.icon(id, 36))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.label("%s  ×%d" % [Game.item_name(id), n], 19))
	v.add_child(UiKit.label("%d each here" % Game.stall_price(id), 14, UiKit.MUTED, false))
	v.custom_minimum_size.x = 180
	row.add_child(v)
	return row


func _refresh() -> void:
	for c in _left.get_children() + _right.get_children():
		c.queue_free()
	var t: Dictionary = Game.stall_today
	_note.text = "Sold today: %d for %d coins  ·  %d of %d kinds out" % [int(t.n), int(t.coins), Game.stall.size(), Game.STALL_KINDS]
	var offer := Game.stall_offer()
	for id in offer:
		var row := _row(id, Game.count(id))
		var full: bool = not Game.stall.has(id) and Game.stall.size() >= Game.STALL_KINDS
		var have := Game.count(id)
		_amt[id] = clampi(int(_amt.get(id, have)), 1, have)
		var q := QtyPicker.make(_amt[id], 1, func(): return have, func(n): _amt[id] = n)
		row.add_child(q)
		buttons["qty:" + id] = q.field
		var bt := UiKit.button("Put out", "green", 16)
		bt.disabled = full
		bt.pressed.connect(func():
			Game.stall_put(id, int(_amt[id]))
			_amt.erase(id)
			_refresh())
		row.add_child(bt)
		buttons["put:" + id] = bt
		_left.add_child(row)
	if offer.is_empty():
		_left.add_child(UiKit.label("Nothing to sell in your hands. Bring crops, eggs, fish or wild finds.", 16, UiKit.MUTED, false))
	for id in Game.stall:
		var row := _row(id, int(Game.stall[id]))
		var out := int(Game.stall[id])
		_back[id] = clampi(int(_back.get(id, out)), 1, out)
		var q := QtyPicker.make(_back[id], 1, func(): return out, func(n): _back[id] = n)
		row.add_child(q)
		buttons["qtyback:" + id] = q.field
		var bt := UiKit.button("Take back", "tan", 16)
		bt.pressed.connect(func():
			var n := int(_back[id])
			_back.erase(id)
			if Game.stall_take(id, n) == 0:
				Game.toast.emit("Your hands are full", "bag")
			Sfx.play("click", -6.0)
			_refresh())
		row.add_child(bt)
		buttons["take:" + id] = bt
		_right.add_child(row)
	if Game.stall.is_empty():
		_right.add_child(UiKit.label("The stall is empty.", 16, UiKit.MUTED, false))
