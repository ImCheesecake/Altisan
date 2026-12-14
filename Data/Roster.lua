-- Roster.lua: which saved characters the game still names. One it no longer names (deleted) is
-- put away with its tracked crafts, and comes back when the game names it again.

local _, ns = ...

local Roster = {}
ns.Roster = Roster

local FIRST_CHECK, SECOND_CHECK = 5, 60
local MAX_NAMES = 20
local MISSES = 2

local missed = {}
local atLogin = {}

local function Named(char)
    local flag = Enum.AutoCompleteEntryFlag and Enum.AutoCompleteEntryFlag.AccountCharacter
    local ask = C_AutoComplete and C_AutoComplete.GetAutoCompleteResults
    if not (flag and ask and char.name and char.fullName) then return nil end
    local ok, results = pcall(ask, char.name, MAX_NAMES, strlenutf8(char.name), true, flag, 0)
    if not ok or type(results) ~= "table" then return nil end
    for _, result in ipairs(results) do
        if result.name == char.fullName then return true end
    end
    return false
end

local function WithKey(list, key)
    local out = {}
    for _, entry in ipairs(list) do
        if entry.key == key then out[#out + 1] = entry end
    end
    return out
end

function Roster.PutAway(key)
    local db = ns.db
    if key == ns.CharacterKey() or not db.characters[key] then return end
    db.gone[key] = { char = db.characters[key], notPlayed = db.notPlayed[key], questLog = db.questLog[key],
                     planRoutes = db.planRoutes[key], tracked = WithKey(db.tracked, key), plans = WithKey(db.plans, key) }
    ns.ForgetCharacter(key)
end

function Roster.Restore(key)
    local db = ns.db
    local kept = db.gone[key]
    if not kept or db.characters[key] then return end
    db.gone[key] = nil
    db.characters[key] = kept.char
    db.notPlayed[key], db.questLog[key], db.planRoutes[key] = kept.notPlayed, kept.questLog, kept.planRoutes
    for _, entry in ipairs(kept.tracked) do db.tracked[#db.tracked + 1] = entry end
    for _, entry in ipairs(kept.plans) do db.plans[#db.plans + 1] = entry end
    ns.ItemUses.Forget()
    ns.RefreshWindow()
end

-- An empty list proves nothing (not loaded yet): act only once it has named a saved character,
-- and only on a character it left out twice.
function Roster.Check(after)
    local db, me = ns.db, ns.CharacterKey()
    local seen, missing, back = 0, {}, {}
    for key, char in pairs(db.characters) do
        local named = Named(char)
        if named then
            seen, missed[key] = seen + 1, nil
        elseif named == false and key ~= me then
            missing[#missing + 1] = key
        end
    end
    for key, kept in pairs(db.gone) do
        if Named(kept.char) then back[#back + 1] = key end
    end
    for _, key in ipairs(back) do Roster.Restore(key) end
    if after then atLogin[#atLogin + 1] = ("%d s: %d named, %d not"):format(after, seen + #back, #missing) end
    if seen + #back == 0 then return end
    for _, key in ipairs(missing) do
        missed[key] = (missed[key] or 0) + 1
        if missed[key] >= MISSES then
            local name = ns.UI.CharName(db.characters[key], key)
            Roster.PutAway(key)
            ns.Friends.Say(("The game no longer lists %s as one of your characters, so Altisan hid it. "
                .. "It comes back if the game lists it again."):format(name))
        end
    end
end

-- A rename keeps the GUID, so the same GUID under another name is this character's old record.
function Roster.AtLogin()
    local db, me, guid = ns.db, ns.CharacterKey(), UnitGUID("player")
    local mine = {}
    for key, kept in pairs(db.gone) do
        if key == me or (guid and kept.char.guid == guid) then mine[#mine + 1] = key end
    end
    for _, key in ipairs(mine) do Roster.Restore(key) end
    local old
    for key, char in pairs(db.characters) do
        if key ~= me and guid and char.guid == guid then old = key end
    end
    if old then ns.MoveCharacter(old, me) end
    for _, after in ipairs({ FIRST_CHECK, SECOND_CHECK }) do
        C_Timer.After(after, function() Roster.Check(after) end)
    end
end

function Roster.Lines()
    local db, lines = ns.db, {}
    local ANSWER = { [true] = "named", [false] = "not named" }
    for key, char in pairs(db.characters) do
        lines[#lines + 1] = ("%s: %s"):format(key, ANSWER[Named(char)] or "no answer")
    end
    for key, kept in pairs(db.gone) do
        lines[#lines + 1] = ("%s: put away, %s"):format(key, ANSWER[Named(kept.char)] or "no answer")
    end
    table.sort(lines)
    lines[#lines + 1] = "After login: " .. (#atLogin > 0 and table.concat(atLogin, "; ") or "not checked yet")
    return lines
end
