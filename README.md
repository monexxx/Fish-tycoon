# Fish Tycoon

Roblox Studio place 139586194519252. Snapshot of the December 15 workshop build.

![Workshop concept](docs/workshop.svg)

## Start here for Claude and Codex
- src mirrors Studio services. Plain .luau files are ModuleScripts. The .client and .server suffixes identify LocalScripts and Scripts. Compare Studio against the snapshot before editing. Pull main before work, use one branch per change, then export any Studio edits and review the diff before pushing. No automatic Studio sync is configured.
- models contains the Blender kit, GLBs, manifests and renders. hotbar contains the tool art.
- The existing Roblox place is required for the built world, instance properties, meshes, lighting and VFX assets. This source snapshot alone cannot recreate the place. No player saves or credentials are included.
- Never publish to Roblox during a code review. Use isolated test data for purchases.

## Current workshop

The 120 × 112 hall fills a 128 × 128 plot. Local s increases toward the dock. The central 16-stud aisle joins both entrances. Fish enter the belt at x24, s44 and ship at s−44. A gallery 18 studs above the floor overlooks the line. The blueprint shows possible future sorting and office features.

Clear the ruins and build the floor, dock steps, pier and belt for free. Load catches manually. Hire a crew for $25. Every 12 seconds the crew delivers four market fish directly to the saved queue. The $80 cargo upgrade doubles each load and adds 20 capacity. Ten spaces are reserved for manual deposits. The motor helps clear large batches. Personal backpack auto-loading is a separate opt-in upgrade.

Customers validates the active plot and owns all deliveries and payouts. DockCrew animates the moored skiffs and porter from server time. No offline deliveries. Crew draws common and uncommon fish from the previous available chart, starting with Pond. Only personal catches advance the index. Each full collection adds 10% base rod luck, retained across rebirths.

GameConfig and TycoonBuilder define upgrades. Keep SellStand and stall for save compatibility. WorkshopWings builds the enclosure. Keep Plots roof lift and the gallery rise aligned. FishLine creates the machines. Test old profiles, reconnect with a partial queue, six active plots and mobile controls before release.