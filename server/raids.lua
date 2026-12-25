-- The police: a tip when a lab gets too hot, forcing the door, and clearing the room. Also the staff command.
local core, fail, labs, C = D.core, D.fail, D.labs, Config.Raid
local warrants = {} -- [lab id] = { till, open, cleared }
local acting = {}   -- [src] = { what, lab, ms }
local helpers = {}
for _, job in ipairs(C.helpers) do helpers[job] = true end

local function officers()
    if GetResourceState('rsg-police') == 'started' then
        local ok, list = pcall(function() return exports['rsg-police']:GetOfficers() end)
        if ok and type(list) == 'table' then return list end
    end
    local list = {}
    for _, id in ipairs(GetPlayers()) do if D.jobOf(tonumber(id)) == C.job then list[#list + 1] = tonumber(id) end end
    return list
end

function D.officer(src)
    if D.jobOf(src) ~= C.job then return false end
    if GetResourceState('rsg-police') ~= 'started' then return true end
    local ok, on = pcall(function() return exports['rsg-police']:IsOnDuty(src) end)
    return ok and on == true
end
function D.helper(src) return helpers[D.jobOf(src)] == true end

-- Seconds the police may still raid the lab, or nil.
function D.warrantLeft(lab)
    local w = warrants[lab.id]
    local left = w and w.till - os.time() or 0
    if left > 0 then return left, w end
    warrants[lab.id] = nil
end
-- The lab behind a door the police can go into now (an acid truck that is out is not): one with an open door first. onlyOpen: only such a lab.
local function find(place, onlyOpen)
    local best, bestLeft
    for id in pairs(warrants) do
        local lab = labs[id]
        local left, w = nil, nil
        if lab then left, w = D.warrantLeft(lab) else warrants[id] = nil end
        if left and lab.place == place and not D.truck(lab) then
            if w.open then return lab, w end
            if not onlyOpen and (not best or left < bestLeft) then best, bestLeft = lab, left end
        end
    end
    return best, best and warrants[best.id] or nil
end
function D.warrantAt(place) return find(place) end
function D.openAt(place) return find(place, true) end

-- The mark on the map. A truck has its own, at the place where it was when the tip came in.
local function mark(lab, seconds, to)
    local key, p = Config.Kinds[lab.kind].truck and 'truck' .. lab.id or lab.place, D.labPos(lab)
    for _, src in ipairs(to or officers()) do TriggerClientEvent('rsg-drugs:client:tip', src, key, { x = p.x, y = p.y, z = p.z }, seconds) end
end
function D.endWarrant(lab)
    if not warrants[lab.id] then return end
    warrants[lab.id] = nil
    if Config.Kinds[lab.kind].truck or not find(lab.place) then mark(lab, nil) end
end

-- Called with 100 heat. With too few officers nothing happens, and the next work in the lab tries again.
function D.tip(lab, force)
    if D.warrantLeft(lab) then return end
    local list = officers()
    if #list < C.officers and not force then return end
    lab.heat, lab.heat_at = Config.Heat.after + 0.0, os.time()
    warrants[lab.id] = { till = os.time() + C.minutes * 60 }
    for _, src in ipairs(list) do D.notify(src, 'tip', 'warn', Config.Labs[lab.place].name, C.minutes) end
    mark(lab, C.minutes * 60, list)
    D.tell(lab, 'tipped', 'error')
    D.log(Config.LogRaids, 'tip', nil, 'Police tipped off about a drug lab', 'info', lab, { { name = 'Owner', value = lab.name } })
end

---------------------------------------------------------------- the raid
local function begin(src, what, lab, seconds)
    acting[src] = { what = what, lab = lab.id, ms = GetGameTimer() }
    return { ok = true, seconds = seconds }
end
local function finished(src, what, seconds)
    local a = acting[src]
    acting[src] = nil
    local took = a and GetGameTimer() - a.ms or 0
    if not a or a.what ~= what or took < seconds * 1000 - 400 or took > seconds * 1000 + 10000 then return end
    return labs[a.lab]
end

-- Police and medics at the door, or behind an acid truck (number of its lab). An open door is walked through; a closed one has to be forced first.
D.on('raid', function(src, place, truck)
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    local police = D.officer(src)
    if not police and not D.helper(src) then return fail('err_police') end
    local lab, w
    if truck then
        lab = D.int(truck, 1, 1 << 40) and labs[truck]
        if not lab or not D.atTruck(src, lab) then return fail('err_far') end
        local left, found = D.warrantLeft(lab)
        if not left or not (police or found.open) then return fail('err_warrant') end
        w = found
    else
        if not D.int(place, 1, #Config.Labs) or not D.atDoor(src, place) then return fail('err_far') end
        lab, w = find(place, not police)
    end
    if not lab then return fail('err_warrant') end
    if w.open then return D.enter(src, lab, true) end
    if D.truckBusy(lab) then return fail('err_truck_moving') end
    return begin(src, 'breach', lab, C.breach)
end)

D.on('raidDone', function(src)
    local lab = finished(src, 'breach', C.breach)
    if not lab or not D.who(src) or not D.officer(src) then return fail('err_generic') end
    if not D.atLab(src, lab) then return fail('err_far') end
    if D.truckBusy(lab) then return fail('err_truck_moving') end
    local left, w = D.warrantLeft(lab)
    if not left then return fail('err_warrant') end
    if not w.open then
        w.open, w.till = true, math.max(w.till, os.time() + 15 * 60) -- enough time to clear the room
        D.tell(lab, 'raid_started', 'error')
        TriggerEvent('rsg-drugs:server:raided', src, lab.cid) -- for rsg-gangs
        D.log(Config.LogRaids, 'raid', src, 'Drug lab raided', 'warn', lab, { { name = 'Owner', value = lab.name } })
    end
    return D.enter(src, lab, true)
end)

local function raider(src)
    local at = D.inside[src]
    local lab = at and at.officer and labs[at.lab]
    if not lab or not D.who(src) or not D.officer(src) then return nil, 'err_police' end
    local left, w = D.warrantLeft(lab)
    if not left or w.cleared then return nil, 'err_cleared' end
    if not D.near(src, Config.Interiors[lab.kind].desk, Config.Reach + 2.0) then return nil, 'err_far' end
    return lab, w
end

D.on('seize', function(src)
    local lab, err = raider(src)
    if not lab then return fail(err) end
    return begin(src, 'seize', lab, C.seize)
end)

D.on('seizeDone', function(src)
    local lab = finished(src, 'seize', C.seize)
    local now, w = raider(src)
    if not lab or now ~= lab then return fail(now and 'err_generic' or w) end
    w.cleared, w.till = true, os.time() + 5 * 60 -- time to walk out, and for a medic to come in
    local beds, goods = D.crops[lab.kind].empty(lab)
    local supplies = lab.supplies
    lab.supplies, lab.order_qty, lab.order_at, lab.heat, lab.heat_at = 0, 0, 0, 0.0, os.time()
    if D.srcOf[lab.cid] then D.notify(D.srcOf[lab.cid], 'raided', 'error', Config.Labs[lab.place].name)
    else lab.data.raided = true end -- they are told when they log in
    D.save(lab)
    D.sync(lab)
    local sum = math.floor(Economy.Price('fare', C.pay + C.perBed * beds))
    if sum > 0 and not core:AddMoney(src, C.payTo, sum, 'job:police') then sum = 0 end
    for _, other in ipairs(D.people(lab)) do if D.inside[other].officer then D.notify(other, 'cleared', 'success', beds, goods) end end
    if sum > 0 then D.notify(src, 'raid_paid', 'success', sum) end
    D.log(Config.LogRaids, 'cleared', src, 'Drug lab cleared by the police', 'warn', lab, { { name = 'Owner', value = lab.name }, { name = 'Beds', value = tostring(beds) },
        { name = 'Goods', value = tostring(goods) }, { name = 'Supplies', value = tostring(supplies) }, { name = 'Paid', value = '$' .. sum } })
    return { ok = true }
end)

function D.dropRaid(src) acting[src] = nil end

---------------------------------------------------------------- staff: /druglab [number of a place | grow | supplies | heat | check]
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return D.notify(src, 'err_access', 'error') end
        local what, place = args[1], D.int(tonumber(args[1]), 1, #Config.Labs)
        if place then
            TriggerClientEvent('rsg-drugs:client:waypoint', src, place)
            return D.notify(src, 'waypoint', 'success', Config.Labs[place].name)
        end
        local at, cid, lab = D.inside[src], core:GetCitizenId(src), nil
        if at then lab = labs[at.lab]
        else -- the nearest one they own
            local pos, gap = D.posOf(src), nil
            for _, l in pairs(labs) do
                local d = l.cid == cid and pos and #(pos - D.labPos(l))
                if d and (not gap or d < gap) then lab, gap = l, d end
            end
        end
        if what == 'check' then return TriggerClientEvent('rsg-drugs:client:check', src) end
        if what ~= 'grow' and what ~= 'supplies' and what ~= 'heat' then return D.notify(src, 'usage', 'info', Config.TestCommand, #Config.Labs) end
        if not lab then return D.notify(src, 'err_no_lab', 'error') end
        if what == 'grow' then D.crops[lab.kind].skip(lab) D.crops[lab.kind].settle(lab, os.time())
        elseif what == 'supplies' then lab.supplies = Config.Kinds[lab.kind].supplies
        else D.tip(lab, true) end
        D.save(lab)
        D.sync(lab)
        D.notify(src, 'test_done', 'success', what)
        D.log(Config.LogAdmin, 'admin', src, 'Drug lab test command', 'admin', lab, { { name = 'What', value = what } })
    end, false)
end
