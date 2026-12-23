-- ItemQuests.lua: which quests ask for an item, of those the character you're on has in the log or
-- can still do.

local _, ns = ...

local Quests = {}
ns.ItemQuests = Quests

local SIDE_RACES = { A = { 1, 3, 4, 7 }, H = { 2, 5, 6, 8 } }
local LAST_CLASSIC_RACE = 8
-- Forever's own races don't sit at their race ID in a mask.
local FOREVER_RACE_BIT = { [95] = 33, [96] = 34 }

-- Quests the server had no data for: the library lists Classic's, not what Forever kept.
local missing, asked = {}, {}

local function HasID(mask, id) return math.floor(mask / 2 ^ (id - 1)) % 2 == 1 end

local function ForMyRace(mask)
    if mask == 0 then return true end
    local race = select(3, UnitRace("player"))
    if race and race <= LAST_CLASSIC_RACE then return HasID(mask, race) end
    if FOREVER_RACE_BIT[race] and HasID(mask, FOREVER_RACE_BIT[race]) then return true end
    -- Classic's masks lack Forever's own races: they get what their whole side gets.
    for _, id in ipairs(SIDE_RACES[ns.Places.SideOf()] or {}) do
        if not HasID(mask, id) then return false end
    end
    return true
end

local function ForMyClass(mask)
    local class = select(3, UnitClass("player"))
    return mask == 0 or not class or HasID(mask, class)
end

-- Some quests only one side's NPCs give have no race mask.
local function GivenOnMySide(givers)
    if #givers.npcs == 0 or #givers.objects + #givers.items > 0 then return true end
    for _, npcID in ipairs(givers.npcs) do
        local npc = ns.Places.NPC(npcID)
        if not npc or ns.Places.OnMySide(npc.friendlyToFaction) then return true end
    end
    return false
end

local function HandedIn(questID)
    return C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(questID) or false
end

local function CanStillDo(questID, quest)
    if quest.hidden or quest.held or missing[questID] or HandedIn(questID) then return false end
    for _, other in ipairs(quest.exclusiveTo) do
        if HandedIn(other) then return false end
    end
    return ForMyRace(quest.requiredRaces) and ForMyClass(quest.requiredClasses)
        and GivenOnMySide(quest.startedBy)
        and (not quest.requiredSkill or ns.CharProfession(ns.CurrentCharacter(), quest.requiredSkill.skill) ~= nil)
end

-- Wrong until the game has the quest's data, so only asked once it has a name.
local function Grey(questID)
    return C_QuestLog.IsQuestTrivial and C_QuestLog.IsQuestTrivial(questID) or false
end

local function TitlesInLog()
    local titles = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader then titles[info.questID] = info.title end
    end
    return titles
end

local function Needed(quest, itemID)
    for _, item in ipairs(quest.objectives.items) do
        if item.id == itemID then return item.count end
    end
end

local function MostFirst(a, b)
    if a.need ~= b.need then return a.need > b.need end
    return a.name < b.name
end

-- Each city has its own "A Donation of Wool": one line for the same name.
local function AddOnce(list, byName, name, need)
    local quest = byName[name]
    if quest then
        quest.need = math.max(quest.need, need)
        return
    end
    byName[name] = { name = name, need = need }
    list[#list + 1] = byName[name]
end

local function ForeverQuest(row, itemID)
    return {
        held = row.held, exclusiveTo = {}, requiredRaces = row.races, requiredClasses = row.classes,
        requiredSkill = row.skill and { skill = row.skill },
        startedBy = { npcs = row.givers, objects = {}, items = {} },
        objectives = { items = { { id = itemID, count = row.items[itemID] } } },
    }
end

local function Asking(db, itemID)
    local quests = {}
    for _, questID in ipairs(db:GetQuestsInvolvingItem(itemID) or {}) do quests[questID] = db:GetQuest(questID) end
    for questID, row in pairs(ns.QuestieForever and ns.QuestieForever.quests or {}) do
        if row.items[itemID] then quests[questID] = ForeverQuest(row, itemID) end
    end
    return quests
end

function Quests.For(itemID)
    local inLog, open, loading = {}, {}, false
    local logNames, openNames = {}, {}
    local db = ns.Places.QuestDB()
    if not (db and C_QuestLog) then return inLog, open, loading end
    local titles = TitlesInLog()
    for questID, quest in pairs(Asking(db, itemID)) do
        local need = Needed(quest, itemID)
        if need and titles[questID] then
            AddOnce(inLog, logNames, titles[questID], need)
        elseif need and CanStillDo(questID, quest) then
            asked[questID] = true
            local name = ns.Places.QuestTitle(questID)
            if name then
                asked[questID] = nil
                if not Grey(questID) then AddOnce(open, openNames, name, need) end
            elseif not missing[questID] then
                loading = true
            end
        end
    end
    for i = #open, 1, -1 do
        if logNames[open[i].name] then table.remove(open, i) end
    end
    table.sort(inLog, MostFirst)
    table.sort(open, MostFirst)
    return inLog, open, loading
end

function Quests.OnLoaded(questID, success)
    if not asked[questID] then return false end
    asked[questID] = nil
    if not success or not C_QuestLog.GetTitleForQuestID(questID) then missing[questID] = true end
    return true
end
