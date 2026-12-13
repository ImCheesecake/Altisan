-- WindowFrame.lua: the window's frame, Blizzard's own (its round icon, centred title and close
-- button), and the row at the sidebar's foot with what that header has no room for.

local _, ns = ...

local UI = ns.UI
local C = UI.C

local function IconButton(parent, size, atlas, tooltip, onClick, artSize)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:SetNormalAtlas(atlas)
    b:SetHighlightAtlas(atlas, "ADD")
    for _, texture in ipairs({ b:GetNormalTexture(), b:GetHighlightTexture() }) do
        texture:ClearAllPoints()
        texture:SetPoint("CENTER")
        texture:SetSize(artSize, artSize)
    end
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(tooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local DATA_TAG = "Data gaps"
local DATA_LINES = {
    "Altisan reads the game's files and community data libraries. Still missing or not confirmed on Forever:",
    " ",
    { bullet = "Where Camp Blueprints drop." },
    { bullet = "Hotfixes the game's files don't show, such as changed required skills." },
    { bullet = "Some sources and required skills are borrowed from Vanilla (marked \"Vanilla data\")." },
    { bullet = "Which vendors sell a material: mostly borrowed from Vanilla." },
    " ",
    "It fills in as the libraries are updated, and as you talk to trainers and merchants.",
}
local function DataTag(parent)
    local tag = CreateFrame("Frame", nil, parent)
    tag:SetHeight(18)
    tag.box = UI.RoundedBox(tag, 6)
    tag.box:SetEdge(UI.Hex(UI.TEXT.amber, 0.7))
    tag.box:SetFill(UI.Hex(UI.TEXT.amber, 0.12))
    tag.text = tag:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tag.text:SetPoint("CENTER", 0, 0)
    tag.text:SetText(DATA_TAG)
    tag.text:SetTextColor(unpack(UI.Hex(UI.TEXT.amber)))
    tag:SetWidth(tag.text:GetStringWidth() + 16)
    tag:EnableMouse(true)
    tag:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        UI.TipLine(GameTooltip, DATA_TAG, "gold")
        for _, line in ipairs(DATA_LINES) do
            local text = type(line) == "table" and (UI.ColorText(UI.TEXT.bullet, "•") .. "  " .. line.bullet) or line
            UI.TipLine(GameTooltip, text, nil, true)
        end
        GameTooltip:Show()
    end)
    tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return tag
end

function UI.WindowFrame()
    local f = CreateFrame("Frame", "AltisanFrame", UIParent, "ButtonFrameTemplate")
    f:SetToplevel(true)
    f:SetPortraitToAsset(ns.ICON)
    f:SetTitle(ns.TITLE)
    ButtonFrameTemplate_HideButtonBar(f)
    FrameTemplate_SetAtticHeight(f, UI.WINDOW.header)
    if f.TopTileStreaks then f.TopTileStreaks:Hide() end
    -- Blizzard's close calls HideUIPanel, which refuses addon code in combat.
    f.CloseButton:SetScript("OnClick", function() f:Hide() end)

    local tile = f.Inset.Bg
    tile:SetTexture("Interface\\Collections\\CollectionsBackgroundTile", "REPEAT", "REPEAT")
    tile:SetHorizTile(true)
    tile:SetVertTile(true)
    local layer, sublevel = tile:GetDrawLayer()
    local wash = f.Inset:CreateTexture(nil, layer or "BACKGROUND", nil, (sublevel or 1) + 1)
    wash:SetAllPoints(tile)
    wash:SetColorTexture(unpack(C.wash))
    return f
end

function UI.WindowFoot(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(UI.WINDOW.foot)
    local feedback = ns.Feedback.Button(row)
    feedback:SetPoint("LEFT", 8, 0)
    -- The cog atlas is mostly empty space: 40 px makes the gear as big as the speech bubble.
    local cog = IconButton(row, 22, "GM-icon-settings", "Settings", function() ns.OpenSettings() end, 40)
    cog:SetPoint("LEFT", feedback, "RIGHT", 8, 0)
    local tag = DataTag(row)
    tag:SetPoint("RIGHT", -6, 0)
    return row
end
