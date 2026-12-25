class_name WhatsNew
## build-8l: the "What's new" card. Shown once on the title screen the first time a new version
## runs (Settings.seen_version). Add an entry at the top for every build testers get:
## plain words, what a player would notice.

const NOTES := {
	"v0.9j beta": [ # (testers had 0.9f last, so this sums up 9g to 9j)
		"A new market: Rosa, Walt, Dale and June each run a stall of big cards, and Today's deal adds up everything you sell and buy. Nothing changes hands until you press Make the deal; then the card is your receipt.",
		"Seeds show how long they take, what they sell for and how many you have. Fill matches your empty tiles, and a seed that can't ripen in time says so.",
		"Selling: a heart marks what a neighbour asked for, Keep locks what you don't want to sell, and Sell everything leaves both alone.",
		"Prices move a little: each day two or three things pay about 20% more or less, and the market tells you tomorrow's.",
		"Pen gates: click one to step through Auto (opens for you, shuts behind you), Open and Closed (nobody gets through, not even you).",
		"Your horse waits where you get off. Click it to ride again, or press Send home. In the evening it walks home by itself.",
		"One quantity box everywhere: type a number, or hold + to count fast. The truck counts by size: 10 seeds share one space.",
	],
	"v0.9i beta": [
		"Market prices move a little: each day two or three things pay about 20% more or less than usual. The market shows today's and tomorrow's, so you can hold a crop back or sell it now. The truck window shows today's too.",
	],
	"v0.9h beta": [
		"A new market: each stall has its own page of cards, and Today's deal on the right adds up what you sell and buy. Nothing changes hands until you press Make the deal.",
		"Seeds show how long they take, what the crop sells for and how many you have. Fill sets the number to your empty tiles, and a seed that can't ripen in time says so.",
		"Selling: a heart marks what a neighbour asked for, and Keep locks what you don't want to sell. Sell everything leaves both alone. You can sell part of a crop too.",
		"After a deal the card is your receipt. The Buy this? question is gone: Make the deal is the only yes you need.",
	],
	"v0.9g beta": [
		"Pen gates have three settings. Click a gate to step through them, from anywhere: Auto (opens for you, shuts behind you), Open, and Closed (nobody gets through, not even you). Gates start on Auto.",
		"Your horse waits where you get off. Click it to ride again, or press Send home when you're beside it. In the evening it walks home by itself.",
		"The market: set how many you want of each thing (type it, or hold + to count fast), then Purchase once for all of it.",
		"The same quantity box is in the shed, truck, granary, roadside stall, machines and building upgrades, and for selling.",
		"The truck counts by size now: 10 seeds share one space, 4 panes of glass, 2 lumber or stone.",
	],
	"v0.9f beta": [ # (testers had 0.9a last, so this sums up 9b to 9f)
		"Animals: a finished coop or barn asks who moves in first (hens or ducks, a cow or a sheep). A pen on its own keeps 2 animals; add a building, then upgrade it (three sizes now) for more.",
		"Moving a building, machine or pen means putting it back up before you can use it: click it, an hour a session, no new materials.",
		"Water tower and pipes (Build → Buildings, and Field → Pipe) water whole big fields every morning. Sprinklers are for gardens and the greenhouse; ones you had in big fields are back in your bag.",
		"Granary for big-field crops: drive the tractor up to it to empty the hopper, load the truck from it.",
		"Two tractor tools: a plow that digs up dead crops, and a fertilizer spreader that ripens a crop a day sooner.",
		"Eight machines: butter churn, oil press, bakery oven, beehive, cider press, smokehouse, sawmill and loom. Apple trees bear apples. Three new meals.",
		"New sheep and horses that walk and graze, a voice for every animal, and a tune for each season.",
		"Your farmer's rain and winter clothes are properly made now: a slicker with pockets and a sou'wester, a patterned sweater, a bobble hat and a scarf.",
	],
	"v0.9e beta": [
		"New sheep and horses: rounder, friendlier models that really walk, graze and swish their tails. A horse you ride wears a saddle.",
		"Every animal has its own voice now: sheep, horses and ducks too. You hear hooves when you ride.",
		"A new tune for each season, and one for the night.",
		"The bakery oven and the smokehouse smoke while they work.",
	],
	"v0.9d beta": [
		"Eight new machines (Build → Machines): butter churn, oil press, bakery oven, beehive, cider press, smokehouse, sawmill and loom. Fill one today, collect tomorrow.",
		"Bake bread, pastries, apple pies, honey cakes and layer cakes. Smoke your fish. Press oil and cider.",
		"Apple trees bear apples in late summer and autumn: click a tree to pick them. Beehives make honey when there are flowers close by.",
		"The coop, barn and stable grow once more (12, 6 and 4 animals). They take planks from the sawmill, and the barn some cloth.",
		"Three new meals: fried potatoes, pizza and a fish dinner (+130 energy).",
		"Fertilizer spreader for the tractor: each growing crop it feeds ripens a day sooner.",
	],
	"v0.9c beta": [
		"Water for big fields: build a water tower (Buildings), then lay underground pipes from it to your fields (Field → Pipe). It waters whole big fields every morning: 2 at first, 4 and 8 with upgrades.",
		"Sprinklers are for gardens and the greenhouse now. Any you had in big fields are back in your bag.",
		"Granary: holds 300 big-field crops (600, then 1,200 with upgrades). Drive the tractor up to it to empty the hopper, load the truck straight from it, and the mill takes its wheat from it.",
		"Plow: a new tractor tool from the machine depot that digs up a field of dead crops and leaves the soil ready to plant.",
	],
	"v0.9b beta": [
		"A finished coop or barn asks who moves in first: 2 hens or 2 ducks, a cow or a sheep. Ducks and sheep no longer need a bigger building.",
		"Animals can live in a pen on its own: up to 2, of any kind (hens lay in a straw nest). Add a coop, barn or stable and they move in, with room for more. Then upgrade the building or draw the pen bigger.",
		"Moving a building, a machine or a pen now means putting it back up: click it to work on it, an hour a session, no new materials. Until then you can't use it or what's inside. Your animals are looked after meanwhile. The house and the well move as before.",
		"Fixed: materials you had dropped off toward an upgrade were lost when you loaded a save.",
	],
	"v0.9a beta": [
		"Pens: Build → Pen has four new buttons. Shape makes a pen any shape, Gate lights up every spot the gate can go, Trough and Feeder move those where you like. All free.",
		"Click a pen's gate to close or open it. A closed gate lets you through and shuts behind you.",
		"Paths turn: drag and the stones follow your drag, or press R (Rotate) to choose.",
		"Drag the hotbar's slots into the order you like.",
		"The market asks \"Buy this?\" before each purchase. You can switch that off in Settings (Ask before buying).",
		"Your dog or cat no longer gets in the way of a field tile you want to work, and it steps aside.",
		"A tree you plant starts as a small sapling and grows day by day. The axe has a new look.",
		"Fixed: a full hay feeder now looks full.",
	],
	"v0.8z beta": [
		"Harvesting an area leaves your sprinklers standing. To take one up, click it by itself with the sickle.",
		"The Journal scrolls, so its Close button is always on screen.",
		"Pens: you can extend a pen with its barn inside it. A pen at the edge of your land has one fence, not two, and its gate opens onto your farm.",
		"Tractor: it tells you when the hopper is full, the tank is empty or the wrong tool is hitched. A field that's partly ripe says how many are ready, over the ripe part.",
		"Gardens are up to 6 × 6 crop tiles, so four quality sprinklers water all of it. Bigger gardens you already have stay.",
		"Leave a tree stump in the ground and a new tree grows from it.",
		"Your farmer carries a basket when you're holding crops and no tool. The trailer shows its load.",
	],
	"v0.8y beta": [
		"Chores pay one by one: each shows its reward in the chores card, and doing all three adds a bonus. Targets are a bit bigger now.",
		"Your silo fills the hay feeders back up every night after the animals eat, so they're full in the morning while there's hay.",
		"Big fields have no fence now, so the tractor can drive in. Build → Fields → Field fence: click near a side to fence just that side.",
		"Click anywhere on your house (door too) for one window: Go inside, upgrade, rest, bed, kitchen.",
		"Market day shows in the Next 3 days forecast. Your farmer holds a hammer while building.",
	],
	"v0.8x beta": [
		"Front yard: the two rows of tiles in front of your house are kept for its yard, with a stone path, flower beds, bushes and two little trees. From the cottage on, a white picket fence goes round it. (A house that already has something built there shows no yard until you move it or clear the spot.)",
	],
	"v0.8w beta": [
		"Weather clothes: your farmer pulls on a yellow slicker and sou'wester in the rain, and a sweater, scarf and bobble hat in winter and snow.",
	],
	"v0.8v beta": [
		"Click your pet for its card: pat it, play fetch (or string, for a cat), fill its bowl, ask for tricks, buy a collar and a name tag.",
		"Tricks unlock with friendship: Sit (2 hearts), Roll over (4), Spin (6), High five (8), Play dead (10).",
		"A pat, a game and a full bowl each add friendship once a day; 3 points make a heart.",
	],
	"v0.8u beta": [
		"Go inside your house: click the door. The cabin is one cosy room; the cottage and farmhouse have a bedroom, kitchen and living room.",
		"Inside: the bed (sleep), wardrobe (change outfit), stove (cook), sofa (rest) and radio (music on/off). The doormat or Go outside takes you back out.",
		"Decorate: buy furniture (plants, lamps, rugs, bookcases, an armchair, an old TV...) and place, turn, move or store it.",
		"The cottage and farmhouse have a white picket fence round the front yard.",
	],
	"v0.8t beta": [
		"Market day! Every 7th day you can rent a stall on the village square (from the market trip). Pick what to put out from your truck, set your own prices, and watch the shoppers. Hot items sell even when pricey; fair prices build your reputation (more shoppers, cheaper rent).",
		"Stall upgrades: a striped awning, a bigger table and a sign with your farm's name. Neighbours sometimes ask you to bring something next market day, and pay extra for it.",
		"The quick market still works any day at the usual prices.",
	],
	"v0.8s beta": [
		"Small, medium and big fish: sunfish and perch are easy to land, carp, catfish and bass a bit harder, trout, pike and the golden carp as tough as before. The catch meter says which.",
		"Your seed packets are listed on the Journal's crop calendar tab, including the out-of-season ones kept in your bag for later.",
	],
	"v0.8r beta": [
		"Crop calendar: a new tab in the Journal. Each crop's seasons, when it's too late to plant, today, festivals, and what's growing in your fields with its ripe date.",
		"Village requests give you time to grow crops, and say \"Can't make it\" when there's no longer time; they're dropped the next morning.",
		"Digging up dead plants now costs energy like tilling, and an upgraded hoe clears a row (copper) or a 3 × 3 square (iron).",
	],
	"v0.8q beta": [
		"Planting a crop that can't ripen before its season ends now asks first (Plant anyway / Cancel), and the tile outline turns amber.",
		"Harvest early: use the sickle on crops that are at least half grown. You get fewer (about their share of a full crop), and plants that regrow are used up.",
		"Warnings (wilting or dead crops, a season ending, hungry animals, upkeep) now stay on screen until you close them with X, or until you fix the problem. Today's warnings are also listed in the Journal.",
		"Fixed: renaming the farm could stop the game.",
	],
	"v0.8p beta": [
		"Rename your farm by tapping its name on the hanging sign in the pause menu (the separate Rename row is gone).",
		"Autosave has its own file: sleeping and closing the game no longer overwrite the game you saved yourself. Load game shows both. Quit without saving takes you back to your own save.",
		"Dead crops say why (out of season or no water), and you get a warning 2 days before the season ends naming the crops that won't survive.",
		"Passing cars and trains disappear at the edge of the land instead of floating past it.",
		"\"Open save folder\" is now \"Bug report files (testers)\": it opens the folder with the error log. It won't be in the finished game.",
	],
	"v0.8o beta": [
		"Roadside stall: put produce out at the stand by your lane. Passers-by buy now and then from 7 AM to 7 PM, at 70% of the market price.",
		"Truck styles at the machine depot: decals, wheels, a roof rack (+5 spaces) and a bull bar with fog lights.",
		"The pause screen shows your farm's name on a hanging sign.",
		"New round, coloured hotbar icons.",
		"The old classic farmer is gone; every farmer is now the chibi style.",
	],
	"v0.8n beta": [
		"Sprinklers are cheaper: 350, and 1,000 for the quality one.",
		"Rest as often as you like until 7 PM (after that it's bed).",
		"Painting: pick a colour (you see it on the building), then pay once.",
		"Sickle upgrades at the hardware store: copper harvests 3 in a row, iron a 3 × 3 square.",
		"Fish and wild finds now show in your basket, load into the truck and sell at the market.",
	],
	"v0.8m beta": [
		"Fishing at the lane pond: you can now walk out of your gate and round to the pond by the railway. Pick the rod and click its water.",
		"The fishing rod's hotbar slot no longer shows a 0.",
		"Also new since v0.8k: fishing (the catch meter), planting trees, foraging, oats and barley as feed.",
	],
	"v0.8l beta": [
		"Fishing! Buy a rod at the hardware store, cast into the lane pond or your duck pond, wait for the bobber to dip, then keep the fish in the green bar to land it. Different fish by season, time of day and weather, and a few rare ones.",
		"Plant trees: saplings from the hardware store grow over a few days into trees you can chop for lumber.",
		"Foraging: wild finds pop up around the edges of your land each morning (berries, mushrooms, flowers...), different every season.",
		"Oats and barley now work as animal feed in the hay feeder.",
		"This card: it shows what changed each time you get a new version.",
	],
	"v0.8k beta": [
		"Harvesting needs the sickle.",
		"Named saves: Load game on the title screen, Save as in the pause menu. New game never overwrites a farm.",
		"Name your farm: it's painted on the gate sign, the lane signpost and your truck doors (Rename in the pause menu).",
		"A pet house for your dog or cat (Build mode, Decor).",
		"Every garden crop looks different while it grows. One field bubble per crop, and bubbles fit their text.",
		"What you can't carry when clearing land drops in a pile to pick up later. Planting costs a little energy.",
	],
}


## The notes to show now ([] if this version's card was already seen, or there are none).
static func pending() -> Array:
	if Settings.seen_version == Game.VERSION:
		return []
	return NOTES.get(Game.VERSION, [])


static func mark_seen() -> void:
	Settings.seen_version = Game.VERSION
	Settings.save()
