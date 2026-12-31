# rsg-drugs

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Drug labs players can own: weed farms, meth labs, cocaine lockups and an acid lab in a truck. The places, names and rooms are the ones GTA Online uses.

| | Weed farm | Meth lab | Cocaine lockup | Acid truck |
|---|---|---|---|---|
| Price | $35,000 | $50,000 | $65,000 | $45,000 |
| Doors | 4 | 4 | 4 | 1 (the Freakshop) |
| Work places | 9 beds | 2 cooking tanks | 4 cutting tables | 3 places in the truck |
| Supplies for each batch | 1 of $20 | 3 of $30 | 2 of $30 | 2 of $25 |
| Steps | 3 of 8 min | 2 of 9 min | 2 of 8 min | 2 of 8 min |
| Drying or setting | 10 min | 8 min | 8 min | 8 min |
| Goods from each batch | 5 (6) | 10 (12) | 4 (5) | 15 (18) |
| One full round | 45 bags | 20 bags | 16 bags | 45 tabs |
| Room for supplies | 18 | 18 | 24 | 18 |

In brackets: with better equipment.

1. **Buy a lab** at its door. Every character can own one of each kind. Several players can own one at the same place, each with their own room.
2. **Get supplies.** Order them (there in 10 minutes), or fetch a van with 9 of them for free. A damaged van loses part of the load.
3. **Make the goods.** Start a batch and see to it at the end of every step but the last (water the plants, check the gauges, cut the cocaine, adjust the mixture).
4. **Take it out, let it dry or set, and pack it.**
5. **Sell** the goods to the street dealers (rsg-streetdealer).

| Upgrade | Weed | Meth | Cocaine | Acid | What it does |
|---|---|---|---|---|---|
| Better equipment | $12,000 | $15,000 | $18,000 | $14,000 | Everything takes 25% less time and every batch gives more |
| Security | $8,000 | $9,000 | $10,000 | $8,000 | Half the police attention |
| Workers | $10,000 | $12,000 | $14,000 | $12,000 | They see to the batches halfway; you still start, empty and pack |

## The acid truck
- The lab is reached through the door of the Freakshop until somebody of the team brings the truck out (button on the page at the door).
- Then the way in is at the back of the truck, wherever it is parked. The team sees it on the map. It stands still while somebody is inside, and you come out where you went in.
- Only the owner and partners can drive it. Supply vans are unloaded at the truck when it is out.
- To put it away, drive it back to its place behind the Freakshop and use the page at the truck or at the door.
- When it is wrecked it is back at its base after 10 minutes. Supplies and goods are kept. It is also put away after a restart, and when nobody of the team has been online for 10 minutes.
- A tip shows the police where the truck was at that moment. The team can drive it away. Officers force the back of the truck when it is out, or the door of the base when it is put away.

An owner can give a key to up to 3 partners, who can go in, work, order and fetch supplies. Selling the lab pays back half its price.

## Police
Taking out a batch and packing draw attention, which fades by one point every 3 minutes. At 100 the police on duty get a tip and can raid the lab for 30 minutes: force the door, go in and clear the room. Unfinished batches, goods and supplies are gone then; the lab and its upgrades stay. The officer who clears it is paid $150 and $15 for every batch in progress. Without an officer on duty there is no raid. Medics on duty can walk in once the door is open.

## Updating from 1.0
Replace the whole folder. Labs, plants and bags are kept. In `shared/config.lua` the block `Config.Weed` is now `Config.Crops.weed`, with the heat for each kind; settings you changed have to be made again.

## Install
1. Requires rsg-core 2.17.3 or newer (it adds the Discord channel), rsg-inventory and oxmysql, and rsg-ipl for the rooms. rsg-target, rsg-economy, rsg-streetdealer, rsg-police, rsg-reputation (1.2.18 adds the text), rsg-fuel and rsg-anticheat are used when they run.
2. Add `ensure rsg-drugs` to server.cfg after rsg-core, rsg-inventory, rsg-ipl and rsg-streetdealer.
3. The tables `rsg_drugs_labs` and `rsg_drugs_keys` and the items `weed_bag` (5 g), `meth_bag` (2 g), `coke_bag` (2 g) and `acid_tabs` (1 g) are created on start. To import the tables by hand, use `sql/rsg-drugs.sql`.

Settings: `shared/config.lua`. Doors, rooms and van places: `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

## Trying it out
Staff command, permission `rsg.admin`:

| Command | What it does |
|---|---|
| `/druglab 1` (to 13) | Sets a waypoint to that door: 1 to 4 weed, 5 to 8 meth, 9 to 12 cocaine, 13 the acid truck |
| `/druglab supplies` | Fills the lab with supplies |
| `/druglab grow` | Everything that takes time is done with its step |
| `/druglab heat` | Tips off the police, also when none are on duty |
| `/druglab check` | Prints where you stand in the lab, and data of the plants, to F8. For finding faults |

The middle three work on the lab you are in, or else on the nearest one you own.

`/canceldrugrun` gives up a supply run.

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `drugs`. Set `set rsg_webhook_drugs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: labs bought, sold and upgraded (`Config.LogOwner`), supplies (`Config.LogSupplies`), packed goods (`Config.LogBags`), the acid truck (`Config.LogTruck`), tips and raids (`Config.LogRaids`) and the staff command (`Config.LogAdmin`).

## 1.1.2: gangs
Every emptied bed, tank or table fires the server-only event `rsg-drugs:server:harvested (src, door, share)`: who did it, the coordinates of the lab's door, and this bed as a part of the whole lab (1 divided by the number of beds). rsg-gangs uses it to give a gang influence in the zone of the lab.

## 1.1.3: raids and gangs
When officers force the door of a lab, the server-only event `rsg-drugs:server:raided (src, owner)` fires: the officer, and the citizen id of the lab's owner. rsg-gangs uses it to give the police a warrant for the hideout of the owner's gang.

## 1.1.4: fixes
The money of a sold lab or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
