-- Inside a lab: the room, the plants, the work and the way out. Nothing here is networked: everybody builds the room from what the server says.
local objects, worker, built, last, got = {}, nil, nil, nil, 0
local LETTERS = { 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i' }
local INSPECT = 'anim@amb@business@weed@weed_inspecting_lo_med_hi@'
local ANIMS = {
    plant = { 'amb@world_human_gardener_plant@male@base', 'base' },
    tend = { INSPECT, 'weed_spraybottle_stand_spraying_01_inspector' },
    harvest = { INSPECT, 'weed_stand_checkingleaves_idle_01_inspector' },
    bag = { 'mini@repair', 'fixing_a_ped' },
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
local function toDoor(place)
    local d = Config.Labs[place].door
    put(d.x, d.y, d.z + 1.0, GetEntityHeading(PlayerPedId()), false)
end

---------------------------------------------------------------- the look of the room
local function set(id, name, on)
    if on == IsInteriorEntitySetActive(id, name) then return false end
    if on then ActivateInteriorEntitySet(id, name) else DeactivateInteriorEntitySet(id, name) end
    return true
end

local function look(s)
    local centre = roomOf(s.kind).centre
    local id, changed = GetInteriorAtCoords(centre.x, centre.y, centre.z), false
    if id == 0 then return end
    local function apply(name, on) if set(id, name, on) then changed = true end end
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
    if changed then RefreshInterior(id) end
end

local function clearBed(i)
    for _, o in ipairs(objects[i] and objects[i].list or {}) do if DoesEntityExist(o) then DeleteEntity(o) end end
    objects[i] = nil
end

local function drawBed(s, i, stage)
    if objects[i] and objects[i].stage == stage then return end
    local room = roomOf(s.kind)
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
    local w, dict = roomOf(s.kind).worker, 'anim@amb@business@weed@weed_inspecting_high_dry@'
    local model = C.model('a_m_y_hippy_01')
    if not model or C.scene ~= s then return end
    worker = CreatePed(4, model, w.x, w.y, w.z, w.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if worker == 0 then worker = nil return end
    SetEntityInvincible(worker, true)
    SetBlockingOfNonTemporaryEvents(worker, true)
    FreezeEntityPosition(worker, true)
    if C.dict(dict) then TaskPlayAnim(worker, dict, 'weed_inspecting_high_idle_01_inspector', 4.0, -4.0, -1, 1, 0.0, false, false, false) end
end

local function draw(s)
    look(s)
    for i in ipairs(roomOf(s.kind).beds) do drawBed(s, i, s.crop.beds[i] and s.crop.beds[i].stage or 0) end
    drawWorker(s)
end

---------------------------------------------------------------- work
-- Plays the work until it is done. False when the player walked off, was hit or died.
local function act(kind, seconds, face)
    local ped, a, at = PlayerPedId(), ANIMS[kind], GetEntityCoords(PlayerPedId())
    if face then
        TaskTurnPedToFaceCoord(ped, face.x, face.y, face.z, 700)
        Wait(700)
    end
    local loaded = C.dict(a[1])
    local till, playAt = GetGameTimer() + seconds * 1000, 0
    C.hud('work', { title = L('work_' .. kind), text = L('work_stop'), seconds = seconds })
    local ok = true
    while GetGameTimer() < till do
        Wait(0)
        DisableControlAction(0, 24, true) -- attack
        DisableControlAction(0, 25, true) -- aim
        if loaded and GetGameTimer() > playAt and not IsEntityPlayingAnim(ped, a[1], a[2], 3) then
            TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false)
            playAt = GetGameTimer() + 1000
        end
        if IsControlJustPressed(0, 73) or IsEntityDead(ped) or IsPedRagdoll(ped) or #(GetEntityCoords(ped) - at) > 1.5 then ok = false break end -- 73: X
    end
    C.hud('work', nil)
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
        local res = C.request('workStart', kind, bed)
        if not res then return end
        local started = GetGameTimer()
        if not act(kind, res.seconds, face) then return C.notify('work_stopped', 'warn') end
        -- Turning round took a moment, so the server never thinks it went too fast.
        while GetGameTimer() - started < res.seconds * 1000 do Wait(0) end
        C.request('workDone')
    end)
end

function C.breach(place)
    guarded(function()
        local res = C.request('raid', place)
        if not res or not res.seconds then return end -- the door was open already
        if not act('breach', res.seconds, Config.Labs[place].door) then return C.notify('work_stopped', 'warn') end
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
    if bed.stage == 0 then return s.supplies > 0 and 'plant' or nil end
    if left(bed) > 0 then return end
    return bed.stage == 3 and 'harvest' or 'tend'
end

local ICONS = { plant = 'fa-solid fa-seedling', tend = 'fa-solid fa-droplet', harvest = 'fa-solid fa-scissors' }
local function addSpots(s)
    local room, z = roomOf(s.kind), vector3(0.0, 0.0, 1.0)
    for i, at in ipairs(room.beds) do
        local options = {}
        for n, kind in ipairs({ 'plant', 'tend', 'harvest' }) do
            options[n] = { name = kind .. i, label = 'target_' .. kind, prompt = 'prompt_' .. kind, icon = ICONS[kind], can = function() return need(i) == kind end,
                act = function() work(kind, i, at) end }
        end
        C.addSpot('bed' .. i, { pos = at + z, radius = 1.1, dist = Config.Reach + 0.6, options = options })
    end
    C.addSpot('table', { pos = room.table + z, radius = 1.2, dist = Config.Reach, options = {
        { name = 'bag', label = 'target_bag', prompt = 'prompt_bag', icon = 'fa-solid fa-box', can = function() return C.scene ~= nil and not C.officer and C.scene.crop.dry > 0 end,
            act = function() work('bag', nil, room.table) end } } })
    C.addSpot('desk', { pos = room.desk + z, radius = 0.9, dist = Config.Reach, options = {
        { name = 'desk', label = 'target_desk', prompt = 'prompt_desk', icon = 'fa-solid fa-laptop', can = function() return C.scene ~= nil and not C.officer end, act = function() C.openPage() end },
        { name = 'seize', label = 'target_seize', prompt = 'prompt_seize', icon = 'fa-solid fa-shield', can = function() return C.officer end, act = seize } } })
    C.addSpot('exit', { pos = room.exit + z, radius = 1.2, dist = Config.Reach + 0.5, options = {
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
    if bed.stage == 0 then return L(s.supplies > 0 and 'bed_empty' or 'bed_no_supplies') end
    local wait = math.ceil(left(bed))
    if wait > 0 then return L('bed_growing', bed.stage, clock(wait)) end
    return L(bed.stage == 3 and 'bed_ready' or s.staff > 0 and 'bed_thirsty_staff' or 'bed_thirsty')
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
            if best and s.crop.beds[best] then
                wait = 0
                text(room.beds[best] + vector3(0.0, 0.0, 1.7), bedText(best))
            elseif #(pos - room.table) < 4.0 then
                wait = 0
                local c = s.crop
                local dryLeft = c.dryLeft and math.max(0, math.ceil(c.dryLeft - (GetGameTimer() - got) / 1000)) or 0
                text(room.table + vector3(0.0, 0.0, 1.4), c.drying > 0 and L('table_drying', c.dry, c.drying, clock(dryLeft)) or L('table_dry', c.dry))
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

RegisterNetEvent('rsg-drugs:client:enter', function(s, officer)
    C.closePage()
    C.moving = true
    C.scene, C.officer, got, last = s, officer, GetGameTimer(), s.place
    local room = roomOf(s.kind)
    fade(true)
    if not IsIplActive(room.ipl) then RequestIpl(room.ipl) end -- rsg-ipl loads it already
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

RegisterNetEvent('rsg-drugs:client:leave', function(place)
    C.closePage()
    reset()
    C.moving = true
    fade(true)
    toDoor(place or last)
    C.moving = false
    fade(false)
end)
RegisterNetEvent('rsg-drugs:client:gone', function() -- somewhere else already
    C.closePage()
    reset()
end)

-- Staff: /druglab check. What the game says about the plants, in the F8 console.
RegisterNetEvent('rsg-drugs:client:check', function()
    if not built then return end
    print(('[rsg-drugs] player: interior %s room %s'):format(GetInteriorFromEntity(PlayerPedId()), GetRoomKeyFromEntity(PlayerPedId())))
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
        local d, ped = Config.Labs[last].door, PlayerPedId()
        FreezeEntityPosition(ped, false)
        SetEntityCoordsNoOffset(ped, d.x, d.y, d.z + 1.0, false, false, false)
        DoScreenFadeIn(0)
    end
end)
