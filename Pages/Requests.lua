-- Requests.lua: the Requests page. Yours: what you ask your friends for, added by name, by a
-- shift-click into the box or from a recipe's right-click, each with an amount to reach or none.
-- Friends: what they ask for that your characters can mail them, with who to mail it to.

local _, ns = ...

local Page = {}
ns.RequestsView = Page

local UI = ns.UI
local PAGE = UI.PAGE
local SEARCH_WIDTH = 240
local FOUND_GAP = 2
local BAR_ROOM = 16
local ROW = { pad = 8, icon = 24, gap = 10, num = 60, min = 36 }
local HINTS = { yours = "Type or shift-click an item", friends = "Item or name" }

local panel
local state = { tab = "yours", search = { yours = "", friends = "" }, width = 600, rowWidth = 584, listWidth = 400 }

local function Redraw() ns.RefreshWindow() end
local function Search() return state.search[state.tab] end

local function WhoText(row)
    return row.mailTo and UI.ShortName(row.mailTo) or nil
end

local function RequestRowHeight(row)
    return UI.AmountRowHeight(UI.ItemLabel(row.itemID), row.note, state.rowWidth, WhoText(row))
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
    row:Fill(UI.ItemIcon(data.itemID), UI.ItemLabel(data.itemID), data.note, data.have, data.want, state.rowWidth, WhoText(data))
end

local function ItemColumnWidth() return state.listWidth - 2 * ROW.pad - 2 * (ROW.num + ROW.gap) end
local function RowLabel(itemID) return UI.ItemIconLabel(itemID, ROW.icon, "  ", Redraw) end

local function FriendRowHeight(data)
    return math.max(ROW.min, math.ceil(UI.TextHeight(RowLabel(data.itemID), ItemColumnWidth(), "GameFontHighlight") + 12))
end

local function FillFriendRow(row, data)
    if not row.made then
        row.made = true
        row.picked = UI.PickedTint(row)
        row.name = UI.Text(row, "GameFontHighlight")
        row.name:SetPoint("LEFT", ROW.pad, 0)
        row.asking = UI.Text(row, "GameFontHighlight")
        row.asking:SetJustifyH("RIGHT")
        row.asking:SetWidth(ROW.num)
        row.asking:SetPoint("RIGHT", -ROW.pad, 0)
        row.have = UI.Text(row, "GameFontHighlight")
        row.have:SetJustifyH("RIGHT")
        row.have:SetWidth(ROW.num)
        row.have:SetPoint("RIGHT", row.asking, "LEFT", -ROW.gap, 0)
        row:SetScript("OnClick", function(self)
            state.picked = state.picked ~= self.itemID and self.itemID or nil
            Redraw()
        end)
        UI.ItemHover(row, function(self) return self.itemID end)
    end
    row.itemID = data.itemID
    row.picked:SetShown(data.itemID == state.picked)
    row.name:SetWidth(ItemColumnWidth())
    row.name:SetText(RowLabel(data.itemID))
    row.have:SetText(data.have == 0 and UI.ColorText(UI.TEXT.muted, "0") or data.have)
    row.asking:SetText(#data.askers)
end

local function CharacterName(a) return UI.ShortName({ name = a.name, class = a.class }) end
local function AskerName(a) return a.tag and UI.ColorText(UI.TEXT.battleNet, a.tag) or CharacterName(a) end

local function AskersPane(item)
    local blocks = UI.Blocks()
    if not item then
        blocks:Text(UI.Light("Click an item to see who asks for it and who to mail it to."))
        return blocks
    end
    blocks:Text(UI.ItemIconLabel(item.itemID, 20, "  ", Redraw), 0, "GameFontHighlightLarge")
    blocks:Heading(item.have > 0 and ("You have " .. item.have) or "You have none")
    if item.have > 0 then blocks:Text(ns.Bags.HeldText(item.itemID, item.senders, { max = 99, sep = "\n" }), 4) end
    local muted = UI.TEXT.muted
    blocks:Cells(UI.Gold(UI.Count(#item.askers, "friend asks", "friends ask") .. " for it"),
        UI.ColorText(muted, "How many"), UI.ColorText(muted, "Mail to"), 14)
    for _, a in ipairs(item.askers) do
        local amount = a.need > 0 and tostring(a.need) or UI.Light("any")
        local to = a.to and UI.ShortName({ name = a.to.name, class = a.to.class }) or CharacterName(a)
        blocks:Cells(AskerName(a), amount, to, 4)
    end
    return blocks
end

local function FoundLine(i)
    panel.found[i] = panel.found[i] or UI.LinkLine(panel)
    return panel.found[i]
end

local function HideFound()
    for _, line in ipairs(panel.found) do line:Hide() end
    panel.noMatch:Hide()
end

local function ShowFound(top, width, layoutOnly)
    if not (layoutOnly and state.found) then
        state.found = Search() ~= "" and ns.Requests.Find(Search(), Redraw) or {}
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
    if Search() ~= "" and #found == 0 then
        local text = UI.Light(("No crafting material matches \"%s\". You can ask friends only for materials a recipe uses."):format(Search()))
        local textWidth = width - 8
        panel.noMatch:SetText(text)
        panel.noMatch:SetWidth(textWidth)
        panel.noMatch:ClearAllPoints()
        panel.noMatch:SetPoint("TOPLEFT", 4, y - 4)
        panel.noMatch:Show()
        return y - math.ceil(UI.TextHeight(text, textWidth, "GameFontHighlightSmall", 3)) - 12
    end
    panel.noMatch:Hide()
    return #found > 0 and (y - PAGE.gap) or y
end

local function ShowYours(y, layoutOnly)
    local rows = ns.Requests.Rows()
    y = ShowFound(y, state.width, layoutOnly)
    local cols = UI.AmountRowColumns(state.rowWidth, true)
    local any = #rows > 0
    panel.header:ClearAllPoints()
    panel.header:SetPoint("TOPLEFT", cols.amountLeft, y)
    panel.haveHeader:ClearAllPoints()
    panel.haveHeader:SetPoint("TOPRIGHT", panel, "TOPLEFT", cols.haveRight, y)
    panel.whoHeader:ClearAllPoints()
    panel.whoHeader:SetPoint("TOPLEFT", cols.whoLeft, y)
    for _, region in ipairs({ panel.header, panel.haveHeader, panel.whoHeader, panel.line }) do region:SetShown(any) end
    panel.line:ClearAllPoints()
    panel.line:SetPoint("TOPLEFT", 0, y - 16)
    panel.line:SetPoint("TOPRIGHT", 0, y - 16)
    panel.footer:SetWidth(state.width - 12)
    panel.footer:Show()
    UI.PlaceList(panel.list, y - 22, math.ceil(UI.TextHeight(panel.footer:GetText(), state.width - 12) + 12))
    panel.empty:ClearAllPoints()
    panel.empty:SetPoint("TOPLEFT", 6, y - 4)
    panel.empty:SetWidth(state.width - 12)
    panel.empty:SetText(UI.Light("Nothing asked for yet. Type a material's name, shift-click an item into the box, or right-click a recipe."))
    panel.empty:SetShown(not any)
    if layoutOnly and UI.RedrawRows(panel.list) then return end
    UI.SetRows(panel.list, rows)
end

local function EmptyFriendsText(items)
    if #items > 0 then return nil end
    if Search() ~= "" then return ("Nothing your friends ask for matches \"%s\"."):format(Search()) end
    local names = ns.Requests.SharingNames()
    if #names == 0 then return "No friends share requests with you yet. Share with a friend to start." end
    local why = ns.Requests.FriendsAskAny() and "What they ask for goes to characters on another ruleset or faction."
        or "They aren't asking for anything right now."
    return ("%s %s with you. %s"):format(UI.JoinNames(names), UI.Plural(#names, "shares", "share"), why)
end

local function ShowFriends(list, all, y, layoutOnly)
    HideFound()
    local items = Search() == "" and all or ns.Requests.FriendItems(list, Search(), Redraw)
    local picked
    for _, item in ipairs(items) do
        if item.itemID == state.picked then picked = item end
    end
    if not picked then state.picked = nil end
    state.listWidth = state.width - PAGE.paneWidth - PAGE.paneGap - BAR_ROOM
    local empty = EmptyFriendsText(items)
    local box = panel.friendList.box
    panel.askingHeader:ClearAllPoints()
    panel.askingHeader:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -ROW.pad, 10)
    panel.fHaveHeader:ClearAllPoints()
    panel.fHaveHeader:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -(ROW.pad + ROW.num + ROW.gap), 10)
    panel.fLine:ClearAllPoints()
    panel.fLine:SetPoint("TOPLEFT", 0, y - 16)
    panel.fLine:SetPoint("TOPRIGHT", -(PAGE.paneWidth + PAGE.paneGap), y - 16)
    for _, region in ipairs({ panel.askingHeader, panel.fHaveHeader, panel.fLine }) do region:SetShown(empty == nil) end
    UI.PlaceList(panel.friendList, y - 22, 4, PAGE.paneWidth + PAGE.paneGap)
    panel.pane:ClearAllPoints()
    panel.pane:SetPoint("TOPRIGHT", 0, y)
    panel.pane:SetPoint("BOTTOMRIGHT", 0, 4)
    panel.empty:ClearAllPoints()
    panel.empty:SetPoint("TOPLEFT", 6, y - 4)
    panel.empty:SetWidth(state.listWidth)
    panel.empty:SetText(UI.Light(empty or ""))
    panel.empty:SetShown(empty ~= nil)
    panel.pane:SetBlocks(AskersPane(picked), layoutOnly)
    if layoutOnly and UI.RedrawRows(panel.friendList) then return end
    UI.SetRows(panel.friendList, items)
end

local function SetTab(tab)
    if tab == state.tab then return end
    state.tab = tab
    panel.search:SetText(state.search[tab])
    if type(panel.search.Instructions) == "table" then panel.search.Instructions:SetText(HINTS[tab]) end
    Redraw()
end

function Page.Refresh(list, width, _, layoutOnly)
    state.width = width or state.width
    state.rowWidth = state.width - BAR_ROOM
    local yours = state.tab == "yours"
    local y = UI.Below(PAGE.top, PAGE.titleHeight)
    local friendItems = ns.Requests.FriendItems(list or {}, "", Redraw)
    panel.tabs:Set({
        { key = "yours", label = "Yours " .. UI.Soft(#ns.Requests.Rows()) },
        { key = "friends", label = "Friends " .. UI.Soft(#friendItems) },
    }, state.tab, 0, y)
    y = UI.Below(y, PAGE.tabHeight)
    panel.search:ClearAllPoints()
    panel.search:SetPoint("TOPLEFT", 6, y)
    panel.search:SetWidth(math.min(SEARCH_WIDTH, state.width - 6))
    y = y - 20 - PAGE.gap
    for _, region in ipairs({ panel.header, panel.haveHeader, panel.whoHeader, panel.line, panel.footer }) do region:SetShown(yours) end
    panel.list.box:SetShown(yours)
    panel.list.bar:SetShown(yours)
    for _, region in ipairs({ panel.askingHeader, panel.fHaveHeader, panel.fLine, panel.pane }) do region:SetShown(not yours) end
    panel.friendList.box:SetShown(not yours)
    panel.friendList.bar:SetShown(not yours)
    if yours then ShowYours(y, layoutOnly) else ShowFriends(list or {}, friendItems, y, layoutOnly) end
end

local function TakeShiftClick(link)
    if not (panel and panel.search:HasFocus()) then return end
    local name = type(link) == "string" and link:match("|Hitem:.-|h%[(.-)%]|h")
    if name then panel.search:SetText(name) end
end

local function MutedHeader(text)
    local header = UI.Text(panel)
    header:SetText(UI.ColorText(UI.TEXT.muted, text))
    return header
end

function Page.Build(parent)
    panel = UI.Page(parent, "Requests")
    panel.found = {}
    panel.share = UI.Button(panel, "Share with a friend")
    panel.share:SetPoint("TOPRIGHT", 0, PAGE.top)
    panel.share:SetScript("OnClick", function(self) UI.ShareMenu(self) end)
    panel.tabs = UI.Tabs(panel, SetTab)
    panel.search = UI.SearchBox(panel, function(text)
        if text == state.search[state.tab] then return end
        state.search[state.tab], state.picked = text, nil
        Redraw()
    end)
    if type(panel.search.Instructions) == "table" then panel.search.Instructions:SetText(HINTS.yours) end
    -- Blizzard's own profession search box takes shift-clicked links in this function too.
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", TakeShiftClick) end
    panel.noMatch = UI.Text(panel)
    panel.header = MutedHeader("Stop asking at")
    panel.haveHeader = MutedHeader("You have")
    panel.whoHeader = MutedHeader("Mail to")
    panel.line = UI.Divider(panel)
    panel.list = UI.ScrollList(panel, RequestRowHeight, FillRequestRow, 2)
    panel.askingHeader = MutedHeader("Asking")
    panel.fHaveHeader = MutedHeader("You have")
    panel.fLine = UI.Divider(panel)
    panel.friendList = UI.ScrollList(panel, FriendRowHeight, FillFriendRow, 2)
    panel.pane = UI.BlockPane(panel, PAGE.paneWidth)
    panel.empty = UI.Text(panel, "GameFontHighlight")
    panel.footer = UI.Text(panel)
    panel.footer:SetPoint("BOTTOMLEFT", 6, 6)
    panel.footer:SetText(UI.Light("Friends you share with see these on their item tooltips."))
    return panel
end

UI.AddPage("requests", Page)
