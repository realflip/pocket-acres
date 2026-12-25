extends Control
## The parked tractor: hop on, pick the attachment, fill the tank, tip the hopper into the truck.

signal ride_requested
signal closed

var buttons := {} # for autotest: "ride", "att:<id>", "refuel", "hopper", "close"
var _info: Label
var _atts: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parts := UiKit.modal("Tractor", 680)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	add_child(root)

	_info = UiKit.label("", 20, UiKit.DARK, false)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 620
	body.add_child(_info)

	_atts = HBoxContainer.new()
	_atts.alignment = BoxContainer.ALIGNMENT_CENTER
	_atts.add_theme_constant_override("separation", 10)
	body.add_child(_atts)

	var mid := HBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 12)
	var refuel := UiKit.button("Fill the tank", "tan", 20, "fuel")
	refuel.pressed.connect(_refuel)
	mid.add_child(refuel)
	buttons["refuel"] = refuel
	var hop := UiKit.button("Hopper → truck", "tan", 20, "truck")
	hop.pressed.connect(_hopper)
	mid.add_child(hop)
	buttons["hopper"] = hop
	var gr := UiKit.button("Hopper → granary", "tan", 20, "granary")
	gr.visible = Game.granary_capacity() > 0
	gr.pressed.connect(func():
		var n := Game.hopper_to_granary()
		Game.toast.emit("Tipped %d into the granary" % n if n > 0 else "The granary is full", "granary")
		_refresh())
	mid.add_child(gr)
	buttons["granary"] = gr
	body.add_child(mid)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	var ride := UiKit.button("Hop on", "green", 24, "tractor")
	ride.pressed.connect(func(): ride_requested.emit())
	foot.add_child(ride)
	buttons["ride"] = ride
	var close := UiKit.button("Close", "tan", 24)
	close.pressed.connect(func(): closed.emit())
	foot.add_child(close)
	buttons["close"] = close
	body.add_child(foot)
	_refresh()


func _refresh() -> void:
	var t: Dictionary = Game.tractor
	var att: String = t.get("att", "")
	var lines := "Fuel %d / %d  ·  %d fuel can%s with you (%d fuel each).\n" % [t.fuel, Game.TRACTOR.tank, Game.count("fuel"), "" if Game.count("fuel") == 1 else "s", Game.FUEL_PER_CAN]
	if att == "":
		lines += "No attachment yet: buy a tiller, seeder, harvester or plow at the machine depot. You can still drive it around."
	else:
		lines += "Hitched: %s. %s." % [Game.ATTACHMENTS[att].name, Game.ATTACHMENTS[att].desc]
		if att == "seeder":
			lines += " It plants the seeds you have selected on the hotbar (or the first ones you have)."
	if att == "spreader":
		lines += "\nFertilizer for %d more tiles." % Game.fertilizer_left()
	if Game.hopper_used() > 0:
		lines += "\nHopper: %d / %d." % [Game.hopper_used(), Game.HOPPER_CAP]
	lines += "\nDrive with WASD or click where to go; each tile it works burns 1 fuel. Press E (or the ride button) to hop off."
	_info.text = lines
	for c in _atts.get_children():
		c.queue_free()
	for id in t.get("atts", []):
		var b := UiKit.button(str(Game.ATTACHMENTS[id].name), "gold" if id == att else "tan", 20, id)
		b.pressed.connect(func():
			Game.tractor.att = id
			Sfx.play("select", -4.0)
			_refresh())
		_atts.add_child(b)
		buttons["att:" + id] = b
	buttons.refuel.disabled = Game.count("fuel") == 0 or int(t.fuel) >= int(Game.TRACTOR.tank)
	buttons.hopper.disabled = Game.hopper_used() == 0
	buttons.granary.disabled = Game.hopper_used() == 0


func _refuel() -> void:
	var n := Game.refuel_tractor()
	if n > 0:
		Sfx.play("water", -4.0)
		Game.toast.emit("Poured in %d fuel can%s: %d / %d" % [n, "" if n == 1 else "s", Game.tractor.fuel, Game.TRACTOR.tank], "fuel")
	_refresh()


func _hopper() -> void:
	var n := Game.hopper_to_truck()
	if n > 0:
		Game.toast.emit("Tipped %d into the truck" % n, "truck")
	elif Game.cargo_free() == 0:
		Game.toast.emit("The truck is full", "truck")
	_refresh()
