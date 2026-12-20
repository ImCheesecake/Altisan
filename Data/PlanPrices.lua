-- PlanPrices.lua: what a material or tool costs the plan to the next rank. Free when someone in mail
-- reach holds it, else the cheapest of a vendor, the auction house, making it or learning to make
-- it; a tool counts only when the crafter holds it, and only the crafter makes one.

local _, ns = ...
local Prices = {}
ns.PlanPrices = Prices

Prices.FLAT, Prices.TRIP = 5000, 100
local MAX_DEPTH = 3

local function Pools(list, key, char)
    local pools = {}
    for _, place in ipairs(ns.Bags.PLACES) do pools[#pools + 1] = { who = place.field, char = char, field = place.field, items = {} } end
    for _, entry in ipairs(ns.Bags.CanReach(list, char, key)) do
        pools[#pools + 1] = { who = entry.key, char = entry.char, items = {} }
    end
    pools[#pools + 1] = { who = "account", account = true, items = {} }
    local function Left(pool, itemID)
        local n = pool.items[itemID]
        if n == nil then
            if pool.account then
                n = ns.db.accountBank and ns.db.accountBank.items and ns.db.accountBank.items[itemID] or 0
            elseif pool.field then
                local data = pool.char[pool.field]
                n = data and data.items and data.items[itemID] or 0
            else
                n = ns.Bags.Held(pool.char, itemID)
            end
            pool.items[itemID] = n
        end
        return n
    end
    return pools, Left
end

function Prices.New(list, key, char, skillLine, scan)
    local ctx = { noPrice = {} }
    local pools, Left = Pools(list, key, char)
    ctx.pools, ctx.Left = pools, Left

    function ctx.Held(itemID)
        local n = 0
        for _, pool in ipairs(pools) do n = n + Left(pool, itemID) end
        return n
    end

    local prices = {}
    function ctx.Price(itemID)
        local p = prices[itemID]
        if not p then
            p = { ns.ItemPrice(itemID, char) }
            prices[itemID] = p
        end
        return p[1], p[2]
    end

    local reach = ns.Played(ns.Bags.CanReach(list, char), key)
    local makers = {}
    local function AllMakers(itemID, onlyMe)
        local id = onlyMe and -itemID or itemID
        if makers[id] then return makers[id] end
        local out, known = {}, nil
        for _, m in ipairs(ns.RecipesMaking(itemID)) do
            for _, entry in ipairs(reach) do
                local s = (not onlyMe or entry.key == key) and ns.GetProfessionRecipes(entry.char, m.skillLine)
                if s and s.known[m.recipeID] and (not known or (entry.key == key and known.key ~= key)) then
                    known = { recipeID = m.recipeID, skillLine = m.skillLine, key = entry.key }
                end
            end
            if m.skillLine == skillLine and scan.unknown and scan.unknown[m.recipeID] and not ns.Ignore.Is(m.recipeID) then
                local from, near = ns.PlanReach.LearnFrom(m.recipeID, char)
                local required = from and near and ns.RequiredSkill(m.recipeID, skillLine)
                if required then
                    local fee, feeKnown = ns.PlanReach.LearnCost(m.recipeID, from, char)
                    out[#out + 1] = { recipeID = m.recipeID, skillLine = skillLine, key = key, learn = from,
                                      required = required, fee = fee, feeKnown = feeKnown }
                end
            end
        end
        if known then table.insert(out, 1, known) end
        makers[id] = out
        return out
    end

    local function Makers(itemID, skill, onlyMe)
        local out = {}
        for _, m in ipairs(AllMakers(itemID, onlyMe)) do
            if not m.required or m.required <= skill then out[#out + 1] = m end
        end
        return out
    end

    -- Asked for every material at every skill point: a number as the key, since a text is made anew
    -- each time.
    local units = {}
    function ctx.Unit(itemID, skill, depth, onlyMe)
        depth = depth or 1
        local id = ((itemID * 1000 + skill) * 10 + depth) * 2 + (onlyMe and 1 or 0)
        local u = units[id]
        if not u then
            local price, from = ctx.Price(itemID)
            u = { price, from }
            for _, m in ipairs(depth < MAX_DEPTH and Makers(itemID, skill, onlyMe) or {}) do
                local made = 0
                for _, r in ipairs(ns.Reagents(m.recipeID, m.skillLine)) do
                    made = made + r[2] * (ctx.Held(r[1]) > 0 and 0 or ctx.Unit(r[1], skill, depth + 1))
                end
                made = made / ns.MadePer(m.recipeID)
                if not u[1] or made < u[1] then u = { made, m.learn and "learn" or "create", m } end
            end
            if not u[1] then u = { Prices.FLAT } end
            units[id] = u
        end
        return u[1], u[2], u[3]
    end

    function ctx.ToMake(itemID, maker, skill, depth, count)
        local price = ctx.Price(itemID)
        if not price then return count end
        local reagents, per = ns.Reagents(maker.recipeID, maker.skillLine), ns.MadePer(maker.recipeID)
        local left, crafts, need = {}, 0, math.ceil(count / per - 0.001)
        for _, r in ipairs(reagents) do left[r[1]] = ctx.Held(r[1]) end
        while crafts < need do
            local cost = 0
            for _, r in ipairs(reagents) do
                local short = r[2] - math.max(0, left[r[1]])
                if short > 0 then cost = cost + short * ctx.Unit(r[1], skill, depth + 1) end
            end
            if cost > price * per then break end
            for _, r in ipairs(reagents) do left[r[1]] = left[r[1]] - r[2] end
            crafts = crafts + 1
        end
        return math.min(count, crafts * per)
    end

    local tools = {}
    function ctx.Tool(index, skill)
        local id = index .. ":" .. skill
        if tools[id] then return tools[id] end
        local items = ns.RecipeTools.tools[index]
        local t
        for _, itemID in ipairs(items) do
            local where = not t and ns.Bags.Place(char, itemID)
            if where then t = { itemID = itemID, where = where, cost = 0 } end
        end
        if not t then
            local unit, how, maker = ctx.Unit(items[1], skill, 1, true)
            t = { itemID = items[1], cost = unit + (maker and maker.learn and maker.fee + Prices.TRIP or 0), how = how, maker = maker, unit = unit }
        end
        tools[id] = t
        return t
    end

    return ctx
end
