-- Requests.lua: materials you ask your friends for, with an optional amount to reach, and what
-- your friends ask for. Each player sends their own list to the friends they share with; an
-- amount goes out as what is still missing across the characters that can mail each other.

local _, ns = ...

local R = {}
ns.Requests = R

local L, F = ns.FriendsLink, ns.Friends

R.FIND_MAX = 12
local SENT_KEEP = 3 * 86400

local function List() return ns.db.requests end

function R.Has(itemID) return List()[itemID] ~= nil end

function R.Have(itemID)
    local me = ns.CurrentCharacter()
    local all = {}
    for key, char in pairs(ns.db.characters) do all[#all + 1] = { key = key, char = char } end
    return (ns.Bags.Holders(itemID, me and ns.Bags.CanReach(all, me) or all))
end

function R.Need(itemID)
    local r = List()[itemID]
    if not r then return nil end
    if not r.want then return 0 end
    local short = r.want - R.Have(itemID)
    return short > 0 and short or nil
end

function R.MailTo(itemID)
    local r = List()[itemID]
    if r and not ns.db.characters[r.to or ""] then r.to = ns.CharacterKey() end
    local key = r and r.to or ns.CharacterKey()
    return ns.db.characters[key], key
end

local function WireName(text) return ((text or ""):gsub("[%d:,%^~]", "")) end

function R.Wire()
    local parts = {}
    for itemID in pairs(List()) do
        local need = R.Need(itemID)
        local char = R.MailTo(itemID) or {}
        if need then
            parts[#parts + 1] = table.concat({ itemID, need, WireName(char.fullName or char.name), WireName(char.class),
                WireName(char.ruleset), WireName(char.faction) }, ":")
        end
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

function R.Send(id)
    if F.Shares(id) then L.SendLong(id, "Q", R.Wire()) end
end

local lastWire
function R.Broadcast()
    local wire = R.Wire()
    if wire == lastWire then return end
    lastWire = wire
    for _, p in ipairs(L.OnlinePlayers()) do R.Send(p.id) end
end

local function ListChanged()
    R.Broadcast()
    ns.RefreshWindow()
end

local function Put(itemID, recipeID, key)
    local list = List()
    if not list[itemID] then
        local last = 0
        for _, r in pairs(list) do last = math.max(last, r.order or 0) end
        list[itemID] = { recipes = {}, order = last + 1 }
    end
    local r = list[itemID]
    r.to = r.to or key or ns.CharacterKey()
    if recipeID then r.recipes[recipeID] = true else r.manual = true end
end

function R.Add(itemID, key)
    Put(itemID, nil, key)
    ListChanged()
end

function R.Remove(itemID)
    List()[itemID] = nil
    ListChanged()
end

function R.SetWant(itemID, want)
    local r = List()[itemID]
    if not r then return end
    r.want = want and want > 0 and want or nil
    ListChanged()
end

function R.Materials(recipeID)
    local out = {}
    for _, reagent in ipairs(ns.Reagents(recipeID)) do out[#out + 1] = { itemID = reagent[1], asked = R.Has(reagent[1]) } end
    return out
end

function R.AskFor(recipeID, itemIDs, key)
    if #itemIDs == 0 then return end
    for _, itemID in ipairs(itemIDs) do Put(itemID, recipeID, key) end
    ListChanged()
end

R.NAMED = 3

function R.RecipeNames(itemID)
    local r, names = List()[itemID], {}
    for recipeID in pairs(r and r.recipes or {}) do names[#names + 1] = ns.RecipeName(recipeID) or tostring(recipeID) end
    table.sort(names)
    return names
end

local function Note(r, names)
    if #names == 0 then return "" end
    local shown = #names > R.NAMED and R.NAMED - 1 or #names
    local text = "for " .. table.concat(names, ", ", 1, shown)
    if shown < #names then text = ("%s and %d more"):format(text, #names - shown) end
    return r.manual and (text .. ", also added by name") or text
end

function R.ForText(itemID)
    return Note(List()[itemID], R.RecipeNames(itemID))
end

function R.Rows()
    local rows = {}
    for itemID, r in pairs(List()) do
        local names = R.RecipeNames(itemID)
        local char, key = R.MailTo(itemID)
        rows[#rows + 1] = { itemID = itemID, note = Note(r, names), more = #names > R.NAMED, have = R.Have(itemID), want = r.want,
                            order = r.order or 0, mailTo = char and { char = char, key = key } }
    end
    table.sort(rows, function(a, b) return a.order < b.order end)
    return rows
end

function R.EndReached()
    local ended = {}
    for itemID, r in pairs(List()) do
        if r.want and R.Have(itemID) >= r.want then ended[#ended + 1] = { itemID = itemID, want = r.want } end
    end
    for _, e in ipairs(ended) do List()[e.itemID] = nil end
    return ended
end

-- Names come from the client's item cache: an item it hasn't loaded is asked for, and found on a
-- later search.
function R.Find(text, redraw)
    local needle, out = (text or ""):lower(), {}
    if needle == "" then return out end
    for _, itemID in ipairs(ns.ItemUses.Materials()) do
        local name = ns.UI.ItemName(itemID, redraw)
        if name and not R.Has(itemID) and name:lower():find(needle, 1, true) then
            out[#out + 1] = { itemID = itemID, name = name }
        end
    end
    table.sort(out, function(a, b)
        local aStarts, bStarts = a.name:lower():sub(1, #needle) == needle, b.name:lower():sub(1, #needle) == needle
        if aStarts ~= bStarts then return aStarts end
        return a.name < b.name
    end)
    for i = #out, R.FIND_MAX + 1, -1 do out[i] = nil end
    return out
end

local function Blank(text) return text ~= "" and text or nil end

-- Older lists are only "item:need", and older readers gmatch "(%d+):(%d+)": names carry no digits.
function R.Take(id, body)
    if not F.Shares(id) then return end
    local items, to = {}, {}
    for part in (body or ""):gmatch("[^,]+") do
        local itemID, need, rest = part:match("^(%d+):(%d+):?(.*)$")
        if itemID then
            itemID = tonumber(itemID)
            items[itemID] = tonumber(need)
            local name, class, ruleset, faction = (rest .. ":::"):match("^([^:]*):([^:]*):([^:]*):([^:]*)")
            if name and name ~= "" then
                to[itemID] = { name = name, class = Blank(class), ruleset = Blank(ruleset), faction = Blank(faction) }
            end
        end
    end
    ns.db.friends.wants[id] = { items = items, to = to, at = time() }
    for itemID, s in pairs(ns.db.friends.sent[id] or {}) do
        if not items[itemID] or items[itemID] < s.need then ns.db.friends.sent[id][itemID] = nil end
    end
end

local function Target(t, from)
    return { realm = from and from.realm, ruleset = t.ruleset, faction = t.faction }
end

local function Reaches(from, t)
    return t == nil or from == nil or ns.Bags.CanMail(from, Target(t, from))
end

-- A friend's list shows less missing only once they open their mailbox: until then, what you
-- mailed them is taken off what they ask for.
local function StillNeeded(id, w, itemID)
    local need = w.items and w.items[itemID]
    local sent = ns.db.friends.sent[id] and ns.db.friends.sent[id][itemID]
    if not (need and need > 0 and sent) then return need end
    if need < sent.need or time() - sent.at > SENT_KEEP then
        ns.db.friends.sent[id][itemID] = nil
        return need
    end
    local left = need - sent.count
    return left > 0 and left or nil
end

local function Asker(id, w, itemID, need)
    local k = ns.db.friends.known[id] or {}
    local t = w.to and w.to[itemID]
    return { id = id, name = F.Name(id), tag = k.tag, class = k.class, need = need, to = t }
end

function R.MailName(a) return a.to and a.to.name or a.name end

function R.WhoNeeds(itemID, from)
    local out = {}
    for id, w in pairs(ns.db.friends.wants) do
        local need = F.Shares(id) and StillNeeded(id, w, itemID)
        if need and Reaches(from, w.to and w.to[itemID]) then
            out[#out + 1] = Asker(id, w, itemID, need)
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function AnyReaches(list, t)
    if t == nil then return true end
    for _, entry in ipairs(list) do
        if Reaches(entry.char, t) then return true end
    end
    return false
end

local function Matches(needle, itemID, askers, redraw)
    if needle == "" then return true end
    local name = ns.UI.ItemName(itemID, redraw)
    if name and name:lower():find(needle, 1, true) then return true end
    for _, a in ipairs(askers) do
        for _, name in ipairs({ a.name, a.tag or "", a.to and a.to.name or "" }) do
            if name:lower():find(needle, 1, true) then return true end
        end
    end
    return false
end

function R.FriendItems(list, search, redraw)
    local byItem = {}
    for id, w in pairs(ns.db.friends.wants) do
        if F.Shares(id) then
            for itemID in pairs(w.items or {}) do
                local need = StillNeeded(id, w, itemID)
                if need and AnyReaches(list, w.to and w.to[itemID]) then
                    byItem[itemID] = byItem[itemID] or {}
                    table.insert(byItem[itemID], Asker(id, w, itemID, need))
                end
            end
        end
    end
    local needle, out = (search or ""):lower(), {}
    for itemID, askers in pairs(byItem) do
        table.sort(askers, function(a, b) return a.name < b.name end)
        if Matches(needle, itemID, askers, redraw) then
            local senders = {}
            for _, entry in ipairs(list) do
                for _, a in ipairs(askers) do
                    if Reaches(entry.char, a.to) then senders[#senders + 1] = entry break end
                end
            end
            out[#out + 1] = { itemID = itemID, askers = askers, senders = senders,
                              name = ns.UI.ItemName(itemID, redraw) or ("Item " .. itemID), have = ns.Bags.Holders(itemID, senders) }
        end
    end
    table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
    return out
end

function R.Sent(recipient, lots)
    local typed = ((strsplit("-", recipient or ""))):lower()
    local sent = ns.db.friends.sent
    for id, w in pairs(ns.db.friends.wants) do
        for _, lot in ipairs(lots) do
            local need = w.items and w.items[lot.itemID]
            local t = w.to and w.to[lot.itemID]
            if F.Shares(id) and need and need > 0 and (t and t.name or F.Name(id)):lower() == typed then
                sent[id] = sent[id] or {}
                local s = sent[id][lot.itemID]
                local before = s and s.need == need and s.count or 0
                sent[id][lot.itemID] = { count = before + lot.count, need = need, at = time() }
            end
        end
    end
end

function R.FriendsAskAny()
    for id, w in pairs(ns.db.friends.wants) do
        if F.Shares(id) and next(w.items or {}) then return true end
    end
    return false
end

function R.SharingNames()
    local names = {}
    for id in pairs(ns.db.friends.shared) do names[#names + 1] = F.Name(id) end
    table.sort(names)
    return names
end

local function OnCounts(layoutOnly)
    if layoutOnly then return end
    local ended = R.EndReached()
    for _, e in ipairs(ended) do
        F.Say(("You have %d %s. Friends no longer see your request."):format(e.want, ns.UI.ItemLabel(e.itemID)))
    end
    if #ended > 0 then ListChanged() else R.Broadcast() end
end

L.On("Q", function(id, body) R.Take(id, body) end)
F.OnChange(function(id) if L.Online(id) then R.Send(id) end end)
-- After the bags are read, not on the bag event: they're read half a second after it.
ns.OnRefresh(OnCounts)
