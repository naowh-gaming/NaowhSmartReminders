-- Pick.lua: which defensive to call: the first one on the spec's preset that is known, enabled and ready.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local S = ns.Reminders.Settings
local Charges = ns.Reminders.Charges
local TRINKET_SLOTS = { 13, 14 }
local GCD_MAX = 1.5
local MAX_AURAS = 40

local Pick = {}
ns.Reminders.Pick = Pick

local trinkets
local ownCastAt = {}

local function Trinkets()
    if trinkets then return trinkets end
    trinkets = {}
    for _, slot in ipairs(TRINKET_SLOTS) do
        local itemID = GetInventoryItemID("player", slot)
        if itemID then
            local _, spellID = C_Item.GetItemSpell(itemID)
            if spellID then trinkets[spellID] = slot end
        end
    end
    return trinkets
end

function Pick.List(specID, presetKey)
    local db = ns.DB()
    local spec = tostring(specID)
    local presets = db.presets and db.presets[spec]
    if not presets then return {} end
    local preset = presets[presetKey or (db.activePreset and db.activePreset[spec]) or "p1"]
    return preset and preset.list or {}
end

function Pick.Known(sid)
    if Trinkets()[sid] then return true end
    return C_SpellBook.IsSpellKnownOrInSpellBook(sid) or IsPlayerSpell(sid)
end

local function Disabled(sid)
    local disabled = ns.DB().disabled
    return disabled and disabled[sid] == true
end

-- isActive and isOnGCD are NeverSecret, so this answers in restricted combat too.
function Pick.Ready(sid)
    local slot = Trinkets()[sid]
    if slot then
        local start, duration = GetInventoryItemCooldown("player", slot)
        -- A sealed trinket cooldown cannot be read, so it is offered rather than skipped.
        if issecretvalue(start) or issecretvalue(duration) then return true end
        return start <= 0 or duration <= GCD_MAX
    end
    local charges = Charges.Available(sid)
    if charges then return charges > 0 end
    local info = C_Spell.GetSpellCooldown(sid)
    return not (info and info.isActive and not info.isOnGCD)
end

function Pick.Usable(list)
    local out = {}
    for _, sid in ipairs(list) do
        if Pick.Known(sid) and not Disabled(sid) then out[#out + 1] = sid end
    end
    return out
end

function Pick.Choose(list)
    for _, sid in ipairs(Pick.Usable(list)) do
        if Pick.Ready(sid) then return sid end
    end
end

-- Aura reads by index can be refused in restricted content. AuraIsBigDefensive takes a secret
-- spellID; AuraUtil.IsBigDefensive caches by spellID, so a secret one can break it.
local function BigDefensiveUp()
    local ok, found = pcall(function()
        for i = 1, MAX_AURAS do
            local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
            if type(aura) == "table" then
                if C_UnitAuras.AuraIsBigDefensive(aura.spellId) == true then return true end
            elseif not issecretvalue(aura) then
                return false
            end
        end
        return false
    end)
    return ok and found == true
end

function Pick.Covered(list)
    if BigDefensiveUp() then return true end
    local window, now = S.Get("coveredCastWindow"), GetTime()
    for _, sid in ipairs(Pick.Usable(list)) do
        local cast = ownCastAt[sid]
        if window > 0 and cast and now - cast < window then return true end
        if C_UnitAuras.GetPlayerAuraBySpellID(sid) then return true end
    end
    return false
end

-- A talent can replace a list spell with another ID, and the cast reports the replacement.
function Pick.Matches(sid, castID)
    return castID == sid or castID == C_Spell.GetOverrideSpell(sid)
end

local watch = CreateFrame("Frame")
watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
watch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
watch:SetScript("OnEvent", function(_, event, _, _, castID)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        trinkets = nil
        return
    end
    local now = GetTime()
    ownCastAt[castID] = now
    local base = C_Spell.GetBaseSpell(castID)
    if base and base ~= castID then ownCastAt[base] = now end
    Charges.Cast(base or castID)
end)
