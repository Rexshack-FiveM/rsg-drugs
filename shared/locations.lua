-- The labs. The outside places and names come from the game's own script (appbikerbusiness.c). x, y, z of the ground at the door.
Config.Labs = {
    { kind = 'weed', name = 'Mount Chiliad Weed Farm', door = vector3(405.32, 6493.41, 26.71) },
    { kind = 'weed', name = 'Downtown Vinewood Weed Farm', door = vector3(114.67, 164.47, 103.47) },
    { kind = 'weed', name = 'San Chianski Weed Farm', door = vector3(2878.76, 4459.61, 47.35) },
    { kind = 'weed', name = 'Elysian Island Weed Farm', door = vector3(140.29, -2477.95, 4.94) },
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
