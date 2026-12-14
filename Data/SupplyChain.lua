-- SupplyChain.lua: Shopping's materials as a chain: who gathers, makes or sells each one, who
-- needs it, and what's short, for the Shopping page's Show as chain.

local _, ns = ...

local Chain = {}
ns.SupplyChain = Chain

local UI = ns.UI
local Gather = ns.Gathering
local VERB = { [182] = "picks herbs", [186] = "mines" }

local function GatherLine(itemID)
    local kind = Gather.Kind(itemID)
    if kind then return Gather.KINDS[kind], Gather.NodeSkill(itemID) end
end

local function Merged(plan)
    local out, byItem = {}, {}
    for _, row in ipairs(plan.materials) do
        if not row.recipe then
            local m = byItem[row.itemID]
            if not m then
                m = { itemID = row.itemID, name = row.name, need = 0, buy = 0, mail = 0, create = 0, needBy = {}, mails = {}, deepest = 0 }
                byItem[row.itemID] = m
                out[#out + 1] = m
            end
            m.deepest = math.max(m.deepest, row.depth or 0)
            m.need, m.buy, m.mail, m.create = m.need + row.need, m.buy + row.buy, m.mail + row.mail, m.create + row.create
            for key, n in pairs(row.needBy or {}) do m.needBy[key] = (m.needBy[key] or 0) + n end
            for _, mail in ipairs(row.mails or {}) do m.mails[#m.mails + 1] = mail end
        end
    end
    return out
end

local function UserPhrases(list, plan)
    local byKey = {}
    for _, entry in ipairs(list) do byKey[entry.key] = entry end
    local notes, phrases, tracked = {}, {}, {}
    for _, c in ipairs(plan.crafts) do
        local sp = c.skillPlan
        if sp and not notes[sp.key] then
            local name = ns.ProfessionName(sp.skillLine)
            notes[sp.key] = ("%s %d, plan to %d"):format(name, sp.skill, sp.target)
            phrases[sp.key] = ("%s's plan to %s %d"):format(UI.ShortName(byKey[sp.key]), name, sp.target)
        elseif c.track then
            tracked[c.track.key] = tracked[c.track.key] or {}
            table.insert(tracked[c.track.key], c.track)
        end
    end
    for key, crafts in pairs(tracked) do
        if not notes[key] and byKey[key] then
            local what = #crafts == 1 and ("%d %s"):format(crafts[1].count, ns.RecipeName(crafts[1].recipe))
                or UI.Count(#crafts, "tracked craft", "tracked crafts")
            notes[key] = what
            phrases[key] = ("%s's %s"):format(UI.ShortName(byKey[key]), what)
        end
    end
    for _, c in ipairs(plan.creates) do
        if not notes[c.makerKey] and byKey[c.makerKey] then
            notes[c.makerKey] = "creates " .. c.name
            phrases[c.makerKey] = ("%s to create %s"):format(UI.ShortName(byKey[c.makerKey]), c.name)
        end
    end
    return notes, phrases, byKey
end

local function Sources(m, played, holdersByLine)
    local line, skill = GatherLine(m.itemID)
    m.gatherLine, m.nodeSkill = line, skill
    local links = {}
    if line then
        m.gatherers = {}
        local closest
        for _, h in ipairs(holdersByLine[line] or {}) do
            local has = h.prof.skill or 0
            if has >= (skill or 0) then
                m.gatherers[#m.gatherers + 1] = h
                links[#links + 1] = { key = h.key, char = h.char, skillLine = line }
            elseif not closest or has > (closest.prof.skill or 0) then
                closest = h
            end
        end
        if #m.gatherers == 0 then
            m.nobody = true
            if closest then
                m.closest = { key = closest.key, char = closest.char, gap = skill - (closest.prof.skill or 0) }
                links[#links + 1] = { key = closest.key, char = closest.char, skillLine = line, could = true }
            end
        end
    end
    m.makers = {}
    local seen = {}
    for _, maker in ipairs(ns.RecipesMaking(m.itemID)) do
        for _, entry in ipairs(ns.KnownBy(maker.recipeID, maker.skillLine, played)) do
            if not seen[entry.key] then
                seen[entry.key] = true
                m.makers[#m.makers + 1] = entry
                links[#links + 1] = { key = entry.key, char = entry.char, skillLine = maker.skillLine }
            end
        end
    end
    if #links == 0 then
        if m.vendor then
            links[#links + 1] = { node = "vendor" }
        elseif #Gather.Drops(m.itemID, 1) > 0 then
            links[#links + 1] = { node = "drops" }
        elseif m.buy > 0 then
            links[#links + 1] = { node = "ah" }
        end
    end
    return links
end

local OTHER = {
    drops = { label = "Monster drops", note = "any character" },
    ah = { label = "Auction house", note = "on To buy" },
    vendor = { label = "Vendors", note = "on To buy" },
}

local STEP = { short = 1, create = 3, mail = 4, enough = 5 }

local function Ordered(nodes)
    for _, n in ipairs(nodes) do
        local sum = 0
        for _, i in ipairs(n.rows) do sum = sum + i end
        n.at = #n.rows > 0 and sum / #n.rows or math.huge
    end
    table.sort(nodes, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.id < b.id
    end)
    for i, n in ipairs(nodes) do n.index = i end
    return nodes
end

function Chain.Make(list, plan)
    local chain = { materials = Merged(plan), sources = {}, users = {} }
    local holdersByLine, played = {}, ns.Played(list)
    for _, p in ipairs(ns.ProfessionHolders(played)) do holdersByLine[p.skillLine] = p.holders end
    local notes, phrases, byKey = UserPhrases(list, plan)
    local sourceOf, userOf = {}, {}
    local bought = {}
    for _, b in ipairs(plan.buy) do bought[b.itemID] = b end

    local found = {}
    for _, m in ipairs(chain.materials) do
        if m.buy > 0 then
            m.state, m.count = "short", m.buy .. " short"
        elseif m.create > 0 then
            m.state, m.count = "create", "create " .. m.create
        elseif m.mail > 0 then
            m.state, m.count = "mail", "mail " .. m.mail
        else
            m.state, m.count = "enough", "enough"
        end
        m.have = ns.Bags.Holders(m.itemID, list)
        m.vendor = bought[m.itemID] and (bought[m.itemID].vendor or bought[m.itemID].favor) and true or false
        found[m] = Sources(m, played, holdersByLine)
        m.step = STEP[m.state] + (m.state == "short" and #(m.gatherers or {}) == 0 and 1 or 0)
    end
    table.sort(chain.materials, function(a, b)
        if a.step ~= b.step then return a.step < b.step end
        if a.state == "create" and a.deepest ~= b.deepest then return a.deepest > b.deepest end
        if a.name ~= b.name then return a.name < b.name end
        return a.itemID < b.itemID
    end)

    for i, m in ipairs(chain.materials) do
        m.links = {}
        for _, link in ipairs(found[m]) do
            local id = link.node or ("c:" .. link.key)
            local s = sourceOf[id]
            if not s then
                local other = OTHER[link.node]
                s = { id = id, key = link.key, char = link.char, label = other and other.label or UI.ShortName(link.char, link.key),
                      note = other and other.note, lines = {}, rows = {} }
                sourceOf[id] = s
                chain.sources[#chain.sources + 1] = s
            end
            if link.skillLine then s.lines[link.skillLine] = true end
            s.rows[#s.rows + 1] = i
            m.links[#m.links + 1] = { source = s, could = link.could }
        end
        m.users = {}
        local keys = {}
        for key in pairs(m.needBy) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            if byKey[key] then
                local u = userOf[key]
                if not u then
                    u = { id = key, key = key, char = byKey[key].char, label = UI.ShortName(byKey[key]), note = notes[key] or "", rows = {} }
                    userOf[key] = u
                    chain.users[#chain.users + 1] = u
                end
                u.rows[#u.rows + 1] = i
                m.users[#m.users + 1] = u
            end
        end
        m.phrases, m.byKey = phrases, byKey
    end

    for _, s in ipairs(chain.sources) do
        if not s.note then
            local parts = {}
            for _, prof in ipairs(s.char.professions or {}) do
                if s.lines[prof.skillLine] then parts[#parts + 1] = ns.ProfessionName(prof.skillLine) .. " " .. (prof.skill or 0) end
            end
            s.note = table.concat(parts, ", ")
        end
    end
    Ordered(chain.sources)
    Ordered(chain.users)
    return chain
end

local function FoldTitle(count, all)
    if all and count == 1 then return "You have enough of this material" end
    if all then return ("You have enough of all %d materials"):format(count) end
    return ("%s you have enough of"):format(UI.Count(count, "material", "materials"))
end

function Chain.Shown(chain, open, pickedItem)
    local acting = 0
    for _, m in ipairs(chain.materials) do
        if m.state ~= "enough" then acting = acting + 1 end
        if m.state == "enough" and m.itemID == pickedItem then open = true end
    end
    local enough = #chain.materials - acting
    open = open or acting == 0
    local shown = { materials = {}, sources = {}, users = {} }
    if enough > 0 then
        shown.fold = { at = acting + 1, open = open, title = FoldTitle(enough, acting == 0) }
    end
    local copyOf = {}
    local function ViewNode(list, node)
        local c = copyOf[node]
        if not c then
            c = setmetatable({ rows = {} }, { __index = node })
            copyOf[node] = c
            list[#list + 1] = c
        end
        return c
    end
    for i = 1, open and #chain.materials or acting do
        local m = chain.materials[i]
        local v = setmetatable({ links = {}, users = {} }, { __index = m })
        for _, link in ipairs(m.links) do
            local s = ViewNode(shown.sources, link.source)
            s.rows[#s.rows + 1] = i
            v.links[#v.links + 1] = { source = s, could = link.could }
        end
        for _, u in ipairs(m.users) do
            local c = ViewNode(shown.users, u)
            c.rows[#c.rows + 1] = i
            v.users[#v.users + 1] = c
        end
        shown.materials[i] = v
    end
    for _, u in ipairs(chain.users) do ViewNode(shown.users, u) end
    Ordered(shown.sources)
    Ordered(shown.users)
    return shown
end

function Chain.PaneLines(m, list)
    local lines = {}
    local function AddPaneLine(label, text, short) lines[#lines + 1] = { label = label, text = text, short = short } end
    AddPaneLine("Held by", (ns.Bags.HeldText(m.itemID, list, { sep = ", ", empty = "no one" })))
    if m.gatherLine then
        local prof = ns.ProfessionName(m.gatherLine)
        if #m.gatherers > 0 then
            local names = {}
            for _, h in ipairs(m.gatherers) do
                names[#names + 1] = ("%s (%s %d)"):format(UI.ShortName(h.char, h.key), prof, h.prof.skill or 0)
            end
            AddPaneLine("Gathered by", UI.JoinNames(names))
        elseif m.closest then
            AddPaneLine("Gathered by", "no one yet")
            AddPaneLine("Could gather", ("%s, after %s"):format(UI.ShortName(m.closest.char, m.closest.key),
                UI.Count(m.closest.gap, "more " .. prof .. " point", "more " .. prof .. " points")))
        else
            AddPaneLine("Gathered by", "no one on your account " .. VERB[m.gatherLine])
        end
        if m.nodeSkill then AddPaneLine("Skill needed", prof .. " " .. m.nodeSkill) end
    end
    if #m.makers > 0 then AddPaneLine("Made by", UI.JoinNames(UI.ShortNames(m.makers))) end
    local needed = {}
    for _, u in ipairs(m.users) do
        needed[#needed + 1] = ("%d for %s"):format(m.needBy[u.key], m.phrases[u.key] or u.label)
    end
    if #needed > 0 then AddPaneLine("Needed for", table.concat(needed, ", ")) end
    if m.buy > 0 then
        AddPaneLine("Short", ("%d, on To buy from %s"):format(m.buy, m.vendor and "vendors" or "the auction house"), true)
    end
    local mails = {}
    for _, mail in ipairs(m.mails) do
        mails[#mails + 1] = ("%s mails %d to %s"):format(UI.ShortName(m.byKey[mail.from]), mail.count, UI.ShortName(m.byKey[mail.to]))
    end
    if #mails > 0 then AddPaneLine("To mail", table.concat(mails, ", ")) end
    return lines
end

local function Readiness(char, recipeID, count)
    local ready, missing = math.huge, {}
    for _, reagent in ipairs(ns.Reagents(recipeID)) do
        local held = ns.Bags.Held(char, reagent[1])
        ready = math.min(ready, math.floor(held / reagent[2]))
        local short = reagent[2] * count - held
        if short > 0 then missing[#missing + 1] = short .. " " .. UI.ItemLabel(reagent[1]) end
    end
    if ready >= count or ready == math.huge then return "has the materials" end
    if ready > 0 then return ("has materials for %d of %d"):format(ready, count) end
    return "missing " .. UI.JoinNames(missing)
end

local function Section(sections, title, right)
    local s = { title = title, right = right, rows = {} }
    sections[#sections + 1] = s
    return s
end

local function GatherSection(sections, chain, key)
    local s, gathered, vendors = Section(sections, "Gather"), {}, 0
    for _, m in ipairs(chain.materials) do
        for _, h in ipairs(m.buy > 0 and m.gatherers or {}) do
            if h.key == key then
                gathered[m.itemID] = true
                if m.vendor then vendors = vendors + 1 end
                local zone = Gather.Zones(m.itemID)[1]
                s.rows[#s.rows + 1] = { count = m.buy, name = m.name, itemID = m.itemID, note = zone and "in " .. Gather.ZoneName(zone) or "" }
                s.gatherItem = s.gatherItem or m.itemID
            end
        end
    end
    local where = vendors == 0 and "at the auction house" or vendors == #s.rows and "from a vendor"
        or "from a vendor or the auction house"
    s.after = ("Or buy %s %s."):format(#s.rows == 1 and "it" or "them", where)
    return gathered
end

local function BuySection(sections, plan, key, gathered)
    local s, cost, priced = Section(sections, "Buy"), 0, 0
    for _, b in ipairs(plan.buy) do
        local mine = false
        for _, k in ipairs(b.forKeys) do mine = mine or k == key end
        if mine and not gathered[b.itemID] then
            local note = (b.vendor or b.favor) and "from a vendor" or "at the auction house"
            if b.buyCost then
                cost, priced = cost + b.buyCost, priced + 1
                note = UI.Money(b.buyCost) .. " " .. note
            end
            local stack = ns.VendorStacks[b.itemID]
            if b.vendor and stack and (b.buyCount or 0) > b.count then note = ("%s, sold in %ds"):format(note, stack) end
            s.rows[#s.rows + 1] = { count = b.buyCount, name = b.name, itemID = b.itemID, note = note }
        end
    end
    if priced > 1 then s.right = UI.Money(cost) .. " in all" end
end

local function MakeSection(sections, plan, key, byKey)
    local s = Section(sections, "Create")
    for _, c in ipairs(plan.creates) do
        if c.makerKey == key then
            local notes = {}
            local recipe = ns.RecipeName(c.recipeID, c.skillLine)
            if recipe and recipe ~= c.name then notes[1] = ("%s %s"):format(recipe, UI.Count(c.crafts, "time", "times")) end
            if c.toKey ~= key then notes[#notes + 1] = "for " .. UI.ShortName(byKey[c.toKey]) end
            s.rows[#s.rows + 1] = { count = c.need, name = c.name, itemID = c.itemID, note = table.concat(notes, ", ") }
        end
    end
end

local function MailSection(sections, chain, key, byKey)
    local s = Section(sections, "Mail")
    for _, m in ipairs(chain.materials) do
        for _, mail in ipairs(m.mails) do
            if mail.from == key then
                s.rows[#s.rows + 1] = { count = mail.count, name = m.name, itemID = m.itemID, note = "to " .. UI.ShortName(byKey[mail.to]) }
            end
        end
    end
end

local function CraftSection(sections, plan, key, char)
    local s = Section(sections, "Tracked crafts")
    for _, c in ipairs(plan.crafts) do
        if c.track and c.track.key == key then
            s.rows[#s.rows + 1] = { count = c.track.count, name = ns.RecipeName(c.track.recipe) or "?",
                                    note = Readiness(char, c.track.recipe, c.track.count) }
        elseif c.skillPlan and c.skillPlan.key == key then
            s.rows[#s.rows + 1] = { count = "", name = c.name, note = c.status }
        end
    end
end

function Chain.ToDo(chain, plan, list, key)
    local byKey = {}
    for _, entry in ipairs(list) do byKey[entry.key] = entry end
    local entry = byKey[key]
    if not entry then return nil end
    local skills = {}
    for _, prof in ipairs(entry.char.professions or {}) do
        if prof.kind ~= "secondary" and not ns.SECONDARY[prof.skillLine] then skills[#skills + 1] = ns.ProfessionName(prof.skillLine) .. " " .. (prof.skill or 0) end
    end
    local all = {}
    local gathered = GatherSection(all, chain, key)
    BuySection(all, plan, key, gathered)
    MakeSection(all, plan, key, byKey)
    MailSection(all, chain, key, byKey)
    CraftSection(all, plan, key, entry.char)
    local at = {}
    for i, m in ipairs(chain.materials) do at[m.itemID] = i end
    local sections = {}
    for _, s in ipairs(all) do
        if #s.rows > 0 then sections[#sections + 1] = s end
        for i, r in ipairs(s.rows) do r.at = { at[r.itemID] or math.huge, i } end
        table.sort(s.rows, function(a, b)
            if a.at[1] ~= b.at[1] then return a.at[1] < b.at[1] end
            return a.at[2] < b.at[2]
        end)
    end
    return { name = UI.ShortName(entry), skills = table.concat(skills, ", "), sections = sections,
             nothing = #sections == 0 and ("%s has nothing to do for the shopping list."):format(UI.CharName(entry.char, key)) or nil }
end

function Chain.Any(plan)
    for _, row in ipairs(plan.materials) do
        if not row.recipe then return true end
    end
    return false
end
