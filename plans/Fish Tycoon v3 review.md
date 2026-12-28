# Fish Tycoon v3 review

## Keep the River, change the job

Home teaches volume. The River should teach players which catches to keep, smoke or sell to order. Smoke the first trout at the bank, follow the smoke trail to the market and watch a customer take it. Then let a hired worker repeat that route. Give each chapter one visible permanent improvement.

1. Camp. A marked eddy offers a guaranteed first catch, then a net takes over.
2. Cabin. A second species teaches sorting. The prep table and fisher automate sorting.
3. Smokehouse. Compare fresh and smoked values on a single fish. Hire the smoke master.
4. Market. Fill a choice of two short orders. The clerk can handle ordinary orders unattended.
5. Lodge. Ring the bell to start a rare school. A keeper repeats the event. Give the player a guaranteed legendary encounter after completing the chapter, with retries. The Lake should never depend on an unlucky random roll.

The PDF asks for manual discovery and also for skipping activities without blocking progress. Let a manual demonstration unlock each hire early, with a timed automatic introduction if skipped. Never require five separate chores after rebirth. Preserve legacy ownership by mapping old IDs to chapters, with no second charge.

## Footprint and Blender

The River plot measures 86 by 72. Center a 55 by 60 combined building envelope, leaving roughly 15 studs per side and 6 at each end. Put a 10-stud clear route through it. Keep a direct view from the entrance through the glass rear wall to the bell and landing. Use the left wing for smoking, right for orders, upstairs for the lodge and tower. Place three to five pads at their future objects, outside door swings. Test all paths at avatar height before detailing.

FT_Kit has 87 meshes and 9,095 base triangles, 86 meshes with some smooth shading. The home kit already has a coherent roof and pier. Retain the framing, soften close-up bevels only where silhouettes need it, and spend the next Blender pass on modular open-front oven, fish racks, sign and customer hatch. The current River prop source referenced by RiverRoomBuild is missing from this checkout. Recover that source before replacing assets.

The far bank is a scale preview only. Replace the continuous ring with staggered bends, two gaps for boats, grouped firs, low wet gravel, one distant waterfall and readable current seams. The preview uses 864 parts and should not ship as-is.

## Production and testing

Studio contains the current economy and River scripts. Do not overwrite them from the older local repo. StationWorkers and ConveyorFlow copies are in Fish Tycoon Studio/v3-review. GameConfig enables StationWorkers and TycoonBuilder skips Blaster geometry because Combat grants the tool. A full-build isolated test triggered all four stations on two runs. Their visual pauses do not change earnings. Check sequential purchases, mobile load and multiple players separately.

Do not infer pace from admin builds. Test zero Pearls and no VIP against the 90-second first catch, 90-second maximum early purchase gap, 12–20 minute crew and 60–90 minute first island. Compare against the returning profile separately. A 14.5x multiplier can skip learning. Offer a voluntary normal-speed tutorial before applying the boost, keeping earned Pearls. Check the arrow, task, notice board and next prompt after each unlock. Night casts, trophy activation, Robux IDs and the clean timed run are outstanding. Before selling automatic sales or capacity, check that they add value beyond conveyor dispatch and earned upgrades.
