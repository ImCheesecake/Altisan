-- Core.lua: saved data, events, the character scan and the slash command.

local ADDON_NAME, ns = ...

ns.TITLE = "Altisan"
ns.ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Icon"

local DEFAULTS = {
    tracker = {
        attached = true,
    },
    minimap = {         -- LibDBIcon reads these fields by name.
        hide = false,
        minimapPos = 225,
    },
    window = {
        scale = 1,
        tooltips = "mouse",
        card = true,
        planCard = true,
        cardsHidden = false,
        slotNotes = true,
        mailCard = true,
        plan = true,
        planFolded = {},
        shoppingChain = false,
    },
    list = {
        otherRealms = false,   -- Forever reports rulesets as realms.
        otherFaction = true,
    },
    characters = {},
    collapsed = {},
    categories = {},
    recipes = {},
    itemStats = {},
    dismissed = {
        items = {},
    },
    notPlayed = {},
    gone = {},
    tooltips = {
        items = true,
        shiftOnly = false,
        keepForLater = true,
        reach = 20,
        counts = true,
    },
    accountBank = {},
    tracked = {},
    plans = {},
    planRoutes = {},
    questLog = {},
    stock = {},
    stockInTracker = false,
    ignored = {},
    trainerSkill = {},
    trainerFee = {},
    rankAt = {},
    merchantCost = {},
    requests = {},
    friends = {
        known = {},
        shared = {},
        refused = {},
        wants = {},
        sent = {},
    },
    errors = {},
}

function ns.Copy(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end

function ns.SameValues(a, b)
    a, b = a or {}, b or {}
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local MAX_ERRORS = 10
local early = {}
local saidError = false
local function SaveError(text, stack)
    local list = ns.db and ns.db.errors or early
    local now = date("%Y-%m-%d %H:%M")
    for _, e in ipairs(list) do
        if e.message == text then
            e.count, e.last = e.count + 1, now
            return
        end
    end
    list[#list + 1] = { message = text, stack = stack, count = 1, first = now, last = now }
    while #list > MAX_ERRORS do table.remove(list, 1) end
end
local function KeepError(message, stack)
    if canaccessvalue and not canaccessvalue(message) then return end
    local text = tostring(message)
    if not (text:find("AddOns[\\/]" .. ADDON_NAME .. "[\\/]") or text:find("^" .. ADDON_NAME .. " ")) then return end
    SaveError(text, stack)
    if saidError or not DEFAULT_CHAT_FRAME then return end
    saidError = true
    DEFAULT_CHAT_FRAME:AddMessage(ADDON_NAME .. " saved an error. Type /alt errors to copy it.")
end

-- LibStub hands every addon the newest copy loaded, which may not be the one in our folder.
ns.LIBS = { "LibProfessionDB", "LibQuestDB", "LibItemDB", LibProfessionDB = 14, LibQuestDB = 26, LibItemDB = 57 }
ns.OPTIONAL_ADDONS = { "Auctionator", "ForeverCore" }

function ns.DropOldErrors(db, version)
    if db.errorsVersion == version then return end
    db.errors, db.errorsVersion = {}, version
end

function ns.ErrorLines()
    local version = ns.WhatsNew and ns.WhatsNew.CHANGES[1].version or "?"
    local build = GetBuildInfo and select(2, GetBuildInfo()) or "?"
    local lines = { ("%s %s, game build %s, %s"):format(ADDON_NAME, version, build, date("%Y-%m-%d %H:%M")) }
    local _, class = UnitClass("player")
    lines[#lines + 1] = ("Game language %s, level %d %s, %s"):format(GetLocale(), UnitLevel("player") or 0,
        tostring(class):lower(), tostring(UnitFactionGroup("player")))
    local libs = {}
    for _, name in ipairs(ns.LIBS) do
        local _, loaded = LibStub(name .. "-1.0", true)
        local ours = ns.LIBS[name]
        libs[#libs + 1] = not loaded and (name .. " not loaded")
            or loaded == ours and ("%s %d"):format(name, loaded)
            or ("%s %d (%s ships %d)"):format(name, loaded, ADDON_NAME, ours)
    end
    lines[#lines + 1] = "Libraries: " .. table.concat(libs, ", ")
    local addons = {}
    for i, name in ipairs(ns.OPTIONAL_ADDONS) do
        addons[i] = name .. (C_AddOns.IsAddOnLoaded(name) and " loaded" or " not loaded")
    end
    lines[#lines + 1] = table.concat(addons, ", ")
    lines[#lines + 1] = ""
    local errors = ns.db and ns.db.errors or early
    if #errors == 0 then
        lines[#lines + 1] = "No errors saved."
    end
    for i, e in ipairs(errors) do
        lines[#lines + 1] = ("%d. %s"):format(i, e.message)
        lines[#lines + 1] = e.count == 1 and ("   Once, %s"):format(e.first)
            or ("   %d times, first %s, last %s"):format(e.count, e.first, e.last)
        for line in tostring(e.stack or ""):gmatch("[^\n]+") do lines[#lines + 1] = "   " .. line end
        lines[#lines + 1] = ""
    end
    return lines
end
-- The game names whichever addon ran last, so every blocked action is kept, not only ours.
local saidBlocked = {}
function ns.KeepBlocked(event, addon, fn)
    local text = ("%s: the game blocked %s from %s"):format(event, tostring(addon), tostring(fn))
    SaveError(text, debugstack and debugstack(2, 12, 0) or nil)
    if saidBlocked[text] then return end
    saidBlocked[text] = true
    DEFAULT_CHAT_FRAME:AddMessage(("%s: The game blocked %s from %s."):format(ADDON_NAME, tostring(addon), tostring(fn)))
end
local gameHandler = geterrorhandler()
seterrorhandler(function(message, ...)
    pcall(KeepError, message, debugstack and debugstack(2, 12, 0) or nil)
    return gameHandler(message, ...)
end)

local function FillDefaults(saved, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(saved[key]) ~= "table" then saved[key] = {} end
            FillDefaults(saved[key], value)
        elseif saved[key] == nil then
            saved[key] = value
        end
    end
end

-- On Forever, UnitName's second value is a surname, not a realm ("Lilith", "Skyborn").
function ns.PlayerNames()
    local name, surname = UnitName("player")
    local fullName = name
    if NameUtil and NameUtil.GetFullNameWithoutRealm then
        fullName = NameUtil.GetFullNameWithoutRealm(name, surname)
    end
    return name, surname, fullName
end

function ns.InBattle()
    local _, instance = IsInInstance()
    return instance == "pvp" or instance == "arena"
end

local redraws = {}
function ns.OnRefresh(redraw) redraws[#redraws + 1] = redraw end
function ns.OnDataChange(fn) ns.OnRefresh(function(layoutOnly) if not layoutOnly then fn() end end) end
ns.dataStamp = 0
function ns.Redraw(layoutOnly)
    for _, redraw in ipairs(redraws) do redraw(layoutOnly) end
end
function ns.RefreshWindow()
    ns.dataStamp = ns.dataStamp + 1
    ns.Redraw()
end

function ns.OpenSettings()
    if ns.settingsCategory then Settings.OpenToCategory(ns.settingsCategory:GetID()) end
end

function ns.IsPlayed(key)
    return not (ns.db.notPlayed and ns.db.notPlayed[key])
end

function ns.Played(list, alsoKey)
    local out = {}
    for _, entry in ipairs(list) do
        if entry.key == alsoKey or ns.IsPlayed(entry.key) then out[#out + 1] = entry end
    end
    return out
end

-- The realm must come from GetNormalizedRealmName.
function ns.CharacterKey()
    local _, _, fullName = ns.PlayerNames()
    return fullName .. "-" .. GetNormalizedRealmName()
end

local function Newer(a, b)
    if not a or not b then return a or b end
    return (b.scanned or 0) > (a.scanned or 0) and b or a
end

local function MergeInto(new, old)
    for _, place in ipairs({ "bags", "bank", "mail" }) do new[place] = Newer(new[place], old[place]) end
    new.recipes, new.cooldowns = new.recipes or {}, new.cooldowns or {}
    for line, scan in pairs(old.recipes or {}) do new.recipes[line] = Newer(new.recipes[line], scan) end
    for id, timer in pairs(old.cooldowns or {}) do new.cooldowns[id] = new.cooldowns[id] or timer end
    new.ruleset = new.ruleset or old.ruleset
end

local function Rekey(list, old, new, field)
    local have = {}
    for _, entry in ipairs(list) do if entry.key == new then have[entry[field]] = entry end end
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry.key == old then
            local same = have[entry[field]]
            if same then
                same.count = same.count and math.max(same.count, entry.count or 0)
                table.remove(list, i)
            else
                entry.key = new
            end
        end
    end
end

local function MoveKeys(db, old, new)
    Rekey(db.tracked, old, new, "recipe")
    Rekey(db.plans, old, new, "skillLine")
    for _, byKey in ipairs({ db.questLog, db.notPlayed, db.planRoutes }) do
        if byKey[new] == nil then byKey[new] = byKey[old] end
        byKey[old] = nil
    end
    for _, other in pairs(db.characters) do
        for _, scan in pairs(other.recipes or {}) do
            if scan.listFrom == old then scan.listFrom = new end
        end
    end
    for _, request in pairs(db.requests or {}) do
        if request.to == old then request.to = new end
    end
end

function ns.MoveCharacter(old, new)
    local db = ns.db
    if old == new or not db.characters[old] or db.characters[new] then return end
    db.characters[new], db.characters[old] = db.characters[old], nil
    MoveKeys(db, old, new)
end

local OLD_RULESETS = { PvP = "PvP", PvE = "PvE", RPPvP = "RP-PvP", RPPvE = "RP", RP = "RP" }
function ns.RulesetName(text)
    if not text or text == "" then return nil end
    return OLD_RULESETS[text:match("%d(%a+)$") or ""] or text
end

-- Forever has no realms, only rulesets, and its game rules tell them apart.
function ns.CurrentRuleset()
    if not (C_GameRules and C_GameRules.IsGameRuleActive and Enum.GameRule) then return nil end
    local pvp = C_GameRules.IsGameRuleActive(Enum.GameRule.PvPRuleset)
    local rp = C_GameRules.IsGameRuleActive(Enum.GameRule.RPRuleset)
    if rp then return pvp and "RP-PvP" or "RP" end
    return pvp and "PvP" or "PvE"
end

function ns.FixRulesets(db)
    for _, char in pairs(db.characters or {}) do char.ruleset = ns.RulesetName(char.ruleset) end
end

-- Forever dropped realms from names when layers came in: "Name-Realm" keys become "Name-", and the
-- old realm stays as the ruleset, since PvP and PvE characters still can't mail each other.
function ns.MergeRealmKeys(db)
    if GetNormalizedRealmName() ~= "" then return end
    local olds = {}
    for key, char in pairs(db.characters) do
        local realm = char.realm
        if realm and realm ~= "" and key:sub(-#realm - 1) == "-" .. realm then olds[#olds + 1] = key end
    end
    table.sort(olds)
    for _, old in ipairs(olds) do
        local char = db.characters[old]
        local new = old:sub(1, -#char.realm - 1)
        char.ruleset = ns.RulesetName(char.ruleset or char.realm)
        local twin = db.characters[new]
        if not (twin and twin.ruleset and twin.ruleset ~= char.ruleset) then
            if twin then MergeInto(twin, char) else char.realm, db.characters[new] = "", char end
            db.characters[old] = nil
            MoveKeys(db, old, new)
        end
    end
end

local function MoveOldRecord()
    local name, second = UnitFullName("player")
    if not (name and second and second ~= "") then return end
    local oldKey = name .. "-" .. second
    local newKey = ns.CharacterKey()
    local chars = ns.db.characters
    if oldKey ~= newKey and chars[oldKey] and not chars[newKey] then
        chars[newKey] = chars[oldKey]
    end
    if oldKey ~= newKey then chars[oldKey] = nil end
end

function ns.CurrentCharacter()
    local key = ns.CharacterKey()
    local chars = ns.db.characters
    chars[key] = chars[key] or {}
    return chars[key], key
end

-- Never the one logged in: the next scan would bring them straight back.
function ns.ForgetCharacter(key)
    if key == ns.CharacterKey() then return end
    local db = ns.db
    local lines = {}
    for line in pairs(db.characters[key] and db.characters[key].recipes or {}) do lines[#lines + 1] = line end
    db.characters[key] = nil
    db.notPlayed[key] = nil
    db.questLog[key] = nil
    db.planRoutes[key] = nil
    for _, line in ipairs(lines) do ns.FillLoginListsFrom(line) end
    for _, saved in ipairs({ db.tracked, db.plans }) do
        for i = #saved, 1, -1 do
            if saved[i].key == key then table.remove(saved, i) end
        end
    end
    if ns.view and ns.view.character == key then ns.view.character = nil end
    ns.ItemUses.Forget()
    ns.RefreshWindow()
end

-- GetProfessions() on Forever: primary, primary, First Aid, Fishing, Cooking.
local SLOT_KINDS = { "primary", "primary", "secondary", "secondary", "secondary" }

function ns.ScanCharacter()
    local char = ns.CurrentCharacter()

    local className, classFile = UnitClass("player")
    local name, surname, fullName = ns.PlayerNames()
    char.name = name
    char.surname = surname
    char.fullName = fullName
    char.realm = GetNormalizedRealmName()
    char.class = classFile
    char.className = className
    char.level = UnitLevel("player")
    char.faction = UnitFactionGroup("player")
    char.ruleset = ns.CurrentRuleset() or char.ruleset
    char.race = select(2, UnitRace("player"))
    char.sex = UnitSex("player")
    char.lastSeen = time()
    char.guid = UnitGUID("player")

    char.professions = {}
    local slots = { GetProfessions() }
    for slot = 1, 5 do
        local index = slots[slot]
        if index then
            local name, icon, skill, maxSkill, _, _, skillLine = GetProfessionInfo(index)
            table.insert(char.professions, {
                name = name,
                icon = icon,
                skill = skill,
                maxSkill = maxSkill,
                skillLine = skillLine,
                kind = SLOT_KINDS[slot],
            })
        end
    end

    ns.ReadKnownAtLogin()
    ns.RefreshWindow()
end

-- Logging in fires a burst of skill events; scan once a second later.
local scanPending = false
function ns.ScanSoon()
    if scanPending then return end
    scanPending = true
    C_Timer.After(1, function()
        scanPending = false
        ns.ScanCharacter()
    end)
end

ns.L = setmetatable({}, { __index = function(_, phrase) return phrase end })
function ns.TrackerHostSettings() return ns.db and ns.db.tracker end

local events = CreateFrame("Frame")

local handlers = {}

function handlers.ADDON_LOADED(name)
    -- Blizzard's profession window loads the first time it's opened.
    if name == "Blizzard_Professions" then ns.ProfessionCard.Init() return end
    if name ~= ADDON_NAME then return end
    local isNew = AltisanDB == nil
    AltisanDB = AltisanDB or {}
    local window = AltisanDB.window
    if window and window.card == false and window.planCard == nil then window.planCard = false end
    FillDefaults(AltisanDB, DEFAULTS)
    AltisanDB.window.style, AltisanDB.window.look = nil, nil
    ns.ForgetOldScans(AltisanDB)
    ns.Merchant.MoveFavorPrices(AltisanDB, ns.Favor.CURRENCY)
    ns.FixRulesets(AltisanDB)
    if not AltisanDB.tooltips.reachMoved then
        if AltisanDB.tooltips.reach == 50 then AltisanDB.tooltips.reach = 20 end
        AltisanDB.tooltips.reachMoved = true
    end
    -- Every save holds the old default, so changing DEFAULTS alone moves nothing.
    if not AltisanDB.list.rulesetsMoved then
        AltisanDB.list.otherRealms = false
        AltisanDB.list.rulesetsMoved = true
    end
    ns.DropOldErrors(AltisanDB, ns.WhatsNew.CHANGES[1].version)
    ns.db = AltisanDB
    for _, e in ipairs(early) do KeepError(e.message, e.stack) end
    ns.WhatsNew.Init(AltisanDB, isNew)
end

function handlers.PLAYER_LOGIN()
    MoveOldRecord()
    ns.MergeRealmKeys(ns.db)
    ns.Roster.AtLogin()
    ns.ScanCharacter()
    ns.CreateMinimapButton()
    ns.CreateSettings()
    ns.ItemTooltip.Init()
    ns.Bags.ScanBags()
    ns.Mail.Init()
    ns.Tracking.SyncQuestLog()
    ns.Cooldowns.ReadItems(ns.CurrentCharacter())
    if C_AddOns.IsAddOnLoaded("Blizzard_Professions") then ns.ProfessionCard.Init() end
    ns.RedrawTracker()
end

function handlers.TRACKED_RECIPE_UPDATE(recipeID, tracked) ns.Tracking.OnTrackedRecipe(recipeID, tracked) end

function handlers.SKILL_LINES_CHANGED() ns.ScanSoon() end
function handlers.PLAYER_LEVEL_UP() ns.ScanSoon() end

function handlers.TRADE_SKILL_SHOW() ns.ScanProfessionSoon() end
function handlers.TRADE_SKILL_LIST_UPDATE() ns.ScanProfessionSoon() end
function handlers.NEW_RECIPE_LEARNED(recipeID) ns.OnRecipeLearned(recipeID) end
-- A craft can start a cooldown; the scan reads it while the window is open.
function handlers.UNIT_SPELLCAST_SUCCEEDED(unit)
    if unit == "player" and ProfessionsFrame and ProfessionsFrame:IsShown() then ns.ScanProfessionSoon() end
end
function handlers.BAG_UPDATE_COOLDOWN() ns.Cooldowns.ReadItems(ns.CurrentCharacter()) end

function handlers.BAG_UPDATE_DELAYED()
    ns.Bags.OnBagsChanged()
    ns.RedrawTracker()
end
function handlers.PLAYERBANKSLOTS_CHANGED() ns.Bags.OnBagsChanged() end
function handlers.BANKFRAME_OPENED() ns.Bags.OnBankOpened() end
function handlers.BANKFRAME_CLOSED() ns.Bags.OnBankClosed() end
function handlers.TRAINER_SHOW() ns.Trainers.Read(true) end
function handlers.TRAINER_UPDATE() ns.Trainers.Read() end
function handlers.TRAINER_CLOSED() ns.Trainers.PutFiltersBack() end
function handlers.MERCHANT_SHOW() ns.Merchant.Read() end
function handlers.MERCHANT_UPDATE() ns.Merchant.Read() end
-- Auctionator's prices change there.
function handlers.AUCTION_HOUSE_CLOSED() ns.RefreshWindow() end
function handlers.MAIL_SHOW() ns.Mail.OnShow() end
function handlers.MAIL_INBOX_UPDATE() ns.Mail.Read() end
function handlers.MAIL_CLOSED() ns.Mail.OnClosed() end
function handlers.MAIL_SEND_SUCCESS() ns.Mail.OnSendSuccess() end
function handlers.MAIL_FAILED() ns.Mail.OnSendFailed() end

function handlers.ACHIEVEMENT_EARNED()
    ns.Legacy.Forget()
    ns.RefreshWindow()
end

for event in pairs(handlers) do
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        events:RegisterUnitEvent(event, "player")
    else
        events:RegisterEvent(event)
    end
end
local listeners = {}
function ns.OnEvent(event, fn)
    if not listeners[event] then
        listeners[event] = {}
        if not handlers[event] then events:RegisterEvent(event) end
    end
    table.insert(listeners[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
    if handlers[event] then handlers[event](...) end
    for _, fn in ipairs(listeners[event] or {}) do fn(...) end
end)
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    ns.OnEvent(event, function(addon, fn) pcall(ns.KeepBlocked, event, addon, fn) end)
end

BINDING_HEADER_ALTISAN = ns.TITLE
BINDING_NAME_ALTISAN_TOGGLE = "Open Altisan"
function Altisan_ToggleWindow() ns.ToggleWindow() end

SLASH_ALTISAN1 = "/altisan"
SLASH_ALTISAN2 = "/alt"
SlashCmdList.ALTISAN = function(msg)
    msg = strtrim(tostring(msg or "")):lower()
    local width, height = msg:match("^size%s+(%d+)%s*[x%s]%s*(%d+)$")
    if msg == "size" or width then
        local w, h, pw, ph = ns.SetWindowSize(tonumber(width), tonumber(height))
        print(("%s: the window is %d x %d (%d x %d pixels on your screen). /alt size 1140 600 sets it.")
            :format(ns.TITLE, w, h, pw, ph))
    elseif msg == "minimap" then
        ns.SetMinimapShown(ns.db.minimap.hide)
    elseif msg == "debug" then
        ns.DebugProfession()
    elseif msg == "check" then
        ns.RunChecks()
    elseif msg == "errors" then
        ns.ShowDebugText(ns.TITLE .. " errors", ns.ErrorLines(), true)
    else
        ns.ToggleWindow()
    end
end
