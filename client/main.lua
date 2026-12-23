-- The doors and the map, and what the other client files share (table C). The server decides everything that matters.
C = {
    mine = {},     -- [place] = 'owner' or 'key'
    scene = nil,   -- the lab the player is in, as the server sees it (see client/inside.lua)
    officer = false, -- in there as police or medic
    moving = false, busy = false,
}
local spots, zones, ownBlips, saleBlips, tips = {}, {}, {}, {}, {}

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end
function C.help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
-- Asks the server and shows what went wrong. Returns the answer, or nil.
function C.request(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    C.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
end
function C.dead() return IsEntityDead(PlayerPedId()) end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 6000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function C.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash) and hash or nil
end
function C.dict(name) return DoesAnimDictExist(name) and load(RequestAnimDict, HasAnimDictLoaded, name) end

---------------------------------------------------------------- spots: rsg-target, or a marker and the E key
-- A spot: pos, radius, dist, and options = { { name, label, prompt, icon, can, act }, ... }. can has to be quick: rsg-target asks it often.
function C.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function free() return not C.busy and not C.moving end
local function addZone(name)
    local s = spots[name]
    if not s or zones[name] or not C.useTarget() then return end
    local options = {}
    for i, o in ipairs(s.options) do
        options[i] = { name = 'drugs_' .. o.name, label = L(o.label), icon = o.icon, distance = s.dist, canInteract = function() return free() and o.can() == true end,
            onSelect = function() CreateThread(o.act) end }
    end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-drugs:' .. name, options = options })
end
local function removeZone(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[name]) end
    zones[name] = nil
end
function C.addSpot(name, spot) removeZone(name) spots[name] = spot addZone(name) end
function C.removeSpot(name) removeZone(name) spots[name] = nil end

AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait = 700
        if not C.useTarget() and free() and not IsNuiFocused() and not C.dead() and not IsPedInAnyVehicle(PlayerPedId(), false) then
            local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, nil
            for _, s in pairs(spots) do
                local d = #(pos - s.pos)
                if d < s.dist and (not gap or d < gap) then
                    for _, o in ipairs(s.options) do if o.can() then best, gap = o, d break end end
                end
            end
            if best then
                wait = 0
                C.help(best.prompt)
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map
local function blip(at, look, text, short)
    local b = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(b, look.sprite)
    SetBlipColour(b, look.colour)
    SetBlipScale(b, look.scale)
    SetBlipAsShortRange(b, short)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(b)
    return b
end
local function drop(list, k)
    if list[k] and DoesBlipExist(list[k]) then RemoveBlip(list[k]) end
    list[k] = nil
end

RegisterNetEvent('rsg-drugs:client:mine', function(list)
    C.mine = {}
    for _, m in ipairs(list) do if C.mine[m.place] ~= 'owner' then C.mine[m.place] = m.kind end end
    for i, def in ipairs(Config.Labs) do
        drop(ownBlips, i)
        drop(saleBlips, i)
        if C.mine[i] then ownBlips[i] = blip(def.door, Config.Blips.own, def.name, true) end
    end
end)

-- For the police: a lab they may raid. seconds nil: not any more.
RegisterNetEvent('rsg-drugs:client:tip', function(place, seconds)
    drop(tips, place)
    if not seconds or not Config.Raid.blip or not Config.Labs[place] then return end
    local b = blip(Config.Labs[place].door, Config.Raid.blip, L('blip_tip'), false)
    tips[place] = b
    SetTimeout(seconds * 1000, function() if tips[place] == b then drop(tips, place) end end)
end)

RegisterNetEvent('rsg-drugs:client:waypoint', function(place)
    local d = Config.Labs[place] and Config.Labs[place].door
    if d then SetNewWaypoint(d.x, d.y) end
end)

CreateThread(function()
    TriggerServerEvent('rsg-drugs:server:hello')
    for i, def in ipairs(Config.Labs) do
        C.addSpot('door' .. i, { pos = def.door + vector3(0.0, 0.0, 1.0), radius = 1.5, dist = Config.DoorDistance + 0.5, options = {
            { name = 'door', label = 'target_door', prompt = 'prompt_door', icon = 'fa-solid fa-door-open', can = function() return C.scene == nil end, act = function() C.openPage(i) end },
        } })
    end
    while true do
        local pos, here = GetEntityCoords(PlayerPedId()), Config.BlipRange and not C.scene and exports['rsg-core']:GetPlayerData() ~= nil
        for i, def in ipairs(Config.Labs) do
            local show = here and not C.mine[i] and #(pos - def.door) < Config.BlipRange
            if not show then drop(saleBlips, i) elseif not saleBlips[i] then saleBlips[i] = blip(def.door, Config.Blips.sale, L('blip_sale'), true) end
        end
        Wait(1500)
    end
end)

-- A ring on the ground at the doors, for whoever stands near.
CreateThread(function()
    while true do
        local wait, pos = 800, GetEntityCoords(PlayerPedId())
        if not C.scene then
            for _, def in ipairs(Config.Labs) do
                local d = def.door
                if #(pos - d) < 15.0 then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.1, 1.1, 0.5, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, list in ipairs({ ownBlips, saleBlips, tips }) do for k in pairs(list) do drop(list, k) end end
    for name in pairs(zones) do removeZone(name) end
end)
