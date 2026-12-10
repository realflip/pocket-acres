extends Control
## Title overlay shown on launch over a slowly drifting view of the farm.

signal continue_pressed
signal new_game_pressed(mode: String)
signal settings_pressed

var buttons := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(1.0, 0.95, 0.85, 0.18)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -330
	col.offset_right = 330
	col.offset_top = -300
	col.offset_bottom = 300
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	add_child(col)

	var logo := Label.new()
	logo.text = "Pocket Acres"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", UiKit.font(true))
	logo.add_theme_font_size_override("font_size", 110)
	logo.add_theme_color_override("font_color", Color("ffd65a"))
	logo.add_theme_color_override("font_outline_color", Color("b5571a"))
	logo.add_theme_constant_override("outline_size", 26)
	logo.add_theme_color_override("font_shadow_color", Color(0.35, 0.18, 0.05, 0.35))
	logo.add_theme_constant_override("shadow_offset_y", 10)
	col.add_child(logo)
	var sub := UiKit.label("a cozy little farm", 30, Color("fff7e8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_outline_color", UiKit.BROWN)
	sub.add_theme_constant_override("outline_size", 10)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 30
	col.add_child(gap)

	if Game.has_save():
		var cont := UiKit.button("Continue  ·  Day %d" % Game.peek_save_day(), "green", 32)
		cont.custom_minimum_size = Vector2(380, 70)
		cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cont.pressed.connect(func(): continue_pressed.emit())
		col.add_child(cont)
		buttons["continue"] = cont
	var ng := UiKit.button("New game", "tan" if Game.has_save() else "green", 30)
	ng.custom_minimum_size = Vector2(380, 66)
	ng.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ng.pressed.connect(_on_new)
	col.add_child(ng)
	buttons["new"] = ng
	var st := UiKit.button("Settings", "tan", 26)
	st.custom_minimum_size = Vector2(240, 58)
	st.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	st.pressed.connect(func(): settings_pressed.emit())
	col.add_child(st)
	buttons["settings"] = st
	var quit := UiKit.button("Quit", "tan", 26)
	quit.custom_minimum_size = Vector2(240, 58)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit.pressed.connect(func(): get_tree().quit())
	col.add_child(quit)
	buttons["quit"] = quit

	var credits := UiKit.label("3D assets: Kenney & Quaternius (CC0)  ·  Font: Fredoka (OFL)  ·  Music & sounds: made for Pocket Acres", 16, Color("fff7e8"), false)
	credits.add_theme_color_override("font_outline_color", UiKit.BROWN)
	credits.add_theme_constant_override("outline_size", 6)
	credits.anchor_left = 0.5
	credits.anchor_right = 0.5
	credits.anchor_top = 1.0
	credits.anchor_bottom = 1.0
	credits.offset_left = -300
	credits.offset_right = 300
	credits.offset_top = -44
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(credits)


var _confirm := false
func _on_new() -> void:
	if Game.has_save() and not _confirm:
		_confirm = true
		buttons["new"].text = "Start over? Click again"
		return
	_show_farm_choice()


func _fill_look(orow: HBoxContainer, grow: HBoxContainer) -> void:
	for c in orow.get_children():
		c.queue_free()
	for c in grow.get_children():
		c.queue_free()
	for o in ["a", "b", "c", "d"]:
		var b := UiKit.button({"a": "Sprout", "b": "Haru", "c": "Mochi", "d": "Pip"}[o], "green" if Game.next_look.outfit == o else "tan", 20)
		b.custom_minimum_size = Vector2(100, 50)
		b.tooltip_text = {"a": "Straw hat and overalls", "b": "Kasa hat, samue jacket and a basket", "c": "Knit beanie, sweater and garden apron", "d": "Rain hat, raincoat and wellies"}[o]
		b.pressed.connect(func():
			Game.next_look.outfit = o
			_fill_look(orow, grow))
		orow.add_child(b)
		buttons["look_" + o] = b
	for g in ["m", "f"]:
		var b := UiKit.button("Male" if g == "m" else "Female", "green" if Game.next_look.gender == g else "tan", 20)
		b.custom_minimum_size = Vector2(120, 50)
		b.pressed.connect(func():
			Game.next_look.gender = g
			_fill_look(orow, grow))
		grow.add_child(b)
		buttons["gender_" + g] = b


## New farm: lay out your own land, or start on the ready-made farm.
func _show_farm_choice() -> void:
	var col: VBoxContainer = buttons["new"].get_parent()
	for k in buttons:
		buttons[k].visible = false
	# Your farmer first: outfit and male / female.
	if Game.next_look.is_empty():
		Game.next_look = {"outfit": "a", "gender": "m"}
	var fq := UiKit.label("Your farmer", 30, Color("fff7e8"))
	fq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fq.add_theme_color_override("font_outline_color", UiKit.BROWN)
	fq.add_theme_constant_override("outline_size", 10)
	col.add_child(fq)
	var orow := HBoxContainer.new()
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	orow.add_theme_constant_override("separation", 8)
	col.add_child(orow)
	var grow := HBoxContainer.new()
	grow.alignment = BoxContainer.ALIGNMENT_CENTER
	grow.add_theme_constant_override("separation", 8)
	col.add_child(grow)
	_fill_look(orow, grow)
	var q := UiKit.label("What kind of farm?", 30, Color("fff7e8"))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_color_override("font_outline_color", UiKit.BROWN)
	q.add_theme_constant_override("outline_size", 10)
	col.add_child(q)
	var blank := UiKit.button("Blank canvas", "green", 30, "build")
	blank.custom_minimum_size = Vector2(420, 70)
	blank.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	blank.tooltip_text = "Empty land: place your own cabin, road and fields"
	blank.pressed.connect(func(): new_game_pressed.emit("blank"))
	col.add_child(blank)
	buttons["blank"] = blank
	var sub1 := UiKit.label("Empty land: you place the cabin, road and fields", 18, Color("fff7e8"), false)
	sub1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub1.add_theme_color_override("font_outline_color", UiKit.BROWN)
	sub1.add_theme_constant_override("outline_size", 6)
	col.add_child(sub1)
	var starter := UiKit.button("Starter farm", "tan", 28)
	starter.custom_minimum_size = Vector2(420, 64)
	starter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	starter.pressed.connect(func(): new_game_pressed.emit("starter"))
	col.add_child(starter)
	buttons["starter"] = starter
	var sub2 := UiKit.label("A ready-made farm with animals, to jump right in", 18, Color("fff7e8"), false)
	sub2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub2.add_theme_color_override("font_outline_color", UiKit.BROWN)
	sub2.add_theme_constant_override("outline_size", 6)
	col.add_child(sub2)
