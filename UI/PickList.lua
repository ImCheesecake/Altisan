-- PickList.lua: a popup beside what was clicked, listing things to tick, with one button that acts
-- on the ticked ones and a Cancel. Rows already done show a note and can't be ticked.

local _, ns = ...
local UI = ns.UI

local ROW, PAD = 24, 12

function UI.PickList(name, width)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(1, 1)
    local popup = ns.Dropdown.Popup(UIParent, holder, width, nil, name)
    popup:SetClampedToScreen(true)
    table.insert(UISpecialFrames, name)

    local title = UI.Text(popup, "GameFontNormal")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetWidth(width - 2 * PAD)
    local heading = UI.SmallHeading(popup, "")
    local line = UI.Divider(popup)
    local confirm = UI.Button(popup, "", "primary")
    local cancel = UI.Button(popup, CANCEL, "quiet")
    cancel:SetScript("OnClick", function() popup:Hide() end)

    local list, rows, picked, current = {}, {}, {}, {}
    popup:SetScript("OnUpdate", function(self)
        if current.owner and not current.owner:IsVisible() then self:Hide() end
    end)

    local function PickedCount()
        local n = 0
        for _, r in ipairs(current.rows or {}) do if picked[r.key] and not r.locked then n = n + 1 end end
        return n
    end

    local function Fill()
        local n = PickedCount()
        confirm:SetKind("primary", current.buttonText(n))
        confirm:SetEnabled(n > 0)
        confirm:SetAlpha(n > 0 and 1 or 0.45)
        local y = -PAD - title:GetStringHeight() - 4
        heading:ClearAllPoints()
        heading:SetPoint("TOPLEFT", PAD, y)
        y = y - heading:GetStringHeight() - 6
        for i, r in ipairs(current.rows) do
            local row = rows[i]
            if not row then
                row = ns.Dropdown.CheckRow(popup, width - 2 * PAD + 12, ROW)
                row:SetScript("OnClick", function(self)
                    picked[self.key] = not picked[self.key] or nil
                    Fill()
                end)
                rows[i] = row
            end
            row.key = r.key
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", PAD - 6, y)
            y = y - row:Set(r.locked and UI.Light(r.label) or r.label, r.note, picked[r.key] and true or false)
            row.mark:SetShown(not r.locked)
            row:EnableMouse(not r.locked)
        end
        for i = #current.rows + 1, #rows do rows[i]:Hide() end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", PAD, y - 6)
        line:SetPoint("TOPRIGHT", -PAD, y - 6)
        confirm:ClearAllPoints()
        confirm:SetPoint("TOPLEFT", PAD, y - 14)
        cancel:ClearAllPoints()
        cancel:SetPoint("LEFT", confirm, "RIGHT", 8, 0)
        popup:SetHeight(-(y - 14) + confirm:GetHeight() + PAD)
    end

    confirm:SetScript("OnClick", function()
        local keys = {}
        for _, r in ipairs(current.rows) do if picked[r.key] and not r.locked then keys[#keys + 1] = r.key end end
        popup:Hide()
        current.onConfirm(keys)
    end)

    function list:Open(owner, id, titleText, headingText, items, buttonText, onConfirm)
        if current.id ~= id or not popup:IsShown() then wipe(picked) end
        current = { id = id, owner = owner, rows = items, buttonText = buttonText, onConfirm = onConfirm }
        title:SetText(UI.Gold(titleText))
        heading:SetText(headingText:upper())
        holder:ClearAllPoints()
        holder:SetPoint("TOPLEFT", owner, "TOPRIGHT", 4, 4)
        Fill()
        popup:Show()
    end

    function list:IsOpenFor(id) return popup:IsShown() and current.id == id end

    return list
end
