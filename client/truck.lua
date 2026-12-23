-- The acid trucks that are out: the way in at their back, and a mark on the map for the team.
local trucks, spots, blips = {}, {}, {} -- [lab id] = { net, place }, where its spot is now, its mark

RegisterNetEvent('rsg-drugs:client:trucks', function(list)
    trucks = {}
    for _, t in ipairs(list) do trucks[t.id] = t end
end)

RegisterNetEvent('rsg-drugs:client:truckAt', function(id, at)
    if not at then return C.dropBlip(blips, id) end
    if blips[id] and DoesBlipExist(blips[id]) then return SetBlipCoords(blips[id], at.x, at.y, at.z) end
    blips[id] = C.blip(at, Config.Truck.blip, L('blip_truck'), false)
end)
AddEventHandler('rsg-core:client:dataChanged', function(data) -- back at the character screen
    if not data then for id in pairs(blips) do C.dropBlip(blips, id) end end
end)

local function entity(net)
    if not NetworkDoesNetworkIdExist(net) then return end
    local e = NetworkGetEntityFromNetworkId(net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end
local function drop(id)
    if spots[id] then C.removeSpot('truck' .. id) end
    spots[id] = nil
end

CreateThread(function()
    while true do
        local wait, me = 1500, GetEntityCoords(PlayerPedId())
        for id in pairs(spots) do if not trucks[id] then drop(id) end end
        for id, t in pairs(trucks) do
            local e = not C.scene and entity(t.net)
            local near = e and #(GetEntityCoords(e) - me) < 40.0
            if near then wait = 400 end
            if near and GetEntitySpeed(e) < 0.5 then
                local back = GetOffsetFromEntityInWorldCoords(e, 0.0, -5.0, 0.0)
                if not spots[id] or #(back - spots[id]) > 0.3 then
                    spots[id] = back
                    C.addSpot('truck' .. id, { pos = back, radius = 1.6, dist = Config.DoorDistance + 1.0, options = {
                        { name = 'truck' .. id, label = 'target_truck', prompt = 'prompt_truck', icon = 'fa-solid fa-truck', can = function() return C.scene == nil end, act = function() C.openPage(nil, id) end },
                    } })
                end
            else drop(id) end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then for id in pairs(blips) do C.dropBlip(blips, id) end end
end)
