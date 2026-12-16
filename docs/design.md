# Pocket Acres — Game Design (v0.1)

*A cozy isometric farming sim on one floating patch of land.*

## Pitch
You inherit a tiny farm that fits on a single floating island. Plant, tend and harvest crops, care for a few animals, sell your goods, and slowly grow the farm and your friendships with the neighbours. No fail states, no rush: a short, satisfying loop you can play in 10-minute sessions.

## Pillars
1. **Cozy & calm** – warm light, soft colours, no punishment. Crops never die; animals never leave.
2. **Tactile** – every action has a little bounce, puff or sparkle.
3. **Small but deep** – one island that keeps getting richer, not a giant map.
4. **Plays anywhere** – PC (keyboard / controller) and mobile (touch joystick) from day one.

## Art direction (locked)
- Isometric orthographic camera, fixed angle (≈37° down, 45° around), zoomable.
- Chunky low-poly diorama: grass slab on a layered soil base, cream backdrop.
- Warm, saturated palette: barn red, golden wheat, fresh greens, cream and dark-shingle farmhouse.
- UI: cream panels, brown outlines, rounded corners, Fredoka font (see `renders/` screenshots).
- Reference: `renders/PocketAcres_01..04*.png`, farmhouse close-up.

## Controls
WASD moves; the mouse does the precise work (decided after playtesting M2 — lining up tiles with WASD was fiddly).

| Action | Mouse + keyboard | Controller | Touch (planned) |
|---|---|---|---|
| Walk | WASD / arrows (or click the ground) | Left stick | Virtual joystick (bottom-left) or tap the ground |
| Run | Shift | B | — |
| Act on one tile / object | Left-click it — farmer walks over and does it | A (tile in front) | Tap |
| Act on many tiles | Shift + drag a box, release to start | — | Long-press (hold still ~0.5 s) + drag, lift to start |
| Cancel current job | Right-click or any WASD key | Move stick | Move the joystick |
| Select tool | 1–7, Shift + wheel, Tab, or click the hotbar | LB / RB | Tap hotbar |
| Zoom | Mouse wheel / + − | D-pad up/down | Pinch, or the + / − buttons |
| Wheelbarrow grab/park | Q or click it | Y | CART button or tap it |
| Use (keyboard-style) | E / Space | A | USE button |
| Sleep | Click the farmhouse steps (or E there) | A at the steps | Tap steps |
| Pause / settings | Esc or the gear button | Start | Gear button |

Hovering a tile shows a white outline and a "Click: …" prompt with what will happen.
Multi-select skips tiles where the tool does nothing and stops when seeds or energy run out.

## Core loop
**Morning → work the land → sell → sleep.**
1. Wake at 6:00 with full energy.
2. Hoe soil → plant seeds → water daily → harvest when ripe.
3. Load produce into the **farm truck** (limited cargo space) and drive to the village market.
4. At the market: sell the cargo, and buy seeds / supplies — the market is the **only** place to buy anything, and purchases also take truck space.
5. Sleep (or pass out at 2:00) → next day, crops grow.

## Systems (first version)
- **Day clock:** 6:00–2:00, 1 game-minute ≈ 0.7 s real time (one day ≈ 14 min).
- **Energy:** 100 per day; tools cost 2–4; eating restores.
- **Farm grid:** 0.5 m tiles on tillable soil. Tile states: grass → tilled → seeded → watered → growing stages → ripe.
- **Crops (start):** Turnip (3 days), Carrot (4), Wheat (5, regrows), Pumpkin (8). Each has seed cost / sell price.
- **Animals:** 2 cows (Daisy, Bella) + 4 hens wander the pen. They need **hay** (hay feeder along the west fence; hay from the market at 5 each, or your own wheat) **and water** (water trough just inside the gate; click to refill, 2 energy) — 1 of each per animal per night. Both markers bob over the feeder/trough until they're full. Fed hens lay an egg each by the coop overnight; fed cows can be milked next day (click the cow). Petting once a day and feeding raise hearts (0-5); hungry nights lower them. Egg sells 15, milk 45.
- **Hana (neighbour):** visits by the pen gate 9 AM-5 PM. First chat: intro + 12 hay. Daily chat gives friendship and a contextual tip.
- **Carrying & the wheelbarrow (decided 2026-12-06):**
  - By hand the farmer carries 12 items (seeds don't count). Heavy items (pumpkins, hay) can only be carried in the wheelbarrow.
  - The wheelbarrow (parked by the wheat field) carries 40. Click it or press Q to grab/park; the farmer pushes it in front of him at 85% speed; the load shows in the tray.
  - You can only park it if what's left fits in your hands and nothing heavy is in it.
  - Hay you buy (and Hana's gift) stays in the truck until you bring the wheelbarrow to unload it. Seeds unload automatically.
- **Chores panel:** clicking a chore pans the camera to where it's done, with a hint. The farmer doesn't move; WASD or a click brings the camera back.
- **Economy:** Start with 500 coins. No shipping bin — selling and buying happen only through the truck + market trip.
- **Farm truck (decided 2026-12-06):**
  - Parked at the east end of the farm path (where the road leaves the island).
  - Cargo capacity: 30 items to start (truck upgrades later: bigger bed, trailer).
  - Click the truck to open the loading panel: move produce from the basket into the truck.
  - "Drive to market": 1 game hour each way; market open 8:00–17:00. The farmer is away while driving.
  - Market screen: sell cargo at market prices, buy seeds/supplies (purchases fill truck space), then drive home; purchases unload into the inventory automatically.
  - Later: a drivable road and a real village scene, market price changes by day/season, special orders.
- **Save:** Auto-save each morning (JSON in user://).

## Milestones
| # | Name | Contents | Status |
|---|---|---|---|
| 1 | Walk the farm | Godot project, farm imported with collisions, farmer movement + anims, iso camera, lighting | ✅ done |
| 2 | Crop loop | Tile grid on the plot, hoe/plant/water/harvest (turnip + carrot), hotbar, day clock + lighting, sleep, inventory, styled HUD | ✅ done |
| 3 | Truck, market & save | Farm truck with cargo capacity, market trip (sell + buy seeds), wheat + pumpkin, produce basket, daily chores, autosave/load | ✅ done |
| 4 | Animals & neighbour | Cows + hens wander the pen, trough feeding (hay/wheat), eggs + milk, petting hearts, Hana + dialogue, title screen + new game, hover tooltips | ✅ done |
| 5 | Mobile | Touch joystick, USE/CART/zoom buttons, tap = click, long-press + drag select, pinch zoom, Android + Windows export presets (APK needs SDK setup, see docs/BUILDING.md) | ✅ done (build pending setup) |
| P1 | Feel & onboarding | 10-step first-day tutorial with Hana (card, 3D arrow, hotbar arrow, skippable, saved); sound effects, day/night music, birdsong + animal sounds (all synthesized placeholders, tools/synth_*.py); dust/splash/sparkle particles + floating "+1" text; settings/pause menu (volumes, fullscreen, touch mode, replay tutorial, save & quit); new farms start with a full feeder | ✅ done |
| P2 | Seasons & weather | 4 seasons × 28 days (Stardew-style), year counter; seasonal crops (see below), out-of-season crops wither at the season change; hotbar + market show only this season's seeds; nothing grows outside in winter; weather (sunny / cloudy / rain / storm / snow, forecast in the clock tooltip), rain waters the field; seasonal look (grass, trees, wheat, snow on roofs, decorative crops + flowers), rain/snow particles, lightning, rain + winter wind sounds | ✅ done |
| 3a-1 | Build mode on empty land | New farm choice (Blank canvas / Starter farm). Blank: 24×24 land with trees and rocks, Build mode (hammer button or B; clock stops): place/rotate the cabin, paint road and stepping-stone paths, erase, truck stop (must connect to the edge by road), draw a field (2×2 to 16 tiles) and resize it by its corners, clear trees (+5 lumber) and rocks (+4 stone). Truck drives your road; Hana waits by the stop; no animals until you build for them | ✅ done |
| 3a-1b | Smaller start, land for sale | You own the middle 10×10 of the 24×24 land; the ring around it is 12 wheat and rice parcels for sale (about 60 coins a tile: 1,700–2,900), bought with the Land tool. A country lane enters at the gate (south); your road must reach it. Drag the middle of the field to move it (crops come along) | ✅ done |
| 3a-look | Diorama look pass | Thick diorama slab (grass lip, soil, stone); rail fence around your land with a farm gate; wheat in soft rows, rice paddies, hay bales; untilled field bed with plank border; round trees and pines; grass, flowers and bushes on free land (seasonal); a worn path from the cabin door to the road; barrels, crates, woodpile and flower pots at the cabin; an old well (clear it for stone); countryside around the land: hedgerow, trees, pond and a village by the lane | ✅ done |
| 3a-2 | Animal pen, coop, barn | Pen tool: drag a fenced pen (3×3 minimum, up to 42 tiles, 250 coins) with a gate on the side nearest your cabin, a water trough and a hay feeder; resize by its corners, drag the middle to move it (coop and barn come along). Coop (600 coins) goes inside the pen and brings 2 hens; Barn (1,500 coins) goes against the pen with its door opening into it and brings a cow. One of each for now; placing again moves it. The farmer finds a way around buildings, fences, trees and the trough (grid pathfinding) and uses the pen gate | ✅ done |
| 3a-2b | Clearing tools | Hotbar on blank farms: axe (trees, 3 chops, +5 lumber, leaves a stump), shovel (stumps, +1 lumber), pickaxe (rocks +4 stone, the old well +6), scythe (weeds, sometimes hay). Weeds grow back (1–2 a morning, up to 20). Build mode's Clear tool removed | ✅ done |
| 3a-look2 | Country road | The village cottages are replaced by a dirt country road along the south edge: ruts and a grassy middle, utility poles and wires, a signpost and a little farm stand where your lane joins. The truck drives off east along it | ✅ done |
| 3a-3 | Build it yourself | Hardware store at the market (lumber 10, stone 15; rides home in the truck, so cargo space limits each haul). Coop and barn are now blueprints: place them in Build mode, bring the materials (coop 20 lumber + 5 stone, barn 50 lumber + 20 stone), click the site to lay them out, then build in sessions (1 hour + 10 energy each; coop 2, barn 4). The building rises stage by stage in scaffolding; animals move in when it's done. Pen still 250 coins. Upkeep comes later | ✅ done |
| 3a-3b | Clears what's in the way | Placing anything in Build mode removes trees, stumps, rocks and the well under it for half the materials; Erase does too. The tutorial's truck step no longer asks for a harvest | ✅ done |
| 3a-4 | Shed, upkeep, copper tools, truck, season length | Storage shed blueprint (30 lumber, 10 stone, 3 sessions): store crops, eggs, milk, hay; 50 → 100 → 200 (upgrades 40L+15S, 80L+30S). Seasonal upkeep: each new season buildings need a repair (coop 5L, barn 10L+2S, shed 5L; 30 min, 5 energy); until then hens/cows produce every other day and the shed holds half; never falls down. Copper hoe (450) and watering can (400) at the hardware store work 3 tiles in a row for one swing's energy. Machine depot: bigger truck bed (1,200, 45 cargo) then a trailer (2,500, 60). Season length 7/14/28 days in Settings; crop growth scales with it | ✅ done |
| 3a-check | Check-in pass | Fields for sale, verges and paddies follow the seasons (snow in winter, golden rice in autumn). Up to 3 coops; click a coop, barn or shed with its tool to pick it up and move it. Erase takes buildings down (two clicks): finished ones give back half their materials, stocked sites all of it; the shed must be empty. Phone performance parked on the whiteboard (PC keeps the full look) | ✅ done |
| 3a-tune | Leaner start | Starting land has 4 trees, 2 rocks and the old well; a tree gives 4 lumber (+1 from its stump), a rock 3 stone, the well 4; blank farms start with 400 coins; pen 300; barn 60 lumber + 25 stone. Aim: pen + coop around the end of week 1, barn in weeks 2–3 | ✅ done |
| 3b-1 | Animal ranch | Market's Animal ranch: hen 400, cow 1,500, arriving next morning (they bring their own hay and water). A coop holds 4 hens, a barn 2 cows; click a finished coop or barn for who lives there (hearts, fed), upkeep, and "make room" (coop 8: 40 lumber + 15 stone; barn 4: 80 lumber + 30 stone; an hour and 10 energy). Market shop list scrolls | ✅ done |
| 3b-2 | Sprinklers & silo | Sprinkler (800) and quality sprinkler (2,000) at the machine depot: place from the hotbar on a field tile; each morning waters the 4 / 8 tiles around; sickle picks it up. Silo blueprint (30 lumber, 40 stone, 3 sessions): holds 100 hay, tops up the feeder every night; scythe hay goes straight in; upkeep 4 stone | ✅ done |
| 3b-3 | Greenhouse | Greenhouse blueprint (4 × 4; 60 lumber, 40 stone, 20 glass; 6 sessions), unlocks in autumn of year 1, one per farm. Glass at the hardware store (40). Walk in through the door; its 6 × 6 beds grow any crop in any season (no withering at a season change), and rain doesn't reach them, so you water by hand or with a sprinkler. With a greenhouse the market sells every seed all year. Its door must open onto your land. Also: land can only be bought next to land you already own (a corner touch left a field you couldn't walk to) | ✅ done |
| 3b-4 | Iron tools & wheelbarrow tray | Hardware store sells the next tool level once you have copper: iron hoe (1,600) and iron watering can (1,500) work the whole 3 × 3 square around the tile you click; an iron hoe swing costs 1 energy instead of 2. Machine depot: bigger wheelbarrow tray (600), carry 40 → 60 | ✅ done |
| 3b-5 | Farmhouse upgrades & bigger bed | Click your house (not the doorstep, which is still "go to bed") for its window: go to bed, or grow it. Cabin → cottage (100 lumber, 50 stone, 8 glass, 5 sessions) → farmhouse (200 lumber, 120 stone, 16 glass, 8 sessions); materials go in at the first session, scaffolding goes up while you build, and you keep sleeping there. Same 3 × 3 footprint at every level. The cottage puts a bigger bed on sale at the hardware store (1,200: +20 max energy); the farmhouse's bedroom adds another +20 (max 140) | ✅ done |
| 3b-6 | Box van & trade-in | Once your pickup has its trailer, the machine depot sells a box van (7,000 list): 90 cargo and 45-minute market trips. Your pickup is traded in: half of what you paid for its bed and trailer comes off (so 5,150 after both). The depot also buys things back at half price: the trailer (back to 45 cargo; unload first if you're over) and sprinklers from your bag. Farm pickup / flatbed from the catalog folded into this: pickup → bed → trailer → van | ✅ done |
| 3b-7 | Tractor & attachments | Machine depot, once you own 2 of the fields for sale: tractor (6,000, comes with a full 100-fuel tank; it waits by the truck stop when you get home). Attachments: tiller (1,200), seeder (1,600: plants the seeds selected on the hotbar, or the first you have), harvester (2,500: ripe crops go into a 60-crop hopper). Click the parked tractor for its window: hop on, pick the attachment, fill the tank with fuel cans (30 each, 25 fuel, depot), tip the hopper into the truck. Driving: WASD or click; 30% faster than walking, no energy; the attachment works the 3 crop tiles under its bar as you pass, 1 fuel each. E hops off and parks it where you are. Other clicks wait until you hop off | ✅ done |
| 3c-1 | Machines | Three new Build-mode pieces, paid in coins when you place them (no build sessions; taking one down gives half back): preserves jar (1 × 1, 1,200, up to 4): up to 5 of a crop → pickles / relish / sauce / jam, worth 2 × the crop + 20; mill (2 × 2, 2,500): up to 10 wheat → flour (80); cheese press (1 × 1, 1,800, needs a barn): up to 5 milk → cheese (130). Ready the next morning: a sign shows "Working…" then "Ready!"; click to take them (as many as you can carry). New goods sell at the market and fit in the shed | ✅ done |
| 3c-2 | Kitchen | With the farmhouse, the hardware store fits a kitchen (3,000). Click your house → Kitchen: cook meals (30 minutes each) from crops and goods: veggie soup (2 carrot, 1 potato: +40 energy), omelette (2 egg, 1 tomato: +35), pancakes (flour, egg, milk: +60), cheese toast (flour, cheese: +80), pumpkin pie (pumpkin, flour, egg: +100). Meals go on the hotbar and don't count toward what you carry; pick one and press E (or Use) to eat it | ✅ done |
| 3c-3 | Journal: shipping log & Hana's requests | New Journal button (book, next to the hammer; key J). Shipping log: every item you've sold and the coins it made, plus milestones that pay a bonus the moment you reach them: first sale (+100), 100 things (+500), all 8 crops (+1,000), 10 home-made goods (+800), 10,000 coins earned (+2,000), 50,000 (+5,000). Hana's requests (blank farms): once she's at 2 hearts, on even days she may ask for something you can make right now (a crop in season, eggs, milk, or your machines' goods), due in 3 days, paying about 1.5 × its price + 50 and +5 hearts. Talk to her with the items to hand them over; miss the day and she lets it go | ✅ done |
| 3c-4 | Decorations & a tidier toolbar | Build mode's toolbar is now groups (Cabin, Roads, Field, Pen, Buildings, Machines, Decor, Truck stop, Land); a group with several tools opens a row of them above the bar, so it fits on screen. Decor: flower bed (40), hedge (30), bench (150), lamp post (200, lights up from 6:30 PM), scarecrow (120), birdbath (180), cherry tree (100). Click or drag to place on open ground, R turns them, Erase takes them up for half back. Hedges, benches, lamps etc. are walked around; flower beds aren't. House and barn paint colours are left for later | ✅ done |
| 3c-5 | Sheep & ducks | Animal ranch: duck (600, needs a coop you've made room in) lays a duck egg (45) each fed morning: click the duck to take it. Sheep (2,000, needs a barn you've made room in) grow wool (220) every 3 fed days: click to shear. They share the coop/barn room with the hens and cows, eat from the same feeder and trough, and have their own models, names and hearts. Wool and duck eggs sell at the market and fit in the shed | ✅ done |
| 3c-6 | Stable & horses | Stable blueprint (2 × 2, 50 lumber + 10 stone, 3 sessions; Buildings group): room for 2 horses. Horses (3,000 at the animal ranch) graze in your pen with the others and share the feeder and trough. Click one to ride it: nearly twice walking speed, anywhere on your farm; E hops off and it trots back to the pen. (A horse-drawn cart is left for later.) Also fixed: the cottage and farmhouse are bigger than the cabin, so paths now steer around their real walls | ✅ done |
| 3c-7 | Paint | Decor → Paint: click your house, barn, coop, shed or stable for a new coat (50 coins); each click moves to the next colour (barn red, sky blue, sage green, butter yellow, chalk white, lilac, walnut, then the original). The cabin keeps its board texture, tinted. Also: decorations can't go on the doorstep, the truck's loading spot, your land's gate or the pen gate. (Truck paint is left for later: the pickup is an imported model) | ✅ done |
| 3c-8 | Vintage roadster | From year 2 the machine depot sells a vintage roadster (8,000 list): only 20 cargo but a 30-minute trip, and a cream two-seater with red seats. Trading in works for any vehicle now: the pickup counts half its bed and trailer, the van or roadster half its price; you can switch between the van and the roadster (unload first if the new one is smaller) | ✅ done |
| 3c-9 | Play-test fixes | Clicking the door asks "Go to bed?" first. The market's shop side is tabs (Seed stall, Hardware, Machine depot, Animal ranch). Growing crops show a progress bar (green: watered today; orange: needs water; red: wilting), and hovering a crop says how many days are left. A growing crop left dry wilts and dies after 3 dry nights in a row (ripe crops don't mind; rain and sprinklers count). Settings: game speed 1× / 1.5× / 2× (everything runs faster), crop bars on/off. Pen tool: R moves the gate to another free side. Decor shows a see-through ghost where it'll go. Building sites take materials a bit at a time: click to drop off what you have; each session needs its share (also for house upgrades); taking a site down gives back what wasn't built with. Click the selected hotbar slot (or its number key) again to put the tool away: clicks then just walk (and pick ripe crops) | ✅ done |
| 3c-10 | Play-test 2 (part 1) | Build mode: letters no longer pick tools (WASD pans); number keys pick toolbar groups; the panel shows coins, lumber, stone, glass and energy. One home per farm: the Cabin tool moves it. A 3-day forecast sits beside the clock. The greenhouse's walls and roof hide while you're inside. Blank farms: watering takes water from the can (20 / 30 / 40 by level), filled at a well; Well building (20 stone, 1 session); the old well can't be broken up until you've built one | ✅ done |
| 3c-11 | More fields, more pens | Up to 6 fields (each 2×2 to 16 tiles): drag on open ground for a new one; corners resize and the middle moves the one you grab; Erase takes one up (you keep at least one). Up to 6 pens (300 coins each, 3×3 to 42 tiles), each with its own gate, trough and feeder; the silo tops up every feeder. One animal building per pen: coop (hens and ducks), barn (cows and sheep, against the pen) or stable (horses, against the pen; no longer free-standing). A pen holds its size in "tiles" of animals: hen or duck 1, sheep 2, cow 3, horse 4; the ranch won't sell past that, and a pen can't shrink below what its animals need. Erase takes up an empty pen (half back). Each pen's animals stay in it. Older saves: the one field and pen become the first of each; 2×2 buildings facing north or west now have their door outside them | ✅ done |
| 3c-12 | Chibi farmer, vehicle colours | The farmer is now a chibi: four outfits (Sprout: straw hat and overalls; Haru: kasa, samue and basket; Mochi: knit beanie and apron; Pip: rain hat and raincoat), each male or female (hair, lashes). Pick on New game, change any time in Settings → Farm (Classic keeps the old farmer). Made in Blender (blender/chibi_designs.blend → assets/characters/chibi_*.glb) and animated in code: walk, run, tool swing, riding, breathing, blinking, and little moments (stretch, wipe brow, yawn, happy). Vehicle colour: the machine depot has 8 colours; a new van or roadster comes in the one you pick, and Repaint (100) recolours the one you have, pickup included. Overnight messages name the pen ("The barn pen: 2 went hungry") | ✅ done |
| 5a | A farm that feels alive | **World:** cloud shadows drift over the land; trees and crops sway in the wind (more in rain and storms); butterflies by day (not in winter or rain); fireflies on summer nights; birds sit on the fences and fly off when you come close; chimney smoke in the morning, evening and all winter; windows light up at dusk; puddles in the rain that dry up by noon the next day; cherry petals drift in spring and leaves in autumn; a snowman by the house in winter; snow builds up on the roofs over winter's first days; warmer golden light at dawn and dusk; a soft miniature (tilt-shift) blur (Settings → Miniature blur); harvesting pops sparkles and leaves. **Farmer & animals:** the chibi farmer stretches, wipes their brow on hot afternoons or when tired, yawns late at night, and does a happy hop after a big harvest; hens and ducks scatter when you run past; hungry cows and sheep follow you round the pen; animals go into the coop / barn / stable at night (or lie down); now and then a well-fed pair has a baby (chick, duckling, calf, lamb, foal) that grows up in 5 days; a farm dog (or cat: Settings → Farm pet) follows you, sits when you stop, naps on the porch at night, and wags when you pat it. **Beyond the fence:** Hana strolls between her spot, your field, the pen gate and your porch; villagers walk the country road; the mail carrier comes up the lane to your new mailbox around 10 each morning; a little train crosses on a railway along the north edge; someone fishes from a rowboat on the pond; three village houses south of the road, with chimney smoke | ✅ done |
| 5b | Play-test 3 fixes | Hana matches your farmer (a chibi in her own outfit: Mochi, or Pip if you wear Mochi; the classic model with the classic farmer) and waits outside the gate beside the mailbox, talking to you over the fence (she no longer walks the farm; villagers and the mail carrier stay off it too). Buildings fade out when they hide you, the feeder / trough / eggs near you, or what's under the pointer. Wheelbarrow is optional: by hand you carry 12 things and one heavy thing (hay, pumpkin, melon) at a time, walking slower and losing 1 energy every 5 units while you lug it; the wheelbarrow carries more. Feeding: hens and ducks eat and drink every 3 nights, cows, sheep and horses every 2 (one hay and one water each). Fixed: parking the wheelbarrow swallowed sprinklers, materials and meals (older saves get them back) | ✅ done |
| 5c | Play-test 4 fixes | See-through now actually shows: hiding buildings swap to see-through copies of their materials (the engine's per-object fade didn't show on the Mobile renderer). Shed: a − n + stepper per item, then Store / Take that many (Store everything stays). Heavy things by hand are one at a time from the truck and the shed too. Journal and Build buttons sit in a small group at the left of the hotbar | ✅ done |
| 4a | The village | Three neighbours (Aiko the baker, Kenji the fisherman, Taro the schoolboy) pin requests on your mailbox (click it: the village notice board). Deliver for coins and friendship (10 hearts; gifts at 3, 6, 10). One drops by the mailbox each afternoon: talk over the fence. One festival a season on day ⅔ (Blossom Day, Firefly Festival with fireworks, Harvest Fair, Lantern Night): bunting and lanterns on the lane, the village gathers, enter a basket of up to 10 things (season favourites count double) for a bronze/silver/gold ribbon. Journal shows hearts, requests, the festival and ribbons. The walkable market stays parked as DLC | ✅ done |
| 6a | UI pass: farm market | New look for every window and the HUD: wooden frames round cream paper, kraft seed-packet labels, chalkboard price tags, a hanging wooden sign for titles, a striped awning over the market (skin made by `tools/make_ui_skin.py`). Windows pop in, buttons squish, the coin counter rolls. Top right is one slim strip (settings, coins, energy); what you carry shows under it for a moment when it changes, or on hover. Chores fold away. Toasts are short paper slips; a neighbour's note or a festival arrives as a postcard. The forecast marks festival day. Market rows are paper cards. Cutting tall grass now always gives hay (silo first) or a bundle of fibre, which the market buys | ✅ done |
| 6b | Lighting & depth (PC) | Forward+ on PC (phones keep the Mobile renderer): soft ambient occlusion, bounce light, soft shadows, warm sun / cool shade, a far haze that follows the zoom, a colour grade. Settings → Graphics: Auto / High / Low | ✅ done |
| 7a | Ground & crops | Grass shader (patches, blades, a little bump); dirt roads, the lane and the worn path painted in from a soft mask (uneven edges, no squares); furrowed tilled soil, darker and shinier when wet; the fields for sale grow full, tall wheat and corn (stalk clumps built in code, swaying; short in spring, harvested by winter). Corn replaces the rice paddies | ✅ done |
| 7b | Buildings | Barn, coop, shed (small barn), stable (open barn), silo, well and the mill (a Dutch windmill with turning sails) are Quaternius' LowPoly Farm Buildings (CC0), retextured with our own tileable planks, shingles and plaster (tools/make_textures.py). Paint still works. New decor: apple tree, windpump, water tower | ✅ done |
| 7c | Fences & meadow | Every field gets a low split-rail fence with an opening at the front; the fields for sale sit inside a grass verge and their own fence, so there's meadow between plots | ✅ done |
| 7d | Playtest fixes | Unclearable props (old well) block building; notice board moved to face the camera with notes and a "!"; market +1 for materials; splash fix; bag panel always visible; own-colour building ghosts; two-column pause menu | ✅ done |
| 7e | Hauling & pens | Farmer faces the board / Hana / visitors when talking; lumber and stone 5 at a time by hand (wheelbarrow carries more); the shed stores lumber, stone and glass and sites and upgrades draw from it; build menu shows sizes; "needs a pen" spelled out; barn/stable can go inside a pen as well as against it; click a pen's fence to put its gate there | ✅ done |
| 7f | Playtest fixes 2 | Buildings fade only when they really cover the farmer (or a feeder you're standing at), not when you're near them; farmer walks right up to the notice board; you choose where the old well goes when laying out a new farm | ✅ done |
| 7g | Art: farmer, houses, trees, props | Our own models, made in code in Blender (`tools/make_art.py` -> `game/assets/art/`, source `blender/pocket_acres_art.blend`), textured like the Quaternius buildings: cabin (board-and-batten, flower boxes, door canopy, stone chimney), cottage (plaster, porch, bay window, dormer) and farmhouse (two storeys, long porch with railings, two chimneys); paint, lit windows and chimney smoke still work. Trees: two round broadleaf, a poplar and a layered pine, with a darker underside; leaves still change with the seasons. A rounded tractor, a wheelbarrow and a country mailbox (by the gate and at the truck stop). Roofs (ours and the barns') get snow in winter. Brimmed hats on the chibi farmer are narrower and tipped back, so the face shows from the game camera. New art-review test: `-- --autotest=<folder> --art` | ✅ done |
| 7h | Playtest fix: walking to the notice board | Clicking the village notice board from inside the farm said "Can't reach that spot": the lane outside the gate counted as land you don't own, so the path finder couldn't get there. The lane is walkable now, and the board's reach is a little wider. The path finder also pads buildings, props, decor and the parked truck/tractor by the farmer's width (pen fences and greenhouse walls aren't padded, so gates and doors stay open), so routes no longer rub against a building corner and stick. The hay feeder label now reads "hay 2/3, one per animal" (it counts hay, not feeders: one feeder per pen). New test line: walk to the notice board from beside the house | ✅ done |
| 7i | Inbox fixes | **Truck panel:** Load 1 / Load 5 / Load all and Unload 1 / Unload 5 / Unload all per item. **Buying land:** the Buy / Cancel card sits just under the parcel's "For sale" price label (it follows the camera), not in the bottom-right corner. **Rest:** at the house (Rest button) or on a bench (click it), once a day: 1 game hour, +25% of max energy. **Past midnight:** tools (hoe, can, axe, pickaxe, shovel, scythe) cost double energy until you sleep; if energy runs out after midnight the farmer passes out and wakes at home with 75% energy (the 2 AM pass-out also gives 75% now). **Build mode, new Edit group:** *Move* (click a building, pen or field, drag or click where it goes; a coop/barn/stable brings its whole pen; costs 25% of the building's materials + 25% of the pen price, e.g. pen 300 → 75 coins; fields, unfinished blueprints and shifting a coop inside its own pen are free; always asks first; the pen and building tools' own moves charge the same), *Bulldoze* (replaces Erase, also in Roads and Decor; fields, pens and buildings ask first, half materials back as before), *Upgrade* (click the house, shed, coop, barn or stable: opens its window). In every building window Upgrade is now the first button ("Fully upgraded" when done). Number key 0 opens the 10th toolbar group. New icons: move, bulldoze, upgrade. New test block `_test_inbox_7i`. **Fixes after Marlon's first try:** moving the house no longer resets it (it kept only its position: the level, an upgrade under way and its paint were lost, so dropped-off materials looked gone); the farm's old stone well can be moved with Move (free, asks first) | ✅ done |
| 7j | Two kinds of field | **Build mode → Field** now has two tools. *Garden* (the old field): 2×2 up to 16 tiles, up to 6, vegetables only (turnip, carrot, potato, tomato, pumpkin, melon), hand work; the tractor leaves gardens alone. *Big field*: 28 to 49 tiles (the size of a land parcel), each side at least 4, up to 12; wheat and corn only; the tractor tills, plants and harvests it. By hand a big field is slow and tiring: the hoe and can cost double, planting or picking a tile costs 1 energy, and the farmer pauses 0.9 s between tiles (0.3 s elsewhere). Big fields have a weathered grey fence. Hovering or clicking a tile with the wrong seed says why ("Wheat grows in a big field…"). The greenhouse still takes any crop; the starter farm's one field takes anything. **Buying land:** in summer and autumn the card offers *With crop* (land price + 60% of what the standing crop would sell for, e.g. a 5 × 7 cornfield 2,100 → 5,900) or *Bare land* (the old price; the crop is lost). With crop, the parcel becomes a big field covering it, the crop tilled and planted (half grown in summer, ripe in autumn); trees and rocks on it are cleared. The price labels show both prices. Spring and winter: bare only. Field records carry `kind` ("garden" / "big"; older saves: garden). Tests: `_test_fields_7j`; the tractor test now works a big field with wheat; the shed test finds a free spot (the old (10,12) was under the field) and empties the shed before bulldozing it | ✅ done |
| 3b-x | Farm expansion | Decided 2026-12-09: the land stays at most 24 × 24 (a bigger lot loses the diorama feel). The 12 parcels for sale are the expansion | ✅ decided: no |
| 6+ | Content & polish | Shop/upgrades, building placement, festivals | |

## Seasons & crops
28 days per season, 4 seasons a year. Seeds are only sold (and only on the hotbar) in their season.

| Crop | Seasons | Days | Regrows | Seeds | Sells |
|---|---|---|---|---|---|
| Turnip | Spring, Autumn | 3 | – | 15 | 35 |
| Carrot | Spring | 4 | – | 25 | 50 |
| Potato | Spring | 5 | – | 30 | 70 |
| Tomato | Summer | 6 | every 3 | 40 | 35 |
| Corn | Summer, Autumn | 7 | every 3 | 60 | 45 |
| Melon (heavy) | Summer | 8 | – | 80 | 250 |
| Wheat | Summer, Autumn | 4 | every 2 | 20 | 30 |
| Pumpkin (heavy) | Autumn | 6 | – | 50 | 120 |
| Winter | nothing outdoors (the greenhouse grows anything) | | | | |

Weather odds of rain/snow: spring 25%, summer 15% (some storms), autumn 25%, winter 35% snow. Day 1 of a season is always clear.

## Roadmap (after phase 1)
| Phase | Focus | Planned contents |
|---|---|---|
| 2 | Seasons & weather | ✅ done (see P2 above) |
| 3 | Progression & upgrades | Things the player buys or upgrades with coins (see below) |
| 4 | Village | More villagers, the market as a place you visit, requests, small festivals |
| 5 | Art pass | Character look, UI polish, final music & sound |
| 6 | Release | Steam/itch page, Android build, trailer, store assets |

### Progression: buy & upgrade (phase 3)
The living catalog (prices, unlocks, 3a/3b/3c slices, your ideas) is on the whiteboard: https://claude.ai/artifact/PN74LnE9T7yLU4oYyJmvpm. The list below is the original summary.

**Decisions agreed 2026-12-07 (whiteboard is the source of truth):**
- Blank canvas: a new farm starts as empty land (a few trees/rocks to clear for wood and stone, ~24×24 tiles). The player places the cabin first, then paints the road (truck needs a road from the edge to its stop), draws fields and pens, and places every building. Today's hand-built farm becomes an optional "starter layout".
- Free placement in Build mode on a grid; fields and pens are resizable zones with minimum sizes. One control scheme for PC and phone (drag, big handles, on-screen rotate/OK).
- Shops in the village: Market (crops, seeds, hay), Hardware & carpentry (materials, tools), Machine depot (trucks, tractor, machines; buys used back at 50%), Animal ranch (animals, horses), Outfitters (clothes, later).
- You build buildings yourself: buy materials, haul them in the truck, place a blueprint, build in sessions (1 h + 10 energy each), see it take shape in stages; seasonal upkeep (skipped = half strength, never destroyed). Recipes per building size are on the whiteboard.
- Season length setting: 7 / 14 / 28 days (default 28; in Settings, per farm); crop growth scales with it. Unlocks follow achievements, not dates.
- 3a build order: (1) Build mode + grid on empty land, house/road/fields; (2) split the farm into placeable pieces; (3) materials + building loop + hardware store; (4) shed, copper tools, truck models, season length.

- **Storage shed** (requested 2026-12-07): bought, not there at the start. Drop off crops, eggs, milk and hay; take them out later. Upgrade levels raise its capacity (e.g. 50 → 100 → 200). Until then, the parked wheelbarrow (40) is your only storage.
- **Greenhouse** (requested 2026-12-07): the winter answer. A small glass house with its own planting tiles where any crop grows in any season, winter included, and never needs rain. A big purchase, unlocked after the first year's harvest.
- **Truck**: bigger bed, then a trailer (30 → 45 → 60 cargo).
- **Wheelbarrow**: bigger tray (40 → 60).
- **Tools**: better hoe / watering can that work several tiles at once and use less energy.
- **Field**: buy more plots to farm.
- **Animals**: buy more cows/hens, coop and barn upgrades.

## Out of scope (for now)
Combat, mining, multiplayer, romance, crafting trees, a second map.

## Decisions (2026-12-09)
- **Land size:** stays at most 24 × 24, for the diorama feel.
- **Farmer look:** move to a chibi farmer. Four rendered options (A Sprout, B Haru, C Mochi, D Pip) are in renders/chibi; waiting on the pick.
- **Vehicle colours:** choose the colour when you buy a vehicle. (The pickup's body is one flat-colour material, so recolouring it is easy after all.)
- **Music:** the placeholder loops stay; music is the last thing to improve.
- **Business model:** one-time purchase, with DLC later.
- **Phase 4:** the walkable market is parked as possible DLC.
- **Phase 5 (art pass):** the priority is a finished look and a farm that feels alive (ideas being discussed).

## Open questions
- Which chibi farmer (A–D, or a mix)?

## Out of scope (for now)
Combat, mining, multiplayer, romance, crafting trees, a second map.

## Open questions
- Character: keep the Quaternius farmer, or commission/make a cuter chibi farmer?
- Seasons: 4 seasons × 28 days, or shorter (4 × 14) to suit short sessions?
- Music: the synthesized loops are placeholders. Replace with a commissioned or licensed cozy soundtrack before release.
- Mobile monetisation (premium vs free + cosmetics) – affects UI decisions later.
