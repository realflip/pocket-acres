extends Node
## Global game state (autoload "Game"): clock, energy, coins, inventory, hotbar, item + crop data.

signal time_changed(day: int, minutes: int)
signal day_started(day: int)
signal inventory_changed
signal energy_changed(value: int, max_value: int)
signal coins_changed(value: int)
signal hotbar_changed(slot: int)
signal toast(text: String, icon: String)
signal sleep_requested(passed_out: bool)

const DAY_START := 6 * 60
const PASS_OUT := 26 * 60 # 2:00 AM next day
const SECONDS_PER_GAME_MINUTE := 0.7
const MAX_ENERGY := 100

const ITEMS := {
	"hoe": {"name": "Hoe", "energy": 2},
	"can": {"name": "Watering Can", "energy": 1},
	"sickle": {"name": "Sickle", "energy": 0},
	"seed_turnip": {"name": "Turnip Seeds", "plants": "turnip"},
	"seed_carrot": {"name": "Carrot Seeds", "plants": "carrot"},
	"turnip": {"name": "Turnip", "price": 35},
	"carrot": {"name": "Carrot", "price": 50},
}

## days = watered days needed to ripen. stages = growing models in order.
const CROPS := {
	"turnip": {
		"days": 3,
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_turnip.glb",
		"item": "turnip",
	},
	"carrot": {
		"days": 4,
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_carrot.glb",
		"item": "carrot",
	},
}

const HOTBAR := ["hoe", "can", "sickle", "seed_turnip", "seed_carrot", "turnip", "carrot"]
const TOOLS := ["hoe", "can", "sickle"]

var day := 1
var minutes := DAY_START
var energy := MAX_ENERGY
var coins := 500
var inventory := {"seed_turnip": 15, "seed_carrot": 10}
var selected_slot := 0
var clock_running := true
var _acc := 0.0


func _process(delta: float) -> void:
	if not clock_running:
		return
	_acc += delta
	while _acc >= SECONDS_PER_GAME_MINUTE:
		_acc -= SECONDS_PER_GAME_MINUTE
		minutes += 1
		if minutes % 10 == 0:
			time_changed.emit(day, minutes)
		if minutes >= PASS_OUT:
			clock_running = false
			sleep_requested.emit(true)
			return


# ---------- time ----------
func time_text() -> String:
	var m := minutes % (24 * 60)
	var h := m / 60
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m % 60, suffix]


## 0..1 progress through the hours, used for lighting.
func hour() -> float:
	return float(minutes) / 60.0


func start_next_day() -> void:
	day += 1
	minutes = DAY_START
	_acc = 0.0
	energy = MAX_ENERGY
	clock_running = true
	energy_changed.emit(energy, MAX_ENERGY)
	time_changed.emit(day, minutes)
	day_started.emit(day)


# ---------- energy / coins ----------
func use_energy(amount: int) -> bool:
	if amount <= 0:
		return true
	if energy < amount:
		toast.emit("Too tired... time for bed!", "bolt")
		return false
	energy -= amount
	energy_changed.emit(energy, MAX_ENERGY)
	return true


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


# ---------- inventory ----------
func count(id: String) -> int:
	return int(inventory.get(id, 0))


func add_item(id: String, n: int = 1) -> void:
	inventory[id] = count(id) + n
	inventory_changed.emit()


func remove_item(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	inventory[id] = count(id) - n
	inventory_changed.emit()
	return true


func item_name(id: String) -> String:
	return ITEMS.get(id, {}).get("name", id)


# ---------- hotbar ----------
func selected_item() -> String:
	return HOTBAR[selected_slot]


func select_slot(i: int) -> void:
	selected_slot = wrapi(i, 0, HOTBAR.size())
	hotbar_changed.emit(selected_slot)


func slot_count(i: int) -> int:
	var id: String = HOTBAR[i]
	return -1 if id in TOOLS else count(id)
