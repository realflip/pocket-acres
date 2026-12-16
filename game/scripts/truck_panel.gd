extends Control
## "Farm Truck" window: move produce between the basket and the truck, then drive to market.

signal drive_requested
signal closed

var _rows: VBoxContainer
var _meter: ProgressBar
var _meter_label: Label
var _drive_btn: Button
var _reason: Label
var buttons := {} # for autotest: "load_all:<id>", "drive", "close"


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
		for n in [1, 5, 0]: # 0 = all
			var b := UiKit.button("Load all" if n == 0 else "Load %d" % n, "green" if n == 0 else "tan", 17)
			b.disabled = cant_load
			var k: int = n
			b.pressed.connect(func(): _load(id, k))
			buttons[("load_all:" if n == 0 else "load%d:" % n) + id] = b
			row.add_child(b)
		for n in [1, 5, 0]:
			var b := UiKit.button("Unload all" if n == 0 else "Unload %d" % n, "tan", 17)
			b.disabled = loaded == 0
			var k: int = n
			b.pressed.connect(func(): Game.unload_cargo(id, Game.cargo_count(id) if k == 0 else k))
			buttons[("unload_all:" if n == 0 else "unload%d:" % n) + id] = b
			if n == 0:
				buttons["unload:" + id] = b # older autotest name
			row.add_child(b)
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


func _load(id: String, n: int) -> void:
	var want := Game.count(id) if n == 0 else mini(n, Game.count(id))
	var moved := Game.load_cargo(id, want)
	if moved < want:
		Game.toast.emit("The truck is full!", "truck")
