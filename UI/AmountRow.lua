-- AmountRow.lua: a list row for an item: its icon, its name with a muted note under it, optionally
-- a name in its own column, how many you have, an amount you can type or leave empty (a hint says
-- what empty means), and a ×.

local _, ns = ...
local UI = ns.UI

UI.AMOUNT_ROW = { pad = 10, gap = 12, have = 70, amount = 84, box = 56, remove = 20, min = 36, line = 6,
    icon = 24, iconGap = 10, noteGap = 2, haveGap = 36, who = 110 }
local A = UI.AMOUNT_ROW
local NAME_FONT, NOTE_FONT = "GameFontHighlight", "GameFontHighlightSmall"

local function WhoRoom(withWho) return withWho and (A.who + A.gap) or 0 end

local function TextWidth(width, withWho)
    return width - 2 * A.pad - A.icon - A.iconGap - A.have - A.haveGap - A.amount - A.remove - 2 * A.gap - WhoRoom(withWho)
end

function UI.AmountRowColumns(width, withWho)
    local amountLeft = width - A.pad - A.remove - A.gap - A.amount
    local haveRight = amountLeft - A.haveGap
    return { haveRight = haveRight, amountLeft = amountLeft, whoLeft = haveRight - A.have - A.gap - A.who }
end

local function Heights(name, note, width, who)
    local textWidth = TextWidth(width, who ~= nil)
    local nameHeight = UI.TextHeight(name, textWidth, NAME_FONT)
    local noteHeight = (note and note ~= "") and UI.TextHeight(note, textWidth, NOTE_FONT) or 0
    local block = nameHeight + (noteHeight > 0 and A.noteGap + noteHeight or 0)
    local whoHeight = who and UI.TextHeight(who, A.who, NAME_FONT) or 0
    return block, math.max(A.min, math.ceil(math.max(block, whoHeight, A.icon) + 2 * A.line))
end

function UI.AmountRow(row, onAmount, onRemove, removeTip, blankHint)
    UI.RoundedHover(row, 6)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(A.icon, A.icon)
    row.icon:SetPoint("LEFT", A.pad, 0)
    row.name = UI.Text(row, NAME_FONT)
    row.note = UI.Text(row, NOTE_FONT)
    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -A.noteGap)
    row.who = UI.Text(row, NAME_FONT)
    row.who:SetWidth(A.who)
    row.have = row:CreateFontString(nil, "OVERLAY", NAME_FONT)
    row.have:SetJustifyH("RIGHT")
    row.have:SetWidth(A.have)
    row.amount = UI.NumberBox(row, function(n) onAmount(row, n) end, 1, true, blankHint)
    row.amount:SetSize(A.box, 22)
    row.remove = UI.SquareButton(row, "×", removeTip, A.remove)
    row.remove:SetScript("OnClick", function() onRemove(row) end)

    function row:Fill(icon, name, note, have, amount, width, who)
        local block, height = Heights(name, note, width, who)
        local textWidth = TextWidth(width, who ~= nil)
        self.icon:SetTexture(icon)
        self.name:SetWidth(textWidth)
        self.name:SetText(name)
        self.note:SetWidth(textWidth)
        self.note:SetText(UI.ColorText(UI.TEXT.soft, note or ""))
        self.note:SetShown(note ~= nil and note ~= "")
        self.have:SetText(have == 0 and UI.ColorText(UI.TEXT.muted, "0") or have)
        self.amount:SetValue(amount)
        local cols = UI.AmountRowColumns(width, who ~= nil)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", A.pad + A.icon + A.iconGap, -math.floor((height - block) / 2))
        self.who:SetText(who or "")
        self.who:SetShown(who ~= nil)
        self.who:ClearAllPoints()
        self.who:SetPoint("LEFT", cols.whoLeft, 0)
        self.have:ClearAllPoints()
        self.have:SetPoint("RIGHT", self, "LEFT", cols.haveRight, 0)
        self.amount:ClearAllPoints()
        self.amount:SetPoint("LEFT", cols.amountLeft, 0)
        self.remove:ClearAllPoints()
        self.remove:SetPoint("RIGHT", -A.pad, 0)
    end

    return row
end

function UI.AmountRowHeight(name, note, width, who)
    return select(2, Heights(name, note, width, who))
end
