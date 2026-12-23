Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-drugs.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.DoorDistance = 2.5    -- metres from the door of a lab
Config.Reach = 2.2           -- metres from the things inside a lab

-- What a lab costs, per kind. Every character can own one lab of each kind; several players can own one at the same place,
-- each with their own room. All prices are in dollars, before rsg-economy's multipliers and tax, and are paid from the bank.
-- supplies: how many fit in the lab. unit: the price of one supply when it is ordered.
Config.Kinds = {
    weed = { price = 35000, upgrades = { equipment = 12000, security = 8000, staff = 10000 }, supplies = 18, unit = 20 },
    meth = { price = 50000, upgrades = { equipment = 15000, security = 9000, staff = 12000 }, supplies = 18, unit = 30 },
    coke = { price = 65000, upgrades = { equipment = 18000, security = 10000, staff = 14000 }, supplies = 24, unit = 30 },
    acid = { price = 45000, upgrades = { equipment = 14000, security = 8000, staff = 12000 }, supplies = 18, unit = 25, truck = true }, -- the lab is in a truck
}
Config.SellBack = 0.5        -- part of the price somebody gets back when selling a lab (upgrades are not paid back)
Config.MaxKeys = 3           -- partners who can come in and work too

-- Making the goods. A bed (a tank for meth, a table for cocaine, a corner of the acid truck) takes Supplies and goes through Stages
-- steps of StageMinutes. At the end of every step but the last it waits for care, by hand. The number of beds is in shared/locations.lua.
-- The items are what rsg-streetdealer buys; they are created when they do not exist. Weights are in grams.
Config.Crops = {
    weed = {
        Supplies = 1, Stages = 3, StageMinutes = 8,
        DryMinutes = 10,         -- the goods dry, cool or set this long before they can be packed
        Yield = 5, MoreYield = 1, -- goods from one bed, and extra with better equipment
        BagsAtOnce = 5,          -- how many are packed in one go
        Heat = { harvest = 4, bag = 1 }, -- police attention for one bed and for one time packing
        Item = 'weed_bag', ItemData = { label = 'Bag of weed', weight = 5, stack = 50, description = 'A few grams in a small bag. Street dealers buy it.' },
        Seconds = { plant = 6, tend = 6, harvest = 8, bag = 8 }, -- how long the work takes
    },
    meth = {
        Supplies = 3, Stages = 2, StageMinutes = 9, DryMinutes = 8,
        Yield = 10, MoreYield = 2, BagsAtOnce = 5,
        Heat = { harvest = 14, bag = 2 },
        Item = 'meth_bag', ItemData = { label = 'Bag of meth', weight = 2, stack = 50, description = 'Two grams in a small bag. Street dealers buy it.' },
        Seconds = { plant = 10, tend = 8, harvest = 10, bag = 10 },
    },
    coke = {
        Supplies = 2, Stages = 2, StageMinutes = 8, DryMinutes = 8,
        Yield = 4, MoreYield = 1, BagsAtOnce = 4,
        Heat = { harvest = 8, bag = 2 },
        Item = 'coke_bag', ItemData = { label = 'Bag of cocaine', weight = 2, stack = 50, description = 'Two grams in a small bag. Street dealers buy it.' },
        Seconds = { plant = 8, tend = 8, harvest = 8, bag = 10 },
    },
    acid = {
        Supplies = 2, Stages = 2, StageMinutes = 8, DryMinutes = 8,
        Yield = 15, MoreYield = 3, BagsAtOnce = 15,
        Heat = { harvest = 9, bag = 2 },
        Item = 'acid_tabs', ItemData = { label = 'Acid tabs', weight = 1, stack = 50, description = 'A strip of paper with a few tabs. Street dealers buy it.' },
        Seconds = { plant = 8, tend = 6, harvest = 8, bag = 10 },
    },
}
-- What the upgrades do.
Config.Upgrades = {
    equipment = { time = 0.75 },            -- everything takes this part of the time (and MoreYield above)
    security = { heat = 0.5 },              -- part of the normal heat
    staff = { minutes = 1 },                -- workers see to a bed, this long after it needs it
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
-- The acid truck. The team can bring it out at its base, park it anywhere and work in the back. Police tips give the place where it was then.
Config.Truck = {
    Model = 'brickade2', Plate = 'LAB', Fuel = 100,
    HomeRadius = 40.0,       -- metres from its place at the base within which it can be put away
    RepairMinutes = 10,      -- after it was wrecked; everything in the lab is kept
    IdleMinutes = 10,        -- put away by itself when nobody of the team is online for this long
    blip = { sprite = 477, colour = 2, scale = 0.9 },
}
Config.CancelCommand = 'canceldrugrun' -- gives up a supply run (false for none)

-- The police. Work in a lab makes heat (0 to 100, see Heat in Config.Crops), which cools down by itself. At 100 the police get a tip, when enough
-- officers are on duty, and can raid the lab for a while. They take what is being made, the stock and the supplies; the lab and its upgrades stay.
Config.Heat = {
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

-- Reputation (needs rsg-reputation) each time somebody has emptied as many beds as the lab has: points per track, negative takes away. false for none.
Config.Reputation = { tracks = { street = 2, citizen = -2 } }

Config.BlipRange = 400.0     -- a lab somebody could buy shows on the map within this many metres (false: never)
Config.Blips = { own = { sprite = 496, colour = 2, scale = 0.8 }, sale = { sprite = 496, colour = 4, scale = 0.7 } }

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'druglab' -- /druglab [1-13 | grow | supplies | heat], see README.md (false for none)

-- Discord log (rsg-core webhook channel "drugs").
Config.LogOwner = true       -- labs bought and sold, upgrades
Config.LogSupplies = true    -- ordered and fetched supplies
Config.LogBags = true        -- goods packed
Config.LogTruck = true       -- the acid truck brought out, put away or wrecked
Config.LogRaids = true       -- tips and raids
Config.LogAdmin = true       -- the staff command
