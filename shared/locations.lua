-- The labs. The outside places and names come from the game's own scripts (appbikerbusiness.c; the Freakshop from am_mp_smpl_interior_ext.c).
-- x, y, z of the ground at the door. A lab is stored with the number of its place: only add new ones at the end.
Config.Labs = {
    { kind = 'weed', name = 'Mount Chiliad Weed Farm', door = vector3(405.22, 6493.18, 27.08) },
    { kind = 'weed', name = 'Downtown Vinewood Weed Farm', door = vector3(114.67, 164.47, 103.47) },
    { kind = 'weed', name = 'San Chianski Weed Farm', door = vector3(2878.76, 4459.61, 47.35) },
    { kind = 'weed', name = 'Elysian Island Weed Farm', door = vector3(140.29, -2477.95, 4.94) },
    { kind = 'meth', name = 'Paleto Bay Meth Lab', door = vector3(46.57, 6299.00, 30.20) },
    { kind = 'meth', name = 'El Burro Heights Meth Lab', door = vector3(1453.14, -1686.12, 64.96) },
    { kind = 'meth', name = 'Senora Desert Meth Lab', door = vector3(208.06, 2456.77, 54.83) },
    { kind = 'meth', name = 'Terminal Meth Lab', door = vector3(1189.59, -3098.62, 4.73) },
    { kind = 'coke', name = 'Paleto Bay Cocaine Lockup', door = vector3(58.64, 6469.08, 30.31) },
    { kind = 'coke', name = 'Morningwood Cocaine Lockup', door = vector3(-1464.77, -390.15, 37.30) },
    { kind = 'coke', name = 'Zancudo River Cocaine Lockup', door = vector3(376.97, 3590.41, 32.22) },
    { kind = 'coke', name = 'Elysian Island Cocaine Lockup', door = vector3(-256.84, -2586.22, 4.91) },
    { kind = 'acid', name = 'Freakshop Acid Lab', door = vector3(597.30, -407.59, 25.03), truck = vector4(604.46, -429.27, 23.74, 264.6) }, -- truck: where it is brought out
}

-- The rooms. All players share the room of a kind, each lab in its own world (routing bucket). rsg-ipl loads it.
-- entry: x, y, z of somebody standing there, heading. The other z values are the floor.
Config.Interiors = {
    weed = {
        ipl = 'bkr_biker_interior_placement_interior_3_biker_dlc_int_ware02_milo',
        centre = vector3(1049.6, -3196.6, -38.5),
        entry = vector4(1065.6, -3183.4, -39.16, 90.0),
        exit = vector3(1066.3, -3183.4, -40.16),
        desk = vector3(1045.2, -3194.81, -39.17),   -- the laptop
        table = vector3(1038.2, -3205.6, -39.17),   -- where the crop is bagged
        worker = vector4(1048.75, -3190.87, -39.14, 0.0), -- a place the game uses for its own workers
        -- The beds, four pots each: centre on the floor. They are ours and not the game's own plants, whose places are not known.
        beds = {
            vector3(1053.0, -3191.5, -40.16), vector3(1057.0, -3191.5, -40.16), vector3(1061.0, -3191.5, -40.16),
            vector3(1053.0, -3197.0, -40.16), vector3(1057.0, -3197.0, -40.16), vector3(1061.0, -3197.0, -40.16),
            vector3(1053.0, -3202.5, -40.16), vector3(1057.0, -3202.5, -40.16), vector3(1061.0, -3202.5, -40.16),
        },
        -- One model for each stage. Pots stand this far from the centre of the bed.
        plants = { 'bkr_prop_weed_01_small_01b', 'bkr_prop_weed_med_01b', 'bkr_prop_weed_lrg_01b' },
        spread = 0.45,
    },
    -- In the other rooms the game's own equipment is used. beds: where the work is done. radius: how big those places are (default 1.1).
    meth = {
        ipl = 'bkr_biker_interior_placement_interior_2_biker_dlc_int_ware01_milo',
        centre = vector3(1009.5, -3196.6, -38.5),
        entry = vector4(997.4, -3200.6, -36.39, 270.0),
        exit = vector3(996.51, -3201.35, -37.40),
        desk = vector3(1001.94, -3194.26, -39.99),
        table = vector3(1010.66, -3198.45, -39.99),
        worker = vector4(1007.73, -3195.44, -39.0, 0.0),
        beds = { vector3(1008.73, -3196.65, -39.99), vector3(1011.63, -3196.62, -39.99) }, -- the cooking tanks
        radius = 0.9,
    },
    coke = {
        ipl = 'bkr_biker_interior_placement_interior_4_biker_dlc_int_ware03_milo',
        centre = vector3(1093.6, -3196.6, -38.5),
        entry = vector4(1088.7, -3188.6, -38.99, 180.0),
        exit = vector3(1088.67, -3187.5, -39.99),
        desk = vector3(1086.62, -3194.34, -39.99),
        table = vector3(1102.09, -3198.65, -39.99), -- the press
        worker = vector4(1095.82, -3199.84, -39.0, 6.0),
        beds = { vector3(1088.87, -3195.23, -39.99), vector3(1091.19, -3195.23, -39.99), vector3(1094.80, -3196.24, -39.99), vector3(1096.98, -3196.23, -39.99) }, -- the cutting tables
        radius = 0.9,
    },
    acid = { -- the back of the truck; the game has this room loaded already
        centre = vector3(485.0, -2625.0, -50.0),
        entry = vector4(484.69, -2625.36, -48.66, 270.0),
        exit = vector3(482.43, -2624.0, -49.66),
        desk = vector3(481.06, -2625.99, -49.66),   -- the shelf with supplies
        table = vector3(481.03, -2623.97, -49.66),  -- the shelf with goods
        worker = vector4(489.0, -2624.4, -48.66, 90.0),
        beds = { vector3(486.22, -2623.93, -49.66), vector3(484.6, -2625.76, -49.66), vector3(488.0, -2626.0, -49.66) },
        radius = 0.6,
        ghost = true, -- the worker does not block the narrow room
    },
}

-- Where vans with supplies stand (x, y, z on the ground, heading). These are places the game uses for its tow truck work.
Config.Pickups = {
    vector4(1575.54, 6463.81, 23.93, 153.6), vector4(-267.59, 6067.26, 30.47, 123.2), vector4(-676.63, 5776.22, 16.33, 66.2),
    vector4(-546.12, 5278.68, 73.14, 159.2), vector4(757.70, 4175.21, 39.71, 10.4), vector4(1367.97, 4386.02, 43.38, 174.4),
    vector4(1933.28, 4647.56, 39.49, 133.4), vector4(2354.31, 4933.01, 41.52, 122.2), vector4(3511.66, 3783.91, 28.93, 348.0),
    vector4(2779.48, 3482.66, 54.27, 246.6), vector4(1708.25, 3752.30, 33.08, 229.6), vector4(1691.36, 4972.12, 42.18, 96.3),
    vector4(1041.75, -791.08, 56.99, 0.8), vector4(1191.64, -1571.00, 38.40, 0.8), vector4(591.98, -2636.68, 5.08, 89.8),
    vector4(353.69, -1970.33, 23.42, 319.4), vector4(850.95, -1840.61, 28.08, 266.2), vector4(1115.43, -2392.82, 30.33, 53.4),
    vector4(-1019.02, -1526.08, 4.60, 34.8), vector4(-222.35, -1692.62, 32.88, 180.8), vector4(455.24, -1695.94, 28.29, 139.8),
    vector4(-1503.19, -514.29, 31.81, 55.6),
}
