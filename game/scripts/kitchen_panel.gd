extends Control
## The farmhouse kitchen: cook a meal from what you have (half an hour each). Meals go on the
## hotbar; press E (or Use) with one selected to eat it.

signal closed

var buttons := {} # for autotest: "cook:<id>", "close"
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Kitchen", 720)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	var l := UiKit.label("Cook from your crops and goods (%d minutes each). Eat a meal from the hotbar with E for energy." % Game.COOK_MINUTES, 18, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	body.add_child(l)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	body.add_child(UiKit.scroll_fit(_rows, 300))
	var close := UiKit.button("Close", "tan", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close
	_refresh()


func _refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	for id in Game.MEALS:
		var m: Dictionary = Game.MEALS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon(id, 40))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UiKit.label("%s  +%d energy" % [Game.item_name(id), m.energy], 21))
		var need: Array[String] = []
		for k in m.needs:
			need.append("%d %s (%d)" % [m.needs[k], Game.item_name(k).to_lower() if k != "smoked" else "smoked fish", Game.have_for(k)])
		v.add_child(UiKit.label(", ".join(need) + ("  ·  you have %d" % Game.count(id) if Game.count(id) > 0 else ""), 15, UiKit.MUTED, false))
		v.custom_minimum_size.x = 480
		row.add_child(v)
		var b := UiKit.button("Cook", "green", 18)
		b.disabled = not Game.can_cook(id)
		b.pressed.connect(func():
			if Game.cook(id):
				Sfx.play("chores_done", -6.0)
				Game.toast.emit("Cooked %s: it's on your hotbar" % Game.item_name(id).to_lower(), id)
			_refresh())
		row.add_child(b)
		buttons["cook:" + id] = b
		_rows.add_child(row)
