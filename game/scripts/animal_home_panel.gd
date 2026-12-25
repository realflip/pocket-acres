extends Control
## Coop / barn window: who lives here, how much room is left, upkeep and the "make it bigger"
## upgrade. More animals come from the animal ranch at the market.

signal upgrade_requested
signal repair_requested
signal closed

var piece: Dictionary
var buttons := {} # for autotest: "upgrade", "repair", "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info: Dictionary = Game.PIECES[piece.kind]
	var parts := UiKit.modal(str(info.name), 640)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	var kind := Game.base_kind(piece)
	if kind == "":
		kind = {"coop": "chicken", "barn": "cow", "stable": "horse"}.get(piece.kind, "cow")
	var word: String = "animals"
	var room := Game.piece_room(piece)
	var living := Game.piece_residents(piece, false)
	var coming := Game.piece_residents(piece) - living

	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 12)
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.add_child(UiKit.icon(kind, 44))
	var m := UiKit.meter(living + coming, room, 260)
	cap.add_child(m)
	cap.add_child(UiKit.label("%d / %d %s" % [living + coming, room, word], 24))
	body.add_child(cap)
	if coming > 0:
		var c := UiKit.label("%d arriving tomorrow morning" % coming, 18, UiKit.MUTED, false)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(c)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	body.add_child(rows)
	for id in Game.animals:
		var bits := str(id).split("_")
		if bits.size() < 3 or bits[1] != str(int(piece.id)):
			continue
		var a: Dictionary = Game.animals[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon(a.kind, 34))
		var nl := UiKit.label(str(a.name), 22)
		nl.custom_minimum_size.x = 180
		row.add_child(nl)
		var hearts := Game.hearts_of(id)
		var hl := HBoxContainer.new()
		hl.add_theme_constant_override("separation", 2)
		hl.custom_minimum_size.x = 150
		for k in 5:
			var hi := UiKit.icon("heart", 24)
			hi.modulate.a = 1.0 if k < hearts else 0.22
			hl.add_child(hi)
		row.add_child(hl)
		row.add_child(UiKit.label("fed" if a.fed else "hungry", 18, UiKit.MUTED, false))
		rows.add_child(row)

	var note := UiKit.label("", 17, UiKit.MUTED, false)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 560
	body.add_child(note)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	body.add_child(foot)
	var notes := PackedStringArray()
	# Upgrade always comes first, in every building's window.
	var levels: Array = Game.ROOM[piece.kind]
	var ub: Button
	if int(piece.get("level", 1)) < levels.size():
		var ucost: Dictionary = Game.ROOM_UPGRADES[piece.kind][int(piece.get("level", 1)) - 1]
		ub = UiKit.button("Upgrade: room for %d  (%s)" % [levels[int(piece.get("level", 1))], Game.upgrade_cost_text(piece, ucost)], "green", 20, "upgrade")
		# build-8f: you can drop off part of the materials now and the rest later.
		ub.disabled = not Game.upgrade_ready(piece, ucost) or piece.get("repair", false)
		ub.pressed.connect(func(): upgrade_requested.emit())
		if not Game.upgrade_ready(piece, ucost):
			var mats := UpgradeMaterials.make(piece, ucost)
			body.add_child(mats)
			body.move_child(mats, foot.get_index())
			buttons["materials"] = mats
			var lv: int = levels[int(piece.get("level", 1))]
			mats.changed.connect(func():
				ub.text = "Upgrade: room for %d  (%s)" % [lv, Game.upgrade_cost_text(piece, ucost)]
				ub.disabled = not Game.upgrade_ready(piece, ucost) or piece.get("repair", false))
		notes.append("Upgrading takes an hour of work and %d energy" % Game.BUILD_ENERGY)
	else:
		ub = UiKit.button("Fully upgraded", "green", 20, "upgrade")
		ub.disabled = true
	foot.add_child(ub)
	buttons["upgrade"] = ub
	if piece.get("repair", false):
		var cost: Dictionary = Game.REPAIR[piece.kind]
		var rb := UiKit.button("Repair  (%s)" % Game.cost_text(cost), "gold", 20, "build")
		rb.disabled = Game.missing_text(cost) != ""
		rb.pressed.connect(func(): repair_requested.emit())
		foot.add_child(rb)
		buttons["repair"] = rb
		notes.append("Due for upkeep: %s only every other day until it's repaired" % {"chicken": "eggs", "duck": "eggs", "sheep": "wool"}.get(kind, "milk"))
	notes.append("More %s at the animal ranch (market)" % word)
	var pk := Game.piece_pen_key(piece)
	if Game.is_blank() and pk != "":
		var q: Dictionary = Game.pen_by_id(int(pk))
		notes.append("Its pen: %d of %d tiles used (hens and ducks take 1, sheep 2, cows 3, horses 4). Draw the pen bigger for more" % [Game.pen_used(pk), Game.pen_area(q)])
	note.text = "  ·  ".join(notes)
	var close := UiKit.button("Close", "tan", 22)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	buttons["close"] = close
