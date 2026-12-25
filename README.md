# Pocket Acres

A cozy isometric farming sim made with **Godot 4.7** (Mobile renderer) for PC and mobile.

## Folders
| Folder | What's in it |
|---|---|
| `game/` | The Godot project — open `game/project.godot` |
| `blender/` | Source farm scene (`pocket_acres_farm.blend`); our own models (`pocket_acres_art.blend`, rebuilt by `tools/make_art.py`) |
| `docs/` | Design doc and tools (HUD mockup script) |
| `renders/` | Concept screenshots |

## Run it
Open `game/project.godot` in Godot 4.7 and press F5.
Controls: WASD / left stick to walk, Shift to run, mouse wheel or +/- to zoom.

## Updating the farm art
1. Edit `blender/pocket_acres_farm.blend`.
2. In Blender's Text Editor, run the `export_godot.py` text block. It writes `game/assets/farm/farm.glb`
   (flattens procedural colours, clears the playable plot, adds `-colonly` collision boxes) and then reverts the file.
3. Godot re-imports automatically.

## Updating our own models
Run `blender -b --factory-startup --python tools/make_art.py -- [names] [--preview] [--save]`. It rebuilds the houses, trees, tractor, wheelbarrow, mailbox, hand tools and pond dock into `game/assets/art/` (`--preview` renders them to `renders/art_models/`).

## Smoke test
`Godot --path game -- --autotest=<folder>` walks the farmer around, saves screenshots and a position log, then quits.

## Credits
3D assets: Kenney (Nature Kit; Watercraft Kit rowboat; Train Kit trains and track; Car Kit road traffic; all CC0) and Quaternius (Ultimate Modular characters, Animals, LowPoly Farm Buildings; all CC0), retextured with our own textures (`tools/make_textures.py`). Everything else (chibis, houses, trees, tractor, wheelbarrow, mailbox (`tools/make_art.py`), truck, UI skin, crops in the fields, the pond dock, farm machines, sheep and horses, weather clothes, the music (`tools/synth_seasons.py`), sounds, including the train whistle) is made for this project, except the button click / hover / switch sounds from Kenney's UI Pack (CC0). See `game/assets/licenses/`.
- Kenney Furniture Kit (CC0): furniture inside the house, `game/assets/furniture/`
