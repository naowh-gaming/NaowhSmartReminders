-- Kick.lua: the player's own interrupt and whether it is on cooldown.
local ns = _G.NaowhSmartReminders

local Kick = {}
ns.Reminders.Kick = Kick

local SPELLS = {
    DEATHKNIGHT = { 47528 },
    DEMONHUNTER = { 183752 },
    DRUID = { 106839, 78675 },
    EVOKER = { 351338 },
    HUNTER = { 147362, 187707 },
    MAGE = { 2139 },
    MONK = { 116705 },
    PALADIN = { 96231 },
    PRIEST = { 15487 },
    ROGUE = { 1766 },
    SHAMAN = { 57994 },
    WARLOCK = { 19647, 89766, 132409 },
    WARRIOR = { 6552 },
}

function Kick.Spell()
    for _, spellID in ipairs(SPELLS[UnitClassBase("player")] or {}) do
        if C_SpellBook.IsSpellKnown(spellID) or C_SpellBook.IsSpellKnown(spellID, Enum.SpellBookSpellBank.Pet) then
            return spellID
        end
    end
end

-- isActive and isOnGCD are NeverSecret, so this answers in restricted combat too.
function Kick.Down()
    local spellID = Kick.Spell()
    local info = spellID and C_Spell.GetSpellCooldown(spellID)
    return info ~= nil and info.isActive and not info.isOnGCD
end
