# rsg-drugs documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Labs that players buy and work in. The server keeps every lab in memory and in the database and decides about money, supplies, plants, bags and raids. The client shows the doors, the room, the plants, the work and the page.

## Requirements
rsg-core 2.17.3 or newer (Discord channel `drugs`), rsg-inventory, oxmysql, rsg-ipl (loads the room). Optional: rsg-target (without it a prompt and the E key are used), rsg-economy, rsg-streetdealer (buys the bags), rsg-police, rsg-reputation 1.2.18, rsg-fuel, rsg-anticheat.

## The lab
- All players share one room of the game. Every lab has its own routing bucket (41000 plus the number of the lab), so owners never meet by accident.
- The page opens at the door and at the laptop inside.
- After a disconnect inside, a player comes back at the door.
- Selling pays back `SellBack` of what was paid for the lab. It is refused while the police may raid it.
- A lab whose place was taken out of `Config.Labs` stays in the database but cannot be used.

## Growing
- A bed goes through three stages of `StageMinutes`. At the end of the first two it waits until somebody waters it. It never dies.
- After cutting, the bags dry for `DryMinutes`. Time also passes while nobody is online.
- With workers (`staff`) a bed is watered one minute after it needs it.
- The room shows the game's own look for the upgrades, for drying plants and for finished stock. The plants in the beds are placed by this resource, because it is not known where each of the game's own plants stands.

## Supplies
- An order fills the lab up and is paid from the bank. There can be one order at a time.
- A supply run puts a van at one of `Config.Pickups`, `Distance` metres from the lab. It is unloaded by stopping within `DropRadius` of the door. The load shrinks with the damage to the body of the van. After a run the lab waits `Cooldown` seconds for the next van.
- The run ends when the driver dies or leaves the server, when the van is wrecked or gone, or after `Timeout` seconds.

## Police attention and raids
- `Config.Heat`: points for one cut bed and for one time packing. Owner and partners are warned at `warn`.
- At 100 every officer on duty gets a message and a mark on the map. With fewer than `Config.Raid.officers` nothing happens until the next work in the lab.
- An officer forces the door (`breach` seconds), and has at least 15 minutes from then on. Other officers and the jobs in `helpers` walk in.
- "Seize everything" is at the laptop. It empties the lab. The owner is told, at the next login when offline.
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
| `Weed` | Times, bags for each bed, bags packed at once, the item, and how long the work takes |
| `Upgrades` | What the upgrades do |
| `Order`, `Run`, `CancelCommand` | Ordered supplies and the supply run |
| `Heat`, `Raid` | Police attention and raids. `Raid.enabled = false` turns both off |
| `BlockedJobs` | Jobs that cannot buy a lab or work in one while on duty |
| `Reputation` | Points per track for every `beds` cut beds, or `false` |
| `BlipRange`, `Blips` | Map icons. `BlipRange = false`: labs for sale are never shown |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogOwner`, `LogSupplies`, `LogBags`, `LogRaids`, `LogAdmin` | Discord log switches |

`shared/locations.lua`: `Labs` (doors), `Interiors` (positions in the room, beds, plant models) and `Pickups`. Do not change the order of `Labs` on a running server: a lab is stored with the number of its place.

## The item
`weed_bag`, 5 g, stack of 50, the same as in rsg-streetdealer. It is added to `rsg_items` when it does not exist yet.

## Commands
- `/druglab <1-4 | grow | supplies | heat | check>` (`Config.TestCommand`, permission `Config.Ace`), see README.md.
- `/canceldrugrun` (`Config.CancelCommand`): gives up a supply run.

## Exports
- Server: `GetLabOf(src)`: number of the lab a player is in, or nil.
- Client: `IsInLab()`: true or false.

## Database
- `rsg_drugs_labs`: one row for each lab. A character can have one of each kind. `data` holds the plants and bags as JSON.
- `rsg_drugs_keys` (`lab`, `citizenid`, `name`): partners.

Both are cleaned up when a character is deleted.

## Adding another kind
A kind needs an entry in `Config.Kinds` and `Config.Interiors`, places in `Config.Labs`, and a server file like `server/weed.lua` that fills `D.crops.<kind>` with `clean`, `settle`, `view`, `empty`, `skip` and `work`. The look of the room and the spots are in `client/inside.lua`.

## Security
- Every request is checked on the server: owner or key, job, alive, not in cuffs, distance, routing bucket. Each player has one request at a time.
- Work has to take as long as it should. Plants, supplies and stock are checked again when it is done.
- Prices come from the server. The price the player saw is compared, so nobody pays a price that has just changed.
- The van is made by the server, which checks who drives it, where it is and how fast it got there. Impossible times are reported to rsg-anticheat.

## Notes
- Check in game: the four doors, the way out, the laptop, the table, where the plants and the worker stand, the animations, and the places of the vans.
- Push-to-talk works while the page is open.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## 1.0.2
The medium and large plants hung in the air (1.0.0) or were under the floor (1.0.1), because the size the game reports for these models is wrong. They now stand on the floor. New: `/druglab check` prints where the plants are.

## Discord log
Uses the shared webhook system of rsg-core, channel `drugs`. Set `set rsg_webhook_drugs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `bought`, `sold`, `upgrade` (`Config.LogOwner`), `order`, `run` (`LogSupplies`), `bagged` (`LogBags`), `tip`, `raid`, `cleared` (`LogRaids`), `admin` (`LogAdmin`). Use `/webhooktest drugs` to check it.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
