extends Control
## A preserves jar, mill or cheese press: put something in (ready the next morning), or see
## what's inside.

signal closed

var piece: Dictionary
var buttons := {} # for autotest: "load:<id>", "close"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info: Dictionary = Game.PIECES[piece.kind]
	var m: Dictionary = Game.MACHINES[piece.kind]
	var parts := UiKit.modal(str(info.name), 800)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	var j: Dictionary = piece.get("job", {})
	var lead := ""
	if not j.is_empty():
		lead = "Working on %d %s: %d %s %s." % [j.n, Game.item_name(j["in"]).to_lower(), j.n, Game.item_name(Game.job_output(piece)), "ready now" if Game.machine_ready(piece) else "ready tomorrow morning"]
	else:
		lead = "Put in up to %d at a time; they're ready the next morning." % int(m.batch)
	var l := UiKit.label(lead, 20, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 560
	body.add_child(l)
	if m.has("recipes"):
		if j.is_empty():
			_recipes(body, l, m, str(info.name).to_lower())
	elif j.is_empty():
		var any := false
		for id in m["in"]:
			if Game.stock_count(id) <= 0:
				continue
			any = true
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(UiKit.icon(id, 38))
			var out := Game.machine_output(piece.kind, id)
			var t := UiKit.label("%s (you have %d) → %s, sells for %d" % [Game.item_name(id), Game.stock_count(id), Game.item_name(out), Game.ITEMS[out].sell], 18, UiKit.DARK, false)
			t.custom_minimum_size.x = 400
			row.add_child(t)
			var most := mini(Game.stock_count(id), int(m.batch))
			var q := QtyPicker.make(most, 1, func(): return most, func(_n): pass)
			row.add_child(q)
			buttons["qty:" + id] = q.field
			var b := UiKit.button("Put in", "green", 18)
			b.pressed.connect(func():
				var n := Game.machine_load(piece, id, q.value)
				if n > 0:
					Sfx.play("plant", -2.0)
					Game.toast.emit("Put %d %s in the %s" % [n, Game.item_name(id).to_lower(), str(info.name).to_lower()], out)
				closed.emit())
			row.add_child(b)
			buttons["load:" + id] = b
			body.add_child(row)
		if not any:
			var names: Array[String] = []
			for id in m["in"]:
				names.append(Game.item_name(id).to_lower())
			var e := UiKit.label("Bring some: %s." % ", ".join(names), 18, UiKit.MUTED, false)
			e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			e.custom_minimum_size.x = 560
			body.add_child(e)
	var close := UiKit.button("Close", "tan", 24)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): closed.emit())
	body.add_child(close)
	buttons["close"] = close


## build-9d: machines with recipes: a row for each thing it can make, with what goes in.
func _recipes(body: VBoxContainer, lead: Label, m: Dictionary, nm: String) -> void:
	if piece.kind == "hive":
		var rate := Game.hive_rate(piece, get_tree().current_scene.plot)
		var fl := Game.hive_flowers(piece, get_tree().current_scene.plot)
		lead.text = "%d tile%s of flowers within reach: %d honey a day.\nEvery %d tiles of flower beds, sunflowers or canola within %d tiles make a jar a day, up to %d. The bees rest in winter." % [
			fl, "" if fl == 1 else "s", rate, Game.HIVE_FLOWERS, Game.HIVE_REACH, Game.HIVE_MAX]
		return
	lead.text = "Makes up to %d at a time; they're ready the next morning." % int(m.batch)
	var hidden := PackedStringArray()
	for r in m.recipes:
		var most := Game.recipe_most(piece.kind, r)
		if most <= 0 and piece.kind == "smokehouse":
			hidden.append(Game.item_name(r.needs.keys()[0]).to_lower())
			continue # (eight kinds of fish: only the ones you have)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiKit.icon(r.out, 42))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UiKit.label("%s  ·  sells for %d" % [Game.item_name(r.out), Game.ITEMS[r.out].sell] if Game.ITEMS[r.out].has("sell") else "%s  ·  for the biggest buildings" % Game.item_name(r.out), 20))
		var need := PackedStringArray()
		for id in r.needs:
			need.append("%d %s (%d)" % [r.needs[id], Game.item_name(id).to_lower(), Game.material_count(id) if id in Game.MATERIALS else Game.stock_count(id)])
		v.add_child(UiKit.label(", ".join(need), 15, UiKit.MUTED, false))
		v.custom_minimum_size.x = 430
		row.add_child(v)
		var key := str(r.out) + ":" + str(r.needs.keys()[0])
		var q: QtyPicker = null
		if most > 0:
			q = QtyPicker.make(most, 1, func(): return most, func(_n): pass)
			row.add_child(q)
			buttons["qty:" + key] = q.field
		var b := UiKit.button("Make", "green", 18)
		b.disabled = most <= 0
		b.pressed.connect(func():
			var n := Game.recipe_load(piece, r, q.value)
			if n > 0:
				Sfx.play({"sawmill": "saw", "oven": "fire", "smokehouse": "fire"}.get(piece.kind, "machine"), -2.0)
				Game.toast.emit("The %s is making %d %s: ready tomorrow" % [nm, n, Game.item_name(r.out).to_lower()], r.out)
			closed.emit())
		row.add_child(b)
		buttons["make:" + key] = b
		body.add_child(row)
	if hidden.size() == (m.recipes as Array).size():
		body.add_child(UiKit.label("Bring some fish: you catch them at the lane pond or your duck pond.", 18, UiKit.MUTED, false))
