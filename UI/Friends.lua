-- Friends.lua: sharing material requests on screen. The menu of who's online with Altisan, a
-- friend's name as the game shows it, and the Yes/No boxes.

local _, ns = ...
local UI = ns.UI

function UI.FriendName(entry)
    local name = UI.ShortName({ name = entry.char or entry.tag or "?", class = entry.class })
    if not (entry.tag and entry.char) then return name end
    return UI.ColorText(UI.TEXT.battleNet, entry.tag) .. " (" .. name .. ")"
end

function UI.AskYesNo(question, detail, onYes, onNo, yes, no)
    StaticPopup_ShowCustomGenericConfirmation({ text = question:gsub("%%", "%%%%") .. "\n\n%s",
        text_arg1 = UI.Light(detail), callback = onYes, cancelCallback = onNo, acceptText = yes, cancelText = no })
end

function UI.ConfirmStopSharing(id)
    UI.AskYesNo(("Stop sharing material requests with %s?"):format(ns.Friends.Name(id)),
        "You'll stop seeing each other's requests on all their characters.",
        function() ns.Friends.StopSharing(id) end, nil, "Stop sharing", CANCEL)
end

local pick
local function AskButton(n)
    return n == 0 and "Ask friends" or ("Ask friends for %s"):format(UI.Count(n, "material", "materials"))
end

function UI.AskFriendsFor(recipeID, owner, key)
    pick = pick or UI.PickList("AltisanAskFriends", 300)
    local items = {}
    for _, m in ipairs(ns.Requests.Materials(recipeID)) do
        local label = UI.ItemIconLabel(m.itemID, 20, " ", function()
            if pick:IsOpenFor(recipeID) then UI.AskFriendsFor(recipeID, owner, key) end
        end)
        items[#items + 1] = { key = m.itemID, label = label, locked = m.asked, note = m.asked and "on your list" or nil }
    end
    pick:Open(owner, recipeID, ns.RecipeName(recipeID) or "", "Ask friends for", items, AskButton,
        function(itemIDs) ns.Requests.AskFor(recipeID, itemIDs, key) end)
end

function UI.AskFriendsMenuLine(root, recipeID, owner, key)
    root:CreateButton("Ask friends for materials", function() UI.AskFriendsFor(recipeID, owner, key) end)
end

function UI.ShareMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Online with Altisan")
        local choices, any = ns.Friends.Choices(), false
        for _, group in ipairs(ns.Friends.GROUPS) do
            if #choices[group] > 0 then
                any = true
                root:CreateTitle(group)
                for _, e in ipairs(choices[group]) do
                    root:CreateCheckbox(UI.FriendName(e), function() return e.shares end, function()
                        if e.shares then UI.ConfirmStopSharing(e.id) else ns.Friends.Ask(e.id) end
                    end)
                end
            end
        end
        if not any then root:CreateTitle(UI.Light("No one online has Altisan.")) end
    end)
end
