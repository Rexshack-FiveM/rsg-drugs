-- Going in and out, and the work inside. Every lab is its own world (routing bucket), because all labs of a kind share one room.
local core, fail, inside, labs = D.core, D.fail, D.inside, D.labs
local BUCKET = 41000 -- plus the id of the lab
local jobs = {}      -- [src] = { kind, bed, lab, ms }: work somebody is doing now

function D.grace(src) if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Grace(src, 15) end end

local function restore(src, at) if GetPlayerRoutingBucket(src) == BUCKET + at.lab then SetPlayerRoutingBucket(src, 0) end end

-- The caller has checked that the player stands at the way in.
function D.enter(src, lab, officer)
    if inside[src] or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    local err = D.truckBusy(lab)
    if err then return fail(err) end
    local truck = D.truck(lab)
    if truck then FreezeEntityPosition(truck, true) end -- see server/truck.lua
    core:Save(src) -- the place to come back to after a disconnect is this side of the door
    -- Behind the truck somebody comes out where they went in; it cannot drive off meanwhile.
    local d = Config.Labs[lab.place].door
    local out = truck and D.posOf(src) or vector3(d.x, d.y, d.z + 1.0)
    inside[src] = { lab = lab.id, at = GetGameTimer(), officer = officer or false, out = { x = out.x, y = out.y, z = out.z } }
    D.grace(src)
    SetRoutingBucketPopulationEnabled(BUCKET + lab.id, false)
    SetPlayerRoutingBucket(src, BUCKET + lab.id)
    TriggerClientEvent('rsg-drugs:client:enter', src, D.scene(lab), officer or false, inside[src].out)
    return { ok = true, close = true }
end

-- Puts somebody outside.
function D.leave(src)
    local at = inside[src]
    if not at then return false end
    inside[src], jobs[src] = nil, nil
    D.grace(src)
    restore(src, at)
    TriggerClientEvent('rsg-drugs:client:leave', src, at.out)
    return true
end

-- The player is somewhere else already (hospital, prison, logout, moved by staff): only tidy up.
function D.clear(src)
    local at = inside[src]
    if not at then return end
    inside[src], jobs[src] = nil, nil
    if GetPlayerName(src) then
        restore(src, at)
        TriggerClientEvent('rsg-drugs:client:gone', src)
    end
end
AddEventHandler('rsg-core:server:respawned', D.clear)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src, at in pairs(inside) do D.grace(src) restore(src, at) end -- the client puts itself outside when its half stops
end)

CreateThread(function()
    while true do
        Wait(3000)
        local now = GetGameTimer()
        for src, at in pairs(inside) do
            local pos = D.posOf(src)
            if GetPlayerRoutingBucket(src) ~= BUCKET + at.lab then D.clear(src)
            elseif pos and now - at.at > 20000 and #(pos - Config.Interiors[labs[at.lab] and labs[at.lab].kind or 'weed'].centre) > 60.0 then D.clear(src) end
        end
    end
end)

D.on('enter', function(src, id)
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    local lab = labs[id]
    if not lab or not D.access(cid, lab) then return fail('err_key') end
    if D.blocked(src) then return fail('err_job') end
    if not D.atLab(src, lab) then return fail(D.truck(lab) and D.atDoor(src, lab.place) and 'err_truck_out' or 'err_far') end
    return D.enter(src, lab)
end)

D.on('leave', function(src)
    local at = inside[src]
    local lab = at and labs[at.lab]
    if not lab then return fail('err_generic') end
    if core:IsDead(src) ~= false then return fail('err_dead') end
    if D.cuffed(src) then return fail('err_cuffed') end
    local door = Config.Interiors[lab.kind].exit
    if not D.near(src, door, Config.Reach + 2.0) then return fail('err_far') end
    if at.officer then -- whoever is cuffed and next to the officer comes along
        local pos = D.posOf(src)
        for _, other in ipairs(D.people(lab)) do
            local p = D.posOf(other)
            if other ~= src and p and #(p - pos) < 5.0 and D.cuffed(other) then D.leave(other) end
        end
    end
    D.leave(src)
    return { ok = true }
end)

---------------------------------------------------------------- work
-- The lab somebody is in and may work in, or nil and an error.
local function worker(src)
    local cid, err = D.who(src)
    if not cid then return nil, err end
    local at = inside[src]
    local lab = at and labs[at.lab]
    if not lab or at.officer or not D.access(cid, lab) then return nil, 'err_key' end
    if D.blocked(src) then return nil, 'err_job' end
    return lab
end
D.worker = worker

local function check(src, kind, bed)
    local lab, err = worker(src)
    if not lab then return nil, nil, err end
    local crop = D.crops[lab.kind]
    local job = type(kind) == 'string' and crop.work[kind]
    if not job then return nil, nil, 'err_generic' end
    if lab.data.beds and kind ~= 'bag' and not D.int(bed, 1, #lab.data.beds) then return nil, nil, 'err_generic' end
    if crop.settle(lab, os.time()) then D.save(lab) D.sync(lab) end
    if not D.near(src, job.at(bed), Config.Reach + 2.0) then return nil, nil, 'err_far' end
    return lab, job, job.can(lab, bed)
end

D.on('workStart', function(src, kind, bed)
    local lab, job, err = check(src, kind, bed)
    if err then return fail(err) end
    for other, j in pairs(jobs) do -- nobody does the same bed twice
        if other ~= src and j.lab == lab.id and kind ~= 'bag' and j.bed == bed and GetGameTimer() - j.ms < 15000 then return fail('err_taken') end
    end
    jobs[src] = { kind = kind, bed = bed, lab = lab.id, ms = GetGameTimer() }
    return { ok = true, seconds = job.seconds }
end)

D.on('workDone', function(src)
    local j = jobs[src]
    jobs[src] = nil
    if not j then return fail('err_generic') end
    local lab, job, err = check(src, j.kind, j.bed)
    if err then return fail(err) end
    local took = GetGameTimer() - j.ms
    if lab.id ~= j.lab or took < job.seconds * 1000 - 400 or took > job.seconds * 1000 + 10000 then return fail('err_generic') end
    err = job.done(src, lab, j.bed)
    if err then return fail(err) end
    D.save(lab)
    D.sync(lab)
    return { ok = true }
end)

exports('GetLabOf', function(src) return inside[tonumber(src)] and inside[tonumber(src)].lab or nil end)
