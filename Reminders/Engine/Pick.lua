-- Pick.lua: which defensive to call: the first one on the spec's preset that is known, enabled and ready.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local S = ns.Reminders.Settings
local Charges = ns.Reminders.Charges
local TRINKET_SLOTS = { 13, 14 }
local GCD_MAX = 1.5
local TRINKET_DEFAULT_CD = 120
-- Equipping locks a trinket for 30s and one trinket's use locks the other for about 20s.
local TRINKET_MIN_LEARN = 30
local MAX_AURAS = 40

local Pick = {}
ns.Reminders.Pick = Pick

local trinkets
local ownCastAt = {}
local trinketReadyAt = {}

-- An item still loading answers no use spell, so the map is only kept once every worn trinket has answered.
local function Trinkets()
    if trinkets then return trinkets end
    local found, complete = {}, true
    for _, slot in ipairs(TRINKET_SLOTS) do
        local itemID = GetInventoryItemID("player", slot)
        if itemID then
            local _, spellID = C_Item.GetItemSpell(itemID)
            if spellID then
                found[spellID] = slot
            elseif not C_Item.IsItemDataCachedByID(itemID) then
                complete = false
            end
        end
    end
    if complete then trinkets = found end
    return found
end

-- Seconds left and the full length, or nothing when the item cooldown is sealed.
local function TrinketCooldown(slot)
    local start, duration = GetInventoryItemCooldown("player", slot)
    if issecretvalue(start) or issecretvalue(duration) then return end
    if start <= 0 or duration <= GCD_MAX then return 0, 0 end
    return start + duration - GetTime(), duration
end

local function Learn(sid, left, total)
    if left <= 0 or total <= TRINKET_MIN_LEARN then return end
    local db = ns.DB()
    db.learned = db.learned or {}
    db.learned[tostring(sid)] = total
end

local function TrinketCast(sid, slot)
    local left, total = TrinketCooldown(slot)
    if left and left > 0 then
        Learn(sid, left, total)
        trinketReadyAt[sid] = GetTime() + left
        return
    end
    trinketReadyAt[sid] = GetTime() + Pick.TrinketLength(sid)
end

-- A trinket's cooldown as last seen, or our guess until it has been used once; nil for a spell.
function Pick.TrinketLength(sid)
    if not Trinkets()[sid] then return nil end
    local learned = ns.DB().learned
    return learned and learned[tostring(sid)] or TRINKET_DEFAULT_CD
end

-- The current spec's preset with the name of another spec's; a preset's key means nothing outside its own spec.
function Pick.SamePreset(key, from)
    local presets = ns.DB().presets or {}
    local theirs = presets[from] and presets[from][key]
    local found
    for mine, preset in pairs(theirs and theirs.name and presets[tostring(ns.CurrentSpec())] or {}) do
        if preset.name == theirs.name and (not found or mine < found) then found = mine end
    end
    return found
end

-- The preset's list, and its Call Together set: profile.presets[spec][key].together[tostring(spellID)] = true.
function Pick.List(specID, presetKey)
    local db = ns.DB()
    local spec = tostring(specID)
    local presets = db.presets and db.presets[spec]
    if not presets then return {} end
    local preset = presetKey and presets[presetKey]
    -- A deleted or emptied preset falls back to the active one rather than calling nothing.
    if not (preset and preset.list and #preset.list > 0) then
        preset = presets[(db.activePreset and db.activePreset[spec]) or "p1"]
    end
    return preset and preset.list or {}, preset and preset.together
end

function Pick.Known(sid)
    if Trinkets()[sid] then return true end
    return C_SpellBook.IsSpellKnownOrInSpellBook(sid) or IsPlayerSpell(sid)
end

local function Disabled(sid)
    local disabled = ns.DB().disabled
    return disabled and disabled[sid] == true
end

-- isActive and isOnGCD are NeverSecret, so this answers in restricted combat too. A spell the game will not let you
-- cast right now, whether for a form or a missing proc, is not ready; one short of power is.
function Pick.Ready(sid)
    local slot = Trinkets()[sid]
    if slot then
        local left, total = TrinketCooldown(slot)
        if not left then return (trinketReadyAt[sid] or 0) <= GetTime() end
        Learn(sid, left, total)
        return left <= 0
    end
    local charges = Charges.Available(sid)
    if charges then
        if charges <= 0 then return false end
    else
        local info = C_Spell.GetSpellCooldown(sid)
        if not info or (info.isActive and not info.isOnGCD) then return false end
    end
    local usable, noPower = C_Spell.IsSpellUsable(C_Spell.GetOverrideSpell(sid))
    return usable or noPower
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

-- The pick and the other ready members of its Call Together set, in list order. A member that is down is
-- left out rather than holding the callout back.
function Pick.Members(list, together, sid)
    if not (together and together[tostring(sid)]) then return { sid } end
    local out = {}
    for _, other in ipairs(Pick.Usable(list)) do
        if other == sid or (together[tostring(other)] and Pick.Ready(other)) then out[#out + 1] = other end
    end
    return out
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

function Pick.Texture(sid)
    local slot = Trinkets()[sid]
    return slot and GetInventoryItemTexture("player", slot) or C_Spell.GetSpellTexture(sid)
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
    Charges.Cast(castID)
    if base and base ~= castID then
        ownCastAt[base] = now
        Charges.Cast(base)
    end
    local slot = Trinkets()[castID]
    if slot then TrinketCast(castID, slot) end
end)
