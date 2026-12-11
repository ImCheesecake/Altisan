-- PlanReach.lua: where a character can learn a recipe for the plan to the next rank: their side's
-- capitals, zones that start at most two levels above them, and places added for them.

local _, ns = ...
local Reach = {}
ns.PlanReach = Reach

local ABOVE = 2
local SIDE = { Horde = "H", Alliance = "A" }

local zones = {}
function Reach.Zone(mapID)
    local z = zones[mapID]
    if z == nil then
        local row = ns.zoneData and mapID and ns.zoneData[mapID] or ""
        local side, src, lo, sides = row:match("^%d*|(%a*)|(%a*)|(%d*)%-?%d*|([%d%-,]*)|")
        z = false
        if side then
            local loA, loH = sides:match("^(%d*)%-?%d*,(%d*)")
            z = { side = side, capital = src == "c", lo = tonumber(lo), A = tonumber(loA), H = tonumber(loH) }
        end
        zones[mapID] = z
    end
    return z or nil
end

function Reach.Added(char, mapID) return char.planPlaces ~= nil and char.planPlaces[mapID] == true end

function Reach.Low(char, mapID)
    local z = Reach.Zone(mapID)
    return z and (z[SIDE[char and char.faction or ""]] or z.lo) or nil
end

function Reach.CanReach(char, mapID)
    char = char or ns.CurrentCharacter()
    if not char or Reach.Added(char, mapID) then return true end
    local z = Reach.Zone(mapID)
    if not z then return false end
    if z.capital then return z.side == SIDE[char.faction or ""] end
    local low = Reach.Low(char, mapID)
    return not low or low <= (char.level or 1) + ABOVE
end

local function Changed(key)
    ns.db.planRoutes[key] = nil
    ns.RefreshWindow()
end

function Reach.Add(key, mapID)
    local char = ns.db.characters[key]
    char.planPlaces = char.planPlaces or {}
    char.planPlaces[mapID] = true
    Changed(key)
end

function Reach.Remove(key, mapID)
    local char = ns.db.characters[key]
    if char.planPlaces then char.planPlaces[mapID] = nil end
    if char.planPlaces and next(char.planPlaces) == nil then char.planPlaces = nil end
    Changed(key)
end

-- The library lists vendors that stand nowhere in the world: only ones with a place on the map
-- count.
function Reach.LearnFrom(recipeID, char)
    local kind = ns.RecipeSourceKind(recipeID)
    if kind ~= "Trainer" and (kind ~= "Vendor" or ns.Favor.IsRecipe(recipeID)) then return nil end
    local from = kind == "Trainer" and "trainer" or "vendor"
    local near, far, mapped, seen = false, {}, false, {}
    for _, p in ipairs((ns.Places.ForRecipe(recipeID, char))) do
        if p.kind == from and p.mapID then
            mapped = true
            if Reach.CanReach(char, p.mapID) then
                near = true
            elseif not seen[p.mapID] then
                seen[p.mapID] = true
                far[#far + 1] = p.mapID
            end
        end
    end
    if from == "vendor" and not mapped then return nil end
    return from, near or not mapped, far
end

-- A fee not seen yet counts as nothing: the trainer saves it the first time a player talks to one.
function Reach.LearnCost(recipeID, from, char)
    if from == "trainer" then
        local fee = ns.db.trainerFee[recipeID]
        return fee or 0, fee ~= nil
    end
    local item = ns.RecipeItem(recipeID)
    local vendor = item and ns.Places.Vendors(item, char)
    return vendor and vendor.price or 0, vendor ~= nil and vendor.price ~= nil
end
