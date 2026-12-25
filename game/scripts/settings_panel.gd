extends Control
## Settings / pause window. Opened with Esc, the gear button, or from the title screen.
## in_game adds Resume / Replay tutorial / Save & quit.

signal closed
signal quit_to_title
signal save_requested
signal save_as_requested(name: String) # build-8k: save into a new named slot
signal quit_no_save
signal replay_tutorial
signal debug_next_season
signal debug_tools # build-8x

var in_game := true
var buttons := {}
var sliders := {}


func _ready() -> void:
	var parts := UiKit.modal("Paused" if in_game else "Settings", 1200 if in_game else 600)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if in_game:
		_farm_sign(root, body.get_parent())
	# Two columns side by side, so it all fits on screen: sound and display on the left,
	# playing and your farm on the right.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	body.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var right := left
	if in_game:
		var div := ColorRect.new()
		div.color = Color("e2cfae")
		div.custom_minimum_size.x = 2
		cols.add_child(div)
		right = VBoxContainer.new()
		right.add_theme_constant_override("separation", 8)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(right)

	left.add_child(_section("Sound"))
	_slider(left, "master", "Volume", "volume")
	_slider(left, "music", "Music", "music")
	_slider(left, "sfx", "Sound effects", "sound")
	_slider(left, "ambience", "Birds & animals", "nature")

	left.add_child(_section("Display"))
	if not OS.has_feature("mobile"):
		var fs := _row(left, "screen", "Fullscreen")
		var fb := UiKit.button("On" if Settings.fullscreen else "Off", "green" if Settings.fullscreen else "tan", 19)
		fb.custom_minimum_size = Vector2(96, 46)
		fb.pressed.connect(func():
			Settings.set_value("fullscreen", not Settings.fullscreen)
			fb.text = "On" if Settings.fullscreen else "Off")
		fs.add_child(fb)
		buttons["fullscreen"] = fb
	var tr := _row(left, "phone", "Touch controls")
	var tb := UiKit.button(Settings.touch_mode.capitalize(), "tan", 19)
	tb.custom_minimum_size = Vector2(96, 46)
	tb.tooltip_text = "Auto shows the on-screen joystick on touch screens"
	tb.pressed.connect(func():
		var i: int = (Settings.TOUCH_MODES.find(Settings.touch_mode) + 1) % Settings.TOUCH_MODES.size()
		Settings.set_value("touch_mode", Settings.TOUCH_MODES[i])
		tb.text = Settings.touch_mode.capitalize())
	tr.add_child(tb)
	buttons["touch"] = tb

	right.add_child(_section("Playing"))
	var gr := _row(right, "clock", "Game speed")
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 6)
	gr.add_child(gh)
	_speed_buttons(gh)
	var cbr := _row(right, "field", "Field progress bubbles")
	var cb := UiKit.button("On" if Settings.crop_bars else "Off", "tan", 19)
	cb.custom_minimum_size = Vector2(96, 46)
	cb.pressed.connect(func():
		Settings.set_value("crop_bars", not Settings.crop_bars)
		cb.text = "On" if Settings.crop_bars else "Off"
		Sfx.play("select", -4.0))
	cbr.add_child(cb)
	buttons["crop_bars"] = cb
	var mbr := _row(left, "sun", "Miniature blur")
	var mb := UiKit.button("On" if Settings.miniature else "Off", "tan", 19)
	mb.custom_minimum_size = Vector2(96, 46)
	mb.tooltip_text = "A soft blur at the edges, like a tiny model farm"
	mb.pressed.connect(func():
		Settings.set_value("miniature", not Settings.miniature)
		mb.text = "On" if Settings.miniature else "Off"
		Sfx.play("select", -4.0))
	mbr.add_child(mb)
	buttons["miniature"] = mb
	var abr := _row(right, "coin", "Ask before buying")
	var ab := UiKit.button("On" if Settings.confirm_buy else "Off", "tan", 19)
	ab.custom_minimum_size = Vector2(96, 46)
	ab.tooltip_text = "The market asks Yes or No before each purchase"
	ab.pressed.connect(func():
		Settings.set_value("confirm_buy", not Settings.confirm_buy)
		ab.text = "On" if Settings.confirm_buy else "Off"
		Sfx.play("select", -4.0))
	abr.add_child(ab)
	buttons["confirm_buy"] = ab
	var gfx_row := _row(left, "sun", "Graphics")
	var gfx_btn := UiKit.button(Settings.graphics.capitalize(), "tan", 19)
	gfx_btn.custom_minimum_size = Vector2(96, 46)
	gfx_btn.tooltip_text = "Auto: full lighting on PC, lighter on phones. Low helps slow computers"
	gfx_btn.pressed.connect(func():
		var i: int = (Settings.GRAPHICS.find(Settings.graphics) + 1) % Settings.GRAPHICS.size()
		Settings.set_value("graphics", Settings.GRAPHICS[i])
		gfx_btn.text = Settings.graphics.capitalize()
		Sfx.play("select", -4.0))
	gfx_row.add_child(gfx_btn)
	buttons["graphics"] = gfx_btn

	if in_game:
		var sr := _row(right, "sun", "Season length")
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 6)
		sr.add_child(sh)
		var opts := {}
		for n in Game.SEASON_LENGTHS:
			var b := UiKit.button("%d days" % n, "green" if Game.season_days == n else "tan", 19)
			b.custom_minimum_size = Vector2(96, 46)
			opts[n] = b
			b.pressed.connect(func():
				Game.set_season_length(n)
				for k in opts:
					opts[k].queue_free()
				_season_buttons_refresh(sh, opts)
				Sfx.play("select", -4.0))
			sh.add_child(b)
			buttons["season_%d" % n] = b
		var note := UiKit.label("Crops grow faster in shorter seasons.", 15, UiKit.MUTED, false)
		right.add_child(note)
		right.add_child(_section("Your farm"))
		_look_rows(right)
		var prow := _row(right, "heart", "Farm pet")
		var pg := HBoxContainer.new()
		pg.add_theme_constant_override("separation", 6)
		prow.add_child(pg)
		_fill_pet(pg)

	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	body.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	if in_game:
		var tut := UiKit.button("Replay tutorial", "tan", 22)
		tut.pressed.connect(func(): replay_tutorial.emit())
		row.add_child(tut)
		buttons["tutorial"] = tut
		var sv := UiKit.button("Save game", "tan", 22)
		sv.pressed.connect(func(): save_requested.emit())
		row.add_child(sv)
		buttons["save"] = sv
		# build-8k: Save as… opens a name box under the buttons; the game then saves to that slot.
		var sa := UiKit.button("Save as\u2026", "tan", 22)
		sa.tooltip_text = "Save this farm under a new name (your other saves stay)"
		row.add_child(sa)
		buttons["save_as"] = sa
		var name_row := HBoxContainer.new()
		name_row.alignment = BoxContainer.ALIGNMENT_CENTER
		name_row.add_theme_constant_override("separation", 10)
		name_row.visible = false
		body.add_child(name_row)
		name_row.add_child(UiKit.label("Save name:", 20, UiKit.DARK))
		var le := LineEdit.new()
		le.custom_minimum_size = Vector2(360, 48)
		le.max_length = 32
		le.add_theme_font_override("font", UiKit.font(false))
		le.add_theme_font_size_override("font_size", 22)
		le.text = ("%s (Day %d)" % [Game.slot_name if Game.slot_name != "" else "My farm", Game.day])
		name_row.add_child(le)
		sliders["save_name"] = le
		var ok := UiKit.button("Save", "green", 22)
		ok.pressed.connect(func():
			if le.text.strip_edges() != "":
				save_as_requested.emit(le.text.strip_edges())
				name_row.visible = false)
		le.text_submitted.connect(func(_t): ok.pressed.emit())
		name_row.add_child(ok)
		buttons["save_as_ok"] = ok
		sa.pressed.connect(func():
			name_row.visible = not name_row.visible
			if name_row.visible:
				le.grab_focus()
				le.select_all())
		var q := UiKit.button("Save & quit", "tan", 22)
		q.pressed.connect(func(): quit_to_title.emit())
		row.add_child(q)
		buttons["quit"] = q
		# build-8f+: quit without saving asks once (the button turns red-ish and says so).
		var nq := UiKit.button("Quit without saving", "tan", 22)
		nq.tooltip_text = "Back to the title screen. Anything since the last save is lost"
		nq.pressed.connect(func():
			if nq.text == "Quit without saving":
				nq.text = "Sure? Click again"
				nq.add_theme_color_override("font_color", Color("b8432f"))
			else:
				quit_no_save.emit())
		row.add_child(nq)
		buttons["quit_no_save"] = nq
	if in_game and OS.is_debug_build():
		# Testing only: never shows in exported release builds.
		var dbg := UiKit.button("Next season (F9)", "gold", 18)
		dbg.tooltip_text = "Debug builds only: skip to the next season"
		dbg.pressed.connect(func(): debug_next_season.emit())
		row.add_child(dbg)
		buttons["debug_season"] = dbg
		# build-8x: testing tools (coins, materials, time, weather...).
		var dt := UiKit.button("Testing tools (F8)", "gold", 18)
		dt.pressed.connect(func(): debug_tools.emit())
		row.add_child(dt)
		buttons["debug_tools"] = dt
	# build-8p: the farm name is renamed on the hanging sign above the window (tap the name);
	# the old Farm name / Rename row is gone.
	# build-8k: for testers only: opens the folder with the saves and the error log
	# (logs/godot.log) to attach to a bug report. Hidden in release builds (no "beta" in VERSION).
	if OS.is_debug_build() or Game.VERSION.contains("beta"):
		var fold := UiKit.button("Bug report files (testers)", "tan", 18)
		fold.tooltip_text = "Opens the folder with your saves and the error log (logs/godot.log). Send the log with any bug report"
		fold.pressed.connect(func(): OS.shell_open(ProjectSettings.globalize_path("user://")))
		var row2 := HBoxContainer.new()
		row2.alignment = BoxContainer.ALIGNMENT_CENTER
		body.add_child(row2)
		row2.add_child(fold)
		buttons["save_folder"] = fold
	var done := UiKit.button("Resume" if in_game else "Done", "green", 24)
	done.custom_minimum_size.x = 170
	done.pressed.connect(func(): closed.emit())
	row.add_child(done)
	buttons["done"] = done


func _section(text: String) -> Label:
	var l := UiKit.label(text.to_upper(), 18, UiKit.MUTED)
	return l


## Your farmer: outfit and male / female (changes right away).
func _look_rows(body: VBoxContainer) -> void:
	var orow := _row(body, "heart", "Farmer")
	var og := HBoxContainer.new()
	og.add_theme_constant_override("separation", 6)
	orow.add_child(og)
	var grow := _row(body, "heart", "Farmer is")
	var gg := HBoxContainer.new()
	gg.add_theme_constant_override("separation", 6)
	grow.add_child(gg)
	_fill_look(og, gg)


func _fill_look(og: HBoxContainer, gg: HBoxContainer) -> void:
	for c in og.get_children():
		c.queue_free()
	for c in gg.get_children():
		c.queue_free()
	var cur: Dictionary = Game.look
	for o in ["a", "b", "c", "d"]: # (build-8o: the classic farmer is gone)
		var nm: String = ChibiNames.get(o, o)
		var b := UiKit.button(nm, "green" if cur.outfit == o else "tan", 17)
		b.custom_minimum_size = Vector2(70, 44)
		b.pressed.connect(func():
			Game.set_look(o, str(Game.look.gender))
			Sfx.play("select", -4.0)
			_fill_look(og, gg))
		og.add_child(b)
		buttons["look_" + o] = b
	for g in ["m", "f"]:
		var b := UiKit.button("Male" if g == "m" else "Female", "green" if cur.gender == g else "tan", 17)
		b.custom_minimum_size = Vector2(96, 44)
		b.pressed.connect(func():
			Game.set_look(str(Game.look.outfit), g)
			Sfx.play("select", -4.0)
			_fill_look(og, gg))
		gg.add_child(b)
		buttons["gender_" + g] = b


func _fill_pet(pg: HBoxContainer) -> void:
	for c in pg.get_children():
		c.queue_free()
	for k in ["dog", "cat", "none"]:
		var b := UiKit.button(k.capitalize(), "green" if Game.pet.get("kind") == k else "tan", 17)
		b.custom_minimum_size = Vector2(86, 44)
		b.pressed.connect(func():
			Game.set_pet(k)
			Sfx.play("select", -4.0)
			_fill_pet(pg))
		pg.add_child(b)
		buttons["pet_" + k] = b


const ChibiNames := {"a": "Sprout", "b": "Haru", "c": "Mochi", "d": "Pip"}


func _row(body: VBoxContainer, icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(UiKit.icon(icon, 30))
	var l := UiKit.label(text, 21)
	l.custom_minimum_size.x = 150
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	body.add_child(h)
	return h


func _slider(body: VBoxContainer, key: String, text: String, icon: String) -> void:
	var h := _row(body, icon, text)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Settings.get(key)
	s.custom_minimum_size = Vector2(220, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var track := UiKit.box(Color("ecdcc4"), UiKit.BROWN, 10, 3, false, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := UiKit.box(Color("6cc24a"), UiKit.BROWN, 10, 3, false, 0)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob: Texture2D = load("res://ui/icons/slider_knob.png")
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", knob)
	var pct := UiKit.label("%d%%" % roundi(s.value * 100), 20, UiKit.MUTED)
	pct.custom_minimum_size.x = 64
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float):
		Settings.set_value(key, v)
		pct.text = "%d%%" % roundi(v * 100)
		if key != "music":
			Sfx.play("bird0" if key == "ambience" else "select", -4.0, 0.02, 120))
	h.add_child(s)
	h.add_child(pct)
	sliders[key] = s


## 1x / 1.5x / 2x: the chosen one is green.
func _speed_buttons(gh: HBoxContainer) -> void:
	for c in gh.get_children():
		c.queue_free()
	for v in Settings.SPEEDS:
		var b := UiKit.button(("%sx" % str(v)).replace(".0x", "x"), "green" if is_equal_approx(Settings.game_speed, v) else "tan", 19)
		b.custom_minimum_size = Vector2(80, 46)
		b.tooltip_text = "Everything runs faster: walking, the clock, the animals"
		b.pressed.connect(func():
			Settings.set_value("game_speed", v)
			_speed_buttons.call_deferred(gh)
			Sfx.play("select", -4.0))
		gh.add_child(b)
		buttons["speed_%s" % str(v)] = b


## Rebuild the season-length buttons so the chosen one is green.
func _season_buttons_refresh(sh: HBoxContainer, opts: Dictionary) -> void:
	opts.clear()
	for n in Game.SEASON_LENGTHS:
		var b := UiKit.button("%d days" % n, "green" if Game.season_days == n else "tan", 19)
		b.custom_minimum_size = Vector2(96, 46)
		opts[n] = b
		b.pressed.connect(func():
			Game.set_season_length(n)
			for k in opts:
				opts[k].queue_free()
			_season_buttons_refresh(sh, opts)
			Sfx.play("select", -4.0))
		sh.add_child(b)
		buttons["season_%d" % n] = b


## build-8o (Marlon picked option 2): your farm's name on a wooden sign hanging above the
## Paused window, with the date and the game's name under it.
var farm_sign: Control = null
func _farm_sign(root: Control, win: Control) -> void:
	var col := VBoxContainer.new()
	col.name = "FarmSign"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var ropes := HBoxContainer.new()
	ropes.alignment = BoxContainer.ALIGNMENT_CENTER
	ropes.add_theme_constant_override("separation", 300)
	ropes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var r := ColorRect.new()
		r.color = Color("c8a46a")
		r.custom_minimum_size = Vector2(6, 22)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ropes.add_child(r)
	col.add_child(ropes)
	var plank := PanelContainer.new()
	plank.add_theme_stylebox_override("panel", UiKit.box(Color("a8743c"), Color("6b4428"), 14, 5, true, 12))
	plank.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# build-8p: tap / click the sign to rename the farm (replaces the Rename row).
	plank.mouse_filter = Control.MOUSE_FILTER_STOP
	plank.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	plank.tooltip_text = "Rename your farm: it's painted on the gate sign, the lane signpost and the truck doors"
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.add_child(v)
	var nm := UiKit.label(Game.farm_title(), 46, Color("fff7e8"))
	nm.name = "FarmName"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override("font_outline_color", Color("5a3a22"))
	nm.add_theme_constant_override("outline_size", 10)
	v.add_child(nm)
	var fe := LineEdit.new()
	fe.name = "FarmNameEdit"
	fe.visible = false
	fe.max_length = 24
	fe.alignment = HORIZONTAL_ALIGNMENT_CENTER
	fe.custom_minimum_size = Vector2(420, 62)
	fe.add_theme_font_override("font", UiKit.font(true))
	fe.add_theme_font_size_override("font_size", 36)
	v.add_child(fe)
	sliders["farm_name"] = fe
	var hint := UiKit.label("tap the name to rename", 13, Color("f3dcb0"))
	hint.name = "RenameHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edit := func():
		if fe.visible:
			return
		fe.text = Game.farm_title()
		nm.visible = false
		hint.text = "Enter to save  ·  Esc to cancel"
		fe.visible = true
		fe.grab_focus()
		fe.select_all()
	var finish := func(keep: bool):
		if not fe.visible:
			return
		fe.visible = false
		nm.visible = true
		hint.text = "tap the name to rename"
		if keep and fe.text.strip_edges() != "" and fe.text.strip_edges() != Game.farm_title():
			Game.set_farm_name(fe.text)
			Sfx.play("select", -4.0)
		if is_inside_tree():
			_place_sign.call_deferred(col, win)
	plank.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			edit.call())
	fe.text_submitted.connect(func(_t): finish.call(true))
	fe.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			fe.accept_event()
			finish.call(false))
	buttons["rename_sign"] = plank
	var sub := UiKit.label("%s  ·  Pocket Acres" % Game.date_text(), 18, Color("ffd65a"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_outline_color", Color("5a3a22"))
	sub.add_theme_constant_override("outline_size", 6)
	v.add_child(sub)
	v.add_child(hint)
	col.add_child(plank)
	root.add_child(col)
	farm_sign = col
	# build-8p: a method, not a lambda: Godot drops the connection when this panel is freed
	# (8o's lambda stayed connected after the panel closed and logged errors on every rename).
	_sign_name = nm
	Game.farm_name_changed.connect(_on_farm_name_changed)
	# Clicking away (e.g. Resume) while typing keeps the new name.
	tree_exiting.connect(func(): finish.call(true))
	_place_sign.call_deferred(col, win)


var _sign_name: Label = null
func _on_farm_name_changed() -> void:
	if is_instance_valid(_sign_name):
		_sign_name.text = Game.farm_title()


func _place_sign(col: Control, win: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(col) or not is_instance_valid(win):
		return
	col.size = col.get_combined_minimum_size()
	col.global_position = Vector2(win.global_position.x + win.size.x * 0.5 - col.size.x * 0.5, maxf(4.0, win.global_position.y - col.size.y + 8.0))
