-- The supply run: the route to the van, the van, and the way back to the door of the lab (or to the acid truck).
local R = Config.Run
local run, blip, blipKey

local function route(key, pos, label)
    if blipKey == key then return end
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
    blip, blipKey = nil, key
    if not key then return end
    blip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(blip, 1)
    SetBlipColour(blip, 5)
    SetBlipRoute(blip, true)
    SetBlipRouteColour(blip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(label))
    EndTextCommandSetBlipName(blip)
end

local function entity(net)
    if not net or not NetworkDoesNetworkIdExist(net) then return end
    local e = NetworkGetEntityFromNetworkId(net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

-- The van is made by the server a little above the ground, with its engine off.
local function settle(van)
    if not NetworkHasControlOfEntity(van) or not HasCollisionLoadedAroundEntity(van) then return false end
    SetVehicleOnGroundProperly(van)
    return true
end
local function startEngine(van)
    local fuel = tonumber(Entity(van).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(van) <= 0 then return end
    SetVehicleNeedsToBeHotwired(van, false)
    SetVehicleUndriveable(van, false)
    SetVehicleEngineOn(van, true, false, false)
end

-- Same rule as the server, for the bar on the screen only.
local function loadPercent(van)
    local damage = math.max(0.0, 1000.0 - GetVehicleBodyHealth(van))
    if damage <= R.CarefulDamage then return 100 end
    local lost = (damage - R.CarefulDamage) / math.max(1, R.FullDamage - R.CarefulDamage)
    return math.floor(math.max(R.MinShare, 1.0 - lost * (1.0 - R.MinShare)) * 100 + 0.5)
end

local function loop(id)
    local settled, tries, nextSlow, nextTry, shown = false, 0, 0, 0, nil
    while run and run.id == id do
        local wait, now, at = 250, GetGameTimer(), Config.Pickups[run.pickup]
        local dest = vector3(run.dest.x, run.dest.y, run.dest.z)
        local van, ped = entity(run.net), PlayerPedId()
        local driver = van and GetPedInVehicleSeat(van, -1) == ped
        if now >= nextSlow then
            nextSlow = now + 250
            if van and not settled then settled = settle(van) end
            local key, percent
            if driver then
                route(('dest%d,%d'):format(dest.x // 1, dest.y // 1), dest, 'blip_drop')
                key, percent = 'run_back', loadPercent(van)
            elseif run.stage == 'drive' and van then
                local p = GetEntityCoords(van)
                route(('van%d,%d'):format(p.x // 20, p.y // 20), p, 'blip_van')
                key, percent = 'run_return', loadPercent(van)
            else
                route('pickup', at, 'blip_van')
                key = 'run_go'
            end
            local line = key .. (percent or '')
            if line ~= shown then
                shown = line
                C.hud('run', { title = L('run_title'), text = L(key), percent = percent, label = L('run_load') })
            end
            if driver then
                if GetIsVehicleEngineRunning(van) then tries = 15 -- from now on the driver may switch it off
                elseif tries < 15 or IsControlPressed(0, 71) then tries = tries + 1 startEngine(van) end
            end
        end
        if van and not driver and #(GetEntityCoords(ped) - GetEntityCoords(van)) < 40.0 then
            wait = 0
            local p = GetEntityCoords(van)
            DrawMarker(2, p.x, p.y, p.z + 2.4, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.7, 0.7, 0.6, 45, 212, 191, 190, true, false, 2, false, nil, nil, false)
        elseif driver and #(GetEntityCoords(van) - dest) < R.DropRadius then
            wait = 0
            if GetEntitySpeed(van) > 1.0 then C.help('help_drop')
            elseif now >= nextTry and run.stage == 'drive' then
                nextTry = now + 3000
                CreateThread(function()
                    Wait(500) -- the server has to see where the van stands
                    if run and run.id == id then C.request('deliver', id) end
                end)
            end
        end
        Wait(wait)
    end
end

local function stop()
    local van, ped = run and entity(run.net), PlayerPedId()
    run = nil
    route(nil)
    C.hud('run', nil)
    if van and IsPedInVehicle(ped, van, false) then TaskLeaveVehicle(ped, van, 0) end
end

RegisterNetEvent('rsg-drugs:client:run', function(new)
    if not new then return stop() end
    local fresh = not run or run.id ~= new.id
    run = new
    if fresh then CreateThread(function() loop(new.id) end) end
end)

if Config.CancelCommand then
    RegisterCommand(Config.CancelCommand, function() if not IsNuiFocused() then C.request('runCancel') end end, false)
end

-- Back at the character screen: the server has already ended the run.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data and run then stop() end end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() and blip then RemoveBlip(blip) end end)
