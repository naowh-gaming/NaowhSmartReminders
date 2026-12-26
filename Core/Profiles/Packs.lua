-- Packs.lua: pack strings (NSRPACK2:), the kind Smart Reminders 1.x shares and naowh.gg hands out: read as profile
-- strings, and written. naowh.gg signs either kind for the account that downloads it.
local ns = _G.NaowhSmartReminders

local PREFIX = "NSRPACK2:"
local PACK_FORMAT = 1
local PROFILE_FORMAT = 1
local LICENSE_MARKER = ":LIC1:"
local MAX_NODES = 100000
local LIMITS = { maxChars = 1000000, maxBytes = 4194304, maxDepth = 32, maxValues = 1000000 }
local MAX_DEPTH = 32
local MAX_RULES = 500
local MAX_NAME = 120
local MAX_TEXT = 200
local FLAT_VALUES = { activePreset = "string", bossLists = "table", callouts = "string", audioOff = "boolean",
    bossPreset = "string", bossOff = "boolean", sounds = "string", disabled = "boolean" }
local NESTED = { "presets", "customReminders", "raidReminders", "integrationRules" }
local TABLES = { "abilityBindings", "presets", "customReminders", "raidReminders", "integrationRules", "activePreset",
    "bossLists", "callouts", "audioOff", "bossPreset", "bossOff", "sounds", "disabled" }
local ENTRY_TABLES = { "trigger", "display", "target", "list", "together", "scope" }
local SCOPE_SETS = { "roles", "classes", "specs" }
local TARGET_SETS = { "roles", "classes", "specs", "names", "subgroups" }
local COLOR_FIELDS = { r = "number", g = "number", b = "number", a = "number" }
local POS_FIELDS = { point = "string", relPoint = "string", x = "number", y = "number" }
local TARGET_FIELDS = { all = "boolean", kind = "string", value = "string|number" }
local TRIGGER_FIELDS = { type = "string", spellID = "number", delay = "number|string",
    stage = "number", leadTime = "number", timeleft = "number", counter = "string|number",
    target = "string", auraEvent = "string", mapID = "number" }
local DISPLAY_FIELDS = { type = "string", text = "string", spellID = "number", dur = "number",
    sound = "string", tts = "boolean", glowTarget = "string", hideAfterCastID = "number" }
local ENTRY_FIELDS = { name = "string", enabled = "boolean", specID = "number", healerReminder = "boolean",
    preset = "string", mode = "string", defensive = "boolean", dur = "number",
    text = "string", sound = "string", abilitySpellID = "number", leadTime = "number", removed = "boolean",
    countdown = "string", countdownText = "string", abilityType = "string", timer = "string" }
local AURA_TARGETS = { player = true, party = true, boss = true, enemy = true }
local RACIALS = { ["voice:stoneform-ready"] = true, ["voice:shadowmeld-ready"] = true }
local AURA_EVENTS = { Added = true, ApplicationsIncreased = true, Removed = true }
local TEXT_NO_LIBRARIES = ns.L("The serializer libraries are missing from this build.")
local TEXT_DAMAGED = ns.L("The string is damaged: copy it again in full.")
local TEXT_TOO_BIG = ns.L("This string is too big.")
local TEXT_NEWER = ns.L("This pack needs a newer version of the addon.")
local TEXT_EMPTY = ns.L("The pack is empty.")
local TEXT_SEVERAL = ns.L("This string holds several profiles. Only a single-profile pack can be imported.")
local TEXT_A_PACK = ns.L("a pack")
local TEXT_ITS_CURATOR = ns.L("its curator")
local TEXT_NOTHING_TO_EXPORT = ns.L("There is nothing to export yet.")

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = Copy(val) end
    return out
end

local function PlainData(value, seen, depth, budget)
    local kind = type(value)
    if kind == "number" then return value == value and math.abs(value) < math.huge end
    if kind ~= "table" then return kind == "string" or kind == "boolean" end
    if seen[value] or depth > MAX_DEPTH then return false end
    seen[value] = true
    for k, v in pairs(value) do
        budget[1] = budget[1] - 1
        if budget[1] < 0 or (type(k) ~= "string" and type(k) ~= "number")
            or not PlainData(k, seen, depth + 1, budget) or not PlainData(v, seen, depth + 1, budget) then
            return false
        end
    end
    seen[value] = nil
    return true
end

local function Fields(t, schema)
    if type(t) ~= "table" then return false end
    for key, kinds in pairs(schema) do
        local v = t[key]
        if v ~= nil and not ("|" .. kinds .. "|"):find("|" .. type(v) .. "|", 1, true) then return false end
    end
    return true
end

local function FlagMap(t)
    if t == nil then return true end
    if type(t) ~= "table" then return false end
    for _, flag in pairs(t) do
        if type(flag) ~= "boolean" then return false end
    end
    return true
end

local function Whole(v, lo, hi)
    return type(v) == "number" and v >= lo and v <= hi and v % 1 == 0
end

local function Between(v, lo, hi)
    return type(v) == "number" and v >= lo and v <= hi
end

local function SpellList(t)
    if type(t) ~= "table" then return false end
    local count = 0
    for index, sid in pairs(t) do
        if not Whole(index, 1, math.huge) or not Whole(sid, 1, math.huge) then return false end
        count = count + 1
    end
    for i = 1, count do
        if t[i] == nil then return false end
    end
    return true
end

local function ValidEntry(entry)
    if not Fields(entry, ENTRY_FIELDS) then return false end
    for _, key in ipairs(ENTRY_TABLES) do
        if entry[key] ~= nil and type(entry[key]) ~= "table" then return false end
    end
    if entry.list and not SpellList(entry.list) then return false end
    if not FlagMap(entry.together) then return false end
    if entry.trigger and not Fields(entry.trigger, TRIGGER_FIELDS) then return false end
    local display = entry.display
    if display and (not Fields(display, DISPLAY_FIELDS) or (display.color and not Fields(display.color, COLOR_FIELDS))) then
        return false
    end
    if entry.color and not Fields(entry.color, COLOR_FIELDS) then return false end
    for _, key in ipairs(entry.scope and SCOPE_SETS or {}) do
        if not FlagMap(entry.scope[key]) then return false end
    end
    local target = entry.target
    if target then
        if not Fields(target, TARGET_FIELDS) then return false end
        for _, key in ipairs(TARGET_SETS) do
            if not FlagMap(target[key]) then return false end
        end
        if target.kind and target.kind ~= "all" and target.value == nil then return false end
    end
    return true
end

local function ValidRule(r)
    if type(r) ~= "table" or type(r.trigger) ~= "table" or type(r.display) ~= "table" then return false end
    local t, d = r.trigger, r.display
    if t.type ~= "exboss" and t.type ~= "auraSound" then return false end
    if not Whole(t.spellID, 1, 100000000) or not Whole(t.mapID, 0, 1000000) then return false end
    if type(r.name) ~= "string" or #r.name > MAX_NAME then return false end
    if r.enabled ~= nil and type(r.enabled) ~= "boolean" then return false end
    if r.healerReminder ~= nil and type(r.healerReminder) ~= "boolean" then return false end
    if not Between(d.dur, 1, 15) or type(d.text) ~= "string" or #d.text > MAX_TEXT then return false end
    if d.sound ~= nil and (type(d.sound) ~= "string" or #d.sound > MAX_TEXT) then return false end
    for _, key in ipairs({ "tts", "castRepeat", "castAudio" }) do
        if d[key] ~= nil and type(d[key]) ~= "boolean" then return false end
    end
    if d.type ~= "icon" and d.type ~= "text" then return false end
    if d.spellID ~= nil and not Whole(d.spellID, 1, 100000000) then return false end
    if r.preset ~= nil and (type(r.preset) ~= "string" or #r.preset > MAX_NAME) then return false end
    if r.abilityType ~= nil and type(r.abilityType) ~= "string" then return false end
    if r.mode ~= nil and r.mode ~= "sound" then return false end
    if r.text ~= nil and (type(r.text) ~= "string" or #r.text > MAX_TEXT) then return false end
    if RACIALS[d.sound] and (t.type ~= "auraSound" or t.target ~= "player") then return false end
    if t.type == "exboss" then return Between(t.timeleft, 0, 30) end
    return AURA_TARGETS[t.target] == true and AURA_EVENTS[t.auraEvent] == true
        and type(d.sound) == "string" and d.sound ~= "none" and d.sound ~= ""
end

ns.ValidIntegrationRule = ValidRule

local function ValidNested(field, inner, bindingsBySpec)
    if field == "integrationRules" then
        local count = 0
        for uid, rule in pairs(inner) do
            count = count + 1
            if type(uid) ~= "string" or count > MAX_RULES or not ValidRule(rule) then return false end
        end
        return true
    end
    for _, entry in pairs(inner) do
        if type(entry) ~= "table" then return false end
        if field == "abilityBindings" and bindingsBySpec ~= false then
            for _, binding in pairs(entry) do
                if not ValidEntry(binding) then return false end
            end
        elseif not ValidEntry(entry) then
            return false
        end
    end
    return true
end

local function Keep(t, Valid)
    for key, v in pairs(t) do
        if not Valid(v) then t[key] = nil end
    end
end

local function Fits(v, default)
    if type(v) ~= type(default) then return false end
    if type(v) ~= "table" then return true end
    for key, inner in pairs(default) do
        if v[key] ~= nil and not Fits(v[key], inner) then return false end
    end
    return true
end

local function IsTable(v) return type(v) == "table" end

-- Drops whatever in a profile string's reminders has the wrong type, so a damaged string cannot break a profile.
local function DropBroken(tr)
    for key, default in pairs(ns.Reminders.DEFAULTS) do
        if tr[key] ~= nil and not Fits(tr[key], default) then tr[key] = nil end
    end
    for key, v in pairs(tr) do
        -- Where each display was moved to; none of these has a default.
        if type(key) == "string" and key:find("[pP]os$") and not Fields(v, POS_FIELDS) then tr[key] = nil end
    end
    for _, field in ipairs(TABLES) do
        if tr[field] ~= nil and not IsTable(tr[field]) then tr[field] = nil end
    end
    for field, want in pairs(FLAT_VALUES) do
        Keep(tr[field] or {}, function(v) return type(v) == want and (field ~= "bossLists" or SpellList(v)) end)
    end
    for _, field in ipairs(NESTED) do
        Keep(tr[field] or {}, IsTable)
        for _, inner in pairs(tr[field] or {}) do
            Keep(inner, field == "integrationRules" and ValidRule or ValidEntry)
        end
    end
    Keep(tr.abilityBindings or {}, IsTable)
    for _, byEnc in pairs(tr.abilityBindings or {}) do
        Keep(byEnc, IsTable)
        for enc, bySpell in pairs(byEnc) do
            -- 1.x's first builds had the spell here, not the encounter.
            if type(enc) == "string" then
                Keep(bySpell, ValidEntry)
            elseif not ValidEntry(bySpell) then
                byEnc[enc] = nil
            end
        end
    end
end

local function ValidData(data)
    if not PlainData(data, {}, 0, { MAX_NODES }) then return false end
    for _, field in ipairs(TABLES) do
        local t = data[field]
        if t ~= nil and type(t) ~= "table" then return false end
        for _, inner in pairs(t or {}) do
            local want = FLAT_VALUES[field]
            if want then
                if type(inner) ~= want or (field == "bossLists" and not SpellList(inner)) then return false end
            elseif type(inner) ~= "table" or not ValidNested(field, inner, data.bindingsBySpec) then
                return false
            end
        end
    end
    local settings = data.settings
    if settings == nil then return true end
    return type(settings) == "table" and (settings.pos == nil or Fields(settings.pos, POS_FIELDS))
end

local function ApplySettings(tr, settings)
    local defaults = ns.Reminders.DEFAULTS
    for k, v in pairs(settings) do
        if type(k) == "string" and k:find("[pP]os$") and Fields(v, POS_FIELDS) then
            tr[k] = Copy(v)
        elseif defaults[k] ~= nil and Fits(v, defaults[k])
            and not (k == "coveredSkip" and settings.coveredSkipDefaultOn == nil) then
            tr[k] = Copy(v)
        end
    end
    if settings.tankHitSound == nil then ns.SplitSoundSwitch(tr) end
end

local function Profile(payload)
    local data, tr = payload.data, {}
    for _, field in ipairs(TABLES) do
        if type(data[field]) == "table" then tr[field] = Copy(data[field]) end
    end
    if type(data.settings) == "table" then ApplySettings(tr, data.settings) end
    if type(data.leadTime) == "number" then tr.leadTime = data.leadTime end
    if type(data.voiceNone) == "string" and data.voiceNone ~= "" then tr.voiceNone = data.voiceNone end
    tr.bindingsBySpec = data.bindingsBySpec ~= false
    tr.importedPack = {
        name = tostring(payload.name or TEXT_A_PACK),
        author = tostring(payload.author or TEXT_ITS_CURATOR),
        licensed = payload.licensed or nil,
    }
    return tr
end

local function Unpack(text)
    local payload, why = ns.Shared.Decode.String(text, LIMITS)
    if why == "missing" then return nil, TEXT_NO_LIBRARIES end
    if why == "big" then return nil, TEXT_TOO_BIG end
    if type(payload) ~= "table" then return nil, TEXT_DAMAGED end
    return payload
end

local function DecodePack(text, licensed)
    local payload, why = Unpack(text:sub(#PREFIX + 1))
    if not payload then return nil, why end
    if payload.format ~= PACK_FORMAT then return nil, TEXT_NEWER end
    payload.licensed = licensed
    if type(payload.profiles) == "table" and next(payload.profiles) ~= nil then return nil, TEXT_SEVERAL end
    if type(payload.data) ~= "table" then return nil, TEXT_EMPTY end
    if not ValidData(payload.data) then return nil, TEXT_DAMAGED end
    local Text = ns.Shared.Decode.Text
    return {
        format = PROFILE_FORMAT, name = Text(payload.name, MAX_NAME), author = Text(payload.author, MAX_NAME),
        made = Text(payload.made, MAX_NAME), pack = true, licensed = payload.licensed,
        parts = { settings = { tankReminder = Profile(payload) } },
    }
end

local DecodeProfile = ns.DecodeProfile

-- trusted: a string this account has already imported, whose licence may have run out since.
function ns.DecodeProfile(text, trusted)
    local plain = (text or ""):gsub("%s", "")
    local body, licensed = plain, nil
    local at = plain:find(LICENSE_MARKER, 1, true)
    if at then
        if not trusted then
            local ok, err = ns.CheckPackLicense(plain:sub(at + #LICENSE_MARKER))
            if not ok then return nil, err end
        end
        body, licensed = plain:sub(1, at - 1), true
    end
    local pack = body:sub(1, #PREFIX) == PREFIX
    local payload, why
    if pack then payload, why = DecodePack(body, licensed) else payload, why = DecodeProfile(body) end
    if not payload then return nil, why end
    payload.text = plain
    local reminders = not pack and ns.Profiles.Reminders(payload)
    if reminders then
        DropBroken(reminders)
        if licensed then
            reminders.importedPack = { name = payload.name or TEXT_A_PACK, author = payload.author or TEXT_ITS_CURATOR,
                licensed = true }
        end
    end
    return payload
end

-- The profile in use as a pack string. 1.x refuses one with a debuff alert for a boss or an enemy.
function ns.ExportPack()
    local LS, LD = LibStub("LibSerialize", true), LibStub("LibDeflate", true)
    if not (LS and LD) then return nil, TEXT_NO_LIBRARIES end
    local root = ns.SettingsRoot()
    local locked = ns.Profiles.Lock(root)
    if locked then return nil, locked end
    local tr = ns.Reminders.Appearance.Merged(root.tankReminder or {})
    ns.UpgradeBindings(tr)
    local data = { bindingsBySpec = true, leadTime = tr.leadTime, voiceNone = tr.voiceNone }
    -- Without these the importer reads the switches as 1.x's, which meant something else.
    local settings, any = { coveredSkipDefaultOn = true, tankHitSound = tr.tankHitSound == true }, false
    for _, field in ipairs(TABLES) do
        if type(tr[field]) == "table" and next(tr[field]) then
            data[field], any = tr[field], true
        end
    end
    for key, value in pairs(tr) do
        if ns.Reminders.DEFAULTS[key] ~= nil or key:find("[pP]os$") then settings[key] = value end
    end
    if not any then return nil, TEXT_NOTHING_TO_EXPORT end
    data.settings = settings
    return PREFIX .. LD:EncodeForPrint(LD:CompressDeflate(LS:Serialize({ format = PACK_FORMAT,
        name = ns.ActiveProfileName(), author = UnitName("player"), made = date("%Y-%m-%d"), data = data })))
end
