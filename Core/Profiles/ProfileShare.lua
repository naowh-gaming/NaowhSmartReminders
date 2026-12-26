-- ProfileShare.lua: a whole profile as one string: what it holds, its export, decoding and import.
local ns = _G.NaowhSmartReminders

local PREFIX = "NSRPROFILE1:"
local FORMAT = 1
local MAX_DEPTH = 12
local MAX_VALUES = 200000
local LIMITS = { maxChars = 1000000, maxBytes = 4194304, maxDepth = 32, maxValues = 1000000 }
local TEXT_MAX = 64
local ZERO = "\0"
local DEFAULT_PROFILE = "Default"
local IMPORTED_PROFILE = ns.L("Imported Profile")
local SR_KEY = "tankReminder"
local LOOK = { "themePreset", "themeColors", "uiFont", "windowScale" }
local LOOK_TYPES = { themePreset = "string", themeColors = "table", uiFont = "string", windowScale = "number" }
local PARTS = {
    { key = "settings", label = "Settings", help = "Every reminder setting and where its frames sit",
      share = ns.L("Every reminder setting and where its frames sit.") },
    { key = "look", label = "Look", help = "Theme colors, font and window scale, for every profile",
      share = ns.L("Theme colors, font and window scale.") },
}
local API_PARTS = { settings = true, look = true }
local TEXT_NO_LIBRARIES = ns.L("The serializer libraries are missing from this build.")
local TEXT_TOO_BIG_PROFILE = ns.L("This profile is too big to share.")
local TEXT_TICK_PART = ns.L("Tick a part to share.")
local TEXT_NOTHING_TO_EXPORT = ns.L("There is nothing to export yet.")
local TEXT_LICENSED = ns.L("This profile came from %s, which is licensed to the account that downloaded it. It "
    .. "cannot be exported. Get your own copy from naowh.gg.")
local TEXT_FROM_PACK = ns.L("This profile contains an imported pack (%s by %s), so it cannot be shared onward. "
    .. "Build your own profile to share one.")
local TEXT_NOT_PROFILE = ns.L("This is not a Naowh Smart Reminders profile string.")
local TEXT_TOO_BIG = ns.L("This string is too big.")
local TEXT_DAMAGED = ns.L("The string is damaged: copy it again in full.")
local TEXT_NEWER = ns.L("This string is from a newer Naowh Smart Reminders: update first.")
local TEXT_SETTINGS = ns.L("%d areas")
local TEXT_NOTHING_TO_READ = ns.L("Nothing to read.")
local TEXT_IMPORT_FAILED = ns.L("Naowh Smart Reminders import failed: ")
local TEXT_NO_REMINDERS = ns.L("That string carries no reminders to merge.")
local TEXT_NO_TARGET = ns.L("That profile no longer exists.")
local TEXT_PICK_SPEC = ns.L("Tick at least one spec.")
local WHOLE_SPEC = { "presets", "activePreset", "abilityBindings", "integrationRules" }
local NO_SPEC = { "callouts", "audioOff" }
local PER_BOSS = { "bossPreset", "bossLists" }
local TEXT_SPEC_SWITCH_OFF = ns.L("Per-spec profile switching is off while every character shares '%s'; your spec "
    .. "choices are kept if you switch it back on.")

local Profiles = {}
ns.Profiles = Profiles

local function Codec()
    local LS = LibStub and LibStub("LibSerialize", true)
    local LD = LibStub and LibStub("LibDeflate", true)
    if LS and LD then return LS, LD end
end

local function Plain(v, depth, budget)
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
    if t ~= "table" or depth > MAX_DEPTH or budget.over then return nil end
    local out = {}
    for k, val in pairs(v) do
        budget.n = budget.n + 1
        if budget.n > MAX_VALUES then
            budget.over = true
            return nil
        end
        local kt = type(k)
        if kt == "string" or kt == "number" then out[k] = Plain(val, depth + 1, budget) end
    end
    return out
end

local function Swap(v, from, to)
    if v == from then return to end
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do out[Swap(k, from, to)] = Swap(val, from, to) end
    return out
end

local function Spot(v)
    return type(v) == "table" and type(v.x) == "number" and type(v.y) == "number"
        and type(v.point) == type(v.relPoint) and (v.point == nil or type(v.point) == "string")
end

local function Checked(values, defaults)
    local out = {}
    for k, v in pairs(values) do
        local d = defaults[k]
        if d == nil or type(v) == type(d) or (d == false and k:find("Pos$") and Spot(v)) then out[k] = v end
    end
    return out
end

local function CollectSettings(root, budget)
    local settings = {}
    for key, values in pairs(root) do
        if key == SR_KEY and type(values) == "table" then values = ns.Reminders.Appearance.Merged(values) end
        if type(values) == "table" and (key == SR_KEY or ns.ModuleDefaults(key)) then
            settings[key] = Plain(values, 1, budget)
        end
    end
    return next(settings) and settings or nil
end

local function CollectLook(account, budget)
    local look = {}
    for _, key in ipairs(LOOK) do
        if account[key] ~= nil then look[key] = Plain(account[key], 1, budget) end
    end
    return next(look) and look or nil
end

local function PackLock(settings)
    local pack = settings and type(settings[SR_KEY]) == "table" and settings[SR_KEY].importedPack
    if type(pack) ~= "table" then return nil end
    if pack.licensed then return TEXT_LICENSED:format(tostring(pack.name)) end
    return TEXT_FROM_PACK:format(tostring(pack.name), tostring(pack.author))
end

local function Collect(root)
    root = root or ns.SettingsRoot()
    local budget = { n = 0 }
    local parts = {}
    parts.settings = CollectSettings(root, budget)
    parts.look = CollectLook(ns.AccountSettings(), budget)
    return parts, budget.over
end

function ns.ExportProfile(wanted, profileName)
    local LS, LD = Codec()
    if not LS then return nil, TEXT_NO_LIBRARIES end
    local all, over = Collect(profileName and ns.ProfileTable(profileName))
    if over then return nil, TEXT_TOO_BIG_PROFILE end
    local parts = {}
    for key, data in pairs(all) do
        if not wanted or wanted[key] then parts[key] = data end
    end
    if not next(parts) then
        return nil, next(all) and TEXT_TICK_PART or TEXT_NOTHING_TO_EXPORT
    end
    local locked = PackLock(parts.settings)
    if locked then return nil, locked end
    local payload = {
        format = FORMAT, name = profileName or ns.ActiveProfileName(), author = UnitName("player"),
        made = date("%Y-%m-%d"), build = ns.CODE_BUILD, parts = parts,
    }
    return PREFIX .. LD:EncodeForPrint(LD:CompressDeflate(LS:Serialize(Swap(payload, 0, ZERO))))
end

function ns.DecodeProfile(text)
    text = (text or ""):gsub("%s", "")
    if text == "" then return nil end
    if text:sub(1, #PREFIX) ~= PREFIX then return nil, TEXT_NOT_PROFILE end
    local payload, why = ns.Shared.Decode.String(text:sub(#PREFIX + 1), LIMITS)
    if why == "missing" then return nil, TEXT_NO_LIBRARIES end
    if why == "big" then return nil, TEXT_TOO_BIG end
    if type(payload) ~= "table" or type(payload.parts) ~= "table" then return nil, TEXT_DAMAGED end
    if payload.format ~= FORMAT then return nil, TEXT_NEWER end
    local budget = { n = 0 }
    payload.parts = Plain(Swap(payload.parts, ZERO, 0), 1, budget)
    if budget.over then return nil, TEXT_TOO_BIG end
    local Text = ns.Shared.Decode.Text
    payload.name, payload.author = Text(payload.name, TEXT_MAX), Text(payload.author, TEXT_MAX)
    payload.made = Text(payload.made, TEXT_MAX)
    return payload
end

local function Count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

function ns.ProfileStringParts(payload)
    local out, parts = {}, payload.parts
    for _, part in ipairs(PARTS) do
        local data = parts[part.key]
        if type(data) == "table" and next(data) then
            out[#out + 1] = { key = part.key, label = part.label, help = part.help,
                detail = part.key == "settings" and TEXT_SETTINGS:format(Count(data)) or nil }
        end
    end
    return out
end

local function Trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function FreeProfileName(base)
    base = type(base) == "string" and Trim(base) or ""
    if base == "" then base = IMPORTED_PROFILE end
    if not ns.ProfileExists(base) then return base end
    local n = 2
    while ns.ProfileExists(base .. " " .. n) do n = n + 1 end
    return base .. " " .. n
end

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not Same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

-- Lists, colors, positions, triggers and displays change as one.
local function Whole(t)
    return t[1] ~= nil or t.r ~= nil or t.x ~= nil or t.type ~= nil
end

-- base: what the profile came from. What the player changed since is kept; the rest follows the new string.
local function Kept(mine, base, new)
    if Same(mine, base) then return new end
    if type(mine) ~= "table" or type(new) ~= "table" or Whole(mine) or Whole(new) then return mine end
    base = type(base) == "table" and base or {}
    local out = {}
    for k, v in pairs(mine) do out[k] = Kept(v, base[k], new[k]) end
    for k, v in pairs(new) do
        if mine[k] == nil then out[k] = Kept(nil, base[k], v) end
    end
    return out
end

-- A preset pick can outlive its preset.
local function MendPicks(tr, spec)
    local presets = type(tr.presets) == "table" and tr.presets[spec] or {}
    local active = type(tr.activePreset) == "table" and tr.activePreset[spec]
    if active and not presets[active] then
        local first = presets.p1 and "p1"
        for key in pairs(first and {} or presets) do
            if not first or key < first then first = key end
        end
        tr.activePreset[spec] = first
    end
    for key, preset in pairs(type(tr.bossPreset) == "table" and tr.bossPreset or {}) do
        if key:match("^(%d+):") == spec and not presets[preset] then tr.bossPreset[key] = nil end
    end
end

local function Updated(key, mine, base, new)
    if key ~= SR_KEY then return Kept(mine, base, new) end
    for _, reminders in ipairs({ mine, base, new }) do ns.UpgradeBindings(reminders) end
    local out = Kept(mine, base, new)
    out.importedPack = new.importedPack
    for spec in pairs(type(out.presets) == "table" and out.presets or {}) do MendPicks(out, spec) end
    return out
end

local function ImportSettings(root, settings, base)
    for key, values in pairs(settings) do
        if type(values) == "table" then
            if base and type(root[key]) == "table" and type(base[key]) == "table" then
                values = Updated(key, root[key], base[key], values)
            end
            if key == SR_KEY then
                root[key] = values
            else
                local defaults = ns.ModuleDefaults(key)
                if defaults then root[key] = Checked(values, defaults) end
            end
        end
    end
end

local function ImportLook(look, base)
    local account = ns.AccountSettings()
    for _, key in ipairs(LOOK) do
        if type(look[key]) == LOOK_TYPES[key] and (not base or Same(account[key], base[key])) then
            account[key] = look[key]
        end
    end
end

-- The third return is the parts of the string the profile last came from, when it is being updated.
local function ImportTarget(payload, name, overwrite)
    local trimmed = type(name) == "string" and Trim(name)
    local replace = overwrite and trimmed ~= DEFAULT_PROFILE and ns.ProfileExists(trimmed)
    name = replace and trimmed or FreeProfileName(name or payload.name)
    local root = ns.ProfileRoot(name)
    if not replace then return name, root end
    local was = root.importedText and ns.DecodeProfile(root.importedText, true)
    if was and type(was.parts.settings) == "table" then return name, root, was.parts end
    for key in pairs(root) do root[key] = nil end
    root.tankReminder = {}
    return name, root
end

function ns.ImportProfile(payload, wanted, name, overwrite)
    local parts = payload.parts
    local root, base
    name, root, base = ImportTarget(payload, name, overwrite)
    if wanted.settings and type(parts.settings) == "table" then
        ImportSettings(root, parts.settings, base and base.settings)
        root.importedText = payload.text
    end
    if wanted.look and type(parts.look) == "table" then ImportLook(parts.look, base and base.look) end
    ns.SwitchProfile(name)
    if ns.RefreshRuntime then ns.RefreshRuntime() end
    return name, {}
end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = Copy(val) end
    return out
end

local function Into(tr, field)
    if type(tr[field]) ~= "table" then tr[field] = {} end
    return tr[field]
end

function Profiles.Reminders(payload)
    local settings = payload.parts.settings
    return type(settings) == "table" and type(settings[SR_KEY]) == "table" and settings[SR_KEY] or nil
end

-- The specs a string's reminders cover, as spec ID strings.
function Profiles.Specs(src)
    local seen, out = {}, {}
    for _, field in ipairs(WHOLE_SPEC) do
        for spec in pairs(type(src[field]) == "table" and src[field] or {}) do seen[tostring(spec)] = true end
    end
    for _, field in ipairs(PER_BOSS) do
        for key in pairs(type(src[field]) == "table" and src[field] or {}) do
            local spec = tostring(key):match("^(%d+):")
            if spec then seen[spec] = true end
        end
    end
    for _, set in pairs(type(src.customReminders) == "table" and src.customReminders or {}) do
        for _, r in pairs(type(set) == "table" and set or {}) do
            if type(r) == "table" and r.specID then seen[tostring(r.specID)] = true end
        end
    end
    for spec in pairs(seen) do out[#out + 1] = spec end
    table.sort(out)
    return out
end

-- Takes the ticked specs of someone else's reminders into one of yours, for a setup several people look after.
-- A spec comes across whole, per-boss preset picks included, since they name presets by key; custom reminders
-- by the spec each records.
-- Raid reminders and callout lines record no spec, so they only come with opts.extras, and settings only with
-- opts.settings. Returns the spec sections and reminders taken.
function ns.MergeProfile(payload, target, opts)
    local src = Profiles.Reminders(payload)
    if not src then return nil, TEXT_NO_REMINDERS end
    if not ns.ProfileExists(target) then return nil, TEXT_NO_TARGET end
    local want = opts.specs
    if not next(want) and not (opts.extras or opts.settings) then return nil, TEXT_PICK_SPEC end
    local tr = ns.EnsureProfile(target)
    local specs, entries, lines = 0, 0, 0
    for _, field in ipairs(WHOLE_SPEC) do
        for spec, v in pairs(type(src[field]) == "table" and src[field] or {}) do
            if want[tostring(spec)] then
                Into(tr, field)[spec] = Copy(v)
                specs = specs + 1
            end
        end
    end
    for key in pairs(type(tr.bossPreset) == "table" and tr.bossPreset or {}) do
        if want[tostring(key):match("^(%d+):") or ""] then tr.bossPreset[key] = nil end
    end
    for _, field in ipairs(PER_BOSS) do
        for key, v in pairs(type(src[field]) == "table" and src[field] or {}) do
            if want[tostring(key):match("^(%d+):") or ""] then
                Into(tr, field)[key] = Copy(v)
                specs = specs + 1
            end
        end
    end
    for enc, set in pairs(type(src.customReminders) == "table" and src.customReminders or {}) do
        for uid, r in pairs(type(set) == "table" and set or {}) do
            if type(r) == "table" and r.specID and want[tostring(r.specID)] then
                local mine = Into(Into(tr, "customReminders"), enc)
                -- A copied reminder keeps its ID, so yours for another spec can hold the same one.
                if mine[uid] and mine[uid].specID ~= r.specID then uid = uid .. "-" .. r.specID end
                mine[uid] = Copy(r)
                entries = entries + 1
            end
        end
    end
    if opts.extras then
        for enc, set in pairs(type(src.raidReminders) == "table" and src.raidReminders or {}) do
            for uid, r in pairs(type(set) == "table" and set or {}) do
                Into(Into(tr, "raidReminders"), enc)[uid] = Copy(r)
                entries = entries + 1
            end
        end
        for _, field in ipairs(NO_SPEC) do
            for k, v in pairs(type(src[field]) == "table" and src[field] or {}) do
                Into(tr, field)[k] = Copy(v)
                lines = lines + 1
            end
        end
    end
    if opts.settings then
        tr.appearance = nil
        for k, default in pairs(ns.Reminders.DEFAULTS) do
            if type(src[k]) == type(default) then tr[k] = Copy(src[k]) end
        end
        if type(src.pos) == "table" then tr.pos = Copy(src.pos) end
    end
    for spec in pairs(want) do MendPicks(tr, spec) end
    if type(src.importedPack) == "table" and (specs + entries + lines > 0 or opts.settings) then
        tr.importedPack = Copy(src.importedPack)
    end
    ns.QueueReapply()
    return specs, entries
end

local function CurrentSpecEntry()
    local spec = ns.CurrentSpec and ns.CurrentSpec()
    if not spec or spec <= 0 then return nil end
    return tostring(spec), ns.SpecProfileMap()[tostring(spec)]
end

local API = {}
_G.NaowhSmartReminders_API = API

function API:ImportProfile(str, profileName)
    local specKey, specWas = CurrentSpecEntry()
    local payload, why = ns.DecodeProfile(str)
    if not payload then
        why = why or TEXT_NOTHING_TO_READ
        ns.Print(TEXT_IMPORT_FAILED .. tostring(why))
        return false, why
    end
    local landed = ns.ImportProfile(payload, API_PARTS, profileName, true)
    local set, autoOff = ns.SetAccountProfile(landed)
    if set and specKey then ns.SpecProfileMap()[specKey] = specWas end
    if set and autoOff then ns.Print(TEXT_SPEC_SWITCH_OFF:format(landed)) end
    return true, landed
end

function API:ExportProfile(profileKey)
    if type(profileKey) ~= "string" or not self:GetProfileKeys()[profileKey] then return nil end
    return (ns.ExportProfile(API_PARTS, profileKey))
end

function API:DecodeProfileString(str)
    local payload = ns.DecodeProfile(str)
    return payload and payload.parts
end

function API:SetProfile(profileKey)
    if type(profileKey) ~= "string" or not self:GetProfileKeys()[profileKey] then return false end
    return (ns.SwitchProfile(profileKey))
end

function API:GetProfileKeys()
    local keys = {}
    for _, name in ipairs(ns.ListProfiles()) do keys[name] = true end
    return keys
end

function API:GetProfileAssignments()
    local out = {}
    for _, known in ipairs(ns.KnownCharacters()) do out[known.char] = known.profile end
    return out
end

function API:GetCurrentProfileKey()
    return ns.ActiveProfileName()
end

function API:OpenConfig()
    ns.OpenOptionsWindow("Profiles")
end

function API:CloseConfig()
    ns.StashOptionsWindow()
end

Profiles.PARTS = PARTS
Profiles.Collect = Collect
Profiles.FreeName = FreeProfileName
Profiles.Lock = PackLock
