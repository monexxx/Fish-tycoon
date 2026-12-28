# Fish Tycoon: game plan (13 Dec, built Thursday after the reset)

the owner's orders (16:54):
- Plot + unlocks are the prime focus.
- Remove every upgrade that isn't made in Blender yet.
- The Fish Stand is the first button, and it's free.
- A new rod comes with every house upgrade.
- Buying the Cabin must not wipe the shack.
- Consider a shopkeeper for rods.

## What's broken now (checked in GameConfig)
- SellStand is button 31 ($150). It only appears after all 28 shack pieces, so in the beginning there's no way to earn money. The loop is broken.
- Cabin ($6.5K) "Replaces" 24 shack pieces, so buying it deletes the house you just built.
- 40+ upgrades are placeholder part-builds, not Blender models:
  - plot pieces: BaitBucket, RodRack, Lantern, FishCooler, the aquariums, CabinPorch, Fence, SunDeck, LoungeChairs, StringLights, InfinityPool, PalmGarden, Fountain, MansionGate, Lighthouse, GrandDock
  - houses: BeachHouse, Villa, Mansion
- Rods are separate buttons scattered across the tiers ($250 → $1.5B), with no link to the house.

## New loop (proposal)
1. Spawn on the burnt ruins. Grandpa hands you the Wooden rod. Button 1 is the FISH STAND, free; it's where customers buy your fish.
2. Fish from the beach, sell at the stand, earn money.
3. Buy the shack piece by piece: Deck → Pier → walls → door → windows → roof. Then decor.
4. When the shack's structure is complete, "SHACK DONE!": confetti, a rod upgrade (Bamboo), and the River chart unlocks.
5. Each later house is an UPGRADE OF THE SAME HOUSE, never a wipe. Example: Cabin = a second floor + new roof added on top, with old pieces swapped one by one by new buttons, each swap a small pop.
6. Each house stage done = the next rod + the next water. One clear reward moment per stage.

## Rods: auto unlock or a shopkeeper?
- **Auto unlock** (house stage → new rod): simple, a clear reward, and fits young players.
- **Shopkeeper** (an NPC on your pier, e.g. Grandpa, sells rods): a reason to walk over, more "shop" feeling, but it's one more step, and it splits the reward from the house.
- **My pick: a hybrid.**
  - The main rod comes free with each house stage (the owner's idea).
  - Grandpa's stall on your pier sells extras: bait (more rare fish for X minutes) and later the special rods (Golden, Trident, Cosmic) as big money sinks.

## Skeptic's view
- "28 tiny buttons in a row is a chore, not fun." The fun in tycoons is SEEING the plot change and getting STRONGER. The fixes:
  - Group the pieces in sets of about 3–4 pads at once, and make sure money comes in faster than you can spend at the start.
  - The fishing itself must be the fun part. Each house stage should change how you fish: a new rod, new water, a new boat. The house is the trophy.
- "Don't remove everything and leave an empty plot." Keep only what is Blender-made, BUT every removed spot should be on the art list with a date. Otherwise the plot is just shack + nothing for weeks.
- "Test with a stopwatch." Target: first piece bought in under 30 seconds; shack done in about 8–10 minutes; Cabin in about 25 minutes. Right now nobody has timed it.
- "One thing at a time." Thursday: fix the loop and the shack, and nothing else. No new waters or features until the first 10 minutes are fun.

## Thursday build order (one job at a time)
1. **Scripter**:
   - Fish Stand = button 1, free.
   - Starter rod given free.
   - Remove the non-Blender upgrades (keep their builders, hide the buttons; old saves keep their money).
   - Rods bound to house stages.
   - Cabin no longer wipes the shack.
2. **House team**: scale the shack up ~1.35×. Fix the door. The Cabin becomes an "add-on" kit on top of the shack (blueprint from ChatGPT first).
3. **World-builder**: re-place the pads in a clear walking order, with smaller signs. Fix the blocked Right Wall pad.
4. **Playtester with a stopwatch**: time to first buy, shack done, Cabin. Mia post-check.
5. **Later, budget permitting**: a Grandpa stall (bait + special rods), a Blender pass for removed decor (aquariums, cooler, rod rack first).

## Research input (Sell Lemons, see Roblox Playbook\Research\Sell Lemons.md)
- #pacing: a progress bar toward the next house stage ("Shack 18/28"). Strong pick. Cheap, and it fixes the "chore" feeling.
- #stand: the first stand upgrade is cheap and big (2× for a few dollars), for an early win.
- #rods-per-stage: rod upgrade lanes (speed / luck). Later, not Thursday.
- #loop: a visible countdown with a payout. Our stand customers already do this. Make the countdown visible.
- Rebirth with keep-forever perks: we already have rebirth. Check that its perks are clear. Later.

## Skeptic's pass on the top tycoons + fishing games research (13 Dec)
Source: Roblox Playbook\Research\Top Tycoons and Fishing Games Dec 2026.md. The rankings are mixed-date, not verified.

THURSDAY (fits plot-first, cheap):
1. Progress bar "Shack 18/28" + a live "+$X/min" income ticker (S). It makes 28 buttons feel like progress.
2. Stand: a customer countdown + "cash pop", and confetti on the FIRST sale (S). The first minute gets a win.

NEXT (after the loop is fun):
3. Every house stage adds something you SEE from the water: a boat at the pier, a bigger dock prop (M). The house stays the trophy.
4. Fish collection board inside the house that fills per species (M). A reason to fish everything. (Check first whether the existing fish index can drive it.)
5. Bait at the Grandpa stall as a timed buff with a glow on the rod (M).

LATER / CAREFUL:
- Bite-and-reel timing on the first 3 casts only: check what our fishing already does before adding a minigame. Don't stack systems.
- A per-rod cast animation and glow: nice polish, after the rods-per-stage change works.
- A "Recent catches" board: only as display names, no chat or extra social systems yet.

AVOID:
- A fish tank with passive income on top of the stand: two money systems at the start confuse new players. Revisit at Cabin+.

## Done Mon 14 Dec
- Shack kit smoothed (35°) and scaled 1.35×. Deck centred at x ±27, s ±20.25, with houseCF L(0, 0.15, 0).
- Pads are in a U-path around the house (opening to the sea), with small signs. Spawn at s −35.
- THURSDAY NOTE: the placeholder boxes (Cabin, BeachHouse, Villa, Mansion, SunDeck, LoungeChairs, Fountain, PalmGarden, InfinityPool, MansionGate, GiantAquarium, Lighthouse) still sit at the old coordinates and overlap. They're being hidden Thursday anyway; whatever stays needs re-placing.
- Rebirth requires "Sea Mansion": change the requirement when the Mansion is hidden (e.g. the Cabin is done, or the last Blender stage is done).

## Bug hunt Mon 14 Dec (code-reviewer): fix in Thursday job 1 (scripter)
1. SOFTLOCK GameConfig:738: RebirthReady needs every tier 0–5 button. Hiding the Mansion tier makes rebirth impossible. Use an explicit rebirth requirement (the last Blender stage done).
2. GameUI:1017: shows "Sea Mansion complete!" whenever no next button exists. Use d.rebirthReady instead.
3. Data:142 migration: an old save with Cabin+ but no ClearDebris/Kit decor falls back to tier 0/1, and the ruins get rebuilt over the house. Backfill all buttons below the highest owned tier. Data:144 silently drops renamed ids.
4. TycoonBuilder:72/170: the BaitBucket and Kit_LifeRing pads are on the same spot. Move BaitBucket (or hide it with the placeholders).
5. Customers:64/433: GetDescendants every 0.5 s per player. Cache it.
6. Customers:411: writes active[player] after leave (leak). Skip if player.Parent is nil.
7. Combat:85: NaN check on X only. Use target.Magnitude ~= target.Magnitude.
8. UIKit:283: Hide/Show race within 0.16 s leaves the panel invisible. Add a token check.
9. Plots:431: PlotIndex attribute may be nil. Guard it.
10. Plots:359: one debounce for all pads. Make it per button id.
Not read yet: FishingClient, most of GameUI open/close, Net, Fishing.

## Done Mon 14 Dec 15:35: Cabin+ removed
- 23 placeholder Piece buttons have Hidden=true (builders return nil, syncExtras destroys old builds).
- SellStand is free, Tier 0, and its pad is first.
- Rebirth = GameConfig.ShackIds owned.
- Old saves get the full shack via BackfillShack. ComingSoon sign behind the house.
- Rods/charts/boats keep the tier chain after the shack.
- Not tested: a real TryBuy run (data does not load in Studio), the sign on a real plot, pad overlap.
