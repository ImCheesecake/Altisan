-- AmountRow.lua: a list row for an item: its icon, its name with a muted note under it, how many
-- you have, an amount you can type or leave empty (a hint says what empty means), and a ×.

local _, ns = ...
local UI = ns.UI

UI.AMOUNT_ROW = { pad = 10, gap = 12, have = 70, amount = 84, box = 56, remove = 20, min = 44, line = 6,
    icon = 32, iconGap = 12, noteGap = 2, haveGap = 36 }
local A = UI.AMOUNT_ROW
local NAME_FONT, NOTE_FONT = "GameFontHighlight", "GameFontHighlightSmall"

local function TextWidth(width)
    return width - 2 * A.pad - A.icon - A.iconGap - A.have - A.haveGap - A.amount - A.remove - 2 * A.gap
end

function UI.AmountRowColumns(width)
    local amountLeft = width - A.pad - A.remove - A.gap - A.amount
    return { haveRight = amountLeft - A.haveGap, amountLeft = amountLeft }
end

local function Heights(name, note, width)
    local nameHeight = UI.TextHeight(name, TextWidth(width), NAME_FONT)
    local noteHeight = (note and note ~= "") and UI.TextHeight(note, TextWidth(width), NOTE_FONT) or 0
    local block = nameHeight + (noteHeight > 0 and A.noteGap + noteHeight or 0)
    return block, math.max(A.min, math.ceil(math.max(block, A.icon) + 2 * A.line))
end

function UI.AmountRow(row, onAmount, onRemove, removeTip, blankHint)
    UI.RoundedHover(row, 6)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(A.icon, A.icon)
    row.icon:SetPoint("LEFT", A.pad, 0)
    row.name = UI.Text(row, NAME_FONT)
    row.note = UI.Text(row, NOTE_FONT)
    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -A.noteGap)
    row.have = row:CreateFontString(nil, "OVERLAY", NAME_FONT)
    row.have:SetJustifyH("RIGHT")
    row.have:SetWidth(A.have)
    row.amount = UI.NumberBox(row, function(n) onAmount(row, n) end, 1, true, blankHint)
    row.amount:SetSize(A.box, 22)
    row.remove = UI.SquareButton(row, "×", removeTip, A.remove)
    row.remove:SetScript("OnClick", function() onRemove(row) end)

    function row:Fill(icon, name, note, have, amount, width)
        local block, height = Heights(name, note, width)
        self.icon:SetTexture(icon)
        self.name:SetWidth(TextWidth(width))
        self.name:SetText(name)
        self.note:SetWidth(TextWidth(width))
        self.note:SetText(UI.ColorText(UI.TEXT.soft, note or ""))
        self.note:SetShown(note ~= nil and note ~= "")
        self.have:SetText(have == 0 and UI.ColorText(UI.TEXT.muted, "0") or have)
        self.amount:SetValue(amount)
        local cols = UI.AmountRowColumns(width)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", A.pad + A.icon + A.iconGap, -math.floor((height - block) / 2))
        self.have:ClearAllPoints()
        self.have:SetPoint("RIGHT", self, "LEFT", cols.haveRight, 0)
        self.amount:ClearAllPoints()
        self.amount:SetPoint("LEFT", cols.amountLeft, 0)
        self.remove:ClearAllPoints()
        self.remove:SetPoint("RIGHT", -A.pad, 0)
    end

    return row
end

function UI.AmountRowHeight(name, note, width)
    return select(2, Heights(name, note, width))
end
