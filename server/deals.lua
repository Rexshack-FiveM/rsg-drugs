-- The page at the door and at the laptop: buying and selling a lab, upgrades, ordered supplies and keys.
local core, fail, labs = D.core, D.fail, D.labs
local UPGRADES = { 'equipment', 'security', 'staff' }
local buying = {} -- [citizenid .. kind]

local function kindOf(lab) return Config.Kinds[lab.kind] end
local function buyPrice(kind) return math.floor(Economy.Price('shop', Config.Kinds[kind].price)) end
local function upgradePrice(lab, name) return math.floor(Economy.Price('service', kindOf(lab).upgrades[name])) end
local function orderPrice(lab, n) return math.max(1, math.floor(Economy.Price('shop', kindOf(lab).unit * n))) end
local function sellPrice(lab) return math.floor(lab.price * Config.SellBack) end
local function room(lab) return math.max(0, kindOf(lab).supplies - lab.supplies - lab.order_qty) end

local function owned(cid, kind)
    for _, lab in pairs(labs) do if lab.cid == cid and lab.kind == kind then return lab end end
end

-- What the page shows of a lab the player owns or has a key of.
local function card(lab, role)
    local out = { id = lab.id, name = Config.Labs[lab.place].name, owner = lab.name, role = role, kind = lab.kind, supplies = lab.supplies, room = kindOf(lab).supplies,
        heat = math.floor(D.heat(lab) + 0.5), crop = D.crops[lab.kind].view(lab), raid = D.warrantLeft(lab) ~= nil }
    if lab.order_qty > 0 then out.order = { n = lab.order_qty, minutes = math.max(1, math.ceil((lab.order_at - os.time()) / 60)) } end
    out.run, out.truck = D.runInfo(lab), D.truckInfo(lab)
    out.upgrades = {}
    for i, name in ipairs(UPGRADES) do out.upgrades[i] = { name = name, have = lab[name] > 0, price = upgradePrice(lab, name) } end
    local n = room(lab)
    if n > 0 then out.buy = { n = n, price = orderPrice(lab, n), minutes = Config.Order.Minutes } end
    if role == 'owner' then
        out.sell, out.keys = sellPrice(lab), {}
        for cid, name in pairs(lab.keys) do out.keys[#out.keys + 1] = { cid = cid, name = name } end
        table.sort(out.keys, function(a, b) return a.name < b.name end)
    end
    return out
end

-- Where the player is asking from: a lab they are in, or the door of a place.
local function whereIs(src, place)
    local at = D.inside[src]
    local lab = at and labs[at.lab]
    if lab then return lab.place, lab end
    if D.int(place, 1, #Config.Labs) and D.atDoor(src, place) then return place end
end

-- truck: number of the lab whose truck the player stands behind, or nil.
local function page(src, place, truck)
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    local behind = not D.inside[src] and D.int(truck, 1, 1 << 40) and labs[truck]
    if behind then
        if not D.atTruck(src, behind) then return fail('err_far') end
        local left, w = D.warrantLeft(behind)
        local role = D.access(cid, behind)
        return { ok = true, place = behind.place, truck = truck, name = Config.Labs[behind.place].name, labs = { role and card(behind, role) or nil }, maxKeys = Config.MaxKeys,
            sellBack = math.floor(Config.SellBack * 100 + 0.5), raid = left ~= nil and (D.officer(src) or D.helper(src) and w.open == true) }
    end
    local where, lab = whereIs(src, place)
    if not where then return fail('err_far') end
    local out = { ok = true, place = where, name = Config.Labs[where].name, inside = lab ~= nil, labs = {}, maxKeys = Config.MaxKeys, sellBack = math.floor(Config.SellBack * 100 + 0.5) }
    if lab then
        if not D.access(cid, lab) then return fail('err_key') end
        if not D.near(src, Config.Interiors[lab.kind].desk, Config.Reach + 2.5) then return fail('err_far') end
        out.labs[1] = card(lab, D.access(cid, lab))
        return out
    end
    for _, l in pairs(labs) do
        local role = l.place == where and D.access(cid, l)
        if role then out.labs[#out.labs + 1] = card(l, role) end
    end
    table.sort(out.labs, function(a, b) if a.role ~= b.role then return a.role == 'owner' end return a.id < b.id end)
    local kind = Config.Labs[where].kind
    if D.officer(src) then out.raid = D.warrantAt(where) ~= nil
    elseif D.helper(src) then out.raid = D.openAt(where) ~= nil
    elseif not owned(cid, kind) and not D.blocked(src) then
        out.sale = { kind = kind, price = buyPrice(kind), supplies = Config.Kinds[kind].supplies, unit = orderPrice({ kind = kind }, 1) }
    end
    return out
end
D.on('page', page)

-- The lab a request is about: at its laptop, its door or its truck. need: 'owner' or nil (a key is enough).
local function mine(src, id, need)
    local cid, err = D.who(src)
    if not cid then return nil, err end
    local lab = labs[id]
    local role = D.access(cid, lab)
    if not role or (need == 'owner' and role ~= 'owner') then return nil, 'err_key' end
    if D.blocked(src) then return nil, 'err_job' end
    if D.inside[src] or not D.atTruck(src, lab) then
        local where, at = whereIs(src, lab.place)
        if where ~= lab.place or (at and at ~= lab) then return nil, 'err_far' end
    end
    return lab, nil, cid
end
D.mine = mine

local function pay(src, amount, reason, tax)
    if (core:GetMoney(src, 'bank') or 0) < amount or not core:RemoveMoney(src, 'bank', amount, reason) then return false end
    Economy.Collect(amount, tax)
    return true
end

D.on('buy', function(src, place, shown)
    local cid, err = D.who(src)
    if not cid then return fail(err) end
    if D.blocked(src) then return fail('err_job') end
    if not D.int(place, 1, #Config.Labs) or not D.atDoor(src, place) then return fail('err_far') end
    local kind = Config.Labs[place].kind
    local key, price = cid .. kind, buyPrice(kind)
    if owned(cid, kind) or buying[key] then return fail('err_owned') end
    if price ~= shown then return fail('err_price') end
    if (core:GetMoney(src, 'bank') or 0) < price or not core:RemoveMoney(src, 'bank', price, 'shop:druglab') then return fail('err_bank') end
    buying[key] = true
    local name, data = D.nameOf(src), D.crops[kind].clean(nil)
    -- The unique key in the table makes sure nobody gets two of a kind.
    local ok, id = pcall(MySQL.insert.await, 'INSERT INTO rsg_drugs_labs (place, kind, citizenid, name, price, data) VALUES (?, ?, ?, ?, ?, ?)', { place, kind, cid, name, price, json.encode(data) })
    buying[key] = nil
    if not ok or not id or id == 0 then
        if core:GetCitizenId(src) == cid then core:AddMoney(src, 'bank', price, 'refund:druglab') end
        return fail('err_generic')
    end
    labs[id] = { id = id, place = place, kind = kind, cid = cid, name = name, price = price, supplies = 0, order_qty = 0, order_at = 0, heat = 0.0, heat_at = os.time(),
        equipment = 0, security = 0, staff = 0, data = data, keys = {} }
    Economy.Collect(price, 'sales tax: lab')
    if core:GetCitizenId(src) == cid then D.sendMine(src) end
    D.log(Config.LogOwner, 'bought', src, 'Drug lab bought', 'warn', labs[id], { { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'bought' }
end)

-- Takes a lab away with everything in it.
function D.remove(lab)
    D.endRun(lab)
    D.endWarrant(lab)
    for _, src in ipairs(D.people(lab)) do D.leave(src) end
    D.dropTruck(lab)
    labs[lab.id] = nil
    MySQL.update('DELETE FROM rsg_drugs_keys WHERE lab = ?', { lab.id })
    MySQL.update('DELETE FROM rsg_drugs_labs WHERE id = ?', { lab.id })
    for _, src in ipairs(D.team(lab)) do D.sendMine(src) end
end

D.on('sell', function(src, id, shown)
    local lab, err = mine(src, id, 'owner')
    if not lab then return fail(err) end
    if D.warrantLeft(lab) then return fail('err_raid') end
    local back = sellPrice(lab)
    if back ~= shown then return fail('err_price') end
    -- First out of the database: only then nobody can be paid twice.
    if MySQL.update.await('DELETE FROM rsg_drugs_labs WHERE id = ? AND citizenid = ?', { lab.id, lab.cid }) ~= 1 then return fail('err_generic') end
    local cid = lab.cid
    D.remove(lab)
    if back > 0 and core:GetCitizenId(src) == cid then core:AddMoney(src, 'bank', back, 'refund:druglab') end
    D.log(Config.LogOwner, 'sold', src, 'Drug lab sold', 'warn', lab, { { name = 'Returned', value = '$' .. back } })
    return { ok = true, msg = 'sold', args = { back }, close = true }
end)

D.on('upgrade', function(src, id, name, shown)
    local lab, err = mine(src, id, 'owner')
    if not lab then return fail(err) end
    if type(name) ~= 'string' or not kindOf(lab).upgrades[name] then return fail('err_generic') end
    if lab[name] > 0 then return fail('err_changed') end
    local price = upgradePrice(lab, name)
    if price ~= shown then return fail('err_price') end
    if not pay(src, price, 'service:druglab_upgrade', 'sales tax: lab upgrade') then return fail('err_bank') end
    D.heat(lab)
    lab[name] = 1
    D.save(lab)
    D.sync(lab)
    D.log(Config.LogOwner, 'upgrade', src, 'Drug lab upgraded', 'info', lab, { { name = 'Upgrade', value = name }, { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'upgraded' }
end)

-- Fills the lab up. Somebody with a key can pay for it too.
D.on('order', function(src, id, n, shown)
    local lab, err = mine(src, id)
    if not lab then return fail(err) end
    if lab.order_qty > 0 then return fail('err_ordered') end
    n = D.int(n, 1, room(lab))
    if not n then return fail('err_full') end
    local price = orderPrice(lab, n)
    if price ~= shown then return fail('err_price') end
    if not pay(src, price, 'shop:druglab_supplies', 'sales tax: lab supplies') then return fail('err_bank') end
    lab.order_qty, lab.order_at = n, os.time() + Config.Order.Minutes * 60
    D.save(lab)
    D.log(Config.LogSupplies, 'order', src, 'Lab supplies ordered', 'info', lab, { { name = 'Supplies', value = tostring(n) }, { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'ordered', args = { n, Config.Order.Minutes } }
end)

---------------------------------------------------------------- keys
D.on('nearby', function(src)
    local pos, list = D.posOf(src), {}
    if not pos or not D.who(src) then return fail('err_generic') end
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local at = id ~= src and GetPlayerRoutingBucket(id) == GetPlayerRoutingBucket(src) and D.posOf(id)
        if at and #(at - pos) < 6.0 and core:GetCitizenId(id) then list[#list + 1] = { id = id, name = D.nameOf(id) } end
    end
    return { ok = true, people = list }
end)

D.on('giveKey', function(src, id, target)
    local lab, err = mine(src, id, 'owner')
    if not lab then return fail(err) end
    target = D.int(target, 1, 65535)
    local cid, pos, at = target and core:GetCitizenId(target), D.posOf(src), target and D.posOf(target)
    if not cid or cid == lab.cid or not at or GetPlayerRoutingBucket(target) ~= GetPlayerRoutingBucket(src) or #(at - pos) > 8.0 then return fail('err_nobody') end
    local n = 0
    for _ in pairs(lab.keys) do n = n + 1 end
    if not lab.keys[cid] and n >= Config.MaxKeys then return fail('err_keys') end
    lab.keys[cid] = D.nameOf(target)
    MySQL.update('INSERT INTO rsg_drugs_keys (lab, citizenid, name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)', { lab.id, cid, lab.keys[cid] })
    D.notify(target, 'got_key', 'success', Config.Labs[lab.place].name)
    D.sendMine(target)
    return { ok = true, msg = 'key_given' }
end)

D.on('takeKey', function(src, id, cid)
    local lab, err = mine(src, id, 'owner')
    if not lab then return fail(err) end
    if type(cid) ~= 'string' or not lab.keys[cid] then return fail('err_nobody') end
    lab.keys[cid] = nil
    MySQL.update('DELETE FROM rsg_drugs_keys WHERE lab = ? AND citizenid = ?', { lab.id, cid })
    local target = D.srcOf[cid]
    if target then
        D.dropRun(target, lab)
        if D.inside[target] and D.inside[target].lab == lab.id then D.leave(target) end
        D.notify(target, 'lost_key', 'warn', Config.Labs[lab.place].name)
        D.sendMine(target)
    end
    return { ok = true, msg = 'key_taken' }
end)
