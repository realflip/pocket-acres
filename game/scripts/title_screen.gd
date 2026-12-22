extends Control
## Title overlay shown on launch over a slowly drifting view of the farm.

signal continue_pressed
signal new_game_pressed(mode: String)
signal settings_pressed
signal load_pressed(slot: String, which: String) # build-8k; which (8p): "manual" / "auto"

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
		var cont := UiKit.button("Continue  ·  %s, Day %d" % [Game.slot_name if Game.slot_name != "" else "My farm", Game.peek_save_day()], "green", 30)
		cont.custom_minimum_size = Vector2(380, 70)
		cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cont.pressed.connect(func(): continue_pressed.emit())
		col.add_child(cont)
		buttons["continue"] = cont
	# build-8k: Load: every save slot, with its own Load and Delete.
	if not Game.list_saves().is_empty():
		var ld := UiKit.button("Load game", "tan", 28)
		ld.custom_minimum_size = Vector2(380, 62)
		ld.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ld.pressed.connect(_show_load)
		col.add_child(ld)
		buttons["load"] = ld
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

	var credits := UiKit.label("3D assets: Kenney & Quaternius (CC0)  ·  Font: Fredoka (OFL)  ·  Music & sounds: made for Pocket Acres\nDesigned and directed by a solo developer. Code, art and sound made with AI assistance (Claude).", 16, Color("fff7e8"), false)
	credits.add_theme_color_override("font_outline_color", UiKit.BROWN)
	credits.add_theme_constant_override("outline_size", 6)
	credits.anchor_left = 0.5
	credits.anchor_right = 0.5
	credits.anchor_top = 1.0
	credits.anchor_bottom = 1.0
	credits.grow_horizontal = Control.GROW_DIRECTION_BOTH
	credits.offset_left = -300
	credits.offset_right = 300
	credits.offset_top = -68
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(credits)
	var ver := UiKit.label(Game.VERSION, 18, Color("fff7e8"), false)
	ver.name = "Version"
	ver.add_theme_color_override("font_outline_color", UiKit.BROWN)
	ver.add_theme_constant_override("outline_size", 6)
	ver.anchor_left = 1.0
	ver.anchor_right = 1.0
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = -220
	ver.offset_right = -20
	ver.offset_top = -44
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)
	buttons["version"] = ver
	# build-8l: what changed in this version, once.
	if not WhatsNew.pending().is_empty():
		_show_whats_new.call_deferred()


func _on_new() -> void:
	# build-8k: a new farm goes in its own save slot, so nothing is lost: no "start over?" check.
	_show_farm_choice()


# ---------- build-8l: What's new ----------
var whats_new_panel: Control = null


func _show_whats_new() -> void:
	var notes := WhatsNew.pending()
	if notes.is_empty():
		return
	var parts := UiKit.modal("What's new in %s" % Game.VERSION, 760)
	whats_new_panel = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(whats_new_panel)
	for n in notes:
		var l := UiKit.label("\u2022  " + str(n), 20, UiKit.DARK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 700
		body.add_child(l)
	var ok := UiKit.button("Let's play!", "green", 24)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		WhatsNew.mark_seen()
		whats_new_panel.queue_free()
		whats_new_panel = null)
	body.add_child(ok)
	buttons["whats_new_ok"] = ok


# ---------- build-8k: Load game ----------
var load_panel: Control = null
var load_rows := {} # slot -> {"load": Button, "auto": Button or null, "delete": Button}, for tests
var _deleted := false


func _when(unix: int) -> String:
	return Time.get_datetime_string_from_unix_time(unix + _tz_offset(), true).substr(0, 16)


func _show_load() -> void:
	if load_panel and is_instance_valid(load_panel):
		load_panel.queue_free()
	load_rows.clear()
	var parts := UiKit.modal("Load game", 900)
	load_panel = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(load_panel)
	var saves := Game.list_saves()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(840, mini(520, 118 * saves.size() + 10))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for e in saves:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiKit.box(Color("fff7e8"), Color("e2cfae"), 14, 2, false, 12))
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(info)
		info.add_child(UiKit.label("%s  ·  %s" % [str(e.name), "Blank canvas" if e.mode == "blank" else "Starter farm"], 24, UiKit.DARK))
		var slot: String = e.slot
		# build-8p: your own save and the autosave, each with its date. The autosave only shows
		# when it's newer than your save (or there is no save of your own yet).
		var man: Dictionary = e.get("manual", {})
		var aut: Dictionary = e.get("auto", {})
		var show_auto := not aut.is_empty() and (man.is_empty() or int(aut.ms) > int(man.ms))
		if not man.is_empty():
			info.add_child(UiKit.label("Your save: %s  ·  %s" % [man.date, _when(int(man.saved_at))], 17, UiKit.MUTED, false))
		if show_auto:
			info.add_child(UiKit.label("Autosave: %s  ·  %s" % [aut.date, _when(int(aut.saved_at))], 17, UiKit.MUTED, false))
		var lb: Button = null
		if not man.is_empty():
			lb = UiKit.button("Load", "green", 22)
			lb.custom_minimum_size.x = 120
			lb.pressed.connect(func(): load_pressed.emit(slot, "manual"))
			h.add_child(lb)
		var ab: Button = null
		if show_auto:
			ab = UiKit.button("Load autosave", "green" if man.is_empty() else "tan", 20)
			ab.tooltip_text = "Made automatically each night and when you close the game"
			ab.pressed.connect(func(): load_pressed.emit(slot, "auto"))
			h.add_child(ab)
		var db := UiKit.button("Delete", "tan", 20)
		db.tooltip_text = "Delete this save for good"
		db.pressed.connect(func():
			if db.text == "Delete":
				db.text = "Sure? Click again"
				db.add_theme_color_override("font_color", Color("b8432f"))
			else:
				Game.delete_slot(slot)
				_deleted = true
				_show_load())
		h.add_child(db)
		load_rows[slot] = {"load": lb if lb else ab, "auto": ab, "delete": db}
	if saves.is_empty():
		body.add_child(UiKit.label("No saves yet.", 22, UiKit.MUTED, false))
	var close := UiKit.button("Back", "tan", 22)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		load_panel.queue_free()
		load_panel = null
		# A deleted save may have been the one Continue pointed at: rebuild the title screen.
		if _deleted:
			get_tree().reload_current_scene())
	body.add_child(close)
	buttons["load_back"] = close


static func _tz_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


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
	# build-8k: the new farm's name (its save slot; later also on the gate sign and the truck).
	var nrow := HBoxContainer.new()
	nrow.alignment = BoxContainer.ALIGNMENT_CENTER
	nrow.add_theme_constant_override("separation", 10)
	col.add_child(nrow)
	var nl := UiKit.label("Farm name", 26, Color("fff7e8"))
	nl.add_theme_color_override("font_outline_color", UiKit.BROWN)
	nl.add_theme_constant_override("outline_size", 10)
	nrow.add_child(nl)
	var le := LineEdit.new()
	le.custom_minimum_size = Vector2(320, 50)
	le.max_length = 24
	le.add_theme_font_override("font", UiKit.font(true))
	le.add_theme_font_size_override("font_size", 24)
	le.text = Game.free_farm_name()
	Game.next_farm_name = le.text
	le.text_changed.connect(func(t: String): Game.next_farm_name = t.strip_edges())
	nrow.add_child(le)
	buttons["farm_name"] = le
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
