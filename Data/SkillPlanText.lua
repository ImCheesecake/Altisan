-- SkillPlanText.lua: a plan to the next rank in words. Every number carries its unit: a skill is a
-- range with the profession's name, a count says "times" or "×".

local _, ns = ...
local UI = ns.UI
local Plan = ns.SkillPlan

local function Rounded(count) return math.max(1, math.ceil(count - 0.001)) end

local function Times(n) return n == 1 and "once" or (n .. " times") end
Plan.Times = Times

local function SortedKeys(t, less)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out, less)
    return out
end

local function Who(key)
    return UI.CharName(ns.db.characters[key], key)
end

function Plan.StepLine(plan, step, what)
    return ("%s %d to %d: make %s %s."):format(plan.name, step.from, step.to, what, Times(step.make))
end

-- The plan is worked out again after every point, so the first step is always the one you're on.
function Plan.StepWhen(plan, i)
    if i > 1 then return ("Starts after %s."):format(UI.Count(i - 1, "step", "steps")) end
    local left = #plan.steps - 1
    if left == 0 then return ("This step reaches %d."):format(plan.steps[1].to) end
    return ("%s after this one to reach %d."):format(UI.Count(left, "more step", "more steps"), plan.steps[#plan.steps].to)
end

function Plan.Green(step) return math.floor((step.yellow + step.grey) / 2) end

function Plan.LevelsText(step)
    local out = {}
    for i, at in ipairs({ step.yellow, Plan.Green(step), step.grey }) do
        out[i] = UI.ColorText(ns.DIFFICULTY[i].color, tostring(at))
    end
    return table.concat(out, " ")
end

function Plan.LevelsLine(step)
    return ("Turns yellow at %d, green at %d, grey at %d."):format(step.yellow, Plan.Green(step), step.grey)
end

function Plan.OddsLine(step)
    local green = Plan.Green(step)
    if step.from < step.yellow then
        return ("Orange until %d: a point every craft. Yellow until %d, then green: points come less often.")
            :format(step.yellow, green)
    elseif step.from < green then
        return ("Yellow until %d: a point most crafts. Then green: points come less often."):format(green)
    end
    return ("Green until %d: points come less often the closer it gets."):format(step.grey)
end

local PLACE_WORDS = { bags = "bags", bank = "bank", mail = "mailbox" }
local function WhereHeld(key, itemID)
    local char, best, most = ns.db.characters[key], "bags", 0
    for _, place in ipairs(ns.Bags.PLACES) do
        local data = char and char[place.field]
        local n = data and data.items and data.items[itemID] or 0
        if n > most then best, most = place.field, n end
    end
    return ("in %s's %s"):format(Who(key), PLACE_WORDS[best])
end

function Plan.FeeWords(from, fee, known)
    if fee and fee > 0 then return ", " .. UI.Money(fee) end
    if known then return "" end
    return from == "vendor" and ", price unknown" or ", fee unknown until you visit one"
end

local function ItemCount(n, itemID, redraw) return ("%d × %s"):format(n, UI.ItemLabel(itemID, redraw)) end

local HELD_LABEL = { mail = "Take out of your mailbox", bank = "Take out of your bank", account = "Take out of the account bank" }
local HELD_ORDER = { mail = 1, bank = 2, account = 3 }

local function HeldOrder(a, b)
    local oa, ob = HELD_ORDER[a] or 0, HELD_ORDER[b] or 0
    if oa ~= ob then return oa < ob end
    return a < b
end

local function HeldLabel(who) return HELD_LABEL[who] or ("Mail from %s"):format(Who(who)) end

local function HeldWhere(who, itemID)
    if who == "account" then return "in the account bank" end
    if PLACE_WORDS[who] then return ("in your %s"):format(PLACE_WORDS[who]) end
    return WhereHeld(who, itemID)
end

local AT_AUCTION = "auction house, about %s"

local function WayWords(way, itemID)
    if way.how == "held" then return HeldWhere(way.who, itemID) end
    if way.how == "ah" then return AT_AUCTION:format(UI.RoughMoney(way.cost)) end
    return ("%s buys it%s"):format(Who(way.who), way.cost > 0 and (", " .. UI.Money(way.cost)) or "")
end

local function AddCount(t, k1, k2, n)
    t[k1] = t[k1] or {}
    t[k1][k2] = (t[k1][k2] or 0) + n
end

local function HeldByPlace(steps, withTools)
    local by = {}
    for _, s in ipairs(steps) do
        for itemID, from in pairs(s.held) do
            for who, n in pairs(from) do
                if who ~= "bags" then AddCount(by, who, itemID, n) end
            end
        end
        for _, t in ipairs(withTools and s.tools or {}) do
            if t.where == "bank" or t.where == "mail" then AddCount(by, t.where, t.itemID, 1) end
        end
    end
    return by
end

function Plan.NextRank(plan)
    local from = (ns.RANK_LEARNED_FROM[plan.skillLine] or {})[plan.target + 75] or "trainer"
    local at = ns.RankSkill(plan.skillLine, plan.target)
    if from == "quest" then return { from = from, at = at, places = ns.Places.ForSkillQuests(plan.skillLine, plan.target, plan.char) } end
    local book = from == "book" and ns.RankBook(plan.skillLine)
    if not book then
        return { from = from, at = at,
                 places = ns.Places.ForTrainers((ns.RANK_TRAINERS[plan.skillLine] or {})[plan.target + 75], plan.char) }
    end
    local vendor = ns.Places.Vendors(book, plan.char)
    local places = vendor and vendor.places or {}
    local walk = #places == 0
    for _, p in ipairs(places) do walk = walk or not p.mapID or ns.PlanReach.CanReach(plan.char, p.mapID) end
    local way = plan.ways and plan.ways.Item(book, true, walk)
    return { from = from, at = at, book = book, price = vendor and vendor.price, places = places, way = way,
             traded = not (walk or way) and ns.TradeableRecipes[book] == true }
end

function Plan.RankLine(plan, rank, redraw)
    if not rank.book then return ("Learn %s %s from a %s."):format(ns.RANKS[plan.target + 75], plan.name, rank.from) end
    local book, way = UI.ItemLabel(rank.book, redraw), rank.way
    if way and way.how == "ah" then
        return ("Buy and use %s at the auction house, about %s."):format(book, UI.RoughMoney(way.cost))
    end
    if way then return (way.how == "held" and "Use %s: it's %s." or "Use %s: %s."):format(book, WayWords(way, rank.book)) end
    return ("Buy and use %s%s."):format(book, rank.price and (", " .. UI.Money(rank.price)) or "")
        .. (rank.traded and (" " .. ns.Places.TradedText("book")) or "")
end

function Plan.LearnSource(step) return step.learnFrom == "vendor" and "from a vendor" or "from a trainer" end

function Plan.LearnLabel(step) return step.learn == "now" and "Learn it first" or ("Learn it at %d"):format(step.learn) end

local function StepWay(step) return WayWords(step.way, ns.RecipeItem(step.recipeID)) end

function Plan.WayLine(step)
    local way = step.way
    if way.how == "held" then return ("The recipe is %s."):format(StepWay(step)) end
    if way.how == "ah" then return "Buy the recipe at the auction house first." end
    return ("%s buys the recipe from a vendor first."):format(Who(way.who))
end

function Plan.LearnNote(step, char)
    if step.way then return StepWay(step) end
    local itemID = step.learnFrom == "vendor" and ns.RecipeItem(step.recipeID)
    local price = itemID and ns.Places.Price(itemID, char)
    return Plan.LearnSource(step) .. (price and (", " .. UI.Money(price)) or "")
end

function Plan.StepNeeds(plan, step, redraw)
    local groups = {}
    if step.learn then
        groups[#groups + 1] = { label = Plan.LearnLabel(step), learn = true, lines = {},
                                short = step.way and StepWay(step)
                                    or Plan.LearnSource(step) .. (step.learn == "now" and " first" or (" at %d"):format(step.learn)) }
    end
    if step.learnToMake and #step.learnToMake > 0 then
        local g = { label = "Learn to make", learn = true, lines = {} }
        for _, m in ipairs(step.learnToMake) do
            local where = Plan.LearnSource({ learnFrom = m.learn }) .. Plan.FeeWords(m.learn, m.fee, m.feeKnown)
            g.lines[#g.lines + 1] = { ns.RecipeName(m.recipeID, m.skillLine), where, n = 1, source = where }
        end
        groups[#groups + 1] = g
    end
    local held = HeldByPlace({ step }, true)
    for _, who in ipairs(SortedKeys(held, HeldOrder)) do
        local g = { label = HeldLabel(who), lines = {} }
        for _, itemID in ipairs(SortedKeys(held[who])) do
            local n, where = Rounded(held[who][itemID]), HeldWhere(who, itemID)
            g.lines[#g.lines + 1] = { ItemCount(n, itemID, redraw), where, itemID, n = n, source = where }
        end
        groups[#groups + 1] = g
    end
    if next(step.buy) then
        local g, total, priced = { label = "Buy", lines = {} }, 0, true
        for _, itemID in ipairs(SortedKeys(step.buy)) do
            local b = step.buy[itemID]
            local right = not b.unit and "price not known"
                or b.from == "vendor" and ("sold by vendors, %s"):format(UI.Money(b.unit * b.count))
                or AT_AUCTION:format(UI.RoughMoney(b.unit * b.count))
            if b.unit then total = total + b.unit * b.count else priced = false end
            g.lines[#g.lines + 1] = { ItemCount(b.count, itemID, redraw), right, itemID, n = b.count,
                                      source = not b.unit and "price not known" or b.from == "vendor" and "vendor" or "auction house" }
        end
        g.right = total > 0 and ("about %s%s"):format(UI.RoughMoney(total), priced and "" or ", and more") or nil
        groups[#groups + 1] = g
    end
    if next(step.create) then
        local g = { label = "Make", lines = {} }
        for _, itemID in ipairs(SortedKeys(step.create)) do
            local count, maker = Rounded(step.create[itemID]), step.makers[itemID]
            local crafts = ns.CraftsFor(maker.recipeID, count)
            local from = {}
            for _, r in ipairs(ns.Reagents(maker.recipeID, maker.skillLine)) do
                from[#from + 1] = ("%d %s"):format(r[2] * crafts, UI.ItemLabel(r[1], redraw))
            end
            local who = maker.key == plan.key and "you" or Who(maker.key)
            g.lines[#g.lines + 1] = { ItemCount(count, itemID, redraw), ("%s, from %s"):format(who, UI.JoinNames(from)), itemID,
                                      n = count, source = who, by = maker.key ~= plan.key and who or nil }
        end
        groups[#groups + 1] = g
    end
    for _, g in ipairs(groups) do
        if not g.short then
            local parts = {}
            for _, line in ipairs(g.lines) do parts[#parts + 1] = (line.by and (line.by .. ": ") or "") .. line[1] end
            g.short = table.concat(parts, ", ")
        end
    end
    return groups
end

function Plan.InPlanLine(plan, recipeID)
    local ranges = {}
    for _, step in ipairs(plan and plan.steps or {}) do
        if step.recipeID == recipeID then ranges[#ranges + 1] = ("%d to %d"):format(step.from, step.to) end
    end
    if #ranges == 0 then return nil end
    return ("In your plan: %s %s."):format(plan.name, UI.JoinNames(ranges))
end

local function ByCount(counts)
    local out = {}
    for itemID, n in pairs(counts) do out[#out + 1] = { itemID, Rounded(n) } end
    table.sort(out, function(a, b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[1] < b[1]
    end)
    return out
end

function Plan.HaveNeed(plan, steps)
    local by, out = {}, {}
    for _, s in ipairs(steps) do
        local counted = {}   -- a material a recipe lists twice: its step.own once
        for _, r in ipairs(ns.Reagents(s.recipeID, plan.skillLine)) do
            local e = by[r[1]]
            if not e then
                e = { itemID = r[1], need = 0, held = 0 }
                by[r[1]], out[#out + 1] = e, e
            end
            e.need = e.need + r[2] * s.make
            if not counted[r[1]] then e.held = e.held + (s.own and s.own[r[1]] or 0) end
            counted[r[1]] = true
        end
    end
    for _, e in ipairs(out) do e.have = math.min(e.need, math.floor(e.held + 0.5)) end
    table.sort(out, function(a, b)
        if a.need ~= b.need then return a.need > b.need end
        return a.itemID < b.itemID
    end)
    return out
end

local function CountLines(counts, redraw, less)
    local out = {}
    for _, e in ipairs(ByCount(counts)) do out[#out + 1] = { ItemCount(e[2], e[1], redraw), e[1], n = e[2] } end
    if less then table.sort(out, less) end
    return out
end

local function Listed(list, id)
    for _, v in ipairs(list or {}) do if v == id then return true end end
    return false
end

local NO_PRICE = "no price yet"

function Plan.ToDo(plan, redraw, steps)
    steps = steps or plan.steps
    local tools, buy, makes, depth = {}, {}, {}, {}
    for _, s in ipairs(steps == plan.steps and steps or {}) do
        for _, t in ipairs(s.tools or {}) do tools[t.itemID] = true end
    end
    for _, s in ipairs(steps) do
        for itemID, b in pairs(s.buy) do
            if not tools[itemID] then buy[itemID] = (buy[itemID] or 0) + b.count end
        end
        for itemID, n in pairs(s.create) do
            if not tools[itemID] then
                AddCount(makes, s.makers[itemID].key, itemID, n)
                depth[itemID] = math.max(depth[itemID] or 0, s.depth[itemID] or 1)
            end
        end
    end
    local groups, held = {}, HeldByPlace(steps, steps ~= plan.steps)
    for _, who in ipairs(SortedKeys(held, HeldOrder)) do
        groups[#groups + 1] = { label = HeldLabel(who), lines = CountLines(held[who], redraw) }
    end
    if next(buy) then
        local lines = CountLines(buy, redraw)
        for _, l in ipairs(lines) do
            if Listed(plan.noPrice, l[2]) then l[1] = ("%s (%s)"):format(l[1], NO_PRICE) end
        end
        groups[#groups + 1] = { label = "Buy", lines = lines }
    end
    local function Deepest(a, b)
        if depth[a[2]] ~= depth[b[2]] then return depth[a[2]] > depth[b[2]] end
        if a.n ~= b.n then return a.n > b.n end
        return a[2] < b[2]
    end
    for _, key in ipairs(SortedKeys(makes, function(a, b)
            if (a == plan.key) ~= (b == plan.key) then return b == plan.key end
            return a < b
        end)) do
        groups[#groups + 1] = { label = key == plan.key and "Make first" or ("Make on %s"):format(Who(key)),
                                lines = CountLines(makes[key], redraw, Deepest) }
    end
    return groups
end

Plan.READY_LINE = "Everything for this plan is in your bags."

function Plan.NoPriceLine(plan)
    if not plan.noPrice or #plan.noPrice == 0 then return nil end
    local flat = UI.Money(ns.PlanPrices.FLAT)
    if ns.AH.Available() then
        return ("No price yet: scan the auction house with Auctionator. Until then the plan counts %s each."):format(flat)
    end
    return ("No price yet for some materials: no vendor sells them, so the plan counts %s each."):format(flat)
end

function Plan.LearnCells(plan, step)
    local when = UI.Soft(step.learn == "now" and "now" or ("at %d"):format(step.learn))
    if step.way then return UI.Soft(StepWay(step)), when end
    local fee, known = Plan.LearnFee(plan, step)
    local from = step.learnFrom == "vendor" and "vendor" or "trainer"
    if fee > 0 then
        from = UI.Soft(from .. ", " .. UI.Money(fee))
    else
        from = UI.Soft(from) .. (known and "" or UI.ColorText(UI.TEXT.muted, ", " .. NO_PRICE))
    end
    return from, when
end

local function LearnToMakeWords(m)
    return "learn to make it " .. Plan.LearnSource({ learnFrom = m.learn }) .. Plan.FeeWords(m.learn, m.fee, m.feeKnown)
end

local function ToolWords(plan, t)
    if t.where then return ("take it out of your %s"):format(PLACE_WORDS[t.where]) end
    if t.maker then return t.maker.key == plan.key and "make it" or (Who(t.maker.key) .. " makes it") end
    if not t.how then return "buy it, " .. NO_PRICE end
    return "buy it, " .. (t.how == "vendor" and UI.Money(t.unit) or ("about " .. UI.RoughMoney(t.unit)))
end

function Plan.BeforeStart(plan, redraw)
    local out = {}
    for _, s in ipairs(plan.steps) do
        for _, t in ipairs(s.tools or {}) do
            out[#out + 1] = { UI.ItemLabel(t.itemID, redraw), ToolWords(plan, t), t.itemID }
        end
        for _, m in ipairs(s.learnToMake or {}) do
            out[#out + 1] = { ns.RecipeName(m.recipeID, m.skillLine) or "?", LearnToMakeWords(m) }
        end
    end
    return out
end

function Plan.PlaceName(mapID) return ns.Gathering.ZoneName(mapID) end

local function FarNames(plan, o)
    local names = {}
    for i, id in ipairs(o.recipes) do names[i] = ns.RecipeName(id, plan.skillLine) or "?" end
    return UI.JoinNames(names)
end

function Plan.FarLine(plan, o)
    local kinds = {}
    for _, id in ipairs(o.recipes) do kinds[ns.PlanReach.LearnFrom(id, plan.char) or "trainer"] = true end
    local npc = kinds.vendor and kinds.trainer and "a trainer and a vendor" or kinds.vendor and "a vendor" or "a trainer"
    if #o.recipes == 1 then
        for _, p in ipairs((ns.Places.ForRecipe(o.recipes[1], plan.char))) do
            if p.mapID == o.mapID and p.name then
                npc = p.name
                break
            end
        end
    end
    local low = ns.PlanReach.Low(plan.char, o.mapID)
    local where = Plan.PlaceName(o.mapID) .. (low and (" (a level %d zone)"):format(low) or "")
    local size = UI.Count(o.crafts, "craft", "crafts")
    if o.reaches > (plan.reached or plan.target) then size = ("reaches %d, %s"):format(o.reaches, size) end
    local traded = true
    for _, id in ipairs(o.recipes) do traded = traded and ns.TradeableRecipes[ns.RecipeItem(id) or 0] == true end
    return ("%s, from %s in %s: %s.%s"):format(FarNames(plan, o), npc, where, size,
        traded and (" " .. ns.Places.TradedText(UI.Plural(#o.recipes, "recipe", "recipes"))) or "")
end

function Plan.FarReaches(plan)
    for _, o in ipairs(plan.far or {}) do
        if o.reaches > (plan.reached or plan.skill) then return true end
    end
    return false
end

function Plan.NothingHelps(plan) return not plan.farPending and not Plan.FarReaches(plan) end

function Plan.FarSaves(o)
    return o.saves and o.saves > 0 and ("saves about %s"):format(UI.RoughMoney(o.saves)) or nil
end

function Plan.FarTip(plan, o)
    return ("Counts %s as a place %s can go, so the plan can use %s. The × beside it takes it out again.")
        :format(Plan.PlaceName(o.mapID), Who(plan.key), FarNames(plan, o))
end

function Plan.AddedPlaces(plan)
    local out = {}
    for mapID in pairs(plan.char and plan.char.planPlaces or {}) do out[#out + 1] = mapID end
    table.sort(out)
    return out
end

function Plan.AddedLine(plan, mapID)
    return ("%s added for %s"):format(Plan.PlaceName(mapID), Who(plan.key))
end

function Plan.RemoveTip(plan, mapID)
    return ("Remove %s"):format(Plan.PlaceName(mapID)),
        ("The plan goes back to the places %s can reach at level %d."):format(Who(plan.key), plan.char.level or 1)
end

function Plan.Size(plan)
    local seen, recipes = {}, 0
    for _, s in ipairs(plan.steps) do
        if not seen[s.recipeID] then seen[s.recipeID], recipes = true, recipes + 1 end
    end
    return ("%s, %s"):format(UI.Count(recipes, "recipe", "recipes"), UI.Count(plan.crafts, "craft", "crafts"))
end

function Plan.AfterLine(later)
    return ("needs %s %s"):format(later.rank, later.name)
end

function Plan.RankWhen(plan)
    local skill, level = ns.RankSkill(plan.skillLine, plan.target)
    if not skill then return "Next rank" end
    local low = level and (plan.char and plan.char.level or 0) < level
    if plan.skill >= skill then return low and ("From level %d"):format(level) or "Now" end
    return low and ("From %d, level %d"):format(skill, level) or ("From %d"):format(skill)
end

function Plan.EstimateLabel(later) return ("Estimate: plan to %d"):format(later.target) end

function Plan.EstimateLine(later)
    return ("An estimate, from what you'd have left at %d and today's prices."):format(later.skill)
end

function Plan.ListTitle(plan)
    if #plan.steps == 0 then return ("%s %d of %d"):format(plan.name, plan.skill, plan.target) end
    return ("Plan to %d: %s"):format(plan.target, Plan.Size(plan))
end

function Plan.RemadeLine(plan)
    local how, saves = Plan.Remade(plan)
    if how == "same" then return "New plan made: still the best way." end
    if how == "changed" then return ("New plan made: %s."):format(Plan.Size(plan)) end
    if how == "auto" then
        return saves and ("Plan changed: %s cheaper now."):format(UI.RoughMoney(saves))
            or "Plan changed: a better route now."
    end
end

function Plan.RowParts(step)
    local levels, range = Plan.LevelsText(step), UI.Soft(("%d to %d"):format(step.from, step.to))
    return ("%d ×"):format(step.make), levels .. "   " .. range, levels, range
end
