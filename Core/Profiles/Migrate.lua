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
-- Nek'zali the Soulcoiler's Possession Barrage: the Adventure Guide's ID, and the one it is timed by.
local JOURNAL_BARRAGE, TIMED_BARRAGE = 1284103, 1292036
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

-- 1.x's Play a Sound was the game-played tank hit sound, which is its own switch here.
function ns.SplitSoundSwitch(t)
    if t.soundOn == true then t.tankHitSound, t.soundOn = true, nil end
end

local function Convert(old)
    local t = Copy(old)
    ListsToPresets(t)
    t.lists = nil
    CleanCallouts(t)
    CleanTrashRules(t)
    DropChains(t)
    ns.SplitSoundSwitch(t)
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

local function Slot(all, spec, enc)
    all[spec] = all[spec] or {}
    all[spec][enc] = all[spec][enc] or {}
    return all[spec][enc]
end

-- The first 1.x builds saved abilities as [encounterID][spellID], without a spec. They go to the specs they name, or
-- to the one being played. Encounter IDs are text and spell IDs numbers, which tells the two shapes apart.
local function SplitBySpec(all, spec)
    local out, found = {}, false
    for key, inner in pairs(all) do
        if type(next(inner)) == "number" then
            found = true
            for sid, binding in pairs(inner) do
                local specs = binding.scope and binding.scope.specs
                for owner in pairs(specs and next(specs) and specs or { [spec] = true }) do
                    local slot = Slot(out, tostring(owner), key)
                    slot[sid] = slot[sid] or Copy(binding)
                end
            end
        end
    end
    if not found then return all, false end
    for key, inner in pairs(all) do
        if type(next(inner)) ~= "number" then
            for enc, bySpell in pairs(inner) do
                local slot = Slot(out, key, enc)
                for sid, binding in pairs(bySpell) do slot[sid] = binding end
            end
        end
    end
    return out, true
end

-- 1.x offered an ability shared by role or class to every spec it named that had no settings of its own for it.
local function ShareOut(all)
    local shared = {}
    for _, byEnc in pairs(all) do
        for enc, bySpell in pairs(byEnc) do
            for sid, binding in pairs(bySpell) do
                if binding.scope then
                    shared[#shared + 1] = { enc = enc, sid = sid, binding = binding,
                        roles = binding.scope.roles or {}, classes = binding.scope.classes or {} }
                    binding.scope = nil
                end
            end
        end
    end
    if #shared == 0 then return false end
    for classID = 1, GetNumClasses() do
        local _, class = GetClassInfo(classID)
        for i = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
            local spec, _, _, _, role = GetSpecializationInfoForClassID(classID, i)
            for _, share in ipairs(shared) do
                if share.roles[role] or share.classes[class] then
                    local slot = Slot(all, tostring(spec), share.enc)
                    slot[share.sid] = slot[share.sid] or Copy(share.binding)
                end
            end
        end
    end
    return true
end

local function RenameBarrage(all)
    for _, byEnc in pairs(all) do
        for _, bySpell in pairs(byEnc) do
            if bySpell[JOURNAL_BARRAGE] then
                bySpell[TIMED_BARRAGE] = bySpell[TIMED_BARRAGE] or bySpell[JOURNAL_BARRAGE]
                bySpell[JOURNAL_BARRAGE] = nil
            end
        end
    end
end

-- Brings ability settings saved or shared by 1.x up to date. It needs the spec to be known.
function ns.UpgradeBindings(t)
    local spec = ns.CurrentSpec()
    if not t.abilityBindings or spec == 0 then return false end
    local split
    t.abilityBindings, split = SplitBySpec(t.abilityBindings, tostring(spec))
    local shared = ShareOut(t.abilityBindings)
    RenameBarrage(t.abilityBindings)
    return split or shared
end

ns.OnApply(function()
    if ns.UpgradeBindings(ns.DB()) then ns.UI:RefreshPage(true) end
end)
