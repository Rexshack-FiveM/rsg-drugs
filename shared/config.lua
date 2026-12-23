Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-drugs.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.DoorDistance = 2.5    -- metres from the door of a lab
Config.Reach = 2.2           -- metres from the things inside a lab

-- What a lab costs, per kind. Every character can own one lab of each kind; several players can own one at the same place,
-- each with their own room. All prices are in dollars, before rsg-economy's multipliers and tax, and are paid from the bank.
-- Only weed exists so far. Other kinds need their own file next to server/weed.lua.
Config.Kinds = {
    weed = {
        price = 35000,
        upgrades = { equipment = 12000, security = 8000, staff = 10000 },
        supplies = 18,       -- how many supplies fit in the lab
        unit = 20,           -- price of one supply when it is ordered
    },
}
Config.SellBack = 0.5        -- part of the price somebody gets back when selling a lab (upgrades are not paid back)
Config.MaxKeys = 3           -- partners who can come in and work too

-- Growing. A bed takes one supply and grows in three stages. At the end of the first two the plants wait for care, by hand.
Config.Weed = {
    StageMinutes = 8,        -- for each of the three stages
    DryMinutes = 10,         -- cut plants hang on the racks this long
    Yield = 5,               -- bags from one bed
    BagsAtOnce = 5,          -- how many bags are packed in one go
    Item = 'weed_bag',       -- what rsg-streetdealer buys; the item is created when it does not exist
    ItemData = { label = 'Bag of weed', weight = 5, stack = 50, description = 'A few grams in a small bag. Street dealers buy it.' },
    Seconds = { plant = 6, tend = 6, harvest = 8, bag = 8 }, -- how long the work takes
}
-- What the upgrades do.
Config.Upgrades = {
    equipment = { time = 0.75, yield = 1 }, -- growing and drying take this part of the time, and this many extra bags from each bed
    security = { heat = 0.5 },              -- part of the normal heat
    staff = { minutes = 1 },                -- workers care for the plants, this long after they need it
}

-- Getting supplies.
Config.Order = { Minutes = 10 } -- ordered supplies arrive after this long
Config.Run = {                  -- or somebody fetches a van with supplies, for free
    Van = 'burrito3', Plate = 'SUP', Fuel = 100,
    Units = 9,
    Distance = { 1200.0, 4500.0 }, -- metres from the lab to the van
    CarefulDamage = 100,     -- body damage (of 1000) up to which nothing is lost
    FullDamage = 700,        -- at this much damage only MinShare is left
    MinShare = 0.25,
    Cooldown = 900,          -- seconds between two runs for the same lab
    Timeout = 2700,          -- seconds for one run
    SpawnDistance = 200.0,   -- the van appears when the driver is this close
    DropRadius = 14.0,       -- metres from the door of the lab
    MaxSpeed = 55.0,         -- m/s; a faster delivery is refused and reported to rsg-anticheat
}
Config.CancelCommand = 'canceldrugrun' -- gives up a supply run (false for none)

-- The police. Work in a lab makes heat (0 to 100), which cools down by itself. At 100 the police get a tip, when enough
-- officers are on duty, and can raid the lab for a while. They take plants, stock and supplies; the lab and its upgrades stay.
Config.Heat = {
    harvest = 4, bag = 1,    -- for one bed and for one time bagging
    cool = 3,                -- minutes for one point to go
    after = 40,              -- what is left when a tip came to nothing
    warn = 70,               -- the owner and partners who are online are warned at this much
}
Config.Raid = {
    enabled = true,
    job = 'police',
    officers = 1,            -- on duty at least this many (with rsg-police; without it: working the job)
    minutes = 30,            -- how long the tip is good for
    breach = 10,             -- seconds to force the door
    seize = 15,              -- seconds to clear the lab
    pay = 150, perBed = 15,  -- for the officer who clears it (rsg-economy's fare multiplier is applied)
    payTo = 'bank',
    helpers = { 'ambulance' }, -- jobs that can walk in once the door is open
    blip = { sprite = 496, colour = 38, scale = 0.9 },
}
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot buy a lab or work in it

-- Reputation (needs rsg-reputation) for every `beds` beds somebody harvests: points per track, negative takes away. false for none.
Config.Reputation = { beds = 9, tracks = { street = 2, citizen = -2 } }

Config.BlipRange = 400.0     -- a lab somebody could buy shows on the map within this many metres (false: never)
Config.Blips = { own = { sprite = 496, colour = 2, scale = 0.8 }, sale = { sprite = 496, colour = 4, scale = 0.7 } }

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'druglab' -- /druglab [1-4 | grow | supplies | heat], see README.md (false for none)

-- Discord log (rsg-core webhook channel "drugs").
Config.LogOwner = true       -- labs bought and sold, upgrades
Config.LogSupplies = true    -- ordered and fetched supplies
Config.LogBags = true        -- weed bagged
Config.LogRaids = true       -- tips and raids
Config.LogAdmin = true       -- the staff command
