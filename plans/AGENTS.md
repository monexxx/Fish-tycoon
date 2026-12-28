# AGENTS.md: brief for ChatGPT / Codex working on Fish Tycoon

You are helping the owner build **[🎣] Fish Tycoon**, a Roblox fishing tycoon (placeId 139586194519252). Claude Code also works on this game. You share the same files and the same Studio, so follow these rules.

## How you reach the game
- **Roblox Studio:** through the `roblox_studio` MCP server (Roblox's official StudioMCP).
  - Studio must be open with the place.
  - First call `list_roblox_studios`. Pick "Fish Tycoon (placeId: 139586194519252)" and pass its `studio_id` to every call.
  - The id changes every time Studio is reopened.
  - The main tools are `execute_luau` (Edit / Server / Client), `script_read`, `script_grep` (param `query`), `multi_edit`, `start_stop_play`, `screen_capture` and `get_console_output`.
- **Files:** this folder (`Fish Tycoon Studio`) holds the rules and plans. Art and models are in `..\Fish Tycoon Art`. The knowledge base is in `..\Roblox Playbook` (an Obsidian vault).

## Read these first
1. `GAMEPLAN.md`: the current plan, the loop redesign and the bug list. **This is your priority list.**
2. `COMPANY.md`: team rules and Studio facts.
3. `QUEUE.md`: job history and what was done when.
4. `Job3 Shack Tycoon spec.md`: tiers, buttons and sizes (80×80 plots).

## Hard rules
- **Never save, publish or delete the place.** the owner does File > Save / Publish himself.
- **One job at a time.** Do exactly what the owner asked, then stop and report.
- **Coordinate with Claude:** before starting, add a line at the top of `QUEUE.md`: `## CODEX working: <job> (<date time>)`. When finished, change it to `## CODEX done: <job>` with 3–5 lines on what changed (scripts, lines) and what is untested. Don't edit scripts Claude is working on, if its QUEUE line says so.
- Server-authoritative: never trust the client for money, buys or catches. Validate every RemoteEvent.
- Hide, don't delete: unfinished upgrades get `Hidden = true` in GameConfig.Buttons; their code stays.
- Only Blender-made models go on the plot. No beige placeholder boxes. the owner hates them.
- Test in Play after every change (start_stop_play) and check `get_console_output` for errors. Then stop play.
- Player data does NOT load in Studio unless "Enable Studio Access to API Services" is on. Use the test hook in ServerStorage._StudioTestHook / fake state for tests, and say what you couldn't test.
- Don't copy other games' names, art or text. Inspiration only.

## The game, in short
- Island with 6 plots of 80×80 studs in a ring (corners at ±127.3, sides at ±180). Each plot faces the sea on its +s side. The hub with the Fish Shop is in the middle.
- Loop: fish (click the water; there's a reel minigame) → the backpack (10 fish) → sell at your Fish Stand (customers buy) → buy plot buttons.
- Plot start: burnt ruins. Button 1 is the free Fish Stand, then Clear Debris. Then the **shack kit**: 28 Blender pieces, each its own button (`Kit_Deck`, `Kit_Pier`, `Kit_Stairs`, walls, `Kit_Door`, `Kit_Window1-4`, roof, decor).
  - The pads are in a U-path around the house (`TycoonBuilder.ButtonSpots`).
  - The shack is the last stage for now; a "More coming soon" sign appears and rebirth unlocks (`GameConfig.ShackIds`).
- Rods (Kind "Rod"), Charts (waters, Kind "Water") and Boats unlock after the shack. Rebirth rods/charts are at R1/R3/R5/R10.
- Key scripts:
  - ReplicatedStorage: `GameConfig`, `Client.UIKit`, `Client.AutoEmote`
  - ServerScriptService.Server: `Plots`, `Shop`, `Data`, `Customers`, `Combat`
  - ServerScriptService: `TycoonBuilder`
  - ServerStorage: `WorldBuilder` (use `BuildHub()`, NOT `BuildAll()`), `HouseModels.Kit.<Id>`
  - StarterPlayerScripts: `GameUI`, `FishingClient`, `SeaMapClient`, `AutoEmoteClient`

## Style
- Bright, cartoony, kid-friendly.
- UI: yellow/orange title tabs, navy (#1a2238-ish) strokes, UICorner 16, UIStroke 3, a soft offset shadow, rarity colours (Common grey, Uncommon green, Rare blue, Epic purple, Legendary gold, Mythic red).
- Mobile friendly: Scale sizing, TextScaled with UITextSizeConstraint.
- Hotbar/tool icons: 3D with a black outline (`..\Fish Tycoon Art\icons\hotbar`).

## Inspiration the owner collected
`..\Fish Tycoon Art\refs\tycoon_inspo\inspo_1..9.png`: screenshots from other tycoon games (e.g. a "letter from Dad" intro with starter cash, and a stand with CLICK / UPGRADE buttons and a price right on the stand). Use the ideas, not the look.

## Report format (when you finish)
- What changed (script names + what)
- How you tested it
- What is untested
- Anything the owner must do (save, publish, settings)
