extends Control
## build-8o: your roadside stall at the corner of the lane. Put out up to 6 kinds of what you
## carry; passers-by buy some now and then between 7 AM and 7 PM, at 70% of the market price.
## Coins come to you as things sell; what's left stays out for tomorrow.

signal closed

var buttons := {} # for tests: "put:<id>", "putall:<id>", "take:<id>", "close"
var _left: VBoxContainer
var _right: VBoxContainer
var _note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Roadside stall", 980)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	var l := UiKit.label("Passers-by buy now and then from 7 AM to 7 PM, at 70%% of the market price. Up to %d kinds; what's left stays out for tomorrow." % Game.STALL_KINDS, 18, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 920
	body.add_child(l)
	_note = UiKit.label("", 19, UiKit.DARK)
	body.add_child(_note)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	var a := VBoxContainer.new()
	a.custom_minimum_size.x = 450
	a.add_child(UiKit.label("YOU'RE CARRYING", 17, UiKit.MUTED))
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 6)
	a.add_child(_left)
	cols.add_child(a)
	var b := VBoxContainer.new()
	b.custom_minimum_size.x = 450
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
	v.custom_minimum_size.x = 230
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
		for amt in [1, 0]:
			var bt := UiKit.button("Put 1" if amt == 1 else "All", "tan", 16)
			bt.disabled = full
			bt.pressed.connect(func():
				Game.stall_put(id, 1 if amt == 1 else Game.count(id))
				Sfx.play("click", -6.0)
				_refresh())
			row.add_child(bt)
			buttons[("put:" if amt == 1 else "putall:") + id] = bt
		_left.add_child(row)
	if offer.is_empty():
		_left.add_child(UiKit.label("Nothing to sell in your hands. Bring crops, eggs, fish or wild finds.", 16, UiKit.MUTED, false))
	for id in Game.stall:
		var row := _row(id, int(Game.stall[id]))
		var bt := UiKit.button("Take back", "tan", 16)
		bt.pressed.connect(func():
			if Game.stall_take(id, int(Game.stall.get(id, 0))) == 0:
				Game.toast.emit("Your hands are full", "bag")
			Sfx.play("click", -6.0)
			_refresh())
		row.add_child(bt)
		buttons["take:" + id] = bt
		_right.add_child(row)
	if Game.stall.is_empty():
		_right.add_child(UiKit.label("The stall is empty.", 16, UiKit.MUTED, false))
