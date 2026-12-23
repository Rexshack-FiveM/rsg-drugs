-- The weed farm. lab.data = { beds = { { stage, at } }, drying = { { n, at } }, dry = n }.
-- stage 0: empty. 1 and 2: growing, and after a while waiting for care. 3: growing, and after a while ready to cut.
-- Nothing has to run for it: what a bed needs follows from the time. Only the workers (staff) move beds on by themselves.
local W, U = Config.Weed, Config.Upgrades
local ROOM = Config.Interiors.weed
local core, fail = D.core, D.fail
local cut = {} -- [citizenid] = beds cut since the last reputation
local weed = {}
D.crops.weed = weed

local function stageTime(lab) return math.floor(W.StageMinutes * 60 * (lab.equipment > 0 and U.equipment.time or 1)) end
local function dryTime(lab) return math.floor(W.DryMinutes * 60 * (lab.equipment > 0 and U.equipment.time or 1)) end
local function due(lab, bed, now) return bed.stage > 0 and now >= bed.at + stageTime(lab) end

-- Whatever comes out of the database, or nothing for a new lab.
function weed.clean(data)
    local from = type(data) == 'table' and data or {}
    local out = { beds = {}, drying = {}, dry = D.int(from.dry, 0, 100000) or 0, raided = from.raided == true or nil }
    for i in ipairs(ROOM.beds) do
        local b = type(from.beds) == 'table' and from.beds[i] or {}
        out.beds[i] = { stage = D.int(b.stage, 0, 3) or 0, at = D.int(b.at, 0, 1 << 40) or 0 }
    end
    for _, d in ipairs(type(from.drying) == 'table' and from.drying or {}) do
        local n, at = D.int(d.n, 1, 100000), D.int(d.at, 0, 1 << 40)
        if n and at then out.drying[#out.drying + 1] = { n = n, at = at } end
    end
    return out
end

function weed.settle(lab, now)
    local changed, data = false, lab.data
    for i = #data.drying, 1, -1 do
        if now >= data.drying[i].at then
            data.dry = data.dry + data.drying[i].n
            table.remove(data.drying, i)
            changed = true
        end
    end
    if lab.staff > 0 then
        local step = stageTime(lab) + U.staff.minutes * 60
        for _, bed in ipairs(data.beds) do
            while bed.stage > 0 and bed.stage < 3 and now >= bed.at + step do
                bed.stage, bed.at, changed = bed.stage + 1, bed.at + step, true
            end
        end
    end
    return changed
end

function weed.view(lab)
    local now, out = os.time(), { beds = {}, drying = 0, dry = lab.data.dry }
    for i, bed in ipairs(lab.data.beds) do out.beds[i] = { stage = bed.stage, left = bed.stage > 0 and math.max(0, bed.at + stageTime(lab) - now) or 0 } end
    for _, d in ipairs(lab.data.drying) do
        out.drying = out.drying + d.n
        local left = math.max(0, d.at - now)
        out.dryLeft = math.min(out.dryLeft or left, left)
    end
    return out
end

function weed.empty(lab)
    local beds, bags = 0, lab.data.dry
    for _, bed in ipairs(lab.data.beds) do if bed.stage > 0 then beds = beds + 1 end end
    for _, d in ipairs(lab.data.drying) do bags = bags + d.n end
    lab.data = weed.clean(nil)
    return beds, bags
end

function weed.skip(lab) -- staff command: everything that takes time is done
    for _, bed in ipairs(lab.data.beds) do if bed.stage > 0 then bed.at = 0 end end
    for _, d in ipairs(lab.data.drying) do d.at = 0 end
end

---------------------------------------------------------------- the work. can: what is wrong, or nil. done: the result.
local function bedAt(i) return ROOM.beds[i] end
weed.work = {
    plant = { seconds = W.Seconds.plant, at = bedAt,
        can = function(lab, i)
            if lab.data.beds[i].stage ~= 0 then return 'err_changed' end
            if lab.supplies < 1 then return 'err_supplies' end
        end,
        done = function(_, lab, i)
            lab.supplies = lab.supplies - 1
            lab.data.beds[i] = { stage = 1, at = os.time() }
        end },
    tend = { seconds = W.Seconds.tend, at = bedAt,
        can = function(lab, i)
            local bed = lab.data.beds[i]
            if bed.stage < 1 or bed.stage > 2 or not due(lab, bed, os.time()) then return 'err_changed' end
        end,
        done = function(_, lab, i) lab.data.beds[i] = { stage = lab.data.beds[i].stage + 1, at = os.time() } end },
    harvest = { seconds = W.Seconds.harvest, at = bedAt,
        can = function(lab, i)
            local bed = lab.data.beds[i]
            if bed.stage ~= 3 or not due(lab, bed, os.time()) then return 'err_changed' end
        end,
        done = function(src, lab, i)
            local n, cid, rep = W.Yield + (lab.equipment > 0 and U.equipment.yield or 0), core:GetCitizenId(src), Config.Reputation
            lab.data.beds[i] = { stage = 0, at = 0 }
            lab.data.drying[#lab.data.drying + 1] = { n = n, at = os.time() + dryTime(lab) }
            D.addHeat(lab, Config.Heat.harvest)
            if rep then
                cut[cid] = (cut[cid] or 0) + 1
                if cut[cid] >= rep.beds then cut[cid] = nil D.reputation(src, rep.tracks) end
            end
        end },
    bag = { seconds = W.Seconds.bag, at = function() return ROOM.table end,
        can = function(lab) if lab.data.dry < 1 then return 'err_dry' end end,
        done = function(src, lab)
            local n = math.min(W.BagsAtOnce, lab.data.dry)
            if not exports['rsg-inventory']:AddItem(src, W.Item, n) then return 'err_carry' end
            lab.data.dry = lab.data.dry - n
            D.addHeat(lab, Config.Heat.bag)
            D.notify(src, 'bagged', 'success', n)
            D.log(Config.LogBags, 'bagged', src, 'Weed bagged', 'info', lab, { { name = 'Bags', value = tostring(n) } })
        end },
}
