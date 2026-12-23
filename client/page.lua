-- The page at the door and at the laptop, and the small panel for work and supply runs. The page only asks; the server decides.
local isOpen, opening, place, truck = false, false, nil, nil
local GENERIC = { ok = false, err = 'err_generic' }

function C.closePage()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- at: number of the place at whose door the player stands, or nil for the laptop. behind: the lab whose acid truck they stand behind.
function C.openPage(at, behind)
    if isOpen or opening or C.moving or C.busy or IsPauseMenuActive() or IsNuiFocused() or C.dead() then return end
    opening = true
    local data = C.request('page', at or false, behind or false)
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen, place, truck = true, at, behind
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = data })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if C.dead() then C.closePage() end
            Wait(0)
        end
    end)
end

-- id: 'work' or 'run'. data: { title, text, percent } or nil. seconds: the bar fills by itself.
function C.hud(id, data) SendNUIMessage({ action = 'hud', id = id, data = data }) end

RegisterNUICallback('close', function(_, cb) C.closePage() cb({ ok = true }) end)
RegisterNUICallback('page', function(_, cb) cb(isOpen and Callback.await('page', place or false, truck or false) or GENERIC) end)

local ASKS = { enter = { 'id' }, sell = { 'id', 'price' }, upgrade = { 'id', 'name', 'price' }, order = { 'id', 'n', 'price' }, run = { 'id' }, nearby = {},
    truckOut = { 'id' }, truckIn = { 'id' },
    giveKey = { 'id', 'target' }, takeKey = { 'id', 'cid' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, data[fields[1]], data[fields[2]], data[fields[3]]) or GENERIC
        cb(res)
        if res.ok and res.close then
            C.closePage()
            if res.msg then C.notify(res.msg, 'success', table.unpack(res.args or {})) end
        end
    end)
end
RegisterNUICallback('buy', function(data, cb)
    if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
    cb(Callback.await('buy', place, data.price) or GENERIC)
end)
RegisterNUICallback('raid', function(_, cb)
    cb({ ok = true })
    if not isOpen or not (place or truck) then return end
    local at, behind = place, truck
    C.closePage()
    CreateThread(function() C.breach(at, behind) end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
