-- PlanParts.lua: a plan to the next rank on screen: the card beside Blizzard's window, the plan in
-- Altisan's pane (one line, or in full with what the account holds) and a step in full.

local _, ns = ...
local UI = ns.UI

UI.STEP_PAD = 3
local PAD = UI.STEP_PAD
local COUNT_WIDTH, COUNT_GAP = 30, 8

local function SideBySide(left, right, x, y, width)
    left:SetWidth(0)
    right:SetWidth(0)
    local lw, rw = left:GetStringWidth(), right:GetStringWidth()
    left:ClearAllPoints()
    right:ClearAllPoints()
    left:SetPoint("TOPLEFT", x, y)
    if lw + 10 + rw <= width then
        right:SetJustifyH("RIGHT")
        right:SetPoint("TOPRIGHT", left:GetParent(), "TOPLEFT", x + width, y)
        return math.max(left:GetStringHeight(), right:GetStringHeight())
    end
    left:SetWidth(width)
    right:SetJustifyH("LEFT")
    right:SetWidth(width - 10)
    right:SetPoint("TOPLEFT", x + 10, y - left:GetStringHeight() - 1)
    return left:GetStringHeight() + 1 + right:GetStringHeight()
end

function UI.StepRow(parent)
    local b = UI.MakeSelectable(CreateFrame("Button", nil, parent))
    b.tracked = UI.TrackedFill(b)
    b.count = UI.Text(b, "GameFontHighlightSmall", 2)
    b.count:SetJustifyH("RIGHT")
    b.text:SetFontObject("GameFontHighlightSmall")
    b.text:SetSpacing(2)
    b.text:SetWordWrap(true)
    b.range = UI.Text(b, "GameFontHighlightSmall", 2)
    b.range:SetJustifyH("RIGHT")
    b.under = UI.Text(b, "GameFontHighlightSmall", 2)
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        UI.RowTooltip(self)
        self.tip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function b:Set(spec, width)
        self.tip = spec.tip
        self:SetSelected(spec.tint == "selected", true)
        self.tracked:SetShown(spec.tint == "tracked")
        self:SetWidth(width + 2 * PAD)
        self.count:SetWidth(0)
        self.count:SetText(spec.count or "")
        local countWidth = spec.count and math.max(COUNT_WIDTH, math.ceil(self.count:GetStringWidth())) + COUNT_GAP or 0
        self.count:SetWidth(math.max(countWidth - COUNT_GAP, 1))
        self.range:SetText(spec.range or "")
        self.text:SetText(spec.row)
        local under = UI.FitPair(self.text, self.range, width - countWidth)
        self.count:ClearAllPoints()
        self.count:SetPoint("TOPLEFT", PAD, -2)
        self.text:ClearAllPoints()
        self.text:SetPoint("TOPLEFT", PAD + countWidth, -2)
        self.range:ClearAllPoints()
        local height, last = self.text:GetStringHeight() + 4, self.text
        if under then
            self.range:SetPoint("TOPLEFT", self.text, "BOTTOMLEFT", 0, -2)
            height, last = height + 2 + self.range:GetStringHeight(), self.range
        else
            self.range:SetPoint("TOPRIGHT", -PAD, -2)
        end
        self.under:SetText(spec.under or "")
        self.under:SetWidth(width - countWidth)
        self.under:ClearAllPoints()
        self.under:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
        if spec.under then height = height + 2 + self.under:GetStringHeight() end
        self:SetHeight(height)
        return height
    end
    return b
end

function UI.StepBar(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.left = UI.Text(f, "GameFontHighlightSmall")
    f.right = UI.Text(f, "GameFontHighlightSmall")
    f.right:SetJustifyH("RIGHT")
    f.holder, f.fill = UI.SkillBar(f, 100)
    f.ticks = {}
    function f:Set(spec, width)
        self.left:SetText(UI.Soft(spec.left or ""))
        self.right:SetText(UI.Gold(spec.right or ""))
        local labels = SideBySide(self.left, self.right, 0, 0, width)
        self:SetSize(width, labels + 8)
        self.holder:SetWidth(width)
        self.holder:ClearAllPoints()
        self.holder:SetPoint("TOPLEFT", 0, -(labels + 4))
        self.fill:SetMinMaxValues(0, spec.max)
        self.fill:SetValue(spec.bar)
        local ticks = type(spec.tick) == "table" and spec.tick or { spec.tick }
        for i, at in ipairs(ticks) do
            local tick = self.ticks[i]
            if not tick then
                tick = self.holder:CreateTexture(nil, "OVERLAY")
                tick:SetColorTexture(unpack(UI.C.stepEnd))
                tick:SetSize(2, 10)
                self.ticks[i] = tick
            end
            tick:ClearAllPoints()
            tick:SetPoint("CENTER", self.holder, "LEFT", width * math.min(at, spec.max) / spec.max, 0)
            tick:Show()
        end
        for i = #ticks + 1, #self.ticks do self.ticks[i]:Hide() end
        return labels + 8
    end
    return f
end

local function PlanButton(blocks, plan, gap, remake)
    local SP = ns.SkillPlan
    local tracked = SP.Tracked(plan.key, plan.skillLine) ~= nil
    local buttons = { {
        label = tracked and "Remove plan from shopping list" or "Add plan to shopping list",
        kind = tracked and "primary" or "quiet",
        onClick = function() SP.Toggle(plan.key, plan.skillLine) end,
        tip = tracked and "On the Shopping page. It shrinks as the skill goes up and leaves at the target. A click takes it off now."
            or ("Puts every step's materials on the Shopping page: who can mail what to %s, what to make first and what to buy.")
                :format(UI.CharName(plan.char, plan.key)),
    } }
    if remake then
        buttons[2] = { label = "Make a new plan", onClick = function() SP.Forget(plan.key, plan.skillLine) end,
                       tip = "Replaces this plan with one from your skill and what your characters hold now." }
    end
    blocks:Buttons(buttons, gap)
end

local function RemadeText(blocks, plan)
    local remade = ns.SkillPlan.RemadeLine(plan)
    if remade then blocks:Text(UI.ColorText(UI.TEXT.muted, remade), 6) end
end

local function Flags(plan)
    local learns, odds = false, false
    for _, step in ipairs(plan.steps) do
        learns = learns or step.learn ~= nil
        odds = odds or step.to > step.yellow
    end
    return learns, odds
end

local function LearnHint(plan)
    local from = {}
    for _, step in ipairs(plan.steps) do
        if step.learn then from[step.learnFrom or "trainer"] = true end
    end
    if from.vendor and from.trainer then return "Tinted: learn or buy the recipe when you get there." end
    if from.vendor then return "Tinted: buy the recipe from a vendor when you get there." end
    return "Tinted: learn it from a trainer when you get there."
end

local function OddsNote(blocks)
    blocks:Text(UI.ColorText(UI.TEXT.muted, "Counts are averages: yellow and green don't always give a point."), 6)
end

local function RankLineBlocks(blocks, plan, color, redraw, before, expanded)
    local n = ns.SkillPlan.NextRank(plan)
    local line = n.book and ("Buy and use %s%s."):format(UI.ItemLabel(n.book, redraw), n.price and (", " .. UI.Money(n.price)) or "")
        or ("Learn %s %s from a %s."):format(ns.RANKS[plan.target + 75], plan.name, n.from)
    blocks:Text(color((before or "") .. line), 4)
    local places = n.places
    if expanded == nil then places = { unpack(places, 1, math.min(#places, UI.SHOWN_PLACES)) } end
    if #places > 0 then blocks[#blocks + 1] = { places = places, total = #places, expanded = expanded, gap = 4 } end
end

local function RankBlocks(blocks, plan, color, redraw, expanded)
    RankLineBlocks(blocks, plan, color, redraw, ("%d is the most %s allows. "):format(plan.target, plan.rank), expanded)
end

local function AtRankBlocks(blocks, plan, redraw, expanded)
    if not ns.RANKS[plan.target + 75] then return end
    blocks:Heading(ns.SkillPlan.RankWhen(plan))
    RankLineBlocks(blocks, plan, UI.Light, redraw, nil, expanded)
end

local function NothingLine(at)
    return ("Nothing you know or can learn or buy gives skill at %d."):format(at)
end

local function MaterialLines(blocks, plan, steps, redraw)
    for i, e in ipairs(ns.SkillPlan.HaveNeed(plan, steps)) do
        blocks:Pair(("%d / %d %s"):format(e.have, e.need, UI.ItemLabel(e.itemID, redraw)), "", i == 1 and 4 or 2, e.itemID)
    end
end

local function BeforeStartBlocks(blocks, plan, redraw)
    local lines = ns.SkillPlan.BeforeStart(plan, redraw)
    if #lines == 0 then return false end
    blocks:Heading("Before you start")
    for i, l in ipairs(lines) do blocks:Pair(l[1], UI.Soft(l[2]), i == 1 and 4 or 2, l[3]) end
    return true
end

local function PlanToDoBlocks(blocks, plan, redraw, before, steps)
    local groups = ns.SkillPlan.ToDo(plan, redraw, steps)
    if #groups == 0 and not before and not steps then blocks:Text(UI.ColorText(UI.TEXT.green, ns.SkillPlan.READY_LINE), 10) end
    for _, g in ipairs(groups) do
        blocks:Heading(g.label)
        for i, l in ipairs(g.lines) do blocks:Pair(l[1], "", i == 1 and 4 or 2, l[2]) end
    end
end

local function FarBlocks(blocks, plan)
    local SP = ns.SkillPlan
    local far = plan.far or {}
    if #far > 0 then
        blocks:Heading("Farther away", #far == 1 and SP.FarSaves(far[1]) or nil)
        for i, o in ipairs(far) do
            local saves = #far > 1 and SP.FarSaves(o)
            blocks:Text(UI.Light(SP.FarLine(plan, o) .. (saves and (" " .. saves:gsub("^%l", string.upper) .. ".") or "")),
                        i == 1 and 4 or 8)
            blocks:Buttons({ { label = ("Plan with %s"):format(SP.PlaceName(o.mapID)), tip = SP.FarTip(plan, o),
                               onClick = function() ns.PlanReach.Add(plan.key, o.mapID) end } }, 6)
        end
    end
    for i, mapID in ipairs(SP.AddedPlaces(plan)) do
        blocks:Removable(UI.Soft(SP.AddedLine(plan, mapID)), function() ns.PlanReach.Remove(plan.key, mapID) end,
                         function() return SP.RemoveTip(plan, mapID) end, i == 1 and 8 or 4)
    end
end

local function NoPriceText(blocks, plan)
    local line = ns.SkillPlan.NoPriceLine(plan)
    if line then blocks:Text(UI.ColorText(UI.TEXT.muted, line), 6) end
end

function UI.PlanCardBlocks(blocks, plan, opts)
    local SP = ns.SkillPlan
    local corner = opts.corner and UI.ColorText(UI.TEXT.muted, opts.corner)
    if plan.reason == "cap" then
        if not plan.nextRank then return end
        blocks[#blocks + 1] = { text = UI.Gold(("%s to %d"):format(plan.name, plan.target + 75)), font = "GameFontNormal",
                                right = corner, gap = 0 }
        RankBlocks(blocks, plan, UI.Light, opts.redraw)
        return
    end
    if plan.reason == "scan" or #plan.steps == 0 then return end
    local open = {
        label = "Open plan in Altisan", onClick = opts.onOpen,
        tip = "What your characters hold of each material, where to learn each recipe, and Add plan to shopping list.",
    }
    blocks:Fold(UI.Gold(("%s to %d"):format(plan.name, plan.target)), corner, not opts.folded, opts.onFold)
    if opts.folded then
        local first = plan.steps[1]
        blocks:Text(UI.Light(("%s. Next: %d × %s."):format(SP.Size(plan), first.make,
            ns.RecipeName(first.recipeID, plan.skillLine) or "?")), 4)
        blocks:Buttons({ open }, 8)
        return
    end
    blocks:Heading("Make", UI.Count(plan.crafts, "craft", "crafts"))
    local learns, odds = Flags(plan)
    for _, step in ipairs(plan.steps) do
        local count, _, levels, range = SP.RowParts(step)
        local name = ns.RecipeName(step.recipeID, plan.skillLine) or "?"
        local hint = opts.rowHint and opts.rowHint(step)
        blocks:Row(count, UI.Light(name), range, opts.onStep and function() opts.onStep(step) end,
                   step.learn and "selected" or nil, function(tip)
                UI.TipLine(tip, SP.StepLine(plan, step, name), "white", true)
                UI.TipLine(tip, SP.LevelsLine(step), "light")
                if step.learn then
                    UI.TipLine(tip, step.learnFrom == "vendor" and "Buy the recipe from a vendor first."
                        or "Learn it from a trainer first.", "light")
                end
                if hint then UI.TipLine(tip, hint, "light") end
            end, levels)
    end
    if learns then blocks:Text(UI.ColorText(UI.TEXT.muted, LearnHint(plan)), 4) end
    PlanToDoBlocks(blocks, plan, opts.redraw, BeforeStartBlocks(blocks, plan, opts.redraw))
    FarBlocks(blocks, plan)
    if odds then OddsNote(blocks) end
    if ns.SkillPlan.Remade(plan) == "auto" then RemadeText(blocks, plan) end
    blocks:Buttons({ open }, 8)
end

function UI.PlanSummaryBlocks(blocks, plan, opts)
    local SP = ns.SkillPlan
    if plan.reason == "scan" then return end
    if plan.reason == "cap" then
        if not plan.nextRank then return end
        blocks:Heading(("Plan to %d"):format(plan.target + 75))
        RankBlocks(blocks, plan, UI.Soft, nil, opts.allPlaces == true)
        if #(opts.later or {}) > 0 then
            blocks:Buttons({ { label = "Show plan", onClick = opts.onShow,
                tip = ("An estimate of what %s %s takes."):format(plan.nextRank, plan.name) } }, 8)
        end
        return
    end
    if #plan.steps == 0 then
        blocks:Heading(("Plan to %d"):format(plan.target))
        blocks:Text(UI.Soft(NothingLine(plan.skill)), 4)
        return
    end
    local first = plan.steps[1]
    blocks:Heading(("Plan to %d"):format(plan.target), SP.Size(plan))
    blocks:Text(UI.Light(("Next: %d × %s, %d to %d."):format(first.make, ns.RecipeName(first.recipeID, plan.skillLine) or "?",
        first.from, first.to)), 4)
    blocks:Buttons({ { label = "Show plan", onClick = opts.onShow,
        tip = "The plan's steps in place of the recipe list, with what your characters hold and where to learn each recipe." } }, 8)
end

local function LearnBlocks(blocks, plan, heading)
    blocks:Heading(heading)
    local first = true
    for _, step in ipairs(plan.steps) do
        if step.learn then
            local from, when = ns.SkillPlan.LearnCells(plan, step)
            blocks:Cells(ns.RecipeName(step.recipeID, plan.skillLine) or "?", from, when, first and 4 or 2)
            first = false
        end
    end
end

local function LaterMaterialBlocks(blocks, later, redraw)
    for _, l in ipairs(later or {}) do
        blocks:Heading(("Materials for the plan to %d"):format(l.target), "have / need")
        MaterialLines(blocks, l, l.steps, redraw)
        if Flags(l) then LearnBlocks(blocks, l, ("Recipes to learn for the plan to %d"):format(l.target)) end
    end
end

function UI.PlanPaneBlocks(blocks, plan, opts)
    if plan.reason == "cap" then
        blocks:Text(UI.Gold(("Plan to %d"):format(plan.target + 75)), 0, "GameFontNormalLarge")
        RankBlocks(blocks, plan, UI.Light, opts.redraw, opts.allPlaces == true)
        LaterMaterialBlocks(blocks, opts.later, opts.redraw)
        return
    end
    local ticks = {}
    for i, step in ipairs(plan.steps) do ticks[i] = step.to end
    blocks:Text(UI.Gold(("Plan to %d"):format(plan.target)), 0, "GameFontNormalLarge")
    blocks:Bar(plan.skill, plan.target, ticks, ("%s %d / %d"):format(plan.name, plan.skill, plan.target))
    local before = BeforeStartBlocks(blocks, plan, opts.redraw)
    blocks:Heading(#plan.steps == 1 and "Materials" or ("Materials for all %d steps"):format(#plan.steps), "have / need")
    MaterialLines(blocks, plan, plan.steps, opts.redraw)
    PlanToDoBlocks(blocks, plan, opts.redraw, before)
    NoPriceText(blocks, plan)
    local learns, odds = Flags(plan)
    if learns then LearnBlocks(blocks, plan, "Recipes to learn") end
    FarBlocks(blocks, plan)
    if plan.reason == "none" then blocks:Text(UI.Soft(NothingLine(plan.steps[#plan.steps].to)), 6) end
    AtRankBlocks(blocks, plan, opts.redraw, opts.allPlaces == true)
    LaterMaterialBlocks(blocks, opts.later, opts.redraw)
    PlanButton(blocks, plan, 12, true)
    RemadeText(blocks, plan)
    if odds then OddsNote(blocks) end
end

function UI.StepViewBlocks(blocks, plan, i, opts)
    local SP, step = ns.SkillPlan, plan.steps[i]
    local recipe = ns.db.recipes[step.recipeID] or {}
    blocks:Buttons({ { label = "Back to the plan", onClick = opts.onBack } }, nil,
                   plan.estimate and UI.ColorText(UI.TEXT.muted, SP.EstimateLabel(plan)) or nil)
    blocks:Text(("|T%s:20:20|t %s"):format(recipe.icon or UI.NO_ICON, ns.RecipeName(step.recipeID, plan.skillLine) or "?"), 12,
                "GameFontHighlightLarge")
    if plan.estimate then
        blocks:Text(SP.StepLine(plan, step, "it"), 4)
    else
        blocks:Text(SP.StepLine(plan, step, "it") .. " " .. SP.StepWhen(plan, i), 4)
        blocks:Bar(plan.skill, plan.target, step.to, ("%s %d / %d"):format(plan.name, plan.skill, plan.target),
                   ("this step ends at %d"):format(step.to))
    end
    blocks:Text(UI.Light(SP.OddsLine(step)), 6)
    if step.learn then
        blocks:Heading(step.learn == "now" and "Learn it first" or ("Learn it at %d"):format(step.learn), SP.LearnNote(step, plan.char))
        if opts.places and #opts.places[1] > 0 then
            blocks[#blocks + 1] = { places = opts.places[1], total = opts.places[2], expanded = opts.places[3], gap = 4 }
        end
    end
    blocks:Heading("This step needs", "have / need")
    MaterialLines(blocks, plan, { step }, opts.redraw)
    if plan.estimate then
        blocks:Text(UI.ColorText(UI.TEXT.muted, SP.EstimateLine(plan) .. " What to mail, buy and make shows when you train this rank."), 6)
    else
        PlanToDoBlocks(blocks, plan, opts.redraw, nil, { step })
        PlanButton(blocks, plan, 12)
    end
    blocks:Text(UI.ColorText(UI.TEXT.muted, "Shift-click an item to link it or search the auction house."), 6)
end
