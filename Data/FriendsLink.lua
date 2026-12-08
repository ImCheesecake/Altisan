-- FriendsLink.lua: addon messages between players who have Altisan, over Battle.net, whispers to
-- the friends list, and the party or raid. Who is online with Altisan, and a queue that keeps
-- under the game's throttle.

local _, ns = ...

local L = {}
ns.FriendsLink = L

L.PREFIX = "Altisan"
L.PIECE = 200        -- a message holds 255 bytes with its header
L.GAP = 0.15         -- Blizzard throttles a burst
L.RETRY = 1
L.PIECES_KEPT = 60
L.WAIT = 30
L.GREET_AFTER = 5
L.GROUP_SETTLE = 3
-- An addon whisper to a player who logged off returns Success; the server answers a moment later
-- with Blizzard's yellow "No player named" line.
L.MISSED_FOR = 10

local online, greeted, pieces, handlers, waiting, whispered = {}, {}, {}, {}, {}, {}
local queue, sending = {}, false

-- Enum.SendAddonMessageResult: AddonMessageThrottle, ChannelThrottle; TargetRequired, TargetOffline.
local THROTTLED = { [3] = true, [8] = true }
local OFFLINE = { [6] = true, [12] = true }

function L.Store() return ns.db.friends end
local Store = L.Store

function L.Me()
    local s = Store()
    if not s.me then s.me = ("%08x"):format(math.random(0, 0x7fffffff)) end
    return s.me
end

function L.Known(id)
    local s = Store()
    s.known[id] = s.known[id] or {}
    return s.known[id]
end

local function RouteKey(r) return r.bn and ("bn" .. r.bn) or r.name and ("w" .. r.name) or r.channel end

local function Drop(id)
    local route = online[id]
    if not route then return end
    greeted[RouteKey(route)] = nil
    online[id] = nil
end

local function SendQueued(item)
    local r = item.route
    if r.bn then return C_BattleNet.SendGameData(r.bn, L.PREFIX, item.text) end
    if r.name then
        whispered[r.name:lower()] = GetTime()
        return C_ChatInfo.SendAddonMessage(L.PREFIX, item.text, "WHISPER", r.name)
    end
    return C_ChatInfo.SendAddonMessage(L.PREFIX, item.text, r.channel)
end

local function Pump()
    local item = table.remove(queue, 1)
    if not item then sending = false return end
    local result = SendQueued(item)
    if THROTTLED[result] then
        table.insert(queue, 1, item)
        return C_Timer.After(L.RETRY, Pump)
    end
    if OFFLINE[result] and item.id then Drop(item.id) end
    C_Timer.After(L.GAP, Pump)
end

local function Enqueue(route, text, id)
    queue[#queue + 1] = { route = route, text = text, id = id }
    if not sending then
        sending = true
        Pump()
    end
end

function L.On(kind, fn)
    handlers[kind] = handlers[kind] or {}
    table.insert(handlers[kind], fn)
end

local function Notify(kind, ...)
    for _, fn in ipairs(handlers[kind] or {}) do fn(...) end
end

local function Bare(text) return ((text or ""):gsub("[%^~]", "")) end

local function Hello(route, reply)
    local name = NameUtil.GetFullNameWithoutRealm(UnitName("player"))
    Enqueue(route, table.concat({ "H", L.Me(), reply and 1 or 0, Bare(name), select(2, UnitClass("player")) or "" }, "^"))
end

function L.BattleNetFriends()
    local out = {}
    for i = 1, BNGetNumFriends() do
        for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) do
            local g = C_BattleNet.GetFriendGameAccountInfo(i, j)
            if g and g.isOnline and g.clientProgram == BNET_CLIENT_WOW and g.wowProjectID == WOW_PROJECT_ID then
                out[#out + 1] = { bn = g.gameAccountID, account = i, char = g.characterName }
            end
        end
    end
    return out
end

-- Never the account name: for a Real ID friend it's their real name.
function L.TagOf(gameAccountID)
    for _, g in ipairs(L.BattleNetFriends()) do
        if g.bn == gameAccountID then
            local a = C_BattleNet.GetFriendAccountInfo(g.account)
            return a and a.battleTag and a.battleTag:match("^([^#]+)")
        end
    end
end

local function Reachable()
    local out = L.BattleNetFriends()
    for i = 1, C_FriendList.GetNumFriends() do
        local f = C_FriendList.GetFriendInfoByIndex(i)
        if f and f.connected and f.name then out[#out + 1] = { name = f.name } end
    end
    if IsInGroup() then out[#out + 1] = { channel = IsInRaid() and "RAID" or "PARTY" } end
    return out
end

function L.Greet(all)
    for _, route in ipairs(Reachable()) do
        local key = RouteKey(route)
        if all or not greeted[key] then
            greeted[key] = true
            Hello(route, false)
        end
    end
end

local function StillOnline(route)
    if route.bn then
        local g = C_BattleNet.GetGameAccountInfoByID(route.bn)
        return g ~= nil and g.isOnline
    end
    local f = C_FriendList.GetFriendInfo(route.name)
    return not f or f.connected
end

function L.Online(id)
    local route = online[id]
    if not route then return nil end
    if StillOnline(route) then return route end
    Drop(id)
end

function L.OnlinePlayers()
    local out = {}
    for id in pairs(online) do
        local route = L.Online(id)
        if route then out[#out + 1] = { id = id, route = route } end
    end
    return out
end

local function ReachFor(id)
    local k, out = Store().known[id], {}
    if not k then return out end
    for _, g in ipairs(L.BattleNetFriends()) do
        if k.tag and L.TagOf(g.bn) == k.tag then out[#out + 1] = { bn = g.bn } end
    end
    local f = k.char and C_FriendList.GetFriendInfo(k.char)
    if f and f.connected then out[#out + 1] = { name = k.char } end
    return out
end

function L.SendTo(id, text, onSent)
    local route = L.Online(id)
    if route then
        Enqueue(route, text, id)
        if onSent then onSent() end
        return true
    end
    if not onSent then return false end
    local list = {}
    for _, w in ipairs(waiting[id] or {}) do
        if GetTime() - w.at <= L.WAIT then
            if w.text == text then return false end
            list[#list + 1] = w
        end
    end
    list[#list + 1] = { text = text, onSent = onSent, at = GetTime() }
    waiting[id] = list
    for _, r in ipairs(ReachFor(id)) do
        greeted[RouteKey(r)] = true
        Hello(r, false)
    end
    return false
end

local function SendWaiting(id)
    local route, list = online[id], waiting[id]
    if not (route and list) then return end
    waiting[id] = nil
    for _, w in ipairs(list) do
        if GetTime() - w.at <= L.WAIT then
            Enqueue(route, w.text, id)
            w.onSent()
        end
    end
end

local version = 0
function L.SendLong(id, kind, body)
    local route = L.Online(id)
    if not route then return false end
    version = version + 1
    local key = L.Me() .. ":" .. version
    local n = math.max(1, math.ceil(#body / L.PIECE))
    for i = 1, n do
        Enqueue(route, ("%s^%s^%d^%d^%s"):format(kind, key, i, n, body:sub((i - 1) * L.PIECE + 1, i * L.PIECE)), id)
    end
    return true
end

local function Direct(route, sender)
    if not route.channel then return route end
    return sender and { name = sender }
end

local function Trusted(id, from)
    return id ~= nil and online[id] ~= nil and RouteKey(online[id]) == RouteKey(from)
end

local function BattleNetChar(gameAccountID)
    for _, g in ipairs(L.BattleNetFriends()) do
        if g.bn == gameAccountID then return g.char end
    end
end

function L.Reachable(name)
    local f = C_FriendList.GetFriendInfo(name)
    return ((f and f.connected) or UnitInParty(name) or UnitInRaid(name)) and true or false
end

-- Only Battle.net vouches for its sender: a whisper or group message counts from a friend or
-- groupmate under their own name, and an id that shares stays with the characters it came from.
local function Sender(from, p)
    if from.bn then return BattleNetChar(from.bn) end
    local who = from.name and from.name:match("^[^-]+")
    if not who or who ~= p[4] or not L.Reachable(who) then return nil end
    local k = Store().known[p[2]]
    if Store().shared[p[2]] and k and k.chars and not k.chars[who] then return nil end
    return who
end

local function OnHello(route, p, sender)
    local id, from = p[2], Direct(route, sender)
    if not id or id == L.Me() or not from then return end
    local who = Sender(from, p)
    if not who then return end
    local now = online[id]
    if from.bn or not now or not now.bn then online[id] = from end
    if not Trusted(id, from) then return end
    local k = L.Known(id)
    k.char, k.class, k.seen = who, p[5] ~= "" and p[5] or k.class, time()
    k.chars = k.chars or {}
    k.chars[who] = true
    if from.bn then k.tag = L.TagOf(from.bn) or k.tag end
    if p[3] == "0" then Hello(from, true) end
    SendWaiting(id)
    Notify("hello", id)
end

local function PiecesFor(slot)
    local now = time()
    for key, got in pairs(pieces) do
        if now - got.at > L.PIECES_KEPT then pieces[key] = nil end
    end
    pieces[slot] = pieces[slot] or { count = 0, at = now }
    return pieces[slot]
end

local function OnPiece(route, p, sender, text)
    local key, i, n = p[2], tonumber((p[3] or ""):match("^%d+$")), tonumber((p[4] or ""):match("^%d+$"))
    local id = (key or ""):match("^(.-):%d+$")
    if not (id and i and n) or i < 1 or i > n or not Trusted(id, Direct(route, sender)) then return end
    local slot = p[1] .. RouteKey(route) .. (sender or "") .. key
    local got = PiecesFor(slot)
    if not got[i] then got[i], got.count = text:match("^[^%^]+%^[^%^]+%^%d+%^%d+%^(.*)$") or "", got.count + 1 end
    if got.count < n then return end
    pieces[slot] = nil
    Notify(p[1], id, table.concat(got, "", 1, n))
end

L.LONG = { Q = true }

function L.Dispatch(route, text, sender)
    local p = {}
    for field in (text .. "^"):gmatch("(.-)%^") do p[#p + 1] = field end
    if p[1] == "H" then return OnHello(route, p, sender) end
    if L.LONG[p[1]] then return OnPiece(route, p, sender, text) end
    if handlers[p[1]] and Trusted(p[2], Direct(route, sender)) then Notify(p[1], p[2], p) end
end

local function Missed(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    local line = text:lower()
    for name, at in pairs(whispered) do
        if GetTime() - at > L.MISSED_FOR then
            whispered[name] = nil
        elseif line == ERR_CHAT_PLAYER_NOT_FOUND_S:format(name):lower() then
            return name
        end
    end
end

C_ChatInfo.RegisterAddonMessagePrefix(L.PREFIX)

local inBattle = false
-- No addon message crosses a battleground's walls: leaving one, greet every friend again to catch up.
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
    local left = inBattle and not ns.InBattle()
    inBattle = ns.InBattle()
    C_Timer.After(L.GREET_AFTER, function() L.Greet(left) end)
end)
ns.OnEvent("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= L.PREFIX then return end
    if channel == "WHISPER" then return L.Dispatch({ name = sender }, text, sender) end
    L.Dispatch({ channel = channel }, text, sender)
end)
ns.OnEvent("BN_CHAT_MSG_ADDON", function(prefix, text, _, gameAccountID)
    if prefix == L.PREFIX then L.Dispatch({ bn = gameAccountID }, text) end
end)
-- GROUP_ROSTER_UPDATE comes in bursts (every join, leave and loot setting).
local groupPending = false
ns.OnEvent("GROUP_ROSTER_UPDATE", function()
    if groupPending then return end
    groupPending = true
    C_Timer.After(L.GROUP_SETTLE, function()
        groupPending = false
        if IsInGroup() then Hello({ channel = IsInRaid() and "RAID" or "PARTY" }, false) end
    end)
end)
ns.OnEvent("BN_FRIEND_INFO_CHANGED", function() L.Greet() end)
ns.OnEvent("FRIENDLIST_UPDATE", function() L.Greet() end)
ns.OnEvent("CHAT_MSG_SYSTEM", function(text)
    local name = Missed(text)
    if not name then return end
    for id, route in pairs(online) do
        if route.name and route.name:lower() == name then Drop(id) end
    end
    for i = #queue, 1, -1 do
        local r = queue[i].route
        if r.name and r.name:lower() == name then table.remove(queue, i) end
    end
end)
ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, text) return Missed(text) ~= nil end)
