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
| Select tool | 1–7, mouse wheel, Tab, or click the hotbar | LB / RB | Tap hotbar |
| Zoom | Ctrl + wheel / + − | D-pad up/down | Pinch, or the + / − buttons |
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
| 6+ | Content & polish | Seasons, weather, shop/upgrades, building placement, festivals | |

## Roadmap (after phase 1)
| Phase | Focus | Planned contents |
|---|---|---|
| 2 | Seasons & weather | Spring/summer/autumn/winter with seasonal crops, rain (waters crops for you), season change on the calendar |
| 3 | Progression & upgrades | Things the player buys or upgrades with coins (see below) |
| 4 | Village | More villagers, the market as a place you visit, requests, small festivals |
| 5 | Art pass | Character look, UI polish, final music & sound |
| 6 | Release | Steam/itch page, Android build, trailer, store assets |

### Progression: buy & upgrade (phase 3)
- **Storage shed** (requested 2026-12-07): bought, not there at the start. Drop off crops, eggs, milk and hay; take them out later. Upgrade levels raise its capacity (e.g. 50 → 100 → 200). Until then, the parked wheelbarrow (40) is your only storage.
- **Truck**: bigger bed, then a trailer (30 → 45 → 60 cargo).
- **Wheelbarrow**: bigger tray (40 → 60).
- **Tools**: better hoe / watering can that work several tiles at once and use less energy.
- **Field**: buy more plots to farm.
- **Animals**: buy more cows/hens, coop and barn upgrades.

## Out of scope (for now)
Combat, mining, multiplayer, romance, crafting trees, a second map.

## Open questions
- Character: keep the Quaternius farmer, or commission/make a cuter chibi farmer?
- Seasons: 4 seasons × 28 days, or shorter (4 × 14) to suit short sessions?
- Music: the synthesized loops are placeholders. Replace with a commissioned or licensed cozy soundtrack before release.
- Mobile monetisation (premium vs free + cosmetics) – affects UI decisions later.
