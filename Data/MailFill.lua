-- MailFill.lua: what the character at the mailbox carries that friends ask for, and filling
-- Blizzard's Send Mail with one of them: the name, then the bag stacks one at a time.

local _, ns = ...

local Fill = {}
ns.MailFill = Fill

local STEP, TRIES = 0.2, 20

local function AllStacks()
    local out = {}
    for _, bag in ipairs(ns.Bags.BagContainers()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isBound and not info.isLocked then
                out[info.itemID] = out[info.itemID] or {}
                table.insert(out[info.itemID], { bag = bag, slot = slot, count = info.stackCount or 1 })
            end
        end
    end
    return out
end

function Fill.InMail(itemID)
    local count = 0
    for slot = 1, ns.Mail.SEND_SLOTS do
        local _, id, _, n = GetSendMailItem(slot)
        if id == itemID then count = count + (n or 1) end
    end
    return count
end

function Fill.Rows(me)
    local rows, carried, stacks = {}, {}, AllStacks()
    if not me then return rows end
    for _, w in pairs(ns.db.friends.wants) do
        for itemID in pairs(w.items or {}) do
            if not carried[itemID] then
                local count = Fill.InMail(itemID)
                for _, s in ipairs(stacks[itemID] or {}) do count = count + s.count end
                carried[itemID] = count
            end
        end
    end
    for itemID, carry in pairs(carried) do
        if carry > 0 then
            for _, a in ipairs(ns.Requests.WhoNeeds(itemID, me)) do
                rows[#rows + 1] = { itemID = itemID, asker = a, to = ns.Requests.MailName(a), need = a.need,
                                    carry = carry, send = a.need > 0 and math.min(a.need, carry) or carry }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.to ~= b.to then return a.to:lower() < b.to:lower() end
        return a.itemID < b.itemID
    end)
    return rows
end

function Fill.Plan(stacks, count)
    table.sort(stacks, function(a, b) return a.count > b.count end)
    local steps, left, used = {}, count, {}
    for i, s in ipairs(stacks) do
        if left > 0 and s.count <= left then
            steps[#steps + 1] = { bag = s.bag, slot = s.slot, count = s.count }
            used[i], left = true, left - s.count
        end
    end
    for i = #stacks, 1, -1 do
        local s = stacks[i]
        if left > 0 and not used[i] and s.count > left then
            steps[#steps + 1] = { bag = s.bag, slot = s.slot, count = left, split = true }
            left = 0
        end
    end
    return steps
end

local function FreeMailSlot()
    for slot = 1, ns.Mail.SEND_SLOTS do
        if not HasSendMailItem(slot) then return slot end
    end
end

-- A profession bag takes only its own kind of item: split into a plain bag.
local function EmptyBagSlot()
    for _, bag in ipairs(ns.Bags.BagContainers()) do
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if (free or 0) > 0 and (family or 0) == 0 then
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                if not C_Container.GetContainerItemInfo(bag, slot) then return bag, slot end
            end
        end
    end
end

local function Plain(name) return ((strsplit("-", name or ""))):lower() end
function Fill.SameName(a, b) return Plain(a) == Plain(b) end

local busy = false
function Fill.Busy() return busy end

function Fill.Start(row, onDone)
    if busy or not (SendMailNameEditBox and SendMailFrame and SendMailFrame:IsVisible()) then return false end
    busy = true
    if CursorHasItem() then ClearCursor() end
    local steps, index, Next = nil, 0, nil
    local function Stop(why)
        busy = false
        if CursorHasItem() then ClearCursor() end
        onDone(why)
    end
    local function Attach(bag, slot)
        local free = FreeMailSlot()
        if not free then return Stop("full") end
        C_Container.PickupContainerItem(bag, slot)
        ClickSendMailItemButton(free)
        if CursorHasItem() then return Stop("stopped") end
        C_Timer.After(STEP, Next)
    end
    -- Dropped on the mail straight from a split, the whole stack goes in: split into a bag slot first.
    local function Split(step)
        local bag, slot = EmptyBagSlot()
        if not bag then return Stop("room") end
        C_Container.SplitContainerItem(step.bag, step.slot, step.count)
        C_Container.PickupContainerItem(bag, slot)
        local tries = 0
        local function Settled()
            tries = tries + 1
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.stackCount == step.count and not info.isLocked then return Attach(bag, slot) end
            if tries >= TRIES then return Stop("stopped") end
            C_Timer.After(STEP, Settled)
        end
        C_Timer.After(STEP, Settled)
    end
    Next = function()
        if not steps then
            steps = Fill.Plan(AllStacks()[row.itemID] or {}, row.send - Fill.InMail(row.itemID))
        end
        index = index + 1
        local step = steps[index]
        if not step then return Stop(nil) end
        if not SendMailFrame:IsVisible() then return Stop("stopped") end
        if step.split then Split(step) else Attach(step.bag, step.slot) end
    end
    if Fill.SameName(SendMailNameEditBox:GetText(), row.to) then return Next() end
    for slot = 1, ns.Mail.SEND_SLOTS do
        if HasSendMailItem(slot) then ClickSendMailItemButton(slot, true) end
    end
    SendMailNameEditBox:SetText(row.to)
    -- Taken out of the mail, the items stay locked in the bags for a moment.
    C_Timer.After(STEP, Next)
end
