# Job 3: Shack Rebuild Tycoon (spec from the lead)

Story: pirates burned grandpa's shack. The plot starts as **burnt ruins**, and each step of the tycoon rebuilds it into something more modern:

**Burnt Shack → Grandpa's Shack → Fisher's Cabin → Beach House → Modern Villa → Sea Mansion**

## Rules
- **Many buttons at once:** every button of the current tier that you can afford or reach is on the plot at the same time, standing next to where its piece will appear (classic tycoon). No single button in the middle.
- When every button of a tier is bought, the next tier's buttons appear. Its main house button **replaces** the previous house: the old house model is removed and the new one is built in the same spot.
- **Rods** stay as tycoon buttons, spread through the tiers. Boats stay as mooring buttons.
- **Waters are no longer plot buttons.** Remove the gate buttons and gate portals from the plot. Water unlocking moves to the **hub**: a "Travel Dock" area with one portal per water. You pay its old gate price once at the portal (ProximityPrompt), then you can travel there forever. Rebirth waters need their rebirth count too. *(This is the lead's proposal, still to be confirmed by the owner; keep the price and rebirth numbers in GameConfig so it's easy to change.)*
- **Username sign** at the plot entrance: "<DisplayName>'s <tier name>". It updates with the tier and is visible from the hub path.
- The Rebirth requirement becomes "Sea Mansion complete" (the last button), instead of the Lighthouse.
- Old saves: unknown button ids are ignored. Data reconcile must not crash.

## Buttons
Costs climb about ×1.6–2.2 per button. Use the current economy as a guide: the old run was $0 → $60M for the Lighthouse.

| Tier | Buttons (piece id: display name) |
|---|---|
| 0 Burnt Shack | ClearDebris: Clear the Debris (free) · Rod_Wooden |
| 1 Grandpa's Shack | ShackFloor, ShackWalls, ShackRoof, SellStand, DockPlanks (small dock), BaitBucket, RodRack, Lantern, Rod_Bamboo |
| 2 Fisher's Cabin | Cabin (replaces shack), CabinPorch, FishCooler, SmallAquarium, DockExtension, Rowboat (mooring), Fence, Rod_Fiberglass |
| 3 Beach House | BeachHouse (replaces cabin), SunDeck, LoungeChairs, BigAquarium, Speedboat (mooring), StringLights, Rod_Carbon, Rod_Fly |
| 4 Modern Villa | Villa (replaces beach house), InfinityPool, GiantAquarium, PalmGarden, Trawler (mooring), Rod_DeepSea |
| 5 Sea Mansion | Mansion (replaces villa), GrandDock, Fountain, Lighthouse, MansionGate, Rod_Golden |
| rebirth | Rod_Trident (R1), CrystalAquarium (R1), Rod_Volcanic (R3), Rod_Celestial (R5), Rod_Cosmic (R10) |

## ⚠ PLOTS ARE NOW 80×80 (the owner 16:02, decision card)
This replaces the 56×56 numbers below.
- The shack stays about 40×30 (may grow a little). Later stages may spread up to about 76×76 and still grow upward.
- Order: blueprint → house team rebuilds the pieces → island + plot resize (Job 9, layout part only) → place the shack + per-piece buttons → Playtester.

## SIZES (old, 56×56 era) (fixed 11:25 after the "too small" miss; measured by leader-assistant)
The plot is 56×56 (centre -90.5, 3.5, 90.5; top y=4). The sea is +Z and -X.
- Shack: 40×30 including the deck. Walls 14+ tall, door 8×6.
- Dock: 10 wide × 50 long, leaving from the +Z edge at x=-90.5, z 105.5→155.5.
- Cabin: up to 52×39.
- Later stages can't grow wider than about 52×52, so the beach house, villa and mansion grow UP (the owner confirmed "Grow upward" at 11:23) (more floors, towers, terraces) and get more detail.

World-builder must also:
- Move the ClaimPoint to the NW corner (-112, 7, 112).
- Move the SpawnPoint in front of the deck (-90.5, 4.1, 70).
- Place the buy pads around the house, not inside it.

## SMALL-PIECE BUTTONS (the owner 11:33)
- Every small part is its own button: each wall, door, windows, roof sections, chimney, stairs, porch, railings, lanterns, rug, counter, shelf, ship wheel, plants, barrels, sign, dock sections, dock lights.
- 15–30 buttons per stage. Structure first (floor → walls → door/windows → roof), then decor.
- Cheap early prices with smooth scaling.
- Each pad sits next to the piece it builds, never on the walkway.
- Pieces and manifest: Fish Tycoon Art\models\house\pieces\manifest.json.
- Order: Mia pre-checks the count and layout → scripter (buttons) → world-builder (places them) → Playtester → Mia post-check.

## Who does what
- **gameplay-scripter (first):**
  - GameConfig buttons with a Tier field.
  - Plots logic: several buttons at once, tier progression, house replacement, the sign.
  - Hub water portals logic and GameUI goal text.
  - Simple **placeholder** builders (plain coloured boxes at the right size and spot) for every new piece, so the whole thing plays.
- **world-builder (second):** replaces the placeholders with good-looking builders in TycoonBuilder (cartoony, mobile budgets), plus the burnt ruins and the hub Travel Dock look.
