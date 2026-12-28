## CODEX done: v3 upstairs crew and River review
StationWorkers, ConveyorFlow, GameConfig and TycoonBuilder updated directly in Studio. Local repo predates v3.
Four stations verified on isolated full builds. Data restored. River bank preview only.
Pending natural hire order, night catches, trophies and clean run. Not published.
## CODEX done: Cargo stages and tackle box
Customers shows server pricing and iced, packed and premium visuals. GameUI updates inventory, rebirth, index and pad arrows.
Optional Arcade Blaster after Turbo Motor. Playtested on simulated iPhone 13, payout matched. Physical phone and persistence untested.
Data restored. Save pending.
## CODEX done: First sale and upgrade feedback
GameUI and Customers show progress, lead fish and crew status. GameConfig shows actual feed intervals.
FishingClient displays personal discovery progress. iPhone 13 simulation tested two payouts, crew and synthetic discovery.
Data restored. No real cast or physical phone test. Studio save pending.
## CODEX done: Market, daily chest, stats and dock clearance
MarketUpgrade and WorldBuilder rebuilt the porch and chest. GameUI split badges and muted sales.
GameConfig retired the obstructing ring. Checked legacy rebuild, sales and daily reward in isolated Studio.
No publish.
## CODEX done: Indoor hall and dock crew (2026-12-15T20:53:05)
WorkshopWings and TycoonBuilder enclose the line, with 18-stud gallery lift in Plots.
CrewHire and CrewCrate run in Customers. Data and Fishing apply collection luck. DockCrew and GameUI show progress.
Isolated tests passed. Reconnect, mobile and multiplayer still need testing.
## CODEX tested: Conveyor and full plot workshop
## CODEX done: Interior progression and marina
GameConfig, Plots, TycoonBuilder, GameUI, Customers and ServerStorage.Marina. Edge stand, indoor pads, packing counter, shelf, chart wheel, pier branches.
Three simulated purchase sequences 59 each, all boats launched. Full stocking and customer sale, mobile and multiplayer still need testing.
No save or publish.
## CODEX done: Island house boats rods market
WorldBuilder, OpenSea, TycoonBuilder, Combat flag boundary, MarketUpgrade, RodModels, Boats. Deck 81 x 60.75, island 928.
Play tested launches, pontoon W, zone seams, entry clearance. Mobile, other driving and multiplayer unverified.
No save or publish.
## CODEX done: Bubble Trail HUD
GameUI uses Bluegill 136042077868437. Office/Catch HUD.svg updated.
Play tested 3/10, clean console. Mobile and 25 slots untested.
No save or publish.
## CODEX done: Harbor layout, map, shop, gear and HUD
WorldBuilder and TycoonBuilder now use 96 stud plots and 1.2x kit, double entry and inland market. Plots, Customers, GameConfig handle spawn, odds and boat replacement.
GameUI tide tank, SeaMapClient islands, MarketUpgrade shop, Cosmetics cash purchases disabled. Office/index.html and Catch HUD.svg created.
Studio tested both door clearances, full plot, map, HUD and odds. Phone, actual travel, customer path and sales need testing. No save or publish.
## CODEX done: Harbor Shack and floor two (2026-12-15)
ServerStorage HarborDetails, HarborLoft, HarborFishing. GameConfig, TycoonBuilder, Plots, GameUI, FishingClient and Customers edited.
Tested rapid builds, upstairs/downstairs, client cast/reel start, Fish Stand and drying rack, 15 simulated progressions. Original Data restored.
Later Studio captures had a white world even in Edit. Verify rendering before release. Multiplayer and persistent rejoin untested.
## CODEX done: Shack entry, stand and buttons (2026-12-15)
GameConfig.VisibleButtons, Plots.TryBuy, GameUI and Shop now gate three paths, purchases and business rebirth.
TycoonBuilder and Customers now place the stand out front, animate the door and separate pads. Blender changes are separate.
Three disposable Studio sessions, 15 simulated runs, stand sale and avatar entry passed. Data restored. Multiplayer, legacy saves and timed balance untested.
Check stand lettering and asset 81504106. the owner to save in Studio.
# Job queue (standing order from the owner, 2026-12-13 09:59)

Auto-advance: run one worker at a time, and start the next job as soon as the previous one reports.

**After each job**
- Report to the Leader and the owner: what changed, what was tested, what wasn't.
- docs-keeper updates the Obsidian playbook.
- Remind the owner to use File > Save.

If a job needs a design decision from the owner, ask the Leader and skip to the next job.

| # | Job | Worker | Status |
|---|---|---|---|
| 2a | Catch pose + Mythic cinematic | cutscene-animator | ✓ done |
| — | Move VFX packs to ReplicatedStorage.VFXLibrary | (lead) | ✓ done |
| 2b | Rarity effects from VFXLibrary | vfx-artist | ✓ done (Rare/Epic rays faint on sand; Mythic flash strong) |
| fix | Biggest-fish leaderboard DataStore warning (SetAsync UserIds on that store) | gameplay-scripter | ✓ done (write path only testable live) |
| docs | Obsidian notes for jobs 2a, 2b and the fix | docs-keeper (haiku) | do with Job 3 |
| 3 | Shack rebuild tycoon: burned shack → cabin → beach house → sea mansion, many floor buttons around the plot, username sign | gameplay-scripter (logic), then world-builder (pieces) | queued |
| infra | Rojo + VS Code + git: scripts as files, live sync (the owner suggested VS Code). Run after Job 3, not during it. | gameplay-scripter | queued |
| 4 | Grandpa intro: rusty rod + shack key, leads to the burned shack | cutscene-animator (+ npc rig) | queued |
| 5 | Workers who sell your fish for you | npc-programmer | queued |
| 6 | Bunker with 5 upgradable tanks (size classes) | gameplay-scripter + world-builder | queued |
| 7 | Crew that auto-fishes | npc-programmer | queued |
| 8 | Drive your boat (already exists; polish) | gameplay-scripter | queued |
| 9 | Bigger island + cars (simplified) | world-builder + npc-programmer | queued |
| 10 | Battleships vs pirates | gameplay-scripter | queued |
| 11 | Glass tunnel (bunker endgame) | world-builder | queued |

## WORKFLOW (the owner 11:26: make one the playtester)
Every build job goes through these steps:
1. Mia pre-flight check.
2. Worker builds.
3. qa-tester plays it like a player (walks onto pads, screenshots next to the avatar).
4. Mia post-check.
5. Report to the owner.
Bugs found go back to the same worker before the next job.

## PLAYTEST 18:20: the fix list for the next job
1. The house reads SMALL on 80×80 (about 30×25 visible). Scale the kit up about 1.3–1.4× (Model:ScaleTo on the whole set, door ≥ 8) and centre it. Re-place the pads around it.
2. The WallRight pad at (184.6, 6.6, 26) on Plot5 is "Path Blocked". Pads should read in sequence; fewer, smaller sign boards.
3. The door panel may block the doorway. Make it CanCollide off or swung open.
4. Guard Plots.Claim against a nil plot (Plots:458).
5. The pier looks plain and disconnected from the house; the camera is cramped inside.

## DONE 18:05: shack kit placed + a button per piece
- 28 Kit_* buttons (Deck $10 → Life Ring $695, about $4.7K total). Cabin is now $6.5K, and tiers 2–4 were raised.
- Pads are in TycoonBuilder.ButtonSpots. Old saves migrate via GameConfig.LegacyButtons.
- Combat half=40. Customers z 38/39.
- NOT yet checked by eye: pad placement and the house look in play (screenshots came back white because Studio was covered).
- NEXT: the Playtester (sonnet) walks tier 1, with Studio visible on screen. Then the hotbar icons hook-up (ui-designer). Then the Cabin kit (blueprint first).

## DONE 17:50: island + 80×80 plots
- Plot centres: corners (±127.3, ±127.3), sides (±180, 0). Island radius 224. Water at s≈51.
- WorldBuilder: use BuildHub(), NOT BuildAll(), which would rebuild the Zones.
- TycoonBuilder: SEA=12 offset; the dock now runs s 34→78. The inland layout still only fills the middle 56, so the next job uses the full ±40.
- Still to fix: Combat.lua `half = 28` → 40, and the Customers start z 26/27 → ~38.
- A ring road would fit at r 118–135.

## ORDER NOW (the owner 16:02: plots 80×80)
1. art-communicator: shack blueprint (80×80 plot)
2. house team: rebuild the pieces to the blueprint
3. world-builder: bigger island + 80×80 plots (Job 9 layout part; roads and cars later)
4. world-builder + scripter: place the shack pieces + a button per piece
5. Playtester + Mia

## NOTE (the owner 16:01): "in the long run the island should be a lot bigger"
- Feeds Job 9 (bigger island + cars).
- Plan it so it can still grow later: room for the roundabout, roads, more plots, bigger plots if wanted, and the bunker entrances.
- Do it after Job 3, not mid-house. The Skeptic and Accountant should size it first.

## SMALL JOBS (fit in between big steps; report them together in one note)
- [x] docs-keeper (haiku): Obsidian notes for today (Update 6, 4 lessons, hires)
- [x] gameplay-scripter (sonnet): per-player portal prompt text (TravelDockClient; buying untested because Studio data doesn't load while API access is off)
- [ ] qa-tester (sonnet): Uncommon catch effect + walking onto tycoon pads by touch (after the shack is re-placed)
- [x] (done 11:45: menu, wheel and G key gone; auto wave on stage complete; auto cheer after a Legendary/Mythic catch; yawn skipped) gameplay-scripter: REMOVE emotes as a player feature (menu/button/shop/UI). Keep only automatic ones:
  - cheer on a Legendary/Mythic catch, only if it doesn't clash with the catch cinematic
  - wave when a house stage is completed
  - yawn/stretch after idling at home
  Ignore old emote save data without errors. After the shack placement. Playtester checks it.
- [ ] researcher: Sell Lemons wiki. The fetch was blocked (Fandom 402 for bots). Rerun by reading the page in Chrome (Claude in Chrome get_page_text) after the art-communicator is done with Chrome.
- [ ] HOTBAR ICONS (the owner 11:39): 3D-style icons with a thick black outline for every hotbar item (each rod incl. the rebirth rods, plus any other tools).
  Items (checked 11:42): 12 rods (Broken, Wooden, Bamboo, Fiberglass, Carbon, Fly, DeepSea, Golden, Trident, Volcanic, Celestial, Cosmic) and the Blaster (from Combat). The prompt is posted in the thread.
  1. The Leader generates an icon sheet in ChatGPT (transparent background, same angle/lighting).
  2. The ui-designer cuts, uploads (upload_image) and hooks them into the hotbar/backpack UI.
- [ ] vfx-artist: Rare/Epic rays easier to see on bright sand
- [ ] qa-tester: 2-player view of the catch animation (if cheap)

## 🕔 CLOCKED OUT (the owner 12:45 local). Do NOT auto-resume at 17:00. Wait until the owner says go, then go SLOWLY.
One job at a time, cheap model where possible.

NEW HOUSE APPROACH (the owner 15:24):
- Houses are a MODULAR KIT: separate walls, floors, roof pieces and so on, each its own button.
- They're guided by a full-house BLUEPRINT sheet from the ChatGPT Art Designer: a top-down floor plan plus front/side elevations with stud measurements on the 56×56 plot, so every piece lines up.
- First step after "go": the art-communicator gets the shack blueprint from ChatGPT, then the house team rebuilds the pieces to it.

Where things stand:
- House pieces: all 39 GLBs and manifest.json are in Fish Tycoon Art\models\house\pieces\. The house builder was stopped before his final check (assembled-from-pieces render and exploded preview).
- The game still has the OLD small shack placed (HouseModels v1).

Next steps, in order:
1. Mia pre-checks the button plan from the manifest.
2. The scripter adds a button per piece (structure first, cheap prices).
3. The world-builder uploads the pieces, places them and moves the ClaimPoint/SpawnPoint (see the spec SIZES).
4. The Playtester.
5. The hotbar icons hook-up (13 icons ready in Fish Tycoon Art\icons\hotbar\, done by Prompt Master via ChatGPT): the ui-designer uploads them and sets TextureIds.
6. The Rare/Epic rays tweak.

Open question for the owner: how are waters unlocked once the plot gates are removed? The lead's proposal is to pay once at hub portals.
