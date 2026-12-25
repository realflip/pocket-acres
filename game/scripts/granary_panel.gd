extends Control
## build-9c: the granary's window (big-field crops: into the truck, or into your hands), and the
## water tower's (which big fields it waters). Upgrade is always the first button.

signal upgrade_requested
signal closed

var piece: Dictionary
var buttons := {} # for autotest: "truck:<id>", "take:<id>", "minus:/plus:/all:<id>", "store", "upgrade", "materials", "close"
var _rows: VBoxContainer
var _meter: ProgressBar
var _meter_label: Label
var _note: Label
var _upgrade: Button
var _mats: VBoxContainer
var _amt := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info: Dictionary = Game.PIECES[piece.kind]
	var parts := UiKit.modal(str(info.name), 780)
	add_child(parts[0])
	var body: VBoxContainer = parts[1]
	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 12)
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.add_child(UiKit.icon("granary" if piece.kind == "granary" else "watertower", 44))
	_meter = UiKit.meter(0, 1, 320)
	cap.add_child(_meter)
	_meter_label = UiKit.label("", 24)
	cap.add_child(_meter_label)
	body.add_child(cap)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	if piece.kind == "granary":
		body.add_child(UiKit.scroll_fit(_rows, 430))
	else:
		body.add_child(_rows)
	if piece.kind == "granary":
		var all := UiKit.button("Put in what you're carrying", "gold", 20, "granary")
		all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		all.pressed.connect(func():
			var n := Game.granary_store_all()
			if n > 0:
				Sfx.play("hay", -4.0)
				Game.toast.emit("Put %d in the granary" % n, "granary")
			_refresh())
		body.add_child(all)
		buttons["store"] = all
	_note = UiKit.label("", 18, UiKit.MUTED, false)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 700
	body.add_child(_note)
	_mats = VBoxContainer.new()
	body.add_child(_mats)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	body.add_child(foot)
	_upgrade = UiKit.button("Upgrade", "green", 20, "upgrade")
	_upgrade.pressed.connect(func(): upgrade_requested.emit())
	foot.add_child(_upgrade)
	buttons["upgrade"] = _upgrade
	var close := UiKit.button("Close", "tan", 22)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	buttons["close"] = close
	var cost := Game.piece_upgrade_cost(piece)
	if not cost.is_empty() and not Game.upgrade_ready(piece, cost):
		var mats := UpgradeMaterials.make(piece, cost)
		_mats.add_child(mats)
		buttons["materials"] = mats
		mats.changed.connect(_refresh)
	Game.inventory_changed.connect(_refresh)
	_refresh()


func _line(text: String) -> void:
	var l := UiKit.label(text, 20, UiKit.DARK, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 700
	_rows.add_child(l)


func _refresh() -> void:
	if not is_inside_tree():
		return
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var cost := Game.piece_upgrade_cost(piece)
	if piece.kind == "granary":
		_refresh_granary()
	else:
		var got: int = Game.irrigated_fields().size()
		var most: int = Game.TOWER_FIELDS[int(piece.level) - 1]
		_meter.max_value = most
		_meter.value = got
		_meter_label.text = "%d / %d big fields" % [got, most]
		_line("Every morning it waters each big field its pipes reach, all of it. Lay the pipes in Build mode: Field → Pipe. They run underground, under anything.")
		if got == 0:
			_line("No pipes reach a big field yet.")
	if cost.is_empty():
		_upgrade.text = "Fully upgraded"
		_upgrade.disabled = true
	else:
		var next: int = (Game.GRANARY_CAPS if piece.kind == "granary" else Game.TOWER_FIELDS)[int(piece.level)]
		_upgrade.text = "Upgrade: %s  (%s)" % ["holds %d" % next if piece.kind == "granary" else "waters %d fields" % next, Game.upgrade_cost_text(piece, cost)]
		_upgrade.disabled = not Game.upgrade_ready(piece, cost)


func _refresh_granary() -> void:
	var cap := Game.granary_capacity()
	_meter.max_value = maxi(1, cap)
	_meter.value = Game.granary_used()
	_meter_label.text = "%d / %d" % [Game.granary_used(), cap]
	var any := false
	for id in Game.GRANARY_ITEMS:
		var stored := int(Game.granary.get(id, 0))
		if stored == 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var nb := HBoxContainer.new()
		nb.custom_minimum_size.x = 230
		nb.add_child(UiKit.icon(id, 38))
		nb.add_child(UiKit.label(Game.item_name(id), 22))
		row.add_child(nb)
		var sl := UiKit.label(str(stored), 24)
		sl.custom_minimum_size.x = 70
		row.add_child(sl)
		var amt := clampi(int(_amt.get(id, 10)), 1, stored)
		for step in [["minus:", "-", -10], ["", "", 0], ["plus:", "+", 10], ["all:", "All", 99999]]:
			if step[0] == "":
				var n := UiKit.label(str(amt), 22)
				n.custom_minimum_size.x = 48
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				row.add_child(n)
				continue
			var b := UiKit.button(step[1], "tan", 18)
			b.custom_minimum_size = Vector2(42, 40)
			var d: int = step[2]
			b.pressed.connect(func():
				_amt[id] = clampi(amt + d, 1, stored)
				_refresh())
			row.add_child(b)
			buttons[str(step[0]) + id] = b
		var tr := UiKit.button("To truck", "green", 18, "truck")
		tr.disabled = Game.cargo_free() <= 0
		tr.pressed.connect(func():
			var n := Game.granary_to_truck(id, amt)
			if n > 0:
				Sfx.play("hay", -4.0)
				Game.toast.emit("Loaded %d %s in the truck" % [n, Game.item_name(id).to_lower()], "truck")
			_refresh())
		row.add_child(tr)
		buttons["truck:" + id] = tr
		var tk := UiKit.button("Take", "tan", 18)
		tk.pressed.connect(func():
			Game.granary_take(id, amt)
			_refresh())
		row.add_child(tk)
		buttons["take:" + id] = tk
		_rows.add_child(row)
	if not any:
		_line("Empty. Drive the tractor up to it with a full hopper, or carry field crops here.")
	buttons["store"].disabled = Game.granary_used() >= cap or not Game.GRANARY_ITEMS.any(func(id): return Game.count(id) > 0)
	_note.text = "Truck %d/%d  ·  Carrying %d/%d  ·  The mill takes wheat straight from here" % [Game.cargo_used(), Game.truck_capacity, Game.carried_count(), Game.carry_capacity()]
