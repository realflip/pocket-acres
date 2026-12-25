class_name UpgradeMaterials
extends VBoxContainer
## build-8f+: the materials for a building upgrade (shed, coop, barn, stable), dropped off by
## hand. Each material has a row: how much is in / how much it needs, an amount picker and a
## Drop button. The building's Upgrade button turns solid once everything is there
## (Marlon's playtest: choose what to hand over instead of it taking everything at once).

signal changed

var owner_piece: Dictionary
var cost: Dictionary
var amounts := {} # material id -> amount to drop next
var buttons := {} # for autotest: "drop:<id>", "plus:<id>", "minus:<id>"


static func make(piece: Dictionary, upgrade_cost: Dictionary) -> UpgradeMaterials:
	var w := UpgradeMaterials.new()
	w.owner_piece = piece
	w.cost = upgrade_cost
	return w


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	buttons.clear()
	var head := UiKit.label("Materials for the upgrade", 18, UiKit.MUTED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(head)
	var have: Dictionary = owner_piece.get("up_site", {}).get("delivered", {})
	for id in cost:
		var need := int(cost[id])
		var got := int(have.get(id, 0))
		var left := need - got
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.add_child(UiKit.icon(id, 34))
		var nl := UiKit.label("%s  %d / %d" % [Game.item_name(id), got, need], 21)
		nl.custom_minimum_size.x = 210
		row.add_child(nl)
		if left <= 0:
			row.add_child(UiKit.label("all there", 19, Color("3f8f2e")))
		else:
			var mine := Game.material_count(id)
			var amt: int = clampi(int(amounts.get(id, mini(mine, left))), 0, mini(mine, left))
			amounts[id] = amt
			var most := mini(mine, left)
			var q := QtyPicker.make(amt, 0, func(): return most, func(n):
				amounts[id] = n
				buttons["drop:" + id].disabled = n <= 0)
			row.add_child(q)
			var drop := UiKit.button("Drop", "green", 18)
			drop.disabled = amt <= 0
			drop.pressed.connect(func(): _drop(id))
			row.add_child(drop)
			row.add_child(UiKit.label("you have %d" % mine, 17, UiKit.MUTED, false))
			buttons["minus:" + id] = q.minus
			buttons["plus:" + id] = q.plus
			buttons["qty:" + id] = q.field
			buttons["drop:" + id] = drop
		add_child(row)


func _drop(id: String) -> void:
	var n := Game.upgrade_drop(owner_piece, cost, id, int(amounts.get(id, 0)))
	if n > 0:
		Sfx.play("plant", -4.0, 0.15)
	amounts.erase(id)
	_build()
	changed.emit()
