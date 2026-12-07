-- Requests.lua: the Requests page. What you ask your friends for, added by name, by a shift-click
-- into the box or from a recipe's right-click, each with an amount to reach or none.

local _, ns = ...

local Page = {}
ns.RequestsView = Page

local UI = ns.UI
local PAGE = UI.PAGE
local SEARCH_WIDTH = 240
local FOUND_GAP = 2
local BAR_ROOM = 16

local panel
local state = { search = "", width = 600, rowWidth = 584 }

local function Redraw() ns.RefreshWindow() end

local function RequestRowHeight(row)
    return UI.AmountRowHeight(UI.ItemLabel(row.itemID), row.note, state.rowWidth)
end

local function AskedFor(row, tooltip)
    if not row.more then return end
    UI.TipLine(tooltip, " ")
    UI.TipLine(tooltip, "Asked for", "light")
    for _, name in ipairs(ns.Requests.RecipeNames(row.itemID)) do UI.TipLine(tooltip, name) end
end

local function FillRequestRow(row, data)
    if not row.Fill then
        UI.AmountRow(row, function(self, n) ns.Requests.SetWant(self.itemID, n) end,
            function(self) ns.Requests.Remove(self.itemID) end, "Stop asking friends", "never")
        UI.ItemHover(row, function(self) return self.itemID end, "OnMouseUp", nil, AskedFor)
    end
    row.itemID, row.more = data.itemID, data.more
    row:Fill(UI.ItemIcon(data.itemID), UI.ItemLabel(data.itemID), data.note, data.have, data.want, state.rowWidth)
end

local function FoundLine(i)
    panel.found[i] = panel.found[i] or UI.LinkLine(panel)
    return panel.found[i]
end

local function ShowFound(top, width, layoutOnly)
    if not (layoutOnly and state.found) then
        state.found = state.search ~= "" and ns.Requests.Find(state.search, Redraw) or {}
    end
    local found = state.found
    local y = top
    for i, f in ipairs(found) do
        local line = FoundLine(i)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", 0, y)
        local height = line:Set(f.name, UI.Soft("Ask friends for this"), width)
        line:SetScript("OnClick", function()
            ns.Requests.Add(f.itemID)
            panel.search:SetText("")
        end)
        line:Show()
        y = y - height - FOUND_GAP
    end
    for i = #found + 1, #panel.found do panel.found[i]:Hide() end
    if state.search ~= "" and #found == 0 then
        panel.noMatch:SetText(UI.Light(("No material matches \"%s\"."):format(state.search)))
        panel.noMatch:ClearAllPoints()
        panel.noMatch:SetPoint("TOPLEFT", 4, y - 4)
        panel.noMatch:Show()
        return y - 24
    end
    panel.noMatch:Hide()
    return #found > 0 and (y - PAGE.gap) or y
end

function Page.Refresh(_, width, _, layoutOnly)
    state.width = width or state.width
    state.rowWidth = state.width - BAR_ROOM
    local rows = ns.Requests.Rows()
    local y = UI.Below(PAGE.top, PAGE.titleHeight)
    panel.search:ClearAllPoints()
    panel.search:SetPoint("TOPLEFT", 6, y)
    panel.search:SetWidth(math.min(SEARCH_WIDTH, state.width - 6))
    y = ShowFound(y - 20 - PAGE.gap, state.width, layoutOnly)
    local cols = UI.AmountRowColumns(state.rowWidth)
    panel.header:ClearAllPoints()
    panel.header:SetPoint("TOPLEFT", cols.amountLeft, y)
    panel.header:SetShown(#rows > 0)
    panel.haveHeader:ClearAllPoints()
    panel.haveHeader:SetPoint("TOPRIGHT", panel, "TOPLEFT", cols.haveRight, y)
    panel.haveHeader:SetShown(#rows > 0)
    panel.line:ClearAllPoints()
    panel.line:SetPoint("TOPLEFT", 0, y - 16)
    panel.line:SetPoint("TOPRIGHT", 0, y - 16)
    panel.line:SetShown(#rows > 0)
    panel.footer:SetWidth(state.width - 12)
    UI.PlaceList(panel.list, y - 22, math.ceil(UI.TextHeight(panel.footer:GetText(), state.width - 12) + 12))
    panel.empty:ClearAllPoints()
    panel.empty:SetPoint("TOPLEFT", 6, y - 4)
    panel.empty:SetWidth(state.width - 12)
    panel.empty:SetShown(#rows == 0)
    if layoutOnly and UI.RedrawRows(panel.list) then return end
    UI.SetRows(panel.list, rows)
end

local function TakeShiftClick(link)
    if not (panel and panel.search:HasFocus()) then return end
    local name = type(link) == "string" and link:match("|Hitem:.-|h%[(.-)%]|h")
    if name then panel.search:SetText(name) end
end

function Page.Build(parent)
    panel = UI.Page(parent, "Requests")
    panel.found = {}
    panel.share = UI.Button(panel, "Share with a friend")
    panel.share:SetPoint("TOPRIGHT", 0, PAGE.top)
    panel.share:SetScript("OnClick", function(self) UI.ShareMenu(self) end)
    panel.search = UI.SearchBox(panel, function(text)
        if text == state.search then return end
        state.search = text
        Redraw()
    end)
    if type(panel.search.Instructions) == "table" then panel.search.Instructions:SetText("Type or shift-click an item") end
    -- Blizzard's own profession search box takes shift-clicked links in this function too.
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", TakeShiftClick) end
    panel.noMatch = UI.Text(panel)
    panel.header = UI.Text(panel)
    panel.header:SetText(UI.ColorText(UI.TEXT.muted, "Stop asking at"))
    panel.haveHeader = UI.Text(panel)
    panel.haveHeader:SetText(UI.ColorText(UI.TEXT.muted, "You have"))
    panel.line = UI.Divider(panel)
    panel.list = UI.ScrollList(panel, RequestRowHeight, FillRequestRow, 2)
    panel.empty = UI.Text(panel, "GameFontHighlight")
    panel.empty:SetText(UI.Light("Nothing asked for yet. Type a material's name, shift-click an item into the box, or right-click a recipe."))
    panel.footer = UI.Text(panel)
    panel.footer:SetPoint("BOTTOMLEFT", 6, 6)
    panel.footer:SetText(UI.Light("Friends you share with see these on their item tooltips."))
    return panel
end

UI.AddPage("requests", Page)
