-- FriendsMenu.lua: material requests from the game's own windows: a line in the player menu, the
-- Yes/No box a friend's ask brings up, and asking friends from the profession window's recipes.

local _, ns = ...
local UI = ns.UI
local F = ns.Friends

F.onAsked = function(id, onYes, onNo)
    UI.AskYesNo(("Share material requests with %s?"):format(F.Name(id)),
        "You'd see each other's requests on your item tooltips.", onYes, onNo, YES, NO)
end

local function PlayerIn(contextData)
    local gameAccount
    if contextData.bnetIDAccount then
        local a = C_BattleNet.GetAccountInfoByID(contextData.bnetIDAccount)
        gameAccount = a and a.gameAccountInfo and a.gameAccountInfo.gameAccountID
    end
    local name = contextData.unit and UnitName(contextData.unit) and NameUtil.GetFullNameWithoutRealm(UnitName(contextData.unit))
        or contextData.name
    return F.PlayerOnline(gameAccount, name)
end

local function AddToPlayerMenu(_, root, contextData)
    local id = contextData and PlayerIn(contextData)
    if not id then return end
    local button = F.Shares(id)
        and MenuUtil.CreateButton("Stop sharing material requests", function() UI.ConfirmStopSharing(id) end)
        or MenuUtil.CreateButton("Share material requests", function() F.Ask(id) end)
    for i, element in root:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(element) == WHISPER then return root:Insert(button, i + 1) end
    end
    root:Insert(button)
end

for _, which in ipairs({ "BN_FRIEND", "FRIEND", "PARTY", "RAID_PLAYER", "PLAYER" }) do
    Menu.ModifyMenu("MENU_UNIT_" .. which, AddToPlayerMenu)
end

local function RecipeOf(owner)
    local node = owner and owner.GetElementData and owner:GetElementData()
    local data = node and node.GetData and node:GetData() or node
    return data and data.recipeInfo and data.recipeInfo.recipeID
end

-- Blizzard opens this menu only on learned recipes, so unlearned ones get no line here.
Menu.ModifyMenu("MENU_PROFESSIONS_RECIPE_LIST_FAVORITE", function(owner, root)
    local recipeID = RecipeOf(owner)
    if recipeID then UI.AskFriendsMenuLine(root, recipeID, owner) end
end)
