# rsg-drugs

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Drug labs players can own. The first kind is the weed farm; meth, cocaine and the acid truck are not built yet. The four places, their names and the room are the ones GTA Online uses for its biker weed farms.

1. **Buy a lab** at one of the four doors for $35,000. Every character can own one. Several players can own one at the same place, each with their own room.
2. **Get supplies.** Order them ($20 each, there in 10 minutes), or fetch a van with 9 of them for free. A damaged van loses part of the load. The lab holds 18.
3. **Grow.** A bed takes one supply and grows in three stages of 8 minutes. After the first and the second stage it has to be watered. There are 9 beds.
4. **Cut, dry and bag.** Every bed gives 5 bags. They dry for 10 minutes and are packed 5 at a time.
5. **Sell** the bags to the street dealers (rsg-streetdealer).

One full crop is 45 bags in about 35 minutes.

| Upgrade | Price | What it does |
|---|---|---|
| Better equipment | $12,000 | Growing and drying take 25% less time, and every bed gives one more bag |
| Security | $8,000 | Half the police attention |
| Workers | $10,000 | They water the plants; you still plant, cut and pack |

An owner can give a key to up to 3 partners, who can go in, work, order and fetch supplies. Selling the lab pays back half its price.

## Police
Cutting and packing draw attention, which fades by one point every 3 minutes. At 100 the police on duty get a tip and can raid the lab for 30 minutes: force the door, go in and clear the room. Plants, bags and supplies are gone then; the lab and its upgrades stay. The officer who clears it is paid $150 and $15 for every planted bed. Without an officer on duty there is no raid. Medics on duty can walk in once the door is open.

## Install
1. Requires rsg-core 2.17.3 or newer (it adds the Discord channel), rsg-inventory and oxmysql, and rsg-ipl for the room. rsg-target, rsg-economy, rsg-streetdealer, rsg-police, rsg-reputation (1.2.18 adds the text), rsg-fuel and rsg-anticheat are used when they run.
2. Add `ensure rsg-drugs` to server.cfg after rsg-core, rsg-inventory, rsg-ipl and rsg-streetdealer.
3. The tables `rsg_drugs_labs` and `rsg_drugs_keys` and the item `weed_bag` (5 g) are created on start. To import the tables by hand, use `sql/rsg-drugs.sql`.

Settings: `shared/config.lua`. Doors, room and van places: `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

## Trying it out
Staff command, permission `rsg.admin`:

| Command | What it does |
|---|---|
| `/druglab 1` (to 4) | Sets a waypoint to that door |
| `/druglab supplies` | Fills the lab with supplies |
| `/druglab grow` | Everything that is growing or drying is done with its stage |
| `/druglab heat` | Tips off the police, also when none are on duty |
| `/druglab check` | Prints what the game says about the plants to F8, for finding faults |

The middle three work on the lab you are in, or else on your own.

`/canceldrugrun` gives up a supply run.

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `drugs`. Set `set rsg_webhook_drugs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: labs bought, sold and upgraded (`Config.LogOwner`), supplies (`Config.LogSupplies`), packed bags (`Config.LogBags`), tips and raids (`Config.LogRaids`) and the staff command (`Config.LogAdmin`).

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
