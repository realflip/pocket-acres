extends Control
## Settings / pause window. Opened with Esc, the gear button, or from the title screen.
## in_game adds Resume / Replay tutorial / Save & quit.

signal closed
signal quit_to_title
signal replay_tutorial
signal debug_next_season

var in_game := true
var buttons := {}
var sliders := {}


func _ready() -> void:
	var parts := UiKit.modal("Paused" if in_game else "Settings", 620)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	body.add_child(_section("Sound"))
	_slider(body, "master", "Volume", "volume")
	_slider(body, "music", "Music", "music")
	_slider(body, "sfx", "Sound effects", "sound")
	_slider(body, "ambience", "Birds & animals", "nature")

	body.add_child(_section("Display & controls"))
	if not OS.has_feature("mobile"):
		var fs := _row(body, "screen", "Fullscreen")
		var fb := UiKit.button("On" if Settings.fullscreen else "Off", "green" if Settings.fullscreen else "tan", 22)
		fb.custom_minimum_size = Vector2(150, 50)
		fb.pressed.connect(func():
			Settings.set_value("fullscreen", not Settings.fullscreen)
			fb.text = "On" if Settings.fullscreen else "Off")
		fs.add_child(fb)
		buttons["fullscreen"] = fb
	var tr := _row(body, "phone", "Touch controls")
	var tb := UiKit.button(Settings.touch_mode.capitalize(), "tan", 22)
	tb.custom_minimum_size = Vector2(150, 50)
	tb.tooltip_text = "Auto shows the on-screen joystick on touch screens"
	tb.pressed.connect(func():
		var i: int = (Settings.TOUCH_MODES.find(Settings.touch_mode) + 1) % Settings.TOUCH_MODES.size()
		Settings.set_value("touch_mode", Settings.TOUCH_MODES[i])
		tb.text = Settings.touch_mode.capitalize())
	tr.add_child(tb)
	buttons["touch"] = tb

	var gr := _row(body, "clock", "Game speed")
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 6)
	gr.add_child(gh)
	_speed_buttons(gh)
	var cbr := _row(body, "field", "Crop progress bars")
	var cb := UiKit.button("On" if Settings.crop_bars else "Off", "tan", 19)
	cb.custom_minimum_size = Vector2(96, 46)
	cb.pressed.connect(func():
		Settings.set_value("crop_bars", not Settings.crop_bars)
		cb.text = "On" if Settings.crop_bars else "Off"
		Sfx.play("select", -4.0))
	cbr.add_child(cb)
	buttons["crop_bars"] = cb
	var mbr := _row(body, "sun", "Miniature blur")
	var mb := UiKit.button("On" if Settings.miniature else "Off", "tan", 19)
	mb.custom_minimum_size = Vector2(96, 46)
	mb.tooltip_text = "A soft blur at the edges, like a tiny model farm"
	mb.pressed.connect(func():
		Settings.set_value("miniature", not Settings.miniature)
		mb.text = "On" if Settings.miniature else "Off"
		Sfx.play("select", -4.0))
	mbr.add_child(mb)
	buttons["miniature"] = mb
	var gfx_row := _row(body, "sun", "Graphics")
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
		body.add_child(_section("Farm"))
		var sr := _row(body, "sun", "Season length")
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
		var note := UiKit.label("Crops grow faster in shorter seasons.", 16, UiKit.MUTED, false)
		body.add_child(note)
		_look_rows(body)
		var prow := _row(body, "heart", "Farm pet")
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
		var q := UiKit.button("Save & quit", "tan", 22)
		q.pressed.connect(func(): quit_to_title.emit())
		row.add_child(q)
		buttons["quit"] = q
	if in_game and OS.is_debug_build():
		# Testing only: never shows in exported release builds.
		var dbg := UiKit.button("Debug: skip to next season (F9)", "gold", 18)
		dbg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dbg.pressed.connect(func(): debug_next_season.emit())
		body.add_child(dbg)
		buttons["debug_season"] = dbg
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
	var grow := _row(body, "heart", "")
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
	for o in ["a", "b", "c", "d", "classic"]:
		var nm: String = "Classic" if o == "classic" else ChibiNames.get(o, o)
		var b := UiKit.button(nm, "green" if cur.outfit == o else "tan", 17)
		b.custom_minimum_size = Vector2(78, 44)
		b.pressed.connect(func():
			Game.set_look(o, str(Game.look.gender))
			Sfx.play("select", -4.0)
			_fill_look(og, gg))
		og.add_child(b)
		buttons["look_" + o] = b
	for g in ["m", "f"]:
		var b := UiKit.button("Male" if g == "m" else "Female", "green" if cur.gender == g else "tan", 17)
		b.custom_minimum_size = Vector2(96, 44)
		b.disabled = cur.outfit == "classic"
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
	h.add_theme_constant_override("separation", 12)
	h.add_child(UiKit.icon(icon, 36))
	var l := UiKit.label(text, 24)
	l.custom_minimum_size.x = 220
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
	s.custom_minimum_size = Vector2(260, 44)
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
