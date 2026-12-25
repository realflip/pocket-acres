extends Node
## Global game state (autoload "Game"): clock, energy, coins, inventory, truck cargo,
## hotbar, item/crop/market data, daily chores, save/load.

signal time_changed(day: int, minutes: int)
signal piles_changed # build-8i
signal day_started(day: int)
signal inventory_changed
signal cargo_changed
signal energy_changed(value: int, max_value: int)
signal coins_changed(value: int)
signal hotbar_changed(slot: int)
## build-8f: the selected seed slot was clicked again: show its seed picker.
signal seed_picker(slot: int)
signal chores_changed
signal toast(text: String, icon: String)
signal sleep_requested(passed_out: bool)
signal weather_changed(today: String)
## Anything the player did (till, plant, pet, open_truck, talk...). The tutorial listens to this.
signal action_done(kind: String, n: int)

const SAVE_VERSION := 1
const DAY_START := 6 * 60
const PASS_OUT := 26 * 60 # 2:00 AM next day
## After midnight, tools cost double energy until you sleep; run out and you pass out.
const LATE := 24 * 60
## Passing out (out of energy after midnight, or still up at 2 AM): you wake with this much.
const PASS_OUT_ENERGY := 0.75
## Rest at the house or on a bench: once a day, an hour, a quarter of your max energy back.
const REST_MINUTES := 60
const REST_SHARE := 0.25
const SECONDS_PER_GAME_MINUTE := 0.7
const MAX_ENERGY := 100

const MARKET_OPEN := 8 * 60
const MARKET_CLOSE := 17 * 60
const TRAVEL_MINUTES := 60
## The box van: the depot's next truck once your pickup has its trailer. Your pickup (and what
## you paid for its bed and trailer) is traded in at half price.
const VAN := {"name": "Box van", "cap": 90, "minutes": 45, "price": 7000,
	"desc": "90 cargo, and the trip takes 45 minutes"}
const TRADE_BACK := 50 # percent the depot pays back
## The vintage roadster: little room, but a quick trip and a lot of style. On sale from year 2.
const ROADSTER := {"name": "Vintage roadster", "cap": 20, "minutes": 30, "price": 8000,
	"desc": "Only 20 cargo, but the trip takes 30 minutes. Mostly, it's lovely"}
const VEHICLES := {"van": VAN, "roadster": ROADSTER}
## The tractor: hop on and drive; the attachment behind works a 3-tile strip (1.5 units) of
## field as you go. Each tile worked burns 1 fuel. On sale once you own 2 fields for sale.
const TRACTOR := {"name": "Tractor", "price": 6000, "tank": 100,
	"desc": "Hop on and drive; its attachment works a 3-tile strip behind you"}
const ATTACHMENTS := {
	"tiller": {"name": "Tiller", "price": 1200, "desc": "Tills the soil as you drive"},
	"seeder": {"name": "Seeder", "price": 1600, "desc": "Plants your chosen seeds on tilled soil"},
	"harvester": {"name": "Harvester", "price": 2500, "desc": "Harvests ripe crops into its hopper (holds 60)"},
	"spreader": {"name": "Fertilizer spreader", "price": 1800, "desc": "Feeds growing crops as you drive: each ripens a day sooner (once per crop). Uses bags of fertilizer, 10 tiles a bag"},
	"plow": {"name": "Plow", "price": 1400, "desc": "Digs up dead crops as you drive and leaves the soil ready to plant"},
}
const FUEL_PER_CAN := 25
const SPREAD_PER_BAG := 10 # tiles a bag of fertilizer does
const HOPPER_CAP := 60
const TRACTOR_PARCELS := 2

const SEASONS := ["spring", "summer", "autumn", "winter"]
const DAYS_PER_SEASON := 28 # the default season length
const SEASON_LENGTHS := [7, 14, 28]
## Chance of bad weather per season (rain; summer can storm, winter snows). Day 1 of a season is always clear.
const WEATHER_ODDS := {"spring": 0.25, "summer": 0.15, "autumn": 0.25, "winter": 0.35}
const WEATHER_NAMES := {"sunny": "Sunny", "cloudy": "Cloudy", "rain": "Rain", "storm": "Storm", "snow": "Snow"}

const ITEMS := {
	# build-8l: fishing, foraging, planting trees.
	"rod": {"name": "Fishing rod", "desc": "Pick it, then click the lane pond or your duck pond to cast. When the bobber dips, click to hook; then hold to keep the fish in the green bar."},
	"sapling": {"name": "Sapling", "buy": 60, "desc": "Plant it on open ground (pick it, click a spot). It grows into a tree in 6 days (not in winter); chop it for lumber."},
	"sunfish": {"name": "Sunfish", "sell": 30, "desc": "A little pond fish, out spring to autumn."},
	"perch": {"name": "Perch", "sell": 45, "desc": "Bites by day in the lane pond, even in winter."},
	"carp": {"name": "Carp", "sell": 40, "desc": "A slow, steady pond fish."},
	"bass": {"name": "Bass", "sell": 80, "desc": "Summer and autumn, mornings and evenings."},
	"trout": {"name": "Trout", "sell": 95, "desc": "Quick and darting: spring and autumn mornings."},
	"catfish": {"name": "Catfish", "sell": 110, "desc": "A heavy summer fish: evenings, nights and rainy days."},
	"pike": {"name": "Pike", "sell": 140, "desc": "A cold-water hunter: autumn and winter, fast and strong."},
	"golden_carp": {"name": "Golden carp", "sell": 400, "desc": "Rare! Only bites in the rain."},
	"morel": {"name": "Morel", "sell": 50, "desc": "A spring mushroom found at the edge of your land."},
	"dandelion": {"name": "Dandelion", "sell": 15, "desc": "Spring greens, found on your land."},
	"blackberry": {"name": "Blackberries", "sell": 30, "desc": "Wild summer berries."},
	"wildflower": {"name": "Wildflowers", "sell": 20, "desc": "A summer bunch."},
	"chanterelle": {"name": "Chanterelle", "sell": 60, "desc": "A golden autumn mushroom."},
	"hazelnut": {"name": "Hazelnuts", "sell": 35, "desc": "Autumn nuts."},
	"holly": {"name": "Holly", "sell": 30, "desc": "Winter greenery with red berries."},
	"pinecone": {"name": "Pinecone", "sell": 10, "desc": "A winter find."},
	"hoe": {"name": "Hoe", "energy": 2, "desc": "Breaks up soil so you can plant seeds in it."},
	"can": {"name": "Watering Can", "energy": 1, "desc": "Water crops every day. Watered crops grow overnight."},
	"sickle": {"name": "Sickle", "energy": 0, "desc": "Harvests ripe crops. (To dig up plants you don't want, use the shovel.)"},
	"axe": {"name": "Axe", "energy": 2, "desc": "Chops down trees for lumber (3 chops). Leaves a stump: dig it out with the shovel, or leave it and a new tree grows from it."},
	"pickaxe": {"name": "Pickaxe", "energy": 2, "desc": "Breaks rocks for stone (3 hits), and the old well (5 hits)."},
	"shovel": {"name": "Shovel", "energy": 1, "desc": "Digs out tree stumps (2 digs) for a little more lumber."},
	"scythe": {"name": "Scythe", "energy": 1, "desc": "Cuts tall grass and weeds in one swing. Each cut gives hay (to the silo if it has room) or a bundle of fibre."},
	"seed_turnip": {"name": "Turnip Seeds", "plants": "turnip", "buy": 15},
	"seed_carrot": {"name": "Carrot Seeds", "plants": "carrot", "buy": 25},
	"seed_wheat": {"name": "Wheat Seeds", "plants": "wheat", "buy": 20},
	"seed_pumpkin": {"name": "Pumpkin Seeds", "plants": "pumpkin", "buy": 50},
	"seed_potato": {"name": "Potato Seeds", "plants": "potato", "buy": 30},
	"seed_corn": {"name": "Corn Seeds", "plants": "corn", "buy": 60},
	"seed_tomato": {"name": "Tomato Seeds", "plants": "tomato", "buy": 40},
	"seed_melon": {"name": "Melon Seeds", "plants": "melon", "buy": 80},
	# build-8a: more big-field crops.
	"seed_rice": {"name": "Rice Seeds", "plants": "rice", "buy": 30},
	"seed_barley": {"name": "Barley Seeds", "plants": "barley", "buy": 15},
	"seed_oats": {"name": "Oat Seeds", "plants": "oats", "buy": 12},
	"seed_soy": {"name": "Soybean Seeds", "plants": "soy", "buy": 35},
	"seed_sunflower": {"name": "Sunflower Seeds", "plants": "sunflower", "buy": 45},
	"seed_canola": {"name": "Canola Seeds", "plants": "canola", "buy": 35},
	"turnip": {"name": "Turnip", "sell": 35},
	"carrot": {"name": "Carrot", "sell": 50},
	"wheat": {"name": "Wheat", "sell": 30},
	"pumpkin": {"name": "Pumpkin", "sell": 120, "desc": "Big and heavy: you'll need the wheelbarrow to harvest and carry it."},
	"potato": {"name": "Potato", "sell": 70},
	"corn": {"name": "Corn", "sell": 45},
	"tomato": {"name": "Tomato", "sell": 35},
	"melon": {"name": "Melon", "sell": 250, "desc": "A summer treat. Heavy: harvest and carry it with the wheelbarrow."},
	"rice": {"name": "Rice", "sell": 55, "desc": "A big-field crop for summer and autumn."},
	"barley": {"name": "Barley", "sell": 30, "desc": "A quick big-field grain for spring and summer. Animals eat it too (the hay feeder)."},
	"oats": {"name": "Oats", "sell": 24, "desc": "The quickest big-field grain: spring and autumn. Animals love it (the hay feeder)."},
	"soybeans": {"name": "Soybeans", "sell": 35, "desc": "A big-field crop that grows back after picking (summer, autumn)."},
	"sunflower": {"name": "Sunflower", "sell": 80, "desc": "Tall summer flowers for a big field. Worth the wait."},
	"canola": {"name": "Canola", "sell": 60, "desc": "Bright yellow spring flowers for a big field, sold for their oil seed."},
	"egg": {"name": "Egg", "sell": 15, "desc": "Fresh from your hens. Fed chickens lay one each morning."},
	"milk": {"name": "Milk", "sell": 45, "desc": "From a happy, well-fed cow. Click a cow to milk it."},
	"jar_turnip": {"name": "Turnip Pickles", "sell": 90, "desc": "From the preserves jar: worth about twice the fresh turnip."},
	"jar_carrot": {"name": "Carrot Pickles", "sell": 120, "desc": "From the preserves jar: worth about twice the fresh carrot."},
	"jar_potato": {"name": "Potato Relish", "sell": 160, "desc": "From the preserves jar: worth about twice the fresh potato."},
	"jar_corn": {"name": "Corn Relish", "sell": 110, "desc": "From the preserves jar: worth about twice the fresh corn."},
	"jar_tomato": {"name": "Tomato Sauce", "sell": 90, "desc": "From the preserves jar: worth about twice the fresh tomato."},
	"jar_melon": {"name": "Melon Jam", "sell": 520, "desc": "From the preserves jar: worth about twice the fresh melon."},
	"jar_pumpkin": {"name": "Pumpkin Butter", "sell": 260, "desc": "From the preserves jar: worth about twice the fresh pumpkin."},
	"wool": {"name": "Wool", "sell": 220, "desc": "Soft fleece from your sheep, ready every 3 days when they're fed."},
	"duck_egg": {"name": "Duck Egg", "sell": 45, "desc": "Big and rich. Fed ducks lay one each morning: click a duck to collect it."},
	"flour": {"name": "Flour", "sell": 80, "desc": "Milled from wheat. Bakers pay well for it."},
	"fibre": {"name": "Fibre", "sell": 15, "desc": "Tough grass fibre from cutting tall grass with the scythe. The market buys it for weaving."},
	"cheese": {"name": "Cheese", "sell": 130, "desc": "Pressed from milk. Worth far more than the milk."},
	# build-9d: the production chains.
	"butter": {"name": "Butter", "sell": 110, "desc": "Churned from milk. Sell it, or bake with it."},
	"oil": {"name": "Cooking Oil", "sell": 180, "desc": "Pressed from sunflowers or canola. For the kitchen, or to sell."},
	"honey": {"name": "Honey", "sell": 120, "desc": "From your beehives: they need flowers close by. No honey in winter."},
	"apple": {"name": "Apple", "sell": 30, "desc": "From your apple trees, late summer and autumn. Click a tree to pick them."},
	"cider": {"name": "Apple Cider", "sell": 150, "desc": "Two apples to a bottle, from the cider press."},
	"cloth": {"name": "Cloth", "sell": 400, "desc": "Woven from wool. It sells well, and the biggest barn needs some."},
	"bread": {"name": "Bread", "sell": 160, "desc": "A loaf from the bakery oven."},
	"apple_pie": {"name": "Apple Pie", "sell": 300, "desc": "From the bakery oven: flour, an egg and three apples."},
	"pastries": {"name": "Pastries", "sell": 260, "desc": "From the bakery oven: flour and butter."},
	"cake": {"name": "Layer Cake", "sell": 420, "desc": "From the bakery oven: flour, eggs, milk and butter."},
	"honey_cake": {"name": "Honey Cake", "sell": 380, "desc": "From the bakery oven: flour, an egg and honey."},
	"planks": {"name": "Planks", "desc": "Sawn from lumber. The biggest coop, barn and stable are built with them."},
	"smoked_sunfish": {"name": "Smoked Sunfish", "sell": 55, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_carp": {"name": "Smoked Carp", "sell": 70, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_perch": {"name": "Smoked Perch", "sell": 80, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_bass": {"name": "Smoked Bass", "sell": 145, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_trout": {"name": "Smoked Trout", "sell": 170, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_catfish": {"name": "Smoked Catfish", "sell": 200, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_pike": {"name": "Smoked Pike", "sell": 250, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"smoked_golden_carp": {"name": "Smoked Golden carp", "sell": 720, "desc": "From the smokehouse: worth nearly twice the fresh fish."},
	"fertilizer": {"name": "Fertilizer", "buy": 40, "desc": "For the tractor's spreader: a bag does 10 tiles, and each crop there ripens a day sooner."},
	"pizza": {"name": "Pizza", "desc": "A home-cooked meal: +110 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"fried_potatoes": {"name": "Fried Potatoes", "desc": "A home-cooked meal: +90 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"fish_dinner": {"name": "Fish Dinner", "desc": "A home-cooked meal: +130 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"soup": {"name": "Veggie Soup", "desc": "A home-cooked meal: +40 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"omelette": {"name": "Omelette", "desc": "A home-cooked meal: +35 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"pancakes": {"name": "Pancakes", "desc": "A home-cooked meal: +60 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"cheese_toast": {"name": "Cheese Toast", "desc": "A home-cooked meal: +80 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"pumpkin_pie": {"name": "Pumpkin Pie", "desc": "A home-cooked meal: +100 energy. Pick it on the hotbar and press E (or Use) to eat it."},
	"sprinkler": {"name": "Sprinkler", "buy": 350, "desc": "For gardens and the greenhouse. Pick it on the hotbar and click a tile to place it (it takes that tile). Every morning it waters the 4 tiles around it. The sickle picks it back up."},
	"sprinkler_q": {"name": "Quality Sprinkler", "buy": 1000, "desc": "Like the sprinkler (gardens and the greenhouse), but it waters all 8 tiles around it every morning."},
	"fuel": {"name": "Fuel Can", "buy": 30, "desc": "25 fuel for the tractor. Click the parked tractor to fill it up."},
	"glass": {"name": "Glass", "buy": 40, "desc": "Panes for the greenhouse. Sold at the hardware store."},
	"lumber": {"name": "Lumber", "buy": 10, "desc": "Building material. Chop trees with the axe for it, or buy it at the hardware store."},
	"stone": {"name": "Stone", "buy": 15, "desc": "Building material. Break rocks with the pickaxe for it, or buy it at the hardware store."},
	"hay": {"name": "Hay", "buy": 5, "desc": "Animal feed for the hay feeder: one per animal per day. Heavy, so it needs the wheelbarrow. Oats, barley and wheat work too."},
}

## days = watered days to ripen. regrow = days to ripen again after harvest (0 = replant).
## recolor = material name -> colour for the Kenney models.
const CROPS := {
	"turnip": {
		"days": 3, "regrow": 0, "item": "turnip", "seasons": ["spring", "autumn"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_turnip.glb",
	},
	"carrot": {
		"days": 4, "regrow": 0, "item": "carrot", "seasons": ["spring"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_carrot.glb",
	},
	"wheat": {
		"days": 4, "regrow": 2, "item": "wheat", "seasons": ["summer", "autumn"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"],
		"ripe": "res://assets/crops/crops_wheatStageB.glb",
		"recolor": {"woodInner": Color("f7d06a"), "_defaultMat": Color("e9b44c")},
	},
	"pumpkin": {
		"days": 6, "regrow": 0, "item": "pumpkin", "seasons": ["autumn"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_pumpkin.glb",
	},
	"potato": {
		"days": 5, "regrow": 0, "item": "potato", "seasons": ["spring"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crops_leafsStageB.glb",
		"fruit": {"color": Color("c99a5b"), "n": 4, "y": 0.04, "r": 0.06, "spread": 0.13},
	},
	"corn": {
		"days": 7, "regrow": 3, "item": "corn", "seasons": ["summer", "autumn"],
		"stages": ["res://assets/crops/crops_cornStageA.glb", "res://assets/crops/crops_cornStageB.glb", "res://assets/crops/crops_cornStageC.glb"],
		"ripe": "res://assets/crops/crops_cornStageD.glb",
	},
	"tomato": {
		"days": 6, "regrow": 3, "item": "tomato", "seasons": ["summer"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crops_leafsStageB.glb",
		"fruit": {"color": Color("e8483a"), "n": 5, "y": 0.2, "r": 0.045, "spread": 0.12},
	},
	"melon": {
		"days": 8, "regrow": 0, "item": "melon", "seasons": ["summer"],
		"stages": ["res://assets/crops/crops_leafsStageA.glb", "res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crop_melon.glb",
	},
	# build-8a: big-field crops drawn in code (CropFields.tile_patch); the Kenney paths are only
	# a fallback.
	"rice": {"days": 6, "regrow": 0, "item": "rice", "seasons": ["summer", "autumn"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	"barley": {"days": 4, "regrow": 0, "item": "barley", "seasons": ["spring", "summer"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	"oats": {"days": 3, "regrow": 0, "item": "oats", "seasons": ["spring", "autumn"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	"soy": {"days": 5, "regrow": 2, "item": "soybeans", "seasons": ["summer", "autumn"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	"sunflower": {"days": 6, "regrow": 0, "item": "sunflower", "seasons": ["summer"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	"canola": {"days": 5, "regrow": 0, "item": "canola", "seasons": ["spring"],
		"stages": ["res://assets/crops/crops_wheatStageA.glb"], "ripe": "res://assets/crops/crops_wheatStageB.glb",},
	## Out-of-season crops wither when the season changes. Clear them with the sickle or hoe.
	"withered": {
		"days": 999999, "regrow": 0, "item": "", "seasons": [],
		"stages": ["res://assets/crops/crops_leafsStageB.glb"],
		"ripe": "res://assets/crops/crops_leafsStageB.glb",
		"tint": Color("8a6a44"),
	},
}

const TOOLS := ["hoe", "can", "sickle"]
## Land-clearing tools: on the hotbar after the seeds, on a blank-canvas farm.
const CLEAR_TOOLS := ["axe", "pickaxe", "shovel", "scythe"]
## What it takes to clear each thing: tool, hits, and what you get when it's done.
const CLEARING := {
	"tree": {"tool": "axe", "hits": 3, "gives": {"lumber": 4}, "verb": "Chop", "name": "tree"},
	"stump": {"tool": "shovel", "hits": 2, "gives": {"lumber": 1}, "verb": "Dig up", "name": "stump"},
	"rock": {"tool": "pickaxe", "hits": 3, "gives": {"stone": 3}, "verb": "Break", "name": "rock"},
	"well": {"tool": "pickaxe", "hits": 5, "gives": {"stone": 4}, "verb": "Break up", "name": "old well"},
	"weed": {"tool": "scythe", "hits": 1, "gives": {}, "verb": "Cut", "name": "weeds"},
	# build-8l: a tree you planted, still growing (dig it up to get the sapling back), and wild finds
	# (picked by hand: no tool).
	"young_tree": {"tool": "shovel", "hits": 1, "gives": {"sapling": 1}, "verb": "Dig up", "name": "young tree"},
	"forage": {"tool": "", "hits": 1, "gives": {}, "verb": "Pick", "name": "wild find"},
}
const WEEDS_MAX := 20
## build-8l: fish. where = lane (the pond by the dock) and/or pond (your duck ponds); hours =
## [from, to) on the 24 h clock (to < from wraps past midnight); weather "" = any, "wet" = rain or
## storm only. speed/dart = how it moves in the catch meter (0..1); weight = how often it bites.
const FISH := {
	"sunfish": {"size": "small", "seasons": ["spring", "summer", "autumn"], "where": ["lane", "pond"], "hours": [6, 21], "weather": "", "speed": 0.3, "dart": 0.15, "weight": 10},
	"carp": {"size": "medium", "seasons": ["spring", "summer", "autumn", "winter"], "where": ["pond", "lane"], "hours": [6, 24], "weather": "", "speed": 0.35, "dart": 0.1, "weight": 7},
	"perch": {"size": "small", "seasons": ["spring", "autumn", "winter"], "where": ["lane"], "hours": [7, 19], "weather": "", "speed": 0.45, "dart": 0.25, "weight": 8},
	"bass": {"size": "medium", "seasons": ["summer", "autumn"], "where": ["lane"], "hours": [6, 11], "weather": "", "speed": 0.6, "dart": 0.35, "weight": 5, "hours2": [17, 22]},
	"trout": {"size": "big", "seasons": ["spring", "autumn"], "where": ["lane"], "hours": [6, 12], "weather": "", "speed": 0.75, "dart": 0.6, "weight": 4},
	"catfish": {"size": "medium", "seasons": ["summer"], "where": ["lane", "pond"], "hours": [18, 3], "weather": "", "speed": 0.5, "dart": 0.2, "weight": 5, "wet_any_time": true},
	"pike": {"size": "big", "seasons": ["autumn", "winter"], "where": ["lane"], "hours": [8, 18], "weather": "", "speed": 0.85, "dart": 0.5, "weight": 3},
	"golden_carp": {"size": "big", "seasons": ["spring", "summer", "autumn", "winter"], "where": ["lane", "pond"], "hours": [6, 22], "weather": "wet", "speed": 0.9, "dart": 0.7, "weight": 1},
}
## build-8s (Marlon): small fish are easy to land, medium a bit harder, big ones as hard as before.
static func fish_size(id: String) -> String:
	return str(FISH.get(id, {}).get("size", "big"))


const ROD_PRICE := 250
const CAST_ENERGY := 2
## Foraging: wild finds by season (a few appear each morning around your land; gone the next day).
const FORAGE := {"spring": ["morel", "dandelion"], "summer": ["blackberry", "wildflower"], "autumn": ["chanterelle", "hazelnut"], "winter": ["holly", "pinecone"]}
const FORAGE_ITEMS := ["morel", "dandelion", "blackberry", "wildflower", "chanterelle", "hazelnut", "holly", "pinecone"]
const FORAGE_MAX := 4
## Planted trees: a sapling grows into a full tree in this many days (it waits out winter).
const TREE_GROW_DAYS := 6
## Tool upgrades from the hardware store, in order. Copper also works the next 2 tiles in a line
## ahead of you; iron works the whole 3 x 3 square around the tile. Extra tiles cost no energy,
## and an iron hoe swing costs 1 energy instead of 2.
const TOOL_UPGRADES := {
	"hoe": [{"name": "Copper hoe", "price": 450, "desc": "Works 3 tiles in a row"},
		{"name": "Iron hoe", "price": 1600, "desc": "Works a 3 × 3 square, 1 energy a swing"}],
	"can": [{"name": "Copper watering can", "price": 400, "desc": "Waters 3 tiles in a row"},
		{"name": "Iron watering can", "price": 1500, "desc": "Waters a 3 × 3 square"}],
	# build-8n (Marlon): the sickle too.
	"sickle": [{"name": "Copper sickle", "price": 400, "desc": "Harvests 3 tiles in a row"},
		{"name": "Iron sickle", "price": 1400, "desc": "Harvests a 3 × 3 square"}],
}
const TOOL_METALS := ["", "copper", "iron"]
const COPPER_REACH := 2
## Machine depot: truck upgrades, in order.
const TRUCK_UPGRADES := [
	{"name": "Bigger truck bed", "cap": 45, "price": 1200, "icon": "truck", "desc": "Taller plank sides: 45 cargo"},
	{"name": "Trailer", "cap": 60, "price": 2500, "icon": "trailer", "desc": "Hitch a trailer behind: 60 cargo"},
]
## Seed packets in display order. The hotbar and the market show the ones for the current season.
const SEEDS := ["seed_turnip", "seed_carrot", "seed_potato", "seed_tomato", "seed_corn", "seed_melon", "seed_wheat", "seed_pumpkin",
	"seed_rice", "seed_barley", "seed_oats", "seed_soy", "seed_sunflower", "seed_canola"]
## build-8a: these big-field seeds only take a hotbar slot once you have some (the hotbar was
## getting long); the market always sells them in season.
const EXTRA_FIELD_SEEDS := ["seed_rice", "seed_barley", "seed_oats", "seed_soy", "seed_sunflower", "seed_canola"]
const FIELD_ITEMS := ["rice", "barley", "oats", "soybeans", "sunflower", "canola"]
const PRODUCE := ["turnip", "carrot", "potato", "tomato", "corn", "melon", "wheat", "pumpkin", "rice", "barley", "oats", "soybeans", "sunflower", "canola", "egg", "milk",
	"jar_turnip", "jar_carrot", "jar_potato", "jar_corn", "jar_tomato", "jar_melon", "jar_pumpkin", "flour", "cheese", "wool", "duck_egg", "fibre",
	"butter", "oil", "honey", "apple", "cider", "cloth", "bread", "apple_pie", "pastries", "cake", "honey_cake", "smoked_sunfish", "smoked_carp", "smoked_perch", "smoked_bass", "smoked_trout", "smoked_catfish", "smoked_pike", "smoked_golden_carp",
	# build-8n: fish and wild finds show in the basket, load into the truck and sell at the market.
	"sunfish", "carp", "perch", "bass", "trout", "catfish", "pike", "golden_carp",
	"morel", "dandelion", "blackberry", "wildflower", "chanterelle", "hazelnut", "holly", "pinecone"]
const FEED := ["hay", "oats", "barley", "wheat"] # what the hay feeder accepts, in order of preference (build-8l: oats and barley)
const HEAVY := ["pumpkin", "melon", "hay"] # by hand: one at a time (and walking tires you faster)
const HAND_HEAVY := 1 # heavy things you can carry by hand at once
const HEAVY_WALK := 5.0 # by hand, every this many units walked with a heavy thing costs 1 energy
## Building materials are bulky: by hand you carry this many of each; the wheelbarrow takes
## a load (its capacity). Keep the rest in the storage shed: building uses it from there.
const BULKY := {"lumber": 5, "stone": 5, "planks": 5}
const MATERIALS := ["lumber", "stone", "glass", "planks", "fuel", "fertilizer"] # don't count toward what you carry
const PLACEABLES := ["sprinkler", "sprinkler_q"] # hotbar items you put on the field (don't count either)
const SILO_CAP := 100
const LAND_SIZE := 24 # blank-canvas diorama is LAND_SIZE x LAND_SIZE build tiles of 1 unit
## You start owning the middle; the ring around it is farmland for sale (wheat & rice).
const START_OWNED := Rect2i(7, 7, 10, 10)
## Where the country lane meets your land. Your road must reach this tile.
const GATE := Vector2i(12, 16)
const LANE_X := 12
## Animal pens: fenced zones you draw, each with a gate, trough and feeder, and room for one
## animal building: a coop (hens and ducks), a barn (cows and sheep) or a stable (horses).
const PEN_PRICE := 300
const PENS_MAX := 6
## Two kinds of field (build 7j). A garden is small, worked by hand, and grows vegetables.
## A big field is at least the size of a land parcel and grows bulk crops (wheat, corn); the
## tractor works big fields only. By hand a big field is slow and tiring (see BIG_HAND_*).
## build-8z (Marlon): a garden is at most 6 x 6 crop tiles (3 x 3 build tiles), so four quality
## sprinklers cover it. Bigger gardens from older saves stay as they are. (The autotest raises it.)
var garden_side := 3 # build tiles a side
## build-8z: a stump you leave in the ground sprouts a young tree after this many days (not in winter).
const STUMP_SPROUT_DAYS := 4
const GARDENS_MAX := 6
const BIG_FIELD_MIN := 28 # the smallest land parcel (4 x 7)
const BIG_FIELD_MAX := 49 # the biggest land parcel (7 x 7)
const BIG_FIELD_SIDE := 4 # each side at least this long
const BIG_FIELDS_MAX := 12
const GARDEN_CROPS := ["turnip", "carrot", "potato", "tomato", "pumpkin", "melon"]
const FIELD_CROPS := ["wheat", "corn", "rice", "barley", "oats", "soy", "sunflower", "canola"]
const BIG_HAND_ENERGY := 2 # hand work in a big field costs this many times the energy...
const BIG_HAND_PICK := 1 # ...and planting or harvesting a tile by hand there costs 1 energy
const BIG_HAND_PAUSE := 0.9 # seconds between tiles when the farmer works one by hand (0.3 elsewhere)
## Buying a parcel with its crop standing (summer and autumn): it becomes a big field with the
## crop on it. The crop costs this share of what it would sell for, on top of the land price.
const CROP_BUY_SHARE := 0.6
## Room each animal needs in its pen (build tiles): a pen of w × h tiles holds w * h worth.
const SPACE := {"chicken": 1, "duck": 1, "sheep": 2, "cow": 3, "horse": 4}
const HOMES := ["coop", "barn", "stable"]
const PEN_MIN := 3 # build tiles per side
const PEN_MAX := 42 # build tiles in all
## Buildings you can place (square footprints, in build tiles). You place a blueprint, bring
## the materials, then build it yourself in sessions (1 hour + 10 energy each). The animals
## move in when it's finished.
const PIECES := {
	"coop": {"name": "Chicken coop", "size": 2, "cost": {"lumber": 20, "stone": 5}, "sessions": 2,
		"animals": {"chicken": 2}, "rule": "Goes inside a pen of its own. Comes with 2 hens or 2 ducks: you choose."},
	"barn": {"name": "Barn", "size": 3, "cost": {"lumber": 60, "stone": 25}, "sessions": 4,
		"animals": {"cow": 1}, "rule": "Goes against a pen of its own, door opening into it. Comes with a cow or a sheep: you choose."},
	"shed": {"name": "Storage shed", "size": 2, "cost": {"lumber": 30, "stone": 10}, "sessions": 3,
		"animals": {}, "rule": "Anywhere on your land. Store crops, eggs, milk and hay."},
	"stable": {"name": "Stable", "size": 2, "cost": {"lumber": 50, "stone": 10}, "sessions": 3,
		"animals": {}, "rule": "Against a pen of its own, door opening into it. Room for 2 horses (from the animal ranch); click one to ride it."},
	"well": {"name": "Well", "size": 1, "cost": {"stone": 20}, "sessions": 1, "animals": {},
		"rule": "Anywhere on your land: fill your watering can at it. Build one near your fields."},
	"greenhouse": {"name": "Greenhouse", "size": 4, "cost": {"lumber": 60, "stone": 40, "glass": 20}, "sessions": 6,
		"animals": {}, "rule": "Anywhere on your land. Any crop grows inside in any season, winter too. Unlocks in autumn of your first year."},
	"silo": {"name": "Silo", "size": 2, "cost": {"lumber": 30, "stone": 40}, "sessions": 3,
		"animals": {}, "rule": "Anywhere on your land. Holds 100 hay and tops up the feeder every night."},
	# Machines: bought with coins when you place them (no building sessions).
	"preserves": {"name": "Preserves jar", "size": 1, "cost": {}, "price": 1200, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Put in up to 5 of a crop; jars of pickles, relish, sauce or jam are ready the next morning."},
	"mill": {"name": "Mill", "size": 2, "cost": {}, "price": 2500, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Put in up to 10 wheat; flour is ready the next morning."},
	"press": {"name": "Cheese press", "size": 1, "cost": {}, "price": 1800, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land, once you have a barn. Put in up to 5 milk; cheese is ready the next morning."},
	# build-9d: the production chains (prices from the chain map on the whiteboard).
	"churn": {"name": "Butter churn", "size": 1, "cost": {}, "price": 1200, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 5 milk; butter is ready the next morning."},
	"oilpress": {"name": "Oil press", "size": 1, "cost": {}, "price": 2500, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 6 sunflowers or canola; oil is ready the next morning."},
	"hive": {"name": "Beehive", "size": 1, "cost": {}, "price": 800, "sessions": 0, "animals": {},
		"rule": "Near flowers: every 4 tiles of flower beds, sunflowers or canola within 4 tiles of it make a jar of honey a day (up to 3). Bees rest in winter."},
	"ciderpress": {"name": "Cider press", "size": 1, "cost": {}, "price": 1800, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 10 apples; two make a bottle of cider, ready the next morning."},
	"smokehouse": {"name": "Smokehouse", "size": 2, "cost": {}, "price": 1500, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 6 fish; smoked fish is ready the next morning."},
	"oven": {"name": "Bakery oven", "size": 2, "cost": {}, "price": 3000, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Bakes bread, pies, pastries and cakes from flour and more, up to 4 overnight."},
	"sawmill": {"name": "Sawmill", "size": 2, "cost": {}, "price": 2000, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 40 lumber; two make a plank, ready the next morning. The biggest buildings need planks."},
	"loom": {"name": "Loom", "size": 1, "cost": {}, "price": 2200, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Up to 4 wool; cloth is ready the next morning."},
	# build-9c (Marlon): storage for what comes off the big fields, and water for them.
	"granary": {"name": "Granary", "size": 3, "cost": {"lumber": 80, "stone": 50}, "sessions": 5, "animals": {},
		"rule": "Anywhere on your land. Stores big-field crops: drive the tractor up to it to empty the hopper. The mill takes wheat from it."},
	"tower": {"name": "Water tower", "size": 2, "cost": {"lumber": 60, "stone": 60}, "sessions": 4, "animals": {},
		"rule": "Anywhere on your land. Lay pipes from it to your big fields (Field → Pipe): it waters them every morning."},
	# Decor you place like a machine (2 × 2, bought with coins): build-8d.
	"pond": {"name": "Duck pond", "size": 2, "cost": {}, "price": 900, "sessions": 0, "animals": {},
		"rule": "Anywhere on your land. Reeds, lily pads and two wild ducks paddling about (it freezes over in winter)."},
}
## The farmhouse kitchen: cook meals from your crops and goods; eat them for energy.
const KITCHEN := {"name": "Kitchen", "price": 3000, "desc": "Cook meals in your farmhouse: eat them for energy"}
const COOK_MINUTES := 30
const MEALS := {
	"soup": {"needs": {"carrot": 2, "potato": 1}, "energy": 40},
	"omelette": {"needs": {"egg": 2, "tomato": 1}, "energy": 35},
	"pancakes": {"needs": {"flour": 1, "egg": 1, "milk": 1}, "energy": 60},
	"cheese_toast": {"needs": {"flour": 1, "cheese": 1}, "energy": 80},
	"pumpkin_pie": {"needs": {"pumpkin": 1, "flour": 1, "egg": 1}, "energy": 100},
	"fried_potatoes": {"needs": {"oil": 1, "potato": 2}, "energy": 90},
	"pizza": {"needs": {"flour": 1, "cheese": 1, "tomato": 2}, "energy": 110},
	"fish_dinner": {"needs": {"smoked": 1, "potato": 1, "butter": 1}, "energy": 130}, # ("smoked" = any smoked fish)
}
## Decorations: painted onto single tiles in Build mode for coins; Erase gives half back.
const DECOR := {
	"flowers": {"name": "Flower bed", "price": 40, "solid": false},
	"hedge": {"name": "Hedge", "price": 30, "solid": true},
	"bench": {"name": "Bench", "price": 150, "solid": true},
	"lamp": {"name": "Lamp post", "price": 200, "solid": true},
	"scarecrow": {"name": "Scarecrow", "price": 120, "solid": true},
	"birdbath": {"name": "Birdbath", "price": 180, "solid": true},
	"sapling": {"name": "Cherry tree", "price": 100, "solid": true},
	"apple": {"name": "Apple tree", "price": 160, "solid": true},
	"windpump": {"name": "Windpump", "price": 600, "solid": true},
	"watertower": {"name": "Toy water tower", "price": 800, "solid": true},
	# build-8k+: a home for your dog or cat (one per farm); it naps there at night and in the rain.
	"pethouse": {"name": "Pet house", "price": 350, "solid": true, "max": 1},
}
## Paint for the house and buildings (Decor → Paint, 50 coins a coat). 0 = the original colour.
const PAINTS := [["Original", ""], ["Barn red", "b8473a"], ["Sky blue", "6f9fc8"], ["Sage green", "8fb48a"],
	["Butter yellow", "f0d37a"], ["Chalk white", "f4efe6"], ["Lilac", "b9a3d6"], ["Walnut", "7a5236"]]
const PAINT_PRICE := 50
## Vehicle colours: picked when you buy one; the machine depot repaints yours.
const VEHICLE_PAINTS := [["Original", ""], ["Cherry red", "c4483e"], ["Sky blue", "6f9fc8"], ["Sage green", "8fb48a"],
	["Butter yellow", "f0d37a"], ["Chalk white", "f4efe6"], ["Lilac", "b9a3d6"], ["Charcoal", "4a4a52"]]
const VEHICLE_REPAINT := 100
## Which colour on each model is its walls (what paint replaces).
const WALL_HEX := {"barn": "b8473a", "coop": "f0e2c4", "shed": "b27a48", "stable": "9a5a3a",
	"cottage": "f1e2c2", "farmhouse": "f4efe6"}
## What each machine takes, makes, and how many at a time.
const MACHINES := {
	"preserves": {"in": ["turnip", "carrot", "potato", "corn", "tomato", "melon", "pumpkin"], "batch": 5},
	"mill": {"in": ["wheat"], "batch": 10},
	"press": {"in": ["milk"], "batch": 5},
	# build-9d: "recipes": what goes into one, and what comes out; "batch" = how many overnight.
	"churn": {"in": [], "batch": 5, "recipes": [{"needs": {"milk": 1}, "out": "butter"}]},
	"oilpress": {"in": [], "batch": 6, "recipes": [{"needs": {"sunflower": 1}, "out": "oil"}, {"needs": {"canola": 1}, "out": "oil"}]},
	"hive": {"in": [], "batch": 0, "recipes": []},
	"ciderpress": {"in": [], "batch": 5, "recipes": [{"needs": {"apple": 2}, "out": "cider"}]},
	"smokehouse": {"in": [], "batch": 6, "recipes": [{"needs": {"sunfish": 1}, "out": "smoked_sunfish"}, {"needs": {"carp": 1}, "out": "smoked_carp"}, {"needs": {"perch": 1}, "out": "smoked_perch"}, {"needs": {"bass": 1}, "out": "smoked_bass"}, {"needs": {"trout": 1}, "out": "smoked_trout"}, {"needs": {"catfish": 1}, "out": "smoked_catfish"}, {"needs": {"pike": 1}, "out": "smoked_pike"}, {"needs": {"golden_carp": 1}, "out": "smoked_golden_carp"}]},
	"oven": {"in": [], "batch": 4, "recipes": [{"needs": {"flour": 1}, "out": "bread"}, {"needs": {"flour": 1, "butter": 1}, "out": "pastries"},
		{"needs": {"flour": 1, "egg": 1, "apple": 3}, "out": "apple_pie"}, {"needs": {"flour": 1, "egg": 1, "honey": 1}, "out": "honey_cake"},
		{"needs": {"flour": 2, "egg": 2, "milk": 1, "butter": 1}, "out": "cake"}]},
	"sawmill": {"in": [], "batch": 20, "recipes": [{"needs": {"lumber": 2}, "out": "planks"}]},
	"loom": {"in": [], "batch": 4, "recipes": [{"needs": {"wool": 1}, "out": "cloth"}]},
}
const HIVE_REACH := 4 # tiles
const HIVE_FLOWERS := 4 # flower tiles for a jar a day
const HIVE_MAX := 3 # jars a day
const HIVE_HOLD := 9 # it stops when this many are waiting
## Apple trees (Build mode, Decor) bear this many a day in late summer and autumn, up to APPLE_HOLD.
const APPLE_DAY := 2
const APPLE_HOLD := 6
## Seasonal upkeep: what a repair takes. Until it's done the building works at half strength
## (hens lay and cows give milk every other day; the shed holds half). Never falls down.
const REPAIR := {"coop": {"lumber": 5}, "barn": {"lumber": 10, "stone": 2}, "shed": {"lumber": 5}, "silo": {"stone": 4}, "stable": {"lumber": 5}}
const REPAIR_ENERGY := 5
const REPAIR_MINUTES := 30
## build-9c: the granary holds this much at each level; the water tower waters this many big fields.
const GRANARY_CAPS := [300, 600, 1200]
const TOWER_FIELDS := [2, 4, 8]
const PIECE_UPGRADES := {
	"granary": [{"lumber": 80, "stone": 40}, {"lumber": 140, "stone": 80}],
	"tower": [{"lumber": 40, "stone": 60}, {"lumber": 80, "stone": 120}],
}
const GRANARY_ITEMS := ["wheat", "corn", "rice", "barley", "oats", "soybeans", "sunflower", "canola"]
const PIPE_PRICE := 25 # a tile of underground pipe
## Storage shed: what it holds at each level, and what the next level takes.
const SHED_CAPS := [50, 100, 200]
const SHED_UPGRADES := [{"lumber": 40, "stone": 15}, {"lumber": 80, "stone": 30}]
const SHED_ITEMS := ["lumber", "stone", "glass", "turnip", "carrot", "potato", "tomato", "corn", "melon", "wheat", "pumpkin", "rice", "barley", "oats", "soybeans", "sunflower", "canola", "egg", "milk", "hay",
	"jar_turnip", "jar_carrot", "jar_potato", "jar_corn", "jar_tomato", "jar_melon", "jar_pumpkin", "flour", "cheese", "wool", "duck_egg",
	"planks", "butter", "oil", "honey", "apple", "cider", "cloth", "bread", "apple_pie", "pastries", "cake", "honey_cake", "smoked_sunfish", "smoked_carp", "smoked_perch", "smoked_bass", "smoked_trout", "smoked_catfish", "smoked_pike", "smoked_golden_carp"]
const BUILD_ENERGY := 10
const BUILD_MINUTES := 60
const HEN_NAMES := ["Pip", "Clucky", "Maple", "Nugget", "Dot", "Hazel", "Peaches", "Sunny", "Ginger", "Biscuit", "Pebble", "Honey"]
const COW_NAMES := ["Daisy", "Bella", "Clover", "Moo", "Buttercup", "Mabel", "Rosie", "Willow"]
## Animal ranch: what a new animal costs, and how many each building holds per level.
const RANCH := {"chicken": {"name": "Hen", "price": 400, "home": "coop"}, "cow": {"name": "Cow", "price": 1500, "home": "barn"},
	"duck": {"name": "Duck", "price": 600, "home": "coop"}, "sheep": {"name": "Sheep", "price": 2000, "home": "barn"},
	"horse": {"name": "Horse", "price": 3000, "home": "stable"}}
const HORSE_NAMES := ["Star", "Maple", "Biscuit", "Clover"]
const HORSE_SPEED := 1.9 # times walking speed
## The animal each building comes with (others you add from the ranch live alongside).
const HOME_BASE := {"coop": "chicken", "barn": "cow"}
## build-9b (Marlon): when a coop or barn is finished you choose who moves in first: how many of
## each kind come free. The piece keeps the choice in "first" ("" = not chosen yet; no "first" at
## all = a building from before 9b, which came with hens or a cow).
const FIRST_CHOICE := {"coop": {"chicken": 2, "duck": 2}, "barn": {"cow": 1, "sheep": 1}}
## A pen without a finished building keeps this many animals, of any kind. More need a building.
const PEN_LOOSE := 2
## Moving one of these doesn't mean building it again (the well is essential; the pond is decor).
const NO_REBUILD := ["well", "pond"]
const DUCK_NAMES := ["Puddle", "Waddles", "Bean", "Quackers", "Dumpling", "Lulu"]
const SHEEP_NAMES := ["Cotton", "Fluffy", "Woolly", "Cloud", "Marsh", "Bramble"]
const WOOL_DAYS := 3
const ROOM := {"coop": [4, 8, 12], "barn": [2, 4, 6], "stable": [2, 4]}
## Making a coop or barn bigger (one session of work).
## (build-9d: the biggest ones take planks from the sawmill, and the barn some cloth.)
const ROOM_UPGRADES := {"coop": [{"lumber": 40, "stone": 15}, {"planks": 40, "stone": 30}],
	"barn": [{"lumber": 80, "stone": 30}, {"planks": 60, "stone": 50, "cloth": 2}],
	"stable": [{"planks": 40, "stone": 20}]}
const FROM_SHED := ["cloth"] # goods that building can take from the shed, like the materials
const HAND_CAPACITY := 12
const BARROW_CAPACITY := 40
## The watering can holds this much water (one tile each): plain, copper, iron. On blank-canvas
## farms you fill it at a well; sprinklers need no carrying.
const CAN_CAP := [20, 30, 40]
## The house: cabin -> cottage -> farmhouse, built in sessions like the other buildings
## (same 3 x 3 footprint). The cottage has room for a bigger bed; the farmhouse adds a bedroom.
const HOUSES := [
	{"name": "Cabin"},
	{"name": "Cottage", "cost": {"lumber": 100, "stone": 50, "glass": 8}, "sessions": 5,
		"desc": "A porch, a bay window and room for a bigger bed"},
	{"name": "Farmhouse", "cost": {"lumber": 200, "stone": 120, "glass": 16}, "sessions": 8,
		"desc": "Two storeys and a proper bedroom: +20 max energy"},
]
const BIG_BED := {"name": "Bigger bed", "price": 1200, "energy": 20, "desc": "+20 max energy every morning"}
const FARMHOUSE_ENERGY := 20
## Machine depot: a bigger wheelbarrow tray.
const BARROW_TRAY := {"name": "Bigger wheelbarrow tray", "cap": 60, "price": 600, "desc": "A deeper steel tray: carry 60"}

const CHORE_POOL := {
	"till": {"text": "Till %d tiles", "icon": "hoe", "n": [8, 16]},
	"plant": {"text": "Plant %d seeds", "icon": "seed_turnip", "n": [8, 16]},
	"water": {"text": "Water %d crops", "icon": "can", "n": [10, 20]},
	"harvest": {"text": "Harvest %d crops", "icon": "turnip", "n": [6, 14]},
	"load": {"text": "Load %d items in the truck", "icon": "truck", "n": [10, 24]},
	"market": {"text": "Visit the market", "icon": "market", "n": [1, 1]},
	"feed": {"text": "Fill the hay feeder", "icon": "feeder", "n": [1, 1]},
	"water_trough": {"text": "Refill the water trough", "icon": "water", "n": [1, 1]},
	"eggs": {"text": "Collect %d eggs", "icon": "egg", "n": [3, 6]},
	"milk": {"text": "Milk a cow", "icon": "milk", "n": [1, 1]},
	"pet": {"text": "Pet %d animals", "icon": "heart", "n": [3, 6]},
}
## build-8y (Marlon): every chore pays when it's done (shown on the card), and all three
## together pay a bonus. Day 1 stays easy (the lowest targets).
const CHORE_REWARD := 150 # the bonus for all three


func chore_reward(c: Dictionary) -> int:
	var r: Array = CHORE_POOL[c.kind].n
	if int(r[1]) <= 1:
		return 40
	return 20 + int(c.target) * 4

var day := 1
var minutes := DAY_START
var energy := MAX_ENERGY
var coins := 500
## The day you last rested (house or bench): once a day.
var rested_day := 0
## build-8i: planting a garden seed costs half an energy: every second seed takes 1 (this is the half owed).
var plant_half := 0
## build-8i: what didn't fit in your hands when clearing land, left on the ground to fetch later.
## [{"id": "pile1", "x", "z", "items": {"lumber": 3}}]
var piles: Array = []
var _late_told := 0
var inventory := {"seed_turnip": 15, "seed_carrot": 10}
var cargo := {}
var truck_capacity := 30
## Your farmer: outfit "a"-"d" (chibi Sprout, Haru, Mochi, Pip); gender "m"/"f". (The classic farmer was removed in build-8o.)
var look := {"outfit": "a", "gender": "m"}
## Picked on the title screen for the next new farm.
var next_look := {}
signal look_changed
## Your farm pet: {"kind": "dog" | "cat" | "none", "name"}.
var pet := {"kind": "dog", "name": "Biscuit"}
signal pet_changed
const PET_NAMES := {"dog": "Biscuit", "cat": "Miso"}
var truck_kind := "pickup"
## Your vehicle's colour (index into VEHICLE_PAINTS; 0 = as it came).
var truck_paint := 0
## {} until you buy one; then {"x", "z", "rot" (parked spot; x = INF: not placed yet), "fuel",
## "att" (attachment in use), "atts" (owned), "hopper" (crop -> n)}.
var tractor := {}
var selected_slot := 0
var chores: Array = [] # [{kind, target, progress}]
var chores_rewarded := false
## Animals: id -> {"kind", "name", "hearts" (0-50, 10 per heart), "fed", "petted", "product_ready"}
var animals := {}
## Each pen's feeder, trough and eggs: pen key -> {"hay", "water", "eggs"} (1 hay and 1 water
## per animal per night). The starter farm has one pen, key "0"; on a blank farm the key is
## the pen's id.
var pen_state := {}
## All pens together (setting one fills every pen up to that, as far as its animals need).
var feeder: int:
	get: return _pen_sum("hay")
	set(v): _pen_set_all("hay", v)
var water: int:
	get: return _pen_sum("water")
	set(v): _pen_set_all("water", v)
## Wheelbarrow: held by the farmer, or parked at (x, z) with rotation.
var barrow := {"held": false, "x": -2.9, "z": 0.15, "rot": -0.5236, "load": {}}
var shed := {} # storage shed contents: item -> count
var shed_level := 1
var silo_hay := 0
## Days in each season for this farm: 7, 14 or 28 (Settings). Crop growth scales with it.
var season_days := DAYS_PER_SEASON
var tools_up := {} # tool -> upgrade level (1 = copper, 2 = iron)
var barrow_tray := false
var big_bed := false
var has_rod := false # build-8l
## build-8o: your roadside stall at the corner of the lane: what's out on it (id -> n), and what
## it sold today / yesterday ({"n", "coins"}).
var stall := {}
## build-8o: the pickup's styles from the machine depot: decal ("", stripe, pinstripe, badge),
## wheels ("", whitewall, chrome, spokes), rack (bool, +RACK_CAP truck spaces), bumper (bool: bull bar + fog lights).
var truck_style := {}
const RACK_CAP := 5
const TRUCK_STYLES := {
	"decal:stripe": {"name": "Racing stripe", "price": 150, "desc": "A cream stripe down both sides"},
	"decal:pinstripe": {"name": "Pinstripes", "price": 150, "desc": "Two thin red lines along the body"},
	"decal:badge": {"name": "Farm badge", "price": 200, "desc": "A round badge with your farm's initial on the bed"},
	"wheels:whitewall": {"name": "Whitewall tyres", "price": 200, "desc": "Classic white sidewalls"},
	"wheels:chrome": {"name": "Chrome wheels", "price": 250, "desc": "Shiny chrome hubs"},
	"wheels:spokes": {"name": "Wooden spoke wheels", "price": 250, "desc": "Old-time spoked wheels"},
	"rack": {"name": "Roof rack", "price": 400, "desc": "A rack on the cab roof: +5 truck spaces"},
	"bumper": {"name": "Bull bar and fog lights", "price": 300, "desc": "A sturdy front bar with two fog lamps"},
}
var stall_today := {"n": 0, "coins": 0}
var stall_yesterday := {"n": 0, "coins": 0}
const STALL_KINDS := 6
const STALL_SHARE := 0.7 # of the market price
const STALL_HOURS := [7, 19]
const STALL_CHANCE := 0.35 # per kind, per game hour, that a passer-by buys some
signal stall_changed
var fish_caught := {} # build-8l: fish id -> how many you've caught (journal later)
var can_water := 20
var kitchen := false
## Shipping log: everything you've sold at the market, what it earned, milestones reached.
var shipped := {} # item -> count
var earned_total := 0
var milestones_done: Array = []
## Eggs on the ground by the coops (setting it puts them all by the first pen).
var eggs_waiting: int:
	get: return _pen_sum("eggs")
	set(v):
		var keys := pen_keys()
		for k in keys:
			pen(k).eggs = 0
		if not keys.is_empty():
			pen(keys[0]).eggs = maxi(0, v)
var hana := {"hearts": 0, "talked": false, "gift_given": false, "met": false, "request": {}, "done": 0}
var tutorial_step := 0 # -1 = finished/skipped
## "starter" = the hand-built farm; "blank" = empty land you lay out yourself in Build mode.
var farm_mode := "starter"
## Blank-canvas layout: {house: {x, z, rot}, stop: {x, z}, roads: {"x,z": "road"|"path"},
## field: {x, z, w, h} (build tiles), props: [{id, kind, x, z}], setup_done: bool}
var layout := {}
var weather := "sunny"
var weather_tomorrow := "sunny"
var clock_running := true
var save_path := "user://pocket_acres_save.json"
## build-8k: named save slots, one file each in SAVE_DIR. save_path points at the slot in use.
const SAVE_DIR := "user://saves/"
## build-8k: shown on the title screen and written at the top of the log (user://logs/godot.log).
const VERSION := "v0.9i beta"
## build-8z (Marlon, Dec 20-21): the house interior and the market day stall are kept for the DLC,
## after v1.0. false hides every way in; their code and saved data stay. The autotest turns it on
## for their own tests.
var dlc := false
const LEGACY_SAVE := "user://pocket_acres_save.json"
var slot_name := "" # the slot's display name ("" = not chosen yet)
## build-8p: which file the next load_game() reads ("" = the newer of the slot's save and its autosave).
var load_from := ""
var next_farm_name := "" # typed on the title screen for the next new game
## build-8k+: your farm's name, painted on the gate sign, the lane signpost and the truck doors.
var farm_name := ""
signal farm_name_changed


## The name to paint: yours, else the save's name, else the game's.
func farm_title() -> String:
	if farm_name.strip_edges() != "":
		return farm_name.strip_edges()
	return slot_name if slot_name != "" else "Pocket Acres"


func set_farm_name(nm: String) -> void:
	farm_name = nm.strip_edges().left(24)
	farm_name_changed.emit()
var skip_title := false # set when restarting into a new game / by the autotest
var _acc := 0.0


func _ready() -> void:
	print("Pocket Acres %s · %s · Godot %s" % [VERSION, OS.get_name(), Engine.get_version_info().string])
	_init_slots()
	weather_tomorrow = roll_weather(2)
	_new_chores()
	_default_animals()


func _default_animals() -> void:
	animals = {
		"cow_daisy": {"kind": "cow", "name": "Daisy"},
		"cow_bella": {"kind": "cow", "name": "Bella"},
		"hen_pip": {"kind": "chicken", "name": "Pip"},
		"hen_clucky": {"kind": "chicken", "name": "Clucky"},
		"hen_maple": {"kind": "chicken", "name": "Maple"},
		"hen_nugget": {"kind": "chicken", "name": "Nugget"},
	}
	for id in animals:
		animals[id].merge({"hearts": 10, "fed": false, "petted": false, "product_ready": false})
	pen_state = {}
	feeder = animals.size() # a new farm starts with the feeder full
	water = animals.size()
	eggs_waiting = 0


func hearts_of(id: String) -> int:
	return int(animals[id].hearts) / 10


# ---------- pens: feeders, troughs, eggs ----------
## Every pen's key (see pen_state).
func pen_keys() -> Array:
	if farm_mode != "blank":
		return ["0"]
	return pens().map(func(q): return str(int(q.id)))


## Your pens (blank farms): [{id, x, z, w, h, gate}] in build tiles.
func pens() -> Array:
	return layout.get("pens", [])


func pen_by_id(id: int) -> Dictionary:
	for q in pens():
		if int(q.id) == id:
			return q
	return {}


## build-9g (Marlon): a pen's gate. auto = opens for you and shuts behind you, open = stays open,
## closed = nobody gets through, you included.
const GATE_MODES := ["auto", "open", "closed"]
const GATE_TEXT := {"auto": "Auto: opens for you, shuts behind you", "open": "Open: stays open", "closed": "Closed: nobody gets through, not even you"}


static func gate_mode(q: Dictionary) -> String:
	return str(q.get("gate_mode", "auto"))


static func next_gate_mode(q: Dictionary) -> String:
	return GATE_MODES[(GATE_MODES.find(gate_mode(q)) + 1) % 3]


## The state of one pen's feeder, trough and eggs.
func pen(key: String) -> Dictionary:
	if not pen_state.has(key):
		pen_state[key] = {"hay": 0, "water": 0, "eggs": 0}
	return pen_state[key]


func _pen_sum(f: String) -> int:
	var n := 0
	for k in pen_keys():
		n += int(pen(k)[f])
	return n


func _pen_set_all(f: String, v: int) -> void:
	for k in pen_keys():
		pen(k)[f] = clampi(v, 0, herd(k).size())


## The building an animal lives in (blank farms; ids look like hen_<piece>_<n>).
func home_piece(animal_id: String) -> Dictionary:
	var parts := animal_id.split("_")
	if parts.size() < 3 or not parts[1].is_valid_int():
		return {}
	for p in layout.get("pieces", []):
		if int(p.id) == int(parts[1]):
			return p
	return {}


## Which pen a building's animals live in ("" = none yet).
func piece_pen_key(p: Dictionary) -> String:
	var id := int(p.get("pen", -1))
	if id >= 0 and not pen_by_id(id).is_empty():
		return str(id)
	return ""


## Which pen an animal lives in. (build-9b: hen_p3_0 lives loose in pen 3, without a building.)
func animal_pen(animal_id: String) -> String:
	if farm_mode != "blank":
		return "0"
	var parts := animal_id.split("_")
	if parts.size() >= 3 and parts[1].begins_with("p") and parts[1].substr(1).is_valid_int():
		var k := parts[1].substr(1)
		return "" if pen_by_id(int(k)).is_empty() else k
	return piece_pen_key(home_piece(animal_id))


# ---------- build-9b: a pen on its own, choosing the first animals, rebuilding ----------
static func _id_word(kind: String) -> String:
	return "hen" if kind == "chicken" else kind


static func _sum(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n


## Animals living loose in a pen (kind -> n), with the ones arriving tomorrow if you like.
static func pen_loose(q: Dictionary, with_incoming := true) -> Dictionary:
	var out: Dictionary = (q.get("loose", {}) as Dictionary).duplicate()
	if with_incoming:
		for kind in q.get("loose_inc", {}):
			out[kind] = int(out.get(kind, 0)) + int(q.loose_inc[kind])
	return out


## Has this pen got a finished building (being rebuilt after a move still counts)?
func pen_has_home(q: Dictionary) -> bool:
	return pen_homes(str(int(q.id))).any(func(p): return piece_raised(p))


## A pen without a building that has room for one more `kind`, or {}.
func loose_pen_for(kind: String) -> Dictionary:
	if farm_mode != "blank":
		return {}
	for q in pens():
		if pen_has_home(q) or q.has("redo") or _sum(pen_loose(q)) >= PEN_LOOSE:
			continue
		if pen_used(str(int(q.id))) + int(SPACE.get(kind, 1)) <= pen_area(q):
			return q
	return {}


## The kind a coop or barn started with ("" = none, or not chosen yet).
static func base_kind(p: Dictionary) -> String:
	return str(p.get("first", HOME_BASE.get(p.kind, "")))


## How many of its base kind came with it.
static func starter_count(p: Dictionary) -> int:
	return int(FIRST_CHOICE.get(p.kind, {}).get(base_kind(p), 0))


## Is this building waiting for you to choose its first animals?
static func first_waiting(p: Dictionary) -> bool:
	return FIRST_CHOICE.has(p.get("kind", "")) and p.has("first") and str(p.first) == "" and piece_done(p)


## Free places in a building. While its first animals aren't chosen, theirs are kept free.
static func piece_free(p: Dictionary) -> int:
	var keep := 0
	if p.has("first") and str(p.first) == "":
		for kind in FIRST_CHOICE.get(p.kind, {}):
			keep = maxi(keep, int(FIRST_CHOICE[p.kind][kind]))
	return piece_room(p) - piece_residents(p) - keep


## Why `kind` can't be this building's first animals right now ("" = it can).
func first_problem(p: Dictionary, kind: String) -> String:
	var n := int(FIRST_CHOICE.get(p.kind, {}).get(kind, 0))
	var key := piece_pen_key(p)
	if key == "":
		return "Its door needs to open into a pen"
	if piece_residents(p) + n > piece_room(p):
		return "No room left in the building"
	var short := pen_used(key) + n * int(SPACE.get(kind, 1)) - pen_area(pen_by_id(int(key)))
	if short > 0:
		return "Needs %d more tile%s of pen" % [short, "" if short == 1 else "s"]
	return ""


## Choose who moves in first. True if they did.
func choose_first(p: Dictionary, kind: String) -> bool:
	if not first_waiting(p) or not FIRST_CHOICE[p.kind].has(kind) or first_problem(p, kind) != "":
		return false
	p["first"] = kind
	# Any of that kind already here (they moved in from the pen, or you bought them) count with them.
	for pair in [["others", "extra"], ["inc_others", "incoming"]]:
		var d: Dictionary = p.get(pair[0], {})
		if d.has(kind):
			p[pair[1]] = int(p.get(pair[1], 0)) + int(d[kind])
			d.erase(kind)
	settle_loose(p)
	return true


## A finished (or bigger) building takes in the pen's loose animals that belong in it, keeping
## their names and hearts. Returns how many moved in.
func settle_loose(p: Dictionary) -> int:
	var key := piece_pen_key(p)
	if key == "" or not piece_done(p):
		return 0
	var q := pen_by_id(int(key))
	var loose: Dictionary = q.get("loose", {})
	var moved := 0
	for kind in loose.keys():
		if RANCH.get(kind, {}).get("home", "") != p.kind:
			continue
		while int(loose[kind]) > 0 and piece_free(p) > 0:
			var from_id := "%s_p%s_%d" % [_id_word(kind), key, int(loose[kind]) - 1]
			var k := 0
			if base_kind(p) == kind:
				k = starter_count(p) + int(p.get("extra", 0))
				p["extra"] = int(p.get("extra", 0)) + 1
			else:
				if not p.has("others"):
					p["others"] = {}
				k = int(p.others.get(kind, 0))
				p.others[kind] = k + 1
			loose[kind] = int(loose[kind]) - 1
			if animals.has(from_id):
				animals["%s_%d_%d" % [_id_word(kind), int(p.id), k]] = animals[from_id]
				animals.erase(from_id)
			moved += 1
		if int(loose[kind]) <= 0:
			loose.erase(kind)
	if loose.is_empty():
		q.erase("loose")
	return moved


## Built (or bought), even if it's waiting to be put back together after a move.
static func piece_raised(p: Dictionary) -> bool:
	return int(p.get("built", 0)) >= int(PIECES[p.kind].sessions)


## [sessions done, sessions in all] of a site: a new building, or one being rebuilt after a move.
static func site_progress(p: Dictionary) -> Array:
	var redo: Dictionary = p.get("redo", {})
	if not redo.is_empty():
		return [int(redo.n), int(redo.of)]
	return [int(p.get("built", 0)), int(PIECES[p.kind].sessions)]


## How many sessions it takes to rebuild this after moving it (0 = none).
static func rebuild_sessions(p: Dictionary) -> int:
	if p.kind in NO_REBUILD or not piece_raised(p):
		return 0
	return maxi(1, int(PIECES[p.kind].sessions))


## build-9b (Marlon): a building or machine you moved can't be used, nor what's in it, until
## you've rebuilt it. No new materials: just the work.
static func start_rebuild(p: Dictionary) -> void:
	var n := rebuild_sessions(p)
	if n > 0:
		p["redo"] = {"n": 0, "of": n}


## Is the pen this animal lives in (or its building) still being rebuilt? Then it's looked
## after, but gives nothing.
func pen_paused(key: String) -> bool:
	if farm_mode != "blank" or key == "":
		return false
	if pen_by_id(int(key)).has("redo"):
		return true
	return pen_homes(key).any(func(p): return p.has("redo"))


## The greenhouse is up but still being rebuilt: its crops wait.
func greenhouse_closed() -> bool:
	var p := raised_piece("greenhouse")
	return not p.is_empty() and p.has("redo")


## The built building of this kind, being rebuilt or not, or {}.
func raised_piece(kind: String) -> Dictionary:
	for p in layout.get("pieces", []):
		if p.kind == kind and piece_raised(p):
			return p
	return {}


## The animals living in a pen.
func herd(key: String) -> Array:
	return animals.keys().filter(func(id): return animal_pen(id) == key)


## The animal buildings that belong to a pen.
func pen_homes(key: String) -> Array:
	return layout.get("pieces", []).filter(func(q): return q.kind in HOMES and piece_pen_key(q) == key)


## How many build tiles of a pen its animals (and those on their way) take up.
func pen_used(key: String, with_incoming := true) -> int:
	var n := 0
	for p in pen_homes(key):
		var h := piece_herd(p, with_incoming)
		for kind in h:
			n += int(SPACE.get(kind, 1)) * int(h[kind])
	var loose := pen_loose(pen_by_id(int(key)) if key.is_valid_int() else {}, with_incoming)
	for kind in loose:
		n += int(SPACE.get(kind, 1)) * int(loose[kind])
	return n


static func pen_area(q: Dictionary) -> int:
	return 0 if q.is_empty() else int(q.w) * int(q.h) - (q.get("off", []) as Array).size()


## build-9a (tester): pens can have any shape. "off" lists the tiles of the pen's x/z/w/h box that
## aren't part of it, counted from its corner, so the shape moves with the pen.
static func pen_cells(q: Dictionary) -> Dictionary:
	var out := {}
	if q.is_empty():
		return out
	for i in int(q.w):
		for j in int(q.h):
			out[Vector2i(int(q.x) + i, int(q.z) + j)] = true
	for o in q.get("off", []):
		out.erase(Vector2i(int(q.x) + int(o[0]), int(q.z) + int(o[1])))
	return out


static func pen_has(q: Dictionary, t: Vector2i) -> bool:
	if q.is_empty() or t.x < int(q.x) or t.y < int(q.z) or t.x >= int(q.x) + int(q.w) or t.y >= int(q.z) + int(q.h):
		return false
	for o in q.get("off", []):
		if int(o[0]) == t.x - int(q.x) and int(o[1]) == t.y - int(q.z):
			return false
	return true


## The pen `q` with exactly these tiles (its box and "off" worked out again), all else kept.
static func pen_with_cells(q: Dictionary, cells: Dictionary) -> Dictionary:
	var out := q.duplicate(true)
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	for t in cells:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	out["x"] = lo.x
	out["z"] = lo.y
	out["w"] = hi.x - lo.x + 1
	out["h"] = hi.y - lo.y + 1
	var off := []
	for i in int(out.w):
		for j in int(out.h):
			if not cells.has(lo + Vector2i(i, j)):
				off.append([i, j])
	out.erase("off")
	if not off.is_empty():
		out["off"] = off
	return out


## Are these tiles all joined up (side to side)?
static func cells_joined(cells: Dictionary) -> bool:
	if cells.is_empty():
		return false
	var seen := {cells.keys()[0]: true}
	var queue: Array = seen.keys()
	while not queue.is_empty():
		var t: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if cells.has(t + d) and not seen.has(t + d):
				seen[t + d] = true
				queue.append(t + d)
	return seen.size() == cells.size()


## A building's animals by kind (kind -> n), as sync_blank_animals counts them.
static func piece_herd(p: Dictionary, with_incoming := true) -> Dictionary:
	var out := {}
	if not piece_raised(p):
		return out
	if base_kind(p) != "":
		out[base_kind(p)] = mini(starter_count(p) + int(p.get("extra", 0)), piece_room(p))
	for kind in p.get("others", {}):
		out[kind] = int(out.get(kind, 0)) + int(p.others[kind])
	if with_incoming:
		var base := base_kind(p)
		if base != "" and int(p.get("incoming", 0)) > 0:
			out[base] = int(out.get(base, 0)) + int(p.incoming)
		for kind in p.get("inc_others", {}):
			out[kind] = int(out.get(kind, 0)) + int(p.inc_others[kind])
	return out


## How often each animal eats and drinks (nights): small ones last longer.
const EAT_EVERY := {"chicken": 3, "duck": 3, "cow": 2, "sheep": 2, "horse": 2}


## Now and then a well-fed pair has a baby overnight (if the building and the pen have room).
## Babies grow up in BABY_DAYS days; until then they don't lay or give milk.
const BABY_DAYS := 5
const BABY_CHANCE := 0.12
const BABY_WORD := {"chicken": "chick", "duck": "duckling", "cow": "calf", "sheep": "lamb", "horse": "foal"}


func animal_births(rng: RandomNumberGenerator) -> Array:
	var births := []
	if farm_mode == "blank":
		for p in layout.get("pieces", []):
			if not p.kind in HOMES or not piece_done(p) or piece_pen_key(p) == "":
				continue
			var h := piece_herd(p, false)
			for kind in h:
				if int(h[kind]) < 2 or rng.randf() > BABY_CHANCE:
					continue
				if piece_free(p) <= 0 or not pen_space_for(p, kind):
					continue
				var parents := animals.keys().filter(func(id): return animals[id].kind == kind and home_piece(id) == p and animals[id].fed and int(animals[id].get("baby", 0)) == 0)
				if parents.size() < 2:
					continue
				var before := animals.keys()
				if base_kind(p) == kind:
					p.extra = int(p.get("extra", 0)) + 1
				else:
					if not p.has("others"):
						p["others"] = {}
					p.others[kind] = int(p.others.get(kind, 0)) + 1
				sync_blank_animals()
				for id in animals:
					if not id in before:
						animals[id]["baby"] = BABY_DAYS
						births.append({"id": id, "kind": kind, "name": animals[id].name, "parent": animals[parents[0]].name})
				break # one a night per building
	else:
		if animals.size() < 10:
			for kind in ["cow", "chicken"]:
				var parents := animals.keys().filter(func(id): return animals[id].kind == kind and animals[id].fed and int(animals[id].get("baby", 0)) == 0)
				if parents.size() < 2 or rng.randf() > BABY_CHANCE:
					continue
				var names: Array = COW_NAMES if kind == "cow" else HEN_NAMES
				var n := 0
				while animals.has("%s_baby%d" % [kind, n]):
					n += 1
				var id := "%s_baby%d" % [kind, n]
				animals[id] = {"kind": kind, "name": names[(n + 5) % names.size()], "hearts": 10, "fed": true, "petted": false, "product_ready": false, "baby": BABY_DAYS}
				births.append({"id": id, "kind": kind, "name": animals[id].name, "parent": animals[parents[0]].name})
				break
	return births


## Fill a pen's hay feeder from what you're carrying (hay first, then oats, barley, wheat). Returns units added.
func fill_feeder(key := "") -> int:
	if key == "":
		key = pen_keys()[0] if not pen_keys().is_empty() else "0"
	var st := pen(key)
	var need: int = herd(key).size() - int(st.hay)
	var added := 0
	for f in FEED:
		var n := mini(need - added, count(f))
		if n > 0:
			remove_item(f, n)
			added += n
	st.hay = int(st.hay) + added
	if added > 0 and _all_full("hay"):
		chore_event("feed")
	return added


## Top up a pen's water trough. Returns false if it was already full or you're too tired.
func refill_water(key := "") -> bool:
	if key == "":
		key = pen_keys()[0] if not pen_keys().is_empty() else "0"
	var st := pen(key)
	if int(st.water) >= herd(key).size():
		return false
	if not use_energy(2):
		return false
	st.water = herd(key).size()
	if _all_full("water"):
		chore_event("water_trough")
	return true


func _all_full(f: String) -> bool:
	for k in pen_keys():
		if int(pen(k)[f]) < herd(k).size():
			return false
	return true


## What to call a pen in messages: "the coop pen", "the barn pen", "pen 3"...
func pen_name(key: String) -> String:
	if farm_mode != "blank" or pens().size() <= 1:
		return "the pen"
	var homes := pen_homes(key)
	var kinds: Array = homes.map(func(q): return str(q.kind))
	var same := pens().filter(func(q): return pen_homes(str(int(q.id))).map(func(h): return str(h.kind)) == kinds)
	var word := "pen"
	if kinds.size() == 1:
		word = {"coop": "coop pen", "barn": "barn pen", "stable": "stable pen"}.get(kinds[0], "pen")
	if same.size() > 1 or kinds.size() != 1:
		var idx := 0
		for k in pens().size():
			if str(int(pens()[k].id)) == key:
				idx = k
		return "%s %d" % [word, idx + 1]
	return "the " + word


## Is some pen with animals out of hay (or water)?
func any_pen_empty(f: String) -> bool:
	for k in pen_keys():
		if not herd(k).is_empty() and int(pen(k)[f]) == 0:
			return true
	return false


# ---------- carrying ----------
func carried_count() -> int:
	var n := 0
	for id in inventory:
		if not str(id).begins_with("seed_") and not id in MATERIALS and not id in PLACEABLES and not MEALS.has(id):
			n += int(inventory[id])
	return n


func carry_capacity() -> int:
	return barrow_capacity() if barrow.held else HAND_CAPACITY


func max_energy() -> int:
	return MAX_ENERGY + (int(BIG_BED.energy) if big_bed else 0) + (FARMHOUSE_ENERGY if house_level() >= 3 else 0)


## 1 cabin, 2 cottage, 3 farmhouse (starter farms count as a cabin).
func house_level() -> int:
	return int(layout.get("house", {}).get("level", 1)) if is_blank() else 1


## The next house level's info, or {} at the top.
func next_house() -> Dictionary:
	var lv := house_level()
	return HOUSES[lv] if lv < HOUSES.size() and not layout.get("house", {}).is_empty() else {}


## Sessions done on the house upgrade, or -1 when none is under way.
func house_work() -> int:
	return int(layout.get("house", {}).get("up", -1)) if is_blank() else -1


func buy_big_bed() -> bool:
	if big_bed or house_level() < 2 or coins < int(BIG_BED.price):
		return false
	add_coins(-int(BIG_BED.price))
	big_bed = true
	energy_changed.emit(energy, max_energy())
	return true


# ---------- water ----------
## Does watering use water from the can? (Blank-canvas farms: their wells are where it comes from.)
func can_needs_water() -> bool:
	return is_blank()


func can_capacity() -> int:
	return int(CAN_CAP[clampi(tool_level("can"), 0, CAN_CAP.size() - 1)])


## Fill the can to the top. Returns how much went in.
func refill_can() -> int:
	var n := can_capacity() - can_water
	can_water = can_capacity()
	hotbar_changed.emit(selected_slot)
	return n


## Is there a well you've built (so the old one can go)?
func built_wells() -> int:
	return layout.get("pieces", []).filter(func(p): return p.kind == "well" and piece_done(p)).size()


func barrow_capacity() -> int:
	return int(BARROW_TRAY.cap) if barrow_tray else BARROW_CAPACITY


func buy_barrow_tray() -> bool:
	if barrow_tray or coins < int(BARROW_TRAY.price):
		return false
	add_coins(-int(BARROW_TRAY.price))
	barrow_tray = true
	cargo_changed.emit()
	return true


## "" if you can pick up n of id, otherwise the reason you can't.
func can_carry(id: String, n: int = 1) -> String:
	if BULKY.has(id):
		if count(id) + n > bulky_limit(id):
			return ("The wheelbarrow holds %d %s" % [bulky_limit(id), item_name(id).to_lower()]) if barrow.held \
				else "You can carry %d %s at a time by hand. The wheelbarrow carries more, or keep it in the shed" % [bulky_limit(id), item_name(id).to_lower()]
		return ""
	if id.begins_with("seed_") or id in MATERIALS or MEALS.has(id):
		return ""
	if id in HEAVY and not barrow.held and heavy_carried() + n > HAND_HEAVY:
		return "You can carry one %s at a time by hand. The wheelbarrow carries more" % item_name(id).to_lower()
	if carried_count() + n > carry_capacity():
		return "The wheelbarrow is full!" if barrow.held else "Your hands are full. Fetch the wheelbarrow, or load the truck."
	return ""


## Heavy things (hay, pumpkins, melons) you're carrying.
func heavy_carried() -> int:
	var n := 0
	for id in HEAVY:
		n += count(id)
	return n


## Is this something you carry (as opposed to seeds, materials, sprinklers, meals in the bag)?
static func is_carried_item(id: String) -> bool:
	return not id.begins_with("seed_") and not id in MATERIALS and not id in PLACEABLES and not MEALS.has(id)


## How many of this you can pick up right now (by hand, heavy things one at a time).
func bulky_limit(id: String) -> int:
	return carry_capacity() if barrow.held else int(BULKY.get(id, 999))


func carry_limit(id: String) -> int:
	if BULKY.has(id):
		return maxi(0, bulky_limit(id) - count(id))
	var n := carry_room()
	if id in HEAVY and not barrow.held:
		n = mini(n, maxi(0, HAND_HEAVY - heavy_carried()))
	return n


func carry_room() -> int:
	return maxi(0, carry_capacity() - carried_count())


## Park the wheelbarrow: everything you're carrying stays in it. Returns how many things it holds.
func park_barrow(x: float, z: float, rot: float) -> int:
	barrow.held = false
	barrow.x = x
	barrow.z = z
	barrow.rot = rot
	var load: Dictionary = barrow.get("load", {})
	# Only what you carry goes in: seeds, materials, sprinklers and meals stay in your bag.
	for id in inventory.keys():
		if is_carried_item(str(id)) and int(inventory[id]) > 0:
			load[id] = int(load.get(id, 0)) + int(inventory[id])
			inventory.erase(id)
	barrow.load = load
	inventory_changed.emit()
	return barrow_load_count()


## Grab it again: whatever was left in it comes with you.
func grab_barrow() -> void:
	barrow.held = true
	for id in barrow.get("load", {}):
		add_item(id, int(barrow.load[id]))
	barrow.load = {}
	inventory_changed.emit()


func barrow_load_count() -> int:
	var n := 0
	for id in barrow.get("load", {}):
		n += int(barrow.load[id])
	return n


func pet_animal(id: String) -> bool:
	var a: Dictionary = animals[id]
	if a.petted:
		return false
	a.petted = true
	a.hearts = mini(50, a.hearts + 3)
	chore_event("pet")
	return true


## What an animal gives when you click it with its product ready ("" = nothing to collect).
static func product_of(kind: String) -> String:
	return {"cow": "milk", "duck": "duck_egg", "sheep": "wool"}.get(kind, "")


func rebuild_first_text(key: String) -> String:
	for p in pen_homes(key):
		if p.has("redo"):
			return "Finish rebuilding the %s first" % str(PIECES[p.kind].name).to_lower()
	return "Finish putting the pen back up first"


## Milk a cow, take a duck's egg, shear a sheep. True if you got something.
func milk_cow(id: String) -> bool:
	var a: Dictionary = animals[id]
	var item := product_of(a.kind)
	if item == "" or not a.product_ready:
		return false
	if pen_paused(animal_pen(id)):
		toast.emit(rebuild_first_text(animal_pen(id)), "build")
		return false
	var why := can_carry(item)
	if why != "":
		toast.emit(why, "wheelbarrow")
		return false
	a.product_ready = false
	add_item(item)
	if item == "milk":
		chore_event("milk")
	return true


func collect_eggs(key := "") -> int:
	if key == "":
		for k in pen_keys():
			if int(pen(k).eggs) > 0:
				key = k
				break
	if key == "":
		return 0
	if pen_paused(key):
		toast.emit(rebuild_first_text(key), "build")
		return 0
	var st := pen(key)
	var n := mini(int(st.eggs), carry_room())
	if int(st.eggs) > 0 and n == 0:
		toast.emit(can_carry("egg"), "wheelbarrow")
	if n <= 0:
		return 0
	st.eggs = int(st.eggs) - n
	add_item("egg", n)
	chore_event("eggs", n)
	return n


## Overnight: the silo tops up the feeder, then animals eat from the feeder and drink from the
## trough. Fed + watered animals produce tomorrow and grow fonder.
func animals_overnight() -> Dictionary:
	var report := {"fed": 0, "hungry": 0, "thirsty": 0, "silo": 0}
	# The silo tops up every pen's feeder.
	if not done_piece("silo").is_empty() and silo_hay > 0:
		for k in pen_keys():
			var st := pen(k)
			var take := mini(herd(k).size() - int(st.hay), silo_hay)
			if take > 0:
				st.hay = int(st.hay) + take
				silo_hay -= take
				report.silo += take
	for id in animals:
		var a: Dictionary = animals[id]
		var key := animal_pen(id)
		var st := pen(key) if key != "" else {"hay": 0, "water": 0, "eggs": 0}
		if pen_paused(key): # build-9b: looked after until their home is rebuilt, but they give nothing
			a.petted = false
			continue
		# Small animals eat and drink every 3 days, big ones every 2 (one hay, one water).
		a["meal"] = int(a.get("meal", 0)) + 1
		var due: bool = int(a.meal) >= int(EAT_EVERY.get(a.kind, 2))
		var ate := not due or int(st.hay) > 0
		var drank := not due or int(st.water) > 0
		if due:
			if int(st.hay) > 0:
				st.hay = int(st.hay) - 1
			if int(st.water) > 0:
				st.water = int(st.water) - 1
			if ate and drank:
				a.meal = 0
		if not report.has("pens"):
			report["pens"] = {}
		if not report.pens.has(key):
			report.pens[key] = {"hungry": 0, "thirsty": 0}
		if not drank:
			report.pens[key].thirsty += 1
		if not ate:
			report.pens[key].hungry += 1
		if not drank:
			report.thirsty += 1
		if int(a.get("baby", 0)) > 0:
			a.baby = int(a.baby) - 1
			if int(a.baby) <= 0:
				a.erase("baby")
				if not report.has("grown"):
					report["grown"] = []
				report.grown.append(str(a.name))
			else:
				a.fed = ate and drank
				a.petted = false
				continue
		if ate and drank:
			a.fed = true
			report.fed += 1
			a.hearts = mini(50, a.hearts + 2)
			# A coop or barn that's due a repair only manages every other day.
			var lazy := _home_needs_repair(id) and day % 2 == 1
			if a.kind == "chicken":
				if not lazy:
					st.eggs = int(st.eggs) + 1
			elif a.kind == "sheep":
				a["grow"] = int(a.get("grow", 0)) + (0 if lazy else 1)
				if int(a.grow) >= WOOL_DAYS:
					a.grow = 0
					a.product_ready = true
			elif not lazy:
				a.product_ready = true
		else:
			a.fed = false
			if not ate:
				report.hungry += 1
			a.hearts = maxi(0, a.hearts - 2)
		a.petted = false
	# build-8y (Marlon): after they've eaten, the silo fills every feeder up again, so the
	# feeders are full each morning while there's hay in the silo.
	if not done_piece("silo").is_empty() and silo_hay > 0:
		for k in pen_keys():
			var st2 := pen(k)
			var take2 := mini(herd(k).size() - int(st2.hay), silo_hay)
			if take2 > 0:
				st2.hay = int(st2.hay) + take2
				silo_hay -= take2
				report.silo += take2
	return report


func _process(delta: float) -> void:
	if not clock_running:
		return
	_acc += delta
	while _acc >= SECONDS_PER_GAME_MINUTE:
		_acc -= SECONDS_PER_GAME_MINUTE
		minutes += 1
		if minutes % 10 == 0:
			time_changed.emit(day, minutes)
		if minutes >= LATE and _late_told != day:
			_late_told = day
			toast.emit("Midnight! Tools take twice the energy until you sleep", "moon")
		if minutes >= PASS_OUT:
			clock_running = false
			sleep_requested.emit(true)
			return


# ---------- time ----------
func time_text(m: int = -1) -> String:
	if m < 0:
		m = minutes
	m = m % (24 * 60)
	var h := m / 60
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m % 60, suffix]


func hour() -> float:
	return float(minutes) / 60.0


func advance_minutes(n: int) -> void:
	minutes += n
	time_changed.emit(day, minutes)


# ---------- calendar & weather ----------
func season_index(d: int = -1) -> int:
	return ((maxi(d if d > 0 else day, 1) - 1) / season_days) % SEASONS.size()


func season(d: int = -1) -> String:
	return SEASONS[season_index(d)]


func day_of_season(d: int = -1) -> int:
	return ((maxi(d if d > 0 else day, 1) - 1) % season_days) + 1


func year(d: int = -1) -> int:
	return (maxi(d if d > 0 else day, 1) - 1) / (season_days * SEASONS.size()) + 1


func date_text(d: int = -1) -> String:
	return "%s %d, Year %d" % [season(d).capitalize(), day_of_season(d), year(d)]


## build-8q: days left after day d (today by default) in which crop can still grow: the rest of
## this season plus every following season it also grows in. It must be ripe by then: on the
## morning a season it can't grow in starts, it withers (even ripe).
func window_days_left(crop: String, d: int = -1) -> int:
	var dd := d if d > 0 else day
	var left := season_days - day_of_season(dd)
	var si := season_index(dd)
	for k in range(1, 4):
		if in_season(crop, SEASONS[(si + k) % SEASONS.size()]):
			left += season_days
		else:
			break
	return left


## build-8q: planted on day d and watered every day, it still can't ripen in time.
func late_for(crop: String, d: int = -1) -> bool:
	return CROPS.has(crop) and crop_days(crop) > window_days_left(crop, d)


## build-8q: crop -> the day you said "Plant anyway" (asked once per crop per day; not saved).
var late_ok := {}
## build-8q: warnings that stay on screen (hud.show_warning) are also listed here for the
## Journal: [{"day", "text"}], newest last.
var warn_log: Array = []


func log_warning(text: String) -> void:
	warn_log = warn_log.filter(func(e): return int(e.day) == day and str(e.text) != text)
	warn_log.append({"day": day, "text": text})


func in_season(crop: String, s: String = "") -> bool:
	return (s if s != "" else season()) in CROPS.get(crop, {}).get("seasons", [])


## Seed packets that can be planted this season.
func season_seeds(s: String = "") -> Array:
	return SEEDS.filter(func(id): return in_season(ITEMS[id].plants, s))


func is_wet(w: String = "") -> bool:
	return (w if w != "" else weather) in ["rain", "storm"]


## Deterministic per day, so a reload keeps the same forecast.
func roll_weather(d: int) -> String:
	if day_of_season(d) == 1:
		return "sunny"
	var rng := RandomNumberGenerator.new()
	rng.seed = d * 92821 + 17
	var s := season(d)
	var r := rng.randf()
	if r < WEATHER_ODDS[s]:
		if s == "winter":
			return "snow"
		if s == "summer" and rng.randf() < 0.4:
			return "storm"
		return "rain"
	return "cloudy" if r < WEATHER_ODDS[s] + 0.15 else "sunny"


## The next 3 days' weather, [tomorrow, the day after, the one after]. (The rolls are fixed per
## day, so the forecast is always right.)
func forecast() -> Array:
	var out := [weather_tomorrow if weather_tomorrow != "" else roll_weather(day + 1)]
	for k in [2, 3]:
		out.append(roll_weather(day + k))
	return out


## energy_share: 1.0 after a night in bed, PASS_OUT_ENERGY after passing out.
func start_next_day(energy_share := 1.0) -> void:
	write_diary(energy_share < 1.0)
	day += 1
	for id in animals: # build-9g: wherever a horse was left, it's home in the morning
		animals[id].erase("out")
	weather = weather_tomorrow if weather_tomorrow != "" else roll_weather(day)
	if day_of_season() == 1:
		weather = "sunny"
	weather_tomorrow = roll_weather(day + 1)
	minutes = DAY_START
	_acc = 0.0
	energy = roundi(max_energy() * energy_share)
	clock_running = true
	hana.talked = false
	_new_chores()
	energy_changed.emit(energy, max_energy())
	time_changed.emit(day, minutes)
	weather_changed.emit(weather)
	day_started.emit(day)


# ---------- energy / coins ----------
## build-8i (Marlon, Dec 17): planting costs energy. Big field by hand: BIG_HAND_PICK a seed;
## gardens (and greenhouse beds): half an energy a seed, charged as 1 on every second seed.
## The tractor's seeder stays free (farm_plot passes free).
func plant_energy(big_field: bool) -> bool:
	if big_field:
		return use_energy(BIG_HAND_PICK)
	if plant_half > 0:
		if not use_energy(1):
			return false
		plant_half = 0
	else:
		plant_half = 1
	return true


# ---------- build-8i: piles on the ground ----------
const PILE_MERGE := 0.9 # a drop this close to a pile joins it


static func _clean_piles(a) -> Array:
	var out: Array = []
	if typeof(a) != TYPE_ARRAY:
		return out
	for q in a:
		if typeof(q) != TYPE_DICTIONARY:
			continue
		var items := _int_dict(q.get("items", {}))
		for k in items.keys():
			if int(items[k]) <= 0:
				items.erase(k)
		if not items.is_empty():
			out.append({"id": str(q.get("id", "pile%d" % (out.size() + 1))), "x": float(q.get("x", 0.0)), "z": float(q.get("z", 0.0)), "items": items})
	return out


## Leave items on the ground at (x, z): joins a pile that's close, else starts one. Returns the pile.
func drop_pile(x: float, z: float, items: Dictionary) -> Dictionary:
	var pile: Dictionary = {}
	for q in piles:
		if Vector2(float(q.x) - x, float(q.z) - z).length() < PILE_MERGE:
			pile = q
			break
	if pile.is_empty():
		var n := 1
		var ids := piles.map(func(q): return str(q.id))
		while ids.has("pile%d" % n):
			n += 1
		pile = {"id": "pile%d" % n, "x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "items": {}}
		piles.append(pile)
	for id in items:
		if int(items[id]) > 0:
			pile.items[id] = int(pile.items.get(id, 0)) + int(items[id])
	piles_changed.emit()
	return pile


func pile_by_id(id: String) -> Dictionary:
	for q in piles:
		if str(q.id) == id:
			return q
	return {}


## Pick up what fits from a pile. Returns what was taken ({} if nothing fit).
func take_pile(id: String) -> Dictionary:
	var q := pile_by_id(id)
	var got := {}
	if q.is_empty():
		return got
	for it in q.items.keys():
		var k := mini(int(q.items[it]), carry_limit(it))
		if k <= 0:
			continue
		add_item(it, k)
		got[it] = k
		q.items[it] = int(q.items[it]) - k
		if int(q.items[it]) <= 0:
			q.items.erase(it)
	if q.items.is_empty():
		piles.erase(q)
	if not got.is_empty():
		piles_changed.emit()
	return got


# ---------- build-8o: the farmer's diary ----------
## One line per day, written as you go to bed (the last DIARY_KEEP days are kept).
var diary: Array = []
var diary_start := {} # what the day began with: earned, fish, harvested
const DIARY_KEEP := 14


func _fish_total() -> int:
	var n := 0
	for k in fish_caught:
		n += int(fish_caught[k])
	return n


## build-8p: crops lost when the season changed this morning, for tonight's diary line.
var lost_to_season := 0


func write_diary(passed_out := false) -> String:
	var earned := earned_total - int(diary_start.get("earned", earned_total))
	var fish := _fish_total() - int(diary_start.get("fish", _fish_total()))
	var bits := PackedStringArray()
	match weather:
		"rain": bits.append("Rain all day, so the crops got a drink.")
		"storm": bits.append("What a storm! I'm glad to be indoors.")
		"snow": bits.append("Snow on the fields. Quiet and cold.")
		"sunny": bits.append("A sunny one." if season() != "summer" else "Hot sun today.")
		_: bits.append("A grey, easy sort of day.")
	if earned >= 1000:
		bits.append("Made %d coins: a great day at market!" % earned)
	elif earned > 0:
		bits.append("Sold enough to make %d coins." % earned)
	if fish == 1:
		bits.append("Caught a fish.")
	elif fish > 1:
		bits.append("Caught %d fish." % fish)
	if int(stall_today.get("n", 0)) > 0:
		bits.append("The roadside stall sold %d." % int(stall_today.n))
	if int(pet.get("dug_day", -1)) == day:
		bits.append("%s dug something up for me." % str(pet.get("name", "The pet")))
	if lost_to_season > 0:
		bits.append("The season turned and %d crop%s withered. Next time I'll harvest before it ends." % [lost_to_season, "" if lost_to_season == 1 else "s"])
		lost_to_season = 0
	if passed_out:
		bits.append("Worked until I dropped. Must get to bed earlier.")
	elif bits.size() == 1:
		bits.append(["Tomorrow I'll get more done.", "Nothing much happened, and that's fine.", "The farm's coming along."][day % 3])
	var text := " ".join(bits)
	diary.append({"day": day, "text": text})
	while diary.size() > DIARY_KEEP:
		diary.pop_front()
	diary_start = {"earned": earned_total, "fish": _fish_total()}
	return text


# ---------- build-8o: the pet's friendship and finds ----------
const PET_LOVE_MAX := 10
## What the pet can dig up: mostly wild finds of the season, sometimes stone, now and then an old coin.
func pet_love() -> int:
	return int(pet.get("love", 0))


## build-8v: friendship points: 3 make a heart. A pat, a game of fetch and a full bowl each give
## 2 once a day (all three: 2 hearts a day). Old saves start from their hearts × 3.
const PET_PTS := 3
const PET_TRICKS := [["sit", 2, "Sit"], ["roll", 4, "Roll over"], ["spin", 6, "Spin"], ["paw", 8, "High five"], ["dead", 10, "Play dead"]]
const PET_COLLARS := {"red": "d6452f", "blue": "3d6fd1", "green": "3f9a4a", "gold": "e0b030"}
const COLLAR_PRICE := 150
const TAG_PRICE := 100
const FETCH_ENERGY := 2


func pet_pts() -> int:
	return int(pet.get("pts", pet_love() * PET_PTS))


func _pet_add(n: int) -> void:
	var p := mini(PET_LOVE_MAX * PET_PTS, pet_pts() + n)
	pet["pts"] = p
	pet["love"] = mini(PET_LOVE_MAX, p / PET_PTS)


## A pat: the first one each day adds friendship. Returns the hearts now.
func pet_pat() -> int:
	if int(pet.get("pat_day", -1)) != day:
		pet["pat_day"] = day
		_pet_add(2)
	return pet_love()


func pet_can_fetch() -> bool:
	return str(pet.get("kind", "")) != "" and int(pet.get("fetch_day", -1)) != day and energy >= FETCH_ENERGY


func pet_fetch() -> bool:
	if not pet_can_fetch():
		return false
	use_energy(FETCH_ENERGY)
	pet["fetch_day"] = day
	_pet_add(2)
	return true


## What can go in the bowl: fish, eggs, milk or any crop you carry. The first one you have.
func pet_food() -> String:
	for id in FISH.keys() + ["egg", "milk"] + CROP_ITEMS:
		if count(id) > 0:
			return id
	return ""


func pet_bowl_full() -> bool:
	return int(pet.get("bowl_day", -1)) == day


func pet_feed() -> String:
	var f := pet_food()
	if f == "" or pet_bowl_full():
		return ""
	remove_item(f)
	pet["bowl_day"] = day
	_pet_add(2)
	return f


func pet_tricks() -> Array:
	return PET_TRICKS.filter(func(t): return pet_love() >= int(t[1]))


func buy_collar(c: String) -> bool:
	if not PET_COLLARS.has(c) or coins < COLLAR_PRICE or str(pet.get("collar", "")) == c:
		return false
	add_coins(-COLLAR_PRICE)
	pet["collar"] = c
	return true


func buy_tag() -> bool:
	if bool(pet.get("tag", false)) or coins < TAG_PRICE or str(pet.get("collar", "")) == "":
		return false
	add_coins(-TAG_PRICE)
	pet["tag"] = true
	return true


## Once a day, from 2 hearts, the pet may dig something up. Returns {"id", "n"} or {} (none today).
func pet_dig(rng: RandomNumberGenerator) -> Dictionary:
	if pet_love() < 2 or int(pet.get("dug_day", -1)) == day or str(pet.get("kind", "")) == "":
		return {}
	pet["dug_day"] = day
	var r := rng.randf()
	var got := {}
	if r < 0.12 + pet_love() * 0.01:
		got = {"id": "coins", "n": rng.randi_range(20, 40 + pet_love() * 6)}
		add_coins(int(got.n))
	elif r < 0.35:
		got = {"id": "stone", "n": rng.randi_range(1, 3)}
	else:
		var opts: Array = FORAGE.get(season(), FORAGE.spring)
		got = {"id": str(opts[rng.randi() % opts.size()]), "n": 1}
	if got.id != "coins":
		add_item(got.id, int(got.n))
	return got


# ---------- build-8o: truck styles ----------
func rack_bonus() -> int:
	return RACK_CAP if truck_kind == "pickup" and bool(truck_style.get("rack", false)) else 0


func has_style(key: String) -> bool:
	if ":" in key:
		var p := key.split(":")
		return str(truck_style.get(p[0], "")) == p[1]
	return bool(truck_style.get(key, false))


func buy_style(key: String) -> bool:
	if not TRUCK_STYLES.has(key) or truck_kind != "pickup" or has_style(key):
		return false
	var price := int(TRUCK_STYLES[key].price)
	if coins < price:
		return false
	add_coins(-price)
	if ":" in key:
		var p := key.split(":")
		truck_style[p[0]] = p[1]
	else:
		truck_style[key] = true
		if key == "rack":
			truck_capacity += RACK_CAP
	cargo_changed.emit()
	return true


# ---------- build-8o: the roadside stall ----------
static func stall_price(id: String) -> int:
	return maxi(1, int(round(int(ITEMS.get(id, {}).get("sell", 0)) * STALL_SHARE)))


## Things you could put out: what you carry that sells.
func stall_offer() -> Array:
	return PRODUCE.filter(func(id): return count(id) > 0 and int(ITEMS.get(id, {}).get("sell", 0)) > 0)


## Put n of id out (up to STALL_KINDS kinds). Returns how many went out.
func stall_put(id: String, n: int) -> int:
	if not stall.has(id) and stall.size() >= STALL_KINDS:
		return 0
	var k := mini(n, count(id))
	if k <= 0:
		return 0
	remove_item(id, k)
	stall[id] = int(stall.get(id, 0)) + k
	stall_changed.emit()
	return k


## Take n of id back into your hands (what fits). Returns how many.
func stall_take(id: String, n: int) -> int:
	var k := mini(n, mini(int(stall.get(id, 0)), carry_limit(id) if is_carried_item(id) else 999))
	if k <= 0:
		return 0
	stall[id] = int(stall[id]) - k
	if int(stall[id]) <= 0:
		stall.erase(id)
	add_item(id, k)
	stall_changed.emit()
	return k


## One game hour at the stall: passers-by buy now and then. Returns {"n", "coins", "items"}.
func stall_hour(h: int, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"n": 0, "coins": 0, "items": {}}
	if stall.is_empty() or h < STALL_HOURS[0] or h >= STALL_HOURS[1]:
		return out
	var chance := STALL_CHANCE * (0.5 if weather in ["rain", "storm"] else 1.0)
	for id in stall.keys():
		if rng.randf() >= chance:
			continue
		var k := mini(int(stall[id]), rng.randi_range(1, 2))
		stall[id] = int(stall[id]) - k
		if int(stall[id]) <= 0:
			stall.erase(id)
		var c := k * stall_price(id)
		add_coins(c)
		out.n += k
		out.coins += c
		out.items[id] = k
	if out.n > 0:
		stall_today.n = int(stall_today.n) + out.n
		stall_today.coins = int(stall_today.coins) + out.coins
		stall_changed.emit()
	return out


## Morning: yesterday's takings, for the wake-up note.
func stall_new_day() -> Dictionary:
	stall_yesterday = stall_today.duplicate()
	stall_today = {"n": 0, "coins": 0}
	return stall_yesterday


# ---------- build-8l: fishing ----------
func buy_rod() -> bool:
	if has_rod or coins < ROD_PRICE:
		return false
	add_coins(-ROD_PRICE)
	has_rod = true
	hotbar_changed.emit(selected_slot)
	return true


func _fish_hour_ok(f: Dictionary, h: float, key := "hours") -> bool:
	if not f.has(key):
		return false
	var a := float(f[key][0])
	var b := float(f[key][1])
	return (h >= a and h < b) if a < b else (h >= a or h < b)


## Which fish could bite here and now: [[id, weight], ...].
func fish_here(where: String) -> Array:
	var out: Array = []
	var h := hour()
	for id in FISH:
		var f: Dictionary = FISH[id]
		if not season() in f.seasons or not where in f.where:
			continue
		if f.weather == "wet" and not is_wet():
			continue
		var t_ok: bool = _fish_hour_ok(f, h) or _fish_hour_ok(f, h, "hours2") or (f.get("wet_any_time", false) and is_wet())
		if t_ok:
			out.append([id, int(f.weight)])
	return out


## Pick a fish for a bite (weighted). "" when nothing bites here now.
func roll_fish(where: String, rng: RandomNumberGenerator) -> String:
	var opts := fish_here(where)
	var total := 0
	for o in opts:
		total += int(o[1])
	if total <= 0:
		return ""
	var r := rng.randi_range(1, total)
	for o in opts:
		r -= int(o[1])
		if r <= 0:
			return str(o[0])
	return str(opts[-1][0])


func use_energy(amount: int) -> bool:
	if amount <= 0:
		return true
	if energy < amount:
		if is_late() and energy > 0:
			# Past midnight you push on with the last of it, then pass out.
			energy = 0
			energy_changed.emit(energy, max_energy())
			pass_out()
			return true
		toast.emit("Too tired... time for bed!", "bolt")
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy())
	if energy <= 0 and is_late():
		pass_out()
	return true


## Up past midnight (until you sleep).
func is_late() -> bool:
	return minutes >= LATE


## Out of energy after midnight: the farmer passes out and wakes at home next morning.
func pass_out() -> void:
	if not clock_running:
		return
	clock_running = false
	call_deferred("emit_signal", "sleep_requested", true)


## build-8n (Marlon): rest as often as you like until 7 PM; after that it's bed.
const REST_UNTIL := 19.0


## Why you can't rest right now ("" = you can).
func rest_block() -> String:
	if hour() >= REST_UNTIL or hour() < 5.0:
		return "It's evening: time for bed, not a rest"
	if energy >= max_energy():
		return "You're full of energy"
	return ""


func rest_gain() -> int:
	return mini(roundi(max_energy() * REST_SHARE), max_energy() - energy)


## Sit down for an hour: a quarter of your max energy back, once a day. Returns the energy gained.
func rest() -> int:
	if rest_block() != "":
		return 0
	var gain := rest_gain()
	energy += gain
	rested_day = day
	energy_changed.emit(energy, max_energy())
	advance_minutes(REST_MINUTES)
	action_done.emit("rest", 1)
	return gain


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
	if inventory[id] == 0:
		inventory.erase(id)
	inventory_changed.emit()
	return true


func item_name(id: String) -> String:
	if tool_level(id) > 0:
		return str(TOOL_METALS[tool_level(id)]).capitalize() + " " + str(ITEMS[id].name)
	return ITEMS.get(id, {}).get("name", id)


func tool_level(id: String) -> int:
	return int(tools_up.get(id, 0))


## Icon name for a hotbar item (copper and iron tools get their own).
func item_icon(id: String) -> String:
	return "%s_%s" % [TOOL_METALS[tool_level(id)], id] if tool_level(id) > 0 else id


## Energy for one use of a tool (an iron hoe is lighter work).
func tool_energy(id: String) -> int:
	var e: int = ITEMS[id].energy
	e = maxi(1, e - 1) if id == "hoe" and tool_level(id) >= 2 else e
	return e * 2 if is_late() else e


## The next upgrade for a tool, or {} when it's the best there is.
func next_tool_upgrade(id: String) -> Dictionary:
	var lv: Array = TOOL_UPGRADES.get(id, [])
	return lv[tool_level(id)] if tool_level(id) < lv.size() else {}


## 0 = the truck you started with, 1 = bigger bed, 2 = trailer, 3 = the box van.
func truck_level() -> int:
	if truck_kind != "pickup":
		return TRUCK_UPGRADES.size() + 1
	var lvl := 0
	for i in TRUCK_UPGRADES.size():
		if truck_capacity - rack_bonus() >= int(TRUCK_UPGRADES[i].cap):
			lvl = i + 1
	return lvl


func buy_truck_upgrade() -> bool:
	var lvl := truck_level()
	if lvl >= TRUCK_UPGRADES.size():
		return false
	var up: Dictionary = TRUCK_UPGRADES[lvl]
	if coins < int(up.price):
		return false
	add_coins(-int(up.price))
	truck_capacity = int(up.cap) + rack_bonus()
	cargo_changed.emit()
	return true


# ---------- tractor ----------
func has_tractor() -> bool:
	return not tractor.is_empty()


func tractor_unlocked() -> bool:
	return is_blank() and layout.get("owned", []).size() >= TRACTOR_PARCELS


func buy_tractor() -> bool:
	if has_tractor() or not tractor_unlocked() or coins < int(TRACTOR.price):
		return false
	add_coins(-int(TRACTOR.price))
	tractor = {"x": INF, "z": 0.0, "rot": 0.0, "fuel": int(TRACTOR.tank), "att": "", "atts": [], "hopper": {}}
	return true


func buy_attachment(id: String) -> bool:
	if not has_tractor() or id in tractor.atts or coins < int(ATTACHMENTS[id].price):
		return false
	add_coins(-int(ATTACHMENTS[id].price))
	tractor.atts.append(id)
	if tractor.att == "":
		tractor.att = id
	return true


## Pour fuel cans in until the tank is full. Returns how many cans went in.
func refuel_tractor() -> int:
	var n := 0
	while count("fuel") > 0 and int(tractor.fuel) < int(TRACTOR.tank):
		remove_item("fuel", 1)
		tractor.fuel = mini(int(TRACTOR.tank), int(tractor.fuel) + FUEL_PER_CAN)
		n += 1
	return n


func hopper_used() -> int:
	var n := 0
	for k in tractor.get("hopper", {}):
		n += int(tractor.hopper[k])
	return n


func hopper_add(id: String) -> bool:
	if hopper_used() >= HOPPER_CAP:
		return false
	tractor.hopper[id] = int(tractor.hopper.get(id, 0)) + 1
	return true


## Tip the hopper into the truck (as much as fits). Returns how many moved.
func hopper_to_truck() -> int:
	var moved := 0
	for id in tractor.hopper.keys():
		var n := mini(int(tractor.hopper[id]), cargo_room(str(id)))
		if n <= 0:
			continue
		cargo[id] = cargo_count(id) + n
		tractor.hopper[id] = int(tractor.hopper[id]) - n
		if tractor.hopper[id] <= 0:
			tractor.hopper.erase(id)
		moved += n
	if moved > 0:
		cargo_changed.emit()
		chore_event("load", moved)
	return moved


func has_trailer() -> bool:
	return truck_kind == "pickup" and truck_level() >= 2


func travel_minutes() -> int:
	return int(VEHICLES[truck_kind].minutes) if VEHICLES.has(truck_kind) else TRAVEL_MINUTES


## What the depot gives for the vehicle you have when you trade it in: half of what you paid
## (for the pickup, half of its bed and trailer).
func trade_in_value() -> int:
	var v := 0
	if truck_kind == "pickup":
		for i in truck_level():
			v += int(TRUCK_UPGRADES[i].price) * TRADE_BACK / 100
	elif VEHICLES.has(truck_kind):
		v = int(VEHICLES[truck_kind].price) * TRADE_BACK / 100
	return v


func vehicle_price(kind: String) -> int:
	return maxi(0, int(VEHICLES[kind].price) - trade_in_value())


func van_price() -> int:
	return vehicle_price("van")


## Can the depot sell you this vehicle now? "" or why not.
func vehicle_block(kind: String) -> String:
	if truck_kind == kind:
		return "You have it"
	if kind == "van" and truck_kind == "pickup" and truck_level() < TRUCK_UPGRADES.size():
		return "Comes after the trailer"
	if kind == "roadster" and year() < 2:
		return "Arrives in year 2"
	if cargo_used() > int(VEHICLES[kind].cap):
		return "Unload the truck first: it only holds %d" % int(VEHICLES[kind].cap)
	return ""


func buy_vehicle(kind: String, paint := 0) -> bool:
	if vehicle_block(kind) != "" or coins < vehicle_price(kind):
		return false
	add_coins(-vehicle_price(kind))
	truck_kind = kind
	truck_paint = clampi(paint, 0, VEHICLE_PAINTS.size() - 1)
	truck_capacity = int(VEHICLES[kind].cap)
	truck_style = {} # build-8o: styles are for the pickup
	cargo_changed.emit()
	return true


func set_pet(kind: String) -> void:
	pet = {"kind": kind, "name": PET_NAMES.get(kind, ""), "love": int(pet.get("love", 0))}
	pet_changed.emit()


func set_look(outfit: String, gender: String) -> void:
	# build-8o (Marlon): the classic farmer is gone; old saves wear Sprout.
	look = {"outfit": "a" if outfit == "classic" else outfit, "gender": gender}
	look_changed.emit()


## A new coat for the vehicle you have.
func repaint_vehicle(paint: int) -> bool:
	if paint == truck_paint or coins < VEHICLE_REPAINT:
		return false
	add_coins(-VEHICLE_REPAINT)
	truck_paint = clampi(paint, 0, VEHICLE_PAINTS.size() - 1)
	cargo_changed.emit()
	return true


func buy_van() -> bool:
	return buy_vehicle("van")


## Things the machine depot buys back at half price: [id, what you get].
func sell_back_offers() -> Array:
	var out := []
	if has_trailer():
		out.append(["trailer", int(TRUCK_UPGRADES[1].price) * TRADE_BACK / 100])
	for id in PLACEABLES:
		if count(id) > 0:
			out.append([id, int(ITEMS[id].buy) * TRADE_BACK / 100])
	return out


func sell_back(id: String) -> bool:
	if id == "trailer":
		if not has_trailer():
			return false
		if cargo_used() > int(TRUCK_UPGRADES[0].cap):
			toast.emit("Unload the truck a bit first: without the trailer it holds %d" % int(TRUCK_UPGRADES[0].cap), "truck")
			return false
		truck_capacity = int(TRUCK_UPGRADES[0].cap) + rack_bonus()
		add_coins(int(TRUCK_UPGRADES[1].price) * TRADE_BACK / 100)
		cargo_changed.emit()
		return true
	if id in PLACEABLES and count(id) > 0:
		remove_item(id, 1)
		add_coins(int(ITEMS[id].buy) * TRADE_BACK / 100)
		hotbar_changed.emit(selected_slot)
		return true
	return false


func buy_tool_upgrade(id: String) -> bool:
	var up := next_tool_upgrade(id)
	if up.is_empty():
		return false
	var price: int = up.price
	if coins < price:
		return false
	add_coins(-price)
	tools_up[id] = tool_level(id) + 1
	hotbar_changed.emit(selected_slot)
	return true


# ---------- truck cargo ----------
func cargo_count(id: String) -> int:
	return int(cargo.get(id, 0))


## build-9g (Marlon): room in the truck goes by the size of the thing. How many share one space
## (everything else takes one each). Seeds ride in sacks of 10, and a part-filled sack takes a
## whole space. Only the truck counts this way. (Draft numbers: check in the balance pass, with
## how seeds count in the bag at home.)
const SEED_SACK := 10
const PER_SPACE := {"glass": 4, "sapling": 4, "lumber": 2, "planks": 2, "stone": 2, "fuel": 2, "fertilizer": 2, "sprinkler": 2, "sprinkler_q": 2}


static func per_space(id: String) -> int:
	return SEED_SACK if id.begins_with("seed_") else int(PER_SPACE.get(id, 1))


## Truck spaces n of a thing take.
static func spaces(id: String, n: int) -> int:
	return ceili(float(n) / per_space(id))


func cargo_used() -> int:
	var n := 0
	for k in cargo:
		n += spaces(str(k), int(cargo[k]))
	return n


## How many more of a thing fit in the truck, with `extra` (id -> how many) going in as well.
func cargo_room(id: String, extra := {}) -> int:
	var others := 0
	for k in cargo:
		if k != id:
			others += spaces(str(k), int(cargo[k]) + int(extra.get(k, 0)))
	for k in extra:
		if k != id and not cargo.has(k):
			others += spaces(str(k), int(extra[k]))
	return maxi(0, (truck_capacity - others) * per_space(id) - cargo_count(id))


func cargo_free() -> int:
	return truck_capacity - cargo_used()


## Moves up to n items basket -> truck. Returns how many moved.
func load_cargo(id: String, n: int) -> int:
	n = mini(n, mini(count(id), cargo_room(id)))
	if n <= 0:
		return 0
	remove_item(id, n)
	cargo[id] = cargo_count(id) + n
	cargo_changed.emit()
	chore_event("load", n)
	return n


func unload_cargo(id: String, n: int) -> int:
	n = mini(n, cargo_count(id))
	if n <= 0:
		return 0
	var why := can_carry(id, 1)
	if why != "":
		toast.emit(why, "wheelbarrow")
		return 0
	n = mini(n, carry_limit(id))
	cargo[id] = cargo_count(id) - n
	if cargo[id] == 0:
		cargo.erase(id)
	add_item(id, n)
	cargo_changed.emit()
	return n


# ---------- build-9h: the market screen ----------
## What the market pays today (build-9i: a few things pay more or less than usual each day).
func sell_price(id: String) -> int:
	var usual := int(ITEMS.get(id, {}).get("sell", 0))
	var tr := price_trend(id)
	return usual if tr == 0 or usual <= 0 else maxi(1, roundi(usual * (1.0 + PRICE_SWING * tr)))


## 1 = pays more than usual today, -1 = less, 0 = the usual.
func price_trend(id: String) -> int:
	return int(price_moves(day).get(id, 0))


## Marlon (Dec 25): small daily changes, shown the day before. Two or three things a day, 20% up or
## down. Worked out from the farm's own number and the day, so reloading a save can't change
## them. Kept smaller than the DLC stall's supply and demand. (Balance pass: PRICE_SWING.)
const PRICE_SWING := 0.2
var price_seed := 0
var _moves := {} # "seed/day" -> {item: 1 or -1}


func price_moves(d: int) -> Dictionary:
	var key := "%d/%d/%d" % [price_seed, d, season_days]
	if _moves.has(key):
		return _moves[key]
	if _moves.size() > 40:
		_moves.clear()
	var pool: Array = CROP_ITEMS.filter(func(it): return in_season(crop_of(it), season(d)))
	if pool.size() < 5: # winter: what's in store
		pool = ["turnip", "potato", "corn", "wheat", "rice", "pumpkin"]
	pool = pool + ["egg", "milk"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out := {}
	var n := rng.randi_range(2, 3)
	var dir := 1 if rng.randf() < 0.5 else -1
	for i in n:
		var it: String = pool[rng.randi() % pool.size()]
		pool.erase(it)
		out[it] = dir
		dir = -dir # one up, one down, so a day is never all good or all bad
	_moves[key] = out
	return out


## "Turnips pay 42 today, not 35. Pumpkins pay 96, not 120. Tomorrow: soybeans up, eggs down."
func price_line() -> String:
	var now := PackedStringArray()
	var today := price_moves(day)
	for it in today:
		now.append("%s %d%s, not %d" % [many_name(it).capitalize() if now.is_empty() else many_name(it), sell_price(it), " today" if now.is_empty() else "", int(ITEMS[it].sell)])
	var next := PackedStringArray()
	var tom := price_moves(day + 1)
	for it in tom:
		next.append("%s %s" % [many_name(it), "up" if int(tom[it]) > 0 else "down"])
	return "%s. Tomorrow: %s." % [", ".join(now), ", ".join(next)]


## "turnips", "corn", "eggs": what you'd call a pile of it.
static func many_name(id: String) -> String:
	var nm := str(ITEMS[id].name).to_lower()
	if id in ["corn", "wheat", "rice", "barley", "canola", "milk"] or nm.ends_with("s"):
		return nm
	return nm + ("es" if nm.ends_with("o") else "s")


## Things you never want Sell everything to take (saved): item id -> true.
var market_keep := {}


func is_kept(id: String) -> bool:
	return market_keep.has(id)


func toggle_kept(id: String) -> void:
	if market_keep.has(id):
		market_keep.erase(id)
	else:
		market_keep[id] = true


## Who asked for this: [[name, how many], ...] (Hana and the neighbours).
func asked_for(id: String) -> Array:
	var out := []
	var hr: Dictionary = hana.get("request", {})
	if str(hr.get("item", "")) == id:
		out.append(["Hana", int(hr.n)])
	for v in VILLAGERS:
		var r: Dictionary = village.get(v, {}).get("request", {})
		if str(r.get("item", "")) == id:
			out.append([str(VILLAGERS[v].name), int(r.n)])
	return out


## How many of these in the truck are spoken for (less what you're carrying already).
func hold_back(id: String) -> int:
	var n := 0
	for a in asked_for(id):
		n += int(a[1])
	return clampi(n - count(id), 0, cargo_count(id))


## Market: sell n of a cargo item. Returns coins earned.
func sell_cargo(id: String, n: int) -> int:
	n = mini(n, cargo_count(id))
	var price := sell_price(id)
	if n <= 0 or price <= 0:
		return 0
	cargo[id] = cargo_count(id) - n
	if cargo[id] == 0:
		cargo.erase(id)
	add_coins(price * n)
	cargo_changed.emit()
	_log_shipped(id, n, price * n)
	return price * n


# ---------- shipping log ----------
## Milestones: [id, title, what to do, reward coins].
const MILESTONES := [
	["first", "First sale", "Sell anything at the market", 100],
	["hundred", "Market regular", "Sell 100 things", 500],
	["every_crop", "A bit of everything", "Sell each of the 8 crops at least once", 1000],
	["maker", "Home-made", "Sell 10 jars, flour or cheese", 800],
	["earn_10k", "Good year", "Earn 10,000 coins at the market", 2000],
	["earn_50k", "Farm legend", "Earn 50,000 coins at the market", 5000],
]
const CROP_ITEMS := ["turnip", "carrot", "potato", "tomato", "corn", "melon", "wheat", "pumpkin", "rice", "barley", "oats", "soybeans", "sunflower", "canola"]


func shipped_total() -> int:
	var n := 0
	for k in shipped:
		n += int(shipped[k])
	return n


## [progress, goal] toward a milestone.
func milestone_progress(id: String) -> Array:
	match id:
		"first": return [mini(shipped_total(), 1), 1]
		"hundred": return [mini(shipped_total(), 100), 100]
		"every_crop": return [CROP_ITEMS.filter(func(c): return shipped.has(c)).size(), CROP_ITEMS.size()]
		"maker":
			var m := 0
			for k in shipped:
				if str(k).begins_with("jar_") or str(k).begins_with("smoked_") or k in ["flour", "cheese", "wool", "duck_egg", "butter", "oil", "honey", "cider", "cloth", "bread", "apple_pie", "pastries", "cake", "honey_cake"]:
					m += int(shipped[k])
			return [mini(m, 10), 10]
		"earn_10k": return [mini(earned_total, 10000), 10000]
		"earn_50k": return [mini(earned_total, 50000), 50000]
	return [0, 1]


func _log_shipped(id: String, n: int, coins_got: int) -> void:
	shipped[id] = int(shipped.get(id, 0)) + n
	earned_total += coins_got
	for m in MILESTONES:
		if m[0] in milestones_done:
			continue
		var pr := milestone_progress(m[0])
		if int(pr[0]) >= int(pr[1]):
			milestones_done.append(m[0])
			add_coins(int(m[3]))
			toast.emit("Shipping log: %s! +%d coins" % [m[1], m[3]], "journal")


# ---------- the village: neighbours, their requests, festivals ----------
## Your neighbours from the village across the road. They post requests on the notice board
## by your mailbox, drop by the mailbox now and then (talk to them over the fence), and
## become friends: 10 points a heart, 10 hearts. Gifts at 3, 6 and 10 hearts.
const VILLAGERS := {
	"aiko": {"name": "Aiko", "role": "the baker", "outfit": "a", "gender": "f",
		"likes": ["wheat", "flour", "egg", "milk", "pumpkin", "bread", "butter"],
		"gifts": [{"seed_wheat": 10}, {"pancakes": 2}, {"coins": 600}],
		"lines": ["Morning! The oven's been on since five.", "Your eggs make the fluffiest cakes, you know.", "Come by the bakery sometime. I'll save you a bun."]},
	"kenji": {"name": "Kenji", "role": "the fisherman", "outfit": "b", "gender": "m",
		"likes": ["corn", "potato", "tomato", "cheese", "carrot", "honey", "cider"],
		"gifts": [{"seed_corn": 8}, {"sprinkler": 2}, {"coins": 600}],
		"lines": ["Quiet on the pond today. Just how I like it.", "A good harvest and a good catch. That's a fine week.", "If you ever want to learn to fish, you know where I am."]},
	"taro": {"name": "Taro", "role": "the schoolboy", "outfit": "d", "gender": "m",
		"likes": ["carrot", "melon", "turnip", "tomato", "egg"],
		"gifts": [{"seed_melon": 6}, {"omelette": 2}, {"coins": 600}],
		"lines": ["Hi! Is that your dog? He's SO fluffy!", "I counted twelve butterflies on the way here!", "When I grow up I'm going to have a farm too."]},
}
const HEART_PTS := 10
const VILLAGE_REQUEST_DAYS := 4
## Neighbours: id -> {"pts", "greeted" (day), "request" {item, n, reward, due}, "done", "gifts" (hearts given at)}
var village := {}


func villager(id: String) -> Dictionary:
	if not village.has(id):
		village[id] = {"pts": 0, "greeted": -1, "request": {}, "done": 0, "gifts": []}
	return village[id]


func villager_hearts(id: String) -> int:
	return int(villager(id).pts) / HEART_PTS


## The village only exists beyond a blank-canvas farm's fence (the road, the mailbox).
func has_village() -> bool:
	return is_blank()


## Something this neighbour would like that you could make now: [item, n] or [].
func _villager_pick(id: String, rng: RandomNumberGenerator) -> Array:
	var have := []
	var can := {}
	for sid in season_seeds():
		# build-8r: only crops you can still grow before their season ends (plus a day's slack).
		var c: String = ITEMS[sid].plants
		if window_days_left(c) >= crop_days(c) + 1:
			can[CROPS[c].item] = true
	if not done_piece("coop").is_empty():
		can["egg"] = true
	if not done_piece("barn").is_empty():
		can["milk"] = true
	if not done_piece("mill").is_empty():
		can["flour"] = true
	if not done_piece("press").is_empty():
		can["cheese"] = true
	for made in [["churn", "butter"], ["oven", "bread"], ["hive", "honey"], ["ciderpress", "cider"]]:
		if not done_piece(made[0]).is_empty() and (made[1] != "honey" or season() != "winter") and (made[1] != "cider" or season() == "autumn"):
			can[made[1]] = true
	for it in VILLAGERS[id].likes:
		if can.has(it):
			have.append(it)
	if have.is_empty():
		return []
	var item: String = have[rng.randi() % have.size()]
	var n := 1 if int(ITEMS[item].sell) >= 100 else rng.randi_range(2, 4)
	return [item, n]


# ---------- build-8t: market day stall (Marlon, Dec 18-19) ----------
## Every MARKET_EVERY days you can rent a stall on the village square and sell from the truck
## at your own prices. Demand (0-100 per item) sets how keen shoppers are; selling a lot lowers
## it, and it drifts back each day. Fair prices build reputation (more shoppers, cheaper rent).
const MARKET_EVERY := 7
const MARKET_RENT := 100
const MARKET_SECONDS := 150.0
const MARKET_REQUEST_BONUS := 1.5
const MARKET_LEVELS := [
	{"name": "Plain table", "price": 0, "kinds": 6, "crowd": 1.0, "desc": ""},
	{"name": "Striped awning", "price": 600, "kinds": 6, "crowd": 1.15, "desc": "More shoppers stop by (+15%)"},
	{"name": "Bigger table", "price": 1500, "kinds": 8, "crowd": 1.15, "desc": "Put out 8 kinds"},
	{"name": "Farm-name sign", "price": 3000, "kinds": 10, "crowd": 1.35, "desc": "10 kinds, and shoppers know your farm (+35% shoppers)"},
]
const MARKET_DEFAULT := {"rep": 20.0, "level": 0, "demand": {}, "request": {}, "visits": 0, "done_day": 0}
var market := MARKET_DEFAULT.duplicate(true)
## build-8u: inside the house: {"placed": [{id, x, z, r}], "stock": {id: n}}.
var interior := {"placed": [], "stock": {}}


func is_market_day(d: int = -1) -> bool:
	if not dlc:
		return false
	var ds := day_of_season(d)
	return ds % MARKET_EVERY == 0 or (season_days < MARKET_EVERY and ds == season_days)


## Days until the next market day (0 = today).
func days_to_market() -> int:
	for k in range(0, 30):
		if is_market_day(day + k):
			return k
	return -1


func market_open_today() -> bool:
	return is_market_day() and int(market.done_day) != day


func market_rent() -> int:
	return maxi(40, MARKET_RENT - int(float(market.rep) / 2.0))


func market_level() -> Dictionary:
	return MARKET_LEVELS[clampi(int(market.level), 0, MARKET_LEVELS.size() - 1)]


func market_next_level() -> Dictionary:
	var n := int(market.level) + 1
	return MARKET_LEVELS[n] if n < MARKET_LEVELS.size() else {}


func market_upgrade() -> bool:
	var nx := market_next_level()
	if nx.is_empty() or coins < int(nx.price):
		return false
	add_coins(-int(nx.price))
	market.level = int(market.level) + 1
	return true


## Out-of-season produce is rare (90), the season's festival favourites popular (85), the rest 65.
func market_base_demand(id: String) -> int:
	var c := crop_of(id)
	if c != "" and not in_season(c):
		return 90
	if id in festival().favor:
		return 85
	return 65


func market_demand(id: String) -> int:
	return int(market.demand.get(id, market_base_demand(id)))


## Each morning demand drifts 10 back toward normal.
func market_new_day() -> void:
	for id in market.demand.keys():
		var b := market_base_demand(id)
		var v := int(market.demand[id])
		v = mini(b, v + 10) if v < b else maxi(b, v - 10)
		if v == b:
			market.demand.erase(id)
		else:
			market.demand[id] = v


func market_price(id: String, f: float) -> int:
	return maxi(1, roundi(int(ITEMS.get(id, {}).get("sell", 0)) * f))


## Chance a shopper who likes it buys at price factor f: cheaper and hotter sell better.
func market_buy_chance(id: String, f: float) -> float:
	return clampf(market_demand(id) / 100.0 * clampf(1.25 - 0.5 * f, 0.05, 1.0), 0.02, 0.98)


## Sell n from the truck at factor f. Returns coins. Lowers demand; fair prices add reputation.
func market_sell(id: String, n: int, f: float) -> int:
	n = mini(n, cargo_count(id))
	if n <= 0:
		return 0
	var got := market_price(id, f) * n
	cargo[id] = cargo_count(id) - n
	if cargo[id] <= 0:
		cargo.erase(id)
	add_coins(got)
	cargo_changed.emit()
	_log_shipped(id, n, got)
	market.demand[id] = maxi(5, market_demand(id) - 4 * n)
	var r := float(market.rep)
	if f <= 1.2:
		r += 0.4 * n
	elif f >= 1.6:
		r -= 0.5 * n
	market.rep = clampf(r, 0.0, 100.0)
	return got


## After a market day: count it, and a neighbour may ask for something next time.
func market_finish(rng: RandomNumberGenerator) -> Dictionary:
	market.visits = int(market.visits) + 1
	market.done_day = day
	market.request = {}
	var items: Array = []
	for sid in season_seeds():
		items.append(CROPS[ITEMS[sid].plants].item)
	if not done_piece("coop").is_empty():
		items.append("egg")
	if not done_piece("barn").is_empty():
		items.append("milk")
	if items.is_empty() or rng.randf() > 0.7:
		return {}
	var who: Array = VILLAGERS.keys()
	var id: String = who[rng.randi() % who.size()]
	market.request = {"who": str(VILLAGERS[id].name), "item": items[rng.randi() % items.size()], "n": rng.randi_range(3, 6)}
	return market.request


## build-8r: the crop an item comes from ("" if none).
func crop_of(item: String) -> String:
	for c in CROPS:
		if c != "withered" and CROPS[c].get("item", "") == item:
			return c
	return ""


## build-8r: can this request still be met by its due day? You have enough, or enough of the
## crop is growing (plot) and ripens in time, or there's still time to plant and grow it.
## Animal and machine goods always count as possible.
func request_possible(r: Dictionary, plot = null) -> bool:
	if r.is_empty():
		return true
	var need := int(r.n) - count(str(r.item))
	if need <= 0:
		return true
	var c := crop_of(str(r.item))
	if c == "":
		return true
	var left := int(r.due) - day
	if plot:
		for t in plot.tiles:
			var d: Dictionary = plot.tiles[t]
			if d.crop == c:
				var togo := maxi(0, crop_days(c) - int(d.age))
				if togo <= left and (togo <= window_days_left(c) or plot.in_greenhouse(t)):
					need -= 1
		if need <= 0:
			return true
	return in_season(c) and crop_days(c) <= mini(left, window_days_left(c))


## Each morning, neighbours without a request may post one on the notice board.
func village_morning(rng: RandomNumberGenerator) -> Array:
	var posted := []
	if not has_village():
		return posted
	for id in VILLAGERS:
		var v := villager(id)
		var r: Dictionary = v.request
		if not r.is_empty() and day > int(r.due):
			v.request = {}
			r = {}
		if r.is_empty() and rng.randf() < 0.45:
			var pk := _villager_pick(id, rng)
			if not pk.is_empty():
				# build-8r: a crop gets long enough to grow it (its days + 2), within its season.
				var days := VILLAGE_REQUEST_DAYS
				var c := crop_of(pk[0])
				if c != "":
					days = maxi(days, mini(crop_days(c) + 2, window_days_left(c)))
				v.request = {"item": pk[0], "n": pk[1], "reward": request_reward(pk[0], pk[1]), "due": day + days}
				posted.append(id)
	return posted


## Add friendship points; returns the gifts this unlocked ([{item: n}]).
func befriend(id: String, pts: int) -> Array:
	var v := villager(id)
	var before := villager_hearts(id)
	v.pts = mini(10 * HEART_PTS, int(v.pts) + pts)
	var after := villager_hearts(id)
	var got := []
	for k in [3, 6, 10].size():
		var h: int = [3, 6, 10][k]
		if before < h and after >= h and not h in v.gifts:
			v.gifts.append(h)
			var g: Dictionary = VILLAGERS[id].gifts[k]
			for item in g:
				if item == "coins":
					add_coins(int(g[item]))
				else:
					add_item(item, int(g[item]))
			got.append(g)
	return got


## Hand a neighbour what they asked for (from what you carry). Returns coins paid (0 = can't).
func deliver_village(id: String) -> int:
	var v := villager(id)
	var r: Dictionary = v.request
	if r.is_empty() or count(r.item) < int(r.n):
		return 0
	remove_item(r.item, int(r.n))
	var pay := int(r.reward)
	add_coins(pay)
	v.done = int(v.done) + 1
	v.request = {}
	var gifts := befriend(id, HEART_PTS)
	for g in gifts:
		toast.emit("%s gave you %s" % [VILLAGERS[id].name, gift_text(g)], "heart")
	return pay


func gift_text(g: Dictionary) -> String:
	var parts := PackedStringArray()
	for item in g:
		parts.append("%d coins" % int(g[item]) if item == "coins" else count_text(item, int(g[item])))
	return ", ".join(parts)


## Say hello (once a day): a little friendship.
func greet_villager(id: String) -> bool:
	var v := villager(id)
	if int(v.greeted) == day:
		return false
	v.greeted = day
	for g in befriend(id, 2):
		toast.emit("%s gave you %s" % [VILLAGERS[id].name, gift_text(g)], "heart")
	return true


# Festivals: one a season. Bring a basket to the mailbox on the day (6 am to 6 pm).
const FESTIVALS := {
	"spring": {"name": "Blossom Day", "favor": ["turnip", "carrot", "potato", "egg"],
		"blurb": "The village celebrates the cherry blossom. Bring a basket of your best spring produce."},
	"summer": {"name": "Firefly Festival", "favor": ["tomato", "melon", "corn", "milk", "honey"],
		"blurb": "Lanterns on the lane and fireworks after dark. Bring a basket of summer produce."},
	"autumn": {"name": "Harvest Fair", "favor": ["pumpkin", "wheat", "corn", "flour", "cider", "apple_pie", "bread"],
		"blurb": "The biggest day of the year: who has the finest harvest? Bring your best basket."},
	"winter": {"name": "Lantern Night", "favor": ["cheese", "flour", "egg", "milk", "honey_cake", "cake", "butter"],
		"blurb": "Paper lanterns light the snowy lane. Bring a basket of good things for the winter feast."},
}
const FESTIVAL_PRIZES := [[800, "gold", 500], [400, "silver", 250], [150, "bronze", 100]] # score, ribbon, coins
const FESTIVAL_BASKET := 10
var ribbons := [] # [{"fest", "year", "ribbon"}]
var festival_entered := "" # "<year>-<season>" when you've entered this season's


## Which day of the season the festival is on.
func festival_day() -> int:
	return maxi(2, season_days * 2 / 3)


func is_festival_day(d: int = -1) -> bool:
	return has_village() and day_of_season(d) == festival_day()


func festival() -> Dictionary:
	return FESTIVALS[season()]


func festival_key() -> String:
	return "%d-%s" % [year(), season()]


## Days until this season's festival (negative once it's passed).
func days_to_festival() -> int:
	return festival_day() - day_of_season()


## Score a basket (item -> n): what it would sell for, favourites of the season count double.
func basket_score(basket: Dictionary) -> int:
	var sc := 0
	for id in basket:
		var v: int = int(ITEMS.get(id, {}).get("sell", 0)) * int(basket[id])
		if id in festival().favor or (str(id).begins_with("jar_") and "jar" in festival().favor):
			v *= 2
		sc += v
	# A little bonus for variety.
	return int(sc * (1.0 + 0.1 * maxi(0, basket.size() - 1)))


## Enter a basket from what you carry. Returns {"score", "ribbon", "coins"} or {} if you can't.
func enter_festival(basket: Dictionary) -> Dictionary:
	if not is_festival_day() or festival_entered == festival_key() or hour() >= 18.0 or hour() < 6.0:
		return {}
	var n := 0
	for id in basket:
		if count(id) < int(basket[id]):
			return {}
		n += int(basket[id])
	if n == 0 or n > FESTIVAL_BASKET:
		return {}
	for id in basket:
		remove_item(id, int(basket[id]))
	festival_entered = festival_key()
	var sc := basket_score(basket)
	var res := {"score": sc, "ribbon": "", "coins": 0}
	for pz in FESTIVAL_PRIZES:
		if sc >= int(pz[0]):
			res.ribbon = pz[1]
			res.coins = pz[2]
			break
	if res.coins > 0:
		add_coins(int(res.coins))
		ribbons.append({"fest": festival().name, "year": year(), "ribbon": res.ribbon})
	for id in VILLAGERS:
		befriend(id, 5)
	return res


# ---------- Hana's requests ----------
const REQUEST_HEARTS := 20 # she starts asking at 2 hearts
const REQUEST_DAYS := 3


## Something Hana would like that you could make right now: [item, how many].
func pick_request() -> Array:
	var pool := []
	for sid in season_seeds():
		var crop: String = ITEMS[sid].plants
		pool.append([CROPS[crop].item, 3 if int(ITEMS[CROPS[crop].item].sell) < 100 else 1])
	if not done_piece("coop").is_empty():
		pool.append(["egg", 4])
	if not done_piece("barn").is_empty():
		pool.append(["milk", 2])
	for k in MACHINES:
		if not done_piece(k).is_empty():
			match k:
				"mill": pool.append(["flour", 2])
				"press": pool.append(["cheese", 1])
				"churn": pool.append(["butter", 1])
				"oven": pool.append(["bread", 1])
				"preserves":
					for sid in season_seeds():
						if ITEMS[sid].plants in MACHINES.preserves["in"]:
							pool.append(["jar_" + str(ITEMS[sid].plants), 1])
							break
	if pool.is_empty():
		return []
	return pool[(day * 7 + int(hana.done) * 3) % pool.size()]


## "3 turnips", "2 bottles of milk", "1 jar of melon jam" (lower case).
func count_text(id: String, n: int) -> String:
	var nm := item_name(id).to_lower()
	if id.begins_with("jar_"):
		return "%d jar%s of %s" % [n, "" if n == 1 else "s", nm]
	var special := {"milk": ["bottle of milk", "bottles of milk"], "flour": ["bag of flour", "bags of flour"],
		"cheese": ["round of cheese", "rounds of cheese"], "corn": ["ear of corn", "ears of corn"],
		"wheat": ["bundle of wheat", "bundles of wheat"], "tomato": ["tomato", "tomatoes"], "potato": ["potato", "potatoes"],
		"rice": ["sack of rice", "sacks of rice"], "barley": ["bundle of barley", "bundles of barley"], "oats": ["bundle of oats", "bundles of oats"],
		"butter": ["pat of butter", "pats of butter"], "oil": ["bottle of oil", "bottles of oil"], "honey": ["jar of honey", "jars of honey"],
		"cider": ["bottle of cider", "bottles of cider"], "bread": ["loaf of bread", "loaves of bread"], "cloth": ["roll of cloth", "rolls of cloth"],
		"soybeans": ["basket of soybeans", "baskets of soybeans"], "canola": ["sack of canola", "sacks of canola"]}
	if special.has(id):
		return "%d %s" % [n, special[id][0 if n == 1 else 1]]
	if id in ["lumber", "stone", "glass", "planks", "hay", "wool", "fibre", "fertilizer"] or nm.ends_with("s"):
		return "%d %s" % [n, nm]
	return "%d %s%s" % [n, nm, "" if n == 1 else "s"]


func request_reward(item: String, n: int) -> int:
	return int(round(int(ITEMS[item].sell) * n * 1.5 / 10.0)) * 10 + 50


## Hand over what she asked for (from what you carry). Returns the coins she paid (0 = can't).
func deliver_request() -> int:
	var r: Dictionary = hana.get("request", {})
	if r.is_empty() or count(r.item) < int(r.n):
		return 0
	remove_item(r.item, int(r.n))
	var pay := int(r.reward)
	add_coins(pay)
	hana.hearts = mini(50, int(hana.hearts) + 5)
	hana.done = int(hana.get("done", 0)) + 1
	hana.request = {}
	return pay


## Market: buy n of a shop item into the truck. Returns how many were bought.
func buy_to_cargo(id: String, n: int) -> int:
	var price: int = ITEMS.get(id, {}).get("buy", 0)
	if price <= 0:
		return 0
	n = mini(n, mini(cargo_room(id), coins / price))
	if n <= 0:
		return 0
	add_coins(-price * n)
	cargo[id] = cargo_count(id) + n
	cargo_changed.emit()
	return n


## Arriving home: light purchases (seeds) move into the inventory; heavy ones stay in the truck.
func unload_purchases() -> Dictionary:
	var moved := {}
	for id in cargo.keys():
		if not id in PRODUCE and not id in HEAVY:
			moved[id] = cargo[id]
			add_item(id, cargo[id])
			cargo.erase(id)
	if not moved.is_empty():
		cargo_changed.emit()
	return moved


func market_open_reason() -> String:
	if minutes < MARKET_OPEN - travel_minutes():
		return "The market opens at %s" % time_text(MARKET_OPEN)
	if minutes + travel_minutes() > MARKET_CLOSE:
		return "Too late, the market closes at %s" % time_text(MARKET_CLOSE)
	return ""


# ---------- hotbar ----------
## Tools plus this season's seed packets.
func hotbar() -> Array:
	var items := _hotbar_items()
	if hotbar_order.is_empty():
		return items
	# build-9a (tester): your own order; anything new goes at the end.
	var out := []
	for k in hotbar_order:
		for id in items:
			if _slot_key_of(id) == k and not id in out:
				out.append(id)
	for id in items:
		if not id in out:
			out.append(id)
	return out


## build-9a: the order you dragged the hotbar into (item ids; "#garden" / "#field" for the seed
## slots, which hold a different seed from day to day). Empty = the usual order.
var hotbar_order: Array = []


static func _slot_key_of(id: String) -> String:
	return "#" + seed_group(id) if ITEMS.get(id, {}).has("plants") else id


## Drag slot `from` to where slot `to` is. What's in your hand stays in your hand.
func move_slot(from: int, to: int) -> void:
	var bar := hotbar()
	if from == to or from < 0 or to < 0 or from >= bar.size() or to >= bar.size():
		return
	var held := selected_item()
	var keys := bar.map(func(id): return _slot_key_of(id))
	var old := hotbar_order.duplicate()
	var k: String = keys.pop_at(from)
	keys.insert(to, k)
	# Things that aren't on the bar right now (a meal you've run out of) keep their place.
	for i in old.size():
		if not old[i] in keys:
			keys.insert(keys.find(old[i - 1]) + 1 if i > 0 else 0, old[i])
	hotbar_order = keys
	selected_slot = hotbar().find(held) if held != "" else -1
	hotbar_changed.emit(selected_slot)


func reset_hotbar() -> void:
	var held := selected_item()
	hotbar_order = []
	selected_slot = hotbar().find(held) if held != "" else -1
	hotbar_changed.emit(selected_slot)


func _hotbar_items() -> Array:
	return TOOLS + hotbar_seed_slots() + PLACEABLES.filter(func(id): return count(id) > 0) \
		+ MEALS.keys().filter(func(id): return count(id) > 0) + (CLEAR_TOOLS if is_blank() else ["shovel"]) \
		+ (["rod"] if has_rod else []) + (["sapling"] if count("sapling") > 0 and is_blank() else [])


func buy_kitchen() -> bool:
	if kitchen or house_level() < 3 or coins < int(KITCHEN.price):
		return false
	add_coins(-int(KITCHEN.price))
	kitchen = true
	return true


func can_cook(id: String) -> bool:
	return kitchen and (MEALS[id].needs as Dictionary).keys().all(func(k): return have_for(k) >= int(MEALS[id].needs[k]))


## How many you're carrying for a recipe ("smoked" = any smoked fish).
func have_for(k: String) -> int:
	if k != "smoked":
		return count(k)
	var n := 0
	for f in FISH:
		n += count("smoked_" + f)
	return n


func cook(id: String) -> bool:
	if not can_cook(id):
		return false
	for k in MEALS[id].needs:
		var n := int(MEALS[id].needs[k])
		if k == "smoked": # the cheapest ones first
			var list: Array = FISH.keys()
			list.sort_custom(func(a, b): return int(ITEMS["smoked_" + a].sell) < int(ITEMS["smoked_" + b].sell))
			for f in list:
				var m := mini(n, count("smoked_" + f))
				if m > 0:
					remove_item("smoked_" + f, m)
					n -= m
			continue
		remove_item(k, n)
	add_item(id, 1)
	advance_minutes(COOK_MINUTES)
	hotbar_changed.emit(selected_slot)
	return true


## Eat a meal: energy back (up to your max). Returns the energy gained (0 = didn't eat).
func eat(id: String) -> int:
	if not MEALS.has(id) or count(id) <= 0 or energy >= max_energy():
		return 0
	var gain := mini(int(MEALS[id].energy), max_energy() - energy)
	remove_item(id, 1)
	energy += gain
	energy_changed.emit(energy, max_energy())
	if count(id) == 0:
		hotbar_changed.emit(selected_slot)
	return gain


static func is_tool(id: String) -> bool:
	return id in TOOLS or id in CLEAR_TOOLS


## The market sells this season's seeds, and hay all year.
func shop_items() -> Array:
	return (SEEDS.duplicate() if has_greenhouse() else season_seeds()) + ["hay"]


func has_greenhouse() -> bool:
	return is_blank() and not done_piece("greenhouse").is_empty()


## The greenhouse unlocks in autumn of year 1 (any time after that).
func greenhouse_unlocked() -> bool:
	return year() > 1 or season_index() >= 2


## Seeds on the hotbar: this season's, plus any others you own if you have a greenhouse.
func hotbar_seeds() -> Array:
	var out := season_seeds().filter(func(id): return not id in EXTRA_FIELD_SEEDS or count(id) > 0)
	if has_greenhouse():
		for id in SEEDS:
			if not id in out and count(id) > 0:
				out.append(id)
	return out


# ---------- build-8f: seed groups ----------
## The hotbar shows one slot per seed group (garden seeds, big-field seeds) holding the seed
## you last picked; clicking the selected slot again opens a picker, pressing its key again
## cycles. The groups follow the two kinds of field (7j).
const SEED_GROUPS := ["garden", "field"]
## build-8f+: chance that harvesting a crop also gives one of its seeds.
const SEED_DROP_CHANCE := 0.05
var seed_pick := {"garden": "", "field": ""}


static func seed_group(id: String) -> String:
	return "field" if ITEMS.get(id, {}).get("plants", "") in FIELD_CROPS else "garden"


## The seeds that live in a group's slot (in season, or any you own with a greenhouse).
func seed_group_items(g: String) -> Array:
	return hotbar_seeds().filter(func(id): return seed_group(id) == g)


func hotbar_seed_slots() -> Array:
	var out := []
	for g in SEED_GROUPS:
		var items := seed_group_items(g)
		if items.is_empty():
			continue
		var pick: String = seed_pick.get(g, "")
		if not pick in items:
			pick = items[0]
			for id in items:
				if count(id) > 0:
					pick = id
					break
		out.append(pick)
	return out


## Put this seed in its group's slot and take it in hand.
func pick_seed(id: String) -> void:
	seed_pick[seed_group(id)] = id
	selected_slot = hotbar().find(id)
	hotbar_changed.emit(selected_slot)


## Select any item, seeds included (a seed first goes into its group's slot).
func select_item(id: String) -> void:
	if ITEMS.get(id, {}).has("plants"):
		pick_seed(id)
	else:
		select_slot(hotbar().find(id))


## The next seed in the slot's group (for pressing its key again).
func cycle_seed(slot: int) -> void:
	var items := seed_group_items(seed_group(hotbar()[slot]))
	pick_seed(items[(items.find(hotbar()[slot]) + 1) % items.size()])


## The item in your hand ("" when nothing is selected: clicks then just walk and harvest).
func selected_item() -> String:
	var hb := hotbar()
	if selected_slot < 0:
		return ""
	return hb[clampi(selected_slot, 0, hb.size() - 1)]


## Pick a slot, or put it away if it's already in your hand.
func toggle_slot(i: int, from_key := false) -> void:
	# build-8f: a seed slot with more than one seed in its group picks instead of putting away.
	if i == selected_slot and i < hotbar().size() and ITEMS.get(hotbar()[i], {}).has("plants") \
			and seed_group_items(seed_group(hotbar()[i])).size() > 1:
		if from_key:
			cycle_seed(i)
		else:
			seed_picker.emit(i)
		return
	if i == selected_slot:
		selected_slot = -1
		hotbar_changed.emit(selected_slot)
	else:
		select_slot(i)


## Put away whatever is in your hand (right-click, or tap its slot again).
func put_away() -> void:
	if selected_slot < 0:
		return
	selected_slot = -1
	hotbar_changed.emit(selected_slot)


func select_slot(i: int) -> void:
	selected_slot = wrapi(i, 0, hotbar().size())
	hotbar_changed.emit(selected_slot)


func slot_count(i: int) -> int:
	var id: String = hotbar()[i]
	if id == "can" and can_needs_water():
		return can_water # how much water is left
	return -1 if is_tool(id) or id == "rod" else count(id) # (build-8m: the rod has no count)


# ---------- chores ----------
func _new_chores() -> void:
	chores.clear()
	chores_rewarded = false
	var kinds: Array
	if day == 1:
		kinds = ["till", "plant", "water"]
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = day * 7919
		kinds = CHORE_POOL.keys()
		if day < 3:
			kinds = kinds.filter(func(k): return not k in ["eggs", "milk"])
		if animals.is_empty():
			kinds = kinds.filter(func(k): return not k in ["feed", "water_trough", "eggs", "milk", "pet"])
		if season() == "winter":
			kinds = kinds.filter(func(k): return not k in ["till", "plant", "water", "harvest"])
		if is_wet():
			kinds = kinds.filter(func(k): return k != "water")
		for i in range(kinds.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = tmp
		kinds = kinds.slice(0, 3)
	for k in kinds:
		var r: Array = CHORE_POOL[k].n
		var target: int = r[0] if day == 1 else r[0] + (day * 3) % (r[1] - r[0] + 1)
		chores.append({"kind": k, "target": target, "progress": 0, "paid": false})
	chores_changed.emit()


func chore_text(c: Dictionary) -> String:
	var t: String = CHORE_POOL[c.kind].text
	return t % c.target if "%d" in t else t


func chore_event(kind: String, n: int = 1) -> void:
	action_done.emit(kind, n)
	var changed := false
	for c in chores:
		if c.kind == kind and c.progress < c.target:
			c.progress = mini(c.target, c.progress + n)
			changed = true
			if c.progress >= c.target and not c.get("paid", false):
				c["paid"] = true
				add_coins(chore_reward(c))
				toast.emit("Chore done: %s  +%d" % [chore_text(c), chore_reward(c)], "coin")
	if not changed:
		return
	chores_changed.emit()
	if not chores_rewarded and chores.all(func(c): return c.progress >= c.target):
		chores_rewarded = true
		add_coins(CHORE_REWARD)
		toast.emit("All three chores done! Bonus +%d" % CHORE_REWARD, "coin")


# ---------- save / load ----------
func _pen_state_out() -> Dictionary:
	var out := {}
	for k in pen_keys():
		var st := pen(k)
		out[k] = {"hay": int(st.hay), "water": int(st.water), "eggs": int(st.eggs)}
	return out


func to_dict(plot_data: Dictionary) -> Dictionary:
	return {
		"version": SAVE_VERSION, "day": day, "minutes": minutes, "energy": energy, "rested_day": rested_day, "plant_half": plant_half, "piles": piles, "farm_name": farm_name, "coins": coins,
		"inventory": inventory, "cargo": cargo, "truck_capacity": truck_capacity, "truck_kind": truck_kind, "truck_paint": truck_paint, "look": look, "pet": pet, "tractor": tractor,
		"selected_slot": selected_slot, "chores": chores, "chores_rewarded": chores_rewarded,
		"animals": animals, "pen_state": _pen_state_out(), "barrow": barrow,
		"hana": hana, "village": village, "ribbons": ribbons, "festival_entered": festival_entered, "tutorial": tutorial_step, "shed": shed, "shed_level": shed_level, "granary": granary, "silo_hay": silo_hay, "season_days": season_days, "tools_up": tools_up, "barrow_tray": barrow_tray, "big_bed": big_bed, "has_rod": has_rod, "fish_caught": fish_caught, "stall": stall, "market": market, "interior": interior, "stall_today": stall_today, "truck_style": truck_style, "diary": diary, "diary_start": diary_start, "can_water": can_water, "kitchen": kitchen, "shipped": shipped, "earned_total": earned_total, "milestones": milestones_done,
		"weather": weather, "weather_tomorrow": weather_tomorrow,
		"farm_mode": farm_mode, "layout": layout, "market_keep": market_keep.keys(), "price_seed": price_seed, "hotbar_order": hotbar_order,
		"plot": plot_data,
	}


## build-8p: only Save game / Save as… / Save & quit write the slot's own file (manual = true).
## Everything else (sleeping, closing a window, the X button) writes the slot's autosave file,
## saves/auto/<slot>.json, so it never overwrites the game you saved yourself.
func save_game(plot_data: Dictionary, manual := false) -> void:
	var path := save_path if manual else auto_path(save_path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save to %s" % path)
		return
	var d := to_dict(plot_data)
	# build-8k: the slot's name and when it was saved, for the Load list (not part of the game state).
	d["meta"] = {"name": slot_name if slot_name != "" else "My farm", "saved_at": int(Time.get_unix_time_from_system()),
		"saved_ms": int(Time.get_unix_time_from_system() * 1000.0)} # 8p: ms, to tell a save from an autosave made the same second
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


# ---------- build-8k: save slots ----------
## On launch: move an old single save into the slots folder, then use the most recent slot.
func _init_slots() -> void:
	var dir := ProjectSettings.globalize_path(SAVE_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	if FileAccess.file_exists(LEGACY_SAVE) and list_saves().is_empty():
		DirAccess.rename_absolute(ProjectSettings.globalize_path(LEGACY_SAVE), ProjectSettings.globalize_path(slot_path("my_farm")))
	var all := list_saves()
	if not all.is_empty():
		use_slot(str(all[0].slot))
	else:
		save_path = slot_path("my_farm")
		slot_name = ""


static func slot_path(slot: String) -> String:
	return SAVE_DIR + slot + ".json"


## build-8p: where a save's autosave lives: an "auto" folder beside it, same file name.
static func auto_path(p: String) -> String:
	var b := p.get_base_dir()
	if not b.ends_with("/"):
		b += "/"
	return b + "auto/" + p.get_file()


static func _saved_at(p: String) -> int:
	if not FileAccess.file_exists(p):
		return 0
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(data) == TYPE_DICTIONARY and data.has("meta"):
		return int(data.meta.get("saved_ms", int(data.meta.get("saved_at", 0)) * 1000))
	return int(FileAccess.get_modified_time(p)) * 1000


## The file Continue / load_game() would read: the newer of your save and the autosave.
func newest_save_file() -> String:
	var m := _saved_at(save_path)
	var a := _saved_at(auto_path(save_path))
	if m == 0 and a == 0:
		return ""
	return auto_path(save_path) if a > m else save_path


## Every save slot, newest first: [{"slot", "name", "day", "date", "mode", "saved_at"}].
## build-8p: each slot can have your save and an autosave. "manual"/"auto" hold
## {"date", "saved_at", "day"} for each that exists ({} if not); saved_at is the newer one.
func list_saves() -> Array:
	var out: Array = []
	var slots := {}
	for dir in [SAVE_DIR, auto_path(SAVE_DIR + "x.json").get_base_dir() + "/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for fn in d.get_files():
			if fn.ends_with(".json"):
				slots[fn.get_basename()] = true
	for slot in slots:
		var e := {"slot": slot, "name": str(slot).capitalize(), "mode": "starter", "manual": {}, "auto": {}}
		for which in ["auto", "manual"]: # manual last: its name and mode win
			var p := slot_path(slot) if which == "manual" else auto_path(slot_path(slot))
			if not FileAccess.file_exists(p):
				continue
			var data = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(data) != TYPE_DICTIONARY:
				continue
			var meta: Dictionary = data.get("meta", {})
			var dy := int(data.get("day", 1))
			var sd := maxi(1, int(data.get("season_days", season_days)))
			var sname: String = SEASONS[((dy - 1) / sd) % SEASONS.size()]
			var date := "%s %d, Year %d" % [sname.capitalize(), ((dy - 1) % sd) + 1, (dy - 1) / (sd * SEASONS.size()) + 1]
			var sat := int(meta.get("saved_at", FileAccess.get_modified_time(p)))
			e[which] = {"date": date, "day": dy, "saved_at": sat, "ms": int(meta.get("saved_ms", sat * 1000))}
			e.name = str(meta.get("name", e.name))
			e.mode = str(data.get("farm_mode", "starter"))
		if e.manual.is_empty() and e.auto.is_empty():
			continue
		# The newest of the two, for sorting and the old single-line fields.
		var top: Dictionary = e.auto if e.manual.is_empty() or (not e.auto.is_empty() and int(e.auto.ms) > int(e.manual.ms)) else e.manual
		e["date"] = top.date
		e["day"] = top.day
		e["saved_at"] = top.saved_at
		out.append(e)
	out.sort_custom(func(a, b): return int(a.saved_at) > int(b.saved_at))
	return out


## which: "" = whichever is newer, "manual" = your save, "auto" = the autosave.
func use_slot(slot: String, which := "") -> void:
	save_path = slot_path(slot)
	load_from = "" if which == "" else (save_path if which == "manual" else auto_path(save_path))
	slot_name = ""
	for e in list_saves():
		if e.slot == slot:
			slot_name = e.name
			break


## A new, empty slot named `nm` (not saved until the next save). Returns its id.
func new_slot(nm: String) -> String:
	var base := nm.strip_edges().to_lower().replace(" ", "_")
	var clean := ""
	for ch in base:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			clean += ch
	if clean == "":
		clean = "farm"
	var slot := clean
	var n := 2
	while FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(auto_path(slot_path(slot))):
		slot = "%s_%d" % [clean, n]
		n += 1
	save_path = slot_path(slot)
	slot_name = nm.strip_edges() if nm.strip_edges() != "" else "My farm"
	return slot


func delete_slot(slot: String) -> void:
	var p := slot_path(slot)
	for f in [p, auto_path(p)]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	if save_path == p:
		var all := list_saves()
		if not all.is_empty():
			use_slot(str(all[0].slot))
		else:
			save_path = slot_path("my_farm")
			slot_name = ""


## A name for a new farm that no slot uses yet ("My farm", "My farm 2", ...).
func free_farm_name() -> String:
	var names := list_saves().map(func(e): return str(e.name))
	var nm := "My farm"
	var n := 2
	while nm in names:
		nm = "My farm %d" % n
		n += 1
	return nm


func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(auto_path(save_path))


## build-8p: "Quit without saving" goes back to the game you saved yourself: the autosave made
## since then is dropped. With no save of your own the autosave stays (it's the only copy).
func drop_autosave() -> void:
	var a := auto_path(save_path)
	if FileAccess.file_exists(save_path) and FileAccess.file_exists(a):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a))


## Returns the saved plot data ({} if there was no save).
func load_game() -> Dictionary:
	if not has_save():
		return {}
	var src := load_from if load_from != "" and FileAccess.file_exists(load_from) else newest_save_file()
	load_from = ""
	var data = JSON.parse_string(FileAccess.get_file_as_string(src))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting fresh")
		return {}
	if data.has("meta"):
		slot_name = str(data.meta.get("name", slot_name))
	day = int(data.get("day", 1))
	minutes = int(data.get("minutes", DAY_START))
	energy = int(data.get("energy", MAX_ENERGY))
	rested_day = int(data.get("rested_day", 0))
	plant_half = int(data.get("plant_half", 0))
	piles = _clean_piles(data.get("piles", []))
	_late_told = day if minutes >= LATE else 0
	coins = int(data.get("coins", 500))
	inventory = _int_dict(data.get("inventory", {}))
	cargo = _int_dict(data.get("cargo", {}))
	truck_capacity = int(data.get("truck_capacity", 30))
	price_seed = int(data.get("price_seed", 0))
	if price_seed == 0:
		price_seed = randi_range(1, 1 << 30)
	market_keep = {}
	for k in data.get("market_keep", []):
		if ITEMS.has(str(k)):
			market_keep[str(k)] = true
	truck_kind = str(data.get("truck_kind", "pickup"))
	truck_paint = int(data.get("truck_paint", 0))
	farm_name = str(data.get("farm_name", slot_name))
	var lk: Dictionary = data.get("look", {})
	look = {"outfit": str(lk.get("outfit", "a")), "gender": str(lk.get("gender", "m"))}
	if look.outfit == "classic": # build-8o: the classic farmer was removed
		look.outfit = "a"
	var pt: Dictionary = data.get("pet", {"kind": "dog", "name": PET_NAMES.dog})
	pet = {"kind": str(pt.get("kind", "dog")), "name": str(pt.get("name", PET_NAMES.get(str(pt.get("kind", "dog")), "")))}
	# build-8o: friendship (0-10 hearts), the last day you patted it and the last day it dug something up.
	for k in ["love", "pat_day", "dug_day", "pts", "fetch_day", "bowl_day"]:
		if pt.has(k):
			pet[k] = int(pt[k])
	# build-8v: collar colour and name tag.
	if pt.has("collar"):
		pet["collar"] = str(pt.collar)
	if pt.has("tag"):
		pet["tag"] = bool(pt.tag)
	tractor = data.get("tractor", {})
	if not tractor.is_empty():
		tractor.hopper = _int_dict(tractor.get("hopper", {}))
		tractor.fuel = int(tractor.get("fuel", 0))
		tractor["spread"] = int(tractor.get("spread", 0))
	hotbar_order = (data.get("hotbar_order", []) as Array).map(func(x): return str(x))
	selected_slot = clampi(int(data.get("selected_slot", 0)), -1, TOOLS.size() + SEEDS.size() + CLEAR_TOOLS.size() - 1)
	chores = []
	for c in data.get("chores", []):
		chores.append({"kind": c.kind, "target": int(c.target), "progress": int(c.progress), "paid": bool(c.get("paid", int(c.progress) >= int(c.target)))})
	chores_rewarded = bool(data.get("chores_rewarded", false))
	farm_mode = str(data.get("farm_mode", "starter"))
	layout = _clean_layout(data.get("layout", {}))
	_default_animals()
	if farm_mode == "blank":
		animals = {}
		sync_blank_animals()
	var saved_animals: Dictionary = data.get("animals", {})
	for id in saved_animals:
		if not animals.has(id) and farm_mode != "blank" and str(id).contains("_baby") and RANCH.has(str(saved_animals[id].get("kind", ""))):
			animals[id] = {"kind": str(saved_animals[id].kind), "name": str(saved_animals[id].get("name", "")), "hearts": 10, "fed": false, "petted": false, "product_ready": false}
		if animals.has(id):
			var a: Dictionary = saved_animals[id]
			if a.has("baby"):
				animals[id]["baby"] = int(a.baby)
			if (a.get("out", {}) as Dictionary).has("x"): # build-9g: a horse waiting outside its pen
				animals[id]["out"] = {"x": float(a.out.x), "z": float(a.out.z), "rot": float(a.out.get("rot", 0.0))}
			if a.has("grow"):
				animals[id]["grow"] = int(a.grow)
			if a.has("meal"):
				animals[id]["meal"] = int(a.meal)
			if farm_mode == "blank" and str(a.get("name", "")) != "": # (one that moved in from the pen keeps its name)
				animals[id].name = str(a.name)
			animals[id].hearts = int(a.get("hearts", 10))
			animals[id].fed = bool(a.get("fed", false))
			animals[id].petted = bool(a.get("petted", false))
			animals[id].product_ready = bool(a.get("product_ready", false))
	pen_state = {}
	var ps: Dictionary = data.get("pen_state", {})
	if ps.is_empty():
		# Older saves: one feeder, trough and egg pile, in the first pen.
		var keys := pen_keys()
		if not keys.is_empty():
			pen(keys[0]).hay = int(data.get("feeder", data.get("trough", 0)))
			pen(keys[0]).water = int(data.get("water", animals.size()))
			pen(keys[0]).eggs = int(data.get("eggs_waiting", 0))
	for k in ps:
		pen(str(k)).hay = int(ps[k].get("hay", 0))
		pen(str(k)).water = int(ps[k].get("water", 0))
		pen(str(k)).eggs = int(ps[k].get("eggs", 0))
	var b: Dictionary = data.get("barrow", {})
	barrow = {"held": bool(b.get("held", false)), "x": float(b.get("x", -2.9)), "z": float(b.get("z", 0.15)), "rot": float(b.get("rot", -0.5236)),
		"load": _int_dict(b.get("load", {}))}
	shed = _int_dict(data.get("shed", {}))
	shed_level = int(data.get("shed_level", 1))
	granary = _int_dict(data.get("granary", {}))
	# Older saves: sprinklers, materials or seeds that got parked in the wheelbarrow go back in the bag.
	for id in barrow.load.keys():
		if not is_carried_item(str(id)):
			inventory[id] = int(inventory.get(id, 0)) + int(barrow.load[id])
			barrow.load.erase(id)
	silo_hay = int(data.get("silo_hay", 0))
	season_days = int(data.get("season_days", DAYS_PER_SEASON))
	if not season_days in SEASON_LENGTHS:
		season_days = DAYS_PER_SEASON
	tools_up = _int_dict(data.get("tools_up", {}))
	barrow_tray = bool(data.get("barrow_tray", false))
	big_bed = bool(data.get("big_bed", false))
	has_rod = bool(data.get("has_rod", false))
	stall = _int_dict(data.get("stall", {}))
	# build-8t: market day stall.
	var mk: Dictionary = data.get("market", {})
	market = MARKET_DEFAULT.duplicate(true)
	for k in mk:
		market[k] = mk[k]
	market.level = int(market.level)
	market.done_day = int(market.done_day)
	market.visits = int(market.visits)
	market.rep = float(market.rep)
	var dm := {}
	for k in market.demand:
		dm[str(k)] = int(market.demand[k])
	market.demand = dm
	# build-8u: furniture you placed inside / stored.
	var inn: Dictionary = data.get("interior", {})
	interior = {"placed": [], "stock": {}}
	for e in inn.get("placed", []):
		interior.placed.append({"id": str(e.id), "x": float(e.x), "z": float(e.z), "r": int(e.r)})
	for k in inn.get("stock", {}):
		interior.stock[str(k)] = int(inn.stock[k])
	diary = []
	var dy = data.get("diary", [])
	if typeof(dy) == TYPE_ARRAY:
		for e in dy:
			if typeof(e) == TYPE_DICTIONARY:
				diary.append({"day": int(e.get("day", 0)), "text": str(e.get("text", ""))})
	diary_start = _int_dict(data.get("diary_start", {}))
	truck_style = {}
	var tsd = data.get("truck_style", {})
	if typeof(tsd) == TYPE_DICTIONARY:
		for k in tsd:
			truck_style[str(k)] = tsd[k] if typeof(tsd[k]) == TYPE_BOOL else str(tsd[k])
	stall_today = _int_dict(data.get("stall_today", {"n": 0, "coins": 0}))
	fish_caught = _int_dict(data.get("fish_caught", {}))
	can_water = int(data.get("can_water", can_capacity()))
	kitchen = bool(data.get("kitchen", false))
	shipped = _int_dict(data.get("shipped", {}))
	earned_total = int(data.get("earned_total", 0))
	milestones_done = data.get("milestones", [])
	tutorial_step = int(data.get("tutorial", -1)) # older saves: no tutorial
	weather = str(data.get("weather", roll_weather(day)))
	weather_tomorrow = str(data.get("weather_tomorrow", roll_weather(day + 1)))
	village = {}
	var vd: Dictionary = data.get("village", {})
	for id in vd:
		if VILLAGERS.has(id):
			var v: Dictionary = vd[id]
			var rq: Dictionary = v.get("request", {})
			village[id] = {"pts": int(v.get("pts", 0)), "greeted": int(v.get("greeted", -1)),
				"request": {} if rq.is_empty() else {"item": str(rq.item), "n": int(rq.n), "reward": int(rq.reward), "due": int(rq.due)},
				"done": int(v.get("done", 0)), "gifts": (v.get("gifts", []) as Array).map(func(x): return int(x))}
	ribbons = []
	for rb in data.get("ribbons", []):
		ribbons.append({"fest": str(rb.get("fest", "")), "year": int(rb.get("year", 1)), "ribbon": str(rb.get("ribbon", ""))})
	festival_entered = str(data.get("festival_entered", ""))
	var h: Dictionary = data.get("hana", {})
	hana = {"hearts": int(h.get("hearts", 0)), "talked": bool(h.get("talked", false)),
		"gift_given": bool(h.get("gift_given", false)), "met": bool(h.get("met", false)),
		"request": h.get("request", {}), "done": int(h.get("done", 0))}
	if chores.is_empty():
		_new_chores()
	_acc = 0.0
	inventory_changed.emit()
	cargo_changed.emit()
	coins_changed.emit(coins)
	energy_changed.emit(energy, max_energy())
	time_changed.emit(day, minutes)
	hotbar_changed.emit(selected_slot)
	chores_changed.emit()
	weather_changed.emit(weather)
	return data.get("plot", {})


func peek_save_day() -> int:
	if not has_save():
		return 0
	var data = JSON.parse_string(FileAccess.get_file_as_string(newest_save_file()))
	return int(data.get("day", 1)) if typeof(data) == TYPE_DICTIONARY else 1


## Back to a brand-new farm (used by "New game").
func reset_all(mode: String = "starter") -> void:
	farm_mode = mode
	market = MARKET_DEFAULT.duplicate(true)
	interior = {"placed": [], "stock": {}}
	farm_name = slot_name
	layout = new_layout() if mode == "blank" else {}
	day = 1
	minutes = DAY_START
	energy = MAX_ENERGY
	rested_day = 0
	plant_half = 0
	piles = []
	granary = {}
	_late_told = 0
	coins = 500 if mode != "blank" else 400
	inventory = {"seed_turnip": 15, "seed_carrot": 10}
	cargo = {}
	truck_capacity = 30
	market_keep = {}
	price_seed = randi_range(1, 1 << 30)
	truck_kind = "pickup"
	truck_paint = 0
	look = next_look.duplicate() if not next_look.is_empty() else {"outfit": "a", "gender": "m"}
	pet = {"kind": "dog", "name": PET_NAMES.dog}
	tractor = {}
	hotbar_order = []
	selected_slot = 0
	hana = {"hearts": 0, "talked": false, "gift_given": false, "met": false, "request": {}, "done": 0}
	village = {}
	ribbons = []
	festival_entered = ""
	tutorial_step = 0
	weather = "sunny"
	weather_tomorrow = roll_weather(2)
	barrow = {"held": false, "x": -2.9, "z": 0.15, "rot": -0.5236, "load": {}}
	shed = {}
	shed_level = 1
	silo_hay = 0
	tools_up = {}
	barrow_tray = false
	big_bed = false
	has_rod = false
	fish_caught = {}
	stall = {}
	stall_today = {"n": 0, "coins": 0}
	stall_yesterday = {"n": 0, "coins": 0}
	truck_style = {}
	diary = []
	diary_start = {}
	can_water = CAN_CAP[0]
	kitchen = false
	shipped = {}
	earned_total = 0
	milestones_done = []
	season_days = DAYS_PER_SEASON
	_default_animals()
	if mode == "blank":
		animals = {} # you build a coop or barn first
		feeder = 0
		water = 0
		var e := tile_world(GATE.x + 1, GATE.y - 1)
		barrow = {"held": false, "x": e.x + 0.3, "z": e.z, "rot": 0.0, "load": {}}
	_new_chores()
	_acc = 0.0


# ---------- blank-canvas layout ----------
func is_blank() -> bool:
	return farm_mode == "blank"


## World centre of build tile (i, j).
static func tile_world(i: int, j: int) -> Vector3:
	return Vector3(-LAND_SIZE * 0.5 + i + 0.5, 0.0, -LAND_SIZE * 0.5 + j + 0.5)


static func world_tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x + LAND_SIZE * 0.5), floori(p.z + LAND_SIZE * 0.5))


static func on_land(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < LAND_SIZE and t.y < LAND_SIZE


static func on_edge(t: Vector2i) -> bool:
	return t.x == 0 or t.y == 0 or t.x == LAND_SIZE - 1 or t.y == LAND_SIZE - 1


## Where the truck waits before you've built a stop: on the lane, just outside your gate.
func layout_entry_point() -> Vector3:
	return tile_world(LANE_X, GATE.y + 2)


## The land you can buy: 4 corners and 8 side strips around your starting square.
static func parcels() -> Array:
	var o := START_OWNED
	var lo := o.position
	var hi := o.end # exclusive
	var n := LAND_SIZE
	var hx := lo.x + o.size.x / 2 # where the north/south strips split
	var hy := lo.y + o.size.y / 2 # where the west/east strips split
	var list := [
		Rect2i(0, 0, lo.x, lo.y), Rect2i(hi.x, 0, n - hi.x, lo.y),
		Rect2i(0, hi.y, lo.x, n - hi.y), Rect2i(hi.x, hi.y, n - hi.x, n - hi.y),
		Rect2i(lo.x, 0, hx - lo.x, lo.y), Rect2i(hx, 0, hi.x - hx, lo.y),
		Rect2i(lo.x, hi.y, LANE_X - lo.x, n - hi.y), Rect2i(LANE_X + 1, hi.y, hi.x - LANE_X - 1, n - hi.y),
		Rect2i(0, lo.y, lo.x, hy - lo.y), Rect2i(0, hy, lo.x, hi.y - hy),
		Rect2i(hi.x, lo.y, n - hi.x, hy - lo.y), Rect2i(hi.x, hy, n - hi.x, hi.y - hy),
	]
	var out := []
	for i in list.size():
		var r: Rect2i = list[i]
		# About 60 coins a tile, rounded to the nearest 100.
		var price := int(round(r.get_area() * 60 / 100.0)) * 100
		out.append({"id": i, "rect": r, "price": price, "kind": "rice" if i in [2, 4, 7, 9, 11] else "wheat"})
	return out


## A field you can buy shares a side with land you own (a corner touch isn't a way in).
func parcel_joins(pc: Dictionary) -> bool:
	var r: Rect2i = pc.rect
	for x in range(r.position.x, r.end.x):
		if owned(Vector2i(x, r.position.y - 1)) or owned(Vector2i(x, r.end.y)):
			return true
	for y in range(r.position.y, r.end.y):
		if owned(Vector2i(r.position.x - 1, y)) or owned(Vector2i(r.end.x, y)):
			return true
	return false


static func parcel_at(t: Vector2i) -> Dictionary:
	for p in parcels():
		if (p.rect as Rect2i).has_point(t):
			return p
	return {}


## Is this build tile yours?
func owned(t: Vector2i) -> bool:
	if not on_land(t):
		return false
	if START_OWNED.has_point(t):
		return true
	var p := parcel_at(t)
	return not p.is_empty() and p.id in layout.get("owned", [])


static func on_lane(t: Vector2i) -> bool:
	return t.x == LANE_X and t.y > GATE.y and t.y < LAND_SIZE


## A fresh piece of land with a scattering of trees and rocks to clear.
func new_layout() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec()
	var props := []
	var used := {}
	var n := 0
	var tries := 0
	var o := START_OWNED
	var start_trees := 0
	var start_rocks := 0
	while props.size() < 48 and tries < 3000:
		tries += 1
		var t := Vector2i(rng.randi_range(0, LAND_SIZE - 1), rng.randi_range(0, LAND_SIZE - 1))
		if on_lane(t):
			continue
		# In your starting square: just a few (4 trees, 2 rocks), near its edges; keep the gate clear.
		var start_kind := ""
		if o.has_point(t):
			if start_trees >= 4 and start_rocks >= 2:
				continue
			start_kind = "tree" if start_trees < 4 else "rock"
			var edge_d: int = mini(mini(t.x - o.position.x, t.y - o.position.y), mini(o.end.x - 1 - t.x, o.end.y - 1 - t.y))
			if edge_d > 2 and rng.randf() < 0.75:
				continue
			if absi(t.x - GATE.x) <= 1 and t.y >= GATE.y - 2:
				continue
		elif rng.randf() < 0.55:
			continue # parcels for sale get a lighter sprinkling
		var key := "%d,%d" % [t.x, t.y]
		if used.has(key):
			continue
		used[key] = true
		var kind := "tree" if rng.randf() < 0.65 else "rock"
		if start_kind != "":
			kind = start_kind
			if kind == "tree":
				start_trees += 1
			else:
				start_rocks += 1
		props.append({"id": n, "kind": kind, "x": t.x, "z": t.y, "v": rng.randi_range(0, 3)})
		n += 1
	# Tall grass and weeds dotted about (the scythe cuts them; they grow back slowly).
	var weeds := 0
	for _t in 200:
		if weeds >= 14:
			break
		var wt := Vector2i(rng.randi_range(o.position.x, o.end.x - 1), rng.randi_range(o.position.y, o.end.y - 1))
		var key := "%d,%d" % [wt.x, wt.y]
		if used.has(key) or (absi(wt.x - GATE.x) <= 1 and wt.y >= GATE.y - 2):
			continue
		used[key] = true
		props.append({"id": n, "kind": "weed", "x": wt.x, "z": wt.y, "v": rng.randi_range(0, 3)})
		n += 1
		weeds += 1
	# The old stone well: you choose where it goes when you lay out the farm (Build mode setup).
	return {"house": {}, "stop": {}, "roads": {}, "fields": [], "props": props, "owned": [], "setup_done": false,
		"pens": [], "pieces": [], "decor": {}}


static func _clean_layout(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or d.is_empty():
		return {}
	var out := {"house": d.get("house", {}), "stop": d.get("stop", {}), "roads": d.get("roads", {}),
		"fields": [], "props": [], "setup_done": bool(d.get("setup_done", false)),
		"owned": (d.get("owned", []) as Array).map(func(x): return int(x)),
		"pens": [], "pieces": [], "decor": {}}
	var hsite: Dictionary = d.get("house_site", {})
	if not hsite.is_empty():
		out["house_site"] = {"delivered": _int_dict(hsite.get("delivered", {})), "stocked": bool(hsite.get("stocked", false))}
	# build-9a: which way each path tile's stones run (only the turned ones are listed).
	var pr: Dictionary = d.get("path_rot", {})
	if not pr.is_empty():
		out["path_rot"] = _int_dict(pr)
	var pi: Dictionary = d.get("pipes", {}) # build-9c
	if not pi.is_empty():
		out["pipes"] = _int_dict(pi)
	var dec: Dictionary = d.get("decor", {})
	for k in dec:
		if DECOR.has(str(dec[k].get("kind", ""))):
			out.decor[str(k)] = {"kind": str(dec[k].kind), "rot": float(dec[k].get("rot", 0.0))}
			if int(dec[k].get("apples", 0)) > 0:
				out.decor[str(k)]["apples"] = int(dec[k].apples)
	# Fields: a list (older saves had one "field").
	var fl: Array = d.get("fields", [])
	if fl.is_empty() and not (d.get("field", {}) as Dictionary).is_empty():
		fl = [d.field]
	for f in fl:
		out.fields.append({"x": int(f.x), "z": int(f.z), "w": int(f.w), "h": int(f.h),
			"kind": "big" if str(f.get("kind", "garden")) == "big" else "garden"})
		if (f.get("fence", []) as Array).size() == 4:
			out.fields[-1]["fence"] = (f.fence as Array).map(func(x): return bool(x))
	# Pens: a list with ids (older saves had one "pen").
	var pl: Array = d.get("pens", [])
	if pl.is_empty() and not (d.get("pen", {}) as Dictionary).is_empty():
		pl = [(d.pen as Dictionary).merged({"id": 0})]
	for q in pl:
		var cq := {"id": int(q.get("id", 0)), "x": int(q.x), "z": int(q.z), "w": int(q.w), "h": int(q.h)}
		if q.has("gate"):
			cq["gate"] = int(q.gate)
		var ga: Array = q.get("gate_at", [])
		if ga.size() >= 2:
			cq["gate_at"] = ga.map(func(x): return int(x))
		# build-9a: the pen's shape, where you put its trough and feeder, and a closed gate.
		var off: Array = []
		for o in q.get("off", []):
			off.append([int(o[0]), int(o[1])])
		if not off.is_empty():
			cq["off"] = off
		for f in ["trough_at", "feeder_at"]:
			if (q.get(f, []) as Array).size() == 3:
				cq[f] = (q[f] as Array).map(func(x): return int(x))
		if str(q.get("gate_mode", "auto")) in ["open", "closed"]: # build-9g (auto isn't stored)
			cq["gate_mode"] = str(q.gate_mode)
		# build-9b: animals living loose in it, and a moved pen that isn't back up yet.
		for f in ["loose", "loose_inc"]:
			if not (q.get(f, {}) as Dictionary).is_empty():
				cq[f] = _int_dict(q[f])
		if not (q.get("redo", {}) as Dictionary).is_empty():
			cq["redo"] = _int_dict(q.redo)
		out.pens.append(cq)
	var single_pen: bool = pl.size() == 1 and not d.has("pens")
	for k in ["house", "stop"]:
		var src: Dictionary = out[k]
		var clean := {}
		for f in src:
			clean[f] = int(src[f]) if f != "rot" else float(src[f])
		out[k] = clean
	for p in d.get("props", []):
		var cp := {"id": int(p.id), "kind": str(p.kind), "x": int(p.x), "z": int(p.z), "v": int(p.get("v", 0))}
		if p.has("age"): # build-8l: a planted tree's days grown
			cp["age"] = int(p.age)
		out.props.append(cp)
	for p in d.get("pieces", []):
		if PIECES.has(str(p.kind)):
			# Older saves: buildings placed before blueprints existed are finished.
			out.pieces.append({"id": int(p.id), "kind": str(p.kind), "x": int(p.x), "z": int(p.z), "rot": float(p.get("rot", 0.0)),
				"built": int(p.get("built", PIECES[str(p.kind)].sessions)), "stocked": bool(p.get("stocked", true)),
				"delivered": _int_dict(p.get("delivered", {})),
				"repair": bool(p.get("repair", false)), "level": int(p.get("level", 1)),
				"extra": int(p.get("extra", 0)), "incoming": int(p.get("incoming", 0)), "job": p.get("job", {}),
				"others": _int_dict(p.get("others", {})), "inc_others": _int_dict(p.get("inc_others", {})),
				"paint": int(p.get("paint", 0))})
			if p.has("first"):
				out.pieces[-1]["first"] = str(p.first)
			if not (p.get("redo", {}) as Dictionary).is_empty():
				out.pieces[-1]["redo"] = _int_dict(p.redo)
			# (build-9b: the materials dropped off toward an upgrade were lost on loading.)
			var us: Dictionary = p.get("up_site", {})
			if not us.is_empty():
				out.pieces[-1]["up_site"] = {"delivered": _int_dict(us.get("delivered", {})), "stocked": bool(us.get("stocked", false))}
			if str(p.kind) in HOMES:
				# Older saves (one pen): its animal buildings belong to it.
				out.pieces[-1]["pen"] = int(p.get("pen", 0 if single_pen else -1))
	return out


## Your fields (blank farms): [{x, z, w, h, kind}] in build tiles; kind "garden" or "big".
func fields() -> Array:
	return layout.get("fields", [])


static func field_kind(f: Dictionary) -> String:
	return "big" if str(f.get("kind", "garden")) == "big" else "garden"


## Does this crop grow in this kind of field ("garden", "big"; the greenhouse takes anything)?
static func crop_fits(crop: String, kind: String) -> bool:
	if kind in ["greenhouse", "any"]:
		return true
	return crop in (FIELD_CROPS if kind == "big" else GARDEN_CROPS)


## Why a seed can't go in this kind of field ("" = it can).
static func crop_refusal(crop: String, kind: String) -> String:
	if crop_fits(crop, kind):
		return ""
	if kind == "big":
		return "Big fields grow field crops (wheat, corn, rice, barley, oats, soybeans, sunflowers, canola). Plant vegetables in a garden"
	return "Plant %s in a big field (Build mode: Field → Big field), not in a garden" % str(ITEMS[CROPS[crop].item].name).to_lower()


## The crop standing on a parcel for sale: "wheat" or "rice" (build-8a: the rice parcels grow
## rice now; they grew corn before rice existed).
static func parcel_crop(pc: Dictionary) -> String:
	return "wheat" if pc.kind == "wheat" else "rice"


## Can a parcel be bought with its crop now? Summer and autumn (spring's is still short,
## and it's all harvested by winter).
func parcel_crop_on_sale() -> bool:
	return season() in ["summer", "autumn"]


## build-8g+: how many crops you'd harvest from a parcel bought with its crop (one per tile).
func parcel_crop_count(pc: Dictionary) -> int:
	return (pc.rect as Rect2i).get_area() * 4


## What that harvest would sell for at today's base price.
func parcel_crop_value(pc: Dictionary) -> int:
	return parcel_crop_count(pc) * int(ITEMS[CROPS[parcel_crop(pc)].item].sell)


## The price of a parcel with its crop: the land, plus a share of what the crop would sell for.
func parcel_crop_price(pc: Dictionary) -> int:
	var tiles: int = (pc.rect as Rect2i).get_area() * 4
	var crop_value := tiles * int(ITEMS[CROPS[parcel_crop(pc)].item].sell) * CROP_BUY_SHARE
	return int(pc.price) + int(round(crop_value / 50.0)) * 50


## The finished building of this kind, or {}.
func done_piece(kind: String) -> Dictionary:
	for p in layout.get("pieces", []):
		if p.kind == kind and piece_done(p):
			return p
	return {}


# ---------- animal ranch ----------
## How many animals a coop / barn holds at its level (0 for anything else).
static func piece_room(p: Dictionary) -> int:
	if not ROOM.has(p.kind):
		return 0
	var levels: Array = ROOM[p.kind]
	return int(levels[clampi(int(p.get("level", 1)) - 1, 0, levels.size() - 1)])


## Animals living in a building now, plus those on their way.
static func piece_residents(p: Dictionary, with_incoming := true) -> int:
	var base := starter_count(p)
	for kind in p.get("others", {}):
		base += int(p.others[kind])
	var coming := int(p.get("incoming", 0))
	for kind in p.get("inc_others", {}):
		coming += int(p.inc_others[kind])
	return mini(base + int(p.get("extra", 0)), piece_room(p)) + (coming if with_incoming else 0)


## The first finished building of this kind with room for one more (in the building and
## in its pen).
func home_with_room(kind: String) -> Dictionary:
	var home: String = RANCH[kind].home
	for p in layout.get("pieces", []):
		if p.kind == home and piece_done(p) and piece_free(p) > 0 and pen_space_for(p, kind):
			return p
	return {}


## Is there room in this building's pen for one more of `kind`? (Always on the starter farm.)
func pen_space_for(p: Dictionary, kind: String) -> bool:
	if farm_mode != "blank":
		return true
	var key := piece_pen_key(p)
	if key == "":
		return false
	return pen_used(key) + int(SPACE.get(kind, 1)) <= pen_area(pen_by_id(int(key)))


## Why there's no home for one more of `kind` ("" = there is one).
func ranch_no_room(kind: String) -> String:
	var info: Dictionary = RANCH[kind]
	if not home_with_room(kind).is_empty() or not loose_pen_for(kind).is_empty():
		return ""
	var any := false
	var room_inside := false
	for p in layout.get("pieces", []):
		if p.kind == info.home and piece_done(p):
			any = true
			if first_waiting(p) and piece_free(p) <= 0:
				return "Choose the first animals for your %s first (click it)" % info.home
			if piece_free(p) > 0:
				room_inside = true
	if room_inside:
		return "Your %s pen is full: draw it bigger (a %s needs %d tile%s)" % [info.home, str(info.name).to_lower(), int(SPACE.get(kind, 1)), "" if int(SPACE.get(kind, 1)) == 1 else "s"]
	if any:
		return "Your %s is full: upgrade it for more room" % info.home
	if pens().is_empty():
		return "Draw a pen first (it keeps %d animals on its own)" % PEN_LOOSE
	return "A pen on its own keeps %d animals: build a %s for more" % [PEN_LOOSE, info.home]


## Buy an animal at the ranch: it arrives tomorrow morning. Returns "" or why not.
func buy_animal(kind: String) -> String:
	var info: Dictionary = RANCH[kind]
	var home := home_with_room(kind)
	var q := loose_pen_for(kind) if home.is_empty() else {}
	if home.is_empty() and q.is_empty():
		return ranch_no_room(kind)
	if coins < int(info.price):
		return "Not enough coins"
	add_coins(-int(info.price))
	_move_in(kind, home, q)
	return ""


## build-9h: would all of these ({kind: n}) find a place? (Tried on a copy.)
func ranch_fits(kinds: Dictionary) -> bool:
	var keep := layout
	layout = keep.duplicate(false)
	for k in ["pieces", "pens"]:
		layout[k] = (keep.get(k, []) as Array).duplicate(true)
	var ok := true
	for kind in kinds:
		for i in int(kinds[kind]):
			var home := home_with_room(kind)
			var q := loose_pen_for(kind) if home.is_empty() else {}
			if home.is_empty() and q.is_empty():
				ok = false
				break
			_move_in(kind, home, q)
	layout = keep
	return ok


func _move_in(kind: String, home: Dictionary, q: Dictionary) -> void:
	if home.is_empty(): # build-9b: into a pen that has no building yet
		if not q.has("loose_inc"):
			q["loose_inc"] = {}
		q.loose_inc[kind] = int(q.loose_inc.get(kind, 0)) + 1
	elif base_kind(home) == kind:
		home.incoming = int(home.get("incoming", 0)) + 1
	else:
		if not home.has("inc_others"):
			home["inc_others"] = {}
		home.inc_others[kind] = int(home.inc_others.get(kind, 0)) + 1


## Morning: animals bought yesterday move in. Returns how many arrived.
func deliver_animals() -> int:
	var n := 0
	for p in layout.get("pieces", []):
		var inc := int(p.get("incoming", 0))
		if inc > 0:
			p.extra = int(p.get("extra", 0)) + inc
			p.incoming = 0
			n += inc
		var io: Dictionary = p.get("inc_others", {})
		for kind in io:
			if not p.has("others"):
				p["others"] = {}
			p.others[kind] = int(p.others.get(kind, 0)) + int(io[kind])
			n += int(io[kind])
		p["inc_others"] = {}
	for q in pens():
		var li: Dictionary = q.get("loose_inc", {})
		if li.is_empty():
			continue
		if not q.has("loose"):
			q["loose"] = {}
		for kind in li:
			q.loose[kind] = int(q.loose.get(kind, 0)) + int(li[kind])
			n += int(li[kind])
		q.erase("loose_inc")
	if n > 0:
		sync_blank_animals()
		for p in layout.get("pieces", []): # (a building went up meanwhile: in they go)
			if p.kind in HOMES:
				settle_loose(p)
	return n


## A new season: every finished building could use some upkeep.
func mark_repairs() -> int:
	var n := 0
	for p in layout.get("pieces", []):
		if piece_done(p) and REPAIR.has(p.kind):
			p.repair = true
			n += 1
	return n


## Is the building this animal lives in waiting for a repair? (ids look like hen_<piece>_<n>)
func _home_needs_repair(animal_id: String) -> bool:
	var parts := animal_id.split("_")
	if parts.size() < 3 or not parts[1].is_valid_int():
		return false
	for p in layout.get("pieces", []):
		if int(p.id) == int(parts[1]):
			return bool(p.get("repair", false))
	return false


# ---------- storage shed ----------
func shed_capacity() -> int:
	var p := done_piece("shed")
	if p.is_empty():
		return 0
	var cap: int = SHED_CAPS[clampi(shed_level - 1, 0, SHED_CAPS.size() - 1)]
	return cap / 2 if p.get("repair", false) else cap


func shed_used() -> int:
	var n := 0
	for id in shed:
		n += int(shed[id])
	return n


func shed_count(id: String) -> int:
	return int(shed.get(id, 0))


## Put things from your hands / wheelbarrow into the shed. Returns how many went in.
func store_in_shed(id: String, n: int) -> int:
	n = mini(n, mini(count(id), shed_capacity() - shed_used()))
	if n <= 0:
		return 0
	remove_item(id, n)
	shed[id] = shed_count(id) + n
	inventory_changed.emit()
	return n


## Take things out of the shed (as many as you can carry). Returns how many came out.
func take_from_shed(id: String, n: int) -> int:
	n = mini(n, shed_count(id))
	if n <= 0:
		return 0
	var why := can_carry(id, 1)
	if why != "":
		toast.emit(why, "wheelbarrow")
		return 0
	n = mini(n, carry_limit(id))
	if n <= 0:
		return 0
	shed[id] = shed_count(id) - n
	if shed[id] == 0:
		shed.erase(id)
	add_item(id, n)
	return n


static func piece_done(p: Dictionary) -> bool:
	return piece_raised(p) and not p.has("redo")


## "20 lumber, 5 stone"
# ---------- machines ----------
static func machine_output(kind: String, input: String) -> String:
	match kind:
		"preserves": return "jar_" + input
		"mill": return "flour"
		"press": return "cheese"
	return ""


## What a machine's job makes (build-9d: a recipe says so; the first three go by what went in).
static func job_output(p: Dictionary) -> String:
	var j: Dictionary = p.get("job", {})
	return str(j.get("out", machine_output(p.kind, str(j.get("in", "")))))


## How many of a recipe you could make now, up to the machine's batch.
func recipe_most(kind: String, r: Dictionary) -> int:
	var n := int(MACHINES[kind].batch)
	for id in r.needs:
		var have := material_count(id) if id in MATERIALS else stock_count(id)
		n = mini(n, have / int(r.needs[id]))
	return n


## Start n of a recipe: ready the next morning. Returns how many.
func recipe_load(p: Dictionary, r: Dictionary, n := 999) -> int:
	if not (p.get("job", {}) as Dictionary).is_empty():
		return 0
	n = mini(n, recipe_most(p.kind, r))
	if n <= 0:
		return 0
	for id in r.needs:
		var take := int(r.needs[id]) * n
		if id in MATERIALS:
			spend_cost({id: take})
			continue
		var hand := mini(take, count(id)) # what you carry first, then the granary
		if hand > 0:
			remove_item(id, hand)
		_granary_remove(id, take - hand)
	p["job"] = {"in": r.needs.keys()[0], "out": r.out, "n": n, "ready": day + 1}
	return n


## Flower tiles a beehive can reach: flower beds, and sunflowers or canola in the big fields
## (a build tile is 4 crop tiles, counted as 1).
func hive_flowers(p: Dictionary, plot) -> int:
	var n := 0
	var dec: Dictionary = layout.get("decor", {})
	for k in dec:
		var t := _key_tile(k)
		if str(dec[k].kind) == "flowers" and maxi(absi(t.x - int(p.x)), absi(t.y - int(p.z))) <= HIVE_REACH:
			n += 1
	if plot:
		var crops := 0
		for t in plot.tiles:
			if plot.tiles[t].crop in ["sunflower", "canola"]:
				var w := world_tile(plot.tile_center(t))
				if maxi(absi(w.x - int(p.x)), absi(w.y - int(p.z))) <= HIVE_REACH:
					crops += 1
		n += crops / 4
	return n


func hive_rate(p: Dictionary, plot) -> int:
	return 0 if season() == "winter" else mini(HIVE_MAX, hive_flowers(p, plot) / HIVE_FLOWERS)


## Morning: the bees have been busy, and the apple trees have ripened a few more.
## Returns {"honey": n, "apples": n} (new today).
func bees_and_apples(plot) -> Dictionary:
	var out := {"honey": 0, "apples": 0}
	for p in layout.get("pieces", []):
		if p.kind != "hive" or not piece_done(p):
			continue
		var have := int(p.get("job", {}).get("n", 0))
		var n := mini(hive_rate(p, plot), HIVE_HOLD - have)
		if n > 0:
			p["job"] = {"in": "", "out": "honey", "n": have + n, "ready": day}
			out.honey += n
	if apple_season():
		for k in layout.get("decor", {}):
			var d: Dictionary = layout.decor[k]
			if str(d.kind) == "apple":
				var n := mini(APPLE_DAY, APPLE_HOLD - int(d.get("apples", 0)))
				if n > 0:
					d["apples"] = int(d.get("apples", 0)) + n
					out.apples += n
	return out


func apple_season() -> bool:
	return season() == "autumn" or (season() == "summer" and day_of_season() > season_days / 2)


## Pick a tree's apples (as many as you can carry). Returns how many.
func pick_apples(key: String) -> int:
	var d: Dictionary = layout.get("decor", {}).get(key, {})
	var n := mini(int(d.get("apples", 0)), carry_room())
	if n <= 0:
		return 0
	d["apples"] = int(d.apples) - n
	if int(d.apples) <= 0:
		d.erase("apples")
	add_item("apple", n)
	return n


## Put up to the batch size of an item in. Returns how many went in.
func machine_load(p: Dictionary, input: String, want := 999) -> int:
	var m: Dictionary = MACHINES.get(p.kind, {})
	if m.is_empty() or not input in m["in"] or not p.get("job", {}).is_empty():
		return 0
	var n := mini(want, mini(stock_count(input), int(m.batch)))
	if n <= 0:
		return 0
	var hand := mini(n, count(input)) # what you carry first, then the granary
	if hand > 0:
		remove_item(input, hand)
	_granary_remove(input, n - hand)
	p["job"] = {"in": input, "n": n, "ready": day + 1}
	return n


func machine_ready(p: Dictionary) -> bool:
	var j: Dictionary = p.get("job", {})
	return not j.is_empty() and day >= int(j.ready)


## Take finished goods (as many as you can carry). Returns how many you took.
func machine_collect(p: Dictionary) -> int:
	if not machine_ready(p):
		return 0
	var j: Dictionary = p.job
	var out := job_output(p)
	var n := mini(int(j.n), carry_limit(out) if out in MATERIALS else carry_room())
	if n <= 0:
		toast.emit(can_carry(out, 1), "wheelbarrow")
		return 0
	add_item(out, n)
	j.n = int(j.n) - n
	if int(j.n) <= 0:
		p["job"] = {}
	return n


# ---------- building sites: bring materials a bit at a time ----------
## What a site (a piece, or the house upgrade) has been given so far.
static func site_have(store: Dictionary, cost: Dictionary) -> Dictionary:
	if store.get("stocked", false):
		return cost.duplicate()
	return store.get("delivered", {})


## What it still needs.
static func site_missing(store: Dictionary, cost: Dictionary) -> Dictionary:
	var have := site_have(store, cost)
	var out := {}
	for id in cost:
		var n := int(cost[id]) - int(have.get(id, 0))
		if n > 0:
			out[id] = n
	return out


## Hand over whatever you have toward what it still needs. Returns what you dropped off.
func site_drop_off(store: Dictionary, cost: Dictionary) -> Dictionary:
	var miss := site_missing(store, cost)
	var dropped := {}
	if not store.has("delivered") or store.get("stocked", false):
		store["delivered"] = site_have(store, cost)
	for id in miss:
		var n := mini(material_count(id), int(miss[id]))
		if n > 0:
			spend_cost({id: n}) # what you carry first, then from the storage shed
			store.delivered[id] = int(store.delivered.get(id, 0)) + n
			dropped[id] = n
	if site_missing(store, cost).is_empty():
		store["stocked"] = true
	return dropped


## build-8f: shed / coop / barn upgrades take materials bit by bit, like building sites.
## The materials dropped off so far live in the building's piece under "up_site".
static func upgrade_left(owner: Dictionary, cost: Dictionary) -> Dictionary:
	return site_missing(owner.get("up_site", {}), cost)


## True once every material for the upgrade has been dropped off (the button turns solid).
func upgrade_ready(owner: Dictionary, cost: Dictionary) -> bool:
	return upgrade_left(owner, cost).is_empty()


## Hand over n of one material toward an upgrade (what you carry first, then the shed).
## Returns how many went in.
func upgrade_drop(owner: Dictionary, cost: Dictionary, id: String, n: int) -> int:
	if not owner.has("up_site"):
		owner["up_site"] = {"delivered": {}, "stocked": false}
	var site: Dictionary = owner.up_site
	n = mini(n, mini(material_count(id), int(site_missing(site, cost).get(id, 0))))
	if n <= 0:
		return 0
	spend_cost({id: n})
	site.delivered[id] = int(site.delivered.get(id, 0)) + n
	if site_missing(site, cost).is_empty():
		site["stocked"] = true
	inventory_changed.emit()
	return n


## "80 lumber, 30 stone" or "50 lumber still needed (30 dropped off)".
func upgrade_cost_text(owner: Dictionary, cost: Dictionary) -> String:
	var left := upgrade_left(owner, cost)
	if owner.get("up_site", {}).get("delivered", {}).is_empty():
		return cost_text(cost)
	return "%s still needed" % cost_text(left) if not left.is_empty() else "all materials in"


## How many building sessions the materials brought so far cover (each session uses its share).
static func site_sessions_ready(store: Dictionary, cost: Dictionary, sessions: int) -> int:
	if store.get("stocked", false) or cost.is_empty():
		return sessions
	var have := site_have(store, cost)
	var frac := 1.0
	for id in cost:
		frac = minf(frac, float(have.get(id, 0)) / float(cost[id]))
	return floori(sessions * frac + 0.0001)


static func cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in cost:
		parts.append("%d %s" % [cost[id], ITEMS[id].name.to_lower()])
	return ", ".join(parts)


## What's still missing for a cost from what you have, e.g. "14 lumber" ("" = you have it all).
## Building materials you have: carried, plus what's in the storage shed.
func material_count(id: String) -> int:
	return count(id) + (shed_count(id) if (id in MATERIALS or id in FROM_SHED) and shed_open() else 0)


## Can you get at what's in the shed? (Not while it's being rebuilt after a move.)
func shed_open() -> bool:
	return not is_blank() or not done_piece("shed").is_empty()


## Got some lumber or stone (clearing land): into your arms as far as you can carry, then
## the storage shed, then (nowhere else to put it) your arms anyway.
func gain_material(id: String, n: int) -> void:
	var hand := mini(n, carry_limit(id))
	add_item(id, hand)
	n -= hand
	if n > 0 and shed_capacity() > 0:
		var k := mini(n, maxi(0, shed_capacity() - shed_used()))
		shed[id] = shed_count(id) + k
		n -= k
	if n > 0:
		add_item(id, n)


## Use up a cost: from your hands first, then (materials) from the shed.
func spend_cost(cost: Dictionary) -> void:
	for id in cost:
		var n := int(cost[id])
		var hand := mini(n, count(id))
		remove_item(id, hand)
		n -= hand
		if n > 0 and (id in MATERIALS or id in FROM_SHED) and shed_open():
			var k := mini(n, shed_count(id))
			shed[id] = shed_count(id) - k
			if shed[id] <= 0:
				shed.erase(id)
	inventory_changed.emit()


func missing_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in cost:
		var short := int(cost[id]) - material_count(id)
		if short > 0:
			parts.append("%d %s" % [short, ITEMS[id].name.to_lower()])
	return ", ".join(parts)


static func _other_name(kind: String, i: int) -> String:
	var names: Array = {"duck": DUCK_NAMES, "sheep": SHEEP_NAMES, "horse": HORSE_NAMES, "chicken": HEN_NAMES, "cow": COW_NAMES}.get(kind, SHEEP_NAMES)
	return names[i % names.size()]


## Blank-canvas farm: the animals are whoever came with the coop and barn you've built
## (and only once there's a pen for them). Keeps the hearts etc. of animals you already have.
func sync_blank_animals() -> void:
	var want := {}
	if not layout.is_empty():
		var hens := 0
		var cows := 0
		for p in layout.get("pieces", []):
			if not piece_raised(p) or piece_pen_key(p) == "":
				continue # animals move in once their building is finished and has a pen
			var kind0 := base_kind(p)
			if kind0 != "":
				var n := mini(starter_count(p) + int(p.get("extra", 0)), piece_room(p))
				for k in n:
					var nm: String
					if kind0 == "chicken":
						nm = HEN_NAMES[hens % HEN_NAMES.size()]
						hens += 1
					elif kind0 == "cow":
						nm = COW_NAMES[cows % COW_NAMES.size()]
						cows += 1
					else:
						nm = _other_name(kind0, int(p.id) * 3 + k)
					want["%s_%d_%d" % [_id_word(kind0), int(p.id), k]] = {"kind": kind0, "name": nm}
			var others: Dictionary = p.get("others", {})
			for kind in others:
				for k in int(others[kind]):
					want["%s_%d_%d" % [_id_word(kind), int(p.id), k]] = {"kind": kind, "name": _other_name(kind, int(p.id) * 3 + k)}
		for q in pens(): # build-9b: living in a pen that has no building
			for kind in q.get("loose", {}):
				for k in int(q.loose[kind]):
					want["%s_p%d_%d" % [_id_word(kind), int(q.id), k]] = {"kind": kind, "name": _other_name(kind, int(q.id) * 3 + k + 5)}
	var out := {}
	for id in want:
		if animals.has(id):
			out[id] = animals[id]
		else:
			out[id] = want[id]
			out[id].merge({"hearts": 10, "fed": false, "petted": false, "product_ready": false})
	var newcomers: Array = out.keys().filter(func(id): return not animals.has(id))
	animals = out
	# Newcomers bring their own share of hay and water.
	for id in newcomers:
		var k := animal_pen(id)
		var st := pen(k)
		st.hay = mini(int(st.hay) + 1, herd(k).size())
		st.water = mini(int(st.water) + 1, herd(k).size())
	for k in pen_state.keys():
		if not k in pen_keys():
			pen_state.erase(k)


func delete_save() -> void:
	for f in [save_path, auto_path(save_path)]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


static func _int_dict(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out


# ---------- season length ----------
## Days for a crop to ripen, scaled to the season length (28-day seasons use the table as is).
func crop_days(crop: String) -> int:
	var d: int = CROPS[crop].days
	if d > 9999:
		return d
	return maxi(1, roundi(d * season_days / float(DAYS_PER_SEASON)))


func crop_regrow(crop: String) -> int:
	var r: int = CROPS[crop].regrow
	if r <= 0:
		return 0
	return clampi(roundi(r * season_days / float(DAYS_PER_SEASON)), 1, crop_days(crop) - 1) if crop_days(crop) > 1 else 1


## Change the season length mid-game: you stay in the same season and year, on the same day
## of it (or the last day, if the new seasons are shorter).
func set_season_length(n: int) -> void:
	if not n in SEASON_LENGTHS or n == season_days:
		return
	var s := season_index() + (year() - 1) * SEASONS.size()
	var dos := mini(day_of_season(), n)
	season_days = n
	day = s * n + dos
	time_changed.emit(day, minutes)


# ---------- build-9c: granary ----------
var granary := {} # item -> n


func granary_capacity() -> int:
	var p := done_piece("granary")
	return 0 if p.is_empty() else int(GRANARY_CAPS[clampi(int(p.get("level", 1)) - 1, 0, GRANARY_CAPS.size() - 1)])


func granary_used() -> int:
	return _sum(granary)


## Big-field crops you can use from the granary right now (0 while it's being rebuilt).
func granary_count(id: String) -> int:
	return int(granary.get(id, 0)) if granary_capacity() > 0 else 0


func _granary_put(id: String, n: int) -> int:
	n = mini(n, granary_capacity() - granary_used())
	if n <= 0 or not id in GRANARY_ITEMS:
		return 0
	granary[id] = int(granary.get(id, 0)) + n
	return n


func _granary_remove(id: String, n: int) -> int:
	n = mini(n, granary_count(id))
	if n > 0:
		granary[id] = int(granary[id]) - n
		if int(granary[id]) <= 0:
			granary.erase(id)
	return maxi(0, n)


## Put in every field crop you're carrying. Returns how many went in.
func granary_store_all() -> int:
	var all := 0
	for id in GRANARY_ITEMS:
		var n := _granary_put(id, count(id))
		if n > 0:
			remove_item(id, n)
			all += n
	return all


func granary_take(id: String, n: int) -> int:
	var why := can_carry(id, 1)
	if why != "":
		toast.emit(why, "wheelbarrow")
		return 0
	n = _granary_remove(id, mini(n, carry_limit(id)))
	if n > 0:
		add_item(id, n)
	return n


func granary_to_truck(id: String, n: int) -> int:
	n = _granary_remove(id, mini(n, cargo_room(id)))
	if n > 0:
		cargo[id] = int(cargo.get(id, 0)) + n
		cargo_changed.emit()
	return n


## Tip the tractor's hopper into the granary (as much as fits). Returns how many moved.
func hopper_to_granary() -> int:
	var moved := 0
	for id in tractor.get("hopper", {}).keys():
		var n := _granary_put(str(id), int(tractor.hopper[id]))
		moved += n
		tractor.hopper[id] = int(tractor.hopper[id]) - n
		if int(tractor.hopper[id]) <= 0:
			tractor.hopper.erase(id)
	return moved


## Tiles of fertilizer you have: what's in the spreader, plus your bags.
func fertilizer_left() -> int:
	return int(tractor.get("spread", 0)) + material_count("fertilizer") * SPREAD_PER_BAG


func use_fertilizer() -> bool:
	if int(tractor.get("spread", 0)) <= 0:
		if material_count("fertilizer") <= 0:
			return false
		spend_cost({"fertilizer": 1})
		tractor["spread"] = SPREAD_PER_BAG
	tractor["spread"] = int(tractor.spread) - 1
	return true


## What a machine can use: what you carry, plus the granary.
func stock_count(id: String) -> int:
	return count(id) + granary_count(id)


## What the next level of a granary or water tower takes ({} = it's at the top).
static func piece_upgrade_cost(p: Dictionary) -> Dictionary:
	var ups: Array = PIECE_UPGRADES.get(p.get("kind", ""), [])
	var lv := int(p.get("level", 1))
	return ups[lv - 1] if lv - 1 < ups.size() else {}


# ---------- build-9c: water tower and pipes ----------
const _SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func _key_tile(k: String) -> Vector2i:
	var b := k.split(",")
	return Vector2i(int(b[0]), int(b[1]))


func pipes() -> Dictionary:
	return layout.get("pipes", {})


## The pipe tiles water runs through: joined up, side to side, with a finished water tower.
## In order of how far along the pipes they are.
func wet_pipes() -> Array:
	var out: Array = []
	var pp := pipes()
	var seen := {}
	for p in layout.get("pieces", []):
		if p.kind != "tower" or not piece_done(p):
			continue
		var n: int = PIECES.tower.size
		for i in n:
			for j in n:
				seen[Vector2i(int(p.x) + i, int(p.z) + j)] = true
	var queue: Array = seen.keys()
	for t in queue:
		if pp.has("%d,%d" % [t.x, t.y]):
			out.append(t)
	while not queue.is_empty():
		var t: Vector2i = queue.pop_front()
		for d in _SIDES:
			var u: Vector2i = t + d
			if not seen.has(u) and pp.has("%d,%d" % [u.x, u.y]):
				seen[u] = true
				queue.append(u)
				out.append(u)
	return out


## Which big fields (indices into fields()) the water tower waters: the ones its pipes run into
## or right up to, the nearest along the pipes first, up to what the tower manages.
func irrigated_fields() -> Array:
	var tower := done_piece("tower")
	var out: Array = []
	if tower.is_empty():
		return out
	var most: int = TOWER_FIELDS[clampi(int(tower.get("level", 1)) - 1, 0, TOWER_FIELDS.size() - 1)]
	for t in wet_pipes():
		for k in fields().size():
			if k in out or field_kind(fields()[k]) != "big":
				continue
			var f: Dictionary = fields()[k]
			var r := Rect2i(int(f.x), int(f.z), int(f.w), int(f.h))
			if r.has_point(t) or _SIDES.any(func(d): return r.has_point(t + d)):
				out.append(k)
				if out.size() >= most:
					return out
	return out


# ---------- silo ----------
## How much hay the silo holds (half while it's due for upkeep; 0 without a silo).
func silo_capacity() -> int:
	var p := done_piece("silo")
	if p.is_empty():
		return 0
	return SILO_CAP / 2 if p.get("repair", false) else SILO_CAP


## Put all the hay you're carrying into the silo. Returns how much went in.
func fill_silo() -> int:
	var n := mini(count("hay"), silo_capacity() - silo_hay)
	if n <= 0:
		return 0
	remove_item("hay", n)
	silo_hay += n
	return n
