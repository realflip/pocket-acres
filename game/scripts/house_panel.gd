extends Control
## Your house: go to bed, or grow it (cabin -> cottage -> farmhouse). An upgrade takes the
## materials up front, then a few build sessions; you keep living in it meanwhile.

signal sleep_requested
signal rest_requested
signal work_requested
signal cook_requested
signal inside_requested # build-8y: one window for the whole cabin
signal closed

var buttons := {} # for autotest: "sleep", "rest", "upgrade" (= "work"), "kitchen", "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lv := Game.house_level()
	var parts := UiKit.modal("Your " + str(Game.HOUSES[lv - 1].name).to_lower(), 780)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	var bed := "a bigger bed" if Game.big_bed else "a small bed"
	var lines := ["Max energy %d (%s%s)." % [Game.max_energy(), bed, ", a proper bedroom" if lv >= 3 else ""]]
	var nxt := Game.next_house()
	var work := Game.house_work()
	var work_btn: Button = null
	if not nxt.is_empty():
		var nm := str(nxt.name).to_lower()
		if work >= 0:
			lines.append("Building the %s: %d of %d sessions done. Each session takes an hour and %d energy." % [nm, work, int(nxt.sessions), Game.BUILD_ENERGY])
			var left := Game.site_missing(Game.layout.get("house_site", {}), nxt.cost)
			if not left.is_empty():
				lines.append("Still needs %s (you have %s). Bring them a bit at a time: each session needs its share." % [Game.cost_text(left), _have_text(left)])
			work_btn = UiKit.button("Upgrade: work on the %s" % nm, "green", 22, "upgrade")
		else:
			lines.append("Next: the %s. %s." % [nm, nxt.desc])
			lines.append("Needs %s (you have %s), then %d build sessions. You can start with part of it and bring the rest later." % [Game.cost_text(nxt.cost), _have_text(nxt.cost), int(nxt.sessions)])
			work_btn = UiKit.button("Upgrade to %s" % nm, "green", 22, "upgrade")
	else:
		lines.append("It's the finest house in the valley.")
		work_btn = UiKit.button("Fully upgraded", "green", 22, "upgrade")
		work_btn.disabled = true
	var rest_why := Game.rest_block()
	lines.append("Rest: sit down for an hour, +%d energy (once a day)." % roundi(Game.max_energy() * Game.REST_SHARE) + ("  %s." % rest_why if rest_why != "" else ""))
	if lv >= 2 and not Game.big_bed:
		lines.append("The hardware store sells a bigger bed now (+%d max energy)." % int(Game.BIG_BED.energy))
	if lv >= 3 and not Game.kitchen:
		lines.append("The hardware store can fit you a kitchen now (%d): cook meals for energy." % int(Game.KITCHEN.price))
	for t in lines:
		var l := UiKit.label(t, 20, UiKit.DARK if t == lines[0] else UiKit.MUTED, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 720
		info.add_child(l)
	body.add_child(info)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	# Upgrade always comes first, in every building's window.
	work_btn.pressed.connect(func(): work_requested.emit())
	foot.add_child(work_btn)
	buttons["work"] = work_btn
	buttons["upgrade"] = work_btn
	var inside := UiKit.button("Go inside", "green", 22, "home")
	inside.pressed.connect(func(): inside_requested.emit())
	inside.visible = Game.dlc # build-8z: the interior is part of the DLC
	foot.add_child(inside)
	buttons["inside"] = inside
	var rest := UiKit.button("Rest", "tan", 22, "bench")
	rest.disabled = rest_why != ""
	rest.pressed.connect(func(): rest_requested.emit())
	foot.add_child(rest)
	buttons["rest"] = rest
	var sleep := UiKit.button("Go to bed", "gold", 22, "bed")
	sleep.pressed.connect(func(): sleep_requested.emit())
	foot.add_child(sleep)
	buttons["sleep"] = sleep
	if Game.kitchen:
		var cook := UiKit.button("Kitchen", "green", 22, "soup")
		cook.pressed.connect(func(): cook_requested.emit())
		foot.add_child(cook)
		buttons["kitchen"] = cook
	var close := UiKit.button("Close", "tan", 24)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	buttons["close"] = close
	body.add_child(foot)


func _have_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for id in cost:
		parts.append("%d %s" % [Game.count(id), id])
	return ", ".join(parts)
