# rsg-drugs documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Labs that players buy and work in. The server keeps every lab in memory and in the database and decides about money, supplies, batches, goods, the acid truck and raids. The client shows the doors, the rooms, the plants, the work and the page.

## Requirements
rsg-core 2.17.3 or newer (Discord channel `drugs`), rsg-inventory, oxmysql, rsg-ipl (loads the rooms). Optional: rsg-target (without it a prompt and the E key are used), rsg-economy, rsg-streetdealer (buys the goods), rsg-police, rsg-reputation 1.2.18, rsg-fuel, rsg-anticheat.

## The lab
- All players share one room of the game for each kind. Every lab has its own routing bucket (41000 plus the number of the lab), so owners never meet by accident.
- The page opens at the door and at the laptop inside.
- After a disconnect inside, a player comes back at the door.
- Selling pays back `SellBack` of what was paid for the lab. It is refused while the police may raid it.
- A lab whose place was taken out of `Config.Labs` stays in the database but cannot be used.

## Making the goods
- All kinds work the same way, with the numbers in `Config.Crops`. A bed (tank, table, place in the truck) takes `Supplies` and goes through `Stages` steps of `StageMinutes`. At the end of every step but the last it waits until somebody sees to it. It is never lost by waiting.
- Then the goods dry or set for `DryMinutes` and are packed `BagsAtOnce` at a time. Time also passes while nobody is online.
- With workers (`staff`) a bed is seen to one minute after it needs it.
- The rooms show the game's own look for the upgrades and for finished goods. In the acid truck the shelves fill up with supplies and goods. Cocaine on the tables shows how many tables are in use, not which. The plants of the weed farm are placed by this resource, because it is not known where each of the game's own plants stands.

## The acid truck
- A kind with `truck = true` has one door as its base and a place where the truck is brought out (`truck` in `Config.Labs`). While the truck is out the door does not lead in; the back of the truck does.
- The server makes the truck (`Config.Truck.Model`), knows where it is and checks that players stand behind it. It is frozen while somebody is inside. Nobody can go in while it moves.
- Somebody who is not of the team is put out of the driver's seat.
- It can be put away within `HomeRadius` of its place, with nobody inside or at the wheel.
- Wrecked or gone: everybody inside is put outside where they went in, and it can be brought out again after `RepairMinutes`. The lab can be used through the door meanwhile. After a restart it is at its base.

## Supplies
- An order fills the lab up and is paid from the bank. There can be one order at a time.
- A supply run puts a van at one of `Config.Pickups`, `Distance` metres from the lab. It is unloaded by stopping within `DropRadius` of the door, or of the acid truck when it is out. The load shrinks with the damage to the body of the van. After a run the lab waits `Cooldown` seconds for the next van.
- The run ends when the driver dies or leaves the server, when the van is wrecked or gone, or after `Timeout` seconds.

## Police attention and raids
- `Heat` in `Config.Crops`: points for one emptied bed and for one time packing. Owner and partners are warned at `warn`.
- At 100 every officer on duty gets a message and a mark on the map. With fewer than `Config.Raid.officers` nothing happens until the next work in the lab.
- An officer forces the door (`breach` seconds), and has at least 15 minutes from then on. For the acid truck this is at its back when it is out. Its mark on the map stays where the truck was when the tip came in. Other officers and the jobs in `helpers` walk in.
- "Seize everything" is at the laptop (in the truck: at the shelf with supplies). It empties the lab. The owner is told, at the next login when offline.
- Somebody in cuffs who is next to an officer leaves together with them. The officer has to take hold of them again outside.

## Money
All prices go through rsg-economy: buying and supplies as `shop`, upgrades as `service`, the raid pay as `fare`. Ledger reasons: `shop:druglab`, `shop:druglab_supplies`, `service:druglab_upgrade`, `refund:druglab`, `job:police`.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `AutoDatabase`, `UseTarget`, `DoorDistance`, `Reach` | Tables on start, rsg-target or a prompt, distances |
| `Kinds` | Price, upgrade prices, room for supplies and price of one supply |
| `SellBack`, `MaxKeys` | Part of the price paid back, and how many partners |
| `Crops` | For each kind: supplies, steps, times, goods from each bed, how many are packed at once, police attention, the item, and how long the work takes |
| `Upgrades` | What the upgrades do |
| `Order`, `Run`, `CancelCommand` | Ordered supplies and the supply run |
| `Truck` | The acid truck: model, distances, times, mark on the map |
| `Heat`, `Raid` | Police attention and raids. `Raid.enabled = false` turns both off |
| `BlockedJobs` | Jobs that cannot buy a lab or work in one while on duty |
| `Reputation` | Points per track each time somebody has emptied as many beds as the lab has, or `false` |
| `BlipRange`, `Blips` | Map icons. `BlipRange = false`: labs for sale are never shown |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogOwner`, `LogSupplies`, `LogBags`, `LogTruck`, `LogRaids`, `LogAdmin` | Discord log switches |

`shared/locations.lua`: `Labs` (doors), `Interiors` (positions in the rooms, beds, plant models) and `Pickups`. Do not change the order of `Labs` on a running server: a lab is stored with the number of its place.

## The items
`weed_bag` 5 g, `meth_bag` 2 g, `coke_bag` 2 g, `acid_tabs` 1 g, stacks of 50, the same as in rsg-streetdealer. They are added to `rsg_items` when they do not exist yet.

## Commands
- `/druglab <1-13 | grow | supplies | heat | check>` (`Config.TestCommand`, permission `Config.Ace`), see README.md.
- `/canceldrugrun` (`Config.CancelCommand`): gives up a supply run.

## Exports
- Server: `GetLabOf(src)`: number of the lab a player is in, or nil.
- Client: `IsInLab()`: true or false.

## Database
- `rsg_drugs_labs`: one row for each lab. A character can have one of each kind. `data` holds the batches and goods as JSON.
- `rsg_drugs_keys` (`lab`, `citizenid`, `name`): partners.

Both are cleaned up when a character is deleted.

## Adding another kind
A kind needs an entry in `Config.Kinds`, `Config.Crops` and `Config.Interiors`, places at the end of `Config.Labs`, animations (`ANIMS`) and the look of the room (`LOOKS`) in `client/inside.lua`, and the texts `target_plant_<kind>`, `target_tend_<kind>`, `target_harvest_<kind>`, `target_bag_<kind>` (each also as `prompt_`) and `ui_sale_help_<kind>`. The server needs no code for it.

## Security
- Every request is checked on the server: owner or key, job, alive, not in cuffs, distance, routing bucket. Each player has one request at a time.
- Work has to take as long as it should. Batches, supplies and stock are checked again when it is done.
- Prices come from the server. The price the player saw is compared, so nobody pays a price that has just changed.
- The van is made by the server, which checks who drives it, where it is and how fast it got there. Impossible times are reported to rsg-anticheat.

## Notes
- Check in game: the doors, the ways out, the laptops, the work places, where the workers stand, the animations, the place where the acid truck is brought out and the spot behind it, and the places of the vans. The way out and the work places in the truck are the least certain. `/druglab check` prints where you stand, for `shared/locations.lua`.
- Push-to-talk works while the page is open.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## 1.0.2
The medium and large plants hung in the air (1.0.0) or were under the floor (1.0.1), because the size the game reports for these models is wrong. They now stand on the floor. New: `/druglab check` prints where the plants are.

## 1.1.0
New: meth labs, cocaine lockups and the acid truck. `Config.Weed` became `Config.Crops.weed`, `server/weed.lua` became `server/crops.lua`. `/druglab check` prints where you stand.

## Discord log
Uses the shared webhook system of rsg-core, channel `drugs`. Set `set rsg_webhook_drugs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `bought`, `sold`, `upgrade` (`Config.LogOwner`), `order`, `run` (`LogSupplies`), `bagged` (`LogBags`), `truck_out`, `truck_in`, `truck_lost` (`LogTruck`), `tip`, `raid`, `cleared` (`LogRaids`), `admin` (`LogAdmin`). Use `/webhooktest drugs` to check it.

## 1.1.2: gangs
Every emptied bed, tank or table fires the server-only event `rsg-drugs:server:harvested (src, door, share)`: who did it, the coordinates of the lab's door, and this bed as a part of the whole lab (1 divided by the number of beds). rsg-gangs uses it to give a gang influence in the zone of the lab.

## 1.1.3: raids and gangs
When officers force the door of a lab, the server-only event `rsg-drugs:server:raided (src, owner)` fires: the officer, and the citizen id of the lab's owner. rsg-gangs uses it to give the police a warrant for the hideout of the owner's gang.

## 1.1.4: fixes
The money of a sold lab or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
