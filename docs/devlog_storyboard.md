# Devlog storyboard: "Making Pocket Acres" (YouTube, 5–10 min)

A note for later. This is one long video that tells the whole journey, from the first concept render to the finished game. Devlog posts (#1, #2, …) stay short. This video is the "director's cut" that ties them together.

## What we collect as we go (so the video is easy to make later)
- **One tagged build per milestone/phase.** Each one gets a git tag (`build-m1`, `build-m5`, `build-phase1`, …). Any old build can be checked out and re-recorded later at full quality.
- **One clip per build** with the `--cinematic` autotest mode (Godot Movie Maker, 1080p30). Raw files go in `renders/devlog/` (git-ignored; back them up).
- **Before/after stills** of anything that changes a lot (the house, textures, the UI, lighting).
- **A notes line per build** (below): what changed, why, and any funny bug worth showing.

## Video outline (target ~8 min)
| # | Segment | Length | Footage / visuals | Voice-over idea |
|---|---------|--------|-------------------|-----------------|
| 1 | Cold open | 0:20 | Best-looking final gameplay, then smash cut to a grey Blender box | "This farm started as a single render…" |
| 2 | The idea & references | 0:45 | Reference images, mood board, the 4 concept screenshots | Why cozy, why isometric, why a diorama |
| 3 | Concept renders in Blender | 0:50 | Timelapse of the farm being built, the house we threw out vs the one we kept | Picking the look first |
| 4 | First playable (M1) | 0:50 | Farmer walking, tilling with WASD, missing tiles | The "lining up tiles is annoying" problem |
| 5 | Mouse farming & multi-select (M2) | 0:45 | Click to farm, Shift+drag a whole field | Fixing it by listening to playtesting |
| 6 | The truck & the market (M3) | 0:50 | Loading cargo, driving away, the market panel | Why selling only through a truck makes trips matter |
| 7 | Animals, Hana, the wheelbarrow (M4) | 1:00 | Feeding confusion → feeder/trough markers; pumpkins too heavy | Design changes that came from confusion |
| 8 | Phone controls (M5) | 0:30 | Joystick, long-press select, pinch zoom | Making one game for PC + mobile |
| 9 | Making it feel good (Phase 1) | 0:50 | Side by side: silent vs sound + particles, the tutorial | "Juice" |
| 10 | Seasons, village, art pass (Phases 2–5) | 1:30 | Filled in as we build | |
| 11 | Release & what's next | 0:30 | Store page, trailer bits | Call to wishlist/follow |

If it runs long, segments 4–8 can share one "Building the core loop" montage. Short-form cuts (Shorts/TikTok) come straight from single segments.

## Build log (fill in as we go)
| Build | Date | Git commit/tag | Clip | Notes |
|-------|------|----------------|------|-------|
| Concept renders | 2026-11 | — | renders/PocketAcres_0*.png | 4 concept shots; house swapped |
| M1–M5 + textures | 2026-12-07 | 1bd71a0 | devlog1_raw.avi | Devlog #1 clip; textured look restored |
| Phase 1 (tutorial, sound, VFX, settings) | 2026-12-07 | tag build-phase1 | (record with --cinematic; now has sound) | Tutorial card + arrows, particles, music |
| Phase 2 (seasons & weather) | 2026-12-07 | tag build-phase2 | renders/autotest s00–s05 (--seasons) | Same farm in 4 seasons = great montage shot; rain/storm/snow |
