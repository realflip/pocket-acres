extends Control
## Bottom-of-screen dialogue box with a portrait, name tag and paged lines.

signal finished

var speaker := "Hana"
var portrait := "portrait_hana"
var lines: Array[String] = []
var hearts := 0 # 0-5, shown under the name
var _page := 0
var _text: Label
var _next: Button
var _hearts_row: HBoxContainer
var buttons := {} # autotest: "next"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.box(UiKit.CREAM, UiKit.BROWN, 24, 4, true, 24))
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -560
	box.offset_right = 560
	box.offset_top = -250
	box.offset_bottom = -30
	add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	box.add_child(h)
	var pic := UiKit.icon(portrait, 150)
	pic.custom_minimum_size = Vector2(140, 165)
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	h.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", UiKit.box(UiKit.BROWN, UiKit.BROWN, 12, 0, false, 14))
	tag.add_child(UiKit.label(speaker, 24, UiKit.CREAM))
	top.add_child(tag)
	_hearts_row = HBoxContainer.new()
	for i in 5:
		_hearts_row.add_child(UiKit.icon("heart" if i < hearts else "box", 24))
	top.add_child(_hearts_row)
	v.add_child(top)
	_text = UiKit.label("", 26, UiKit.DARK, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_text)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	_next = UiKit.button("Next", "green", 22)
	_next.pressed.connect(_advance)
	foot.add_child(_next)
	v.add_child(foot)
	buttons["next"] = _next
	_show()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use"):
		get_viewport().set_input_as_handled()
		_advance()


func _show() -> void:
	_text.text = lines[_page] if _page < lines.size() else ""
	_next.text = "Bye!" if _page >= lines.size() - 1 else "Next"


func _advance() -> void:
	_page += 1
	if _page >= lines.size():
		finished.emit()
	else:
		_show()
