-- Chain.lua: curves drawn as short lines (UI.ChainLines) and the chain view built with them: who
-- a material comes from, the material rows, who uses it, and the legend (UI.ChainView).

local _, ns = ...
local UI = ns.UI
local C = UI.C

local ROW_MIN, ROW_GAP, ROW_PAD = 30, 10, 10
local LINK, LINK_MAX, LINK_END, HEAD, NODE_GAP, COLUMN_MIN = 48, 150, 6, 32, 10, 110
local RULE_Y, HEAD_FONT = 20, "GameFontNormalSmall"
local NODE_PAD, NODE_PAD_Y = 6, 3
local FOLD_HEIGHT = 28
local THIN, THICK, FADED = 1.5, 2, 0.3
local LEGEND_LINE, LEGEND_GAP = 20, 18

function UI.ChainLines(parent)
    local lines = { used = 0, pool = {} }
    local function Segment(x1, y1, x2, y2, color, thickness, alpha)
        lines.used = lines.used + 1
        local line = lines.pool[lines.used]
        if not line then
            line = parent:CreateLine(nil, "ARTWORK")
            lines.pool[lines.used] = line
        end
        line:SetColorTexture(unpack(color))
        line:SetThickness(thickness)
        line:SetAlpha(alpha or 1)
        line:SetStartPoint("TOPLEFT", parent, x1, -y1)
        line:SetEndPoint("TOPLEFT", parent, x2, -y2)
        line:Show()
    end
    function lines:Begin() self.used = 0 end
    function lines:Curve(x1, y1, x2, y2, color, thickness, dashed, alpha)
        local mid = (x1 + x2) / 2
        local n = math.max(6, math.ceil((math.abs(x2 - x1) + math.abs(y2 - y1)) / (dashed and 4 or 8)))
        local px, py = x1, y1
        for i = 1, n do
            local t = i / n
            local u = 1 - t
            local x = u * u * u * x1 + 3 * u * t * (u + t) * mid + t * t * t * x2
            local y = u * u * (u + 3 * t) * y1 + t * t * (3 * u + t) * y2
            if not dashed or i % 2 == 1 then Segment(px, py, x, y, color, thickness, alpha) end
            px, py = x, y
        end
    end
    function lines:End()
        for i = self.used + 1, #self.pool do self.pool[i]:Hide() end
    end
    return lines
end

local function MaterialRow(view)
    local row = UI.MakeSelectable(CreateFrame("Button", nil, view))
    row.name = row.text
    row.count = UI.Text(row, "GameFontHighlightSmall", 0)
    row.count:SetJustifyH("RIGHT")
    UI.ItemHover(row, function(self) return self.itemID end)
    row:SetScript("OnClick", function(self)
        if not UI.ItemClick(self.itemID) then view.onPick("item", self.itemID) end
    end)
    return row
end

local function Node(view)
    local hit = UI.MakeSelectable(CreateFrame("Button", nil, view))
    hit:SetScript("OnClick", function(self) view.onPick("key", self.key) end)
    return { hit = hit, name = UI.Text(hit, "GameFontHighlight", 0), note = UI.Text(hit, "GameFontDisableSmall", 2) }
end

local function FromPool(pool, i, make, view)
    pool[i] = pool[i] or make(view)
    return pool[i]
end

local function PlaceNode(node, data, x, width, right)
    for _, fs in ipairs({ node.name, node.note }) do
        fs:SetWidth(width)
        fs:SetJustifyH(right and "RIGHT" or "LEFT")
        fs:Show()
    end
    node.name:SetText(data.label)
    node.note:SetText(data.note or "")
    node.x, node.width = x, width
    node.hit.key = data.key
    node.hit:EnableMouse(data.key ~= nil)
    return node.name:GetStringHeight() + 2 + (data.note ~= "" and data.note and node.note:GetStringHeight() or 0)
end

local function Stack(nodes, datas, wanted)
    local bottom = HEAD
    for i, node in ipairs(nodes) do
        local top = math.max(wanted[i] - node.height / 2, bottom + (i > 1 and NODE_GAP or 0))
        node.top = top
        node.center = top + node.height / 2
        node.hit:ClearAllPoints()
        node.hit:SetPoint("TOPLEFT", node.x - NODE_PAD, NODE_PAD_Y - top)
        node.hit:SetSize(node.width + 2 * NODE_PAD, node.height + 2 * NODE_PAD_Y)
        node.hit:Show()
        node.name:ClearAllPoints()
        node.name:SetPoint("TOPLEFT", NODE_PAD, -NODE_PAD_Y)
        node.note:ClearAllPoints()
        node.note:SetPoint("TOPLEFT", node.name, "BOTTOMLEFT", 0, -2)
        node.note:SetShown(datas[i].note and datas[i].note ~= "")
        bottom = top + node.height
    end
    return bottom
end

local function Legend(view, x0, y, width)
    local items = {
        { text = "short of what the shopping list needs", color = C.linkShort, thickness = THIN },
        { text = "no one can gather it yet: from the closest gatherer", color = C.linkCould, thickness = THIN, dashed = true },
        { text = "enough", color = C.linkEnough, thickness = THIN },
    }
    local x = x0
    for i, item in ipairs(items) do
        local fs = FromPool(view.legend, i, function(v) return UI.Text(v, "GameFontDisableSmall", 0) end, view)
        fs:SetWidth(0)
        fs:SetText(item.text)
        local w = LEGEND_LINE + 6 + fs:GetStringWidth()
        if x > x0 and x + w > width then x, y = x0, y + 18 end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", x + LEGEND_LINE + 6, -y)
        fs:Show()
        local mid = y + fs:GetStringHeight() / 2
        view.lines:Curve(x, mid, x + LEGEND_LINE, mid, item.color, item.thickness, item.dashed)
        x = x + w + LEGEND_GAP
    end
    return y + 18
end

function UI.ChainMinWidth() return 3 * COLUMN_MIN + 2 * LINK end

local function SideWidth(datas, head)
    local w = UI.TextWidth(head, HEAD_FONT)
    for _, data in ipairs(datas) do
        w = math.max(w, UI.TextWidth(data.label, "GameFontHighlight"), UI.TextWidth(data.note or "", "GameFontDisableSmall"))
    end
    return math.ceil(w)
end

local function Columns(chain, width)
    local mat = UI.TextWidth("Materials", HEAD_FONT)
    for _, m in ipairs(chain.materials) do
        mat = math.max(mat, UI.TextWidth(m.name, "GameFontHighlight") + UI.TextWidth(m.count, "GameFontHighlightSmall") + 8)
    end
    if chain.fold then mat = math.max(mat, UI.FoldHeadWidth(0, chain.fold.title)) end
    local cols = { SideWidth(chain.sources, "Comes from"), math.ceil(mat) + 2 * ROW_PAD, SideWidth(chain.users, "Used by") }
    local room = width - 2 * LINK
    local total = cols[1] + cols[2] + cols[3]
    if total > room then
        for i, w in ipairs(cols) do cols[i] = math.max(COLUMN_MIN, math.floor(w * room / total)) end
        total = cols[1] + cols[2] + cols[3]
    end
    local gap = math.max(LINK, math.min(LINK_MAX, math.floor((width - total) / 2)))
    return math.max(0, math.floor((width - total - 2 * gap) / 2)), cols, gap
end

function UI.ChainView(parent, onPick, onFold)
    local view = CreateFrame("Frame", nil, parent)
    view.onPick, view.onFold = onPick, onFold
    view:EnableMouse(true)
    view:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self:IsMouseOver() then self.onPick() end
    end)
    view.lines = UI.ChainLines(view)
    view.rows, view.left, view.right, view.legend = {}, {}, {}, {}
    view.heads = {}
    for i, text in ipairs({ "Comes from", "Materials", "Used by" }) do
        view.heads[i] = UI.Text(view, HEAD_FONT, 0)
        view.heads[i]:SetText(text)
    end
    view.rule = UI.Divider(view)
    view.fold = CreateFrame("Button", nil, view)
    UI.RoundedHover(view.fold, 5)
    view.fold.header = UI.FoldHeader(view.fold)
    view.fold:SetScript("OnClick", function() view.onFold() end)

    function view:Set(chain, width, picked)
        local x0, cols, gap = Columns(chain, width)
        local leftWidth, colWidth, rightWidth = cols[1], cols[2], cols[3]
        local matX = x0 + leftWidth + gap
        local rightX = matX + colWidth + gap
        self.heads[1]:SetWidth(leftWidth)
        self.heads[1]:SetJustifyH("RIGHT")
        self.heads[1]:SetPoint("TOPLEFT", x0, 0)
        self.heads[2]:SetPoint("TOPLEFT", matX + ROW_PAD, 0)
        self.heads[3]:SetPoint("TOPLEFT", rightX, 0)
        self.rule:ClearAllPoints()
        self.rule:SetPoint("TOPLEFT", x0, -RULE_Y)
        self.rule:SetWidth(rightX + rightWidth - x0)

        local y, centers = HEAD, {}
        local fold = chain.fold
        self.fold:SetShown(fold ~= nil)
        local function PlaceFold()
            self.fold:SetSize(colWidth, FOLD_HEIGHT)
            self.fold:ClearAllPoints()
            self.fold:SetPoint("TOPLEFT", matX, -y)
            self.fold.header:Set({ x = ROW_PAD - 4, title = fold.title, open = fold.open, line = true })
            y = y + FOLD_HEIGHT + ROW_GAP
        end
        for i, m in ipairs(chain.materials) do
            if fold and i == fold.at then PlaceFold() end
            local row = FromPool(self.rows, i, MaterialRow, self)
            row.itemID = m.itemID
            row.count:SetWidth(0)
            row.count:SetText(UI.ColorText(m.state == "short" and UI.TEXT.amber or UI.TEXT.light, m.count))
            local countWidth = row.count:GetStringWidth()
            row.name:SetWidth(colWidth - 2 * ROW_PAD - countWidth - 8)
            row.name:SetText(m.name)
            local height = math.max(ROW_MIN, math.ceil(row.name:GetStringHeight()) + 12)
            row:SetSize(colWidth, height)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", matX, -y)
            row.name:ClearAllPoints()
            row.name:SetPoint("LEFT", ROW_PAD, 0)
            row.count:ClearAllPoints()
            row.count:SetPoint("RIGHT", -ROW_PAD, 0)
            local isPicked = m.itemID == picked.item
            row:SetSelected(isPicked)
            row.fill:SetShown(isPicked or m.state == "short")
            row.fill:SetFill(isPicked and C.selected or C.short)
            row:Show()
            centers[i] = y + height / 2
            y = y + height + ROW_GAP
        end
        if fold and fold.at > #chain.materials then PlaceFold() end
        for i = #chain.materials + 1, #self.rows do self.rows[i]:Hide() end
        local rowsBottom = y - ROW_GAP

        local function Side(nodes, datas, x, sideWidth, right)
            local wanted = {}
            for i, data in ipairs(datas) do
                local node = FromPool(nodes, i, Node, self)
                node.height = PlaceNode(node, data, x, sideWidth, right)
                local sum = 0
                for _, r in ipairs(data.rows) do sum = sum + centers[r] end
                wanted[i] = #data.rows > 0 and sum / #data.rows or rowsBottom
            end
            for i = #datas + 1, #nodes do nodes[i].hit:Hide() end
            local used = {}
            for i, data in ipairs(datas) do
                used[i] = nodes[i]
                used[i].hit:SetSelected(data.key ~= nil and data.key == picked.key, true)
            end
            return Stack(used, datas, wanted)
        end
        local bottom = math.max(rowsBottom, Side(self.left, chain.sources, x0, leftWidth, true),
                              Side(self.right, chain.users, rightX, rightWidth, false))

        self.lines:Begin()
        local anyPick = picked.item ~= nil or picked.key ~= nil
        local function LineLook(m, node, could)
            local short = m.state == "short" and C.linkShort
            if m.itemID == picked.item or (node.key ~= nil and node.key == picked.key) then
                local class = UI.ClassColor(node.char)
                return class and { class.r, class.g, class.b, 1 } or short or C.linkPicked, THICK, 1
            end
            return could and C.linkCould or short or C.linkEnough, THIN, anyPick and FADED or 1
        end
        for i, m in ipairs(chain.materials) do
            for _, link in ipairs(m.links) do
                local node = self.left[link.source.index]
                local color, thick, alpha = LineLook(m, link.source, link.could)
                self.lines:Curve(x0 + leftWidth + LINK_END, node.center, matX, centers[i], color, thick, link.could, alpha)
            end
            for _, u in ipairs(m.users) do
                local node = self.right[u.index]
                local color, thick, alpha = LineLook(m, u)
                self.lines:Curve(matX + colWidth, centers[i], rightX - LINK_END, node.center, color, thick, false, alpha)
            end
        end
        local height = Legend(self, x0, bottom + 16, width)
        self.lines:End()
        self:SetSize(width, height)
        return height
    end
    return view
end
