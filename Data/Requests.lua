-- Requests.lua: materials you ask your friends for, with an optional amount to reach, and what
-- your friends ask for. Each player sends their own list to the friends they share with; an
-- amount goes out as what is still missing across the characters that can mail each other.

local _, ns = ...

local R = {}
ns.Requests = R

local L, F = ns.FriendsLink, ns.Friends

R.FIND_MAX = 12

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

function R.Wire()
    local parts = {}
    for itemID in pairs(List()) do
        local need = R.Need(itemID)
        if need then parts[#parts + 1] = itemID .. ":" .. need end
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

local function Put(itemID, recipeID)
    local list = List()
    if not list[itemID] then
        local last = 0
        for _, r in pairs(list) do last = math.max(last, r.order or 0) end
        list[itemID] = { recipes = {}, order = last + 1 }
    end
    local r = list[itemID]
    if recipeID then r.recipes[recipeID] = true else r.manual = true end
end

function R.Add(itemID)
    Put(itemID)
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

function R.AskFor(recipeID, itemIDs)
    if #itemIDs == 0 then return end
    for _, itemID in ipairs(itemIDs) do Put(itemID, recipeID) end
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
        rows[#rows + 1] = { itemID = itemID, note = Note(r, names), more = #names > R.NAMED, have = R.Have(itemID), want = r.want, order = r.order or 0 }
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

function R.Take(id, body)
    if not F.Shares(id) then return end
    local items = {}
    for itemID, need in (body or ""):gmatch("(%d+):(%d+)") do items[tonumber(itemID)] = tonumber(need) end
    ns.db.friends.wants[id] = { items = items, at = time() }
end

function R.WhoNeeds(itemID)
    local out = {}
    for id, w in pairs(ns.db.friends.wants) do
        local need = F.Shares(id) and w.items and w.items[itemID]
        if need then
            local k = ns.db.friends.known[id] or {}
            out[#out + 1] = { name = F.Name(id), class = k.class, need = need }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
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
