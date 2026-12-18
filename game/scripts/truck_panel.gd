extends Control
## "Farm Truck" window: move produce between the basket and the truck, then drive to market.

signal drive_requested
signal closed

var _rows: VBoxContainer
var _meter: ProgressBar
var _meter_label: Label
var _drive_btn: Button
var _reason: Label
var buttons := {} # for autotest: "minus:<id>", "plus:<id>", "all:<id>", "load:<id>", "unload:<id>", "drive", "close"
## How many to move per item (0 = all). Kept while the window is open.
var amounts := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Farm Truck", 1060)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 12)
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.add_child(UiKit.icon("truck", 44))
	_meter = UiKit.meter(0, Game.truck_capacity, 320)
	cap.add_child(_meter)
	_meter_label = UiKit.label("", 24)
	cap.add_child(_meter_label)
	body.add_child(cap)

	var head := HBoxContainer.new()
	head.add_child(_spacer(260, UiKit.label("Produce", 18, UiKit.MUTED)))
	head.add_child(_spacer(100, UiKit.label("Carrying", 18, UiKit.MUTED)))
	head.add_child(_spacer(100, UiKit.label("Truck", 18, UiKit.MUTED)))
	body.add_child(head)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	body.add_child(_rows)

	_reason = UiKit.label("", 19, UiKit.MUTED, false)
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_reason)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 18)
	_drive_btn = UiKit.button("  Drive to market", "green", 26, "market")
	_drive_btn.pressed.connect(func(): drive_requested.emit())
	foot.add_child(_drive_btn)
	var close := UiKit.button("Close", "tan", 26)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	body.add_child(foot)
	buttons["drive"] = _drive_btn
	buttons["close"] = close

	Game.cargo_changed.connect(_refresh)
	Game.inventory_changed.connect(_refresh)
	_refresh()


func _spacer(w: int, child: Control) -> Control:
	child.custom_minimum_size.x = w
	return child


func _refresh() -> void:
	if not is_inside_tree():
		return
	for c in _rows.get_children():
		c.queue_free()
	var any := false
	for id in Game.PRODUCE + ["hay"]:
		var have := Game.count(id)
		var loaded := Game.cargo_count(id)
		if have == 0 and loaded == 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_box := HBoxContainer.new()
		name_box.custom_minimum_size.x = 250
		name_box.add_child(UiKit.icon(id, 40))
		name_box.add_child(UiKit.label(Game.item_name(id), 24))
		row.add_child(name_box)
		row.add_child(_spacer(100, UiKit.label(str(have), 26)))
		row.add_child(_spacer(80, UiKit.label(str(loaded), 26)))
		var cant_load := have == 0 or Game.cargo_free() == 0
		# One amount picker (- n + All), then Load and Unload (8f: was six buttons a row).
		var amt: int = amounts.get(id, 0)
		var minus := UiKit.button("−", "tan", 20)
		minus.custom_minimum_size.x = 44
		minus.pressed.connect(func(): _step(id, -1))
		row.add_child(minus)
		var amt_l := UiKit.label("All" if amt == 0 else str(amt), 24)
		amt_l.custom_minimum_size.x = 56
		amt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(amt_l)
		var plus := UiKit.button("+", "tan", 20)
		plus.custom_minimum_size.x = 44
		plus.pressed.connect(func(): _step(id, 1))
		row.add_child(plus)
		var all := UiKit.button("All", "gold" if amt == 0 else "tan", 17)
		all.pressed.connect(func(): set_amount(id, 0))
		row.add_child(all)
		var gap := Control.new()
		gap.custom_minimum_size.x = 18
		row.add_child(gap)
		var lb := UiKit.button("Load", "green", 20)
		lb.disabled = cant_load
		lb.pressed.connect(func(): _load(id, int(amounts.get(id, 0))))
		row.add_child(lb)
		var ub := UiKit.button("Unload", "tan", 20)
		ub.disabled = loaded == 0
		ub.pressed.connect(func():
			var n := int(amounts.get(id, 0))
			Game.unload_cargo(id, Game.cargo_count(id) if n == 0 else mini(n, Game.cargo_count(id))))
		row.add_child(ub)
		buttons["minus:" + id] = minus
		buttons["plus:" + id] = plus
		buttons["all:" + id] = all
		buttons["load:" + id] = lb
		buttons["unload:" + id] = ub
		_rows.add_child(row)
	if not any:
		var l := UiKit.label("Nothing to load yet. Harvest some crops first!", 22, UiKit.MUTED, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(l)
	_meter.max_value = Game.truck_capacity
	_meter.value = Game.cargo_used()
	_meter_label.text = "%d / %d" % [Game.cargo_used(), Game.truck_capacity]
	var why := Game.market_open_reason()
	_drive_btn.disabled = why != ""
	var carry := "%s %d/%d" % ["Wheelbarrow" if Game.barrow.held else "Hands", Game.carried_count(), Game.carry_capacity()]
	_reason.text = (why if why != "" else "Market trip: 1 hour each way. Open %s – %s." % [Game.time_text(Game.MARKET_OPEN), Game.time_text(Game.MARKET_CLOSE)]) + "\n" + carry + ("" if Game.barrow.held else "  ·  By hand: one heavy thing (hay, pumpkin) at a time")


## The amount picker: "+" from All starts at 1; 1, 5, 10, 15...; "-" below 1 goes back to All.
func _step(id: String, dir: int) -> void:
	var n: int = amounts.get(id, 0)
	if dir > 0:
		n = 1 if n == 0 else (5 if n == 1 else n + 5)
	else:
		n = 0 if n <= 1 else (1 if n <= 5 else n - 5)
	set_amount(id, n)


func set_amount(id: String, n: int) -> void:
	amounts[id] = maxi(0, n)
	_refresh()


func _load(id: String, n: int) -> void:
	var want := Game.count(id) if n == 0 else mini(n, Game.count(id))
	var moved := Game.load_cargo(id, want)
	if moved < want:
		Game.toast.emit("The truck is full!", "truck")
