-- Diagnostics.lua: /nsr status, cds, keys, trace and export, for working out why a callout did or did not fire.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings

local LOG_MAX = 500
local GOOD, BAD, NOTE = "|cff6DD09A%s|r", "|cffff6060%s|r", "|cff9a9ea6%s|r"
local SOURCE_NAMES = { timeline = "the game's timeline", bigwigs = "BigWigs", dbm = "DBM" }

local Diag = {}
Reminders.Diagnostics = Diag

local tracing = false
local log, seen, order = {}, {}, {}
local pullAt, pullEnc

local function Name(sid)
    return type(sid) == "number" and sid > 0 and C_Spell.GetSpellName(sid) or tostring(sid)
end

function Diag.Note(text)
    if not tracing then return end
    if #log >= LOG_MAX then table.remove(log, 1) end
    log[#log + 1] = (pullAt and ("%6.1f  "):format(GetTime() - pullAt) or "     -  ") .. text
end

-- enc is nil when the pull or rehearsal ends; what it named stays for /nsr keys.
function Diag.Pull(enc)
    pullAt = enc and GetTime()
    if not enc then return end
    pullEnc = enc
    wipe(seen)
    wipe(order)
end

-- Every ability the boss timer named this pull, and what we did with it.
function Diag.Key(kind, key, outcome)
    local id = kind .. ":" .. tostring(key)
    local entry = seen[id]
    if not entry then
        entry = { kind = kind, key = key, count = 0 }
        seen[id] = entry
        order[#order + 1] = entry
    end
    entry.count, entry.outcome = entry.count + 1, outcome
    Diag.Note(("%s %s (%s): %s"):format(kind, Name(key), tostring(key), outcome))
end

local function StatusLines()
    local spec = ns.CurrentSpec()
    local _, specName = GetSpecializationInfoByID(spec or 0)
    local list = Reminders.Pick.List(spec)
    local usable = Reminders.Pick.Usable(list)
    local chosen, used = S.Get("bossSource"), Reminders.BossModSource()
    local lines = {
        ("version %s"):format(ns.CODE_BUILD),
        ("Smart Reminders %s, spec %s (%s)"):format(S.Get("enabled") and "on" or BAD:format("off"),
            tostring(specName), tostring(spec)),
        ("active preset: %d defensives, %d known and switched on"):format(#list, #usable),
    }
    if chosen ~= "timeline" and not used then
        lines[#lines + 1] = BAD:format(("boss timer: %s is chosen but not loaded, so the game's timeline is used")
            :format(SOURCE_NAMES[chosen] or tostring(chosen)))
    else
        lines[#lines + 1] = ("boss timer: %s"):format(SOURCE_NAMES[used or "timeline"])
    end
    local enc = Reminders.Timeline.Encounter()
    if enc then
        local abilities = Reminders.Timeline.Abilities()
        lines[#lines + 1] = ("in encounter %d, %s"):format(enc, abilities
            and ("%d timeline abilities in our data"):format(#abilities) or BAD:format("no timeline data for it"))
    end
    lines[#lines + 1] = ("trace %s, %d entries"):format(tracing and GOOD:format("on") or "off", #log)
    if #usable == 0 then
        lines[#lines + 1] = BAD:format("nothing on the active preset is known and switched on, so a callout can only "
            .. "call for an external")
    end
    return lines
end

local function KeyLines()
    local lines = {}
    if #order == 0 then
        lines[1] = pullEnc and ("the boss timer has named nothing on encounter %d yet"):format(pullEnc)
            or "no pull yet this session"
        return lines
    end
    lines[1] = ("named by the boss timer on encounter %d:"):format(pullEnc)
    for _, e in ipairs(order) do
        lines[#lines + 1] = ("  %s %s (%s) x%d: %s"):format(e.kind, Name(e.key), tostring(e.key), e.count, e.outcome)
    end
    return lines
end

local function PrintAll(lines)
    for _, line in ipairs(lines) do ns.Print(line) end
end

Diag.commands = {}

function Diag.commands.status()
    PrintAll(StatusLines())
end

function Diag.commands.cds()
    local Pick = Reminders.Pick
    local list = Pick.List(ns.CurrentSpec())
    if #list == 0 then return ns.Print("the active preset is empty.") end
    local usable = {}
    for _, sid in ipairs(Pick.Usable(list)) do usable[sid] = true end
    for i, sid in ipairs(list) do
        local state
        if not Pick.Known(sid) then
            state = NOTE:format("not known")
        elseif not usable[sid] then
            state = NOTE:format("switched off")
        else
            local charges = Reminders.Charges.Available(sid)
            state = (Pick.Ready(sid) and GOOD:format("ready") or BAD:format("on cooldown"))
                .. (charges and (", %d charges"):format(charges) or "")
        end
        ns.Print(("%d. %s: %s"):format(i, Name(sid), state))
    end
    local pick = Pick.Choose(list)
    if S.Get("coveredSkip") and Pick.Covered(list) then
        ns.Print("a callout now would be skipped: a defensive is already up or was just used.")
    elseif pick then
        ns.Print(("a callout now would name %s."):format(Name(pick)))
    elseif S.Get("fallbackOn") then
        ns.Print(("nothing is ready, so a callout now would say \"%s\"."):format(S.Get("voiceNone")))
    else
        ns.Print("nothing is ready and Call for an External is off, so a callout now would stay quiet.")
    end
end

function Diag.commands.keys()
    PrintAll(KeyLines())
end

function Diag.commands.trace()
    tracing = not tracing
    if tracing then
        wipe(log)
        ns.Print(GOOD:format("trace on") .. ": play the pull, then /nsr trace to stop and /nsr export to copy it.")
    else
        ns.Print(("trace off, %d entries. /nsr export opens them to copy."):format(#log))
    end
end

function Diag.commands.export()
    local lines = StatusLines()
    for _, line in ipairs(KeyLines()) do lines[#lines + 1] = line end
    lines[#lines + 1] = ("trace, %d entries:"):format(#log)
    for _, line in ipairs(log) do lines[#lines + 1] = line end
    local text = table.concat(lines, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    ns.ShowCopyBox("Smart Reminders Trace", text)
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
watch:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_START" then
        local enc, name, difficultyID = ...
        Diag.Pull(enc)
        Diag.Note(("pull: %s (%d), difficulty %d"):format(tostring(name), enc, difficultyID))
    elseif event == "ENCOUNTER_END" then
        Diag.Note(select(5, ...) == 1 and "kill" or "wipe")
        Diag.Pull(nil)
    elseif tracing then
        local castID = select(3, ...)
        local Pick = Reminders.Pick
        for _, sid in ipairs(Pick.Usable(Pick.List(ns.CurrentSpec()))) do
            if Pick.Matches(sid, castID) then return Diag.Note("cast " .. Name(sid)) end
        end
    end
end)
