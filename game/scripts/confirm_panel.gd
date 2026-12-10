extends Control
## A small yes/no question ("Go to bed?").

signal confirmed
signal closed

var title := ""
var text := ""
var yes_text := "Yes"
var no_text := "Not yet"
var yes_icon := ""
var buttons := {} # for autotest: "yes", "no"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal(title, 520)
	add_child(parts[0])
	var body: VBoxContainer = parts[1]
	var l := UiKit.label(text, 20, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 460
	body.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var yes := UiKit.button(yes_text, "green", 24, yes_icon)
	var no := UiKit.button(no_text, "tan", 24)
	yes.pressed.connect(func(): confirmed.emit())
	no.pressed.connect(func(): closed.emit())
	row.add_child(yes)
	row.add_child(no)
	body.add_child(row)
	buttons = {"yes": yes, "no": no}
