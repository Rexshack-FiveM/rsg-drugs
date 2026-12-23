-- Fetching supplies: a van stands somewhere, one of the team drives it to the door of the lab. The server makes the van, checks where
-- it is and what shape it is in, and adds the supplies. One run at a time for each lab and each player.
local core, fail, labs, R = D.core, D.fail, D.labs, Config.Run
local runs, last, nextId = {}, {}, 0 -- [lab id] = run, [lab id] = time of the last run

local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
local function send(r) TriggerClientEvent('rsg-drugs:client:run', r.src, { id = r.id, place = r.place, pickup = r.pickup, stage = r.stage, net = r.net }) end
local function runOf(src) for id, r in pairs(runs) do if r.src == src then return r, labs[id] end end end

function D.runInfo(lab)
    local r = runs[lab.id]
    if r then return { name = r.name } end
    local wait = (last[lab.id] or 0) + R.Cooldown - os.time()
    return wait > 0 and { wait = math.ceil(wait / 60) } or nil
end

-- now: the player is gone, so nobody has to get out of the van first.
function D.endRun(lab, reason, now)
    local r = runs[lab.id]
    if not r then return end
    runs[lab.id], last[lab.id] = nil, os.time()
    if now then return remove(r.van) end
    TriggerClientEvent('rsg-drugs:client:run', r.src, nil)
    if reason then D.notify(r.src, reason, 'warn') end
    if r.van then SetTimeout(6000, function() remove(r.van) end) end
end
-- lab: only a run for this one, because somebody lost the key.
function D.dropRun(src, lab)
    local r, l = runOf(src)
    if r and (not lab or l == lab) then D.endRun(l, lab and 'run_cancelled' or nil, not lab) end
end

D.on('run', function(src, id)
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    local lab = labs[id]
    if not D.access(cid, lab) then return fail('err_key') end
    if D.blocked(src) then return fail('err_job') end
    local at = D.inside[src]
    if not (at and at.lab == lab.id or D.atDoor(src, lab.place)) then return fail('err_far') end
    if runs[id] or runOf(src) then return fail('err_run_busy') end
    if lab.supplies >= Config.Kinds[lab.kind].supplies then return fail('err_full') end
    if last[id] and os.time() - last[id] < R.Cooldown then return fail('err_run_wait') end
    local door, options, best, gap = Config.Labs[lab.place].door, {}, 1, 1e9
    for i, p in ipairs(Config.Pickups) do
        local d = flat(p, door)
        if d >= R.Distance[1] and d <= R.Distance[2] then options[#options + 1] = i end
        if d >= R.Distance[1] and d < gap then best, gap = i, d end
    end
    nextId = nextId + 1
    runs[id] = { src = src, name = D.nameOf(src), id = nextId, place = lab.place, pickup = options[1] and options[math.random(#options)] or best, stage = 'go', at = os.time() }
    send(runs[id])
    return { ok = true, msg = 'run_started' }
end)

D.on('runCancel', function(src)
    local _, lab = runOf(src)
    if not lab then return fail('err_no_run') end
    D.endRun(lab, 'run_cancelled')
    return { ok = true }
end)

-- Parked traffic is moved off the spot. False when a player's or a script's vehicle stands there.
local function clearSpot(at)
    local parked = {}
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - vector3(at.x, at.y, at.z)) < 5.0 then
            local kind = GetEntityPopulationType(v) -- 2 to 5: made by the game itself
            if kind < 2 or kind > 5 or GetPedInVehicleSeat(v, -1) ~= 0 then return false end
            parked[#parked + 1] = v
        end
    end
    for _, v in ipairs(parked) do DeleteEntity(v) end
    return true
end

local function makeVan(id, r)
    local at = Config.Pickups[r.pickup]
    if not clearSpot(at) then r.making = nil return end -- tried again a second later
    local van = CreateVehicleServerSetter(joaat(R.Van), 'automobile', at.x, at.y, at.z + 0.8, at.w)
    local tries = 0
    while (not van or van == 0 or not DoesEntityExist(van)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not van or van == 0 or not DoesEntityExist(van) then r.making = nil return end
    if runs[id] ~= r then return remove(van) end -- ended meanwhile
    SetVehicleNumberPlateText(van, ('%s%04d'):format(R.Plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(van, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(van, R.Fuel) else Entity(van).state:set('fuel', R.Fuel, true) end
    r.van, r.net = van, NetworkGetNetworkIdFromEntity(van)
    send(r)
end

-- Part of the load that is still whole.
local function share(damage)
    if damage <= R.CarefulDamage then return 1.0 end
    local lost = (damage - R.CarefulDamage) / math.max(1, R.FullDamage - R.CarefulDamage)
    return math.max(R.MinShare, 1.0 - lost * (1.0 - R.MinShare))
end

D.on('deliver', function(src, id)
    local r, lab = runOf(src)
    if not r or not lab or r.id ~= id or r.stage ~= 'drive' or not r.van or not DoesEntityExist(r.van) then return fail('err_generic') end
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    if not D.access(cid, lab) or GetPedInVehicleSeat(r.van, -1) ~= GetPlayerPed(src) then return fail('err_generic') end
    local door = Config.Labs[lab.place].door
    if #(GetEntityCoords(r.van) - door) > R.DropRadius + 5.0 then return fail('err_far') end
    local dist, took = flat(r.from, door), os.time() - r.drivenAt
    if took + 1 < dist / R.MaxSpeed then
        if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'drugs_run', ('supply run %dm in %ds'):format(math.floor(dist), took), 4) end
        return fail('err_generic')
    end
    local whole = share(math.max(0, 1000.0 - GetVehicleBodyHealth(r.van)))
    local n = math.min(math.max(1, math.floor(R.Units * whole + 0.5)), math.max(0, Config.Kinds[lab.kind].supplies - lab.supplies))
    D.endRun(lab) -- before anything is added, so a load counts once
    lab.supplies = lab.supplies + n
    D.save(lab)
    D.sync(lab)
    D.notify(src, whole < 1 and 'run_done_damaged' or 'run_done', 'success', n)
    D.log(Config.LogSupplies, 'run', src, 'Lab supplies fetched', 'success', lab, { { name = 'Supplies', value = tostring(n) } })
    return { ok = true }
end)

local function tick(id, r, now)
    local lab = labs[id]
    if core:IsDead(r.src) ~= false then return D.endRun(lab, 'run_lost') end
    if now - r.at > R.Timeout then return D.endRun(lab, 'run_late') end
    local pos, ped = D.posOf(r.src)
    if not ped then return end
    if not r.van then
        if not r.making and GetPlayerRoutingBucket(r.src) == 0 and flat(pos, Config.Pickups[r.pickup]) < R.SpawnDistance then
            r.making = true
            CreateThread(function() if not D.guard(makeVan, id, r) then r.making = nil end end)
        end
        return
    end
    if not DoesEntityExist(r.van) then return D.endRun(lab, 'run_lost') end
    if r.stage == 'go' then
        if GetPedInVehicleSeat(r.van, -1) == ped then
            r.stage, r.drivenAt, r.from = 'drive', now, GetEntityCoords(r.van)
            send(r)
        end
    elseif now - r.drivenAt > 5 and GetVehicleEngineHealth(r.van) <= 0 then -- only trusted once somebody's game reported it
        D.endRun(lab, 'run_lost')
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for id in pairs(runs) do list[#list + 1] = id end
        for _, id in ipairs(list) do if runs[id] then D.guard(tick, id, runs[id], now) end end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, r in pairs(runs) do remove(r.van) end
end)
