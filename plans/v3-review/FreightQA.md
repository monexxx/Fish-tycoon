# River → Home freight QA

Design checklist · untested. Before testing, agree when River counts as connected, whether prices include bonuses, and what happens to cargo in transit on rebirth.

## Economy

- [ ] Compare identical fish with bonuses off. At the example rates, three shipped and two overflow earn 3 × $250 + 2 × $100 = $950. Check the sign, receipts and wallet. Count only the $450 uplift toward boat payback.
- [ ] Connect River once. With smoke wood off, a $250 base home sale becomes $275 for both Home and River catches. Local $100 stays unchanged. Check one lighthouse lamp. Unlock smoke wood twice and rejoin. Only smoked fish gain its premium, once.
- [ ] Saturate the line with cheap River fish, then queue a valuable Home catch. Reverse origins and repeat. The highest-value waiting fish gets the next free slot. Compare cash/min against Home alone and flag any drop.
- [ ] Time first landing, boat offer and affordability on a fresh save. Target hours 1–3. Compare active and idle runs. Divide boat price by extra cash/min over local sales at equal catch rates. Flag zero gain or a long manual grind.
- [ ] Test all five boat levels and Bigger Harbor separately. Record capacity, delivered fish/min and net cash/min. Check visible boat growth, max-level charge prevention and red arrow movement as the bottleneck shifts from boat to harbor to line.

## Delivery and recovery

- [ ] Try an empty trip and early purchase. Complete one manual crate trip to the owner's dock. A second player sees the crane but cannot claim cargo. Follow Fillet → Packing → Cooler → sale. Verify one payout and no extra crane credit.
- [ ] Buy with one dollar short, exact funds and a double click. Expect one successful charge and one permanent auto boat. Rejoin and verify automatic departures without repeating the tutorial.
- [ ] Load capacity − 1, exact capacity and capacity + 1. Only the excess sells locally. Fill both docks and stall the Cooler across two arrivals. Resume and reconcile catches = local sales + home sales + fish still held anywhere. No loss, duplicate sales or permanent stall.
- [ ] Disconnect during loading, sailing, unloading and sale. Compare equal online and offline intervals just before, at and after a return, then across several trips. Check travel time, line limits and overflow. Rejoin twice to detect repeated offline credit.
- [ ] Rebirth mid-trip. Check the keep preview against restored boat ownership and agreed upgrade resets. Resume automation with one route, one connection bonus and no lost cargo or replayed payout.
