-- SkillPlan.lua: the way from a character's skill to the most their training allows, the cheapest
-- over the whole route, from places the character can reach; kept, and looked at again once the data
-- settles, with far places that would save money as options, and the plans put on Shopping.

local _, ns = ...
local Plan = {}
ns.SkillPlan = Plan

local STEP, SHORT, SHORT_COST = 100, 2, 10000
local CRAFT = 1

local FAR_OPTIONS = 3
local SAVE_SHARE, SAVE_MIN = 0.1, 5000
local SETTLE, NEXT_CHECK = 3, 0.5

-- The window scan saves the game's own grey; the library's yellow is moved to match the color the
-- window showed.
local function Levels(recipeID, skillLine, scan)
    local t = ns.SkillUpLevels(skillLine, recipeID)
    local saved = ns.db.recipes[recipeID]
    local grey = saved and saved.trivial or (t and t[4])
    if not grey then return nil end
    local yellow = math.min(t and t[2] or grey, grey)
    local seen = scan.scanned and scan.skill and scan.known[recipeID]
    if seen == 0 then
        yellow = math.min(math.max(yellow, scan.skill + 1), grey)
    elseif seen == 1 or seen == 2 then
        yellow = math.min(yellow, scan.skill)
    end
    return yellow, grey
end

-- Between yellow and grey, the formula Classic players use: Forever publishes none.
local function Chance(c, skill)
    if skill >= c.grey then return 0 end
    if skill < c.yellow then return 1 end
    return (c.grey - skill) / (c.grey - c.yellow)
end
Plan.Chance = Chance

local function Candidates(scan, skillLine, skill, target, char, ways)
    local out = {}
    local function AddCandidate(recipeID, unknown)
        if ns.Ignore.Is(recipeID) then return end
        local reagents = ns.Reagents(recipeID, skillLine)
        if #reagents == 0 then return end
        local yellow, grey = Levels(recipeID, skillLine, scan)
        local learnAt = unknown and ns.RequiredSkill(recipeID, skillLine)
        if not grey or grey <= skill or unknown and not (learnAt and learnAt < target) then return end
        local from, near, far, way
        if unknown then
            from, near, far = ns.PlanReach.LearnFrom(recipeID, char)
            way = ways.Recipe(recipeID, from ~= nil and near)
            if not (from or way) then return end
        end
        local saved = ns.db.recipes[recipeID]
        out[#out + 1] = { recipeID = recipeID, reagents = reagents, yellow = yellow, grey = grey, learnAt = learnAt or nil,
                          learnFrom = from, way = way, near = way ~= nil or near ~= false, far = not way and far or {},
                          learnCost = way and way.cost or from and ns.PlanReach.LearnCost(recipeID, from, char) or 0,
                          tools = ns.RecipeTools.recipes[recipeID] or {}, item = saved and saved.item }
    end
    for recipeID in pairs(scan.known) do AddCandidate(recipeID, false) end
    for recipeID in pairs(scan.unknown or {}) do AddCandidate(recipeID, true) end
    table.sort(out, function(a, b) return a.recipeID < b.recipeID end)
    return out
end

local function Crafts(c)
    if not c.crafts then
        c.crafts = {}
        local sum = 0
        for p = 0, c.grey do
            c.crafts[p] = sum
            local chance = Chance(c, p)
            if chance > 0 then sum = sum + 1 / chance end
        end
    end
    return c.crafts
end

local function EachParent(label, each)
    while label and label.c do
        if each(label) then return true end
        label = label.parent
    end
end

local function Avail(ctx, label, itemID)
    local n = ctx.Held(itemID)
    EachParent(label, function(l) n = n - (l.used[itemID] or 0) + (l.made[itemID] or 0) end)
    return math.max(0, n)
end

local function AlreadyLearned(label, recipeID)
    return EachParent(label, function(l) return l.c.recipeID == recipeID or l.learnt[recipeID] end)
end

local function Going(ctx, label, c, s)
    local fixed = STEP + (c.learnAt and not AlreadyLearned(label, c.recipeID) and c.learnCost + ns.PlanPrices.TRIP or 0)
    local tools = label.tools
    for _, index in ipairs(c.tools) do
        if not tools[index] then
            if tools == label.tools then
                tools = {}
                for k in pairs(label.tools) do tools[k] = true end
            end
            tools[index] = true
            fixed = fixed + ctx.Tool(index, s).cost
        end
    end
    local mats = {}
    for i, r in ipairs(c.reagents) do
        local unit, how, maker = ctx.Unit(r[1], s)
        local learn = how == "learn" and not AlreadyLearned(label, maker.recipeID)
        mats[i] = { itemID = r[1], per = r[2], avail = Avail(ctx, label, r[1]), unit = unit,
                    fee = learn and maker.fee + ns.PlanPrices.TRIP or 0, learnt = learn and maker.recipeID or nil }
    end
    local crafts = Crafts(c)
    local going = {}
    function going.Cost(e)
        local n = crafts[e] - crafts[s]
        local cost = label.cost + fixed + n * CRAFT + (e - s <= SHORT and SHORT_COST or 0)
        for _, m in ipairs(mats) do
            local short = m.per * n - m.avail
            if short > 0 then cost = cost + short * m.unit + m.fee end
        end
        return cost
    end
    function going.Label(e, cost)
        local n = crafts[e] - crafts[s]
        local used, made, learnt = {}, {}, {}
        for _, m in ipairs(mats) do
            local need = m.per * n
            used[m.itemID] = (used[m.itemID] or 0) + math.min(need, m.avail)
            if need > m.avail and m.learnt then learnt[m.learnt] = true end
        end
        if c.item then made[c.item] = n * ns.MadePer(c.recipeID) end
        return { cost = cost, parent = label, c = c, from = s, to = e, tools = tools, used = used, made = made, learnt = learnt }
    end
    return going
end

local function Start(tools) return { cost = 0, tools = tools or {} } end

local function RouteCost(ctx, segments)
    local label = Start()
    for _, seg in ipairs(segments) do
        local going = Going(ctx, label, seg.c, seg.from)
        label = going.Label(seg.to, going.Cost(seg.to))
    end
    return label.cost
end

-- One route kept per skill point, so a dearer one carrying stock or a tool a later step needs is
-- dropped: the price of keeping the search fast enough to run in game.
local function CheapestRoute(ctx, cands, skill, target, Usable, lock, tools)
    local best, first = { [skill] = Start(tools) }, skill
    if lock then
        local going = Going(ctx, best[skill], lock.c, skill)
        best[lock.to] = going.Label(lock.to, going.Cost(lock.to))
        first = lock.to
    end
    local last = first
    for s = first, target - 1 do
        local label = best[s]
        if label then
            last = s
            for _, c in ipairs(cands) do
                if Usable(c) and (c.learnAt or 0) <= s and c.grey > s then
                    local going = Going(ctx, label, c, s)
                    for e = s + 1, math.min(c.grey, target) do
                        local cost = going.Cost(e)
                        local old = best[e]
                        if not old or cost < old.cost then best[e] = going.Label(e, cost) end
                    end
                end
            end
        end
    end
    if best[target] then last = target end
    local segments = {}
    EachParent(best[last], function(l) table.insert(segments, 1, { c = l.c, from = l.from, to = l.to }) end)
    local merged = {}
    for _, seg in ipairs(segments) do
        local prev = merged[#merged]
        if prev and prev.c == seg.c then prev.to = seg.to else merged[#merged + 1] = seg end
    end
    return merged, best[last].cost, last
end

local function KeptRoute(key, skillLine)
    local mine = ns.db.planRoutes[key]
    return mine and mine[skillLine]
end

local function KeepRoute(key, skillLine, plan)
    local mine = ns.db.planRoutes[key] or {}
    ns.db.planRoutes[key] = mine
    if plan.reason or plan.reached < plan.target then
        mine[skillLine] = nil
        return
    end
    local steps = {}
    for i, s in ipairs(plan.steps) do steps[i] = { s.recipeID, s.from, s.to } end
    mine[skillLine] = { target = plan.target, steps = steps, far = plan.far }
end

local remade = {}
local function Order(steps)
    local ids = {}
    for i, s in ipairs(steps) do ids[i] = s.recipeID or s[1] or s.c.recipeID end
    return table.concat(ids, ",")
end

function Plan.Forget(key, skillLine)
    local mine = ns.db.planRoutes[key]
    local route = mine and mine[skillLine]
    remade[key .. ":" .. skillLine] = { before = route and Order(route.steps) or "" }
    if mine then mine[skillLine] = nil end
    ns.RefreshWindow()
end

function Plan.Remade(plan)
    local id = plan.key .. ":" .. plan.skillLine
    local r = remade[id]
    if not r then return nil end
    local now = Order(plan.steps)
    r.after = r.after or now
    if r.after ~= now then
        remade[id] = nil
        return nil
    end
    if r.auto then return "auto", r.saves end
    return r.before == now and "same" or "changed"
end

local function Followed(route, cands, skill, target)
    if route.target ~= target then return nil end
    local byID = {}
    for _, c in ipairs(cands) do byID[c.recipeID] = c end
    local segments = {}
    for _, s in ipairs(route.steps) do
        local c, from = byID[s[1]], math.max(s[2], skill)
        if from < s[3] then
            if not (c and c.near and (c.learnAt or 0) <= from and c.grey >= s[3]) then return nil end
            segments[#segments + 1] = { c = c, from = from, to = s[3] }
        end
    end
    local last = segments[#segments]
    if not last or last.to < target or segments[1].from ~= skill then return nil end
    return segments
end

function Plan.LearnFee(plan, step)
    if step.way then return step.way.cost, step.way.known ~= false end
    return ns.PlanReach.LearnCost(step.recipeID, step.learnFrom, plan.char)
end

local function FillSteps(plan, ctx, segments)
    local pools, Left = ctx.pools, ctx.Left
    local spare = {}
    local Use
    function Use(step, itemID, count, depth, skill)
        local left = math.min(count, spare[itemID] or 0)
        if left > 0 then
            spare[itemID], count = spare[itemID] - left, count - left
        end
        for _, pool in ipairs(pools) do
            local n = math.min(count, Left(pool, itemID))
            if n > 0 then
                pool.items[itemID] = pool.items[itemID] - n
                count = count - n
                local who = pool.who
                step.held[itemID] = step.held[itemID] or {}
                step.held[itemID][who] = (step.held[itemID][who] or 0) + n
                if depth == 1 then step.own[itemID] = (step.own[itemID] or 0) + n end
            end
        end
        if count <= 0.001 then return end
        local unit, how, maker = ctx.Unit(itemID, skill, depth)
        local make = maker and ctx.ToMake(itemID, maker, skill, depth, count) or 0
        local buy = count - make
        if make > 0.001 then
            local per = ns.MadePer(maker.recipeID)
            local crafts = math.max(1, math.ceil(make / per - 0.001))
            step.create[itemID] = (step.create[itemID] or 0) + crafts * per
            step.makers[itemID] = maker
            step.depth[itemID] = math.max(step.depth[itemID] or 0, depth)
            spare[itemID] = (spare[itemID] or 0) + crafts * per - make
            if how == "learn" and not plan.learnt[maker.recipeID] then
                plan.learnt[maker.recipeID] = true
                step.learnToMake[#step.learnToMake + 1] = maker
            end
            for _, r in ipairs(ns.Reagents(maker.recipeID, maker.skillLine)) do
                Use(step, r[1], r[2] * crafts, depth + 1, skill)
            end
        end
        if buy > 0.001 then
            if maker then unit, how = ctx.Price(itemID) end
            local b = step.buy[itemID] or { count = 0, unit = how and unit or nil, from = how }
            b.count = b.count + buy
            step.buy[itemID] = b
            if not how then ctx.noPrice[itemID] = true end
        end
    end
    local tools = {}
    for index in pairs(plan.haveTools or {}) do tools[index] = true end
    for _, seg in ipairs(segments) do
        local c = seg.c
        local step = { recipeID = c.recipeID, from = seg.from, to = seg.to, crafts = 0, held = {}, buy = {}, create = {},
                       makers = {}, depth = {}, own = {}, tools = {}, learnToMake = {}, yellow = c.yellow, grey = c.grey,
                       learned = c.learnAt == nil,
                       learn = c.learnAt and not plan.learnt[c.recipeID] and (c.learnAt > plan.skill and c.learnAt or "now") or nil }
        step.learnFrom, step.way = step.learn and c.learnFrom or nil, step.learn and c.way or nil
        if c.learnAt then plan.learnt[c.recipeID] = true end
        plan.steps[#plan.steps + 1] = step
        for _, index in ipairs(c.tools) do
            if not tools[index] then
                tools[index] = true
                local t = ctx.Tool(index, seg.from)
                if t.where ~= "bags" then step.tools[#step.tools + 1] = t end
                if t.maker then
                    step.create[t.itemID], step.makers[t.itemID] = (step.create[t.itemID] or 0) + 1, t.maker
                    step.depth[t.itemID] = 1
                    if t.how == "learn" and not plan.learnt[t.maker.recipeID] then
                        plan.learnt[t.maker.recipeID] = true
                        step.learnToMake[#step.learnToMake + 1] = t.maker
                    end
                    for _, r in ipairs(ns.Reagents(t.maker.recipeID, t.maker.skillLine)) do
                        Use(step, r[1], r[2], 2, seg.from)
                    end
                elseif not t.where then
                    local b = step.buy[t.itemID] or { count = 0, unit = t.how and t.unit or nil, from = t.how }
                    b.count = b.count + 1
                    step.buy[t.itemID] = b
                    if not t.how then ctx.noPrice[t.itemID] = true end
                end
            end
        end
        for p = seg.from, seg.to - 1 do step.crafts = step.crafts + 1 / Chance(c, p) end
        step.make = math.ceil(step.crafts - 0.001)
        for p = seg.from, seg.to - 1 do
            local crafts = step.make / step.crafts / Chance(c, p)
            for _, r in ipairs(c.reagents) do Use(step, r[1], r[2] * crafts, 1, p) end
        end
        if c.item then
            Left(pools[1], c.item)
            pools[1].items[c.item] = pools[1].items[c.item] + step.make * ns.MadePer(c.recipeID)
        end
    end
    plan.reached = segments[#segments] and segments[#segments].to or plan.skill
    for _, s in ipairs(plan.steps) do
        plan.crafts = plan.crafts + s.make
        for _, b in pairs(s.buy) do
            b.count = math.ceil(b.count - 0.001)
            if b.unit then plan.cost = plan.cost + b.unit * b.count else plan.unpriced = true end
        end
        if s.learn then
            local fee, known = Plan.LearnFee(plan, s)
            plan.cost = plan.cost + fee
            if not known then plan.noFee[#plan.noFee + 1] = s.recipeID end
        end
        for _, m in ipairs(s.learnToMake) do
            plan.cost = plan.cost + m.fee
            if not m.feeKnown then plan.noFee[#plan.noFee + 1] = m.recipeID end
        end
    end
    plan.noPrice = {}
    for itemID in pairs(ctx.noPrice) do plan.noPrice[#plan.noPrice + 1] = itemID end
    table.sort(plan.noPrice)
end

local function Near(c) return c.near end

local function NewPlan(key, char, skillLine, prof)
    return { key = key, char = char, skillLine = skillLine, name = prof.name, skill = prof.skill or 0,
             target = prof.maxSkill or 0, steps = {}, cost = 0, crafts = 0, learnt = {}, far = {}, noFee = {} }
end

local function FarOptions(plan, prof, list, priced, cands, score)
    local maps, seen = {}, {}
    local function Unseen(c)
        if c.near then return true end
        for _, m in ipairs(c.far) do if not seen[m] then return true end end
    end
    for _ = 1, FAR_OPTIONS do
        local found = false
        for _, seg in ipairs((CheapestRoute(priced, cands, plan.skill, plan.target, Unseen))) do
            for _, mapID in ipairs(seg.c.near and {} or seg.c.far) do
                if not seen[mapID] then
                    seen[mapID], found = true, true
                    maps[#maps + 1] = mapID
                end
            end
        end
        if not found then break end
    end
    table.sort(maps)
    local options = {}
    for _, mapID in ipairs(maps) do
        local segments, cost, reached = CheapestRoute(priced, cands, plan.skill, plan.target, function(c)
            if c.near then return true end
            for _, m in ipairs(c.far) do if m == mapID then return true end end
        end)
        local recipes = {}
        for _, seg in ipairs(segments) do
            if not seg.c.near then recipes[#recipes + 1] = seg.c.recipeID end
        end
        if #recipes > 0 and (reached > plan.reached or reached == plan.reached and cost < score) then
            local far = NewPlan(plan.key, plan.char, plan.skillLine, prof)
            FillSteps(far, ns.PlanPrices.New(list, plan.key, plan.char, plan.skillLine, plan.scan), segments)
            local allPriced = not (far.unpriced or plan.unpriced)
            options[#options + 1] = { mapID = mapID, recipes = recipes, reaches = far.reached, crafts = far.crafts,
                                      saves = allPriced and math.max(0, plan.cost - far.cost) or nil, rank = cost }
        end
    end
    table.sort(options, function(a, b)
        if a.reaches ~= b.reaches then return a.reaches > b.reaches end
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.mapID < b.mapID
    end)
    for i = #options, FAR_OPTIONS + 1, -1 do options[i] = nil end
    for _, o in ipairs(options) do o.rank = nil end
    return options
end

local function Begin(list, key, skillLine)
    local char = ns.db.characters[key]
    local prof
    for _, p in ipairs(char and char.professions or {}) do
        if p.skillLine == skillLine then prof = p end
    end
    if not (prof and (ns.CRAFTING[skillLine] or ns.SECONDARY[skillLine])) then return nil end
    local skill, target = prof.skill or 0, prof.maxSkill or 0
    if target <= 0 then return nil end
    local plan = NewPlan(key, char, skillLine, prof)
    plan.ways = ns.PlanReach.ItemWays(char, key, list)
    if skill >= target then
        plan.reason = "cap"
        plan.rank, plan.nextRank = ns.RANKS[target], ns.RANKS[target + 75]
        return plan
    end
    local scan = ns.GetProfessionRecipes(char, skillLine)
    if not scan then
        plan.reason = "scan"
        return plan
    end
    plan.scan = scan
    return plan, prof, Candidates(scan, skillLine, skill, target, char, plan.ways)
end

local function Prices(list, plan)
    return ns.PlanPrices.New(list, plan.key, plan.char, plan.skillLine, plan.scan)
end

local function Replan(list, plan, prof, cands, lock)
    local priced = Prices(list, plan)
    local best, score = CheapestRoute(priced, cands, plan.skill, plan.target, Near, lock)
    FillSteps(plan, Prices(list, plan), best)
    if plan.reached < plan.target then plan.reason = "none" end
    plan.far = FarOptions(plan, prof, list, priced, cands, score)
    KeepRoute(plan.key, plan.skillLine, plan)
    return plan
end

local function FollowedRoute(plan, cands)
    local route = KeptRoute(plan.key, plan.skillLine)
    return route and Followed(route, cands, plan.skill, plan.target), route
end

function Plan.Make(list, key, skillLine)
    local plan, prof, cands = Begin(list, key, skillLine)
    if not cands then return plan end
    local followed, route = FollowedRoute(plan, cands)
    if not followed then return Replan(list, plan, prof, cands) end
    FillSteps(plan, Prices(list, plan), followed)
    plan.far = route.far or {}
    return plan
end

local function Steps(segments)
    local out = {}
    for i, seg in ipairs(segments) do out[i] = seg.c.recipeID .. ":" .. seg.from .. ":" .. seg.to end
    return table.concat(out, ",")
end

function Plan.Recheck(list, key, skillLine)
    local plan, prof, cands = Begin(list, key, skillLine)
    if not cands then return false end
    local followed, route = FollowedRoute(plan, cands)
    if not followed then return false end
    local priced = Prices(list, plan)
    local best = CheapestRoute(priced, cands, plan.skill, plan.target, Near, followed[1])
    local last = best[#best]
    if not last or last.to < plan.target or Steps(best) == Steps(followed) then return false end
    local now = RouteCost(priced, followed)
    if now - RouteCost(priced, best) < math.max(SAVE_MIN, now * SAVE_SHARE) then return false end
    local before = NewPlan(key, plan.char, skillLine, prof)
    before.scan = plan.scan
    FillSteps(before, Prices(list, before), followed)
    Replan(list, plan, prof, cands, followed[1])
    local saves = not (before.unpriced or plan.unpriced) and before.cost - plan.cost or nil
    remade[key .. ":" .. skillLine] = { before = Order(route.steps), auto = true,
                                        saves = saves and saves > 0 and saves or nil }
    ns.RefreshWindow()
    return true
end

function Plan.Later(list, plan)
    if plan.later then return plan.later end
    plan.later = {}
    local char, skillLine = plan.char, plan.skillLine
    local scan = ns.GetProfessionRecipes(char, skillLine)
    if not scan or plan.reason == "scan" or plan.reason == "none" then return plan.later end
    local ctx = ns.PlanPrices.New(list, plan.key, char, skillLine, scan)
    local learnt, tools = {}, {}
    if #plan.steps > 0 then
        local byID, segments = {}, {}
        for _, c in ipairs(Candidates(scan, skillLine, plan.skill, plan.target, char, plan.ways)) do byID[c.recipeID] = c end
        for i, s in ipairs(plan.steps) do
            if not byID[s.recipeID] then return plan.later end
            segments[i] = { c = byID[s.recipeID], from = s.from, to = s.to }
            for _, index in ipairs(byID[s.recipeID].tools) do tools[index] = true end
        end
        local before = NewPlan(plan.key, char, skillLine, { name = plan.name, skill = plan.skill, maxSkill = plan.target })
        FillSteps(before, ctx, segments)
        learnt = before.learnt
    end
    local start = plan.target
    while ns.RANKS[start + 75] do
        local target = start + 75
        local cands = Candidates(scan, skillLine, start, target, char, plan.ways)
        for _, c in ipairs(cands) do
            if learnt[c.recipeID] then c.learnAt, c.learnFrom, c.way, c.learnCost, c.near = nil, nil, nil, 0, true end
        end
        local segments = CheapestRoute(ctx, cands, start, target, Near, nil, ns.Copy(tools))
        local later = NewPlan(plan.key, char, skillLine, { name = plan.name, skill = start, maxSkill = target })
        later.estimate, later.rank, later.scan = true, ns.RANKS[target], scan
        later.learnt, later.haveTools = ns.Copy(learnt), ns.Copy(tools)
        ctx.noPrice = {}
        FillSteps(later, ctx, segments)
        for _, s in ipairs(later.steps) do
            if s.learn == "now" then s.learn = start end
        end
        for _, seg in ipairs(segments) do
            for _, index in ipairs(seg.c.tools) do tools[index] = true end
        end
        if #later.steps == 0 then break end
        plan.later[#plan.later + 1] = later
        if later.reached < target then
            later.reason = "none"
            break
        end
        learnt, start = later.learnt, target
    end
    return plan.later
end

local queue, order, running, generation = {}, {}, false, 0
local RunQueue
local function Schedule(delay)
    generation = generation + 1
    local mine = generation
    C_Timer.After(delay, function() if mine == generation then RunQueue() end end)
end

function RunQueue()
    if running then return end
    if InCombatLockdown() then return Schedule(SETTLE) end
    local id = table.remove(order, 1)
    local job = id and queue[id]
    if not job then return end
    queue[id] = nil
    running = true
    xpcall(function() Plan.Recheck(job.list, job.key, job.skillLine) end, geterrorhandler())
    running = false
    if order[1] then Schedule(NEXT_CHECK) end
end

local function Later(id, list, key, skillLine)
    if not queue[id] then order[#order + 1] = id end
    queue[id] = { list = list, key = key, skillLine = skillLine }
    Schedule(SETTLE)
end

local kept = {}
function Plan.Cached(list, key, skillLine)
    local id = ("%s:%d:%d"):format(key, skillLine, #list)
    local k = kept[id]
    if not (k and k.stamp == ns.dataStamp and k.window == ns.db.window.plan) then
        k = { stamp = ns.dataStamp, window = ns.db.window.plan, plan = Plan.Make(list, key, skillLine) }
        kept[id] = k
        if k.plan and k.plan.steps[1] and not k.plan.reason then Later(id, list, key, skillLine) end
    end
    return k.plan
end

function Plan.Difficulty(step, skill)
    if skill >= step.grey then return 3 end
    if skill >= (step.yellow + step.grey) / 2 then return 2 end
    if skill >= step.yellow then return 1 end
    return 0
end

function Plan.Tracked(key, skillLine)
    for i, t in ipairs(ns.db.plans) do
        if t.key == key and t.skillLine == skillLine then return i end
    end
end

function Plan.Toggle(key, skillLine)
    local i = Plan.Tracked(key, skillLine)
    if i then table.remove(ns.db.plans, i) else table.insert(ns.db.plans, { key = key, skillLine = skillLine }) end
    ns.RefreshWindow()
end

function Plan.Untrack(i)
    table.remove(ns.db.plans, i)
    ns.RefreshWindow()
end

function Plan.AllCrafts(list)
    local out, plans = {}, {}
    for _, t in ipairs(ns.db.tracked) do out[#out + 1] = t end
    for i = #ns.db.plans, 1, -1 do
        local t = ns.db.plans[i]
        local listed = false
        for _, e in ipairs(list) do listed = listed or e.key == t.key end
        local plan = listed and Plan.Cached(list, t.key, t.skillLine)
        if plan and plan.reason == "cap" then
            table.remove(ns.db.plans, i)
        elseif plan then
            table.insert(plans, 1, { index = i, plan = plan })
        end
    end
    for _, p in ipairs(plans) do
        for _, s in ipairs(p.plan.steps) do
            out[#out + 1] = { recipe = s.recipeID, key = p.plan.key, count = s.make, plan = p.plan }
        end
    end
    return out, plans
end
