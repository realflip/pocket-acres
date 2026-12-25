extends Control
## build-9b (Marlon): "Who moves in first?" A finished coop or barn asks which animals it starts
## with. Later leaves it open: click the building to choose.

signal chosen(kind: String)
signal closed

var piece: Dictionary
var buttons := {} # for autotest: "first:<kind>", "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var nm := str(Game.PIECES[piece.kind].name).to_lower()
	var parts := UiKit.modal("Who moves in first?", 640)
	add_child(parts[0])
	var body: VBoxContainer = parts[1]
	var l := UiKit.label("Your %s is ready. These animals come with it, free. You can buy more of either kind at the animal ranch." % nm, 20, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 580
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	var gives := {"chicken": "Eggs in the nest every fed day", "duck": "A duck egg each, every fed day", "cow": "Milk every fed day", "sheep": "Wool every %d fed days" % Game.WOOL_DAYS}
	for kind in Game.FIRST_CHOICE[piece.kind]:
		var n: int = Game.FIRST_CHOICE[piece.kind][kind]
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 8)
		v.custom_minimum_size.x = 260
		var ic := UiKit.icon(kind, 104)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var words: String = {"chicken": "2 hens", "duck": "2 ducks", "cow": "A cow", "sheep": "A sheep"}[kind]
		var why := Game.first_problem(piece, kind)
		var space := n * int(Game.SPACE[kind])
		for txt in [gives[kind], why if why != "" else "Takes %d tile%s of pen" % [space, "" if space == 1 else "s"]]:
			var t := UiKit.label(txt, 17, UiKit.MUTED, false)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(t)
		var b := UiKit.button(words, "green", 24)
		b.disabled = why != ""
		b.pressed.connect(func(): chosen.emit(kind))
		v.add_child(b)
		buttons["first:" + str(kind)] = b
		row.add_child(v)
	var close := UiKit.button("Later", "tan", 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close
