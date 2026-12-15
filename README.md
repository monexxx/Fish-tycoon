# Fish Tycoon

Roblox Studio place 139586194519252. Snapshot of the December 15 workshop build.

![Workshop concept](docs/workshop.svg)

## Start here for Claude and Codex
- src mirrors Studio services. Plain .luau files are ModuleScripts. The .client and .server suffixes identify LocalScripts and Scripts. Compare Studio against the snapshot before editing. Pull main before work, use one branch per change, then export any Studio edits and review the diff before pushing. No automatic Studio sync is configured.
- models contains the Blender kit, GLBs, manifests and renders. hotbar contains the tool art.
- The existing Roblox place is required for the built world, instance properties, meshes, lighting and VFX assets. This source snapshot alone cannot recreate the place. No player saves or credentials are included.
- Never publish to Roblox during a code review. Use isolated test data for purchases.

## Current workshop
The free opening builds the deck, dock and fish line. The save keys SellStand and stall now represent the conveyor and its queue. Customers handles sales. ServerStorage.FishLine and WorkshopWings build the current covered side workshop. Upgrade pads and prices live in TycoonBuilder and GameConfig.

## Proposed rebuild
The drawing is the next design. Move the belt from the side wing into the hall before closing the walls. Coordinates below are local studs from the plot centre, positive s toward sea. Use L(x,y,s) = Origin * CFrame.new(x,y,-s).

- Envelope x ±60, s ±56. Retain the perimeter for eaves, edge access and entry ramps. Keep both central doorways and x ±8 clear.
- Put the belt on x=24. Intake, ice, pack, sort and dispatch sit at s=44,22,0,-22,-44. Pads at x=12 line up with machines. Sorting and the order board are proposed additions.
- Run stairs from s=-28 to +8 at x=-48, width 12, 18 studs of rise. Set the landing at +18 relative to the finished main floor. Guard the gallery opening x=14..34, s=-52..52. Upper rooms are planned.
- Preserve the saved queue and only pay at dispatch. Test a new $0 profile, an existing stand owner, reconnect with a partial queue, manual and automatic loading, full storage, all six plots and boat clearance.
