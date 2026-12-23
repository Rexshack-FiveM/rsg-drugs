-- The acid truck. Its lab is a room like the others and is reached through the door of its base, until somebody of the team brings the truck
-- out. From then on the way in is at the back of the truck, wherever it is parked. The server makes the truck and always knows where it is.
local core, fail, labs, T = D.core, D.fail, D.labs, Config.Truck
local trucks, ready = {}, {} -- [lab id] = { ent, net, .. }, [lab id] = time from which a lost truck can be used again
local BACK = 5.0             -- metres from the middle of the truck to the place behind it, as in the game's own script

-- Parked traffic is moved off a spot. False when a player's or a script's vehicle stands there.
function D.clearSpot(at, radius)
    local parked = {}
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - vector3(at.x, at.y, at.z)) < radius then
            local kind = GetEntityPopulationType(v) -- 2 to 5: made by the game itself
            if kind < 2 or kind > 5 or GetPedInVehicleSeat(v, -1) ~= 0 then return false end
            parked[#parked + 1] = v
        end
    end
    for _, v in ipairs(parked) do DeleteEntity(v) end
    return true
end
-- Makes a vehicle and waits until it is there. Nil when it did not work.
function D.makeVehicle(model, at, plate, fuel)
    local v = CreateVehicleServerSetter(joaat(model), 'automobile', at.x, at.y, at.z + 0.8, at.w)
    local tries = 0
    while (not v or v == 0 or not DoesEntityExist(v)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not v or v == 0 or not DoesEntityExist(v) then return end
    SetVehicleNumberPlateText(v, ('%s%04d'):format(plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(v, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(v, fuel) else Entity(v).state:set('fuel', fuel, true) end
    return v
end

local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end

-- The truck of a lab when it is outside, or nil.
function D.truck(lab)
    local t = trucks[lab.id]
    return t and t.ent and DoesEntityExist(t.ent) and t.ent or nil
end
local function back(ent)
    local pos, h = GetEntityCoords(ent), math.rad(GetEntityHeading(ent))
    return vector3(pos.x + math.sin(h) * BACK, pos.y - math.cos(h) * BACK, pos.z)
end
-- On foot at the back of the truck.
function D.atTruck(src, lab)
    local ent, _, ped = D.truck(lab), D.posOf(src)
    return ent ~= nil and ped ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and D.near(src, back(ent), Config.DoorDistance + 2.5)
end
-- Where a lab is now, and whether somebody stands at its way in.
function D.labPos(lab)
    local ent = D.truck(lab)
    return ent and GetEntityCoords(ent) or Config.Labs[lab.place].door
end
function D.atLab(src, lab)
    if D.truck(lab) then return D.atTruck(src, lab) end
    return D.atDoor(src, lab.place)
end
-- The truck stands still while somebody is in the back. The loop below lets go of it again, also when they were only in for a moment.
function D.holdTruck(lab)
    local t = trucks[lab.id]
    FreezeEntityPosition(t.ent, true)
    t.frozen = true
end
-- What keeps people from going in, or nil. Somebody at the wheel does not: the truck stands still as soon as somebody is in the back.
function D.truckBusy(lab)
    local ent = D.truck(lab)
    if ent and GetEntitySpeed(ent) > 0.5 then return 'err_truck_moving' end
end

-- For the page. Nil for a lab that is a building.
function D.truckInfo(lab)
    if not Config.Kinds[lab.kind].truck then return end
    local wait = (ready[lab.id] or 0) - os.time()
    return { out = trucks[lab.id] ~= nil, wait = wait > 0 and math.ceil(wait / 60) or nil }
end

---------------------------------------------------------------- telling the clients
local function list()
    local out = {}
    for id, t in pairs(trucks) do if t.net then out[#out + 1] = { id = id, net = t.net, place = labs[id].place } end end
    return out
end
local function where(lab, to)
    local ent = D.truck(lab)
    local pos = ent and GetEntityCoords(ent)
    for _, src in ipairs(to or D.team(lab)) do TriggerClientEvent('rsg-drugs:client:truckAt', src, lab.id, pos and { x = pos.x, y = pos.y, z = pos.z } or nil) end
    return pos
end
function D.sendTrucks(src)
    TriggerClientEvent('rsg-drugs:client:trucks', src, list())
    local cid = core:GetCitizenId(src)
    for id in pairs(trucks) do if D.access(cid, labs[id]) then where(labs[id], { src }) end end
end

---------------------------------------------------------------- out and away
-- Takes the truck off the street. reason: what the team is told.
function D.dropTruck(lab, reason, ...)
    local t = trucks[lab.id]
    if not t then return end
    for _, src in ipairs(D.people(lab)) do D.leave(src) end
    trucks[lab.id] = nil
    remove(t.ent)
    TriggerClientEvent('rsg-drugs:client:trucks', -1, list())
    where(lab)
    if reason then D.tell(lab, reason, 'warn', ...) end
end

D.on('truckOut', function(src, id)
    local lab, err = D.mine(src, id)
    if not lab then return fail(err) end
    if not Config.Kinds[lab.kind].truck or D.inside[src] then return fail('err_generic') end
    if trucks[id] then return fail('err_truck_out') end
    local wait = (ready[id] or 0) - os.time()
    if wait > 0 then return fail('err_truck_wait', math.ceil(wait / 60)) end
    if #D.people(lab) > 0 then return fail('err_truck_inside') end
    local at = Config.Labs[lab.place].truck
    if not D.clearSpot(at, 6.5) then return fail('err_truck_blocked') end
    local t = { idle = os.time() }
    trucks[id] = t
    local ok, ent = pcall(D.makeVehicle, T.Model, at, T.Plate, T.Fuel)
    if not ok or not ent then trucks[id] = nil return fail('err_generic') end
    if trucks[id] ~= t or labs[id] ~= lab then remove(ent) return fail('err_generic') end -- sold meanwhile
    t.ent, t.net = ent, NetworkGetNetworkIdFromEntity(ent)
    TriggerClientEvent('rsg-drugs:client:trucks', -1, list())
    t.told = where(lab)
    D.log(Config.LogTruck, 'truck_out', src, 'Acid truck brought out', 'info', lab)
    return { ok = true, msg = 'truck_ready', close = true }
end)

D.on('truckIn', function(src, id)
    local lab, err = D.mine(src, id)
    if not lab then return fail(err) end
    local ent = D.truck(lab)
    if not ent or D.inside[src] then return fail('err_changed') end
    if #D.people(lab) > 0 then return fail('err_truck_inside') end
    if D.truckBusy(lab) or GetPedInVehicleSeat(ent, -1) ~= 0 then return fail('err_truck_moving') end
    local at = Config.Labs[lab.place].truck
    if #(GetEntityCoords(ent) - vector3(at.x, at.y, at.z)) > T.HomeRadius then return fail('err_truck_far') end
    D.dropTruck(lab)
    D.log(Config.LogTruck, 'truck_in', src, 'Acid truck put away', 'info', lab)
    return { ok = true, msg = 'truck_stored', close = true }
end)

local function playerOf(ped)
    for _, id in ipairs(GetPlayers()) do if GetPlayerPed(tonumber(id)) == ped then return tonumber(id) end end
end

local function tick(id, t, now)
    local lab = labs[id]
    if not lab then trucks[id] = nil return remove(t.ent) end
    if not t.ent then return end -- being made
    local gone = not DoesEntityExist(t.ent)
    -- The health is only trusted once somebody's game reported it.
    if gone or t.used and now - t.used > 5 and GetVehicleEngineHealth(t.ent) <= 0 then
        ready[id] = now + T.RepairMinutes * 60
        D.log(Config.LogTruck, 'truck_lost', nil, 'Acid truck wrecked', 'warn', lab)
        return D.dropTruck(lab, 'truck_lost', T.RepairMinutes)
    end
    local people, ped = #D.people(lab), GetPedInVehicleSeat(t.ent, -1)
    if ped ~= 0 then
        t.used = t.used or now
        local driver = playerOf(ped)
        if driver and not D.access(core:GetCitizenId(driver), lab) then -- only the team drives it
            TaskLeaveVehicle(ped, t.ent, 16)
            if now - (t.warned or 0) > 5 then t.warned = now D.notify(driver, 'err_key', 'error') end
        end
    end
    if people > 0 then D.holdTruck(lab)
    elseif t.frozen then FreezeEntityPosition(t.ent, false) t.frozen = nil end
    if people > 0 or #D.team(lab) > 0 then t.idle = now
    elseif now - t.idle > T.IdleMinutes * 60 then return D.dropTruck(lab) end
    if not t.told or #(GetEntityCoords(t.ent) - t.told) > 8.0 then t.told = where(lab) end
end

CreateThread(function()
    while true do
        Wait(1500)
        local now, ids = os.time(), {}
        for id in pairs(trucks) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do if trucks[id] then D.guard(tick, id, trucks[id], now) end end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, t in pairs(trucks) do remove(t.ent) end
end)
