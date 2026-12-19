extends Control
## Your journal: Hana's request, the shipping log (what you've sold) and its milestones.

signal closed

var buttons := {} # for autotest: "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Journal", 820)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	# Hana's request.
	body.add_child(UiKit.label("Hana's request", 22))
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
	body.add_child(_para(rt))

	# The village: neighbours and festivals.
	if Game.has_village():
		body.add_child(UiKit.label("The village", 22))
		var parts2 := PackedStringArray()
		for id in Game.VILLAGERS:
			var h := Game.villager_hearts(id)
			var rq: Dictionary = Game.villager(id).request
			parts2.append("%s %s%s" % [Game.VILLAGERS[id].name, "♥".repeat(h) if h > 0 else "(new)",
				"" if rq.is_empty() else ", wants " + Game.count_text(rq.item, int(rq.n))])
		body.add_child(_para("  ·  ".join(parts2) + ". Requests are pinned on your mailbox; click it to deliver."))
		var dt := Game.days_to_festival()
		var ft := "%s: day %d of %s" % [Game.festival().name, Game.festival_day(), Game.season()]
		ft += " (today!)" if dt == 0 else (" (in %d day%s)" % [dt, "" if dt == 1 else "s"] if dt > 0 else " (over for this season)")
		var rb := PackedStringArray()
		for r2 in Game.ribbons:
			rb.append("%s %s (year %d)" % [str(r2.ribbon).capitalize(), r2.fest, int(r2.year)])
		ft += ".  Ribbons: " + (", ".join(rb) if not rb.is_empty() else "none yet.")
		body.add_child(_para(ft))

	# build-8q: today's warnings (the cards that stay on screen), in case you closed one.
	var today := Game.warn_log.filter(func(e): return int(e.day) == Game.day)
	if not today.is_empty():
		body.add_child(UiKit.label("Today's warnings", 22))
		var wl := PackedStringArray()
		for e in today:
			wl.append("\u2022  " + str(e.text))
		body.add_child(_para("\n".join(wl)))

	# build-8o: the farmer's diary, the last few days, newest first.
	if not Game.diary.is_empty():
		body.add_child(UiKit.label("Diary", 22))
		var lines := PackedStringArray()
		for k in range(Game.diary.size() - 1, maxi(-1, Game.diary.size() - 4), -1):
			var e: Dictionary = Game.diary[k]
			lines.append("Day %d of %s: %s" % [Game.day_of_season(int(e.day)), Game.season(int(e.day)).capitalize(), e.text])
		body.add_child(_para("\n".join(lines)))

	# Shipping log.
	body.add_child(UiKit.label("Shipping log", 22))
	body.add_child(_para("Sold %d things at the market for %d coins in all." % [Game.shipped_total(), Game.earned_total]))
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
		body.add_child(grid)

	body.add_child(UiKit.label("Milestones", 22))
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
		body.add_child(row)

	var close := UiKit.button("Close", "tan", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close


func _para(text: String) -> Label:
	var l := UiKit.label(text, 18, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 760
	return l
