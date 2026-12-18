extends Control
## "Storage Shed" window: move crops, eggs, milk and hay between what you're carrying and the
## shed. Upgrade it for more room, or do its seasonal upkeep.

signal upgrade_requested
signal repair_requested
signal closed

var _rows: VBoxContainer
var _meter: ProgressBar
var _meter_label: Label
var _foot_note: Label
var _upgrade_btn: Button
var _repair_btn: Button
var buttons := {} # for autotest: "store_all:<id>", "take:<id>", "store_everything", "upgrade", "repair", "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Storage Shed", 760)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 12)
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.add_child(UiKit.icon("shed", 44))
	_meter = UiKit.meter(0, 1, 320)
	cap.add_child(_meter)
	_meter_label = UiKit.label("", 24)
	cap.add_child(_meter_label)
	body.add_child(cap)

	var head := HBoxContainer.new()
	head.add_child(_spacer(250, UiKit.label("Item", 18, UiKit.MUTED)))
	head.add_child(_spacer(100, UiKit.label("Carrying", 18, UiKit.MUTED)))
	head.add_child(_spacer(90, UiKit.label("In shed", 18, UiKit.MUTED)))
	body.add_child(head)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	body.add_child(_rows)

	var all := UiKit.button("Store everything", "gold", 22, "shed")
	all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	all.pressed.connect(_store_everything)
	body.add_child(all)
	buttons["store_everything"] = all

	_foot_note = UiKit.label("", 18, UiKit.MUTED, false)
	_foot_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_foot_note.custom_minimum_size.x = 680
	body.add_child(_foot_note)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	# Upgrade always comes first, in every building's window.
	_upgrade_btn = UiKit.button("Upgrade", "green", 22, "upgrade")
	_upgrade_btn.pressed.connect(func(): upgrade_requested.emit())
	foot.add_child(_upgrade_btn)
	_repair_btn = UiKit.button("Repair", "gold", 22, "build")
	_repair_btn.pressed.connect(func(): repair_requested.emit())
	foot.add_child(_repair_btn)
	var close := UiKit.button("Close", "tan", 24)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	body.add_child(foot)
	buttons["upgrade"] = _upgrade_btn
	buttons["repair"] = _repair_btn
	buttons["close"] = close

	_mats_slot = VBoxContainer.new()
	body.add_child(_mats_slot)
	body.move_child(_mats_slot, foot.get_index())
	Game.inventory_changed.connect(_refresh)
	_refresh()


## build-8f+: the drop-off rows for the next upgrade (until it's all there).
var _mats_slot: VBoxContainer
var _mats_for := ""


func _show_materials(shed: Dictionary, cost: Dictionary) -> void:
	if _mats_slot == null or shed.is_empty():
		return
	var key := "%d/%s" % [Game.shed_level, Game.upgrade_ready(shed, cost)]
	if key == _mats_for:
		return
	_mats_for = key
	for c in _mats_slot.get_children():
		c.queue_free()
	buttons.erase("materials")
	if Game.upgrade_ready(shed, cost):
		return
	var mats := UpgradeMaterials.make(shed, cost)
	_mats_slot.add_child(mats)
	buttons["materials"] = mats


func _spacer(w: int, child: Control) -> Control:
	child.custom_minimum_size.x = w
	return child


## How many to store / take, per item (the - n + stepper).
var _amt := {}


func _refresh() -> void:
	if not is_inside_tree():
		return
	for c in _rows.get_children():
		c.queue_free()
	var room := Game.shed_capacity() - Game.shed_used()
	var any := false
	for id in Game.SHED_ITEMS:
		var have := Game.count(id)
		var stored := Game.shed_count(id)
		if have == 0 and stored == 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_box := HBoxContainer.new()
		name_box.custom_minimum_size.x = 240
		name_box.add_child(UiKit.icon(id, 40))
		name_box.add_child(UiKit.label(Game.item_name(id), 24))
		row.add_child(name_box)
		row.add_child(_spacer(100, UiKit.label(str(have), 26)))
		row.add_child(_spacer(80, UiKit.label(str(stored), 26)))
		# How many: - n +, then Store or Take that many.
		var most := maxi(have, stored)
		var amt := clampi(int(_amt.get(id, 1)), 1, maxi(1, most))
		_amt[id] = amt
		var minus := UiKit.button("-", "tan", 20)
		minus.custom_minimum_size = Vector2(40, 40)
		minus.disabled = amt <= 1
		minus.pressed.connect(func():
			_amt[id] = maxi(1, int(_amt.get(id, 1)) - 1)
			_refresh())
		row.add_child(minus)
		buttons["minus:" + id] = minus
		var n_lbl := UiKit.label(str(amt), 24)
		n_lbl.custom_minimum_size.x = 36
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(n_lbl)
		var plus := UiKit.button("+", "tan", 20)
		plus.custom_minimum_size = Vector2(40, 40)
		plus.disabled = amt >= most
		plus.pressed.connect(func():
			_amt[id] = mini(most, int(_amt.get(id, 1)) + 1)
			_refresh())
		row.add_child(plus)
		buttons["plus:" + id] = plus
		var put := UiKit.button("Store", "green", 18)
		put.disabled = have == 0 or room <= 0
		put.pressed.connect(func(): _store(id, mini(amt, have)))
		row.add_child(put)
		buttons["store:" + id] = put
		buttons["store_all:" + id] = put
		var take := UiKit.button("Take", "tan", 18)
		take.disabled = stored == 0
		take.pressed.connect(func(): _take(id, mini(amt, stored)))
		row.add_child(take)
		buttons["take:" + id] = take
		_rows.add_child(row)
	if not any:
		var l := UiKit.label("Nothing to store yet. Bring crops, eggs, milk or hay.", 22, UiKit.MUTED, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(l)
	buttons["store_everything"].disabled = not any or room <= 0
	var cap := Game.shed_capacity()
	_meter.max_value = maxi(1, cap)
	_meter.value = Game.shed_used()
	_meter_label.text = "%d / %d" % [Game.shed_used(), cap]
	var shed := Game.done_piece("shed")
	var needs_repair: bool = not shed.is_empty() and shed.get("repair", false)
	_repair_btn.visible = needs_repair
	_repair_btn.text = "Repair  (%s)" % Game.cost_text(Game.REPAIR.shed)
	_repair_btn.disabled = Game.missing_text(Game.REPAIR.shed) != ""
	var lvl := Game.shed_level
	if lvl - 1 < Game.SHED_UPGRADES.size():
		var cost: Dictionary = Game.SHED_UPGRADES[lvl - 1]
		_upgrade_btn.visible = true
		_upgrade_btn.text = "Upgrade to %d  (%s)" % [Game.SHED_CAPS[lvl], Game.upgrade_cost_text(shed, cost)]
		# build-8f: drop off part of the materials now, the rest later.
		_upgrade_btn.disabled = not Game.upgrade_ready(shed, cost) or needs_repair
		_show_materials(shed, cost)
	else:
		_upgrade_btn.text = "Fully upgraded"
		_upgrade_btn.disabled = true
	var notes := PackedStringArray()
	notes.append("%s %d/%d" % ["Wheelbarrow" if Game.barrow.held else "Hands", Game.carried_count(), Game.carry_capacity()])
	if needs_repair:
		notes.append("Due for upkeep: holds half until it's repaired")
	elif not _upgrade_btn.disabled:
		notes.append("Upgrades take an hour of work and %d energy" % Game.BUILD_ENERGY)
	_foot_note.text = "  ·  ".join(notes)


func _store(id: String, want := -1) -> void:
	if want < 0:
		want = Game.count(id)
	var n := Game.store_in_shed(id, want)
	if n < want:
		Game.toast.emit("The shed is full!", "shed")
	_refresh()


func _take(id: String, want := -1) -> void:
	if want < 0:
		want = Game.shed_count(id)
	Game.take_from_shed(id, want)
	_refresh()


func _store_everything() -> void:
	for id in Game.SHED_ITEMS:
		if Game.count(id) > 0:
			Game.store_in_shed(id, Game.count(id))
			if Game.count(id) > 0:
				Game.toast.emit("The shed is full!", "shed")
				break
	_refresh()
