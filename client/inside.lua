-- Inside a lab: the room, the plants, the work and the way out. Nothing here is networked: everybody builds the room from what the server says.
local objects, worker, built, last, got = {}, nil, nil, nil, 0 -- last: where the player comes out
local LETTERS = { 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i' }
local INSPECT = 'anim@amb@business@weed@weed_inspecting_lo_med_hi@'
local COOK, GAUGES = 'anim@amb@business@meth@meth_monitoring_cooking@cooking@', 'anim@amb@business@meth@meth_monitoring_cooking@monitoring@'
local WEIGH = 'anim@amb@business@meth@meth_smash_weight_check@'
local CUT, PRESS = 'anim@amb@business@coc@coc_unpack_cut_left@', 'anim@amb@business@coc@coc_packing_hi@'
local ACID = 'anim@scripted@npc@freemode@ig1_cook_lab@'
local ANIMS = {
    weed = {
        plant = { 'amb@world_human_gardener_plant@male@base', 'base' },
        tend = { INSPECT, 'weed_spraybottle_stand_spraying_01_inspector' },
        harvest = { INSPECT, 'weed_stand_checkingleaves_idle_01_inspector' },
        bag = { 'mini@repair', 'fixing_a_ped' },
        worker = { 'anim@amb@business@weed@weed_inspecting_high_dry@', 'weed_inspecting_high_idle_01_inspector', model = 'a_m_y_hippy_01' },
    },
    meth = {
        plant = { COOK, 'chemical_pour_short_cooker' },
        tend = { GAUGES, 'check_guages_monitor' },
        harvest = { COOK, 'look_around_v2_cooker' },
        bag = { WEIGH, 'break_weigh_char01' },
        worker = { GAUGES, 'base_idle_guage_monitor', model = 'mp_m_meth_01' },
    },
    coke = {
        plant = { CUT, 'coke_cut_v1_coccutter' },
        tend = { CUT, 'coke_cut_coccutter' },
        harvest = { CUT, 'coke_cut_v5_coccutter' },
        bag = { PRESS, 'full_cycle_v1_pressoperator' },
        worker = { PRESS, 'base_pressoperator', model = 'mp_m_cocaine_01' },
    },
    acid = {
        plant = { ACID .. 'flask_rack@', 'idle_01' },
        tend = { ACID .. 'condensors@', 'idle_01' },
        harvest = { ACID .. 'acid_sheets@', 'idle_01' },
        bag = { ACID .. 'acid_sheets@', 'idle_02' },
        worker = { ACID .. 'condensors@', 'base', model = 'a_m_y_hippy_01' },
    },
    breach = { 'missheistfbi3b_ig7', 'lift_fibagent_loop' },
    seize = { 'mini@repair', 'fixing_a_ped' },
}

local function roomOf(kind) return Config.Interiors[kind] end

local function fade(out)
    if out then DoScreenFadeOut(400) else DoScreenFadeIn(600) end
    local limit = GetGameTimer() + 1500
    while not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) and GetGameTimer() < limit do Wait(0) end
end

-- Moves the player and waits until the floor is there, so nobody falls through the map.
local function put(x, y, z, heading, interior)
    local ped = PlayerPedId()
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, heading)
    SetGameplayCamRelativeHeading(0.0)
    local limit = GetGameTimer() + 8000
    while GetGameTimer() < limit do
        local id = interior and GetInteriorAtCoords(x, y, z) or 0
        if (not interior or id ~= 0 and IsInteriorReady(id)) and HasCollisionLoadedAroundEntity(ped) then break end
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
    end
    FreezeEntityPosition(ped, false)
end

---------------------------------------------------------------- the look of the room
local function set(id, name, on)
    if on == IsInteriorEntitySetActive(id, name) then return false end
    if on then ActivateInteriorEntitySet(id, name) else DeactivateInteriorEntitySet(id, name) end
    return true
end

-- Which of the game's own things are in the room, for each kind. apply(name, on).
local LOOKS = {}
function LOOKS.weed(s, apply)
    apply('weed_standard_equip', s.equipment == 0)
    apply('weed_upgrade_equip', s.equipment > 0)
    apply('weed_low_security', s.security == 0)
    apply('weed_security_upgrade', s.security > 0)
    apply('weed_chairs', true)
    apply('weed_set_up', true)
    apply('weed_drying', s.crop.drying > 0)
    apply('weed_production', s.crop.dry > 0)
    for _, l in ipairs(LETTERS) do
        -- The game's own plants stay away; ours stand where the work is.
        for stage = 1, 3 do apply(('weed_growth%s_stage%d'):format(l, stage), false) end
        apply('weed_hose' .. l, false)
        apply(('light_growth%s_stage23_standard'):format(l), s.equipment == 0)
        apply(('light_growth%s_stage23_upgrade'):format(l), s.equipment > 0)
    end
end
function LOOKS.meth(s, apply)
    apply('meth_lab_empty', false)
    apply('meth_lab_setup', true)
    apply('meth_lab_basic', s.equipment == 0)
    apply('meth_lab_upgrade', s.equipment > 0)
    apply('meth_lab_security_high', s.security > 0)
    apply('meth_lab_production', s.crop.drying + s.crop.dry > 0)
end
function LOOKS.coke(s, apply)
    local better, running = s.equipment > 0, 0
    for _, bed in ipairs(s.crop.beds) do if bed.stage > 0 then running = running + 1 end end
    apply('set_up', true)
    apply('equipment_basic', not better)
    apply('equipment_upgrade', better)
    apply('coke_press_basic', not better)
    apply('coke_press_upgrade', better)
    apply('table_equipment', not better)
    apply('table_equipment_upgrade', better)
    apply('production_basic', not better and s.crop.drying + s.crop.dry > 0)
    apply('production_upgrade', better and s.crop.drying + s.crop.dry > 0)
    apply('security_low', s.security == 0)
    apply('security_high', s.security > 0)
    -- Cocaine on the tables: as much as is being worked on, because it is not known which table each of these is.
    for i = 1, 3 do apply('coke_cut_0' .. i, running >= i) end
    for i = 4, 5 do apply('coke_cut_0' .. i, better and running >= i - 1) end
end
function LOOKS.acid(s, apply) -- the shelves fill up in five steps, like in the game
    local goods, stock = (s.crop.drying + s.crop.dry) / (#s.crop.beds * Config.Crops.acid.Yield), s.supplies / Config.Kinds.acid.supplies
    for i = 1, 5 do
        apply('set_product_0' .. i, goods > (i - 1) / 5)
        apply('set_supplies_0' .. i, stock > (i - 1) / 5)
    end
    apply('set_equipment_upgrade', s.equipment > 0)
end

local function look(s)
    local centre = roomOf(s.kind).centre
    local id, changed = GetInteriorAtCoords(centre.x, centre.y, centre.z), false
    if id == 0 then return end
    LOOKS[s.kind](s, function(name, on) if set(id, name, on) then changed = true end end)
    if changed then RefreshInterior(id) end
end

local function clearBed(i)
    for _, o in ipairs(objects[i] and objects[i].list or {}) do if DoesEntityExist(o) then DeleteEntity(o) end end
    objects[i] = nil
end

local function drawBed(s, i, stage)
    local room = roomOf(s.kind)
    if not room.plants or objects[i] and objects[i].stage == stage then return end
    local list = {}
    local model = stage > 0 and C.model(room.plants[stage]) or nil
    if C.scene ~= s then return end -- left, or a newer picture is being drawn
    clearBed(i)
    if model then
        -- The origin of these models is the bottom of the pot. Their size (GetModelDimensions) says otherwise and cannot be used.
        for n = 0, 3 do
            local x, y = room.beds[i].x + (n % 2 == 0 and -1 or 1) * room.spread, room.beds[i].y + (n < 2 and -1 or 1) * room.spread
            local obj = CreateObjectNoOffset(model, x, y, room.beds[i].z, false, false, false)
            if obj ~= 0 then
                SetEntityHeading(obj, (i * 67 + n * 93) % 360 + 0.0)
                FreezeEntityPosition(obj, true)
                list[#list + 1] = obj
            end
        end
        SetModelAsNoLongerNeeded(model)
    end
    objects[i] = { stage = stage, list = list }
end

local function removeWorker()
    if worker and DoesEntityExist(worker) then DeleteEntity(worker) end
    worker = nil
end
local function drawWorker(s)
    if s.staff == 0 then return removeWorker() end
    if worker and DoesEntityExist(worker) then return end
    local w, a = roomOf(s.kind).worker, ANIMS[s.kind].worker
    local model = C.model(a.model)
    if not model or C.scene ~= s then return end
    worker = CreatePed(4, model, w.x, w.y, w.z, w.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if worker == 0 then worker = nil return end
    SetEntityInvincible(worker, true)
    SetBlockingOfNonTemporaryEvents(worker, true)
    FreezeEntityPosition(worker, true)
    if roomOf(s.kind).ghost then SetEntityCollision(worker, false, false) end
    if C.dict(a[1]) and worker then TaskPlayAnim(worker, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false) end
end

local function draw(s)
    look(s)
    for i in ipairs(roomOf(s.kind).beds) do drawBed(s, i, s.crop.beds[i] and s.crop.beds[i].stage or 0) end
    drawWorker(s)
end

---------------------------------------------------------------- work
-- Plays the work until it is done. False when the player walked off, was hit or died.
-- crop: the kind of lab, for work on the goods.
local function act(kind, seconds, face, crop)
    local ped, a, at = PlayerPedId(), crop and ANIMS[crop][kind] or ANIMS[kind], GetEntityCoords(PlayerPedId())
    if face then
        TaskTurnPedToFaceCoord(ped, face.x, face.y, face.z, 700)
        Wait(700)
    end
    local loaded = C.dict(a[1])
    local till, playAt = GetGameTimer() + seconds * 1000, 0
    C.hud('work', { title = L(crop and crop ~= 'weed' and ('target_%s_%s'):format(kind, crop) or 'work_' .. kind), text = L('work_stop'), seconds = seconds })
    local ok, hold = true, crop ~= nil and crop ~= 'weed' -- these animations of the game move whoever plays them, so the player is held in place
    if hold then FreezeEntityPosition(ped, true) end
    while GetGameTimer() < till do
        Wait(0)
        DisableControlAction(0, 24, true) -- attack
        DisableControlAction(0, 25, true) -- aim
        if loaded and GetGameTimer() > playAt and not IsEntityPlayingAnim(ped, a[1], a[2], 3) then
            TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false)
            playAt = GetGameTimer() + 1000
        end
        if IsControlJustPressed(0, 73) or IsEntityDead(ped) or IsPedRagdoll(ped) or #(GetEntityCoords(ped) - at) > 1.5 then ok = false break end -- 73: X
        if crop and not C.scene then ok = false break end -- sent out
    end
    C.hud('work', nil)
    if hold and not C.moving then FreezeEntityPosition(ped, false) end
    StopAnimTask(ped, a[1], a[2], 3.0)
    if loaded then RemoveAnimDict(a[1]) end
    return ok
end

local function guarded(fn)
    if C.busy or C.moving or C.dead() then return end
    C.busy = true
    local ok, err = pcall(fn)
    C.busy = false
    if not ok then print(('^1[rsg-drugs] %s^0'):format(tostring(err))) end
end

local function work(kind, bed, face)
    guarded(function()
        local res, crop = C.request('workStart', kind, bed), C.scene and C.scene.kind
        if not res or not crop then return end
        local started = GetGameTimer()
        if not act(kind, res.seconds, face, crop) then return C.notify('work_stopped', 'warn') end
        -- Turning round took a moment, so the server never thinks it went too fast.
        while GetGameTimer() - started < res.seconds * 1000 do Wait(0) end
        C.request('workDone')
    end)
end

-- truck: the lab whose acid truck the officer stands behind, or nil.
function C.breach(place, truck)
    guarded(function()
        local res = C.request('raid', place or false, truck or false)
        if not res or not res.seconds then return end -- the door was open already
        if not act('breach', res.seconds, place and Config.Labs[place].door or nil) then return C.notify('work_stopped', 'warn') end
        C.request('raidDone')
    end)
end

local function seize()
    guarded(function()
        local res = C.request('seize')
        if not res then return end
        if not act('seize', res.seconds) then return C.notify('work_stopped', 'warn') end
        C.request('seizeDone')
    end)
end

---------------------------------------------------------------- spots
-- What a bed needs now: 'plant', 'tend', 'harvest' or nil. The time runs on here after the last word from the server.
local function left(bed) return math.max(0, bed.left - (GetGameTimer() - got) / 1000) end
local function need(i)
    local s = C.scene
    local bed = s and not C.officer and s.crop.beds[i]
    if not bed then return end
    if bed.stage == 0 then return s.supplies >= Config.Crops[s.kind].Supplies and 'plant' or nil end
    if left(bed) > 0 then return end
    return bed.stage == Config.Crops[s.kind].Stages and 'harvest' or 'tend'
end

local ICONS = { plant = 'fa-solid fa-seedling', tend = 'fa-solid fa-droplet', harvest = 'fa-solid fa-scissors' }
local LAB_ICONS = { plant = 'fa-solid fa-flask', tend = 'fa-solid fa-gauge', harvest = 'fa-solid fa-check' }
-- The name of a text for this kind of lab. Weed has its own; the others share `_lab`, or have one each for the work.
local function own(key, kind) return kind == 'weed' and key or key .. '_lab' end
local function named(key, kind) return kind == 'weed' and key or key .. '_' .. kind end
local function addSpots(s)
    local room, z = roomOf(s.kind), vector3(0.0, 0.0, 1.0)
    local icons, small = s.kind == 'weed' and ICONS or LAB_ICONS, room.radius
    for i, at in ipairs(room.beds) do
        local options = {}
        for n, kind in ipairs({ 'plant', 'tend', 'harvest' }) do
            options[n] = { name = kind .. i, label = named('target_' .. kind, s.kind), prompt = named('prompt_' .. kind, s.kind), icon = icons[kind], can = function() return need(i) == kind end,
                act = function() work(kind, i, at) end }
        end
        C.addSpot('bed' .. i, { pos = at + z, radius = small or 1.1, dist = Config.Reach + 0.6, options = options })
    end
    C.addSpot('table', { pos = room.table + z, radius = small or 1.2, dist = Config.Reach, options = {
        { name = 'bag', label = named('target_bag', s.kind), prompt = named('prompt_bag', s.kind), icon = 'fa-solid fa-box', can = function() return C.scene ~= nil and not C.officer and C.scene.crop.dry > 0 end,
            act = function() work('bag', nil, room.table) end } } })
    C.addSpot('desk', { pos = room.desk + z, radius = small or 0.9, dist = Config.Reach, options = {
        { name = 'desk', label = room.ghost and 'target_desk_acid' or 'target_desk', prompt = room.ghost and 'prompt_desk_acid' or 'prompt_desk', icon = 'fa-solid fa-laptop', can = function() return C.scene ~= nil and not C.officer end, act = function() C.openPage() end },
        { name = 'seize', label = 'target_seize', prompt = 'prompt_seize', icon = 'fa-solid fa-shield', can = function() return C.officer end, act = seize } } })
    C.addSpot('exit', { pos = room.exit + z, radius = small or 1.2, dist = Config.Reach + 0.5, options = {
        { name = 'exit', label = 'target_exit', prompt = 'prompt_exit', icon = 'fa-solid fa-door-open', can = function() return C.scene ~= nil end, act = function() C.request('leave') end } } })
end

-- What is over the beds and the table when somebody is near: text(pos, words).
local function text(pos, words)
    SetDrawOrigin(pos.x, pos.y, pos.z, 0)
    SetTextScale(0.0, 0.3)
    SetTextFont(0)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(words)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end
local function clock(seconds) return ('%d:%02d'):format(seconds // 60, seconds % 60) end

local function bedText(i)
    local s = C.scene
    local bed = s.crop.beds[i]
    local W, wait = Config.Crops[s.kind], math.ceil(left(bed))
    if bed.stage == 0 then return L(own(s.supplies >= W.Supplies and 'bed_empty' or 'bed_no_supplies', s.kind)) end
    if wait > 0 then return L(own('bed_growing', s.kind), bed.stage, W.Stages, clock(wait)) end
    return L(own(bed.stage == W.Stages and 'bed_ready' or s.staff > 0 and 'bed_thirsty_staff' or 'bed_thirsty', s.kind))
end

local function loop(id)
    while C.scene and C.scene.id == id do
        local wait, s, pos = 250, C.scene, GetEntityCoords(PlayerPedId())
        local room = roomOf(s.kind)
        if not IsNuiFocused() then
            local best, gap
            for i, at in ipairs(room.beds) do
                local d = #(pos - at)
                if d < 3.2 and (not gap or d < gap) then best, gap = i, d end
            end
            local t = #(pos - room.table)
            if best and s.crop.beds[best] and gap <= t then
                wait = 0
                text(room.beds[best] + vector3(0.0, 0.0, 1.7), bedText(best))
            elseif t < 4.0 then
                wait = 0
                local c = s.crop
                local dryLeft = c.dryLeft and math.max(0, math.ceil(c.dryLeft - (GetGameTimer() - got) / 1000)) or 0
                text(room.table + vector3(0.0, 0.0, 1.4), c.drying > 0 and L(own('table_drying', s.kind), c.dry, c.drying, clock(dryLeft)) or L(own('table_dry', s.kind), c.dry))
            end
            local e = room.exit
            if #(pos - e) < 10.0 then
                wait = 0
                DrawMarker(1, e.x, e.y, e.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.3, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
            end
        end
        Wait(wait)
    end
end

---------------------------------------------------------------- in and out
local function removeAll()
    for i in pairs(objects) do clearBed(i) end
    removeWorker()
    if not built then return end
    for i in ipairs(roomOf(built).beds) do C.removeSpot('bed' .. i) end
    for _, name in ipairs({ 'table', 'desk', 'exit' }) do C.removeSpot(name) end
    built = nil
end
local function reset()
    C.scene, C.officer = nil, false
    removeAll()
end

RegisterNetEvent('rsg-drugs:client:enter', function(s, officer, out) -- out: where the player stands outside
    C.closePage()
    C.moving = true
    C.scene, C.officer, got, last = s, officer, GetGameTimer(), out
    local room = roomOf(s.kind)
    fade(true)
    if room.ipl and not IsIplActive(room.ipl) then RequestIpl(room.ipl) end -- rsg-ipl loads it already
    put(room.entry.x, room.entry.y, room.entry.z, room.entry.w, true)
    C.moving = false
    if not C.scene then return fade(false) end -- sent out again meanwhile
    built = s.kind
    addSpots(s)
    draw(C.scene)
    fade(false)
    if C.scene then loop(s.id) end
end)

RegisterNetEvent('rsg-drugs:client:scene', function(s)
    if not C.scene or C.scene.id ~= s.id then return end
    C.scene, got = s, GetGameTimer()
    if built then draw(s) end
end)

RegisterNetEvent('rsg-drugs:client:leave', function(out)
    C.closePage()
    reset()
    C.moving = true
    fade(true)
    put(out.x, out.y, out.z, GetEntityHeading(PlayerPedId()), false)
    C.moving = false
    fade(false)
end)
RegisterNetEvent('rsg-drugs:client:gone', function() -- somewhere else already
    C.closePage()
    reset()
end)

-- Staff: /druglab check. Where the player is and what the game says about the plants, in the F8 console.
RegisterNetEvent('rsg-drugs:client:check', function()
    if not built then return end
    local me = GetEntityCoords(PlayerPedId())
    print(('[rsg-drugs] %s, player at %.2f, %.2f, %.2f, heading %.1f'):format(built, me.x, me.y, me.z, GetEntityHeading(PlayerPedId())))
    print(('[rsg-drugs] player: interior %s room %s'):format(GetInteriorFromEntity(PlayerPedId()), GetRoomKeyFromEntity(PlayerPedId())))
    if not roomOf(built).plants then return end
    for i in ipairs(roomOf(built).beds) do
        local bed = objects[i] or { stage = 'not drawn', list = {} }
        print(('[rsg-drugs] bed %d: stage %s, %d plants'):format(i, bed.stage, #bed.list))
        local o = bed.list[1]
        if o and DoesEntityExist(o) then
            local at, low, high = GetEntityCoords(o), GetModelDimensions(GetEntityModel(o))
            print(('  at %.2f %.2f %.2f, model from %.2f to %.2f, interior %s room %s, on screen %s'):format(at.x, at.y, at.z, low.z, high.z,
                GetInteriorFromEntity(o), GetRoomKeyFromEntity(o), tostring(IsEntityOnScreen(o))))
        end
    end
end)

exports('IsInLab', function() return C.scene ~= nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local was = C.scene ~= nil or C.moving
    reset()
    if was and last then
        local ped = PlayerPedId()
        FreezeEntityPosition(ped, false)
        SetEntityCoordsNoOffset(ped, last.x, last.y, last.z, false, false, false)
        DoScreenFadeIn(0)
    end
end)
