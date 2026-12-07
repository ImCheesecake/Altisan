-- Friends.lua: who you share material requests with. Asked from one player to another, both
-- online, answered with Yes or No; a No can't be asked again for a day. Stopping works for
-- every character on their account, since they share one saved file.

local _, ns = ...

local F = {}
ns.Friends = F

local L = ns.FriendsLink

F.NO_ANSWER = 120
F.REFUSED_FOR = 24 * 60 * 60
F.GROUPS = { "Battle.net", "Friends", "Group" }

local asked, waiting, showing = {}, {}, {}
local Store = L.Store

function F.Shares(id) return Store().shared[id] == true end

function F.Name(id)
    local k = Store().known[id] or {}
    return k.char or k.tag or "?"
end

function F.Say(text)
    local c = ChatTypeInfo and ChatTypeInfo.SYSTEM or { r = 1, g = 1, b = 0 }
    DEFAULT_CHAT_FRAME:AddMessage(ns.TITLE .. ": " .. text, c.r, c.g, c.b)
end

local whenFree = {}
local function Free() return not InCombatLockdown() and not UnitIsDeadOrGhost("player") end
function F.WhenFree(fn)
    if Free() then return fn() end
    whenFree[#whenFree + 1] = fn
end
local function Flush()
    if not Free() then return end
    local list = whenFree
    whenFree = {}
    for _, fn in ipairs(list) do fn() end
end
for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do ns.OnEvent(event, Flush) end

local changed = {}
function F.OnChange(fn) changed[#changed + 1] = fn end
local function SharingChanged(id)
    for _, fn in ipairs(changed) do fn(id) end
    ns.RefreshWindow()
end

function F.GroupOf(id)
    local r = L.Online(id)
    if not r then return nil end
    if r.bn then return "Battle.net" end
    local k = L.Known(id)
    if k.char and C_FriendList.GetFriendInfo(k.char) then return "Friends" end
    if k.char and (UnitInParty(k.char) or UnitInRaid(k.char)) then return "Group" end
end

function F.Choices()
    local out = {}
    for _, group in ipairs(F.GROUPS) do out[group] = {} end
    for _, p in ipairs(L.OnlinePlayers()) do
        local group = F.GroupOf(p.id)
        if group then
            local k = L.Known(p.id)
            table.insert(out[group], { id = p.id, char = k.char, class = k.class, tag = p.route.bn and k.tag, shares = F.Shares(p.id) })
        end
    end
    for _, list in pairs(out) do table.sort(list, function(a, b) return F.Name(a.id) < F.Name(b.id) end) end
    return out
end

function F.PlayerOnline(gameAccountID, name)
    for _, p in ipairs(L.OnlinePlayers()) do
        if (gameAccountID and p.route.bn == gameAccountID) or (name and p.route.name == name) or (name and L.Known(p.id).char == name) then
            if F.GroupOf(p.id) then return p.id end
        end
    end
end

function F.Ask(id)
    if waiting[id] or F.Shares(id) then return end
    if not L.SendTo(id, "A^" .. L.Me()) then return end
    asked[id], waiting[id] = true, true
    F.Say(("Asked %s to share material requests."):format(F.Name(id)))
    C_Timer.After(F.NO_ANSWER, function()
        if not waiting[id] then return end
        waiting[id] = nil
        F.Say(("%s didn't answer. Ask again later."):format(F.Name(id)))
    end)
end

function F.Share(id)
    Store().shared[id], Store().refused[id] = true, nil
    SharingChanged(id)
end

function F.Unshare(id)
    local s = Store()
    s.shared[id], s.wants[id] = nil, nil
    SharingChanged(id)
end

function F.StopSharing(id)
    L.SendTo(id, "S^" .. L.Me())
    F.Unshare(id)
end

L.On("A", function(id)
    if not F.GroupOf(id) then return end
    local s = Store()
    if F.Shares(id) then return L.SendTo(id, "Y^" .. L.Me()) end
    if s.refused[id] and time() - s.refused[id] < F.REFUSED_FOR then return L.SendTo(id, "N^" .. L.Me()) end
    if not F.onAsked or (showing[id] and GetTime() - showing[id] < F.NO_ANSWER) then return end
    showing[id] = GetTime()
    F.WhenFree(function()
        F.onAsked(id, function()
            showing[id] = nil
            L.SendTo(id, "Y^" .. L.Me())
            F.Share(id)
        end, function()
            showing[id] = nil
            s.refused[id] = time()
            L.SendTo(id, "N^" .. L.Me())
        end)
    end)
end)

L.On("Y", function(id)
    if not asked[id] and not F.Shares(id) then return end
    local first = not F.Shares(id)
    asked[id], waiting[id] = nil, nil
    F.Share(id)
    if first then F.Say(("%s is now sharing material requests with you."):format(F.Name(id))) end
end)

L.On("N", function(id)
    if not asked[id] then return end
    asked[id], waiting[id] = nil, nil
    F.Say(("%s said no."):format(F.Name(id)))
end)

L.On("S", function(id)
    if F.Shares(id) then F.Unshare(id) end
end)

L.On("hello", function(id)
    if F.Shares(id) then SharingChanged(id) end
end)
