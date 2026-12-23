-- The labs: who owns them, who may do what, and telling the clients. Everything is loaded at the start and kept in memory, so a
-- decision never waits for the database. The other server files use the table D. What grows in a lab follows from crops.lua.
D = {
    core = exports['rsg-core'],
    ready = false,
    labs = {},     -- [id] = row, with keys = { [citizenid] = name }
    srcOf = {},    -- [citizenid] = src; cleared on logout because server IDs are reused
    inside = {},   -- [src] = { lab, at, officer }
    crops = {},    -- [kind] = what a kind can do, see crops.lua
}
local core, labs = D.core, D.labs
local busy = {}
local blocked = {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end

function D.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = D.fail

function D.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'lock' }) end
end
function D.log(on, event, src, title, level, lab, fields)
    if not on then return end
    local list = { { name = 'Lab', value = ('%d, %s'):format(lab.id, Config.Labs[lab.place].name) } }
    for _, f in ipairs(fields or {}) do list[#list + 1] = f end
    core:Log('drugs', event, { src = src, title = title, level = level, fields = list })
end
function D.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-drugs] %s^0'):format(tostring(err))) end
    return ok
end

function D.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end

function D.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end

function D.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
-- Flat distance, and roughly the same floor. The position of a player is about a metre above their feet.
function D.near(src, at, dist)
    local pos = D.posOf(src)
    return pos ~= nil and #(vector2(pos.x, pos.y) - vector2(at.x, at.y)) <= dist and math.abs(pos.z - at.z) < 4.0
end

function D.jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
function D.blocked(src) return blocked[D.jobOf(src)] == true end

function D.cuffed(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, held = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and held == true
end

-- The player's citizen id when they can do something now, or nil and an error key.
function D.who(src)
    if not D.ready then return nil, 'err_generic' end
    local cid = core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if D.cuffed(src) then return nil, 'err_cuffed' end
    return cid
end

-- 'owner', 'key' or nil.
function D.access(cid, lab)
    if not cid or not lab then return nil end
    return lab.cid == cid and 'owner' or lab.keys[cid] and 'key' or nil
end

-- The place whose door a player on foot stands at.
function D.atDoor(src, place)
    local def = Config.Labs[place]
    local _, ped = D.posOf(src)
    return def ~= nil and ped ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and D.near(src, def.door, Config.DoorDistance + 2.5)
end

function D.reputation(src, tracks)
    if type(tracks) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(tracks) do
            D.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_drugs')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_drugs') end
            end)
        end
    end)
end

-- One request at a time for each player: some of them wait for the database.
function D.on(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if ok then return res end
        print(('^1[rsg-drugs] %s failed: %s^0'):format(name, tostring(res)))
        return fail('err_generic')
    end)
end

---------------------------------------------------------------- database
function D.save(lab)
    MySQL.update([[UPDATE rsg_drugs_labs SET supplies = ?, order_qty = ?, order_at = ?, heat = ?, heat_at = ?, equipment = ?, security = ?, staff = ?, data = ? WHERE id = ?]],
        { lab.supplies, lab.order_qty, lab.order_at, lab.heat, lab.heat_at, lab.equipment, lab.security, lab.staff, json.encode(lab.data), lab.id })
end

local function load()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-drugs.sql') or ''):gmatch('[^;]+') do
            if statement:find('%S') then MySQL.query.await(statement) end
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_drugs_labs') or {}) do
        local def, crop = Config.Labs[r.place], D.crops[r.kind]
        if def and def.kind == r.kind and crop then -- a place that was taken out of the config: the row is left alone
            local ok, data = pcall(json.decode, r.data or '')
            labs[r.id] = { id = r.id, place = r.place, kind = r.kind, cid = r.citizenid, name = r.name, price = r.price, supplies = r.supplies, order_qty = r.order_qty, order_at = r.order_at,
                heat = r.heat + 0.0, heat_at = r.heat_at, equipment = r.equipment, security = r.security, staff = r.staff, data = crop.clean(ok and data or nil), keys = {} }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_drugs_keys') or {}) do
        if labs[r.lab] then labs[r.lab].keys[r.citizenid] = r.name end
    end
end

---------------------------------------------------------------- heat
-- Heat cools down by itself; it is worked out when somebody asks.
function D.heat(lab)
    local now = os.time()
    local gone = math.max(0, now - lab.heat_at) / (Config.Heat.cool * 60)
    lab.heat, lab.heat_at = math.max(0.0, lab.heat - gone), now
    return lab.heat
end

function D.addHeat(lab, points)
    if not Config.Raid.enabled then return end
    local before = D.heat(lab)
    if lab.security > 0 then points = points * Config.Upgrades.security.heat end
    lab.heat = math.min(100.0, before + points)
    if before < Config.Heat.warn and lab.heat >= Config.Heat.warn then D.tell(lab, 'heat_warning', 'warn') end
    if lab.heat >= 100 then D.tip(lab) end
end

---------------------------------------------------------------- telling people
-- Everybody who owns or works in a lab and is online.
function D.team(lab)
    local list = { D.srcOf[lab.cid] }
    for cid in pairs(lab.keys) do list[#list + 1] = D.srcOf[cid] end
    return list
end
function D.tell(lab, key, kind, ...) for _, src in ipairs(D.team(lab)) do D.notify(src, key, kind, Config.Labs[lab.place].name, ...) end end

function D.people(lab)
    local list = {}
    for src, at in pairs(D.inside) do if at.lab == lab.id then list[#list + 1] = src end end
    return list
end

-- What the room shows. Times are seconds from now, because the clock of a client can be different.
function D.scene(lab)
    return { id = lab.id, kind = lab.kind, place = lab.place, equipment = lab.equipment, security = lab.security, staff = lab.staff, supplies = lab.supplies, crop = D.crops[lab.kind].view(lab) }
end
function D.sync(lab)
    local scene = D.scene(lab)
    for _, src in ipairs(D.people(lab)) do TriggerClientEvent('rsg-drugs:client:scene', src, scene) end
end

-- Places where the player has a lab or a key, for the map.
function D.sendMine(src)
    local cid, mine = core:GetCitizenId(src), {}
    if not cid then return end
    for _, lab in pairs(labs) do
        local kind = D.access(cid, lab)
        if kind then mine[#mine + 1] = { place = lab.place, kind = kind } end
    end
    TriggerClientEvent('rsg-drugs:client:mine', src, mine)
    D.sendTrucks(src)
end

local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    D.srcOf[cid] = src
    D.sendMine(src)
    for _, lab in pairs(labs) do
        if lab.cid == cid and lab.data.raided then
            lab.data.raided = nil
            D.save(lab)
            D.notify(src, 'raided', 'error', Config.Labs[lab.place].name)
        end
    end
end

local function gone(src)
    for cid, s in pairs(D.srcOf) do if s == src then D.srcOf[cid] = nil end end
    D.dropRun(src)
    D.dropRaid(src)
    D.clear(src)
end

AddEventHandler('rsg-core:server:playerLoaded', function(src) if D.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-drugs:client:mine', src, {})
end)
AddEventHandler('playerDropped', function()
    gone(source)
    busy[source] = nil
end)
RegisterNetEvent('rsg-drugs:server:hello', function() -- the client script started
    local src = source
    if D.ready and core:GetCitizenId(src) then D.sendMine(src) end
end)

---------------------------------------------------------------- the clock: ordered supplies, workers and the crop
local function tick(lab, now)
    local changed = D.crops[lab.kind].settle(lab, now)
    if lab.order_qty > 0 and now >= lab.order_at then
        lab.supplies = math.min(Config.Kinds[lab.kind].supplies, lab.supplies + lab.order_qty)
        lab.order_qty, lab.order_at, changed = 0, 0, true
        D.tell(lab, 'order_arrived', 'success')
    end
    if not changed then return end
    D.save(lab)
    D.sync(lab)
end

local function ensureItems()
    local inv, tries = exports['rsg-inventory'], 0
    while (GetResourceState('rsg-inventory') ~= 'started' or not next(inv:Items() or {})) and tries < 100 do Wait(200) tries = tries + 1 end
    for _, W in pairs(Config.Crops) do
        if not MySQL.scalar.await('SELECT name FROM rsg_items WHERE name = ?', { W.Item }) and not inv:Items(W.Item) then
            local added, err = inv:AddItemDefinition(W.Item, W.ItemData)
            if not added then print(('^1[rsg-drugs] item %s was not added: %s^0'):format(W.Item, tostring(err))) end
        end
    end
end

MySQL.ready(function()
    if not D.guard(load) then return end
    D.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    CreateThread(function() D.guard(ensureItems) end)
    while true do
        local now = os.time()
        for _, lab in pairs(labs) do D.guard(tick, lab, now) end
        Wait(5000)
    end
end)

AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    for id, lab in pairs(labs) do
        if lab.cid == cid then D.remove(lab)
        elseif lab.keys[cid] then lab.keys[cid] = nil MySQL.update('DELETE FROM rsg_drugs_keys WHERE lab = ? AND citizenid = ?', { id, cid }) end
    end
end)
