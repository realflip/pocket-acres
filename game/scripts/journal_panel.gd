extends Control
## Your journal: Hana's request, the shipping log (what you've sold) and its milestones.

signal closed

var buttons := {} # for autotest: "close"
var scroll: ScrollContainer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Journal", 820)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	# build-8r: two tabs: the journal and the crop calendar.
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 10)
	body.add_child(trow)
	# build-8z: the pages scroll, so the tabs and Close always stay on screen.
	var pages := VBoxContainer.new()
	scroll = UiKit.scroll_fit(pages, 330)
	body.add_child(scroll)
	var jb := VBoxContainer.new()
	jb.add_theme_constant_override("separation", 12)
	pages.add_child(jb)
	var cb := VBoxContainer.new()
	cb.add_theme_constant_override("separation", 10)
	cb.visible = false
	pages.add_child(cb)
	var tj := UiKit.button("Journal", "green", 20)
	var tc := UiKit.button("Crop calendar", "tan", 20)
	trow.add_child(tj)
	trow.add_child(tc)
	buttons["tab_journal"] = tj
	buttons["tab_calendar"] = tc
	# The open tab is green, the other tan (8r playtest shot: "disabled" grey read as inactive).
	var show := func(cal: bool):
		jb.visible = not cal
		cb.visible = cal
		_paint(tj, not cal)
		_paint(tc, cal)
		scroll.scroll_vertical = 0
	tj.pressed.connect(func(): show.call(false))
	tc.pressed.connect(func(): show.call(true))
	_build_calendar(cb)

	# Hana's request.
	jb.add_child(UiKit.label("Hana's request", 22))
	var r: Dictionary = Game.hana.get("request", {})
	var rt := ""
	if not r.is_empty():
		var due := int(r.due)
		rt = "Bring her %s by day %d (you have %d). She'll pay %d coins: talk to her with them." % [Game.count_text(r.item, int(r.n)), Game.day_of_season(due), Game.count(r.item), r.reward]
		if Game.day > due:
			rt = "Too late for the %s, but she won't mind. Have a chat with her." % Game.item_name(r.item).to_lower()
	elif not Game.is_blank():
		rt = "Hana doesn't need anything right now."
	elif int(Game.hana.hearts) < Game.REQUEST_HEARTS:
		rt = "Get to know Hana (2 hearts) and she'll start asking you for things from your farm."
	else:
		rt = "Nothing right now. Chat with her: she sometimes needs something."
	if int(Game.hana.get("done", 0)) > 0:
		rt += "  Requests done: %d." % int(Game.hana.done)
	jb.add_child(_para(rt))

	# The village: neighbours and festivals.
	if Game.has_village():
		jb.add_child(UiKit.label("The village", 22))
		var parts2 := PackedStringArray()
		for id in Game.VILLAGERS:
			var h := Game.villager_hearts(id)
			var rq: Dictionary = Game.villager(id).request
			parts2.append("%s %s%s" % [Game.VILLAGERS[id].name, "♥".repeat(h) if h > 0 else "(new)",
				"" if rq.is_empty() else ", wants " + Game.count_text(rq.item, int(rq.n))])
		jb.add_child(_para("  ·  ".join(parts2) + ". Requests are pinned on your mailbox; click it to deliver."))
		var dt := Game.days_to_festival()
		var ft := "%s: day %d of %s" % [Game.festival().name, Game.festival_day(), Game.season()]
		ft += " (today!)" if dt == 0 else (" (in %d day%s)" % [dt, "" if dt == 1 else "s"] if dt > 0 else " (over for this season)")
		var rb := PackedStringArray()
		for r2 in Game.ribbons:
			rb.append("%s %s (year %d)" % [str(r2.ribbon).capitalize(), r2.fest, int(r2.year)])
		ft += ".  Ribbons: " + (", ".join(rb) if not rb.is_empty() else "none yet.")
		jb.add_child(_para(ft))

	# build-8q: today's warnings (the cards that stay on screen), in case you closed one.
	var today := Game.warn_log.filter(func(e): return int(e.day) == Game.day)
	if not today.is_empty():
		jb.add_child(UiKit.label("Today's warnings", 22))
		var wl := PackedStringArray()
		for e in today:
			wl.append("\u2022  " + str(e.text))
		jb.add_child(_para("\n".join(wl)))

	# build-8o: the farmer's diary, the last few days, newest first.
	if not Game.diary.is_empty():
		jb.add_child(UiKit.label("Diary", 22))
		var lines := PackedStringArray()
		for k in range(Game.diary.size() - 1, maxi(-1, Game.diary.size() - 4), -1):
			var e: Dictionary = Game.diary[k]
			lines.append("Day %d of %s: %s" % [Game.day_of_season(int(e.day)), Game.season(int(e.day)).capitalize(), e.text])
		jb.add_child(_para("\n".join(lines)))

	# Shipping log.
	jb.add_child(UiKit.label("Shipping log", 22))
	jb.add_child(_para("Sold %d things at the market for %d coins in all." % [Game.shipped_total(), Game.earned_total]))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	var any := false
	for id in Game.PRODUCE:
		if not Game.shipped.has(id):
			continue
		any = true
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		cell.add_child(UiKit.icon(id, 28))
		cell.add_child(UiKit.label(str(Game.shipped[id]), 18))
		cell.tooltip_text = Game.item_name(id)
		grid.add_child(cell)
	if any:
		jb.add_child(grid)

	jb.add_child(UiKit.label("Milestones", 22))
	for m in Game.MILESTONES:
		var done: bool = m[0] in Game.milestones_done
		var pr := Game.milestone_progress(m[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon("check" if done else "journal", 26))
		var t := UiKit.label("%s: %s" % [m[1], m[2]], 18, UiKit.DARK if done else UiKit.MUTED, false)
		t.custom_minimum_size.x = 520
		row.add_child(t)
		row.add_child(UiKit.label("+%d ✓" % m[3] if done else "%d / %d  (+%d)" % [pr[0], pr[1], m[3]], 17, UiKit.GREEN_DARK if done else UiKit.MUTED, false))
		jb.add_child(row)

	var close := UiKit.button("Close", "tan", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close


## build-8r: the crop calendar tab: the chart, a key, and what's in your fields now.
const CropCalendarScript := preload("res://scripts/crop_calendar.gd")
var calendar: Control = null
func _build_calendar(cb: VBoxContainer) -> void:
	var left := Game.season_days - Game.day_of_season()
	cb.add_child(_para("%s, day %d of %d: %s. Green: plant during that stretch and it ripens in time. Amber: too late to plant (it would wither when a season it can't grow in starts). Red line: today. Star: festival. Gold bars are big-field crops." % [
		Game.season().capitalize(), Game.day_of_season(), Game.season_days, "last day of the season" if left == 0 else "%d day%s left" % [left, "" if left == 1 else "s"]]))
	calendar = CropCalendarScript.new()
	cb.add_child(calendar)
	_seed_list(cb)
	# Your fields: what's growing, when it's ripe, and whether it makes it.
	cb.add_child(UiKit.label("In your fields", 22))
	var mn = get_tree().current_scene if is_inside_tree() else null
	var plot = mn.get("plot") if mn else null
	var per := {} # crop -> {"n", "ripe", "soonest", "lost"}
	if plot:
		for t in plot.tiles:
			var d: Dictionary = plot.tiles[t]
			if d.crop in ["", "withered"]:
				continue
			var e: Dictionary = per.get(d.crop, {"n": 0, "ripe": 0, "soonest": 999, "lost": 0})
			e.n += 1
			var togo: int = maxi(0, Game.crop_days(d.crop) - int(d.age))
			if togo == 0:
				e.ripe += 1
			else:
				e.soonest = mini(int(e.soonest), togo)
				if togo > Game.window_days_left(d.crop) and not plot.in_greenhouse(t):
					e.lost += 1
			per[d.crop] = e
	if per.is_empty():
		cb.add_child(_para("Nothing growing right now."))
	else:
		var lines := PackedStringArray()
		for c in per:
			var e: Dictionary = per[c]
			var bits := PackedStringArray()
			if int(e.ripe) > 0:
				bits.append("%d ripe now" % int(e.ripe))
			if int(e.soonest) < 999:
				var dd := Game.day + int(e.soonest)
				bits.append("next ripe %s" % ("tomorrow" if int(e.soonest) == 1 else "on %s %d" % [Game.season(dd).capitalize(), Game.day_of_season(dd)]))
			if int(e.lost) > 0:
				bits.append("%d won't ripen before %s ends" % [int(e.lost), Game.season()])
			lines.append("\u2022  %s: %d (%s)" % [Game.item_name(Game.CROPS[c].item), int(e.n), ", ".join(bits)])
		cb.add_child(_para("\n".join(lines)))


## build-8s (Marlon): every seed packet you own, on the calendar tab. Out-of-season ones wait in
## your bag (they don't take basket space) and come back to the hotbar in their season.
func _seed_list(cb: VBoxContainer) -> void:
	cb.add_child(UiKit.label("Your seed packets", 22))
	var now := PackedStringArray()
	var later := PackedStringArray()
	for sid in Game.SEEDS:
		var n := Game.count(sid)
		if n <= 0:
			continue
		var c: String = Game.ITEMS[sid].plants
		var nm := Game.item_name(Game.CROPS[c].item)
		if Game.in_season(c):
			now.append("%s ×%d" % [nm, n])
		else:
			var seas := PackedStringArray()
			for sn in Game.CROPS[c].seasons:
				seas.append(str(sn).capitalize())
			later.append("%s ×%d (%s)" % [nm, n, "/".join(seas)])
	var st := "In season (on your hotbar): " + (", ".join(now) if not now.is_empty() else "none")
	st += "\nKept for later: " + (", ".join(later) if not later.is_empty() else "none")
	if Game.has_greenhouse() and not later.is_empty():
		st += "\nYou have a greenhouse, so you can plant any of these in it now."
	var sl := _para(st)
	sl.name = "SeedList"
	cb.add_child(sl)
	seed_text = st


var seed_text := ""


## Give button b the green or tan look (copied from a fresh UiKit button).
static func _paint(b: Button, green: bool) -> void:
	var tpl := UiKit.button("x", "green" if green else "tan", 20)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, tpl.get_theme_stylebox(st))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, tpl.get_theme_color(c))
	tpl.free()


func _para(text: String) -> Label:
	var l := UiKit.label(text, 18, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 760
	return l
