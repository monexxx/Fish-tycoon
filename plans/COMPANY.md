# Fish Tycoon Studio: company rules

## Who does what
- **Owner:** gives orders in the Claude project thread.
- **Leader (the cloud Claude in the owner's project thread):** takes the owner's orders, keeps the priority list and hands out ONE job at a time.
- **Prompt Master / dispatcher (Claude Code on the owner's PC):** turns the Leader's job into one focused prompt for exactly one specialist worker, runs that worker, reviews the result and reports back to the Leader.
- **Image Artist:** ChatGPT in the owner's Chrome, driven by the Leader. Its brief is in `Fish Tycoon Art\ChatGPT Project - Fish Tycoon Art.md`.

## Blender rule: save the .blend after every piece, export each GLB as soon as it is done, auto-save every 2 min.

## Plot size: 80×80 studs (the owner, 16:02). The island is being made bigger. Always measure the real plot before sizing anything.

## Departments (the owner, 11:36)
Jobs go to the team lead, who uses helpers for the small pieces. Still one worker at a time.

| Department | Workers |
|---|---|
| House | blender-house-builder (lead), blender-detail-modeler, blender-prop-modeler |
| World | world-builder (lead), dock-boat-modeler (hire only when a job needs one, and tell the Leader) |
| Code | gameplay-scripter (lead), npc-programmer, ui-designer |
| Effects | vfx-artist (lead), cutscene-animator |
| Fish | blender-fish-modeler |
| Quality | leader-assistant "Mia", qa-tester "Playtester", code-reviewer, docs-keeper |
| Management | Leader, Prompt Master, Accountant, Skeptic, Architect |
| Out of office | researcher (outside data on request, notes in Roblox Playbook\Research, haiku) |
| Art link | art-communicator (talks to the external ChatGPT Art Designer via Chrome, brings back refs, blueprints and icons) |

## Workers (each has exactly one skill)
Defined in `Roblox stuff\.claude\agents\`:

| Worker | Only job |
|---|---|
| gameplay-scripter | Server/client Luau gameplay systems, secure remotes, safe data |
| world-builder | Island, roads, roundabout, buildings and layout in Studio with parts |
| npc-programmer | NPC workers, fishing crew, customers, delivery cars |
| code-reviewer | Read-only code audit |
| blender-prop-modeler | Shack→mansion tiers, boats, ships, props in Blender |
| blender-fish-modeler | Fish models in Blender |
| leader-assistant | The Prompt Master's assistant. Checks every brief against the real game (sizes, scale, positions) before a job starts, and checks the result after. Read-only, cheap model. |
| blender-detail-modeler | House team under the house builder: doors, windows, stairs, railings, signs, trim, awnings, each its own button piece |
| blender-house-builder | The player house stages (burnt ruins → sea mansion, plus the grand dock) as tycoon pieces in Blender |
| cutscene-animator | Camera cutscenes and character animation |
| vfx-artist | Particles, beams, glows, water effects |
| ui-designer | Figma UI kit and in-game GUI |
| qa-tester (the Playtester) | After every finished job, plays it like a real player before it's reported: walks there, touches buttons, catches fish, checks the phone-size camera and UI, takes screenshots with the avatar for scale. Reports PASS/MISS plus "felt bad". Bugs only, never fixes. Cheap model. |
| docs-keeper | Update the Obsidian Roblox Playbook |

## Rules
1. Only ONE worker runs at a time. The Leader starts the next job.
2. Usage is the daily budget, so keep prompts short and jobs small. Meta roles (review, docs) use cheaper models.
3. Workers stay inside their job and their own scripts/models. Two workers never edit the same script or model.
4. Every worker verifies their own part (playtest, screenshot or test) and reports:
   - what changed (files, scripts, instances)
   - how it was verified
   - what is still unverified
5. Nobody saves over, publishes or deletes the place without the owner's OK. Studio: "Fish Tycoon" (placeId 139586194519252), the only connected instance.
6. Lessons go to the Obsidian vault `Roblox stuff\Roblox Playbook` (Games/Fish Tycoon.md and 08 Tech Playbook.md) via docs-keeper.
7. Fire (stop using) a worker whose output is bad twice in a row, and hire a better-specified one.

## Art process (standing rule)
Every modelling or building job starts with a ChatGPT reference sheet in the house style: front, side, back and top views, interior, and a prop kit. Sheets are saved in `Roblox stuff\Fish Tycoon Art\refs\`. Workers look at them with Read and build our own version in the same look.

House style:
- Bright cartoony tropical, warm wood, BLUE shingle roofs.
- Blue fish sign on the gable, lanterns, rope railings on posts.
- Life rings, nets, barrels, crates, plants.

## Studio facts every worker needs
- Studio MCP tools: `mcp__Roblox_Studio__*`. Call `list_roblox_studios` first and use the "Fish Tycoon" instance.
- `multi_edit` and `.Source` edits only work in Edit mode, so stop play first.
- execute_luau contexts Edit, Server and Client have separate module caches. Never `require` server modules from the Edit/plugin context during play (that rebinds remotes).
- Test hook: `game.ServerStorage._StudioTestHook` (BindableFunction):
  - `("call", Module, fn, ...)`
  - `("set", player, field, value)`
  - `("get", player)`, which returns a copy
- Admin remote (Client context):
  - Call: `require(game.ReplicatedStorage.Client.ClientState).Request("Admin", {cmd=..., value=...})`
  - Commands: AddMoney, SetMoney, SetRebirths, UnlockAll, ResetPlot, GiveRod, GiveFish {water, tier}, Potion, FlagBoost, ResetFlag, InstantBites, Teleport, AllCosmetics, ClearBackpack.
- A free plot has attribute `OwnerId == 0` (0 is truthy in Luau).
- Click UI with `user_mouse_input` `instance_path`, not raw x/y.
- If screenshots show a white 3D view, Studio is minimized or covered: say so and verify by code.

## Blocked rule (Leader, 13 Dec)
- A blocked worker shows s:"blocked" in the office db, with the reason in t.
- Mia reports it to the Leader (and the owner) immediately.
- Mia reports again if it is still blocked after the blocker is gone.
- Never leave a blocked job sitting as "queued".
