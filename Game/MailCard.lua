-- MailCard.lua: a card beside Blizzard's Send Mail with what friends ask for that this character
-- carries. A click fills in the mail; the player presses Send.

local _, ns = ...
local UI = ns.UI

local Card = {}
ns.MailCard = Card

local WIDTH, GAP, CLOSE = 260, 4, 20
local card, note, closed

local NOTES = {
    full = "The mail is full. Send it, then click again for the rest.",
    room = "Part of a stack needs an empty bag slot to split into. Free one and click again.",
    stopped = "Some items didn't go in. Click again.",
}

local function Amount(row)
    local name = UI.ItemLabel(row.itemID, Card.Refresh)
    if row.need == 0 then return name .. " " .. row.send .. ", any amount" end
    if row.send < row.need then return ("%s %d of %d"):format(name, row.send, row.need) end
    return name .. " " .. row.send
end

local function InThisMail(row)
    return ns.MailFill.SameName(SendMailNameEditBox:GetText(), row.to) and ns.MailFill.InMail(row.itemID) > 0
end

local function Blocks(me, rows)
    local blocks = UI.Blocks()
    blocks:Heading("Requests you can fill from " .. UI.CharName(me), nil, CLOSE)
    for _, row in ipairs(rows) do
        local who = UI.ShortName({ name = row.to, class = row.asker.to and row.asker.to.class or row.asker.class })
        blocks:Line(who, Amount(row), function()
            note = nil
            ns.MailFill.Start(row, function(why)
                note = why and NOTES[why]
                Card.Refresh()
            end)
        end, InThisMail(row))
    end
    blocks:Text(UI.Light("Click one to fill in the name and attach the items. You press Send."), 10)
    if note then blocks:Text(UI.Gold(note), 6) end
    return blocks
end

function Card.Refresh()
    if not card or ns.MailFill.Busy() then return end
    local me = ns.CurrentCharacter()
    local rows = ns.db.window.mailCard and not closed and SendMailFrame:IsVisible() and ns.MailFill.Rows(me) or {}
    if #rows == 0 then
        card:Hide()
        return
    end
    card:SetHeight(math.min(card:SetBlocks(Blocks(me, rows)), MailFrame:GetHeight()))
    card:Show()
end

local function MakeCard()
    if card or not (MailFrame and SendMailFrame) then return end
    card = UI.BlockPane(MailFrame, UI.ScrollPaneWidth(WIDTH), nil, true)
    card:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", GAP, 0)
    local close = UI.SquareButton(card, "×", "Close", CLOSE)
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetFrameLevel(card:GetFrameLevel() + 10)
    close:SetScript("OnClick", function()
        closed = true
        Card.Refresh()
    end)
    SendMailFrame:HookScript("OnShow", Card.Refresh)
    SendMailFrame:HookScript("OnHide", function()
        note = nil
        Card.Refresh()
    end)
end

ns.OnEvent("MAIL_SHOW", function()
    closed = false
    MakeCard()
    Card.Refresh()
end)
for _, event in ipairs({ "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS", "BAG_UPDATE_DELAYED" }) do
    ns.OnEvent(event, function() Card.Refresh() end)
end
ns.OnDataChange(function() Card.Refresh() end)
