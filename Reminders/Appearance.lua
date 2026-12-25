-- Appearance.lua: named looks, saved for the account, that several profiles can share.
-- A look holds the sizes, colors, fonts and places of everything on screen; all else stays with the profile.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local ENDINGS = { "Size", "Width", "Height", "Length", "Thickness", "Color", "Pos", "Grow", "Direction", "Shape" }
local TEXT_OWN = ns.L("This Profile Only")

local Appearance = {}
Reminders.Appearance = Appearance

local isLook = { pos = true, fontName = true, textSide = true, defensiveTextColorOn = true, bossTrackName = true,
    calloutCountdown = true, calloutFramed = true, bossCastIcon = true, bossCastName = true, bossCastTime = true,
    countdownIcon = true, onYouName = true, onYouTime = true }

local function IsLook(key)
    if isLook[key] == nil then
        isLook[key] = key:find("^bar%u") ~= nil
        for _, ending in ipairs(ENDINGS) do
            if key:find(ending .. "$") then isLook[key] = true end
        end
    end
    return isLook[key]
end

local function Looks() return ns.AccountSettings().appearances or {} end

function S.Table(key)
    local db = S.DB()
    return IsLook(key) and Looks()[db.appearance] or db
end

local function CopyLook(from, to)
    for key, value in pairs(from) do
        if IsLook(key) then to[key] = type(value) == "table" and CopyTable(value) or value end
    end
end

local function ClearLook(from)
    for key in pairs(from) do
        if IsLook(key) then from[key] = nil end
    end
end

function Appearance.Exists(name) return Looks()[name] ~= nil end

function Appearance.Choices()
    local values, order = { [""] = TEXT_OWN }, {}
    for name in pairs(Looks()) do
        values[name] = name
        order[#order + 1] = name
    end
    table.sort(order)
    table.insert(order, 1, "")
    return values, order
end

-- Saves what the profile looks like now under a new name and links the profile to it.
function Appearance.Save(name)
    local look, looks, db = {}, Looks(), S.DB()
    CopyLook(looks[db.appearance] or db, look)
    looks[name] = look
    ns.AccountSettings().appearances = looks
    S.Set("appearance", name)
end

-- A profile's reminders with the look it links to written in and the link gone.
function Appearance.Merged(reminders)
    local out, look = CopyTable(reminders), Looks()[reminders.appearance]
    out.appearance = nil
    if look then
        ClearLook(out)
        CopyLook(look, out)
    end
    return out
end

-- Every profile that used it keeps the look as its own.
function Appearance.Delete(name)
    for _, profile in ipairs(ns.ListProfiles()) do
        local root = ns.ProfileTable(profile)
        if root and root.tankReminder and root.tankReminder.appearance == name then
            root.tankReminder = Appearance.Merged(root.tankReminder)
        end
    end
    Looks()[name] = nil
    S.Set("appearance", "")
end

S.OnChange(function(key)
    if key ~= "appearance" then return end
    ns.QueueReapply()
    ns.UI:RefreshPage(true)
end)
