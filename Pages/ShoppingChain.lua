-- ShoppingChain.lua: Shopping's materials shown as a chain in the Materials card, between the
-- characters who gather or make them and those who use them, and the pane beside it for the
-- picked material or character.

local _, ns = ...

local ShopChain = {}
ns.ShoppingChain = ShopChain

local UI = ns.UI
local TEXT = UI.TEXT
local Color = UI.ColorText

local CARD_INSET, CARD_TOP = 2, 36
local parts, Redraw
local last = {}

function ShopChain.Fits(cardWidth)
    return cardWidth - 2 * CARD_INSET - UI.ScrollPaneWidth(0) >= UI.ChainMinWidth()
end

local function OnChain(chain, key)
    for _, side in ipairs({ chain.sources, chain.users }) do
        for _, node in ipairs(side) do
            if node.key == key then return true end
        end
    end
    return false
end

local function Picked(chain)
    local pick = last.pick or {}
    if pick.key and OnChain(chain, pick.key) then return { key = pick.key } end
    for _, m in ipairs(chain.materials) do
        if m.itemID == pick.item then return { item = m.itemID }, m end
    end
    return {}
end

local function PickInChain(kind, id)
    local was = last.pick or {}
    if kind == nil and next(was) == nil then return end
    last.pick = (kind == nil or was[kind] == id) and {} or { [kind] = id }
    Redraw()
end

local function PaneBlocks(m)
    local blocks = UI.Blocks()
    blocks:Text(UI.ItemIconLabel(m.itemID, 20, " "), 0, "GameFontHighlightLarge")
    blocks:Text(Color(m.state == "short" and TEXT.amber or TEXT.light, ("have %d of %d"):format(m.have, m.need)), 4)
    for _, line in ipairs(ns.SupplyChain.PaneLines(m, last.list)) do
        blocks:Fact(line.label, line.short and Color(TEXT.amber, line.text) or line.text)
    end
    if m.gatherLine then
        blocks:Buttons({ { label = "Show in Gathering", onClick = function() ns.ShowSection("gathering", m.itemID) end } }, 12)
    end
    return blocks
end

local function ToDoBlocks(blocks, todo, gap, skills)
    blocks:Text(todo.name, gap, "GameFontHighlightLarge")
    if skills and todo.skills ~= "" then blocks:Text(Color(TEXT.muted, todo.skills), 4) end
    if todo.nothing then blocks:Text(Color(TEXT.muted, todo.nothing), 12) end
    local onChain = {}
    for _, m in ipairs(last.chain.materials) do onChain[m.itemID] = true end
    for _, s in ipairs(todo.sections) do
        blocks:Heading(s.title, s.right)
        for _, r in ipairs(s.rows) do
            local itemID = r.itemID
            local name = r.count ~= "" and r.count .. " " .. r.name or r.name
            blocks:Row(nil, UI.Light(name), r.note and UI.Soft(r.note), itemID and function()
                if not UI.ItemClick(itemID) and onChain[itemID] then PickInChain("item", itemID) end
            end, nil, itemID and function(tip) tip:SetItemByID(itemID) end)
        end
        if s.after then blocks:Text(Color(TEXT.muted, s.after), 4) end
        if s.gatherItem then
            blocks:Buttons({ { label = "Show in Gathering", onClick = function() ns.ShowSection("gathering", s.gatherItem) end } }, 8)
        end
    end
end

local function AllBlocks(chain)
    local blocks = UI.Blocks()
    blocks:Text(Color(TEXT.muted, "Click a character or a material to see only that one. Click it again, or an empty spot, to see everyone."), 0)
    local any = false
    for _, entry in ipairs(last.list) do
        local todo = OnChain(chain, entry.key) and ns.SupplyChain.ToDo(chain, last.plan, last.list, entry.key)
        if todo and #todo.sections > 0 then
            ToDoBlocks(blocks, todo, any and 24 or 12)
            any = true
        end
    end
    if not any then blocks:Text(Color(TEXT.muted, "Nothing to do for the shopping list."), 12) end
    return blocks
end

local function ToggleEnough()
    local open = not last.shown.fold.open
    ns.db.window.chainEnoughOpen = open
    local _, m = Picked(last.chain)
    if not open and m and m.state == "enough" then last.pick = {} end
    Redraw(true)
end

function Redraw(keepScroll)
    local chain = last.chain
    local pick, m = Picked(chain)
    last.pick = pick
    local shown = ns.SupplyChain.Shown(chain, ns.db.window.chainEnoughOpen, pick.item)
    last.shown = shown
    parts.chainPane:Fit(parts.view:Set(shown, parts.chainPane.width, pick), true)
    if pick.key then
        local blocks = UI.Blocks()
        ToDoBlocks(blocks, ns.SupplyChain.ToDo(chain, last.plan, last.list, pick.key), 0, true)
        parts.pane:SetBlocks(blocks, keepScroll)
    elseif m then
        parts.pane:SetBlocks(PaneBlocks(m), keepScroll)
    else
        parts.pane:SetBlocks(AllBlocks(chain), keepScroll)
    end
end

function ShopChain.Refresh(list, plan, cardWidth, layoutOnly)
    last.list = list
    last.chain = UI.Data("shoppingChain", layoutOnly and last.plan == plan, function() return ns.SupplyChain.Make(list, plan) end)
    last.plan = plan
    parts.chainPane:SetPaneWidth(cardWidth - 2 * CARD_INSET)
    Redraw(true)
end

function ShopChain.SetShown(shown)
    parts.chainPane:SetShown(shown)
    parts.pane:SetShown(shown)
end

function ShopChain.Build(page, card, paneWidth)
    parts = {}
    parts.chainPane = UI.ScrollPane(card, 600, nil, true)
    parts.chainPane:SetPoint("TOPLEFT", CARD_INSET, -CARD_TOP)
    parts.chainPane:SetPoint("BOTTOMLEFT", CARD_INSET, CARD_INSET)
    parts.view = UI.ChainView(parts.chainPane.content, PickInChain, ToggleEnough)
    parts.view:SetPoint("TOPLEFT")
    parts.pane = UI.BlockPane(page, paneWidth)
    parts.pane:SetPoint("TOPRIGHT", 0, UI.PAGE.top)
    parts.pane:SetPoint("BOTTOMRIGHT", 0, 0)
end
