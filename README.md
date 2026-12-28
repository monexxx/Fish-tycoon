# Fish Tycoon

A Roblox tycoon game. You rebuild Grandpa's burnt fishing shack, catch fish by hand, sell them on a conveyor, then hire crews and boats until the business runs itself. After that you open new islands, starting with the River. Place ID 139586194519252.

> **Warning: saving is switched off in the current build.** A test leftover in the Data script, [line 249](game/ServerScriptService/Server/Data.lua#L249), reads `if false then -- FT temporary isolated QA`. The normal line is `if game.PlaceId ~= 0 then`. Put it back before publishing.

## Start reading here

1. [docs/playtest-2026-12-28.md](docs/playtest-2026-12-28.md): a 91-minute test run, the biggest problems, every price and fish value.
2. [plans/Worlds and voyages.md](plans/Worlds%20and%20voyages.md): the proposal for the islands and about 100 hours of play.
3. [plans/Fish Tycoon v3 review.md](plans/Fish%20Tycoon%20v3%20review.md): what the River should become.
4. [game/ReplicatedStorage/GameConfig.lua](game/ReplicatedStorage/GameConfig.lua): all prices, upgrades and fish.

The newest game plan is not in this branch yet. `plans/GAMEPLAN-2026-12-14-old.md` is an old version.

## Folders

| Folder | What is in it |
|---|---|
| `game/` | **The current scripts**, all 69, copied from Studio on 28 December 2026 (place version 138). Folders match the game. `.server.lua` is a Script, `.client.lua` a LocalScript, plain `.lua` a ModuleScript |
| `src/` | Older scripts from 15 December, for history only |
| `plans/` | Team rules, job queue, reviews and older plans |
| `docs/` | Playtest report, screenshots and the workshop drawing |
| `art/` | Icons, thumbnails, UI, fish pictures, house references and blueprint |
| `models/` | House models: Blender file, GLBs and previews |
| `hotbar/` | Tool icons |

`work-visuals.txt` is a small code note for the cargo visuals. `game/ServerStorage/_Leftovers_2026_12_22/` is an old copy, not used by the game.

## Good to know

- The scripts alone can't rebuild the game. The world, meshes, lighting and effects are in the Roblox place.
- There is no automatic sync with Studio. Compare with Studio before you change anything there.
- Older notes mention folders and pictures that are not here. Downloaded asset packs and screenshots of other games were left out on purpose.
- No player saves or passwords are included.
