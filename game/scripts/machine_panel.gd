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
	var parts := UiKit.modal(str(info.name), 620)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)
	var j: Dictionary = piece.get("job", {})
	var lead := ""
	if not j.is_empty():
		lead = "Working on %d %s: %d %s %s." % [j.n, Game.item_name(j["in"]).to_lower(), j.n, Game.item_name(Game.machine_output(piece.kind, j["in"])), "ready now" if Game.machine_ready(piece) else "ready tomorrow morning"]
	else:
		lead = "Put in up to %d at a time; they're ready the next morning." % int(m.batch)
	var l := UiKit.label(lead, 20, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 560
	body.add_child(l)
	if j.is_empty():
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
			var b := UiKit.button("Put in %d" % mini(Game.stock_count(id), int(m.batch)), "green", 18)
			b.pressed.connect(func():
				var n := Game.machine_load(piece, id)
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
