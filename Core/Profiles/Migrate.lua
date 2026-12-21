-- Migrate.lua: copies Smart Reminders 1.x saved data (NaowhUI_SmartRemindersDB) into this one, once.
local ns = _G.NaowhSmartReminders

local OLD_BUILD = "1.x"
local PLACEHOLDER_TRASH_TEXT = "Use a defensive"
local CALLOUT_PREFIX = "^[Uu]se%s+(.+)$"
local DROPPED = { "callLog", "chargeAudit", "bwCatalogue", "trace", "textPos", "showBar", "coveredSkipDefaultOn" }
local OLD_DEFAULTS = {
    enabled = false, showIcon = false, showText = false, soundOn = false, soundKey = "none",
    fallbackOn = false, coveredSkip = true, coveredCastWindow = 6, leadTime = 3, lingerSec = 3,
    cdmGlow = false, voiceOn = false, voiceNone = "Call for external", externalChat = false,
    voiceVol = 100, iconSize = 64, textSize = 21, textSide = "BOTTOM", bossSource = "timeline",
}
local ACCOUNT_KEYS = { "windowScale", "healerRemindersEnabled", "minimap", "muteNpcDialogue" }

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = Copy(val) end
    return out
end

local function ListsToPresets(t)
    if type(t.lists) ~= "table" or next(t.lists) == nil or type(t.presets) == "table" then return end
    t.presets, t.activePreset = {}, t.activePreset or {}
    for spec, list in pairs(t.lists) do
        t.presets[spec] = { p1 = { name = "Default", list = list } }
        t.activePreset[spec] = "p1"
    end
end

local function CleanCallouts(t)
    if type(t.callouts) ~= "table" then return end
    for id, text in pairs(t.callouts) do
        local bare = type(text) == "string" and text:match(CALLOUT_PREFIX)
        if bare then t.callouts[id] = bare end
    end
end

local function CleanTrashRules(t)
    if type(t.integrationRules) ~= "table" then return end
    for _, rules in pairs(t.integrationRules) do
        for _, rule in pairs(type(rules) == "table" and rules or {}) do
            if type(rule) == "table" and type(rule.display) == "table" and type(rule.trigger) == "table"
                and rule.trigger.type == "exboss" and rule.display.text == PLACEHOLDER_TRASH_TEXT then
                rule.display.text = ""
            end
        end
    end
end

local function DropChains(t)
    if type(t.presets) ~= "table" then return end
    for _, presets in pairs(t.presets) do
        for _, preset in pairs(type(presets) == "table" and presets or {}) do
            if type(preset) == "table" then preset.chain = nil end
        end
    end
end

local function Convert(old)
    local t = Copy(old)
    ListsToPresets(t)
    t.lists = nil
    CleanCallouts(t)
    CleanTrashRules(t)
    DropChains(t)
    -- 1.x's Play a Sound was the game-played tank hit sound, which is its own switch here.
    if t.soundOn == true then t.tankHitSound = true end
    if not t.coveredSkipDefaultOn then t.coveredSkip = true end
    for _, key in ipairs(DROPPED) do t[key] = nil end
    for key, value in pairs(OLD_DEFAULTS) do
        if t[key] == value then t[key] = nil end
    end
    return t
end

local function Fill(into, from)
    if type(from) ~= "table" then return end
    for k, v in pairs(from) do
        if into[k] == nil then into[k] = Copy(v) end
    end
end

local function Migrate(old, sv)
    for name, root in pairs(old.profiles) do
        local mine = sv.profiles[name]
        if type(name) == "string" and type(root) == "table" and type(root.tankReminder) == "table"
            and (mine == nil or (type(mine) == "table" and next(mine) == nil)) then
            sv.profiles[name] = { tankReminder = Convert(root.tankReminder) }
        end
    end
    if type(sv.charActive) ~= "table" then sv.charActive = {} end
    Fill(sv.charActive, old.charActive)
    if type(sv.specProfile) ~= "table" then sv.specProfile = {} end
    Fill(sv.specProfile, old.specProfile)
    if sv.defaultProfile == nil and type(old.defaultProfile) == "string" then sv.defaultProfile = old.defaultProfile end
    if sv.autoSpecProfile == nil then sv.autoSpecProfile = old.autoSpecProfile == true or nil end
    if type(sv.account) ~= "table" then sv.account = {} end
    if type(old.account) == "table" then
        for _, key in ipairs(ACCOUNT_KEYS) do
            if sv.account[key] == nil then sv.account[key] = Copy(old.account[key]) end
        end
    end
end

function ns.MigrateOldData()
    local old, sv = _G.NaowhUI_SmartRemindersDB, _G.NaowhSmartRemindersDB
    if type(old) ~= "table" or type(old.profiles) ~= "table" then return false end
    if type(sv) ~= "table" then
        sv = {}
        _G.NaowhSmartRemindersDB = sv
    end
    if sv.migratedFrom then return false end
    if type(sv.profiles) ~= "table" then sv.profiles = {} end
    Migrate(old, sv)
    sv.migratedFrom = OLD_BUILD
    return true
end

ns.MigrateOldData()
