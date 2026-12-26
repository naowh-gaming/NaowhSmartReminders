-- Loads every file the TOC loads, in order, against a frame double, over a Smart Reminders 1.x saved
-- file, then checks the migration, opens the options window on each page, the HUD Editor, round-trips
-- a profile string and imports a 1.x pack string. Run from the repo root:
--   lua5.1 Tools/regression/test-shell.lua
-- The libraries come from Libs/ (fetched by the packager; copy them in to run this).
local ADDON = "NaowhSmartReminders"
local frames, timers, events = {}, {}, {}
local methods = {}
local NOTHING = setmetatable({}, { __index = function() return function() end end })
local env = setmetatable({}, { __index = function(_, k)
    local v = _G[k]
    if v ~= nil then return v end
    if type(k) == "string" and k:find("^C_") then return NOTHING end
end })
env._G = env
env.C_SpellBook = setmetatable({ GetNumSpellBookSkillLines = function() return 0 end }, { __index = NOTHING })

local function New(kind, name, parent)
    if type(parent) ~= "table" then parent = nil end
    local f = setmetatable({ kind = kind, name = name, parent = parent, points = {}, scripts = {},
        children = {}, visible = true, width = 0, height = 0, level = parent and parent.level + 1 or 0 },
        { __index = methods })
    frames[#frames + 1] = f
    if parent then parent.children[#parent.children + 1] = f end
    if name then env[name] = f end
    return f
end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) == "number" then x, y, relative, relativePoint = relative, relativePoint, self.parent, point
    elseif relative == nil then relative, relativePoint, x, y = self.parent, point, 0, 0
    elseif type(relativePoint) == "number" then x, y, relativePoint = relativePoint, x, point end
    self.points[point] = { relative or self.parent, relativePoint or point, x or 0, y or 0 }
end
function methods:ClearAllPoints() self.points = {}; self.all = nil end
function methods:SetAllPoints(f) self.all = f or self.parent end
function methods:GetWidth()
    if self.all then return self.all:GetWidth() end
    local left, right = self.points.TOPLEFT or self.points.BOTTOMLEFT or self.points.LEFT,
        self.points.TOPRIGHT or self.points.BOTTOMRIGHT or self.points.RIGHT
    if left and right and left[1] == right[1] and left[1] then return left[1]:GetWidth() + right[3] - left[3] end
    if self.kind == "FontString" and self.width == 0 then return self:GetStringWidth() end
    return self.width
end
function methods:GetHeight()
    if self.all then return self.all:GetHeight() end
    local top, bottom = self.points.TOPLEFT or self.points.TOPRIGHT or self.points.TOP,
        self.points.BOTTOMLEFT or self.points.BOTTOMRIGHT or self.points.BOTTOM
    if top and bottom and top[1] == bottom[1] and top[1] then return top[1]:GetHeight() + top[4] - bottom[4] end
    if self.kind == "FontString" and self.height == 0 then return self:GetStringHeight() end
    return self.height
end
function methods:GetSize() return self:GetWidth(), self:GetHeight() end
function methods:SetScript(k, v) self.scripts[k] = v end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k, v)
    local prior = self.scripts[k]
    self.scripts[k] = function(...) if prior then prior(...) end; v(...) end
end
-- OnShow and OnHide reach the shown children too, as they do in the game.
local function Tell(f, script)
    if f.scripts[script] then f.scripts[script](f) end
    for _, child in ipairs(f.children) do
        if child.visible and child.parent == f then Tell(child, script) end
    end
end
function methods:Show()
    local was = self.visible; self.visible = true
    if not was and self:IsShown() then Tell(self, "OnShow") end
end
function methods:Hide()
    local was = self:IsShown(); self.visible = false
    if was then Tell(self, "OnHide") end
end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:IsShown() return self.visible and (not self.parent or self.parent:IsShown()) end
function methods:IsVisible() return self:IsShown() end
function methods:IsMouseOver() return false end
function methods:SetParent(p)
    for i, child in ipairs(self.parent and self.parent.children or {}) do
        if child == self then table.remove(self.parent.children, i) break end
    end
    self.parent = p
    if p then p.children[#p.children + 1] = self end
end
function methods:GetParent() return self.parent end
function methods:GetChildren() return unpack(self.children) end
function methods:CreateTexture() return New("Texture", nil, self) end
function methods:CreateMaskTexture() return New("MaskTexture", nil, self) end
function methods:CreateFontString() return New("FontString", nil, self) end
function methods:CreateAnimationGroup() return New("AnimationGroup", nil, self) end
function methods:CreateAnimation() return New("Animation", nil, self) end
function methods:GetObjectType() return self.kind end
function methods:GetEffectiveScale() return 1 end
function methods:GetScale() return 1 end
function methods:SetFont(path, size, flags) self.font, self.size, self.flags = path, size, flags; return true end
function methods:GetFont() return self.font, self.size, self.flags end
function methods:SetText(t)
    self.text = tostring(t or "")
    if not self.scripts.OnTextChanged or self.changing then return end
    self.changing = true
    self.scripts.OnTextChanged(self, true)
    self.changing = nil
end
function methods:SetFormattedText(pattern, ...) self:SetText(pattern:format(...)) end
function methods:GetText() return self.text or "" end
function methods:GetStringWidth() return #(self.text or "") * (self.size or 12) * 0.52 end
function methods:GetStringHeight() return self.size or 12 end
function methods:GetUnboundedStringWidth() return self:GetStringWidth() end
function methods:GetNumLines() return 1 end
function methods:SetTexture(path) self.texture = path; return true end
function methods:GetTexture() return self.texture end
function methods:SetFrameLevel(v) self.level = v end
function methods:GetFrameLevel() return self.level end
function methods:SetScrollChild(f) self.child = f; f:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0) end
function methods:GetScrollChild() return self.child end
function methods:SetVerticalScroll(v)
    self.scroll = v
    if self.scripts.OnVerticalScroll then self.scripts.OnVerticalScroll(self, v) end
end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:GetVerticalScrollRange()
    return math.max(0, (self.child and self.child:GetHeight() or 0) - self:GetHeight())
end
function methods:GetPoint()
    local p, v = next(self.points)
    if p then return p, unpack(v) end
end
function methods:GetNumPoints() local n = 0; for _ in pairs(self.points) do n = n + 1 end; return n end
function methods:SetValue(v) self.value = v end
function methods:GetValue() return self.value or 0 end
function methods:SetMinMaxValues(a, b) self.min, self.max = a, b end
function methods:GetMinMaxValues() return self.min or 0, self.max or 0 end
function methods:HasFocus() return self.focus == true end
function methods:SetFocus() self.focus = true end
function methods:ClearFocus() self.focus = false end
function methods:IsMouseEnabled() return self.mouse == true end
function methods:EnableMouse(v) self.mouse = v end
function methods:GetCenter() return 0, 0 end
function methods:GetLeft() return 0 end
function methods:GetRight() return self:GetWidth() end
function methods:GetTop() return self:GetHeight() end
function methods:GetBottom() return 0 end
function methods:GetRect() return 0, 0, self:GetWidth(), self:GetHeight() end
function methods:IsProtected() return false end
function methods:IsForbidden() return false end
function methods:GetName() return self.name end
function methods:GetID() return 0 end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetAlpha(a) self.alpha = a end
function methods:IsEnabled() return self.enabled ~= false end
function methods:SetEnabled(on) self.enabled = on end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:GetNormalTexture() return self.normal or New("Texture", nil, self) end
function methods:GetHighlightTexture() return New("Texture", nil, self) end
function methods:GetPushedTexture() return New("Texture", nil, self) end
function methods:GetStatusBarTexture() return self.bar or New("Texture", nil, self) end
function methods:RegisterEvent(event) events[event] = events[event] or {}; events[event][self] = true end
function methods:RegisterUnitEvent(event, ...)
    self:RegisterEvent(event)
    events[event][self] = {}
    for _, unit in ipairs({ ... }) do events[event][self][unit] = true end
end
function methods:UnregisterEvent(event) if events[event] then events[event][self] = nil end end
function methods:UnregisterAllEvents() for _, set in pairs(events) do set[self] = nil end end
function methods:IsEventRegistered(event) return events[event] ~= nil and events[event][self] ~= nil end
local VERBS = { "^Set", "^Get", "^Register", "^Unregister", "^Enable", "^Disable", "^Clear", "^Update",
    "^Start", "^Stop", "^Add", "^Remove", "^Play", "^Lock", "^Unlock", "^Raise", "^Lower", "^Highlight",
    "^Is", "^Has", "^Can" }
setmetatable(methods, { __index = function(_, k)
    if type(k) ~= "string" then return nil end
    for _, verb in ipairs(VERBS) do
        if k:find(verb) then return function() end end
    end
end })

env.CreateFrame = function(kind, name, parent) return New(kind, name, parent) end
env.UIParent = New("Frame", "UIParent"); env.UIParent:SetSize(1920, 1080)
env.WorldFrame = New("Frame", "WorldFrame")
env.Minimap = New("Frame", "Minimap")
env.GameTooltip = New("GameTooltip", "GameTooltip")
env.GameTooltip.GetOwner = function() return nil end
env.C_Timer = { After = function(_, f) timers[#timers + 1] = f end,
    NewTimer = function(_, f) timers[#timers + 1] = f; return { Cancel = function() end } end,
    NewTicker = function() return { Cancel = function() end } end }
env.C_AddOns = { GetAddOnMetadata = function() return "test" end, IsAddOnLoaded = function() return false end,
    DoesAddOnExist = function() return false end, GetAddOnEnableState = function() return 0 end,
    LoadAddOn = function() return false end, GetNumAddOns = function() return 0 end }
env.SlashCmdList = {}
env.StaticPopupDialogs = {}
env.Enum = setmetatable({ UITextureSliceMode = { Stretched = 1 },
    EncounterTimelineEventSource = { Encounter = 0, Script = 1, EditMode = 2 },
    EncounterTimelineEventState = { Active = 0, Paused = 1, Finished = 2, Canceled = 3 } },
    { __index = function() return setmetatable({}, { __index = function() return 0 end }) end })
env.PixelUtil = { GetPixelToUIUnitFactor = function() return 1 end,
    GetNearestPixelSize = function(v) return math.floor(v + 0.5) end, SetPoint = function() end,
    SetSize = function() end, SetWidth = function() end, SetHeight = function() end }
env.InputUtil = { IsGamepadUIEnabled = function() return false end }
env.InCombatLockdown = function() return false end
env.IsLoggedIn = function() return true end
env.strtrim = function(s) return (s or ""):match("^%s*(.-)%s*$") end
env.strsplit = function(sep, s) local out = {}; for part in (s .. sep):gmatch("(.-)%" .. sep) do out[#out + 1] = part end; return unpack(out) end
env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
env.tinsert, env.tremove = table.insert, table.remove
env.strmatch, env.strfind, env.strsub, env.strlower, env.strupper = string.match, string.find, string.sub, string.lower, string.upper
env.format, env.gsub, env.strlen, env.strrep, env.strbyte, env.strchar = string.format, string.gsub, string.len, string.rep, string.byte, string.char
env.floor, env.ceil, env.max, env.min, env.abs = math.floor, math.ceil, math.max, math.min, math.abs
env.date, env.time = os.date, os.time
local clock = 0
env.GetTime = function() return clock end
local sessionTime = 0
env.GetSessionTime = function() return sessionTime end
env.GetLocale = function() return "enUS" end
env.GetRealmName = function() return "Preview" end
env.GetNormalizedRealmName = function() return "Preview" end
env.UnitName = function() return "Preview" end
env.UnitFullName = function() return "Preview", "Preview" end
env.UnitGUID = function() return "Player-1-00000001" end
env.UnitClass = function() return "Warrior", "WARRIOR", 1 end
env.UnitFactionGroup = function() return "Horde" end
env.GetSpecialization = function() return 1 end
env.GetSpecializationInfo = function() return 71 end
env.GetCursorPosition = function() return 0, 0 end
env.GetScreenWidth = function() return 1920 end
env.GetScreenHeight = function() return 1080 end
env.GetPhysicalScreenSize = function() return 1920, 1080 end
env.IsShiftKeyDown, env.IsControlKeyDown, env.IsAltKeyDown = function() end, function() end, function() end
env.IsMouseButtonDown = function() return false end
env.PlaySound, env.PlaySoundFile = function() end, function() end
env.GetFonts = function() return {} end
env.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, SetRGBA = function() end } end
env.Mixin = function(object, ...)
    for i = 1, select("#", ...) do
        for k, v in pairs((select(i, ...))) do object[k] = v end
    end
    return object
end
env.CreateFromMixins = function(...) return env.Mixin({}, ...) end
env.hooksecurefunc = function(target, key, fn)
    if type(target) == "string" then target, key, fn = env, target, key end
    local prior = target[key]
    target[key] = function(...) if prior then prior(...) end; fn(...) end
end
env.issecretvalue = function() return false end
env.securecallfunction = function(f, ...) return f(...) end
env.xpcall, env.geterrorhandler = xpcall, function() return function(e) error(e, 0) end end
env.canaccessvalue = function() return true end
env.tContains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
env.tDeleteItem = function(t, v) for i = #t, 1, -1 do if t[i] == v then table.remove(t, i) end end end
env.tAppendAll = function(t, more) for _, v in ipairs(more) do t[#t + 1] = v end end
env.CopyTable = function(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and env.CopyTable(v) or v end return c end
local instance = { "Preview", "none", 0, "", 5, 0, false, 0 }
env.GetInstanceInfo = function() return unpack(instance) end
local muted = {}
env.MuteSoundFile = function(path) muted[path] = true end
env.UnmuteSoundFile = function(path) muted[path] = nil end
env.UnitIsDeadOrGhost = function() return false end
env.GetSpecializationInfoByID = function(id) return id, id == 71 and "Arms" or "Protection" end
local journalSections = {
    [1] = { title = "Crushing Blow", spellID = 1111, abilityIcon = 1, description = "Hits the tank.",
        firstChildSectionID = 2, siblingSectionID = 4 },
    [2] = { title = "Tanks", spellID = 0, firstChildSectionID = 3 },
    [3] = { title = "Stomp", spellID = 2222, abilityIcon = 2, description = "" },
    [4] = { title = "Crushing Blow", spellID = 1111, abilityIcon = 1, description = "", siblingSectionID = 5 },
    [5] = { title = "Thick Hide", spellID = 4321, abilityIcon = 3, description = "Passive." },
}
local journalFlags = { [1] = { 0 }, [4] = { 1 }, [3] = { 3 } }
local journalInstance
env.EJ_GetCurrentTier = function() return 11 end
env.EJ_SelectTier = function() end
env.EJ_SelectInstance = function(id) journalInstance = id end
env.EJ_GetInstanceInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, 700 end
env.EJ_GetInstanceByIndex = function(i, raid) if raid and i == 1 then return 600, "Test Raid" end end
env.EJ_GetEncounterInfoByIndex = function(i)
    if i ~= 1 then return nil end
    if journalInstance == 500 then return "Big Boss", nil, 50 end
    return "Raid Boss", nil, 60
end
env.EJ_GetEncounterInfo = function(id) if id == 50 then return nil, nil, nil, 1, nil, nil, 3001 end
    return nil, nil, nil, nil, nil, nil, 3002 end
env.EJ_GetCreatureInfo = function() end
env.GetSpellBaseCooldown = function() return 0, 0 end
env.C_EncounterEvents = { GetEventList = function() return {} end }
env.C_EncounterJournal = { GetSectionInfo = function(id) return journalSections[id] end,
    GetSectionIconFlags = function(id) return journalFlags[id] end,
    GetInstanceForGameMap = function(map) return map == 100 and 500 or nil end }
env.C_ChallengeMode = { GetMapTable = function() return { 1 } end,
    GetMapUIInfo = function() return "Test Dungeon", nil, nil, nil, nil, 100 end }
env.MenuUtil = NOTHING
env.UNKNOWNOBJECT = "Unknown"
env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
env.ReloadUI = function() end
env.print = function() end
env.bit = { band = function() return 0 end, bor = function() return 0 end, bxor = function() return 0 end,
    bnot = function() return 0 end, lshift = function() return 0 end, rshift = function() return 0 end }
env.BNGetInfo = function() return 1, "Preview#1234" end
env.BNConnected = function() return true end
local bwHandlers, dbmHandlers = {}, {}
env.BigWigsLoader = { RegisterMessage = function(_, message, fn) bwHandlers[message] = fn end }
env.DBM = { RegisterCallback = function(_, event, fn) dbmHandlers[event] = fn end }
env.NaowhUI_SmartRemindersDB = {
    dbVersion = 1,
    profiles = {
        Default = { tankReminder = { enabled = true, leadTime = 3, iconSize = 80, showBar = false, soundOn = true,
            coveredSkip = false, lists = { ["71"] = { 871, 23920 } }, callouts = { [871] = "Use Shield Wall" },
            callLog = { {} }, bwCatalogue = { ["0"] = {} } } },
        Tanking = { tankReminder = { voiceOn = true, coveredSkip = false, coveredSkipDefaultOn = true } },
    },
    charActive = { ["Preview-Preview"] = "Tanking" },
    defaultProfile = "Default",
    specProfile = { ["71"] = "Tanking" },
    account = { windowScale = 90, healerRemindersEnabled = false, minimap = { minimapPos = 100 } },
    observed = { v = 1 },
}

local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk(ADDON, env[ADDON .. "Private"])
end

-- The real LibStub, LibDeflate and LibSerialize; the display libraries as doubles.
Load("Libs/LibStub/LibStub.lua")
Load("Libs/LibDeflate/LibDeflate.lua")
Load("Libs/LibSerialize/LibSerialize.lua")
local LibStub = env.LibStub
for _, name in ipairs({ "LibDataBroker-1.1", "LibDBIcon-1.0", "LibSharedMedia-3.0", "LibCustomGlow-1.0" }) do
    local lib = LibStub:NewLibrary(name, 1)
    setmetatable(lib, { __index = function() return function() return {} end end })
end
LibStub("LibSharedMedia-3.0").Fetch = function() return nil end
LibStub("LibSharedMedia-3.0").List = function() return {} end
LibStub("LibSharedMedia-3.0").LOCALE_BIT_ruRU, LibStub("LibSharedMedia-3.0").LOCALE_BIT_western = 1, 2

local function TocFiles(toc)
    local out = {}
    local function Expand(path)
        if path:lower():find("%.xml$") then
            local f = assert(io.open(path, "rb"))
            local text = f:read("*a"):gsub("<!%-%-.-%-%->", "")
            f:close()
            local dir = path:match("^(.*)/[^/]*$") or ""
            for entry in text:gmatch("<%a+%s+file%s*=%s*[\"']([^\"']+)[\"']") do
                Expand(dir .. "/" .. entry:gsub("\\", "/"))
            end
        else
            out[#out + 1] = path
        end
    end
    for line in io.lines(toc) do
        line = line:gsub("\r$", "")
        local only = line:match("%[AllowLoadTextLocale (%a+)%]")
        if line ~= "" and not line:find("^#") and not line:find("^Libs") and (not only or only == "enUS") then
            Expand((line:match("^(%S+)"):gsub("\\", "/")))
        end
    end
    return out
end

local cases = 0
local function Check(ok, why)
    if not ok then error("FAIL: " .. why, 2) end
    cases = cases + 1
end
local function Flush()
    for _ = 1, 50 do
        if #timers == 0 then return end
        local q = timers; timers = {}
        for _, fn in ipairs(q) do fn() end
    end
end
local function Fire(event, ...)
    local list = {}
    for f, units in pairs(events[event] or {}) do
        if units == true or units[(...)] then list[#list + 1] = f end
    end
    for _, f in ipairs(list) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
local function Text(text)
    for _, f in ipairs(frames) do if f.text == text and f:IsShown() then return f end end
end

local files = TocFiles(ADDON .. ".toc")
for _, path in ipairs(files) do Load(path) end
Check(#files > 40, "the TOC loads the shell's files (" .. #files .. ")")
local ns = env[ADDON]
Check(type(ns) == "table" and ns.UI and ns.Shared and ns.Options, "the namespace, UI, Shared and Options exist")

Fire("ADDON_LOADED", ADDON)
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
Flush()
local sv = env.NaowhSmartRemindersDB
Check(type(sv) == "table" and sv.migratedFrom, "the 1.x saved data was migrated")
Check(sv.account.build == ns.CODE_BUILD, "the build that last logged in is saved")
local old = sv.profiles.Default.tankReminder
Check(old.enabled == true and old.iconSize == 80 and old.leadTime == nil, "changed settings came over, defaults did not")
Check(old.presets["71"].p1.list[2] == 23920 and old.activePreset["71"] == "p1" and old.lists == nil,
    "an old spec list became that spec's Default preset")
Check(old.callouts[871] == "Shield Wall", "the old 'Use' prefix is gone from callouts")
Check(old.tankHitSound == true and old.soundOn == nil and sv.profiles.Tanking.tankReminder.tankHitSound == nil,
    "1.x's Play a Sound turns on the tank hit sound, and not a sound on every callout")
Check(old.callLog == nil and old.bwCatalogue == nil and old.showBar == nil, "logs and dead keys were dropped")
Check(old.coveredSkip ~= false, "Skip When Already Covered was flipped on, as 1.x did")
Check(sv.profiles.Tanking.tankReminder.coveredSkip == false, "a profile that chose it off keeps it off")
Check(sv.charActive["Preview-Preview"] == "Tanking" and sv.specProfile["71"] == "Tanking"
    and sv.defaultProfile == "Default", "per-character and per-spec profiles came over")
Check(sv.account.windowScale == 90 and sv.account.minimap.minimapPos == 100, "account settings came over")
Check(sv.observed == nil and env.NaowhUI_SmartRemindersDB.profiles.Default, "the 1.x file is left as it was")
Check(env.NaowhSmartReminders_API:GetCurrentProfileKey() == "Tanking", "this character is on its 1.x profile")
Check(not ns.MigrateOldData(), "the migration runs once")

ns.OpenOptionsWindow()
Flush()
Check(Text("Bosses") and Text("Trash & Debuffs") and Text("Cooldown Presets") and Text("Callouts") and Text("Sound"),
    "the sidebar lists SR's categories")
Check(Text("Tanking profile"), "and shows the profile in use above them")
do
    local homes = {}
    for _, cat in ipairs(ns.Options.CATEGORIES) do
        for _, page in ipairs(cat.pages) do
            for _, uid in ipairs(page.cards or {}) do homes[uid] = page.key end
        end
    end
    for _, card in ipairs(ns.Shared.Settings.pages["Smart Reminders/Setup"].items) do
        Check(homes[card.uid], "the " .. tostring(card.name) .. " card is on a page")
    end
end
Check(Text("Settings") and Text("Profiles"), "the sidebar lists Settings and Profiles")

local opened = 0
local keys = {}
for key in pairs(ns.Options.PAGES) do keys[#keys + 1] = key end
table.sort(keys)
for _, key in ipairs(keys) do
    ns.OpenOptionsWindow(key)
    Flush()
    opened = opened + 1
end
Check(opened >= 10, "every page opens (" .. opened .. ")")

ns.OpenOptionsWindow("Settings")
Flush()
Check(Text("Window Scale") and Text("Minimap Button") and Text("Theme"), "the Settings page shows SR's own rows")
Check(not Text("Language") and not Text("Skin") and not Text("Game Font"), "NF-only settings are gone")

for _, each in ipairs({ { "General", "reminders", "Smart Reminders", nil, "Warn This Many Seconds Early" },
    { "Callouts", "display", "Icon and Text", "Nothing shown", "Show Icon" },
    { "Sound", "sound", "Sounds and Voice", "Voice", "Speak Which Defensive to Use" } }) do
    local page, id, card, sum, row = each[1], each[2], each[3], each[4], each[5]
    ns.OpenOptionsWindow(page)
    Flush()
    Check(Text(card) and (not sum or Text(sum)), "the " .. page .. " page shows its card, with the 1.x profile's settings")
    ns.Shared.Settings.SetOpen(ns.Shared.Settings.CardOf("Smart Reminders/Setup:" .. id), true)
    ns.UI:RefreshPage(true)
    Flush()
    Check(Text(row), "opened, it shows the reminder settings")
end

ns.OpenOptionsWindow("Profiles")
Flush()
Check(Text("Default") ~= nil, "the Profiles page lists the Default profile")

env.SlashCmdList.NAOWHSMARTREMINDERS("move")
Flush()
Check(ns.IsUnlockModeActive(), "/nsr move opens the HUD Editor")
env.SlashCmdList.NAOWHSMARTREMINDERS("move")
Flush()
Check(not ns.IsUnlockModeActive(), "/nsr move closes it again")

env.NaowhSmartReminders_API:SetProfile("Default")
ns.DB().leadTime = 4
local str = env.NaowhSmartReminders_API:ExportProfile("Default")
Check(type(str) == "string" and str:find("^NSRPROFILE1:"), "a profile exports as an NSRPROFILE1 string")
local ok, landed = env.NaowhSmartReminders_API:ImportProfile(str, "Copy")
Check(ok and landed == "Copy", "the string imports as a named profile")
Check(env.NaowhSmartRemindersDB.profiles.Copy.tankReminder.leadTime == 4, "its settings came across")
Check(env.NaowhSmartReminders_API:GetCurrentProfileKey() == "Copy", "the import is now the active profile")
Check(env.NaowhSmartReminders_API:SetProfile("Default"), "SetProfile switches back")
Check(env.NaowhSmartReminders_API:GetProfileKeys().Copy, "GetProfileKeys lists both")
local bad, why = env.NaowhSmartReminders_API:ImportProfile("NSRPACK2:abc", "X")
Check(bad == false and type(why) == "string", "a damaged pack string is refused with a reason")
bad, why = env.NaowhSmartReminders_API:ImportProfile("not a profile", "X")
Check(bad == false and type(why) == "string", "a string that is not a profile is refused with a reason")

local LS, LD = LibStub("LibSerialize"), LibStub("LibDeflate")
local function PackString(payload)
    return "NSRPACK2:" .. LD:EncodeForPrint(LD:CompressDeflate(LS:Serialize(payload)))
end
local pack = { format = 1, name = "Top Logs", author = "Curator", made = "2026-11-04", data = {
    presets = { ["73"] = { p1 = { name = "Main", list = { 871, 12975 } } } }, activePreset = { ["73"] = "p1" },
    callouts = { [871] = "Wall" }, bindingsBySpec = true, leadTime = 2, voiceNone = "Call external",
    abilityBindings = { ["73"] = { ["2902"] = { [1234] = { enabled = true, mode = "defensive", preset = "p1" } } } },
    integrationRules = { ["73"] = { i1 = { name = "Spike", enabled = true,
        trigger = { type = "exboss", spellID = 5, mapID = 0, timeleft = 3 },
        display = { type = "icon", text = "", dur = 3 } } } },
    settings = { enabled = true, showIcon = true, bossSource = "bigwigs", coveredSkip = false,
        coveredSkipDefaultOn = true, iconSize = "big", pos = { point = "CENTER", relPoint = "CENTER", x = 1, y = 2 } },
} }
ok, landed = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Naowh")
Check(ok and landed == "Naowh", "the installer's 1.x pack lands as Naowh")
local naowh = sv.profiles.Naowh.tankReminder
Check(naowh.presets["73"].p1.list[1] == 871 and naowh.callouts[871] == "Wall" and naowh.leadTime == 2,
    "the pack's lists, callouts and lead time came across")
Check(naowh.integrationRules["73"].i1 and naowh.abilityBindings["73"]["2902"][1234].enabled,
    "trash rules and boss ability bindings came across")
Check(naowh.enabled == true and naowh.bossSource == "bigwigs" and naowh.coveredSkip == false and naowh.pos.x == 1,
    "its settings came across")
Check(naowh.iconSize == nil, "a setting of the wrong type is left out")
Check(naowh.importedPack.name == "Top Logs" and not naowh.importedPack.licensed, "the profile is marked as from a pack")
Check(env.NaowhSmartReminders_API:GetCurrentProfileKey() == "Naowh", "the pack is now the active profile")
Check(env.NaowhSmartReminders_API:ExportProfile("Naowh") == nil, "a profile from a pack is not shared onward")
ok = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Naowh")
Check(ok and sv.profiles["Naowh 2"] == nil, "running the installer again refreshes Naowh in place")

pack.data.integrationRules["73"].i1.display.dur = 99
bad = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Bad")
Check(bad == false and sv.profiles.Bad == nil, "a pack with an invalid trash rule is refused whole")
pack.data.integrationRules = nil
pack.data.abilityBindings["73"]["2902"][1234].countdown = 5
bad = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Bad")
Check(bad == false and sv.profiles.Bad == nil, "and so is one with an invalid countdown")
pack.data.abilityBindings["73"]["2902"][1234].countdown = nil
pack.data.abilityBindings["73"]["2902"][1234].abilityType = 5
bad = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Bad")
Check(bad == false and sv.profiles.Bad == nil, "or an invalid ability type")
pack.data.abilityBindings["73"]["2902"][1234].abilityType = nil
pack.data.abilityBindings["73"]["2902"][1234].timer = 5
bad = env.NaowhSmartReminders_API:ImportProfile(PackString(pack), "Bad")
Check(bad == false and sv.profiles.Bad == nil, "or a timer choice that is not a word")
pack.data.abilityBindings["73"]["2902"][1234].timer = nil
bad, why = env.NaowhSmartReminders_API:ImportProfile(PackString(pack) .. ":LIC1:" .. LD:EncodeForPrint("\1\4abcd"),
    "Bad")
Check(bad == false and why:find("license"), "a pack with a broken licence is refused")

local mine = ns.EnsureProfile("Mine")
mine.presets = { ["73"] = { p1 = { name = "Old", list = { 1 } } }, ["250"] = { p1 = { name = "Keep", list = { 2 } } } }
mine.customReminders = { ["3001"] = { own = { name = "Own", specID = 250, trigger = { type = "bwmsg", spellID = 1 } } } }
mine.callouts, mine.enabled = { [871] = "Mine" }, false
mine.bossPreset = { ["73:3001"] = "p2", ["250:3001"] = "p1" }
local theirs = { format = 1, name = "Shared", author = "Tank Lead", made = "2026-12-14", data = {
    presets = { ["73"] = { p1 = { name = "New", list = { 871 } } }, ["66"] = { p1 = { name = "Prot", list = { 642 } } } },
    bossLists = { ["66:3001"] = { 642 } }, callouts = { [871] = "Theirs" },
    customReminders = { ["3001"] = { tank = { name = "Tank", specID = 73, trigger = { type = "bwmsg", spellID = 5 } },
        holy = { name = "Holy", specID = 66, trigger = { type = "bwmsg", spellID = 6 } } } },
    settings = { enabled = true },
} }
local merging = ns.DecodeProfile(PackString(theirs))
merging.parts.settings.tankReminder.bossPreset = { ["66:3002"] = "p1" }
Check(table.concat(ns.Profiles.Specs(ns.Profiles.Reminders(merging)), ",") == "66,73",
    "a merge offers every spec the string covers")
local specs, entries = ns.MergeProfile(merging, "Mine", { specs = { ["73"] = true } })
Check(specs == 1 and entries == 1 and mine.presets["73"].p1.name == "New" and mine.presets["250"].p1.name == "Keep"
    and not mine.presets["66"] and not mine.bossLists, "a merge takes a ticked spec whole and leaves the others alone")
Check(mine.bossPreset["73:3001"] == nil and mine.bossPreset["250:3001"] == "p1",
    "a merged spec's old per-boss preset picks go with its old presets")
Check(mine.customReminders["3001"].tank and mine.customReminders["3001"].own and not mine.customReminders["3001"].holy,
    "and adds that spec's reminders beside yours")
Check(mine.callouts[871] == "Mine" and mine.enabled == false, "callout lines and settings stay yours unless ticked")
ns.MergeProfile(merging, "Mine", { specs = { ["66"] = true }, extras = true, settings = true })
Check(mine.bossLists["66:3001"] and mine.bossPreset["66:3002"] == "p1" and mine.callouts[871] == "Theirs"
    and mine.enabled == true, "ticking them takes those too, with the spec's per-boss preset picks")
Check(mine.importedPack and mine.importedPack.name == "Shared", "merging a pack marks the profile as from one")
mine.callouts[871] = "Mine"
Check(ns.MergeProfile(merging, "Mine", { specs = {}, extras = true }) == 0 and mine.callouts[871] == "Theirs",
    "a string's callout lines merge with no spec ticked")
Check(select(2, ns.MergeProfile(merging, "Mine", { specs = {} }))
    and select(2, ns.MergeProfile(merging, "Gone", { specs = { ["73"] = true } })),
    "a merge with no spec ticked, or into a profile that is gone, is refused")
do
    -- Another spec's reminder under the same ID, a pick whose preset is gone, and a string with nothing for the spec.
    theirs.data.customReminders["3001"].own = { name = "Copied", specID = 73, trigger = { type = "bwmsg", spellID = 7 } }
    theirs.data.presets["66"], theirs.data.bossLists = nil, nil
    mine.activePreset, mine.importedPack = { ["73"] = "p5" }, nil
    local again = ns.DecodeProfile(PackString(theirs))
    Check(table.concat(ns.Profiles.Specs(ns.Profiles.Reminders(again)), ",") == "66,73",
        "a merge offers a spec the string only has reminders for")
    ns.MergeProfile(again, "Mine", { specs = { ["250"] = true } })
    Check(mine.importedPack == nil, "a merge that takes nothing does not mark the profile as from a pack")
    for _ = 1, 2 do ns.MergeProfile(again, "Mine", { specs = { ["73"] = true } }) end
    local held, n = mine.customReminders["3001"], 0
    for _ in pairs(held) do n = n + 1 end
    Check(held.own.name == "Own" and held["own-73"].name == "Copied" and n == 4,
        "their reminder does not take the place of yours for another spec, however often it is merged")
    Check(mine.activePreset["73"] == "p1" and mine.importedPack, "a merged spec whose active preset is gone uses one it has")
end

-- Updating a profile that came from a string.
do
    local function Pack()
        return { format = 1, name = "Naowh", author = "Robin", data = { bindingsBySpec = true,
            presets = { ["73"] = { p1 = { name = "Main", list = { 871, 12975 } }, p2 = { name = "Spare", list = { 1 } } } },
            activePreset = { ["73"] = "p1" }, callouts = { [871] = "Wall", [12975] = "Stand" },
            abilityBindings = { ["73"] = { ["3001"] = { [101] = { enabled = true, leadTime = 3, preset = "p1" },
                [102] = { enabled = true }, [103] = { enabled = true }, [104] = { enabled = true } } } },
            customReminders = { ["3001"] = { a = { name = "A", specID = 73,
                trigger = { type = "bwmsg", spellID = 5, counter = "1" } } } },
            sounds = { ["871"] = "voice:wall" }, disabled = { [871] = false },
            settings = { iconSize = 60, textSize = 20, coveredSkip = false, coveredSkipDefaultOn = true,
                barColor = { r = 1, g = 0, b = 0 }, pos = { point = "CENTER", relPoint = "CENTER", x = 1, y = 2 } } } }
    end
    local API = env.NaowhSmartReminders_API
    API:ImportProfile(PackString(Pack()), "Robin")
    local tr = sv.profiles.Robin.tankReminder
    Check(tr.sounds["871"] == "voice:wall" and tr.disabled[871] == false, "a pack carries defensive sounds and switches")
    tr.abilityBindings["73"]["3001"][101].preset = "p2"
    tr.abilityBindings["73"]["3001"][102] = nil
    tr.abilityBindings["73"]["3001"][109] = { enabled = true, text = "Mine" }
    tr.callouts[871], tr.iconSize = "My Wall", 80
    tr.pos = { point = "CENTER", relPoint = "CENTER", x = 50, y = 2 }
    tr.presets["73"].own1 = { name = "Own", list = { 2 } }
    local newer = Pack()
    newer.data.abilityBindings["73"]["3001"][101].leadTime = 5
    newer.data.abilityBindings["73"]["3001"][102].leadTime = 4
    newer.data.abilityBindings["73"]["3001"][103] = nil
    newer.data.abilityBindings["73"]["3001"][105] = { enabled = true }
    newer.data.callouts = { [871] = "Big Wall", [12975] = "Last Stand" }
    newer.data.presets["73"].p1.list = { 12975, 871, 23920 }
    newer.data.settings.iconSize, newer.data.settings.textSize, newer.data.settings.pos.y = 64, 24, 9
    newer.name = "Naowh Season 3"
    API:ImportProfile(PackString(newer), "Robin")
    tr = sv.profiles.Robin.tankReminder
    local boss = tr.abilityBindings["73"]["3001"]
    Check(boss[101].preset == "p2" and boss[101].leadTime == 5 and boss[102] == nil and boss[109].text == "Mine"
        and tr.callouts[871] == "My Wall" and tr.iconSize == 80 and tr.presets["73"].own1,
        "updating a profile keeps what the player changed, removed and added")
    Check(boss[103] == nil and boss[104].enabled and boss[105].enabled and tr.callouts[12975] == "Last Stand" and tr.textSize == 24
        and #tr.presets["73"].p1.list == 3, "and brings in everything they left alone")
    Check(tr.pos.x == 50 and tr.pos.y == 2, "a position moved by the player is not mixed with the new one")
    Check(tr.importedPack.name == "Naowh Season 3" and not sv.profiles["Robin 2"], "under the new pack's name, in place")
    newer.data.presets["73"].p2, newer.data.activePreset = nil, nil
    tr.activePreset["73"] = "p2"
    API:ImportProfile(PackString(newer), "Robin")
    Check(sv.profiles.Robin.tankReminder.presets["73"].p2 == nil and sv.profiles.Robin.tankReminder.activePreset["73"] == "p1",
        "a preset taken out of the pack is not left as the one in use")
    ns.ResetProfileNamed("Robin")
    API:ImportProfile(PackString(newer), "Robin")
    Check(sv.profiles.Robin.tankReminder.iconSize == 64, "a profile that was reset takes the pack whole")

    -- Publishing: the profile as a pack, and either kind signed by naowh.gg.
    Check(ns.ExportPack() == nil, "a profile from a pack does not go out as another")
    ns.CreateProfile("Curated")
    Flush()
    local made = ns.DB()
    Check(ns.ExportPack() == nil, "an empty profile makes no pack")
    made.presets, made.bossPreset = { ["73"] = { p1 = { name = "Main", list = { 871 } } } }, { ["73:3001"] = "p1" }
    made.bossOff, made.sounds, made.disabled = { ["3002"] = true }, { ["871"] = "voice:wall" }, { [12975] = true }
    made.soundOn, made.coveredSkip, made.castBarColor = true, false, { r = 0, g = 1, b = 0 }
    made.castBarPos = { point = "TOP", relPoint = "TOP", x = 0, y = -5 }
    local text = ns.ExportPack()
    local back = ns.Profiles.Reminders(ns.DecodeProfile(text))
    Check(text:find("^NSRPACK2:") and back.presets["73"].p1.list[1] == 871 and back.bossPreset["73:3001"] == "p1"
        and back.bossOff["3002"] and back.sounds["871"] == "voice:wall" and back.disabled[12975],
        "a profile goes out as a pack with everything set per spec, boss and defensive")
    Check(back.soundOn == true and not back.tankHitSound and back.coveredSkip == false and back.castBarPos.x == 0
        and back.castBarPos.y == -5, "and its settings mean the same on the way back in")
    local realCheck, valid = ns.CheckPackLicense, true
    ns.CheckPackLicense = function() return valid, "expired" end
    local signed = ns.DecodeProfile(ns.ExportProfile() .. ":LIC1:abc")
    Check(signed and ns.Profiles.Reminders(signed).importedPack.licensed, "a signed profile string is read, and marked as licensed")
    API:ImportProfile(text .. ":LIC1:abc", "Subscriber")
    sv.profiles.Subscriber.tankReminder.callouts = { [871] = "Mine" }
    valid = false
    Check(not ns.DecodeProfile(text .. ":LIC1:abc"), "one whose licence has run out is refused")
    valid = true
    local checks = 0
    ns.CheckPackLicense = function(licence)
        checks = checks + 1
        return licence == "new", "expired"
    end
    API:ImportProfile(text .. ":LIC1:new", "Subscriber")
    Check(checks == 1 and sv.profiles.Subscriber.tankReminder.callouts[871] == "Mine",
        "updating does not need the old licence to still be good")
    ns.CheckPackLicense = realCheck

    ns.SwitchProfile("Curated")
    ns.ShowProfileExport()
    Flush()
    local box = Text("Make It a Pack")
    Check(box, "the Export dialog offers a pack")
    box:GetParent()._onClick()
    Check(Text("Make It a Profile") and Text("Profile: Curated. Its reminders and settings as a pack, the kind naowh.gg "
        .. "releases take."), "and swaps the string for one")
    Text("Close"):GetParent()._onClick()
    for _, name in ipairs({ "Robin", "Curated", "Subscriber" }) do sv.profiles[name] = nil end
    API:SetProfile("Naowh")
    Flush()
end
ns.ShowProfileMerge(PackString(theirs))
Flush()
Check(Text("Merge a Profile Into Yours") and Text("Take which specs") and Text("Protection"),
    "the Merge dialog lists the string's specs to tick")
Text("Cancel"):GetParent()._onClick()

ns.Reminders.Settings.Set("showText", true)
ns.ShowUnlockMode()
local preview = Text("Use Your Defensive")
Check(preview, "the HUD Editor previews the reminder callout")
local callout = preview:GetParent()
local _, _, _, x, y = callout:GetPoint()
Check(x == 1 and y == 2 and callout.mover:IsShown(), "the callout's mover sits at the profile's saved position")
callout.mover._placement.save({ point = "CENTER", relPoint = "CENTER", x = 5, y = 6 })
local pos = sv.profiles.Naowh.tankReminder.pos
Check(pos.x == 5 and pos.y == 6, "moving it saves the position to the profile")
callout.mover._placement.openSettings()
Check(Text("Icon and Text") and not Text("Sounds and Voice"), "its Settings opens only the Icon and Text card")
ns.HideUnlockMode()
Check(not callout.mover:IsShown() and not preview:IsShown() and not Text("Icon and Text"),
    "closing the HUD Editor hides the mover, the preview and the settings panel")

local known, cooling, said, chat = { [871] = true, [12975] = true }, {}, {}, {}
env.C_SpecializationInfo = { GetSpecialization = function() return 3 end,
    GetSpecializationInfo = function() return 73, nil, nil, nil, "TANK" end }
local book = {}
env.C_SpellBook = { IsSpellKnownOrInSpellBook = function(sid) return known[sid] == true end,
    GetNumSpellBookSkillLines = function() return #book > 0 and 1 or 0 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #book } end,
    GetSpellBookItemInfo = function(i) return book[i] end }
env.IsPlayerSpell = function() return false end
env.GetInventoryItemID = function() end
env.C_Spell = { GetSpellCooldown = function(sid) return { isActive = cooling[sid] == true, isOnGCD = false } end,
    IsSpellUsable = function() return true, false end,
    GetSpellName = function(sid) return "Spell " .. sid end, GetSpellTexture = function(sid) return sid end,
    GetOverrideSpell = function(sid) return sid end, GetBaseSpell = function(sid) return sid end,
    GetSpellCharges = function() end, GetSpellChargeDuration = function() end,
    GetSpellCooldownDuration = function() end, IsSpellPassive = function(sid) return sid == 4321 end }
env.C_Secrets = { ShouldSpellCooldownBeSecret = function() return true end }
env.C_UnitAuras = { GetAuraDataByIndex = function() end, GetPlayerAuraBySpellID = function() end }
env.C_VoiceChat = { SpeakText = function(_, text) said[#said + 1] = text end }
env.C_TTSSettings = { GetSpeechRate = function() return 0 end }
env.C_ChatInfo = { InChatMessagingLockdown = function() return false end,
    SendChatMessage = function(_, channel) chat[#chat + 1] = channel end }
env.LE_PARTY_CATEGORY_INSTANCE = 2
env.IsInGroup = function(category) return category == nil end
env.IsInRaid = function() return false end
local RS, Alert = ns.Reminders.Settings, ns.Reminders.Alert
ns.DB().presets["73"].p1.list = { 99999, 871, 12975 }
RS.Set("voiceOn", true)
RS.Set("coveredSkip", false)
Check(Alert.Fire("test") and Text("Wall") and said[1] == "Wall",
    "a reminder calls the first known, ready defensive with its callout, on screen and aloud")
clock = 20
cooling[871] = true
Alert.Fire("test")
Check(Text("Spell 12975") and said[2] == "Spell 12975", "one on cooldown passes to the next, named by its spell")
clock = 40
cooling[12975] = true
RS.Set("fallbackOn", true)
RS.Set("externalChat", true)
Alert.Fire("timeline:5")
local line = RS.Get("voiceNone")
Check(Text(line) and said[3] == line and chat[1] == "PARTY",
    "nothing ready calls for an external, aloud and in party chat")
clock = 41
Alert.Fire("other")
Check(#said == 3 and #chat == 1, "the same call is not repeated straight away")
cooling[871], cooling[12975] = nil, nil
clock = 60
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 871)
RS.Set("coveredSkip", true)
Check(Alert.Fire("test") == false, "a defensive cast a moment ago covers the hit")
clock = 80
Alert.Fire("test")
local wall = Text("Wall")
RS.Set("hideOnCast", true)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 871)
Check(wall and not wall:IsShown(), "casting the called defensive hides it")
clock = 90
local buffs = { { spellId = 2565 }, { spellId = 642 } }
env.C_UnitAuras.GetAuraDataByIndex = function(_, i) return buffs[i] end
env.C_UnitAuras.AuraIsBigDefensive = function(spellID) return spellID == 642 end
Check(Alert.Fire("test") == false, "a big defensive already up covers the hit")
buffs[2] = nil
Check(Alert.Fire("test") == true, "other buffs do not")
env.C_UnitAuras.GetAuraDataByIndex = function() end

clock = 95
RS.Set("coveredSkip", false)
ns.DB().presets["73"].p1.together = { ["871"] = true, ["12975"] = true }
Alert.Fire("together")
Check(Text("Wall and Spell 12975") and said[#said] == "Wall and Spell 12975",
    "a Called Together set is named as one, shown and spoken in list order")
cooling[12975] = true
clock = 110
Alert.Fire("together")
Check(Text("Wall") and said[#said] == "Wall", "a member on cooldown is left out rather than holding the call back")
cooling[12975] = nil
ns.DB().audioOff = { ["12975"] = true }
clock = 125
Alert.Fire("together")
Check(Text("Wall and Spell 12975") and said[#said] == "Wall", "a muted member is shown but not spoken")
ns.DB().audioOff, ns.DB().sounds = nil, { ["871"] = "none" }
clock = 130
Alert.Fire("sound none")
Check(said[#said] == "Wall and Spell 12975", "a spell whose saved sound is none is still spoken")
ns.DB().sounds = nil
local lit, LCG = {}, LibStub("LibCustomGlow-1.0")
LCG.PixelGlow_Start = function(w) lit[w] = true end
LCG.PixelGlow_Stop = function(w) lit[w] = nil end
local function Item(spellID, override)
    return { GetCooldownInfo = function() return { spellID = spellID, overrideSpellID = override } end }
end
local wallButton, reckButton = Item(871), Item(1719, 12975)
env.EssentialCooldownViewer = { GetItemFrames = function() return { Item(5), wallButton } end }
env.UtilityCooldownViewer = { GetItemFrames = function() return { reckButton } end }
local function Lit(button)
    for w in pairs(lit) do if w.all == button and w:IsShown() then return true end end
end
clock = 140
Alert.Fire("together")
Check(not next(lit), "the Cooldown Manager glow is off by default")
RS.Set("cdmGlow", true)
clock = 155
Alert.Fire("together")
Check(Lit(wallButton) and Lit(reckButton), "with it on, every member of the call glows on the Cooldown Manager, muted ones too")
ns.Reminders.Callout.Hide()
Check(not next(lit), "the glow ends with the callout")
RS.Set("cdmGlow", false)
env.EssentialCooldownViewer, env.UtilityCooldownViewer = nil, nil
ns.DB().presets["73"].p1.together, ns.DB().audioOff = nil, nil
do
    local played, realPlay, spoken = {}, env.PlaySoundFile, #said
    env.PlaySoundFile = function(path) played[#played + 1] = path:match("[^\\]+$") end
    RS.Set("soundOn", true)
    RS.Set("soundKey", "voice:dispel-me")
    clock = 158
    Check(Alert.Fire("own sound", nil, nil, 3, nil, nil, "voice:move-out") and #played == 1 and played[1] == "move-out.ogg"
        and #said == spoken, "an ability's own sound plays in place of the Alert Sound and the voice")
    clock = 170
    Alert.Fire("own sound", nil, nil, 3, nil, true, "voice:move-out")
    Check(#played == 2 and #said == spoken + 1, "an alert set to speak its callout does both")
    cooling[871], cooling[12975] = true, true
    clock = 180
    Check(Alert.Fire("own sound", nil, false, 3, nil, nil, "voice:move-out") == false and played[3] == "move-out.ogg",
        "and it plays with nothing ready to call")
    ns.Reminders.Integrations.Display({ trigger = { spellID = 5 },
        display = { type = "icon", text = "", dur = 3, sound = "voice:move-out" } })
    Check(#played == 4 and played[4] == "move-out.ogg", "so does a trash alert's")
    Alert.Fire("own sound", nil, true, 3, nil, nil, "voice:move-out")
    Check(#played == 5 and #said == spoken + 1, "the external call leaves the talking to it too")
    ns.Reminders.Integrations.Display({ trigger = { spellID = 5 },
        display = { type = "icon", text = "Kick", dur = 3, sound = "voice:dispel-me" } })
    Check(played[6] == "dispel-me.ogg", "and an alert with its own text plays its sound")
    cooling[871], cooling[12975] = nil, nil
    RS.Set("enabled", false)
    Alert.Fire("own sound", nil, nil, 3, nil, nil, "voice:move-out")
    Check(#played == 6, "but not with Smart Reminders off")
    RS.Set("enabled", true)
    RS.Set("soundOn", false)
    RS.Set("soundKey", "none")
    env.PlaySoundFile = realPlay
end

clock = 100
RS.Set("coveredSkip", false)
local Pick = ns.Reminders.Pick
local itemCached = false
env.GetInventoryItemID = function(_, slot) return slot == 13 and 1234 or nil end
env.C_Item = { GetItemSpell = function(itemID) if itemCached and itemID == 1234 then return "Trinket", 5555 end end,
    IsItemDataCachedByID = function() return itemCached end }
env.GetInventoryItemTexture = function(_, slot) return "item" .. slot end
local trinketStart, trinketLength = 0, 0
env.GetInventoryItemCooldown = function() return trinketStart, trinketLength end
Fire("PLAYER_EQUIPMENT_CHANGED")
ns.DB().presets["73"].p1.list = { 5555, 871 }
Check(Pick.Choose(ns.DB().presets["73"].p1.list) == 871, "a trinket still loading is not offered yet")
itemCached = true
Alert.Fire("trinket")
local trinketText = Text("Spell 5555")
Check(trinketText, "a worn on-use trinket on the preset is called like a spell once its item has loaded")
Check(trinketText:GetParent().icons[1].texture:GetTexture() == "item13", "a trinket is shown with its item's icon")
trinketStart, trinketLength = clock, 90
Check(Pick.Choose({ 5555, 871 }) == 871 and ns.DB().learned["5555"] == 90,
    "a readable trinket cooldown is respected and its length learned")
trinketStart, trinketLength = 0, 0
env.issecretvalue = function(v) return v == "sealed" end
env.GetInventoryItemCooldown = function() return "sealed", "sealed" end
Check(Pick.Choose({ 5555, 871 }) == 5555, "a sealed trinket nobody has used is offered")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 5555)
clock = clock + 60
Check(Pick.Choose({ 5555, 871 }) == 871, "after its use, a sealed trinket is counted down from the learned length")
clock = clock + 31
Check(Pick.Choose({ 5555, 871 }) == 5555, "and offered again when that runs out")
env.issecretvalue = function() return false end
env.GetInventoryItemCooldown = function() return 0, 0 end

local fired, delays, states = {}, {}, {}
local realFire = Alert.Fire
Alert.Fire = function(...) fired[#fired + 1] = { ... } end
env.C_Timer.NewTimer = function(delay, fn)
    local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
    delays[#delays + 1] = { delay = delay, timer = t }
    return t
end
env.C_EncounterTimeline = { GetEventState = function(id) return states[id] end }
local function Run(i) local t = delays[i].timer; if not t.cancelled then t.fn() end end
ns.Reminders.TIMELINE[3001] = { [0] = { { spellID = 1111, durations = { 30, 32.5 } },
    { spellID = 2222, durations = { 45 } }, { spellID = 3333, durations = { 60 } }, { spellID = 4444, durations = { 60 } } } }
ns.DB().abilityBindings["73"]["3001"] = { [2222] = { enabled = false },
    [3333] = { enabled = true, leadTime = 1, sound = "voice:move-out" } }
RS.Set("leadTime", 3)
RS.Set("bossSource", "timeline")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 1, source = 0, duration = 32.5 })
Check(#delays == 1 and delays[1].delay == 29.5, "a known bar is matched by its length and timed to the lead time")
Run(1)
Check(fired[1] and fired[1][1] == "timeline:1111" and fired[1][4] == 3,
    "it fires the reminder for that ability, with the seconds left to the hit")
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 2, source = 1, duration = 30 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 3, source = 0, duration = 37 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 4, source = 0, duration = 45 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 5, source = 0, duration = 60 })
Check(#delays == 1, "addon bars, unknown lengths, switched-off abilities and lengths two abilities share are left alone")
ns.Reminders.TIMELINE[3001][0][4] = nil
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 6, source = 0, duration = 60 })
Check(delays[2] and delays[2].delay == 59, "an ability's own lead time wins")
clock = clock + 10
states[6] = 1
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 6)
clock = clock + 100
states[6] = 0
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 6)
Check(delays[2].timer.cancelled and delays[3] and delays[3].delay == 49, "a paused bar picks up where it stopped")
states[6] = 3
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 6)
Run(3)
Check(#fired == 1, "a cancelled bar does not fire")
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 7, source = 0, duration = 30 })
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Run(4)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 8, source = 0, duration = 30 })
Check(#fired == 1 and #delays == 4, "the end of the encounter drops what is pending and stops matching")
local Match = ns.Reminders.Timeline.Match
local rounded = { { spellID = 9, durations = { 16 }, round = 0 } }
Check(Match(rounded, 15.6) == 9 and Match(rounded, 16.4) == 9 and Match(rounded, 16.6) == nil,
    "a rounded length matches every bar that rounds to it")
ns.Reminders.TIMELINE[3002] = { [0] = { { spellID = 5555, durations = { 20 }, round = 0, listed = false },
    { spellID = 6666, durations = { 25 }, round = 0, listed = false } } }
ns.DB().abilityBindings["73"]["3002"] = { [6666] = { enabled = true, sound = "voice:move-out" } }
Fire("ENCOUNTER_START", 3002, "Seeded", 16, 20)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 20, source = 0, duration = 19.7 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 21, source = 0, duration = 25.3 })
Check(#delays == 5 and math.abs(delays[5].delay - 22.3) < 0.001,
    "an unlisted ability only fires once switched on")
Run(5)
Check(fired[#fired][1] == "timeline:6666" and fired[#fired][7] == "voice:move-out", "and brings its own sound")
fired[#fired] = nil
do
    local calls, played, realPlay = #fired, {}, env.PlaySoundFile
    env.PlaySoundFile = function(path) played[#played + 1] = path:match("[^\\]+$") end
    local binding = { enabled = true, mode = "sound", sound = "voice:move-out" }
    local Call = ns.Reminders.Timeline.Call
    Check(Call("test", 6666, binding, 3) and #fired == calls and played[1] == "move-out.ogg",
        "a sound only ability plays its sound and calls no defensive")
    binding.sound = nil
    Check(Call("test", 6666, binding, 3) == false and #played == 1, "without a sound it says nothing played")
    RS.Set("soundKey", "voice:dispel-me")
    Check(Call("test", 6666, binding, 3) and played[2] == "dispel-me.ogg", "it falls back to the Alert Sound")
    RS.Set("enabled", false)
    Check(Call("test", 6666, binding, 3) == false and #played == 2, "and is quiet with Smart Reminders off")
    RS.Set("enabled", true)
    RS.Set("soundKey", "none")
    env.PlaySoundFile = realPlay
end
Fire("ENCOUNTER_END", 3002, "Seeded", 16, 20, 1)
ns.DB().abilityBindings["73"]["3002"], ns.Reminders.TIMELINE[3002] = nil, nil
ns.Reminders.TIMELINE[3003] = { [0] = { { spellID = 7777, durations = { 18 }, requeue = false },
    { spellID = 8888, durations = { 45 } } } }
Fire("ENCOUNTER_START", 3003, "Requeue", 8, 5)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 40, source = 0, duration = 18 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 41, source = 0, duration = 45 })
local first = #delays
clock = clock + 18
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 42, source = 0, duration = 18 })
states[40] = 2
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 40)
Check(delays[first + 1] and delays[first + 1].timer.cancelled, "a requeue false ability drops the bar added as one lands")
clock = clock + 27
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 43, source = 0, duration = 45 })
states[41] = 2
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 41)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 44, source = 0, duration = 18 })
clock = clock + 1
states[42] = 2
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 42)
Check(not delays[first + 2].timer.cancelled and not delays[first + 3].timer.cancelled,
    "other abilities keep that bar, and a bar added in another frame is kept")
Fire("ENCOUNTER_END", 3003, "Requeue", 8, 5, 1)
ns.Reminders.TIMELINE[3003] = nil
ns.Reminders.TIMELINE[3004] = { [0] = { { spellID = 1212, durations = { 5 } }, { spellID = 1313, durations = { 10 } },
    { spellID = 1414, durations = { 30 } } } }
Fire("ENCOUNTER_START", 3004, "Recast", 8, 5)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 50, source = 0, duration = 5 })
clock = clock + 5.02
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 51, source = 0, duration = 45 })
Run(#delays)
Check(delays[#delays].delay == 42 and fired[#fired][1] == "timeline:1212",
    "a bar added as another's timer runs out is that ability's recast, whatever its length")
states[50] = 2
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 50)
clock = clock + 1
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 52, source = 0, duration = 10 })
clock = clock + 11
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 53, source = 0, duration = 30 })
local byLength = #delays
states[52] = 2
Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", 52)
Run(#delays)
Check(delays[byLength].timer.cancelled and delays[#delays].delay == 27 and fired[#fired][1] == "timeline:1313",
    "a bar added in the frame another lands is that ability's recast, over its own length")
clock = clock + 30.02
local reset, before = #delays, #fired
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 54, source = 0, duration = 5 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 55, source = 0, duration = 10 })
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 56, source = 0, duration = 30 })
for i = reset + 1, #delays do Run(i) end
Check(delays[reset + 1].timer.cancelled and #fired == before + 3 and fired[before + 1][1] == "timeline:1212"
    and fired[before + 2][1] == "timeline:1313" and fired[before + 3][1] == "timeline:1414",
    "bars added together as one runs out are a rotation reset, each matched by its length")
Fire("ENCOUNTER_END", 3004, "Recast", 8, 5, 1)
ns.Reminders.TIMELINE[3004] = nil

local function BW(message, ...) bwHandlers[message](message, ...) end
local function DBMEvent(event, ...) dbmHandlers[event](event, ...) end
fired, delays = {}, {}
Alert.Fire = function(...) fired[#fired + 1] = { ... } end
RS.Set("bossSource", "bigwigs")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 9, source = 0, duration = 30 })
Check(#delays == 1, "the game's timeline calls while the chosen boss mod has named no ability this pull")
BW("BigWigs_Timer", {}, nil, 20, nil, "Unnamed")
Check(#delays == 1 and not delays[1].timer.cancelled, "a bar that names none leaves it to the timeline")
BW("BigWigs_Timer", {}, 1111, 30, nil, "Big Hit")
Check(table.remove(delays, 1).timer.cancelled, "the timeline stands down once the boss mod names one")
Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 10, source = 0, duration = 30 })
Check(#delays == 1, "and stays down for the rest of the pull")
BW("BigWigs_Timer", {}, 9999, 30, nil, "Unlisted")
BW("BigWigs_Timer", {}, 2222, 45, nil, "Switched Off")
Check(#delays == 1 and delays[1].delay == 27, "a boss mod bar for a listed ability is timed to the lead time")
Run(1)
Check(fired[1] and fired[1][1] == "bossmod:1111" and fired[1][4] == 3,
    "it fires the reminder for that ability, with the seconds left to the hit")
BW("BigWigs_Timer", {}, 3333, 60, nil, "Slam")
BW("BigWigs_StopBar", {}, "Slam")
Run(2)
Check(#fired == 1 and delays[2].delay == 59, "a stopped bar does not fire, and the ability's own lead time is used")
clock = clock + 10
BW("BigWigs_Message", {}, 1111, "Big Hit")
Check(#fired == 2 and fired[2][4] == nil, "a boss mod message for a listed ability fires straight away, with no countdown")
BW("BigWigs_Message", {}, 3333, "Slam")
Check(fired[3][7] == "voice:move-out" and fired[2][7] == nil, "an ability's own sound goes with it")
fired[3] = nil
do
    local own, realSound, sounded = ns.DB().abilityBindings["73"]["3001"][3333], Alert.Sound, nil
    Alert.Sound = function(trigger, sound) sounded = trigger .. " " .. sound end
    own.mode = "sound"
    BW("BigWigs_Timer", {}, 3333, 60, nil, "Slam")
    Run(#delays)
    Check(#fired == 2 and sounded == "bossmod:3333 voice:move-out", "a boss mod bar for a sound only ability plays it")
    own.mode, Alert.Sound, delays[#delays] = nil, realSound, nil
end
RS.Set("bossSource", "dbm")
BW("BigWigs_Message", {}, 1111, "Big Hit")
DBMEvent("DBM_TimerBegin", "Timer1111", "Big Hit", 30, nil, nil, 1111)
DBMEvent("DBM_TimerStop", "Timer1111")
Run(3)
clock = clock + 10
DBMEvent("DBM_Announce", nil, nil, nil, 1111)
Check(#fired == 3 and delays[3].timer.cancelled, "only the chosen boss mod is followed, with DBM's timers and stops")
ns.Reminders.DBM_TO_BIGWIGS[7777] = 1111
ns.Reminders.DBM_TO_BIGWIGS[8888] = 3333
DBMEvent("DBM_TimerBegin", "Timer7777", "Big Hit", 30, nil, nil, 7777)
Run(4)
Check(fired[4] and fired[4][1] == "bossmod:1111", "DBM's ID for an ability is read as BigWigs' ID for it")
ns.DB().abilityBindings["73"]["3001"][8888] = { enabled = false }
DBMEvent("DBM_TimerBegin", "Timer8888", "Slam", 60, nil, nil, 8888)
Check(#delays == 4, "a binding under DBM's own ID is kept, though BigWigs has another ID for it")
ns.DB().abilityBindings["73"]["3001"][8888] = nil
local n, startClock = #delays, clock
DBMEvent("DBM_TimerBegin", "Timer1111", "Big Hit", 30, nil, nil, 1111)
clock = clock + 7
DBMEvent("DBM_TimerPause", "Timer1111")
Check(delays[n + 1].timer.cancelled and #delays == n + 1, "a paused DBM timer holds its callout")
clock = clock + 100
DBMEvent("DBM_TimerResume", "Timer1111")
Check(delays[n + 2] and delays[n + 2].delay == 20, "and a resumed one picks it up where it paused")
RS.Set("bossSource", "bigwigs")
BW("BigWigs_Timer", {}, 3333, 60, nil, "Slam")
BW("BigWigs_PauseBar", {}, "Slam")
BW("BigWigs_StopBar", nil, nil, 42)
BW("BigWigs_ResumeBar", {}, "Slam")
Check(delays[n + 3].timer.cancelled and delays[n + 4] and delays[n + 4].delay == 59,
    "BigWigs bars pause and resume too, and a stop by timeline event alone leaves them be")
local printed, realPrint, realCopy, copied = {}, ns.Print, ns.ShowCopyBox, nil
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.ShowCopyBox = function(_, text, onClose) copied = { text, onClose } end
local function Said(...)
    for _, line in ipairs(printed) do
        local all = true
        for i = 1, select("#", ...) do all = all and line:find((select(i, ...)), 1, true) ~= nil end
        if all then return true end
    end
end
env.SlashCmdList.NAOWHSMARTREMINDERS("keys")
Check(Said("(1111)", "calls") and Said("(9999)", "not on this boss") and Said("(2222)", "switched off for this boss"),
    "/nsr keys lists what the boss timer named this pull and what each did")
env.SlashCmdList.NAOWHSMARTREMINDERS("status")
Check(Said("boss timer: BigWigs") and Said("in encounter 3001"), "/nsr status says where callouts come from")
env.SlashCmdList.NAOWHSMARTREMINDERS("trace")
BW("BigWigs_Message", {}, 1111, "Big Hit")
env.SlashCmdList.NAOWHSMARTREMINDERS("trace")
env.SlashCmdList.NAOWHSMARTREMINDERS("export")
Check(copied and copied[2] == nil and copied[1]:find("message", 1, true) and copied[1]:find("(1111): calls", 1, true)
    and not copied[1]:find("|c", 1, true), "/nsr trace records the pull and /nsr export opens it as plain text")
env.SlashCmdList.NAOWHSMARTREMINDERS("cds")
Check(Said("1. ") and Said("a callout now"), "/nsr cds reads the preset and says what a callout would do now")
ns.Print, ns.ShowCopyBox = realPrint, realCopy
clock = startClock
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Alert.Fire = realFire

local shape, recharge = { maxCharges = 2, isActive = false }, nil
known[5000] = true
env.C_Spell.GetSpellCharges = function(sid) return sid == 5000 and shape or nil end
env.C_Spell.GetSpellChargeDuration = function(sid)
    if sid ~= 5000 or not recharge then return nil end
    return { GetTotalDuration = function() return recharge.total end,
        GetRemainingDuration = function() return recharge.total - (clock - recharge.start) end }
end
local list = { 5000, 871 }
clock = 1000
Check(Pick.Choose(list) == 5000, "a charge spell with every charge in hand is called")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-6", 5000)
shape.isActive, recharge = true, { total = 60, start = clock }
Check(Pick.Choose(list) == 5000, "one charge spent leaves one in hand, though the spell is recharging")
clock = 1005
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", 5000)
Check(Pick.Choose(list) == 871, "with both spent it passes to the next defensive")
Check(ns.DB().clientRecharge["5000"] == 60, "the client's recharge time is kept")
clock = 1061
recharge.start = 1060
Check(Pick.Choose(list) == 5000, "a charge landing, seen as the recharge restarting, puts the spell back")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-8", 5000)
recharge = nil
clock = 1200
Check(Pick.Choose(list) == 5000 and ns.Reminders.Charges.Available(5000) == 1,
    "with no recharge to read, time climbs the count back, but never to full while still recharging")
env.C_Secrets.ShouldSpellCooldownBeSecret = function() return false end
shape.currentCharges = 0
Check(Pick.Choose(list) == 871, "a readable charge count is taken as it is")
env.C_Secrets.ShouldSpellCooldownBeSecret = function() return true end
local overShape = { maxCharges = 2, isActive = false }
known[5001] = true
env.C_Spell.GetSpellCharges = function(sid) return sid == 5001 and overShape or nil end
env.C_Spell.GetBaseSpell = function(sid) return sid == 5001 and 5000 or sid end
clock = 1300
Check(ns.Reminders.Charges.Available(5001) == 2, "a charge spell listed under its override ID starts full")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-10", 5001)
Check(ns.Reminders.Charges.Available(5001) == 1, "and counts its own casts down")
env.C_Spell.GetBaseSpell = function(sid) return sid end

local aimed = true
env.UnitShouldDisplaySpellTargetName = function(unit) return unit == "boss1" and aimed end
env.UnitSpellTargetName = function() return "Tankname" end
env.UnitSpellTargetClass = function() return "SECRET" end
env.C_ClassColor = { GetClassColor = function(class) if class == "SECRET" then error("secret class") end end }
clock = 200
Alert.Fire("test")
Fire("UNIT_SPELLCAST_START", "boss1", "Cast-3", 1)
Check(not Text("Tankname"), "boss cast targets stay hidden while the option is off")
RS.Set("castTargetBoss", true)
Fire("UNIT_SPELLCAST_START", "target", "Cast-4", 1)
Check(not Text("Tankname"), "only boss units name a cast target")
Fire("UNIT_SPELLCAST_START", "boss1", "Cast-5", 1)
local named = Text("Tankname")
Check(named, "a boss cast names its target under the reminder, even when the class colour cannot be read")
clock = 230
Alert.Fire("test")
Check(not named:IsShown(), "a new reminder clears the previous target")
aimed = false
Fire("UNIT_SPELLCAST_START", "boss1", "Cast-6", 1)
Check(not named:IsShown(), "casts the game names no target for show nothing")
ns.Reminders.Callout.Hide()
aimed = true
Fire("UNIT_SPELLCAST_START", "boss1", "Cast-7", 1)
Check(not named:IsShown(), "no target line without a reminder on screen")

do
    local function TestCallout()
        local callout, showIcon, countdown, hour = named:GetParent(), RS.Raw("showIcon"), nil, 300
        function methods:SetCooldown(start, length) self.start, self.length = start, length end
        local function Call(hitIn, ability)
            hour = hour + 30
            clock = hour
            Alert.Fire("test", nil, nil, hitIn, nil, nil, nil, ability)
            countdown = callout.icons[1]
        end
        RS.Set("showIcon", true)
        Call(3, "Repulsing Slam")
        Check(countdown.ring:IsShown() and countdown.ring.start == clock and countdown.ring.length == 3
            and countdown.track:IsShown(), "a callout that knows when the hit lands counts down with a ring")
        Check(not callout.bar:IsShown() and not countdown.number:IsShown(), "and with nothing else")
        Check(callout.ability:IsShown() and callout.ability:GetText() == "Repulsing Slam"
            and callout.ability.points.TOPLEFT[4] < callout.text.points.TOPLEFT[4], "the ability is under the defensive")
        Check(callout.text.points.TOPLEFT[3] == RS.Get("iconSize") / 2 + 14, "both are to the right of the icon")
        Flush()
        Check(not callout.icons[1]:IsShown() and not callout.ability:IsShown(), "all of it goes with the callout")
        Call()
        Check(not countdown.ring:IsShown() and countdown.track:IsShown() and not callout.ability:IsShown(),
            "a callout with no hit time and no ability leaves both out")

        ns.Reminders.Callout.Show({ "a", "b" }, "Both", nil, 3)
        Check(callout.icons[2]:IsShown() and callout.icons[2].ring:IsShown()
            and callout.text.points.TOPLEFT[3] == RS.Get("iconSize") * 1.5 + 18, "the text makes room for a second defensive")
        Call(3)
        Check(not callout.icons[2]:IsShown(), "whose icon goes when just one is called")

        RS.Set("calloutCountdown", "NUMBER")
        Call(3)
        Check(countdown.number:GetText() == "3" and countdown.number:IsShown() and not countdown.ring:IsShown()
            and not countdown.track:IsShown(), "the countdown can be a number")
        clock = clock + 1.5
        countdown.scripts.OnUpdate(countdown)
        Check(countdown.number:GetText() == "2", "which counts down")
        ns.Reminders.Callout.Hide()
        Check(countdown.scripts.OnUpdate == nil, "and stops with the callout")

        RS.Set("calloutCountdown", "BAR")
        Call(3)
        Check(callout.bar:IsShown() and callout.bar.points.TOPLEFT[4] < callout.text.points.TOPLEFT[4]
            and not countdown.number:IsShown(), "or a bar under the text")
        Flush()
        Check(not callout.bar:IsShown(), "the bar goes when the hit lands")
        Call()
        Check(not callout.bar:IsShown(), "and needs a hit time")
        RS.Set("calloutCountdown", "NONE")
        Call(3)
        Check(not callout.bar:IsShown() and not countdown.ring:IsShown() and not countdown.number:IsShown(),
            "or nothing at all")
        RS.Set("calloutCountdown", nil)

        Check(not callout.panel:IsShown() and not callout.panel.fill:IsShown(), "the background is clean by default")
        RS.Set("calloutFramed", true)
        Call(3, "Repulsing Slam")
        local left, right = callout.panel.points.TOPLEFT[3], callout.panel.points.BOTTOMRIGHT[3]
        Check(callout.panel:IsShown() and left < -RS.Get("iconSize") / 2
            and right > callout.text.points.TOPLEFT[3] + callout.text:GetStringWidth(), "a frame goes around all of it")
        ns.Reminders.Callout.Hide()
        Check(not callout.panel:IsShown() and not callout.panel.fill:IsShown(), "and goes with the callout")
        RS.Set("calloutFramed", nil)

        for side, point in pairs({ LEFT = "TOPRIGHT", TOP = "TOP", BOTTOM = "TOP" }) do
            RS.Set("textSide", side)
            Call(3, "Repulsing Slam")
            local at = callout.text.points[point]
            Check(at and (side == "LEFT" and at[3] < 0 or side == "TOP" and at[4] > 0 or side == "BOTTOM" and at[4] < 0),
                "the text can go to the " .. side)
        end
        RS.Set("textSide", nil)
        RS.Set("showIcon", false)
        Call(3)
        Check(callout.text.points.TOP[3] == 0 and not countdown:IsShown(), "text alone is centered")
        RS.Set("showIcon", showIcon)
        ns.Reminders.Callout.Hide()
        methods.SetCooldown = nil
    end
    TestCallout()
end

local cdm = {
    { spellID = 871, linkedSpellIDs = {}, isKnown = true, hasAura = false, selfAura = true },
    { spellID = 12975, linkedSpellIDs = {}, isKnown = true, hasAura = false, selfAura = true },
    { spellID = 3411, linkedSpellIDs = {}, isKnown = true, hasAura = true, selfAura = false },
    { spellID = 6673, linkedSpellIDs = {}, isKnown = true, hasAura = true, selfAura = true },
}
env.Enum.CooldownViewerCategory = { Essential = 0, Utility = 1 }
env.INVSLOT_TRINKET1, env.INVSLOT_TRINKET2 = 13, 14
env.C_CooldownViewer = { GetCooldownViewerCategorySet = function(category) return category == 0 and { 1, 2, 3, 4 } or {} end,
    GetCooldownViewerCooldownInfo = function(id) return cdm[id] end }
env.C_UnitAuras.AuraIsBigDefensive = function(sid) return sid == 871 or sid == 12975 or sid == 3411 end
env.C_Spell.IsExternalDefensive = function(sid) return sid == 3411 end
local presetsDB = ns.DB()
presetsDB.presets["73"] = { p1 = { name = "Default", list = { 871 } } }
presetsDB.activePreset["73"] = "p1"
local function PresetRow(name, spare)
    for _, f in ipairs(frames) do
        if f.spells and f.name.text == name and f:IsShown() and f.cog:IsShown() == not spare then return f end
    end
end
local function Press(label) Text(label):GetParent()._onClick(); Flush() end
local function ShowAll(on)
    for _, f in ipairs(frames) do if f._tipTitle == "Show All Cooldowns" and f:IsShown() then f._set(on) end end
end
local function Folded(name)
    for _, f in ipairs(frames) do if f.kind == "Button" and f.key and f:IsShown() and f.name and f.name.text == name then return f end end
end
-- The page's Delete, then the one in the box that asks.
local function DeletePresetInUse()
    Press("Delete")
    local ask
    for _, f in ipairs(frames) do if f._onClick and f.label and f.label.text == "Delete" and f:IsShown() then ask = f end end
    ask._onClick()
    Flush()
end
ns.OpenOptionsWindow("Cooldown Presets")
Flush()
Check(Text("Default") and Text("Add Preset"), "the Cooldown Presets page shows the spec's presets")
Check(PresetRow("Spell 871").number.text == "1" and PresetRow("Spell 12975", true) and PresetRow("Trinket", true),
    "it lists the preset in use in order, then the spare defensives and worn trinkets")
Check(not PresetRow("Spell 3411", true) and not PresetRow("Spell 6673", true), "externals and non-defensives are left out")
ShowAll(true)
Flush()
Check(PresetRow("Spell 6673", true) and PresetRow("Spell 3411", true),
    "Show All Cooldowns offers everything on the Cooldown Manager")
ShowAll(false)
Flush()
Check(not PresetRow("Spell 6673", true), "and switching it off narrows the choices again")
PresetRow("Spell 12975", true).action._onClick()
Flush()
Check(presetsDB.presets["73"].p1.list[2] == 12975 and PresetRow("Spell 12975").number.text == "2",
    "adding a spare puts it last on the list")
Check(not PresetRow("Spell 871").action:IsShown(), "the first one cannot move up")
PresetRow("Spell 12975").action._onClick()
Flush()
Check(presetsDB.presets["73"].p1.list[1] == 12975 and PresetRow("Spell 871").number.text == "2", "Move Up moves one up")
do
    local first, second = PresetRow("Spell 12975"), PresetRow("Spell 871")
    first.GetTop, first.GetBottom = function() return 100 end, function() return 60 end
    second.GetTop, second.GetBottom = function() return 60 end, function() return 20 end
    env.GetCursorPosition = function() return 0, 40 end
    first.scripts.OnDragStart(first)
    first.scripts.OnDragStop(first)
    Flush()
    Check(presetsDB.presets["73"].p1.list[2] == 12975, "a row can be dragged onto another")
end
PresetRow("Spell 871").remove.onClick()
Flush()
Check(presetsDB.presets["73"].p1.list[1] == 12975 and #presetsDB.presets["73"].p1.list == 1 and PresetRow("Spell 871", true),
    "its x takes it off the list")
PresetRow("Spell 871", true).remove.onClick()
Flush()
Check(presetsDB.hidden["73"]["871"] and not PresetRow("Spell 871", true) and Text("Restore Removed"),
    "removing a spare hides it from the choices")
Press("Restore Removed")
Check(presetsDB.hidden["73"] == nil and PresetRow("Spell 871", true) and not Text("Restore Removed"),
    "restoring brings it back")
Check(not Text("Delete"), "the last preset cannot be deleted")
Press("Add Preset")
Press("Create")
Check(presetsDB.presets["73"].own1 and presetsDB.activePreset["73"] == "own1" and Text("Preset 1") and Folded("Default"),
    "adding a preset names it, puts it in use and folds the other one")
Check(Pick.List(73)[1] == nil, "the engine follows the preset in use")
Folded("Default").scripts.OnClick(Folded("Default"))
Flush()
Check(presetsDB.activePreset["73"] == "p1" and Pick.List(73)[1] == 12975, "clicking a preset switches to it")
do
    local saved, picks = presetsDB.abilityBindings, presetsDB.bossPreset
    presetsDB.presets["73"].p9 = { name = "Big Hits", list = {} }
    presetsDB.bossPreset = { ["73:3001"] = "p9", ["71:3001"] = "p9" }
    presetsDB.abilityBindings = { ["73"] = { ["3001"] = { [1111] = { enabled = true, preset = "p9" } } } }
    ns.UI:RefreshPage(true)
    Flush()
    Folded("Big Hits").scripts.OnClick(Folded("Big Hits"))
    Flush()
    local realConfirm, asked = ns.Confirm, nil
    ns.Confirm = function(text, ...) asked = text; return realConfirm(text, ...) end
    DeletePresetInUse()
    ns.Confirm = realConfirm
    Check(asked:find("for 2 bosses", 1, true) and not presetsDB.presets["73"].p9, "deleting a preset says how many bosses use it")
    Check(presetsDB.bossPreset["73:3001"] == nil and presetsDB.bossPreset["71:3001"] == "p9"
        and presetsDB.abilityBindings["73"]["3001"][1111].preset == nil, "and puts them back on the one in use")
    presetsDB.abilityBindings, presetsDB.bossPreset, presetsDB.activePreset["73"] = saved, picks, "p1"
    ns.UI:RefreshPage(true)
    Flush()
end
Folded("Preset 1").scripts.OnClick(Folded("Preset 1"))
Flush()
DeletePresetInUse()
Check(presetsDB.presets["73"].own1 == nil and not Text("Preset 1") and presetsDB.activePreset["73"] == "p1",
    "a preset can be deleted, and another takes its place")

PresetRow("Spell 12975").cog.onClick()
Flush()
Check(Text("Audio") and Text("Edit Callout"), "an ability's cog opens its audio settings")
Text("Edit Callout"):GetParent()._onClick()
local calloutBox
for _, f in ipairs(frames) do if f.kind == "EditBox" and f:IsShown() and f.text == "Spell 12975" then calloutBox = f end end
do
    local speak, heard = ns.Reminders.Speak, nil
    ns.Reminders.Speak = function(text) heard = text end
    Press("Hear It")
    Check(heard == "Spell 12975", "Hear It speaks the callout")
    ns.Reminders.Speak = speak
end
calloutBox:SetText("Recklessness")
Text("Save"):GetParent()._onClick()
Check(presetsDB.callouts[12975] == "Recklessness", "its callout can be renamed")
Text("Audio"):GetParent()._cfg.setValue(false)
Check(presetsDB.audioOff["12975"] and not Text("Edit Callout"), "and its audio switched off")
Text("Close"):GetParent()._onClick()
PresetRow("Spell 871", true).action._onClick()
Flush()
local function Cogs(name) PresetRow(name).cog.onClick(); Flush() end
Cogs("Spell 12975")
Text("Call Together"):GetParent()._cfg.setValue(true)
Text("Close"):GetParent()._onClick()
Flush()
Check(PresetRow("Spell 12975") and presetsDB.presets["73"].p1.together["12975"], "a set of one is an ordinary row")
Cogs("Spell 871")
Text("Call Together"):GetParent()._cfg.setValue(true)
Text("Close"):GetParent()._onClick()
Flush()
Check(PresetRow("Recklessness and Wall") and not PresetRow("Spell 871"),
    "a Called Together set is drawn as one row, by its callouts")
Cogs("Recklessness and Wall")
Check(Text("Called Together") and Text("Recklessness"), "the set's cog lists its members")
Text("Recklessness"):GetParent()._onClick()
Flush()
Check(Text("Call Together") and Text("Audio"), "each member opens its own settings")
Text("Close"):GetParent()._onClick()
PresetRow("Recklessness and Wall").remove.onClick()
Flush()
Check(#presetsDB.presets["73"].p1.list == 0 and Text("Nothing on this preset yet. Add a defensive below."),
    "the set's x takes every member off the list")
presetsDB.presets["73"].p1.together = nil
presetsDB.presets["73"].p1.list = { 1, 2, 3, 4, 5, 6, 7, 8 }
ns.UI:RefreshPage(true)
Flush()
PresetRow("Spell 871", true).action._onClick()
Check(#presetsDB.presets["73"].p1.list == 8, "the list holds eight at most")
presetsDB.presets["73"].p1.list = { 12975 }
local realSet = env.C_CooldownViewer.GetCooldownViewerCategorySet
env.C_CooldownViewer.GetCooldownViewerCategorySet = function() return {} end
local realBig = env.C_UnitAuras.AuraIsBigDefensive
env.C_UnitAuras.AuraIsBigDefensive = function(sid) return sid == 642 or sid == 643 end
book[1] = { spellID = 642, name = "Divine Shield", isPassive = false, isOffSpec = false }
book[2] = { spellID = 643, name = "Passive Shield", isPassive = true, isOffSpec = false }
ns.UI:RefreshPage(true)
Flush()
Check(PresetRow("Divine Shield", true) and not PresetRow("Passive Shield", true),
    "with the Cooldown Manager empty, the spellbook's big defensives are offered")
env.C_CooldownViewer.GetCooldownViewerCategorySet, env.C_UnitAuras.AuraIsBigDefensive = realSet, realBig
book[1], book[2] = nil, nil
ns.UI:RefreshPage(true)
Flush()

local function Starting(prefix)
    for _, f in ipairs(frames) do
        if type(f.text) == "string" and f.text:sub(1, #prefix) == prefix and f:IsShown() then return f end
    end
end
local BossPage = {}
function BossPage.Lane(sid)
    for _, f in ipairs(frames) do
        if f.ability and f.ability.spellID == sid and f.toggle and f:IsShown() then return f end
    end
end
-- A setting's row. While Edit Several is open its rows cover the page's, which can have the same names.
function BossPage.Cfg(label)
    local window = Text("Apply") and Text("Apply").parent.parent
    for _, f in ipairs(frames) do
        local cfg = f.text == label and f:IsShown() and f.parent and f.parent._cfg
        local top = f.parent
        while cfg and window and top and top ~= window do top = top.parent end
        if cfg and (not window or top) then return cfg end
    end
end
function BossPage.Pick(label, value)
    BossPage.Cfg(label).setValue(value)
    Flush()
end
function BossPage.Press(label)
    Text(label):GetParent()._onClick()
    Flush()
end
function BossPage.Tab(key)
    for _, f in ipairs(frames) do
        if f.key == key and f.want and f:IsShown() then f.scripts.OnClick(f) end
    end
    Flush()
end
function BossPage.Type(label, value)
    for _, f in ipairs(frames) do
        if f.kind == "EditBox" and f._tipTitle == label and f:IsShown() then
            if value then f:SetText(value) end
            return f
        end
    end
end
function BossPage.Switch(value)
    for _, f in ipairs(frames) do
        if f._tipTitle == "Call This Boss" and f:IsShown() then f._set(value) end
    end
    Flush()
end
-- Picks a trash dungeon by the link under the page's title.
function BossPage.Dungeon(name)
    for _, f in ipairs(frames) do
        if f.onOpen and f:IsShown() then f.onOpen() end
    end
    for _, f in ipairs(frames) do
        if f.art and f.onPick and f.label.text == name and f:IsShown() then
            f.onPick()
            return Flush()
        end
    end
    error("no dungeon called " .. name, 2)
end
local bossBindings = presetsDB.abilityBindings
bossBindings["73"]["3001"] = nil
ns.Reminders.TIMELINE[3001] = { [0] = { { spellID = 1111, durations = { 30 }, listed = false } } }
ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
Flush()
Check(Text("Test Dungeon") and Text("Big Boss") and Text("0 of 1 abilities called"),
    "Dungeon Bosses opens on the season's first dungeon and its first boss")
do
    local lane = BossPage.Lane(1111)
    Check(lane and not lane.on and #lane.ability.times == 6 and not BossPage.Lane(2222) and not next(bossBindings["73"]["3001"] or {}),
        "an ability we can time has a lane, off until it is switched on")
    local link = Text("Test Dungeon"):GetParent()
    link.scripts.OnClick(link)
    local tiles = {}
    for _, f in ipairs(frames) do if f.art and f.onPick and f:IsShown() then tiles[#tiles + 1] = f end end
    Check(#tiles == 1 and tiles[1].label.text == "Test Dungeon", "the dungeon's name opens the season's dungeons, without the raids")
    tiles[1].scripts.OnClick(tiles[1])
    Flush()
    Check(not tiles[1]:IsShown(), "picking one closes them")
end
BossPage.Press("+ Add Ability")
local function Picker(prefix)
    for _, f in ipairs(frames) do
        if f.enc and f.sid and f.label and f.label.text and f.label.text:sub(1, #prefix) == prefix and f:IsShown() then return f end
    end
end
Check(Picker("Crushing Blow") and Picker("Crushing Blow").label.text:find("Tank") and Picker("Crushing Blow").label.text:find("Dps")
    and Picker("Stomp") and not Picker("Tanks"),
    "Add Ability lists each journal spell once, with its roles, and skips section headers")
Picker("Crushing Blow").toggle._set(true)
Flush()
Check(bossBindings["73"]["3001"][1111].enabled == true, "ticking an ability adds it to the boss")
BossPage.Press("Close")
Check(BossPage.Lane(1111).on and BossPage.Lane(1111).ability.tip:find("Hits the tank.") and Text("1 of 1 abilities called"),
    "its lane is on, with its journal description")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
Check(ns.Reminders.Timeline.Wanted(1111), "an added ability fires")
BossPage.Switch(false)
Check(not ns.Reminders.Timeline.Wanted(1111) and not Text("+ Add Ability") and Starting("This boss is switched off"),
    "switching the boss off silences it")
BossPage.Switch(true)
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
for _, f in ipairs(frames) do
    if f._tipTitle == "Cooldown Preset" and f._set and f:IsShown() then f._set("p1") end
end
Flush()
Check(presetsDB.bossPreset["73:3001"] == "p1" and ns.Reminders.Timeline.Preset(nil, 3001) == "p1",
    "a boss can pick its own preset")
Check(BossPage.Cfg("Sound").getValue() == "_default" and BossPage.Cfg("Sound").values["voice:move-out"],
    "an ability starts on the usual sound")
BossPage.Pick("Sound", "voice:move-out")
BossPage.Pick("Warning Time", -5)
BossPage.Tab("more")
BossPage.Pick("Call for an External", not RS.Get("fallbackOn"))
ns.Reminders.realRecolor, ns.Reminders.RefreshAbilityColors = ns.Reminders.RefreshAbilityColors, function()
    ns.Reminders.recolored = true
end
BossPage.Tab("text")
BossPage.Pick("Color", "move")
ns.Reminders.RefreshAbilityColors = ns.Reminders.realRecolor
do
    local saved = bossBindings["73"]["3001"][1111]
    Check(saved.leadTime == -5 and saved.external == not RS.Get("fallbackOn") and not saved.mode,
        "an ability's settings save its warning time and external call as they change, and it calls a defensive")
    Check(saved.sound == "voice:move-out", "and its sound")
    Check(saved.abilityType == "move" and ns.Reminders.recolored, "and the type its color comes from, which recolors it")
    BossPage.Lane(1111).toggle._set(false)
    Flush()
    BossPage.Tab("call")
    BossPage.Pick("Warning Time", 4)
    Check(saved.leadTime == 4 and saved.enabled == false and not BossPage.Lane(1111).on,
        "changing the settings of one that is off leaves it off")
    BossPage.Lane(1111).toggle._set(true)
    Flush()
    BossPage.Pick("Sound Only", true)
    Check(saved.mode == "sound" and BossPage.Cfg("Sound Only").getValue() == true
        and Starting("Only its sound plays"), "or is saved, and shown, as sound only")

    local realPrint, said = ns.Print, nil
    ns.Print = function(msg) said = msg end
    BossPage.Press("Test This Call")
    Check(said == nil, "Test plays a sound only ability's sound")
    saved.sound = nil
    BossPage.Press("Test This Call")
    Check(said and said:find("has no sound"), "and says so when it has none")
    BossPage.Tab("more")
    BossPage.Pick("Countdown", "both")
    BossPage.Tab("text")
    BossPage.Type("Short Name", " Frontal ")
    Check(saved.countdown == "both" and saved.countdownText == "Frontal", "an ability's countdown and its text are saved")
    said = nil
    Text("Test This Call"):GetParent()._onClick()
    Check(said == nil, "Test starts with the countdown")
    Flush()
    Check(said and said:find("has no sound"), "and makes the call at its warning time")
    ns.Reminders.Countdown.StopAll()
    BossPage.Tab("more")
    Check(BossPage.Cfg("Countdown").getValue() == "both", "its settings show the countdown")
    BossPage.Pick("Countdown", "_default")
    BossPage.Tab("text")
    Check(BossPage.Type("Short Name").text == "Frontal", "and its text")
    BossPage.Type("Short Name", "")
    Check(saved.countdown == nil and saved.countdownText == nil, "and it can go back to the usual countdown")
    BossPage.Tab("call")
    ns.Print = realPrint
end
local function RemoveLane()
    BossPage.Press("Remove")
    for _, f in ipairs(frames) do
        if f.text == "Remove" and f:IsShown() and f.parent._onClick and not f.parent._tipTitle then
            f.parent._onClick()
            break
        end
    end
    Flush()
end
RemoveLane()
Check(bossBindings["73"]["3001"][1111] == nil and not BossPage.Lane(1111).on and not Text("Remove"),
    "removing an ability takes it off")
ns.Reminders.TIMELINE[3001][0][1].listed = nil
ns.UI:RefreshPage(true)
Flush()
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
Check(BossPage.Lane(1111).on and ns.Reminders.Timeline.Wanted(1111), "an ability our data lists is on and fires")
Check(bossBindings["73"]["3001"][1111] == nil, "showing it saves nothing")
BossPage.Lane(1111).toggle._set(false)
Check(bossBindings["73"]["3001"][1111].enabled == false and not ns.Reminders.Timeline.Wanted(1111),
    "switching it off saves that, and it stops firing")
Flush()
BossPage.Lane(1111).toggle._set(true)
Flush()
RemoveLane()
Check(bossBindings["73"]["3001"][1111].removed and not ns.Reminders.Timeline.Wanted(1111)
    and not BossPage.Lane(1111).on, "removing a listed ability keeps it off")
BossPage.Press("+ Add Ability")
Check(not Picker("Crushing Blow").toggle._get(), "Add Ability shows a removed listed ability as off")
Picker("Crushing Blow").toggle._set(true)
Check(ns.Reminders.Timeline.Wanted(1111) and not bossBindings["73"]["3001"][1111].removed, "and can add it back")
BossPage.Press("Close")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
bossBindings["73"]["3001"][1111] = nil
ns.Reminders.TIMELINE[3001] = nil
ns.UI:RefreshPage(true)
Flush()
Check(Starting("No abilities picked") and Starting("We have no timings"), "a boss without timings or abilities says so")
ns.Reminders.TIMELINE[3001] = { [0] = { { spellID = 1111, durations = { 30 }, listed = false } } }
bossBindings["71"] = { ["3001"] = { [2222] = { enabled = true } }, ["3002"] = { [7777] = { enabled = true } } }
ns.DB().customReminders = { ["3001"] = { x = { name = "Theirs", defensive = true, specID = 71, preset = "theirs",
    trigger = { type = "bwmsg", spellID = 5555 } } } }
ns.UI:RefreshPage(true)
Flush()
Text("Copy All Dungeons From a Spec"):GetParent()._onClick()
Text("Arms  (2)"):GetParent()._onClick()
do
    local set, copy = ns.DB().customReminders["3001"], nil
    for _, r in pairs(set) do if r.specID == 73 then copy = r end end
    Check(copy and copy.name == "Theirs" and copy.trigger ~= set.x.trigger and copy.preset == ns.DB().activePreset["73"]
        and set.x.specID == 71, "copying from a spec brings its reminders too, on this spec's preset")
    ns.DB().customReminders = nil
end
Check(bossBindings["73"]["3001"][2222] and not bossBindings["73"]["3002"],
    "copying from a spec brings its dungeon abilities, not its raid ones")
Check(bossBindings["73"]["3001"][2222] ~= bossBindings["71"]["3001"][2222], "as copies")

local loadedZone
local bossModule = { IsEncounterID = function(_, enc) return enc == 3001 end,
    SetupOptions = function(self)
        self.toggleOptions = { "stages", { 1111, "TANK" }, 8888, 9999, 1111, "berserk" }
        self.optionHeaders = { stages = "Opening", [8888] = "Stage Two" }
    end }
env.BigWigsLoader = { LoadZone = function(_, map) loadedZone = map end }
env.C_AddOns.LoadAddOn = function(name)
    if name == "BigWigs_Core" then
        env.BigWigs = { IterateBossModules = function() return next, { boss = bossModule } end }
    end
end
env.C_Spell.GetSpellName = function(sid) return sid == 8888 and "Stomp" or "Spell " .. sid end
env.C_Spell.GetSpellDescription = function(sid) return sid == 9999 and "Big slam." or "" end
ns.Reminders.TANK_HITS[1111] = "Physical"
ns.UI:RefreshPage(true)
Flush()
Text("+ Add Ability"):GetParent()._onClick()
Flush()
Check(loadedZone == 100 and Text("Opening") and Text("Stage Two") and Picker("Crushing Blow")
    and Picker("Spell 9999") and Picker("Stomp") and not Picker("Spell 2222") and not Text("berserk"),
    "with a boss module installed, Add Ability lists its options under their stages")
Check(Picker("Crushing Blow").label.text:find("[tank hit]", 1, true)
    and not Picker("Stomp").label.text:find("[tank hit]", 1, true),
    "Add Ability marks the listed tank hits")
Picker("Spell 9999").toggle._set(true)
Flush()
Text("Close"):GetParent()._onClick()
Flush()
Check(BossPage.Lane(9999).ability.tip:find("Big slam.") and BossPage.Lane(9999).ability.tip:find("Stage Two"),
    "a module ability missing from the journal takes the spell's own description")

local Custom = ns.Reminders.Custom
Check(Custom.Counted(">3,+<7", 5) and not Custom.Counted(">3,+<7", 7) and not Custom.Counted(">3,+<7", 3)
    and Custom.Counted("2,!1", 2) and not Custom.Counted("1", 2), "counters OR on commas and AND on a leading +")
local parsed = Custom.Delays("1:30.5, 2")
Check(parsed and parsed[1] == 90.5 and parsed[2] == 2 and not Custom.Delays("soon"),
    "delays take seconds, M:SS and comma lists")

presetsDB.customReminders = { ["9999"] = { old = { name = "Old Cast", trigger = { type = "caststart", spellID = 5 } } } }
ns.OpenOptionsWindow("Bosses > Custom Reminders")
Flush()
local instanceRow = Text("Instance"):GetParent()
Check(instanceRow._cfg.values[1] == "Test Dungeon" and instanceRow._cfg.values[3] == "Saved (not in the journal)"
    and Starting("No reminders for this boss yet"), "Custom Reminders lists the journal, then bosses only saved data has")
instanceRow._cfg.setValue(3)
Flush()
Check(Text("Old Cast") and Starting("|cffff6060Boss Cast Starts, which this version does not fire"),
    "a saved reminder with a trigger this version cannot fire still shows, marked as such")
Text("Instance"):GetParent()._cfg.setValue(1)
Flush()
Text("+ Add a Defensive Reminder"):GetParent()._onClick()
Flush()
local editor = Text("New Reminder"):GetParent()
local boxes = {}
for _, f in ipairs(frames) do
    if f.kind == "EditBox" and f.parent == editor and f:IsShown() then boxes[#boxes + 1] = f end
end
for _, f in ipairs(frames) do
    if f.text == "Crushing Blow" and f.parent.onPick and f:IsShown() then f.parent.onPick() end
end
Check(boxes[1]:GetText() == "Crushing Blow" and boxes[2]:GetText() == "1111",
    "picking an ability fills its key, and the name when it is blank")
boxes[3]:SetText(">1")
boxes[4]:SetText("2")
Text("Save"):GetParent()._onClick()
Flush()
local uid, written = next(presetsDB.customReminders["3001"])
Check(written and written.trigger.type == "bwmsg" and written.trigger.spellID == 1111 and written.trigger.counter == ">1"
    and written.trigger.delay == "2" and written.specID == 73 and written.dur == RS.Get("lingerSec"),
    "saving writes a message reminder for this spec, in the 1.x shape")
Check(Text("Crushing Blow") and Text("Message: Spell 1111"), "the boss lists the new reminder")

fired, delays = {}, {}
Alert.Fire = function(...) fired[#fired + 1] = { ... } end
RS.Set("bossSource", "bigwigs")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
BW("BigWigs_Message", {}, 9999, "Big slam")
Check(#fired == 1 and fired[1][1] == "bossmod:9999", "a message nobody wrote a reminder for still calls the ability")
BW("BigWigs_Message", {}, 1111, "Crushing Blow")
Check(#fired == 1 and #delays == 0, "a reminder's message silences the ability's callout, and waits for its counter")
DBMEvent("DBM_Announce", nil, nil, nil, 1111)
BW("BigWigs_Message", {}, 1111, "Crushing Blow")
Check(#fired == 1 and #delays == 1 and delays[1].delay == 2, "the counted message waits the reminder's delay")
Run(1)
Check(fired[2] and fired[2][1] == "custom:" .. uid and fired[2][2] == written.preset and fired[2][5] == written.dur,
    "then fires the reminder's preset for its linger")
BW("BigWigs_Message", {}, 1111, "Crushing Blow")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Check(delays[2].timer.cancelled, "the end of the pull drops a delayed reminder")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
DBMEvent("DBM_Announce", nil, nil, nil, 1111)
DBMEvent("DBM_Announce", nil, nil, nil, 1111)
Check(#delays == 3, "a new pull counts again, and DBM's messages fire it too")
ns.Reminders.DBM_TO_BIGWIGS[6666] = 1111
DBMEvent("DBM_Announce", nil, nil, nil, 6666)
Check(#delays == 4, "DBM's message under its own ID matches a reminder written for BigWigs' ID")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Text("Crushing Blow"):GetParent().test._onClick()
Check(#fired == 3 and fired[3][1] == "custom:" .. uid, "Test fires the reminder")
local saved = presetsDB.customReminders["3001"]
saved.bar = { name = "Bar Reminder", preset = written.preset, dur = 3,
    trigger = { type = "bwtimer", spellID = 2222, timeleft = 5, counter = "2" } }
saved.pull = { name = "Pull Reminder", preset = written.preset, dur = 3, trigger = { type = "pull", delay = "10" } }
ns.UI:RefreshPage(true)
Flush()
Check(Text("Timer: Spell 2222, 5s before it ends") and Text("Pull"), "saved 1.x bar and pull reminders say what fires them")
local function EditorBoxes(title)
    local panel, list = Text(title):GetParent(), {}
    for _, f in ipairs(frames) do
        if f.kind == "EditBox" and f.parent == panel and f:IsShown() then list[#list + 1] = f end
    end
    return list
end
saved.bar.specID = 71
ns.UI:RefreshPage(true)
Flush()
Text("Bar Reminder"):GetParent().edit._onClick()
Flush()
local barBoxes = EditorBoxes("Edit Reminder")
Check(barBoxes[2]:GetText() == "2222" and barBoxes[5]:GetText() == "5", "editing a bar reminder shows its bar and timing")
Text("Save"):GetParent()._onClick()
Check(saved.bar.trigger.type == "bwtimer" and saved.bar.trigger.timeleft == 5 and saved.bar.specID == 71,
    "and saving it keeps its trigger and its spec")
saved.bar.specID = nil
Text("+ Add a Defensive Reminder"):GetParent()._onClick()
Flush()
Text("Trigger"):GetParent()._cfg.setValue("pull")
Flush()
local pullBoxes = EditorBoxes("New Reminder")
pullBoxes[1]:SetText("New Pull")
pullBoxes[2]:SetText("3, 6")
Text("Save"):GetParent()._onClick()
local newPull
for key, r in pairs(saved) do if r.name == "New Pull" then newPull = key end end
Check(newPull and saved[newPull].trigger.type == "pull" and saved[newPull].trigger.delay == "3, 6"
    and not saved[newPull].trigger.spellID, "a new reminder can fire off the pull")
saved[newPull] = nil
Text("+ Add a Defensive Reminder"):GetParent()._onClick()
Flush()
local keyBoxes = EditorBoxes("New Reminder")
keyBoxes[1]:SetText("Named Key")
keyBoxes[2]:SetText(" custom_on_slam ")
Text("Save"):GetParent()._onClick()
local named
for key, r in pairs(saved) do if r.name == "Named Key" then named = key end end
Check(named and saved[named].trigger.spellID == "custom_on_slam", "a message reminder takes a named boss mod key")
saved[named] = nil
ns.UI:RefreshPage(true)
Flush()
fired, delays = {}, {}
local function Waiting(delay)
    local n, last = 0, nil
    for i, d in ipairs(delays) do
        if d.delay == delay and not d.timer.cancelled then n, last = n + 1, i end
    end
    return n, last
end
RS.Set("bossSource", "dbm")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
local _, pullAt = Waiting(10)
Check(pullAt, "a pull reminder waits its delay from the pull")
Run(pullAt)
Check(fired[1] and fired[1][1] == "custom:pull", "then fires")
BW("BigWigs_Timer", {}, 2222, 30, nil, "Slam (1)")
Check(Waiting(25) == 0, "a bar reminder waits for its counter, read from the bar's text")
BW("BigWigs_Timer", {}, 2222, 30, nil, "Slam (2)")
Check(Waiting(25) == 1, "then is timed to its seconds before the bar ends, whichever boss mod is the source")
BW("BigWigs_StopBar", {}, "Slam (2)")
Check(Waiting(25) == 0, "a stopped bar drops its reminder")
BW("BigWigs_Timer", {}, 2222, 30, nil, "Slam (2)")
clock = clock + 10
BW("BigWigs_PauseBar", {}, "Slam (2)")
Check(Waiting(25) == 0 and Waiting(15) == 0, "a paused bar holds its reminder")
BW("BigWigs_ResumeBar", {}, "Slam (2)")
Check(Waiting(15) == 1, "and a resumed one picks it up where it paused")
BW("BigWigs_StopBar", {}, "Slam (2)")
clock = clock - 10
BW("BigWigs_Timer", {}, 2222, 4, nil, "Slam (2)")
DBMEvent("DBM_TimerBegin", "Timer2222", "Slam", 30, nil, nil, 2222)
Check(Waiting(25) == 0 and Waiting(1) == 0, "a bar shorter than the warning is skipped, and the other boss mod's bars too")
BW("BigWigs_Timer", {}, 2222, 30, nil, "Slam (2)")
local _, barAt = Waiting(25)
Run(barAt)
Check(fired[2] and fired[2][1] == "custom:bar" and fired[2][5] == 3, "the bar reminder fires its preset")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
delays = {}
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
DBMEvent("DBM_TimerBegin", "Timer2222", "Slam", 30, nil, nil, 2222)
Check(Waiting(25) == 0, "DBM's bars count without a number in their text")
DBMEvent("DBM_TimerBegin", "Timer2222b", "Slam", 30, nil, nil, 2222)
Check(Waiting(25) == 1, "and fire on the counted one")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Check(Waiting(25) == 0, "the end of the pull drops a waiting bar reminder")
saved.bar, saved.pull = nil, nil
RS.Set("bossSource", "bigwigs")
Alert.Fire = realFire

env.UnitGroupRolesAssigned = function() return "TANK" end
env.UnitClassBase = function() return "WARRIOR" end
env.UnitInRaid = function() return nil end
env.GetRaidRosterInfo = function() end
env.GetNumClasses = function() return 2 end
env.GetClassInfo = function(i) return ({ "Warrior", "Priest" })[i], ({ "WARRIOR", "PRIEST" })[i] end
env.C_ClassColor = { GetClassColor = function()
    return { r = 1, g = 1, b = 1, WrapTextInColorCode = function(_, s) return "|cffffffff" .. s .. "|r" end }
end }
local Raid, RaidDisplay = ns.Reminders.Raid, ns.Reminders.RaidDisplay
Check(Raid.TargetsMe({ roles = { TANK = true }, classes = { WARRIOR = true, PRIEST = true } })
    and not Raid.TargetsMe({ roles = { HEALER = true }, classes = { WARRIOR = true } })
    and not Raid.TargetsMe({ subgroups = { [2] = true } }) and Raid.TargetsMe({ names = { Preview = true } })
    and Raid.TargetsMe({ all = true, roles = { HEALER = true } }),
    "raid reminders need every category picked, and any one entry within it")

Check(Text("Dungeon Reminders") and Text("Defensive Reminders") and Text("+ Add a Dungeon Reminder"),
    "Custom Reminders lists the boss's raid reminders above its defensive ones")
Text("+ Add a Dungeon Reminder"):GetParent()._onClick()
Flush()
local raidPanel = Text("New Dungeon Reminder"):GetParent()
local function BoxUnder(label)
    local title = Text(label)
    local y = title.points.TOPLEFT[4] - 16
    for _, f in ipairs(frames) do
        if f.kind == "EditBox" and f.parent == raidPanel and f:IsShown() and f.points.TOPLEFT[4] == y then return f end
    end
end
for _, f in ipairs(frames) do
    if f.text == "Crushing Blow" and f.parent.onPick and f:IsShown() and f.parent.parent ~= editor then
        f.parent.onPick()
    end
end
Flush()
Check(BoxUnder("Name"):GetText() == "Crushing Blow" and BoxUnder("Spell ID"):GetText() == "1111",
    "a raid reminder picks its ability from the same list")
Text("Warning Time"):GetParent()._cfg.setValue(5)
Text("Who Sees It"):GetParent()._onClick()
Flush()
Check(not Text("Tank"), "a new raid reminder starts shown to everyone")
Text("Everyone"):GetParent()._cfg.setValue(false)
Flush()
Text("Tank"):GetParent().toggle._set(true)
BoxUnder("Player Names (comma separated, exact)"):SetText("Preview, Someone")
Text("Display"):GetParent()._onClick()
Flush()
Text("Save"):GetParent()._onClick()
Text("Display As"):GetParent()._cfg.setValue("raidframeGlow")
Flush()
Text("Save"):GetParent()._onClick()
Check(not next((presetsDB.raidReminders or {})["3001"] or {}) and Text("New Dungeon Reminder"),
    "a message with no words or sound is not saved, nor a glow on nobody")
Text("Display As"):GetParent()._cfg.setValue("text")
Flush()
BoxUnder("Text"):SetText("Taunt %name")
Text("Save"):GetParent()._onClick()
Flush()
local raidUid, raidEntry = next(presetsDB.raidReminders["3001"])
Check(raidEntry and raidEntry.name == "Crushing Blow" and raidEntry.trigger.type == "bwtimer"
    and raidEntry.trigger.spellID == 1111 and raidEntry.trigger.leadTime == 5 and raidEntry.target.roles.TANK
    and raidEntry.target.names.Preview and raidEntry.target.names.Someone and raidEntry.display.type == "text"
    and raidEntry.display.text == "Taunt %name", "saving writes a raid reminder in the 1.x shape")
Check(Starting("Bar: Spell 1111, 5s early"), "the boss lists the new raid reminder")

local set = Raid.Set(3001)
set.msg = { name = "Msg", trigger = { type = "bwmsg", spellID = 9999 }, target = { all = true },
    display = { type = "chat" } }
set.other = { name = "Other", trigger = { type = "bwmsg", spellID = 9999 }, target = { roles = { HEALER = true } },
    display = { type = "chat" } }
set.pull = { name = "Pull", trigger = { type = "pull", delay = 10, leadTime = 2 }, target = { all = true },
    display = { type = "timer" } }
set.phase = { name = "Phase", trigger = { type = "stage", stage = 2, delay = 4 }, target = { all = true },
    display = { type = "text" } }
local shown, realShow = {}, RaidDisplay.Show
RaidDisplay.Show = function(entry) shown[#shown + 1] = entry end
Alert.Fire = function() end
fired, delays = {}, {}
local function Pending(delay)
    for i, d in ipairs(delays) do if d.delay == delay then return i end end
end
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
local pullTimer = Pending(8)
Check(pullTimer, "a pull reminder waits its delay less its early time")
BW("BigWigs_Timer", {}, 1111, 30, nil, "Crushing Blow")
local barTimer = Pending(25)
Check(barTimer, "a bar reminder fires its warning time before the bar ends")
BW("BigWigs_StopBar", {}, "Crushing Blow")
Check(delays[barTimer].timer.cancelled, "a stopped bar drops its reminder")
BW("BigWigs_Timer", {}, 1111, 30, nil, "Crushing Blow")
clock = clock + 5
BW("BigWigs_PauseBar", {}, "Crushing Blow")
Check(delays[#delays].timer.cancelled and not Pending(20), "a paused bar holds its raid reminder")
BW("BigWigs_ResumeBar", {}, "Crushing Blow")
Check(Pending(20), "and a resumed one picks it up where it paused")
BW("BigWigs_StopBar", {}, "Crushing Blow")
clock = clock - 5
BW("BigWigs_Timer", {}, 1111, 30, nil, "Crushing Blow")
Run(#delays)
Check(shown[1] == raidEntry, "then shows it to the players it targets")
BW("BigWigs_Message", {}, 9999, "Big slam")
Check(#shown == 2 and shown[2] == set.msg, "a message reminder shows at once, and only to its targets")
BW("BigWigs_SetStage", {}, 2)
local phaseTimer = Pending(4)
local before = #delays
BW("BigWigs_SetStage", {}, 2)
DBMEvent("DBM_SetStage", nil, nil, 2)
Check(phaseTimer and #delays == before, "a phase reminder arms once per phase change")
Run(phaseTimer)
Run(pullTimer)
Check(shown[3] == set.phase and shown[4] == set.pull, "phase and pull reminders show when their time comes")
BW("BigWigs_Timer", {}, 1111, 30, nil, "Crushing Blow")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Check(delays[#delays].timer.cancelled, "the end of the pull drops pending raid reminders")
RaidDisplay.Show = realShow
Alert.Fire = realFire
RaidDisplay.Show(raidEntry, true)
RaidDisplay.Show({ display = { type = "bar", text = "Soak {spell:8888}", dur = 5 } }, true)
Check(Text("Taunt |cffffffffPreview|r") and Text("Soak |T8888:16|tStomp"),
    "the displays fill in the player's name and a spell's icon and name")
Starting("Bar: Spell 1111"):GetParent().remove._onClick()
Text("Delete"):GetParent()._onClick()
Check(set[raidUid] == nil, "deleting a raid reminder removes it")

local eventSounds = {}
env.Enum.EncounterEventIconmask = { TankRole = 4, MagicEffect = 8, DiseaseEffect = 16, CurseEffect = 32,
    PoisonEffect = 64, HealerRole = 256 }
env.Enum.EncounterEventSoundTrigger = { OnTimelineEventHighlight = 1 }
env.bit.band = function(a, b) return a % (2 * b) >= b and b or 0 end
local catalogue = { [1] = { spellID = 500, icons = 4 }, [2] = { spellID = 265910, icons = 0 },
    [3] = { spellID = 600, icons = 1 } }
env.C_EncounterEvents = { GetEventList = function() return { 1, 2, 3 } end,
    GetEventInfo = function(id) return catalogue[id] end,
    SetEventSound = function(id, _, sound) eventSounds[id] = sound and sound.file end }
RS.Set("enabled", true)
RS.Set("bossSource", "timeline")
RS.Set("soundKey", "voice:move-out")
RS.Set("tankHitSound", true)
Check(eventSounds[1] and eventSounds[1]:find("move%-out") and eventSounds[2] and not eventSounds[3],
    "tank hit sounds go on events the game flags as tank hits and on the listed ones")
RS.Set("bossSource", "bigwigs")
Check(not next(eventSounds), "and come off while a boss mod is the source")
RS.Set("bossSource", "timeline")
local healerRow
for _, row in ipairs(ns.Shared.Settings.pages["Smart Reminders/Setup"].cards.reminders.rows) do
    if row.label == "Healer Reminders" then healerRow = row end
end
healerRow.set(false)
presetsDB.abilityBindings["73"]["3001"] = { [500] = { enabled = true, healerReminder = true } }
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
Check(not eventSounds[1] and eventSounds[2], "a healer reminder's ability stays silent while healer reminders are off")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
Check(eventSounds[1], "and sounds again away from that boss")
Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
healerRow.set(true)
Check(eventSounds[1], "switching healer reminders on mid-fight brings its sound straight back")
Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
RS.Set("tankHitSound", false)
Check(not next(eventSounds), "switching tank hit sounds off takes every one off")

local I = ns.Reminders.Integrations
local auraSounds, auraCount = {}, 0
env.C_UnitAuras.AddAuraSound = function(trigger, info)
    auraCount = auraCount + 1
    auraSounds[auraCount] = { trigger = trigger, info = info }
    return auraCount
end
env.C_UnitAuras.RemoveAuraSound = function(id) auraSounds[id] = nil end
env.Enum.UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 }
env.Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1 }
env.Enum.AddOnRestrictionState = { Inactive = 0, Active = 1 }
local restricted = 0
env.C_RestrictedActions = { GetAddOnRestrictionState = function() return restricted end }
env.C_SpellBook.IsSpellKnown = function() return true end
local racialCD = { isActive = true, isEnabled = true }
local realCooldown, realUsable = env.C_Spell.GetSpellCooldown, env.C_Spell.IsSpellUsable
env.C_Spell.GetSpellCooldown = function() return racialCD end
env.C_Spell.IsSpellUsable = function() return true end
local activeTimers = {}
local scheduler = { GetActiveTimers = function() return activeTimers end, RegisterTrashLocalTimer = function() end,
    _RemoveActiveTimerByID = function(_, id) activeTimers[id] = nil end }
env.ExBoss = { Timeline = { Scheduler = scheduler }, TrashCD = { Data = { GetTrashCDDataRoot = function()
    return { [249] = { mapName = "Kings", mobs = { [10] = { spells = { [7001] = {}, [7002] = {} } } } } }
end } } }
env.EXBossData = { GetEncounterDataRoot = function() return { [1762] = { mapName = "Kings" } } end }
env.EXBOSS_TRASH_CD_LOCALE = { [10] = { enUS = "Guard" } }
instance[2], instance[8] = "party", 1762
RS.Set("enabled", true)

ns.OpenOptionsWindow("Trash & Debuffs > Trash")
Flush()
BossPage.Dungeon("Iron Docks")
Check(Text("Iron Docks") and Text("Ogron Laborer") and Starting("0 of 12 abilities called"),
    "Trash lists the dungeons we time ourselves")
BossPage.Dungeon("Test Dungeon")
Check(Text("Guard") and Text("Test Dungeon") and BossPage.Lane(7001) and BossPage.Lane(7002),
    "Trash lists ExBoss's trash abilities for the dungeon, with the mob that casts each")
BossPage.Lane(7001).toggle._set(true)
Flush()
local trashUid, trashRule
for key, rule in pairs(I.Rules(false)) do
    if rule.trigger.spellID == 7001 then trashUid, trashRule = key, rule end
end
Check(trashRule and trashRule.trigger.type == "exboss" and trashRule.trigger.mapID == 1762
    and trashRule.trigger.timeleft == 5 and trashRule.enabled and BossPage.Lane(7001).warn.text == "5 s"
    and Text("1 of 2 abilities called"), "switching an ability on saves an alert with the defaults")

fired, delays = {}, {}
Alert.Fire = function(...) fired[#fired + 1] = { ... }; return true end
activeTimers[3] = { id = 3, source = "trash", spellID = 7001, castTime = clock + 20 }
scheduler:RegisterTrashLocalTimer({ localTimerIDsBySpellID = { [7001] = 3 } }, {}, { spellID = 7001 })
Check(#delays == 1 and delays[1].delay == 15, "a trash timer schedules the alert its warning time before it is ready")
scheduler:RegisterTrashLocalTimer({ localTimerIDsBySpellID = { [7001] = 3 } }, {}, { spellID = 7001 })
Check(#delays == 1, "the same timer seen again schedules nothing new")
Run(1)
Check(fired[1] and fired[1][1] == "trash:7001" and fired[1][2] == nil and fired[1][5] == 3 and not fired[1][6],
    "then calls the spec's active preset for its linger")
activeTimers[3].castTime = clock + 40
activeTimers[3].trashRuntime = { nextSpellAnchorAt = { [7001] = 40 } }
scheduler:RegisterTrashLocalTimer({ localTimerIDsBySpellID = { [7001] = 3 } }, {}, { spellID = 7001 })
scheduler:_RemoveActiveTimerByID(3)
Check(#delays == 2 and delays[2].timer.cancelled, "a new cast cycle schedules again, and a removed timer drops it")
instance[8] = 999
I.Refresh()
activeTimers[4] = { id = 4, source = "trash", spellID = 7001, castTime = clock + 20 }
scheduler:RegisterTrashLocalTimer({ localTimerIDsBySpellID = { [7001] = 4 } }, {}, { spellID = 7001 })
Check(#delays == 2, "another dungeon's alert stays quiet")
instance[8] = 1762
Alert.Fire = realFire

local function Field(label)
    local title = Text(label)
    local top = title.points.TOPLEFT[4] - 16
    for _, f in ipairs(frames) do
        if f.kind == "EditBox" and f.parent == title.parent and f:IsShown() and f.points.TOPLEFT[4] == top then
            return f
        end
    end
end
ns.OpenOptionsWindow("Trash & Debuffs > Debuffs")
Flush()
BossPage.Press("Add an Alert")
Field("Aura Spell ID"):SetText("8001")
Field("Name"):SetText("Rot")
for _, f in ipairs(frames) do
    if f._cfg and f._cfg.text == "Dungeon" and f._cfg.values.other and f:IsShown() then
        f._cfg.setValue(1762)
        break
    end
end
Flush()
for _, f in ipairs(frames) do
    if f._cfg and f._cfg.text == "Sound" and f:IsShown() and f.parent.parent == Field("Name").parent then
        f._cfg.setValue("voice:stoneform-ready")
    end
end
Text("Save"):GetParent()._onClick()
Flush()
local auraUid, auraRule
for key, rule in pairs(I.Rules(false)) do
    if rule.trigger.spellID == 8001 then auraUid, auraRule = key, rule end
end
local stoneform = ns.UI.SoundPathFor("voice:stoneform-ready")
local _, registeredSound = next(auraSounds)
Check(auraRule and auraRule.trigger.type == "auraSound" and auraRule.trigger.mapID == 1762
    and auraRule.trigger.auraEvent == "Added" and auraRule.trigger.target == "player" and Text("Saved for Other Instances")
    and BossPage.Lane(8001).mob.text == "Test Dungeon" and BossPage.Lane(8001).fill:IsShown()
    and Text("Plays when it lands on you"), "saving a debuff alert shows it, under the dungeon it is for")
Check(registeredSound and registeredSound.trigger == 0 and registeredSound.info.unitToken == "player"
    and registeredSound.info.spellID == 8001 and registeredSound.info.soundFileName == stoneform,
    "and registers its sound with the game")
Check(muted[stoneform], "a racial's voice stays muted while the racial is on cooldown")
racialCD = { isActive = false, isEnabled = true }
Fire("SPELL_UPDATE_COOLDOWN")
Check(not muted[stoneform], "and plays once it is ready")
auraRule.trigger.target = "party"
Check(not I.Valid(auraRule), "a racial's voice cannot answer for a party member's debuff")
auraRule.trigger.target = "player"
restricted = 1
I.Rules(false)[auraUid] = nil
I.Refresh()
Check(next(auraSounds), "sound changes wait out combat and encounter restrictions")
restricted = 0
Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
Check(not next(auraSounds) and not muted[stoneform], "then the removed sound goes, and the racial's file is unmuted")

I.Rules(true, 71).i1 = { name = "Copy", enabled = true,
    trigger = { type = "auraSound", spellID = 8002, mapID = 0, auraEvent = "Removed", target = "party" },
    display = { type = "icon", text = "", sound = "voice:move-out", dur = 3 } }
local copied = I.CopyFromSpec("71", "auraSound")
local again = I.CopyFromSpec("71", "auraSound")
Check(copied == 1 and again == 0, "Copy From Spec brings another spec's alerts once")
Check(#I.SpecsWithRules("exboss") == 0 and #I.SpecsWithRules("auraSound") == 1,
    "and lists only specs holding that kind")
ns.DB().presets["73"].spare = { name = "Spare", list = {} }
trashRule.preset = "spare"
ns.OpenOptionsWindow("Cooldown Presets")
Flush()
Folded("Spare").scripts.OnClick(Folded("Spare"))
Flush()
DeletePresetInUse()
Check(ns.DB().presets["73"].spare, "a preset a trash alert uses cannot be deleted")
ns.DB().presets["73"].spare, ns.DB().activePreset["73"] = nil, "p1"
I.Rules(false)[trashUid] = nil

-- Trash we time ourselves: the plate's traits and casts name the mob, then its next casts are predicted.
local plateAimed, plateDead = false, false
env.UnitLevel = function() return 91 end
env.UnitClassification = function() return "elite" end
env.UnitPowerType = function() return 1 end
env.UnitIsDead = function() return plateDead end
env.UnitShouldDisplaySpellTargetName = function() return plateAimed end
local function Listening() return next(events.NAME_PLATE_UNIT_REMOVED or {}) ~= nil end
local function PlateCast(unit, length, aimed, stopped)
    plateAimed = aimed
    Fire("UNIT_SPELLCAST_START", unit)
    clock = clock + length
    if stopped then Fire("UNIT_SPELLCAST_INTERRUPTED", unit) end
    Fire("UNIT_SPELLCAST_STOP", unit)
end
local function Near(i, want) return delays[i] and math.abs(delays[i].delay - want) < 0.001 end
instance[8] = 3062
I.Refresh()
Check(not Listening(), "without an alert for the dungeon no nameplate is watched")
local slamUid = I.Save(nil, { name = "Slam", enabled = true, display = { type = "icon", text = "", dur = 3 },
    trigger = { type = "exboss", spellID = 1335086, mapID = 3062, timeleft = 5 } })
Check(Listening() and I.trashStatus:find("connected"), "an alert in a dungeon we time starts the watch")
fired, delays = {}, {}
Alert.Fire = function(...) fired[#fired + 1] = { ... }; return true end
PlateCast("nameplate1", 4, true)
Check(#delays == 0, "a cast two kinds of mob share predicts nothing yet")
clock = clock + 2
PlateCast("nameplate1", 3, false)
Check(#delays == 1 and Near(1, 0),
    "the next cast tells them apart, and the earlier cast sets the timer")
Run(1)
Check(fired[1] and fired[1][1] == "trash:1335086", "the alert fires for the predicted cast")
PlateCast("nameplate2", 3, false)
PlateCast("nameplate2", 4, true, true)
Check(#delays == 1, "an interrupted cast tells nothing")
PlateCast("nameplate2", 4, true)
Check(#delays == 2 and Near(2, 12.1 - 4 - 5), "a finished one times the next from its start")
plateDead = true
Run(2)
Check(#fired == 1, "a dead mob's alert stays quiet")
plateDead = false
PlateCast("nameplate2", 4, true)
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
Check(delays[3].timer.cancelled, "losing the nameplate drops its alert")
delays = {}
PlateCast("nameplate3", 1, false)
PlateCast("nameplate3", 4, true)
PlateCast("nameplate3", 3, false)
Check(#delays == 0, "a mob whose first cast is unknown is never named")
I.Rules(false)[slamUid] = nil

instance[8] = 3062
I.Refresh()
Check(not Listening(), "nameplate icons are off by default and watch nothing")
local plate, iconRow = New("Frame")
env.C_NamePlate = { GetNamePlateForUnit = function() return plate end }
RS.Set("trashIcons", true)
Check(Listening(), "turning nameplate icons on starts the watch without any alert")
delays = {}
PlateCast("nameplate7", 3, false)
PlateCast("nameplate7", 4, true)
for _, f in ipairs(frames) do if f.parent == plate then iconRow = f end end
Check(iconRow and #iconRow.spells == 2 and #delays == 0
    and math.abs(iconRow.due[1335086] - (clock - 4 + 12.1)) < 0.001, "a named mob gets an icon for each timed cast")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate7")
Check(iconRow.parent ~= plate and not iconRow.visible, "losing the nameplate takes its icons away")
RS.Set("trashIcons", false)
Check(not Listening(), "turning them off stops the watch")

local function TrashRule(instanceID, spellID)
    instance[8] = instanceID
    local uid = I.Save(nil, { name = "T" .. spellID, enabled = true, display = { type = "icon", text = "", dur = 3 },
        trigger = { type = "exboss", spellID = spellID, mapID = instanceID, timeleft = 5 } })
    delays = {}
    return uid
end
local stompUid = TrashRule(2451, 1328785)
plateAimed = false
Fire("UNIT_SPELLCAST_START", "nameplate4")
clock = clock + 3
Fire("UNIT_SPELLCAST_CHANNEL_START", "nameplate4")
Check(#delays == 1 and Near(1, 31.6 - 3 - 5), "a cast that turns into a channel is told from one that does not")
I.Rules(false)[stompUid] = nil
local smashUid = TrashRule(725, 1326910)
PlateCast("nameplate5", 4, false)
Check(#delays == 0, "two mobs open with the same cast")
clock = clock + 15.4
PlateCast("nameplate5", 4, false)
Check(#delays == 1 and Near(1, 19.4 - 4 - 5), "casting it again too soon for one of them names the other")
I.Rules(false)[smashUid] = nil
do
    local curseUid = TrashRule(1841, 1328049)
    env.UnitPowerType = function() return 0 end
    PlateCast("nameplate8", 3, false)
    clock = clock + 3
    Check(#delays == 0, "a boss's adds can share a trash mob's cast")
    PlateCast("nameplate8", 3, false)
    Check(#delays == 1 and Near(1, 27.9 - 9 - 5), "a mob with two casts that look the same is told apart by the second")
    delays = {}
    PlateCast("nameplate9", 3, false)
    clock = clock + 14.5
    PlateCast("nameplate9", 3, false)
    Check(#delays == 0, "and a mob that takes longer to cast again is not taken for it")
    env.UnitPowerType = function() return 1 end
    I.Rules(false)[curseUid] = nil
end
do
    local avatarUid = TrashRule(725, 1325645)
    env.UnitPowerType = function() return 0 end
    PlateCast("nameplate10", 2, false)
    Check(#delays == 1 and Near(1, 21.8 - 2 - 5), "a mob is not mixed up with one that never opens with that cast")
    I.Rules(false)[avatarUid] = nil
    local meteorUid = TrashRule(725, 1326038)
    PlateCast("nameplate11", 2.5, true)
    PlateCast("nameplate11", 1.5, false)
    PlateCast("nameplate11", 4, false)
    Check(#delays == 0, "two versions of one mob share their casts")
    clock = clock + 3
    PlateCast("nameplate11", 2, false)
    Check(#delays == 1 and Near(1, 18.2 - 2 - 5), "until one makes a cast only it has")
    I.Rules(false)[meteorUid] = nil
    local hastenUid = TrashRule(2451, 377500)
    env.UnitLevel, env.UnitPowerType = function() return 90 end, function() return 1 end
    PlateCast("nameplate12", 3, false)
    clock = clock + 14
    PlateCast("nameplate12", 2.31, false)
    Check(#delays == 2 and Near(1, 17 - 3 - 5) and Near(2, 17 - 2.31 - 5), "a cast that gets faster is still the same one")
    env.UnitLevel = function() return 91 end
    I.Rules(false)[hastenUid] = nil
end
local slam2Uid = TrashRule(2811, 1283901)
env.UnitPowerType = function() return 0 end
PlateCast("nameplate6", 3, true)
Check(#delays == 1 and Near(1, 0), "the first of two look-alike casts times the second")
clock = clock + 3
PlateCast("nameplate6", 3, true)
Check(#delays == 2 and Near(2, 20.7 - 3 - 5), "and the next one counts as the second")
slamUid = slam2Uid
I.Rules(false)[slamUid] = nil
I.Refresh()
Check(not Listening(), "removing the last alert stops the watch")
Alert.Fire = realFire
instance[8] = 1762
env.C_Spell.GetSpellCooldown, env.C_Spell.IsSpellUsable = realCooldown, realUsable

-- Enemy cast bars: one per casting nameplate, dropped by the stop that matches the cast shown.
do
    local Reminders = ns.Reminders
    local function TestCastBars()
        local castFrame, kickFrame
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnEvent
            local _, stack = debug.getupvalue(fn or print, 1)
            if type(stack) == "table" and stack.prefix == "castBar" then castFrame = f end
            if type(stack) == "table" and stack.prefix == "kickBar" then kickFrame = f end
        end
        local units = {}
        local function CastID(unit) return units[unit] and units[unit].id end
        local function Info(unit, channel)
            local c = units[unit]
            if c and (c.channel or false) == channel then return c end
        end
        local duration = { GetRemainingDuration = function() return 1 end, SetTimeFromStart = function() end }
        env.UnitCastingInfo = function(unit)
            local c = Info(unit, false)
            if c then return c.name, c.name, 1, 0, 0, false, "guid", c.locked, 1, c.id end
        end
        env.UnitChannelInfo = function(unit)
            local c = Info(unit, true)
            if c then return c.name, c.name, 1, 0, 0, false, c.locked, 1, false, 0, c.id end
        end
        env.UnitCastingDuration = function() return duration end
        env.UnitChannelDuration = env.UnitCastingDuration
        env.C_DurationUtil = { CreateDuration = function() return duration end }
        env.UnitCanAttack = function(_, unit) return unit ~= "nameplate9" end
        env.UnitAffectingCombat = function(unit) return unit ~= "nameplate8" end
        env.UnitIsBossMob = function(unit) return unit == "nameplate7" end
        env.UnitIsLieutenant = function(unit) return unit == "nameplate6" end
        env.UnitShouldDisplaySpellTargetName = function() return true end
        env.UnitSpellTargetName = function() return "Tankadin" end
        env.UnitSpellTargetClass = function() return "PALADIN" end
        env.C_ClassColor = { GetClassColor = function() return { GetRGB = function() return 1, 1, 1 end } end }
        env.PlayerIsSpellTarget = function(unit) return unit == "nameplate1" end
        env.GetRaidTargetIndex = function() return nil end
        env.SetRaidTargetIconTexture = function() end
        function methods:SetAlphaFromBoolean(v, on, off) self.alpha = v and on or off end
        function methods:SetVertexColorFromBoolean(v, on, off) self.vertex = v and on or off end
        local function CastEvent(event, unit) Fire("UNIT_SPELLCAST_" .. event, unit, "guid", 1, CastID(unit)) end
        local function StartCast(unit, name, id, channel, locked)
            units[unit] = { name = name, id = id, channel = channel, locked = locked }
            CastEvent(channel and "CHANNEL_START" or "START", unit)
        end
        local function StopCast(unit, id) Fire("UNIT_SPELLCAST_STOP", unit, "guid", 1, id) end
        local function Bar(name)
            local text = Text(name)
            return text and text:GetParent():GetParent()
        end
        local function Offset(name) return Bar(name).points.TOPLEFT[4] end
        local built = #frames
        instance[2] = "party"
        ns.Apply()
        Check(castFrame and not events.UNIT_SPELLCAST_CHANNEL_UPDATE and #frames == built,
            "cast bars are off by default: no events, no frames")
        RS.Set("castBars", true)
        Check(castFrame:IsEventRegistered("UNIT_SPELLCAST_START"), "turning them on in a dungeon listens for casts")
        StartCast("nameplate1", "Bolt", 1)
        StartCast("nameplate2", "Heal", 2, false, true)
        Check(Bar("Bolt") and Bar("Heal") and Text("Tankadin"), "each casting enemy gets a bar with its target")
        Check(Offset("Bolt") == 0 and Offset("Heal") == 25, "bars stack upwards from the oldest cast")
        local room = Bar("Bolt").target:GetWidth()
        RS.Set("barIconSide", "NONE")
        Check(room > 0 and Bar("Bolt").target:GetWidth() > room, "without icons the target's name gets more room")
        RS.Set("barIconSide", nil)
        Check(Bar("Bolt").aimed.alpha == 1 and Bar("Heal").aimed.alpha == 0, "only a cast aimed at you is outlined")
        StartCast("nameplate1", "Storm", 3, true)
        StopCast("nameplate1", 1)
        Check(Bar("Storm") and not Bar("Bolt"), "a cast that turns into a channel keeps its bar past the old stop")
        Fire("UNIT_SPELLCAST_CHANNEL_STOP", "nameplate1", "guid", 1, "nobody", 3)
        Check(not Bar("Storm") and Offset("Heal") == 0, "the channel's own stop drops it and closes the gap")
        StartCast("nameplate8", "Idle", 4)
        StartCast("nameplate9", "Friend", 5)
        StartCast("party1", "Ally", 6)
        Check(not Bar("Idle") and not Bar("Friend") and not Bar("Ally"), "only enemies in combat get a bar")
        RS.Set("castBarBosses", false)
        RS.Set("castBarLieutenants", false)
        StartCast("nameplate7", "Boss", 7)
        StartCast("nameplate6", "Mini", 8)
        Check(not Bar("Boss") and not Bar("Mini"), "boss and miniboss casts can be left out")
        RS.Set("castBarMax", 1)
        StartCast("nameplate3", "Late", 9)
        Check(Bar("Heal") and not Bar("Late"), "casts past the limit wait")
        Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
        Check(not Bar("Heal") and Bar("Late"), "losing a nameplate drops its bar and lets the next cast in")
        StopCast("nameplate3", 9)
        units.nameplate4 = { name = "Midway", id = 10, channel = true }
        Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
        Check(Bar("Midway"), "a nameplate that appears mid-channel gets its bar")
        env.C_Spell.GetSpellName = function(id) return "Sample " .. id end
        RS.Set("castBarMax", 5)
        ns.ShowUnlockMode()
        Check(Bar("Sample 116") and not Bar("Midway") and not castFrame:IsEventRegistered("UNIT_SPELLCAST_START"),
            "the HUD Editor shows sample bars in place of live ones")
        ns.HideUnlockMode()
        Check(not Bar("Sample 116") and castFrame:IsEventRegistered("UNIT_SPELLCAST_START"), "closing it goes back to live casts")
        local kickOut, knows = false, 6552
        env.UnitClassBase = function() return "WARRIOR", 1 end
        env.C_SpellBook.IsSpellKnown = function(id) return id == knows end
        env.C_Spell.GetSpellCooldown = function() return { isActive = kickOut, isOnGCD = false } end
        env.C_Spell.GetSpellCooldownDuration = function() return duration end
        units = {}
        Fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
        StartCast("nameplate1", "Zap", 11)
        local function Fill() return Bar("Zap").fill.bar.vertex end
        Bar("Zap").fill.bar = New("Texture")
        RS.Set("castBarKickColor", { r = 0, g = 0, b = 1 })
        Check(Fill().b < 1, "a cast you can interrupt has its own color while your interrupt is ready")
        kickOut = true
        local anchor = Bar("Zap").parent
        anchor.scripts.OnUpdate(anchor, 1)
        Check(Fill().b == 1, "and another while it is on cooldown")
        StopCast("nameplate1", 11)

        kickOut = false
        Check(not kickFrame:IsEventRegistered("UNIT_SPELLCAST_INTERRUPTED"), "party interrupts are off by default")
        env.UnitNameFromGUID = function(guid) return guid ~= "" and "Kicker " .. guid or "" end
        env.UnitClassFromGUID = function() return "Mage", "MAGE", 8 end
        env.LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", MAGE = "Mage", SHAMAN = "Shaman" }
        RS.Set("kickBars", true)
        Check(Bar("Preview") and not Bar("Preview").duration, "your own interrupt has a full bar while it is ready")
        kickOut = true
        Fire("SPELL_UPDATE_COOLDOWN")
        Check(Bar("Preview").duration, "it runs down while the interrupt is on cooldown")
        anchor = Bar("Preview").parent
        kickOut = false
        anchor.scripts.OnUpdate(anchor, 1)
        Check(not Bar("Preview").duration, "and is full again once it is back")
        Flush()
        local queued = #timers
        Fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate1", "guid", 1, "A", 12)
        Fire("UNIT_SPELLCAST_CHANNEL_STOP", "nameplate2", "guid", 1, "B", 13)
        Fire("UNIT_SPELLCAST_INTERRUPTED", "target", "guid", 1, "C", 14)
        Fire("UNIT_SPELLCAST_CHANNEL_STOP", "nameplate3", "guid", 1, "", 15)
        Fire("UNIT_SPELLCAST_CHANNEL_STOP", "nameplate3", "guid", 1, nil, 16)
        Check(Bar("Kicker A") and Bar("Kicker B") and not Bar("Kicker C") and not Bar("Kicker ")
            and #timers == queued + 2,
            "each interrupt on a nameplate gets a bar, a cast that just ended does not")
        Check(Offset("Preview") == 0 and Offset("Kicker B") == -23 and Offset("Kicker A") == -46,
            "yours stays on top, the newest interrupt next")
        Flush()
        Check(Bar("Preview") and not Bar("Kicker A") and not Bar("Kicker B"), "their bars leave when their time is up")
        knows = nil
        Fire("SPELLS_CHANGED")
        Check(not Bar("Preview"), "a spec without an interrupt has no bar of its own")
        ns.ShowUnlockMode()
        Check(Bar("Shaman") and Bar("Sample 116"), "the HUD Editor previews both stacks")
        ns.HideUnlockMode()
        instance[2] = "none"
        ns.Apply()
        Check(not castFrame:IsEventRegistered("UNIT_SPELLCAST_START")
            and not kickFrame:IsEventRegistered("UNIT_SPELLCAST_INTERRUPTED"), "leaving the dungeon stops listening")
        RS.Set("castBars", false)
        RS.Set("kickBars", false)
    end
    TestCastBars()

    local function TestPhases()
        local frame, health
        for _, f in ipairs(frames) do
            local _, stack = debug.getupvalue(f.scripts.OnEvent or print, 1)
            if type(stack) == "table" and stack.prefix == "phaseBar" then frame = f end
        end
        local function NewCurve()
            local points = {}
            return { SetType = function() end, AddPoint = function(_, x, y)
                assert(not points[1] or x > points[#points][1], "curve points go up")
                points[#points + 1] = { x, y }
            end, At = function(_, x)
                for i, p in ipairs(points) do
                    if x <= p[1] then
                        local before = points[i - 1]
                        if not before or type(p[2]) == "table" then return p[2] end
                        return before[2] + (p[2] - before[2]) * (x - before[1]) / (p[1] - before[1])
                    end
                end
                return points[#points][2]
            end }
        end
        local asked
        env.C_CurveUtil = { CreateCurve = NewCurve, CreateColorCurve = NewCurve }
        env.UnitHealthPercent = function(unit, _, curve)
            asked = unit
            return curve:At(health / 100)
        end
        local realColor = env.CreateColor
        env.CreateColor = function(r, g, b) return { GetRGB = function() return r, g, b end } end
        function methods:SetStatusBarColor(r) self.red = r end
        local function Bar(name)
            local text = Text(name)
            return text and text:GetParent():GetParent()
        end
        local function Health(unit, percent)
            health = percent
            Fire("UNIT_HEALTH", unit)
        end
        local function Pull(id) Fire("ENCOUNTER_START", id, "Boss", 8, 5) end
        local function Wipe(id) Fire("ENCOUNTER_END", id, "Boss", 8, 5, 0) end
        local built = #frames
        instance[2] = "party"
        ns.Apply()
        Check(frame and not frame:IsEventRegistered("ENCOUNTER_START") and #frames == built,
            "phase warnings are off by default: no events, no frames")
        RS.Set("phaseBars", true)
        Pull(3001)
        Check(not frame:IsEventRegistered("UNIT_HEALTH"), "a boss without a health phase is not watched")
        Wipe(3001)
        Pull(2558)
        local bar = Bar("Sample 368990")
        Check(bar and bar.alpha == 0 and frame:IsEventRegistered("UNIT_HEALTH"), "a boss with one is, hidden at first")
        Health("boss1", 80)
        Check(bar.alpha == 0, "far from the phase the bar stays hidden")
        Health("boss1", 69)
        Check(bar.alpha == 1 and math.abs(bar.fill.value - 2) < 0.001 and bar.fill.max == 5,
            "close to it the bar shows how much health is left to go")
        Health("boss1", 66)
        Check(bar.alpha == 0, "once it starts the bar hides")
        Health("boss1", 37)
        Check(bar.alpha == 1 and math.abs(bar.fill.value - 4) < 0.001, "and comes back for the next one")
        RS.Set("phaseBarLead", 10)
        Health("boss1", 42)
        Check(Bar("Sample 368990").alpha == 1 and Bar("Sample 368990").fill.max == 10, "it can be shown earlier")
        Wipe(2558)
        Check(not Bar("Sample 368990") and not frame:IsEventRegistered("UNIT_HEALTH"), "the end of the fight clears it")
        Pull(1749)
        Health("boss2", 62)
        Check(asked == "boss2" and Bar("Sample 175755").alpha == 1, "each boss is read from its own frame")
        ns.ShowUnlockMode()
        Check(Bar("Sample 368990").alpha == 1 and not Bar("Sample 175755")
            and not frame:IsEventRegistered("UNIT_HEALTH"), "the HUD Editor previews the bar")
        ns.HideUnlockMode()
        Wipe(1749)
        Check(not Bar("Sample 368990"), "closing it clears the preview")
        instance[2] = "none"
        ns.Apply()
        Check(not frame:IsEventRegistered("ENCOUNTER_START"), "leaving the dungeon stops listening")
        RS.Set("phaseBars", false)
        env.CreateColor = realColor
    end
    TestPhases()

    local function TestBossTrack()
        local frame
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnEvent
            if fn and debug.getinfo(fn, "S").source:find("View[/\\]BossTrack%.lua") then frame = f end
        end
        local real, game = env.C_EncounterTimeline, {}
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        env.C_EncounterTimeline = {
            GetEventState = function(id) return game[id] and game[id].state end,
            IsEventBlocked = function(id) return game[id].blocked == true end,
            GetEventTimeRemaining = function(id) if game[id] then return game[id].left end end,
            GetEventInfo = function(id) return game[id].info end,
            GetEventList = function()
                local ids = {}
                for id in pairs(game) do ids[#ids + 1] = id end
                return ids
            end,
            SetEventIconTextures = function(id, mask, textures) game[id].roles = mask == 1023 and #textures end,
        }
        local function Put(id, name, left, source)
            game[id] = { left = left, state = 0,
                info = { id = id, source = source or 0, spellName = name, iconFileID = 5, duration = left } }
        end
        local function Event(id, name, left, source)
            Put(id, name, left, source)
            Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", game[id].info)
        end
        local function Icon(name)
            local text = Text(name)
            return text and text:GetParent():GetParent()
        end
        local track
        local function Slide() track.scripts.OnUpdate(track, 1) end
        local function At(name) return Icon(name).points.CENTER[4] end
        local function State(id, state)
            game[id].state = state
            Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", id)
        end
        local built = #frames
        ns.Apply()
        Check(frame and not frame:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED") and #frames == built,
            "the boss timeline is off by default: no events, no frames")
        Put(1, "Slam", 10)
        RS.Set("bossTrack", true)
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnUpdate
            if fn and debug.getinfo(fn, "S").source:find("BossTrack") then track = f end
        end
        Slide()
        Check(Icon("Slam") and At("Slam") == 160 and game[1].roles == 2, "turning it on mid-fight picks up the abilities under way")
        game[1].left = 5
        Slide()
        Check(At("Slam") == 80, "an icon slides towards the end as its ability nears")
        Event(2, "Wave", 5.5)
        Event(3, "Late", 40)
        Event(4, "Addon", 8, 1)
        Slide()
        Check(At("Wave") == 120, "one that would overlap it queues up behind")
        Check(not Icon("Late") and not Icon("Addon"), "far away abilities and other addons' events stay off the track")
        game[3].left = 20
        Slide()
        Check(At("Late") == 320, "an ability joins the track when it is close enough")
        State(1, 1)
        Slide()
        Check(Icon("Slam").alpha == 0.5 and At("Wave") == 88, "a paused one dims and holds nothing up")
        State(1, 0)
        game[1].blocked = true
        Fire("ENCOUNTER_TIMELINE_EVENT_BLOCK_STATE_CHANGED", 1)
        Check(Icon("Slam").alpha == 0.5, "so does one that may not happen")
        State(1, 2)
        Check(not Icon("Slam"), "an ability that landed leaves the track")
        RS.Set("bossTrackDirection", "LEFT")
        Slide()
        Check(Icon("Wave").points.CENTER[3] == 88 and Icon("Wave").points.CENTER[2] == "LEFT", "the track can run sideways")
        RS.Set("bossTrackDirection", "DOWN")
        game[2] = nil
        Slide()
        Check(not Icon("Wave") and Icon("Late"), "an event the game no longer knows is dropped")
        ns.ShowUnlockMode()
        Slide()
        Check(Icon("Sample 116") and not Icon("Late")
            and not frame:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED"), "the HUD Editor previews the track")
        ns.HideUnlockMode()
        Slide()
        Check(not Icon("Sample 116") and Icon("Late"), "closing it goes back to the fight")
        State(3, 3)
        Check(not track:IsShown(), "an empty track hides")
        RS.Set("bossTrack", false)
        Check(not frame:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED"), "turning it off stops listening")
        env.C_EncounterTimeline, env.Constants = real, nil
    end
    TestBossTrack()

    do
    local function TestBossBars()
        local real, realConstants, game, listener, watcher = env.C_EncounterTimeline, env.Constants, {}, nil, nil
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnUpdate
            if fn and debug.getinfo(fn, "S").source:find("BossBars") then watcher = f end
            if type(f.scripts.OnEvent) == "function" then
                local _, stack = debug.getupvalue(f.scripts.OnEvent, 1)
                if type(stack) == "table" and stack.prefix == "bossBar" then listener = f end
            end
        end
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        env.C_EncounterTimeline = {
            GetEventState = function(id) return game[id].state end,
            IsEventBlocked = function(id) return game[id].blocked == true end,
            GetEventTimeRemaining = function(id) if game[id] then return game[id].left end end,
            GetEventInfo = function(id) return game[id].info end,
            GetEventList = function()
                local ids = {}
                for id in pairs(game) do ids[#ids + 1] = id end
                return ids
            end,
            SetEventIconTextures = function(id, _, textures) game[id].roles = #textures end,
        }
        local function Put(id, name, left, source, duration)
            game[id] = { left = left, state = 0, info = { id = id, source = source or 0, spellName = name, iconFileID = 5,
                duration = duration or left } }
        end
        local function Event(...)
            Put(...)
            Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", game[(...)].info)
        end
        local function Bar(name)
            local text = Text(name)
            return text and text:GetParent():GetParent()
        end
        local function Tick() if watcher:IsShown() then watcher.scripts.OnUpdate(watcher, 1) end end
        local function State(id, state)
            game[id].state = state
            Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", id)
        end
        local place, realMinMax = instance[2], methods.SetMinMaxValues
        function methods:SetMinMaxValues(from, to) self.from, self.to = from, to end
        instance[2] = "raid"
        local built = #frames
        ns.Apply()
        Check(listener and not listener:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED") and not watcher:IsShown() and #frames == built,
            "boss timers are off by default: no events, no frames")
        Put(1, "Slam", 10, 0, 60)
        RS.Set("bossBars", true)
        Tick()
        local slam = Bar("Slam")
        Check(slam and slam.fill.to == 30 and slam.fill:GetValue() == 10 and slam.time:GetText() == "10" and game[1].roles == 2,
            "turning them on mid-fight, in a raid too, picks up the abilities under way")
        Event(2, "Wave", 5.5)
        Event(3, "Late", 40)
        Event(4, "Addon", 8, 1)
        Tick()
        Check(Bar("Wave").points.TOPLEFT[4] == 0 and Bar("Slam").points.TOPLEFT[4] == -25, "the soonest is first")
        Check(Bar("Wave").fill.to == 5.5, "a short one starts full")
        Check(not Bar("Late") and not Bar("Addon"), "far away abilities and other addons' events get no bar")
        game[1].left = 4.2
        Tick()
        Check(Bar("Slam") == slam and slam.points.TOPLEFT[4] == 0 and slam.time:GetText() == "4.2",
            "they change places as the times do, and the last seconds show tenths")
        game[3].left = 30
        Tick()
        Check(Bar("Late"), "an ability gets its bar when it is close enough")
        RS.Set("bossBarMax", 2)
        Check(not Bar("Late") and Bar("Wave"), "past the limit the later ones wait")
        State(1, 1)
        Check(Bar("Slam").alpha == 0.5, "a paused one dims")
        State(1, 0)
        Check(Bar("Slam").alpha == 1, "and comes back")
        game[1].blocked = true
        Fire("ENCOUNTER_TIMELINE_EVENT_BLOCK_STATE_CHANGED", 1)
        Check(Bar("Slam").alpha == 0.5, "one that may not happen dims too")
        State(1, 2)
        Check(not Bar("Slam") and Bar("Late"), "one that landed makes room for the next")
        Check(Bar("Late").alpha == 1, "whose bar is not dimmed by the last one's")
        RS.Set("bossBarRoles", false)
        Check(Bar("Wave") and not Bar("Wave").roles[1]:IsShown(), "the role icons can be left out")
        do
            local wave, realTexture, realReverse, realColorTexture, realTextColor, realFont, realPath, realShadow = Bar("Wave"),
                methods.SetStatusBarTexture, methods.SetReverseFill, methods.SetColorTexture, methods.SetTextColor,
                ns.UI.FontPath, ns.UI.TexturePath, methods.SetShadowColor
            function methods:SetStatusBarTexture(path) self.look = path end
            function methods:SetReverseFill(on) self.reverse = on end
            function methods:SetColorTexture(r, _, _, a) self.red, self.opacity = r, a end
            function methods:SetTextColor(r) self.red = r end
            function methods:SetShadowColor(_, _, _, a) self.shadow = a end
            ns.UI.FontPath = function(name) return "font:" .. name end
            ns.UI.TexturePath = function(name, fallback) return name ~= "" and "texture:" .. name or fallback end
            local function Set(key, value) RS.Set(key, value); wave = Bar("Wave") end
            Set("fontName", "Main")
            Check(wave.fill.look:find("NaowhGradient") and wave.fill.reverse == false and wave.icon:IsShown()
                and wave.icon.points.LEFT[1] == wave and wave.fill.points.TOPLEFT[3] == wave.icon:GetWidth() + 1
                and wave.fill.points.BOTTOMRIGHT[3] == 0, "a bar has its icon on the left and fills from the left")
            Check(wave.back.red == ns.THEME.bg.r and wave.back.opacity == 0.8 and wave.border._frame:IsShown()
                and wave.border.pixels == 1, "with the theme's background and a thin border")
            Check(wave.name.font == "font:Main" and wave.time.font == "font:Main" and wave.name.flags == "OUTLINE"
                and wave.time.size == wave.name.size and wave.time:GetWidth() == wave.name.size * 2.5,
                "and both texts in the reminders' font")
            Set("barTexture", "Flat")
            Set("barFillFrom", "RIGHT")
            Check(wave.fill.look == "texture:Flat" and wave.fill.reverse == true, "Bar Style changes the texture and the side")
            Set("barIconSide", "RIGHT")
            Check(wave.icon.points.RIGHT[1] == wave and not wave.icon.points.LEFT and wave.fill.points.TOPLEFT[3] == 0
                and wave.fill.points.BOTTOMRIGHT[3] == -wave.icon:GetWidth() - 1, "the icon can go on the right")
            Set("barIconSide", "NONE")
            Check(not wave.icon:IsShown() and wave.fill.points.TOPLEFT[3] == 0 and wave.fill.points.BOTTOMRIGHT[3] == 0,
                "or away, leaving the bar its room")
            Set("barNameFont", "Names")
            Set("barTimeFont", "Times")
            Set("barTimeSize", 200)
            Check(wave.name.font == "font:Names" and wave.time.font == "font:Times" and wave.time.size == wave.name.size * 2
                and wave.time:GetWidth() == wave.time.size * 2.5, "the name and the time have their own fonts, the time its own size")
            Set("barNameColor", { r = 0.2, g = 0, b = 0 })
            Set("barTimeColor", { r = 0.3, g = 0, b = 0 })
            Check(wave.name.red == 0.2 and wave.time.red == 0.3, "and colors")
            Set("barOutline", "NONE")
            Check(wave.name.flags == "" and wave.name.shadow == 0, "None is no outline")
            Set("barOutline", "")
            Check(wave.name.flags == "" and wave.name.shadow > 0, "and Shadow a shadow")
            Set("barBackColor", { r = 0.4, g = 0, b = 0 })
            Set("barBackOpacity", 50)
            Set("barBorder", 3)
            Check(wave.back.red == 0.4 and wave.back.opacity == 0.5 and wave.border.pixels == 3, "so do the background and border")
            Set("barBorder", 0)
            Check(not wave.border._frame:IsShown(), "which can be hidden")
            Set("barGap", 10)
            Check(math.abs(Bar("Late").points.TOPLEFT[4] - wave.points.TOPLEFT[4]) == RS.Get("bossBarHeight") + 10,
                "and the space between bars changes")
            local left = wave.fill:GetValue()
            Set("barCountdown", "FILL")
            Check(left > 0 and wave.fill:GetValue() == wave.fill.to - left, "bars can fill up as they count down")
            Reminders.Appearance.Save("Bars")
            local look = ns.AccountSettings().appearances.Bars
            Check(look.barTexture == "Flat" and look.barCountdown == "FILL" and look.barGap == 10, "a shared look holds all of it")
            Reminders.Appearance.Delete("Bars")
            for key in pairs(Reminders.DEFAULTS) do if key:find("^bar%u") then RS.DB()[key] = nil end end
            RS.DB().fontName = nil
            methods.SetStatusBarTexture, methods.SetReverseFill, methods.SetColorTexture, methods.SetTextColor,
                ns.UI.FontPath, ns.UI.TexturePath, methods.SetShadowColor = realTexture, realReverse, realColorTexture,
                realTextColor, realFont, realPath, realShadow
            ns.Apply()
            Tick()
        end
        game[2] = nil
        Tick()
        Check(not Bar("Wave"), "an event the game no longer knows is dropped")
        ns.ShowUnlockMode()
        Check(Bar("Sample 133") and not Bar("Late") and not listener:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED"), "the HUD Editor previews them")
        ns.HideUnlockMode()
        Tick()
        Check(not Bar("Sample 133") and Bar("Late"), "closing it goes back to the fight")
        State(3, 3)
        Check(not Bar("Late") and not watcher:IsShown(), "with nothing coming up it stops counting")
        RS.Set("bossBars", false)
        Check(not listener:IsEventRegistered("ENCOUNTER_TIMELINE_EVENT_ADDED"), "turning them off stops listening")
        methods.SetMinMaxValues, instance[2] = realMinMax, place
        env.C_EncounterTimeline, env.Constants = real, realConstants
    end
    TestBossBars()
    end

    local function FrameOf(file, script)
        for _, f in ipairs(frames) do
            local fn = f.scripts[script or "OnEvent"]
            if fn and debug.getinfo(fn, "S").source:find("[/\\]" .. file .. "%.lua") then return f end
        end
    end

    local function TestTrashBars()
        local Trash, unitOne = Reminders.TrashBars, { spellID = 41, cd = 10 }
        local once, other = { spellID = 42 }, { spellID = 43, cd = 30 }
        env.GetRaidTargetIndex = function() return nil end
        local function Bar(name)
            local text = Text(name)
            return text and text:GetParent():GetParent()
        end
        local function Offset(name) return Bar(name).points.TOPLEFT[4] end
        local function Due()
            for _, f in ipairs(frames) do
                if f.fill and f.time and f.time.text == "Ready" and f:IsShown() then return true end
            end
        end
        local built = #frames
        instance[2], instance[8] = "party", 3062
        ns.Apply()
        Trash.Set("nameplate1", unitOne, clock + 10)
        Check(#frames == built and not Listening(), "trash timers are off by default: no events, no frames")
        RS.Set("trashBars", true)
        Check(Listening(), "turning them on starts the watch without any alert")
        Trash.Set("nameplate1", unitOne, clock + 10)
        Trash.Set("nameplate1", once, clock + 5)
        Trash.Set("nameplate2", unitOne, clock + 7)
        Check(Bar("Sample 42") and Offset("Sample 42") == 0 and Offset("Sample 41") < 0, "the soonest cast is on top")
        Trash.Set("nameplate1", once, clock)
        Check(not Bar("Sample 42"), "a cast that only happens once leaves when it has been")
        clock = clock + 8
        local anchor = Bar("Sample 41").parent
        anchor.scripts.OnUpdate(anchor, 1)
        Check(Due(), "a cast that is due says so until the mob casts")
        Trash.Set("nameplate2", unitOne, clock + 10)
        Check(not Due(), "and counts down again once it has")
        local realEnum, way = env.Enum, nil
        env.Enum = setmetatable({ StatusBarTimerDirection = { ElapsedTime = 1, RemainingTime = 2 } }, { __index = realEnum })
        function methods:SetTimerDuration(_, _, direction) way = direction end
        RS.Set("barCountdown", "EMPTY")
        local emptied = way
        RS.Set("barCountdown", "FILL")
        Check(emptied == 2 and way == 1, "timed bars empty, or fill up if asked to")
        RS.Set("barCountdown", nil)
        methods.SetTimerDuration, env.Enum = nil, realEnum
        Trash.Set("nameplate2", other, clock + 30)
        Trash.Clear("nameplate2")
        Check(not Bar("Sample 43") and Bar("Sample 41"), "losing a nameplate drops only its own bars")
        Trash.Clear("nameplate1")
        Check(not Bar("Sample 41"), "and the last one empties the stack")
        env.UnitShouldDisplaySpellTargetName = function() return plateAimed end
        env.UnitPowerType = function() return 1 end
        PlateCast("nameplate7", 3, false)
        PlateCast("nameplate7", 4, true)
        Check(Bar("Sample 1335086"), "casts seen on nameplates fill the stack")
        Fire("NAME_PLATE_UNIT_REMOVED", "nameplate7")
        Check(not Bar("Sample 1335086"), "until the nameplate goes")
        ns.ShowUnlockMode()
        Check(Bar("Sample 116") and Due(), "the HUD Editor previews the stack")
        ns.HideUnlockMode()
        RS.Set("trashBars", false)
        Check(not Listening(), "turning them off stops the watch")
        instance[2], instance[8] = "none", 1762
        ns.Apply()
    end
    TestTrashBars()

    local function TestBossCast()
        local casts, left = {}, 5
        local frame = FrameOf("BossCast")
        local duration = { GetRemainingDuration = function() return left end, SetTimeFromStart = function() end,
            EvaluateRemainingDuration = function(_, curve) return curve:At(left) end }
        env.UnitCastingInfo = function(unit)
            local c = casts[unit]
            if c and not c.channel then return c.name, c.name, 1, 0, c.ends or 0 end
        end
        env.UnitChannelInfo = function(unit)
            local c = casts[unit]
            if c and c.channel then return c.name, c.name, 1, 0, 0 end
        end
        env.UnitCastingDuration, env.UnitChannelDuration = function() return duration end, function() return duration end
        env.C_CurveUtil = { CreateColorCurve = function()
            local points = {}
            return { SetType = function() end, AddPoint = function(_, x, color) points[#points + 1] = { x, color } end,
                At = function(_, x)
                    local found = points[1][2]
                    for _, p in ipairs(points) do if p[1] <= x then found = p[2] end end
                    return found
                end }
        end }
        local realColor = env.CreateColor
        env.CreateColor = function(r, g, b) return { GetRGB = function() return r, g, b end } end
        function methods:SetSwipeColor(r, g) self.green = g end
        function methods:SetReverse(on) self.reversed = on end
        local function Start(unit, name, channel)
            casts[unit] = { name = name, channel = channel }
            Fire(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", unit)
        end
        local built = #frames
        ns.Apply()
        Check(frame and not frame:IsEventRegistered("ENCOUNTER_START") and #frames == built,
            "the boss cast is off by default: no events, no frames")
        RS.Set("bossCast", true)
        Start("boss1", "Too Early")
        Check(not Text("Too Early"), "nothing is watched outside a fight")
        casts.boss1 = nil
        Fire("ENCOUNTER_START", 3001, "Boss", 8, 5)
        Start("boss1", "Smash")
        local ring = Text("Smash") and Text("Smash"):GetParent()
        Check(ring and ring.swipe.reversed == true and ring:GetWidth() == 170, "a boss's cast fills the ring")
        Start("boss2", "Gaze", true)
        Check(Text("Gaze") and not Text("Smash") and ring.swipe.reversed == false, "the newest cast shows, and a channel empties it")
        local tick = FrameOf("BossCast", "OnUpdate")
        casts.boss2 = nil
        tick.scripts.OnUpdate(tick, 1)
        Check(Text("Smash") and not Text("Gaze"), "when it ends one still going comes back")
        local calm = ring.swipe.green
        casts.player = { name = "Bolt", ends = (clock + 6) * 1000 }
        Fire("UNIT_SPELLCAST_START", "player")
        Start("boss1", "Smash")
        Check(ring.swipe.green == calm, "your own cast changes nothing unless you ask for it")
        RS.Set("bossCastWarn", true)
        Check(ring.swipe.green ~= calm, "a cast of yours that ends after the boss's changes the color")
        casts.player.ends = (clock + 3) * 1000
        Fire("UNIT_SPELLCAST_START", "player")
        Check(ring.swipe.green == calm, "one that ends before it does not")
        casts.player = nil
        RS.Set("bossCastShape", "BAR")
        Check(Text("Smash"):GetParent() ~= ring and not ring:IsShown(), "it can be a bar instead")
        do
            local fill = Text("Smash"):GetParent()
            local bar = fill:GetParent()
            Check(bar.icon.points.LEFT[1] == bar and fill.points.TOPLEFT[3] == bar.icon:GetWidth() + 1, "with its icon beside it")
            RS.Set("barIconSide", "RIGHT")
            Check(bar.icon.points.RIGHT[1] == bar and fill.points.TOPLEFT[3] == 0, "Bar Style reaches it too")
            RS.Set("bossCastIcon", false)
            Check(not bar.icon:IsShown() and fill.points.BOTTOMRIGHT[3] == 0, "but its own icon switch still counts")
            RS.Set("bossCastIcon", nil)
            RS.Set("barIconSide", nil)
        end
        Fire("ENCOUNTER_END", 3001, "Boss", 8, 5, 0)
        Check(not Text("Smash"), "the end of the fight clears it")
        Start("boss1", "Late")
        Check(not Text("Late"), "and stops listening")
        ns.ShowUnlockMode()
        Check(Text("Sample 133"), "the HUD Editor previews it")
        ns.HideUnlockMode()
        Check(not Text("Sample 133"), "closing it clears the preview")
        RS.Set("bossCast", false)
        env.CreateColor = realColor
    end
    TestBossCast()

    -- The Your Screen pages borrow the displays themselves for the preview beside their settings.
    local function TestStage()
        local Settings = ns.Shared.Settings
        local realScale, place, combat = rawget(methods, "SetScale"), instance[2], false
        local realLockdown, realTimeline, realConstants = env.InCombatLockdown, env.C_EncounterTimeline, env.Constants
        function methods:SetScale(v) self.scaled = v end
        env.InCombatLockdown = function() return combat end
        env.C_EncounterTimeline = setmetatable({ GetEventList = function() return {} end }, { __index = NOTHING })
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        local function Card(id) return Settings.CardOf("Smart Reminders/Setup:" .. id) end
        local function Staged()
            local list = {}
            for _, f in ipairs(frames) do if f.staged and f:IsShown() then list[#list + 1] = f end end
            return list
        end
        for _, key in ipairs({ "bossCast", "onYou", "phaseBars", "castBars", "kickBars" }) do RS.Set(key, false) end
        ns.OpenOptionsWindow("Warnings")
        Flush()
        local empty = "Nothing here is switched on. Open one of the cards to see what it looks like."
        Check(Text("On Your Screen") and Text(empty) and #Staged() == 0, "a page with nothing on says so instead of a preview")

        RS.Set("onYouPos", { point = "CENTER", relPoint = "CENTER", x = 7, y = 8 })
        RS.Set("onYou", true)
        local you = Staged()[1]
        Check(you and Text("ON YOU") and not Text(empty) and you.parent ~= env.UIParent, "switching a display on puts it there")
        Check(not you.mover:IsShown() and you:GetAlpha() == 1, "without the HUD Editor's mover")
        RS.Set("onYouSize", 100)
        Check(you:GetWidth() == 100 and you.points.CENTER[1] == you.parent, "it follows its settings and stays put")
        RS.Set("onYouSize", nil)
        Check(#Staged() == 1, "the ones switched off stay away")
        Settings.SetOpen(Card("phaseBars"), true)
        local bar = Text("Sample 368990")
        Check(bar and #Staged() == 2, "until their card is open")
        for _, f in ipairs(Staged()) do
            Check(f:GetAlpha() == (f == you and 1 or 0.4), "a switched off one is faded, the other is not")
        end
        Check(Text("Faded: switched off."), "and a line says why")
        Check(you.scaled == 1, "displays that fit are at their real size")
        RS.Set("phaseBarWidth", 6000)
        local stage = you.parent
        Check(you.scaled < 1 and math.abs(6000 * you.scaled - (stage:GetWidth() - 32)) < 1,
            "one that does not shrinks everything together")
        Check(Text(("Faded: switched off.  Shown at %d%% of its real size."):format(math.floor(you.scaled * 100))),
            "and the line says by how much")
        RS.Set("phaseBarWidth", nil)
        Settings.SetOpen(Card("phaseBars"), false)
        Check(#Staged() == 1 and not Text("Sample 368990"), "closing the card takes it away again")

        -- Two displays attached in the HUD Editor.
        local anchors = ns.UnlockModeSettings.DB()
        local realAnchors = anchors.anchoredTo
        anchors.anchoredTo = { ["Boss Cast"] = { target = "On You", side = "BOTTOM", x = 3, y = -40 } }
        RS.Set("onYouSize", 90)
        you.scripts.OnSizeChanged(you)
        Flush()
        ns.HudEditor.ReapplyAll()
        Check(RS.Get("bossCastPos") == nil and RS.Get("onYouPos").x == 7,
            "a display on the stage does not drag the ones attached to it along")
        ns.OpenOptionsWindow("Sound")
        Check(#Staged() == 0 and you.parent == env.UIParent and you.points.CENTER[1] == env.UIParent
            and you.points.CENTER[3] == 7 and you.scaled == 1 and not you:IsShown(),
            "leaving the page puts it back where it was, away until it is needed")
        Flush()
        Check(RS.Get("bossCastPos") ~= nil, "and the attached one follows its new size")
        anchors.anchoredTo = realAnchors
        RS.Set("bossCastPos", nil)
        RS.Set("onYouSize", nil)

        ns.OpenOptionsWindow("Warnings")
        Flush()
        Check(#Staged() == 1, "coming back shows it again")
        local watch = FrameOf("OnYou")
        Check(not watch:IsEventRegistered("ENCOUNTER_START"), "the live display rests meanwhile")
        Fire("PLAYER_REGEN_DISABLED")
        Check(#Staged() == 0 and Text("The preview comes back after combat.") and watch:IsEventRegistered("ENCOUNTER_START"),
            "combat gives every display back before the fight")
        combat = true
        RS.Set("onYouTime", false)
        Check(#Staged() == 0, "and none is borrowed during it")
        combat = false
        Fire("PLAYER_REGEN_ENABLED")
        Check(#Staged() == 1, "they return after it")
        RS.Set("onYouTime", nil)

        instance[2] = "party"
        RS.Set("phaseBars", true)
        Fire("ENCOUNTER_START", 3071, "Boss", 8, 5)
        Flush()
        Check(#Staged() == 0 and watch:IsEventRegistered("ENCOUNTER_START"), "a pull does the same")
        Fire("ENCOUNTER_END", 3071, "Boss", 8, 5, 0)
        Flush()
        Check(#Staged() == 2, "until it is over")
        RS.Set("phaseBars", false)
        instance[2] = place

        local realBoss = Reminders.Rehearsal.Boss
        Reminders.Rehearsal.Boss = function() return 3071 end
        ns.UI:RefreshPage(true)
        Flush()
        Check(#Staged() == 0 and Text("A rehearsal is playing on your screen. Stop it to see the preview here."),
            "a rehearsal keeps the displays on your screen")
        Reminders.Rehearsal.Boss = realBoss
        ns.UI:RefreshPage(true)
        Flush()

        ns.ShowUnlockMode()
        Check(#Staged() == 0 and you.mover:IsShown() and you.parent == env.UIParent, "the HUD Editor gets them on your screen")
        ns.HideUnlockMode()
        Check(#Staged() == 0, "closing it opens the window again")
        Flush()
        Check(#Staged() == 1 and not you.mover:IsShown() and Text("ON YOU"), "with the preview back in it")

        ns.OpenOptionsWindow("Casts & Interrupts")
        Flush()
        RS.Set("castBars", true)
        RS.Set("bossCast", true)
        Check(#Staged() == 2 and not Text("ON YOU"), "each page has its own displays")
        ns.OpenOptionsWindow("Timers")
        Flush()
        for _, id in ipairs({ "bossTrack", "trashIcons", "countdown", "trashBars" }) do Settings.SetOpen(Card(id), true) end
        Check(#Staged() == 4 and Text("Enemy"), "Timers has a made-up nameplate for the trash icons")
        Settings.SetOpen(Card("barStyle"), true)
        Check(#Staged() == 5, "and Bar Style brings a stack to style")
        for _, id in ipairs({ "bossTrack", "trashIcons", "countdown", "trashBars", "barStyle" }) do
            Settings.SetOpen(Card(id), false)
        end
        Check(#Staged() == 0, "all of them go with their cards")

        ns.OpenOptionsWindow("Callouts")
        Flush()
        local icon, text = RS.Raw("showIcon"), RS.Raw("showText")
        RS.Set("showIcon", false)
        RS.Set("showText", false)
        Settings.SetOpen(Card("display"), true)
        Check(#Staged() == 0 and Text("Turn on Show Icon or Show Text Call Out to see the callout here."),
            "a callout with nothing to show says what to turn on")
        RS.Set("showText", true)
        Check(#Staged() == 1 and Text("Use Your Defensive"), "and shows once it has something")
        Settings.SetOpen(Card("raidDisplays"), true)
        Check(#Staged() == 6 and Text("Raid Reminder Message"), "the raid reminder displays come with their card")
        Settings.SetOpen(Card("raidDisplays"), false)
        Settings.SetOpen(Card("display"), false)
        Check(not Text("Raid Reminder Message"), "and leave with it")
        env.NaowhSmartRemindersOptions:Hide()
        Check(#Staged() == 0 and not Text("Use Your Defensive"), "closing the window clears the stage")
        RS.Set("showIcon", icon)
        RS.Set("showText", text)
        for _, key in ipairs({ "onYou", "onYouPos", "phaseBars", "castBars", "bossCast", "kickBars" }) do RS.Set(key, nil) end
        ns.OpenOptionsWindow("Sound")
        Flush()
        methods.SetScale, env.InCombatLockdown = realScale, realLockdown
        env.C_EncounterTimeline, env.Constants = realTimeline, realConstants
    end
    TestStage()

    do
    local function TestOnYou()
        local casts, aimed, mine, encounters, bosses, anchor = {}, {}, {}, nil, nil, nil
        local realShows, realMine, realAlpha = env.UnitShouldDisplaySpellTargetName, env.PlayerIsSpellTarget,
            methods.SetAlphaFromBoolean
        env.UnitCastingInfo = function(unit)
            local c = casts[unit]
            if c and not c.channel then return c.name, c.name, 1, 0, 0 end
        end
        env.UnitChannelInfo = function(unit)
            local c = casts[unit]
            if c and c.channel then return c.name, c.name, 1, 0, 0 end
        end
        env.UnitShouldDisplaySpellTargetName = function(unit) return casts[unit] ~= nil and aimed[unit] == true end
        env.PlayerIsSpellTarget = function(unit) return mine[unit] == true end
        function methods:SetAlphaFromBoolean(v, on, off) self.alpha = v and on or off end
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnEvent
            if type(fn) == "function" and debug.getinfo(fn, "S").source:find("OnYou") then
                if encounters then bosses = f else encounters = f end
            end
        end
        local function Start(unit, name, channel)
            casts[unit] = { name = name, channel = channel }
            Fire(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", unit)
        end
        local function Alert(name) return Text(name) and Text(name):GetParent() end
        local function Pass() if anchor:IsShown() then anchor.scripts.OnUpdate(anchor, 1) end end
        local built = #frames
        ns.Apply()
        Check(bosses and not encounters:IsEventRegistered("ENCOUNTER_START") and #frames == built,
            "On You is off by default: no events, no frames")
        RS.Set("onYou", true)
        Check(encounters:IsEventRegistered("ENCOUNTER_START") and not bosses:IsEventRegistered("UNIT_SPELLCAST_START"),
            "turning it on waits for a boss")
        casts.boss3, aimed.boss3, mine.boss3 = { name = "Early" }, true, true
        Fire("ENCOUNTER_START", 3001, "Boss", 8, 5)
        Check(Alert("Early") and Alert("Early").alpha == 1, "a cast under way at the pull is picked up")
        anchor = Alert("Early"):GetParent()
        casts.boss3 = nil
        Pass()
        Check(not Text("Early"), "and goes when it ends")
        Pass()
        Check(not anchor:IsShown(), "with nothing left to show it stops ticking")
        Start("boss1", "Wave")
        Check(not Text("Wave") and not anchor:IsShown(), "a cast at nobody shows nothing")
        aimed.boss1 = true
        Start("boss1", "Lance")
        Check(Alert("Lance").alpha == 0, "one at somebody else stays hidden")
        mine.boss1 = true
        Pass()
        Check(Alert("Lance").alpha == 1, "until the boss turns it on you")
        aimed.boss2 = true
        Start("boss2", "Beam", true)
        Check(Alert("Beam") ~= Alert("Lance") and Alert("Beam").alpha == 0 and Alert("Lance").alpha == 1,
            "a second boss's channel at somebody else does not cover yours")
        RS.Set("onYouSize", 80)
        RS.Set("onYouName", false)
        Check(not Text("Lance") and Text("ON YOU"):GetParent():GetWidth() == 80, "size and name can be changed on the spot")
        RS.Set("onYouName", true)
        RS.Set("onYouSize", 56)
        Check(Alert("Lance").time:IsShown(), "the time left shows")
        RS.Set("onYouTime", false)
        Check(not Alert("Lance").time:IsShown(), "and can be left out")
        RS.Set("onYouTime", true)
        RS.Set("onYou", false)
        Check(not Text("Lance"), "turning it off mid-fight clears it")
        RS.Set("onYou", true)
        Check(Text("Lance") and bosses:IsEventRegistered("UNIT_SPELLCAST_START"), "turning it on mid-fight joins in")
        Fire("ENCOUNTER_END", 3001, "Boss", 8, 5, 0)
        Check(not Text("Lance") and not Text("Beam") and not anchor:IsShown(), "the end of the fight clears it")
        Start("boss1", "Late")
        Check(not Text("Late"), "and stops listening")
        local realSpan, spans, left = Reminders.Span, 0, 4
        Reminders.Span = function(...)
            spans = spans + 1
            return { GetRemainingDuration = function() return left end }, realSpan(...)
        end
        ns.ShowUnlockMode()
        Check(Alert("Sample 133") and Alert("Sample 133").alpha == 1 and not encounters:IsEventRegistered("ENCOUNTER_START"),
            "the HUD Editor previews it")
        left, spans = 3.5, 0
        Pass()
        Check(Alert("Sample 133").time:GetText() == "3.5" and spans == 0, "counting down")
        clock = clock + 4
        Pass()
        Check(Alert("Sample 133") and spans == 1, "again and again for as long as it is open")
        Reminders.Span = realSpan
        ns.HideUnlockMode()
        Check(not Text("Sample 133") and encounters:IsEventRegistered("ENCOUNTER_START"), "closing it goes back to waiting")
        RS.Set("onYou", false)
        Check(not encounters:IsEventRegistered("ENCOUNTER_START"), "turning it off stops listening")
        env.UnitShouldDisplaySpellTargetName, env.PlayerIsSpellTarget, methods.SetAlphaFromBoolean = realShows, realMine,
            realAlpha
    end
    TestOnYou()
    end

    do
    local function TestCountdown()
        local Countdown, waits, said, realTimer, realSpeak = Reminders.Countdown, {}, {}, env.C_Timer.NewTimer, Reminders.Speak
        env.C_Timer.NewTimer = function(delay, fn)
            local t = { at = clock + delay, fn = fn, Cancel = function(self) self.off = true end }
            waits[#waits + 1] = t
            return t
        end
        Reminders.Speak = function(text) said[#said + 1] = text end
        local function Pass(seconds)
            for _ = 1, seconds * 10 do
                clock = clock + 0.1
                for i = #waits, 1, -1 do
                    local t = waits[i]
                    if t.off or t.at <= clock + 0.001 then
                        table.remove(waits, i)
                        if not t.off then t.fn() end
                    end
                end
                local f = FrameOf("Countdown", "OnUpdate")
                if f and f:IsShown() then f.scripts.OnUpdate(f, 0.1) end
            end
        end
        local function Said()
            local line = table.concat(said, " ")
            said = {}
            return line
        end
        RS.Set("soundOn", false)
        RS.Set("voiceOn", false)
        local built = #frames
        Check(not Countdown.Start("a", 7001, nil, 20, 3) and #waits == 0 and #frames == built,
            "abilities do not count down by default: no timers, no frames")
        RS.Set("countdown", "both")
        Countdown.Start("a", 7001, nil, 20, 3)
        Pass(14.5)
        Check(not Text("Sample 7001") and #frames == built, "nothing shows until it is close")
        Pass(1)
        local row = Text("Sample 7001") and Text("Sample 7001"):GetParent()
        Check(row and row.number:GetText() == "5", "then its name and the seconds left do")
        Pass(5)
        Check(Said() == "5 4 3 2 1" and not Text("Sample 7001"), "every number is said, and it goes as the ability lands")
        Countdown.Start("a", 7001, { sound = "voice:move-out" }, 5, 3)
        Pass(6)
        Check(Said() == "5 4 2 1", "the number due with the ability's own sound is left out")
        Countdown.Start("a", 7001, { countdown = "voice" }, 5, 3)
        Pass(0.5)
        Check(Said() == "5" and not Text("Sample 7001"), "an ability can be counted aloud only")
        Countdown.Start("a", 7001, { countdown = "screen", countdownText = "Frontal" }, 5, 3)
        Pass(1)
        Check(Said() == "" and Text("Frontal"), "or shown only, with its own text")
        Countdown.Start("a", 7001, { countdown = "none" }, 5, 3)
        Check(not Text("Frontal") and #waits == 0, "or left out")
        Countdown.Start("a", 7001, nil, 10, 3)
        Countdown.Start("b", 7002, nil, 9.6, 3)
        Pass(5.5)
        Check(Text("Sample 7002") and Text("Sample 7001"), "two abilities count side by side")
        Check(Said() == "5", "and the later one does not talk over the sooner one")
        RS.Set("countdownMax", 1)
        Check(Text("Sample 7002") and not Text("Sample 7001"), "past the limit only the soonest shows")
        RS.Set("countdownMax", 3)
        Countdown.Start("a", 7001, nil, 4, 3)
        Pass(0.1)
        Countdown.Start("b", 7002, nil, 3, 3)
        Pass(0.1)
        RS.Set("countdownMax", 1)
        Check(Text("Sample 7002") and not Text("Sample 7001"), "whichever of them started first")
        RS.Set("countdownMax", 3)
        Said()
        Countdown.Start("a", 7001, nil, 4.5, 3)
        Pass(0.1)
        Countdown.Pause("a")
        Countdown.Stop("b")
        Check(not Text("Sample 7001") and not Text("Sample 7002"), "a paused or cancelled ability is taken off")
        Pass(30)
        Check(Said() == "", "and is quiet")
        Countdown.Resume("a")
        Pass(0.1)
        Check(Text("Sample 7001"):GetParent().number:GetText() == "5", "a paused one carries on where it stopped")
        RS.Set("enabled", false)
        Check(not Text("Sample 7001") and not Countdown.Start("a", 7001, nil, 5, 3), "Smart Reminders off means no countdown")
        RS.Set("enabled", true)
        RS.Set("countdown", "none")
        ns.ShowUnlockMode()
        Check(not Text("Sample 133"), "with nothing shown on screen the HUD Editor has nothing to move")
        ns.HideUnlockMode()
        RS.Set("countdown", "screen")
        ns.ShowUnlockMode()
        Pass(1)
        local sample = env.C_Spell.GetSpellName(133)
        Check(Text(sample) and not Countdown.Start("a", 7001, nil, 5, 3), "the HUD Editor previews it")
        Pass(6)
        Check(Text(sample), "over and over")
        ns.HideUnlockMode()
        Pass(0.1)
        Check(not Text(sample) and not next(waits), "closing it clears the preview")

        -- The callout has the ability's name on it too.
        RS.Set("showText", false)
        RS.Set("bossSource", "timeline")
        Reminders.TIMELINE[3998] = { [0] = { { spellID = 7003, durations = { 30 } } } }
        local states = {}
        env.C_EncounterTimeline = { GetEventState = function(id) return states[id] end }
        local function State(id, state)
            states[id] = state
            Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", id)
        end
        local STATE = env.Enum.EncounterTimelineEventState
        Fire("ENCOUNTER_START", 3998, "Boss", 8, 5)
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 41, source = 0, duration = 30 })
        Pass(28)
        local name = env.C_Spell.GetSpellName(7003)
        Check(Text(name), "a bar on the game's timeline counts down, also once its warning has gone out")
        State(41, STATE.Paused)
        Check(not Text(name), "it pauses with the bar")
        State(41, STATE.Active)
        Pass(0.1)
        Check(Text(name), "resumes with it")
        State(41, STATE.Canceled)
        Check(not Text(name), "and stops when the bar is cancelled")
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 42, source = 0, duration = 30 })
        Pass(28)
        Fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", 42)
        Check(not Text(name), "or removed")
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 44, source = 0, duration = 30 })
        Pass(28)
        State(44, STATE.Finished)
        Check(not Text(name), "or the ability comes early")
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 43, source = 0, duration = 30 })
        Pass(28)
        Fire("ENCOUNTER_END", 3998, "Boss", 8, 5, 0)
        Check(not Text(name), "or the fight ends")
        RS.Set("bossSource", "bigwigs")
        Fire("ENCOUNTER_START", 3998, "Boss", 8, 5)
        local module = { IsEncounterID = function(self, enc) return enc == (self.boss or 3998) end }
        local function BigWigs(message, ...) bwHandlers[message](message, module, ...) end
        BigWigs("BigWigs_Timer", 7003, 30, nil, "Bar")
        Pass(28)
        Check(Text(name), "a boss mod's bar counts down too")
        BigWigs("BigWigs_PauseBar", "Bar")
        Check(not Text(name), "pauses")
        BigWigs("BigWigs_ResumeBar", "Bar")
        Pass(0.1)
        Check(Text(name), "resumes")
        BigWigs("BigWigs_StopBar", "Bar")
        Check(not Text(name), "and stops")
        BigWigs("BigWigs_Timer", 7003, 30, nil, "Bar")
        Pass(28)
        module.boss = 3001
        BigWigs("BigWigs_OnBossDisable")
        Check(Text(name), "another boss's module turning off leaves the bars alone")
        module.boss = nil
        BigWigs("BigWigs_OnBossDisable")
        Check(not Text(name), "all of them when the boss mod stops its bars")
        RS.Set("bossSource", "dbm")
        dbmHandlers.DBM_TimerBegin("DBM_TimerBegin", "T1", "Bar", 30, nil, nil, 7003)
        Pass(28)
        Check(Text(name), "and with DBM")
        dbmHandlers.DBM_TimerStop("DBM_TimerStop", "T1")
        Check(not Text(name), "until its timer stops")
        Fire("ENCOUNTER_END", 3998, "Boss", 8, 5, 0)
        Reminders.TIMELINE[3998] = nil
        RS.Set("bossSource", "timeline")
        RS.Set("countdown", "none")
        RS.Set("showText", true)
        env.C_Timer.NewTimer, Reminders.Speak = realTimer, realSpeak
    end
    TestCountdown()
    end

    local function TestDialogue()
        local list, quests, shift, chosen = {}, 0, false, {}
        env.C_GossipInfo = { GetOptions = function() return list end,
            GetNumActiveQuests = function() return quests end, GetNumAvailableQuests = function() return 0 end,
            SelectOption = function(id) chosen[#chosen + 1] = id end, SelectOptionByIndex = function() end }
        env.IsShiftKeyDown = function() return shift end
        local function Option(id, status) return { gossipOptionID = id, orderIndex = id - 100, status = status or 0, name = "Option " .. id } end
        local function Talk(...)
            list, chosen = { ... }, {}
            Fire("GOSSIP_SHOW")
            return chosen[1]
        end
        local function Leave() Fire("GOSSIP_CLOSED", false) end
        instance[2] = "party"
        ns.Apply()
        Check(not next(events.GOSSIP_SHOW or {}), "dungeon dialogue is off by default and listens to nothing")
        RS.Set("dialogue", true)
        Check(Talk(Option(101), Option(102)) == nil, "it does not guess between options it has not seen picked")
        env.C_GossipInfo.SelectOptionByIndex(2)
        Leave()
        Check(Talk(Option(101), Option(102)) == 102, "an option you picked is picked for you the next time")
        Fire("GOSSIP_CLOSED", true)
        Check(Talk(Option(101), Option(102)) == nil, "but only once in the same conversation")
        env.C_GossipInfo.SelectOption(101)
        Leave()
        Check(Talk(Option(101), Option(102)) == 101 and Reminders.Dialogue.Count() == 1, "picking another replaces it")
        Leave()
        shift = true
        Check(Talk(Option(101), Option(102)) == nil, "holding Shift leaves the choice to you")
        shift, quests = false, 1
        Check(Talk(Option(101)) == nil, "an NPC with a quest is left alone")
        quests = 0
        Leave()
        Check(Talk(Option(103)) == nil, "a lone option waits for you")
        RS.Set("dialogueOnly", true)
        Check(Talk(Option(103), Option(104, 1)) == 103, "unless it may pick the only choice")
        Check(Reminders.Dialogue.Count() == 1, "which is not remembered as yours")
        Leave()
        Reminders.Dialogue.Forget()
        Check(Talk(Option(101), Option(102)) == nil, "forgetting them starts over")
        instance[2] = "none"
        ns.Apply()
        Check(not next(events.GOSSIP_SHOW or {}), "leaving the dungeon stops it")
        env.C_GossipInfo.SelectOption(101)
        Check(Reminders.Dialogue.Count() == 0, "and what you pick outside is not remembered")
        RS.Set("dialogue", false)
    end
    TestDialogue()

    local function TestVoice()
        local played, said, files = nil, nil, { ["Interface\\AddOns\\MyPack\\Sounds\\anti_magic_shell.ogg"] = true }
        local realPlay, realVoice, realAddOns = env.PlaySoundFile, env.C_VoiceChat, env.C_AddOns
        env.PlaySoundFile = function(path) if files[path] then played = path return true end end
        env.C_VoiceChat = setmetatable({ SpeakText = function(_, text) said = text end }, { __index = NOTHING })
        env.C_AddOns = setmetatable({ GetNumAddOns = function() return 2 end,
            GetAddOnInfo = function(i) return i == 2 and "MyPack" or "Other" end,
            GetAddOnMetadata = function(i, field) if i == 2 and field == "X-SmartReminders-VoicePack" then return "My Voice" end end },
            { __index = realAddOns })
        Reminders.Speak("Anti-Magic Shell!")
        Check(said == "Anti-Magic Shell!" and not played, "without a pack callouts use text to speech")
        for i = 1, 20 do
            local name, value = debug.getupvalue(Reminders.VoicePacks, i)
            if name == "packs" and value then debug.setupvalue(Reminders.VoicePacks, i, nil) end
        end
        local values, order = Reminders.VoicePacks()
        Check(values.MyPack == "My Voice" and #order == 3 and order[1] == "", "an addon that calls itself a voice pack is offered")
        Check(order[2] == RS.Get("voicePack") and values[order[2]]:find("Needs"), "Naowh's voice is the default, and says what it needs")
        RS.Set("voicePack", "MyPack")
        said = nil
        Reminders.Speak("Anti-Magic Shell!")
        Check(played and not said, "a line the pack has is played")
        played = nil
        Reminders.Speak("Icebound Fortitude")
        Check(said == "Icebound Fortitude" and not played, "one it lacks is still spoken")
        RS.Set("voicePack", nil)

        local LSM = LibStub("LibSharedMedia-3.0")
        local realTable = LSM.HashTable
        LSM.HashTable = function() return { ["|cff0091edTankHit -Naowh|r"] = "TankHit.ogg", ["TankHit"] = "Other.ogg",
            ["|cff0091edStop Cast -Naowh|r"] = "StopCast.ogg", ["|cff0091edExternal -Naowh|r"] = "External.ogg",
            ["|cff0091edDispell -Naowh|r"] = "Dispell.ogg" } end
        files = { ["TankHit.ogg"] = true, ["StopCast.ogg"] = true, ["External.ogg"] = true,
            ["Dispell.ogg"] = true }
        for i = 1, 20 do
            local name, value = debug.getupvalue(Reminders.HasNaowhSounds, i)
            if name == "NaowhSounds" then
                for j = 1, 20 do
                    if debug.getupvalue(value, j) == "naowh" then debug.setupvalue(value, j, nil) end
                end
            end
        end
        for i = 1, 20 do
            if debug.getupvalue(ns.UI.SoundPathFor, i) == "soundPaths" then debug.setupvalue(ns.UI.SoundPathFor, i, nil) end
        end
        values, order = Reminders.VoicePacks()
        Check(values[order[2]] == "Naowh", "with its sounds registered Naowh's voice is ready")
        for text, file in pairs({ ["Tank Hit"] = "TankHit.ogg", ["stop cast!"] = "StopCast.ogg",
            Dispel = "Dispell.ogg",
            [RS.Default("voiceNone")] = "External.ogg" }) do
            played, said = nil, nil
            Reminders.Speak(text)
            Check(played == file and not said, "Naowh's voice says " .. text)
        end
        played, said = nil, nil
        Reminders.Speak("Icebound Fortitude")
        Check(said == "Icebound Fortitude" and not played, "and leaves a defensive's name to text to speech")
        local realSounds, tankHit = Reminders.SOUNDS, "sm:|cff0091edTankHit -Naowh|r"
        Reminders.SOUNDS = { [1] = "TankHit", [2] = "Soak" }
        Reminders.DBM_TO_BIGWIGS[3] = 1
        Check(Reminders.NaowhPick(1) == tankHit and Reminders.NaowhPick(3) == tankHit, "a picked call is found under either boss mod's ID")
        Check(Reminders.NaowhPick(2) == nil and Reminders.NaowhPick(4) == nil, "one without a recording or a pick has none")
        local field = Reminders.EditSeveral.Sound({ other = "Other" }, { "other" }, function(alert, v) alert.sound = v end)
        local alert = { sound = "other" }
        field.Set(alert, "_picks", 4)
        Check(field.order[1] == "_picks" and alert.sound == "other", "Naowh's Picks leaves an ability without one as it was")
        field.Set(alert, "_picks", 1)
        Check(alert.sound == tankHit, "and gives the others their call")
        field.Set(alert, "other", 1)
        Check(alert.sound == "other", "picking one sound still works")
        Reminders.SOUNDS, Reminders.DBM_TO_BIGWIGS[3] = realSounds, nil
        local unpicked, untanked = {}, {}
        for _, dungeon in pairs(Reminders.TRASH) do
            for _, mob in pairs(dungeon.mobs) do
                for _, spell in ipairs(mob.spells) do
                    if spell.name and not realSounds[spell.spellID] then unpicked[#unpicked + 1] = spell.name end
                end
            end
        end
        for sid in pairs(Reminders.TANK_HITS) do
            if realSounds[sid] and realSounds[sid] ~= "TankHit" then untanked[#untanked + 1] = sid end
        end
        Check(#unpicked == 0 and #untanked == 0, "every trash cast has a pick, and every tank hit says so: "
            .. table.concat(unpicked, ", ") .. table.concat(untanked, ", "))
        LSM.HashTable = realTable
        env.PlaySoundFile, env.C_VoiceChat, env.C_AddOns = realPlay, realVoice, realAddOns
    end
    TestVoice()

    local function TestAppearance()
        local Look, db, tables = Reminders.Appearance, ns.DB(), ns.ProfileTable
        local first = ns.ActiveProfileName()
        RS.Set("trashIconSize", 30)
        RS.Set("leadTime", 4)
        Look.Save("Big")
        Check(RS.Get("appearance") == "Big" and RS.Get("trashIconSize") == 30, "saving a look keeps what is on screen")
        RS.Set("trashIconSize", 50)
        RS.Set("castBarPos", { point = "TOP", relPoint = "TOP", x = 1, y = 2 })
        RS.Set("leadTime", 5)
        Check(db.trashIconSize == 30 and db.castBarPos == nil and db.leadTime == 5, "changes to it go to the look, all else to the profile")
        local others, default = env.NaowhSmartRemindersDB.charActive, env.NaowhSmartRemindersDB.defaultProfile
        others["Alt-Realm"] = first
        ns.CreateProfile("Second")
        Flush()
        Check(ns.ActiveProfileName() == "Second" and others["Alt-Realm"] == first
            and env.NaowhSmartRemindersDB.defaultProfile == default, "a new profile moves only the character making it")
        others["Alt-Realm"] = nil
        Check(RS.Get("trashIconSize") == 24, "a new profile has its own look")
        RS.Set("appearance", "Big")
        Check(RS.Get("trashIconSize") == 50 and RS.Get("castBarPos").y == 2 and RS.Get("leadTime") == 3,
            "until it uses the saved one, and then only the look is shared")
        local shared = ns.Profiles.Collect(tables("Second")).settings.tankReminder
        Check(shared.trashIconSize == 50 and shared.appearance == nil, "a shared profile string carries the look, not the link")
        Look.Delete("Big")
        Flush()
        Check(RS.Get("trashIconSize") == 50 and not Look.Exists("Big"), "deleting a look leaves it with its profiles")
        db = tables(first).tankReminder
        Check(db.trashIconSize == 50 and db.appearance == nil, "in every profile that used it")
        RS.Set("appearance", "Gone")
        Check(RS.Get("trashIconSize") == 50, "a link to a look that is gone falls back to the profile's own")
        ns.SwitchProfile(first)
        ns.DeleteProfile("Second")
        Flush()
        RS.Set("trashIconSize", nil)
        RS.Set("leadTime", nil)
        RS.Set("castBarPos", nil)
    end
    TestAppearance()

    local function TestEditSeveral()
        local Edit, real = Reminders.EditSeveral, nil
        local function Pick(label, value) BossPage.Cfg(label).setValue(value) end
        local function Press(label)
            local parent = Text(label):GetParent()
            parent._onClick()
            Flush()
        end
        local function Trash()
            local n, on, warn = 0, 0, 0
            for _, rule in pairs(I.Rules(false) or {}) do
                if rule.trigger.type == "exboss" then
                    n = n + 1
                    if rule.enabled ~= false then on = on + 1 end
                    if rule.trigger.timeleft == 12 then warn = warn + 1 end
                end
            end
            return n, on, warn
        end
        for uid, rule in pairs(I.Rules(true)) do if rule.trigger.type == "exboss" then I.Rules(true)[uid] = nil end end
        ns.OpenOptionsWindow("Trash & Debuffs > Trash")
        Flush()
        BossPage.Dungeon("Thraegar's Stand")
        local inDungeon = 0
        for _, d in ipairs(I.Catalogue()) do if d.id == 3062 then inDungeon = #d.abilities end end
        Press("Edit Several")
        Press("Apply")
        Check(Text("Pick something to change first.") and Trash() == 0, "with nothing picked nothing is saved")
        Pick("Which", "new")
        local realHas, realPick = Reminders.HasNaowhSounds, Reminders.NaowhPick
        Reminders.HasNaowhSounds, Reminders.NaowhPick = function() return true end, function(sid) return "pick" .. sid end
        Press("Close")
        Press("Edit Several")
        Pick("Which", "new")
        Pick("Sound", "_picks")
        Press("Apply")
        local wrong = 0
        for _, rule in pairs(I.Rules(false)) do
            if rule.trigger.type == "exboss" and rule.display.sound ~= "pick" .. rule.trigger.spellID then wrong = wrong + 1 end
        end
        Check(Trash() > 3 and wrong == 0, "Naowh's Picks gives every trash alert its own sound")
        Pick("Which", "all")
        Reminders.NaowhPick = function(sid) return "again" .. sid end
        Press("Apply")
        local _, first = next(I.Rules(false))
        Check(first.display.sound == "again" .. first.trigger.spellID, "ones already set up too")
        Press("Undo")
        for uid, rule in pairs(I.Rules(true)) do if rule.trigger.type == "exboss" then I.Rules(true)[uid] = nil end end
        Reminders.HasNaowhSounds, Reminders.NaowhPick = realHas, realPick
        Press("Close")
        Press("Edit Several")
        Pick("Which", "new")
        Pick("Warning Time", 12)
        Check(Trash() == 0, "nothing is saved before Apply")
        Press("Apply")
        local n, on, warn = Trash()
        Check(inDungeon > 3 and n == inDungeon and on == 0 and warn == n,
            "it can set up every ability of a dungeon at once, without switching them on")
        Press("Undo")
        Check(Trash() == 0, "and undo it")
        Press("Apply")
        Pick("Warning Time", "_leave")
        Pick("Where", "all")
        Pick("Which", "all")
        Pick("Enabled", false)
        Press("Apply")
        n, on, warn = Trash()
        Check(n == inDungeon and on == 0 and warn == n, "a field left alone keeps its value")
        local _, one = next(I.Rules(false))
        one.enabled = true
        Pick("Which", "off")
        Pick("Enabled", true)
        Pick("Warning Time", 20)
        Press("Apply")
        n, on, warn = Trash()
        Check(on == n and warn == 1, "it can change only the ones that are off")
        for uid, rule in pairs(I.Rules(true)) do if rule.trigger.type == "exboss" then I.Rules(true)[uid] = nil end end
        Press("Close")

        local realTimeline = Reminders.TIMELINE[3001]
        Reminders.TIMELINE[3001] = { normal = { { spellID = 1111, durations = { 5 } } } }
        ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
        Flush()
        local function Saved() return ((ns.DB().abilityBindings or {})[tostring(ns.CurrentSpec())] or {})["3001"] end
        real = Saved() and env.CopyTable(Saved())
        if Saved() then env.wipe(Saved()) end
        Press("Edit Several")
        Reminders.HasNaowhSounds, Reminders.NaowhPick = function() return true end, function(sid) return "pick" .. sid end
        Press("Close")
        Press("Edit Several")
        Pick("Sound", "_picks")
        Press("Apply")
        Check(Saved()[1111].sound == "pick1111", "and every boss ability")
        Press("Undo")
        Reminders.TIMELINE[3001].normal[2] = { spellID = 2222, durations = { 9 }, listed = false }
        Reminders.TIMELINE[3001].normal[3] = { spellID = 3333, durations = { 12 }, listed = false }
        Reminders.TIMELINE[3001].normal[4] = { spellID = 4444, durations = { 15 }, listed = false }
        Saved()[4444], Saved()[5555] = { removed = true }, { enabled = false }
        Reminders.NaowhPick = function(sid) return sid ~= 3333 and "pick" .. sid or nil end
        Pick("Sound", "_leave")
        Pick("Which", "sounds")
        Check(Saved()[2222] == nil, "looking at what is not added yet adds nothing")
        Press("Apply")
        local added = Saved()[2222]
        Check(added and added.enabled and added.mode == "sound" and added.sound == "pick2222",
            "abilities not on the boss can be added as sound only, with Naowh's call")
        Check(Saved()[1111] == nil and Saved()[3333] == nil and Saved()[4444].removed and not Saved()[4444].enabled,
            "leaving alone the ones already there, without a call, or removed")
        Press("Undo")
        Check(Saved()[2222] == nil, "and undo takes them off again")
        Pick("Healer Reminder", true)
        Press("Apply")
        Check(Saved()[2222].healerReminder and not Saved()[5555].healerReminder, "changes go only to the ones it adds")
        Press("Undo")
        Saved()[4444], Saved()[5555] = nil, nil
        Pick("Healer Reminder", "_leave")
        Pick("Which", "all")
        Pick("Sound Only", true)
        Press("Apply")
        Check(Saved()[1111].mode == "sound", "Sound Only can be set on many")
        Press("Undo")
        Pick("Sound Only", "_leave")
        Pick("Countdown", "voice")
        Press("Apply")
        Check(Saved()[1111].countdown == "voice", "and so can the countdown")
        Press("Undo")
        for i = 2, 4 do Reminders.TIMELINE[3001].normal[i] = nil end
        do
            local Abilities, boss = Reminders.Bosses.Abilities, { encounterID = 3999, abilities = {
                { title = "Spell 7001", spellID = 70010 }, { title = "Spell 7002", spellID = 70020 }, { title = "Else", spellID = 5 } } }
            local realName = env.C_Spell.GetSpellName
            env.C_Spell.GetSpellName = function(sid) return "Spell " .. sid end
            Reminders.TIMELINE[3999] = { normal = { { spellID = 7001 }, { spellID = 7002 }, { spellID = 70020 } } }
            local function IDs()
                local ids = {}
                for _, a in ipairs(Abilities(boss)) do ids[#ids + 1] = a.spellID end
                return table.concat(ids, " ")
            end
            Check(IDs() == "7001 70020 7002 5", "an ability is listed under the ID it is timed by, or both when both are")
            local bySpec = ns.DB().abilityBindings[tostring(ns.CurrentSpec())]
            bySpec["3999"] = { [70010] = { enabled = true }, [88] = { enabled = true },
                [89] = { removed = true }, [90] = { enabled = true, mode = "custom" } }
            Check(IDs() == "7001 70020 7002 5 88 70010", "anything saved for the boss is listed, unless it was removed")
            bySpec["3999"], Reminders.TIMELINE[3999] = nil, nil
            env.C_Spell.GetSpellName = realName
        end
        Reminders.HasNaowhSounds, Reminders.NaowhPick = realHas, realPick
        Press("Close")
        Press("Edit Several")
        Pick("Warning Time", 7)
        Pick("Sound", "voice:move-out")
        Press("Apply")
        Check(Saved()[1111].sound == "voice:move-out", "Edit Several gives boss abilities a sound")
        Check(Saved()[1111].leadTime == 7 and Saved()[1111].enabled == true, "a boss ability our data lists can be changed too")
        Pick("Warning Time", "_default")
        Pick("Call for an External", false)
        Pick("Sound", "_default")
        Press("Apply")
        Check(Saved()[1111].sound == nil and Saved()[1111].leadTime == nil and Saved()[1111].external == false, "and put back to the usual setting")
        Press("Undo")
        Check(Saved()[1111].leadTime == 7 and Saved()[1111].external == nil, "undo brings back the last state")
        Press("Close")
        env.wipe(Saved())
        for sid, binding in pairs(real or {}) do Saved()[sid] = binding end
        Reminders.TIMELINE[3001] = realTimeline
    end
    TestEditSeveral()
end

do
    local function TestAuras()
        local Reminders = ns.Reminders
        local realCall, realHas, saved = Reminders.NaowhCall, Reminders.HasNaowhSounds, I.Rules(true)
        local kind, map, realSound = instance[2], instance[8], ns.UI.SoundPathFor
        ns.DB().integrationRules[tostring(ns.CurrentSpec())] = {}
        local function Find(sid)
            for uid, rule in pairs(I.Rules(true)) do if rule.trigger.spellID == sid then return rule, uid end end
        end
        local function Registered(sid)
            local n, units = 0, {}
            for _, sound in pairs(auraSounds) do
                if sound.info.spellID == sid then n = n + 1; units[sound.info.unitToken] = true end
            end
            return n, units
        end
        local function Toggle(sid)
            BossPage.Lane(sid).toggle._set(true)
            Flush()
        end
        local function Rows(sid)
            local rows = {}
            for _, f in ipairs(frames) do
                if f.ability and f.toggle and f:IsShown() and f.ability.spellID == sid then rows[#rows + 1] = f end
            end
            return rows
        end

        local seen, bad, dungeons = {}, {}, 0
        for _, dungeon in pairs(Reminders.AURAS) do
            dungeons = dungeons + 1
            for _, aura in ipairs(dungeon.auras) do
                local rule = { name = aura.name, trigger = { type = "auraSound", spellID = aura.spellID, mapID = 1,
                    auraEvent = "Added", target = aura.on }, display = { type = "icon", text = "", sound = "x", dur = 3 } }
                if seen[aura.spellID] or not I.Valid(rule) or not aura.call or not aura.by then
                    bad[#bad + 1] = aura.spellID
                end
                seen[aura.spellID] = true
            end
        end
        Check(dungeons == 8 and #bad == 0, "every Season 3 dungeon lists auras, each once: " .. table.concat(bad, ", "))
        Check(not I.Valid({ name = "x", trigger = { type = "auraSound", spellID = 1, mapID = 1, auraEvent = "Added",
            target = "raid" }, display = { type = "icon", text = "", sound = "x", dur = 3 } }), "an unknown unit is refused")

        ns.UI.SoundPathFor = function(key) return key ~= "none" and key or nil end
        Reminders.NaowhCall = function(word) return "call:" .. word end
        ns.OpenOptionsWindow("Trash & Debuffs > Debuffs")
        Flush()
        BossPage.Dungeon("Iron Docks")
        local wolf = BossPage.Lane(178139)
        Check(wolf.mob.text == "Ravenous Wolf" and not wolf.on and Starting("0 of ") and not next(I.Rules(true)),
            "Debuffs lists a dungeon's auras with who casts them, and saves nothing by looking")
        instance[2], instance[8] = "party", 1195
        Toggle(178139)
        local rule = Find(178139)
        Check(rule and rule.enabled and rule.trigger.mapID == 1195 and rule.trigger.target == "player"
            and rule.trigger.auraEvent == "Added" and rule.display.sound == "call:Fixate", "switching one on uses its own call")
        wolf = BossPage.Lane(178139)
        Check(Registered(178139) == 1 and wolf.says.text == "call:Fixate" and wolf.warn.text == "You"
            and wolf.fill:IsShown() and Text("Plays when it lands on you"), "registers it with the game and shows what it plays")
        BossPage.Pick("When", "Removed")
        BossPage.Pick("Unit", "party")
        rule = Find(178139)
        Check(rule.trigger.auraEvent == "Removed" and rule.trigger.target == "party" and rule.enabled
            and Text("Plays when it leaves a party member"), "its settings save as they change")
        BossPage.Pick("Sound", "voice:stoneform-ready")
        Check(Find(178139).display.sound == "call:Fixate", "a racial's voice is refused for a party member")
        BossPage.Pick("When", "Added")
        BossPage.Pick("Unit", "player")
        Toggle(1322584)
        local n, units = Registered(1322584)
        Check(n == 5 and units.boss1 and units.boss5, "a buff on a boss listens to every boss")
        Toggle(1336497)
        n, units = Registered(1336497)
        Check(n == 40 and units.nameplate1 and units.nameplate40, "one on any enemy listens to every nameplate")
        Check(I.auraStatus:find("^3 "), "the count is of alerts, not of units")
        instance[8] = 2811
        I.Refresh()
        Check(Registered(1336497) == 0 and Registered(178139) == 0, "none of them listen in another dungeon")

        Reminders.NaowhCall = function() end
        Toggle(1321957)
        Check(not Find(1321957) and BossPage.Lane(1321957).fill:IsShown(),
            "without Naowh's sounds it asks for a sound before it goes on")
        BossPage.Pick("Sound", "x")
        Check(Find(1321957) and Find(1321957).enabled == false, "picking one saves it, still off")
        Toggle(1321957)
        Check(Find(1321957).enabled, "and then it goes on")
        BossPage.Press("Edit Name and Spell")
        Check(Field("Aura Spell ID").text == "1321957", "the editor opens on the alert")
        for _, f in ipairs(frames) do
            if f._cfg and f._cfg.text == "Dungeon" and f._cfg.values.other and f:IsShown() then
                f._cfg.setValue(2811)
                break
            end
        end
        BossPage.Press("Save")
        Check(Text("Magisters' Terrace") and BossPage.Lane(1321957).fill:IsShown(), "saving one shows its dungeon")
        BossPage.Press("Remove")
        for _, f in ipairs(frames) do
            if f._onClick and f.label and f.label.text == "Remove" and f:IsShown()
                and f.parent ~= Text("Hear It"):GetParent().parent then wolf = f end
        end
        wolf._onClick()
        Flush()
        Check(not Find(1321957) and #Rows(1321957) == 0, "Remove takes it away")

        I.Rules(true).ix = { name = "Extra", enabled = true, trigger = { type = "auraSound", spellID = 178139,
            mapID = 1195, auraEvent = "Removed", target = "party" },
            display = { type = "icon", text = "", sound = "x", dur = 3 } }
        ns.OpenOptionsWindow("Trash & Debuffs > Debuffs")
        Flush()
        BossPage.Dungeon("Iron Docks")
        local rows = Rows(178139)
        Check(#rows == 2 and rows[1].ability.uid ~= rows[2].ability.uid and rows[2].warn.text == "Party",
            "a second alert for a listed aura shows too, each once")
        I.Rules(true).iy = { name = "Old", enabled = true, trigger = { type = "auraSound", spellID = 1331323,
            mapID = 0, auraEvent = "Added", target = "player" },
            display = { type = "icon", text = "", sound = "x", dur = 3 } }
        ns.OpenOptionsWindow("Trash & Debuffs > Debuffs")
        Flush()
        Check(#Rows(1331323) == 1 and not Rows(1331323)[1].on,
            "an alert for every dungeon is not mixed into one dungeon's list")
        BossPage.Dungeon("Saved for Other Instances")
        Check(#Rows(1331323) == 1 and Rows(1331323)[1].mob.text == "Every Dungeon or Raid" and #Rows(178139) == 0,
            "it has a list of its own")

        env.wipe(I.Rules(true))
        Reminders.NaowhCall, Reminders.HasNaowhSounds = function(word) return "call:" .. word end, function() return true end
        ns.OpenOptionsWindow("Trash & Debuffs > Debuffs")
        Flush()
        Check(not Text("Saved for Other Instances"), "that list goes with its last alert")
        BossPage.Dungeon("The Stonecore")
        Text("Edit Several"):GetParent()._onClick()
        Flush()
        Text("Which"):GetParent()._cfg.setValue("new")
        BossPage.Cfg("Sound").setValue("_picks")
        Text("Apply"):GetParent()._onClick()
        Flush()
        local made, wrong = 0, 0
        for _, r in pairs(I.Rules(true)) do
            made = made + 1
            if r.trigger.type ~= "auraSound" or r.trigger.mapID ~= 725 or not r.display.sound:find("^call:") then wrong = wrong + 1 end
        end
        Check(made == #Reminders.AURAS[725].auras and wrong == 0, "Edit Several can switch on a whole dungeon's auras")
        Text("Close"):GetParent()._onClick()
        ns.DB().integrationRules[tostring(ns.CurrentSpec())] = saved
        Reminders.NaowhCall, Reminders.HasNaowhSounds = realCall, realHas
        instance[2], instance[8] = kind, map
        ns.UI.SoundPathFor = realSound
        I.Refresh()
    end
    TestAuras()
end

do
    local function TestAbilityColors()
        local Reminders, real, given, asked, game = ns.Reminders, {}, {}, 0, {}
        for _, key in ipairs({ "Enum", "C_EncounterEvents", "C_EncounterTimeline", "Constants" }) do real[key] = env[key] end
        local realFill, realText, realPlates = methods.SetStatusBarColor, methods.SetTextColor, env.GetRaidTargetIndex
        local db, spec, place, map = ns.DB(), tostring(ns.CurrentSpec()), instance[2], instance[8]
        local bindings, rules = db.abilityBindings, db.integrationRules
        env.Enum = setmetatable({
            EncounterEventColorTrigger = { TextWarning = 0, TimelineEvent = 1, TimelineEventHighlight = 2 },
            EncounterEventIconmask = { MagicEffect = 8, DiseaseEffect = 16, CurseEffect = 32, PoisonEffect = 64,
                TankRole = 128, HealerRole = 256 },
        }, { __index = real.Enum })
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        local list = { { 1332768, 0 }, { 1335086, 128 }, { 265910, 0 }, { 9101, 8 }, { 9102, 256 }, { 9103, 0 }, { 1335079, 256 } }
        for i = #list + 1, 150 do list[i] = { 20000 + i, 0 } end
        env.C_EncounterEvents = {
            GetEventList = function()
                asked = asked + 1
                local ids = {}
                for i in ipairs(list) do ids[i] = i end
                return ids
            end,
            GetEventInfo = function(id) return { spellID = list[id][1], icons = list[id][2] } end,
            SetEventColor = function(id, trigger, color)
                given[id] = given[id] or {}
                given[id][trigger] = color
            end,
        }
        env.C_EncounterTimeline = {
            GetEventState = function() return 0 end, IsEventBlocked = function() return false end,
            GetEventTimeRemaining = function(id) return game[id] and 10 end,
            GetEventInfo = function(id) return game[id] end, GetEventList = function() return {} end,
            GetEventColor = function(id, trigger) return given[id][trigger] end, SetEventIconTextures = function() end,
        }
        env.GetRaidTargetIndex = function() end
        function methods:SetStatusBarColor(r) self.red = r end
        function methods:SetTextColor(r) self.red = r end
        local function Red(kind) return RS.Get("ability" .. kind .. "Color").r end
        local function Is(id, kind) return given[id] and given[id][1] and given[id][1].r == Red(kind) end
        local function Bar(name)
            for _, f in ipairs(frames) do
                if f.text == name and f:IsShown() and f.parent and f.parent.parent and f.parent.parent.fill then
                    return f.parent.parent
                end
            end
        end

        db.abilityBindings, db.integrationRules = {}, {}
        instance[2], instance[8] = "party", 3062
        ns.Apply()
        Flush()
        Check(asked == 0 and Reminders.AbilityColor(9101) == nil and Reminders.EventColor(1) == nil,
            "ability colors are off by default and ask the game nothing")
        RS.Set("abilityColors", true)
        Flush()
        Check(Is(1, "Player") and Is(7, "Group"), "an ability's color follows the call picked for it")
        Check(Is(2, "Tank") and Is(3, "Tank"), "the game's tank mark and our tank hits come first")
        Check(Is(4, "Stop") and Is(5, "Group") and Is(6, "Other"), "without a call the game's other marks decide")
        Check(Is(150, "Other") and given[1][0] == given[1][1] and given[1][2] == given[1][1],
            "every event has one, for the game's timeline, its last seconds and its warnings")
        Check(Reminders.AbilityColor(9101).r == Red("Stop"), "an ability known only by the game's mark has it elsewhere too")

        RS.Set("bossBars", true)
        RS.Set("bossTrack", true)
        game[1] = { id = 1, source = 0, spellName = "Roll", iconFileID = 5, duration = 10 }
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", game[1])
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnUpdate
            if fn and f:IsShown() and debug.getinfo(fn, "S").source:find("BossBars") then fn(f, 1) end
        end
        local bar, icon = Bar("Roll"), nil
        for _, f in ipairs(frames) do if f.border and f.name and f.name.text == "Roll" and f.roles and not f.fill then icon = f end end
        Check(bar and bar.fill.red == Red("Player") and icon and icon.name.red == Red("Player") and icon.border.pixels == 2,
            "a boss's timers and timeline icons wear them")
        given[1][1] = { r = 0.123, g = 0, b = 0 }
        Fire("ENCOUNTER_TIMELINE_EVENT_COLOR_CHANGED", 1)
        Check(icon.name.red == 0.123 and bar.color.r == 0.123, "and follow a change to it")
        RS.Set("trashBars", true)
        Reminders.TrashBars.Set("nameplate1", { spellID = 1335086, cd = 10 }, clock + 9)
        Check(Bar("Sample 1335086").fill.red == Red("Tank"), "so do trash timers")

        local realTimer = env.C_Timer.NewTimer
        env.C_Timer.NewTimer = function(_, fn)
            fn()
            return { Cancel = function() end }
        end
        RS.Set("countdown", "screen")
        Reminders.Countdown.Start("test", 1335079, nil, 3, 3)
        Check(Text("Sample 1335079").red == Red("Group"), "and the countdown's names")
        Reminders.Countdown.StopAll()
        env.C_Timer.NewTimer = realTimer
        RS.Set("countdown", nil)

        db.integrationRules[spec] = { r1 = { name = "x", trigger = { type = "exboss", spellID = 1335086, mapID = 3062,
            timeleft = 5 }, display = { type = "icon", text = "", dur = 3 }, abilityType = "adds" } }
        db.abilityBindings[spec] = { ["1"] = { [9103] = { enabled = true, abilityType = "move" },
            [9102] = { enabled = true, abilityType = "nonsense" } } }
        Reminders.RefreshAbilityColors()
        Flush()
        Check(Is(6, "Move") and Is(2, "Adds"), "a type picked for one ability wins")
        Check(Is(5, "Group"), "and one we do not know is ignored")
        Check(ns.ValidIntegrationRule(db.integrationRules[spec].r1), "a trash alert can carry it in a pack")
        db.integrationRules[spec].r1.abilityType = {}
        Check(not ns.ValidIntegrationRule(db.integrationRules[spec].r1), "but only as a word")
        local values, order = Reminders.AbilityTypeChoices(1332768)
        Check(#order == 8 and values.auto == "Automatic (On a Player)", "the picker says what Automatic comes to")

        RS.Set("abilityTankColor", { r = 0.5, g = 0, b = 0 })
        RS.Set("abilityTankColor", { r = 0.6, g = 0, b = 0 })
        local before = asked
        Flush()
        Check(given[3][1].r == 0.6 and asked == before + 1, "dragging a color tells the game once")
        RS.Set("abilityTankColor", nil)
        RS.Set("abilityColors", false)
        Flush()
        Check(given[1][0] == nil and given[1][1] == nil and given[150][2] == nil, "turning them off gives every color back")
        Check(Bar("Sample 1335086").fill.red == RS.Get("trashBarColor").r and bar.fill.red == RS.Get("bossBarColor").r,
            "and the timers have their own again")
        before = asked
        ns.Apply()
        Flush()
        Check(asked == before, "and nothing is asked again")
        RS.Set("abilityColors", true)
        Flush()
        db.abilityBindings[spec]["1"][9103].abilityType = "stop"
        ns.Apply()
        Flush()
        Check(Is(6, "Stop"), "a profile or spec change sorts them again")
        ns.ShowUnlockMode()
        local shown = {}
        for _, f in ipairs(frames) do
            if f.name and f.name.text == "Sample 133" and (f.roles or f.fill and f:IsShown()) then
                shown[#shown + 1] = f.fill and f.fill.red or f.name.red
            end
        end
        table.sort(shown)
        Check(#shown == 3 and shown[1] == RS.Get("trashBarReadyColor").r and shown[2] == Red("Tank")
            and shown[3] == Red("Tank"), "the HUD Editor previews them, and a trash cast that is ready stays marked")
        ns.HideUnlockMode()
        RS.Set("abilityColors", false)
        Flush()

        db.integrationRules[spec] = nil
        ns.OpenOptionsWindow("Trash & Debuffs > Trash")
        Flush()
        BossPage.Dungeon("Thraegar's Stand")
        BossPage.Tab("text")
        BossPage.Pick("Color", "adds")
        local _, saved = next(db.integrationRules[spec] or {})
        Check(saved and saved.abilityType == "adds", "a trash alert's settings save the type")
        Check(BossPage.Cfg("Color").getValue() == "adds", "and show it again")
        BossPage.Tab("call")
        Text("Edit Several"):GetParent()._onClick()
        Flush()
        Text("Color"):GetParent()._cfg.setValue("auto")
        Text("Apply"):GetParent()._onClick()
        Flush()
        _, saved = next(db.integrationRules[spec])
        Check(saved and saved.abilityType == nil, "Edit Several can put it back to Automatic")
        Text("Close"):GetParent()._onClick()

        for _, key in ipairs({ "bossBars", "bossTrack", "trashBars" }) do RS.Set(key, false) end
        for key, value in pairs(real) do env[key] = value end
        methods.SetStatusBarColor, methods.SetTextColor, env.GetRaidTargetIndex = realFill, realText, realPlates
        db.abilityBindings, db.integrationRules = bindings, rules
        instance[2], instance[8] = place, map
        ns.Apply()
        Flush()
    end
    TestAbilityColors()
end

do
    local function TestAbilityText()
        local Reminders = ns.Reminders
        local I, Call, RaidDisplay = Reminders.Integrations, Reminders.Timeline.Call, Reminders.RaidDisplay
        local db, spec = ns.DB(), tostring(ns.CurrentSpec())
        local bindings, rules, timeline = db.abilityBindings, db.integrationRules, Reminders.TIMELINE[3001]
        local realTimer, realFire, realShow = env.C_Timer.NewTimer, Reminders.Alert.Fire, RaidDisplay.Show
        local lasts, seen, called = {}, {}, true
        env.C_Timer.NewTimer = function(seconds, fn)
            lasts[#lasts + 1] = { seconds = seconds, fn = fn }
            return { Cancel = function() end }
        end
        Reminders.Alert.Fire = function() return called end
        RS.Set("lingerSec", 3)
        RS.Set("abilityColors", true)
        local binding = { enabled = true, text = "Hide {spell:8888}", abilityType = "tank" }
        db.abilityBindings = { [spec] = { ["3001"] = { [1111] = binding } } }
        lasts = {}
        Check(Call("timeline", 1111, binding, 6) == true, "an ability with text still makes its call")
        local line = Text("Hide |T8888:16|tSample 8888")
        Check(line and lasts[1].seconds == 6, "and shows its text until it lands")
        lasts[1].fn()
        Check(not Text("Hide |T8888:16|tSample 8888"), "then clears it")
        RaidDisplay.Show = function(entry) seen[#seen + 1] = entry.display end
        Call("bossmod", 1111, binding)
        Call("timeline", 1111, binding, -4)
        Check(seen[1].dur == 3 and seen[2].dur == 3,
            "one that has landed, or has no timer, stays for the Display Duration")
        Check(seen[1].color == RS.Get("abilityTankColor"), "the text takes the ability's color")
        called = false
        Check(Call("test", 1111, binding, 3) == true, "it shows with no defensive to call")
        binding.mode, binding.sound = "sound", nil
        RS.Set("soundKey", "none")
        Check(Call("test", 1111, binding, 3) == true and #seen == 4, "and on a sound only ability without a sound")
        binding.text = nil
        Check(not Call("test", 1111, binding, 3) and #seen == 4, "an ability without text shows none")
        binding.text = "Off"
        RS.Set("enabled", false)
        Check(not Call("test", 1111, binding, 3) and #seen == 4, "nor does any with Smart Reminders off")
        RS.Set("enabled", true)

        local function Type(label, value)
            local title = Text(label)
            for _, f in ipairs(frames) do
                if f.kind == "EditBox" and f.parent == title.parent and f:IsShown() and f._label == label then
                    f:SetText(value)
                    f.scripts.OnTextChanged(f)
                    return f
                end
            end
        end
        local function Press(label)
            Text(label):GetParent()._onClick()
            Flush()
        end
        local function Pick(label, value) BossPage.Cfg(label).setValue(value) end
        local realTip = ns.Tooltip
        ns.Tooltip = function(f, label, ...)
            f._label = label
            return realTip(f, label, ...)
        end
        db.abilityBindings = nil
        Reminders.TIMELINE[3001] = { normal = { { spellID = 1111, durations = { 5 } } } }
        ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
        Flush()
        local function Saved() return db.abilityBindings[spec]["3001"][1111] end
        BossPage.Tab("text")
        BossPage.Type("On-Screen Text", " Soak ")
        Check(Saved().text == "Soak" and Saved().countdownText == nil and Text("Soak"),
            "an ability's settings have a box for it, which saves and previews it")
        BossPage.Type("On-Screen Text", "  ")
        Check(Saved().text == nil, "an empty box means none")
        BossPage.Tab("call")
        Press("Edit Several")
        Pick("On-Screen Text", "name")
        Press("Apply")
        Check(Saved().text == "{spell:1111}", "Edit Several can show every ability's name")
        Pick("On-Screen Text", "none")
        Press("Apply")
        Check(Saved().text == nil, "or take the text off")
        Press("Close")
        ns.Tooltip = realTip

        db.integrationRules = {}
        ns.OpenOptionsWindow("Trash & Debuffs > Trash")
        Flush()
        BossPage.Dungeon("Thraegar's Stand")
        BossPage.Tab("text")
        BossPage.Type("On-Screen Text", " Kick ")
        local _, rule = next(db.integrationRules[spec])
        Check(rule.text == "Kick" and rule.display.text == "", "a trash alert has one too, beside its call")
        ns.UI:RefreshPage(true)
        Flush()
        Check(BossPage.Type("On-Screen Text"):GetText() == "Kick", "and shows it again")
        BossPage.Tab("call")
        seen, rule.display.dur, called = {}, 7, true
        Check(I.Display(rule) and seen[1].text == "Kick" and seen[1].dur == 7, "it shows for the alert's linger")
        Press("Edit Several")
        Pick("On-Screen Text", "name")
        Press("Apply")
        _, rule = next(db.integrationRules[spec])
        Check(rule.text == ("{spell:%d}"):format(rule.trigger.spellID), "Edit Several sets it on trash as well")
        Press("Close")
        Check(ns.ValidIntegrationRule(rule), "a pack can carry it")
        rule.text = ("x"):rep(201)
        Check(not ns.ValidIntegrationRule(rule), "but not an endless one")
        rule.text = 5
        Check(not ns.ValidIntegrationRule(rule), "or a number")

        env.C_Timer.NewTimer, Reminders.Alert.Fire, RaidDisplay.Show = realTimer, realFire, realShow
        db.abilityBindings, db.integrationRules, Reminders.TIMELINE[3001] = bindings, rules, timeline
        RS.Set("abilityColors", false)
        RS.Set("lingerSec", nil)
        ns.Apply()
        Flush()
    end
    TestAbilityText()

    local function TestTrashPage()
        local Reminders = ns.Reminders
        local db, spec = ns.DB(), tostring(ns.CurrentSpec())
        local rules, realPlay, realFire = db.integrationRules, ns.UI.PlaySoundKey, Reminders.Alert.Fire
        local played, fires = {}, 0
        db.integrationRules = {}
        ns.UI.PlaySoundKey = function(key) played[#played + 1] = key end
        Reminders.Alert.Fire = function() fires = fires + 1; return true end
        local function Rules() return db.integrationRules[spec] or {} end
        ns.OpenOptionsWindow("Trash & Debuffs > Trash")
        Flush()
        BossPage.Dungeon("Thraegar's Stand")
        local lanes = {}
        for _, f in ipairs(frames) do if f.ability and f.toggle and f.onSelect and f:IsShown() then lanes[#lanes + 1] = f end end
        local first, second = lanes[1].ability, lanes[2].ability
        Check(#lanes == 13 and lanes[1].fill:IsShown() and not lanes[2].fill:IsShown()
            and Text("This ability is switched off, so nothing is called for it."), "Trash opens on its first ability, off")
        Check(not Text("Remove") and not next(Rules()), "and saves nothing by looking")

        lanes[2].onSelect()
        Flush()
        Check(BossPage.Lane(second.spellID).fill:IsShown() and not BossPage.Lane(first.spellID).fill:IsShown(),
            "clicking a row picks its ability")
        BossPage.Cfg("Warning Time").setValue(9)
        BossPage.Cfg("Warning Time").setValue(11)
        local uid, rule = next(Rules())
        Check(uid and not next(Rules(), uid) and rule.trigger.spellID == second.spellID and rule.trigger.timeleft == 11
            and rule.enabled == false and BossPage.Cfg("Warning Time").getValue() == 11,
            "changing an ability that is off saves one alert for it, still off")
        BossPage.Lane(second.spellID).toggle._set(true)
        Flush()
        Check(rule.enabled and BossPage.Lane(second.spellID).warn.text == "11 s" and Text("Remove")
            and Text("11 seconds before it is ready"), "switching it on keeps what was changed")
        BossPage.Cfg("Warning Time").setValue(4)
        Check(BossPage.Lane(second.spellID).warn.text == "4 s" and Text("4 seconds before it is ready"),
            "the list and the preview follow the slider")
        ns.OpenOptionsWindow("General")
        ns.OpenOptionsWindow("Trash & Debuffs > Trash")
        Flush()
        Check(BossPage.Lane(second.spellID).fill:IsShown(), "the page comes back to the same ability")

        BossPage.Pick("Sound Only", true)
        Check(rule.mode == "sound" and BossPage.Lane(second.spellID).says.text == "Sound Only"
            and Text("Only its sound plays. No defensive is called and nothing shows."), "an ability can be sound only")
        rule.display.sound = "voice:frontal"
        Check(I.Display(rule, 5) ~= nil and played[1] == "voice:frontal" and fires == 0, "which plays its sound and calls nothing")
        Check(ns.ValidIntegrationRule(rule), "a pack can carry it")
        rule.mode = "loud"
        Check(not ns.ValidIntegrationRule(rule), "but no other mode")
        rule.mode = nil
        I.Display(rule, 5)
        Check(fires == 1, "without it the defensive is called")

        local realPrint, said = ns.Print, nil
        ns.Print = function(text) said = text end
        RS.Set("enabled", false)
        BossPage.Press("Test This Call")
        Check(said and said:find("switch Smart Reminders on first") and fires == 1, "Test says so when Smart Reminders is off")
        RS.Set("enabled", true)
        ns.Print = realPrint

        local realConfirm = ns.Confirm
        ns.Confirm = function(_, yes) yes() end
        BossPage.Press("Remove")
        Check(not next(Rules()) and not BossPage.Lane(second.spellID).on, "Remove puts an ability back to how it starts")
        ns.Confirm = realConfirm

        I.Save(nil, { name = "Old Alert", enabled = true, trigger = { type = "exboss", spellID = 424242, mapID = 3062, timeleft = 5 },
            display = { type = "icon", text = "Move", dur = 3 } })
        ns.UI:RefreshPage(true)
        Flush()
        Check(not BossPage.Lane(424242), "an alert for a spell no dungeon lists")
        BossPage.Dungeon("Saved (not in the list)")
        Check(BossPage.Lane(424242) and Text("Old Alert") and BossPage.Lane(424242).says.text == "Move",
            "has a list of its own, and shows its own text")
        local warned
        for _, f in ipairs(frames) do
            if f:IsShown() and type(f.text) == "string" and f.text:find("1 switched-on alerts can't fire", 1, true) then warned = true end
        end
        Check(warned and Text("Can't fire: this cast has no timing"), "and the page says it can't fire")
        local place, map, other = instance[2], instance[8], env.ExBoss
        env.ExBoss = nil
        instance[2], instance[8] = "none", 0
        I.Refresh()
        Check(not I.trashStatus:find("missing"), "outside a dungeon nothing is said about the other addon")
        instance[2], instance[8] = "party", 1762
        I.Save(nil, { name = "Guard", enabled = true, trigger = { type = "exboss", spellID = 7001, mapID = 1762, timeleft = 5 },
            display = { type = "icon", text = "", dur = 3 } })
        Check(I.trashStatus:find("missing"), "in one, an alert only it can time says so")
        env.ExBoss, instance[2], instance[8] = other, place, map
        db.integrationRules, ns.UI.PlaySoundKey, Reminders.Alert.Fire = rules, realPlay, realFire
        I.Refresh()
    end
    TestTrashPage()
end

do
    local function TestTimerNames()
        local Reminders, real, game = ns.Reminders, {}, {}
        local Timeline = Reminders.Timeline
        for _, key in ipairs({ "Enum", "C_EncounterEvents", "C_EncounterTimeline", "Constants",
            "GetSpecializationInfoByID", "BigWigsLoader", "C_NamePlate" }) do
            real[key] = env[key] or false
        end
        local db, spec, role = ns.DB(), tostring(ns.CurrentSpec()), "DAMAGER"
        local bindings, plans, timeline = db.abilityBindings, db.raidReminders, Reminders.TIMELINE[3001]
        local realTimer, waits, place = env.C_Timer.NewTimer, 0, instance[2]
        env.C_Timer.NewTimer = function()
            waits = waits + 1
            return { Cancel = function() end }
        end
        env.Enum = setmetatable({ EncounterEventColorTrigger = { TimelineEvent = 1 },
            EncounterEventIconmask = { MagicEffect = 8, DiseaseEffect = 16, CurseEffect = 32, PoisonEffect = 64,
                TankRole = 128, HealerRole = 256 } },
            { __index = real.Enum })
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        env.GetSpecializationInfoByID = function(id) return id, "Spec", "", 1, role end
        env.C_EncounterEvents = { GetEventList = function() return { 1 } end, SetEventColor = function() end,
            GetEventInfo = function() return { spellID = 9203, icons = 128 } end }
        env.C_EncounterTimeline = {
            GetEventState = function(id) return game[id] and game[id].state end,
            IsEventBlocked = function() return false end,
            GetEventTimeRemaining = function(id) return game[id] and game[id].left end,
            GetEventInfo = function(id) return game[id] and game[id].info end,
            GetEventList = function() return {} end, SetEventIconTextures = function() end,
        }
        local function Event(id, name, length)
            game[id] = { state = 0, left = length, info = { id = id, source = 0, spellName = name, iconFileID = 1,
                duration = length } }
            Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", game[id].info)
        end
        local function Views(elapsed)
            local shown = {}
            for _, f in ipairs(frames) do
                local fn = f.scripts.OnUpdate
                local source = fn and f:IsShown() and debug.getinfo(fn, "S").source or ""
                if source:find("BossBars") or source:find("BossTrack") then fn(f, elapsed or 1) end
            end
            for _, f in ipairs(frames) do
                local parent = f.text and f:IsShown() and f.parent
                while parent and parent:IsShown() do parent = parent.parent end
                if f.text and f:IsShown() and not parent then shown[f.text] = (shown[f.text] or 0) + 1 end
            end
            return shown
        end
        local function Pull()
            game = {}
            Fire("ENCOUNTER_END", 3001, "Boss", 8, 5, 1)
            RS.Set("bossBars", false)
            RS.Set("bossTrack", false)
            RS.Set("bossBars", true)
            RS.Set("bossTrack", true)
            waits = 0
            Fire("ENCOUNTER_START", 3001, "Boss", 8, 5)
            Event(1, "Slam", 5)
            Event(2, "Wave", 9)
            Event(3, "Smash", 13)
            Event(4, "Mystery", 17)
            return Views()
        end

        Reminders.TANK_HITS[9201] = true
        Reminders.TIMELINE[3001] = { [0] = { { spellID = 9201, durations = { 5 } },
            { spellID = 9202, durations = { 9 } },
            { spellID = 9203, durations = { 13 }, listed = false } } }
        local own = {}
        db.abilityBindings, db.raidReminders = { [spec] = { ["3001"] = own } }, nil
        RS.Set("bossTrackSeconds", 30)
        RS.Set("bossBarMax", 6)
        Check(not Timeline.Wanted(9201), "a damage dealer gets no tank abilities unless they ask")
        RS.Set("hideTank", "NONE")
        local shown = Pull()
        Check(shown.Slam == 2 and shown.Wave == 2 and shown.Smash == 2 and shown.Mystery == 2 and waits == 2,
            "both boss displays show everything under the game's names to begin with")
        own[9202] = { enabled = true, countdownText = "Soak" }
        own[9203] = { enabled = false, timer = "hide" }
        shown = Pull()
        Check(shown.Soak == 2 and not shown.Wave, "a short name goes on both")
        Check(not shown.Smash and shown.Mystery == 2, "an ability can be kept off both; one we cannot name stays")
        env.BigWigsLoader = {}
        RS.Set("bossSource", "bigwigs")
        shown = Pull()
        Check(shown.Soak == 2 and not shown.Smash, "the same goes with BigWigs timing the callouts")
        RS.Set("bossSource", "timeline")
        for sid = 9201, 9203 do own[sid] = { enabled = true, timer = "hide" } end
        Pull()
        local data = Reminders.TIMELINE[3001]
        Reminders.TIMELINE[3001] = {}
        shown = Pull()
        Check(shown.Slam == 2 and shown.Wave == 2 and shown.Smash == 2 and shown.Mystery == 2,
            "a reused icon does not stay hidden")
        Reminders.TIMELINE[3001] = data
        own[9201], own[9203] = nil, nil
        own[9202] = { enabled = true, countdownText = "Soak" }

        Pull()
        local late = { info = { id = 6, source = 0, spellName = "Wave", duration = 9 } }
        Check(Timeline.Resolve(late) and late.label == "Wave",
            "a timer seen before we know its ability reads as the game's")
        clock = clock + 100
        Event(6, "Wave", 9)
        Check(Timeline.Resolve(late) and late.label == "Soak", "then takes its short name")
        Check(not Timeline.Resolve(late), "and is settled")
        local realResolve = Timeline.Resolve
        Timeline.Resolve = function(entry)
            entry.label, entry.hidden = "Renamed", false
            return true
        end
        shown = Views()
        Timeline.Resolve = realResolve
        Check(shown.Renamed == 10, "a bar already up changes its name as well")

        local function Upvalue(fn, wanted)
            for i = 1, 20 do
                local name, value = debug.getupvalue(fn, i)
                if name == wanted then return value, i end
            end
        end
        local loadMarks = Upvalue(Reminders.IsTankHit, "LoadMarks")
        env.wipe(Upvalue(loadMarks, "marks"))
        debug.setupvalue(loadMarks, select(2, Upvalue(loadMarks, "marked")), false)
        Check(Timeline.Wanted(9201), "a damage dealer can have them back")
        role = "TANK"
        RS.Set("hideTank", "DAMAGE")
        Check(Timeline.Wanted(9201), "tanks keep their abilities whatever the setting")
        role = "HEALER"
        Check(Timeline.Wanted(9201), "healers do when only damage dealers hide them")
        RS.Set("hideTank", "BOTH")
        Check(not Timeline.Wanted(9201), "or leave them to the tanks too")
        role = "DAMAGER"
        RS.Set("hideTank", "DAMAGE")
        own[9203] = nil
        shown = Pull()
        Check(not shown.Slam and not shown.Smash and shown.Soak == 2 and shown.Mystery == 2 and waits == 1,
            "a damage dealer sees no tank hits, by our list or the game's marks, and gets no call for them")
        clock = clock + 100
        Event(7, "Slam", 5)
        Check(not Views(0).Slam, "not even for a moment")
        own[9201] = { enabled = true }
        shown = Pull()
        Check(not shown.Slam and waits == 2, "one they switched on calls again")
        own[9201].timer = "show"
        shown = Pull()
        Check(shown.Slam == 2, "and can be put back on the timers")
        own[9201] = { enabled = true, abilityType = "move" }
        Check(not Reminders.SkipsTank(9201), "an ability typed as something else is not a tank's")
        own[9201] = nil
        Fire("ENCOUNTER_END", 3001, "Boss", 8, 5, 1)

        db.abilityBindings = nil
        Reminders.TIMELINE[3001] = { normal = { { spellID = 1111, durations = { 5 } } } }
        Reminders.TANK_HITS[1111] = true
        ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
        Flush()
        local function Pick(label, value) BossPage.Cfg(label).setValue(value) end
        local function Press(label)
            Text(label):GetParent()._onClick()
            Flush()
        end
        local function Saved() return db.abilityBindings[spec]["3001"][1111] end
        Check(BossPage.Lane(1111).toggle._get() == false, "a hidden tank ability's switch is off on its boss")
        Press("Edit Several")
        Pick("On the Timers", "show")
        Press("Apply")
        Check(Saved().timer == "show" and Saved().enabled == false, "Edit Several leaves it off")
        Pick("On the Timers", "_default")
        Press("Apply")
        Check(Saved().timer == nil, "and can put the timers back to the usual choice")
        Press("Close")
        BossPage.Lane(1111).toggle._set(true)
        Flush()
        Check(Saved().enabled and BossPage.Lane(1111).toggle._get(), "the switch turns it on for good")
        BossPage.Tab("more")
        BossPage.Pick("On the Timers", "hide")
        Check(Saved().timer == "hide" and BossPage.Cfg("On the Timers").getValue() == "hide",
            "an ability's settings keep it off the timers")
        BossPage.Tab("call")

        instance[2] = "party"
        RS.Set("trashBars", true)
        Reminders.TrashBars.Set("nameplate1", { spellID = 9201, cd = 20 }, clock + 9)
        Reminders.TrashBars.Set("nameplate1", { spellID = 9202, cd = 20 }, clock + 9)
        Check(Text("Sample 9202") and not Text("Sample 9201"), "trash timers leave tank hits out too")
        Reminders.TrashBars.Clear("nameplate1")
        RS.Set("trashBars", false)
        local plates = 0
        env.C_NamePlate = { GetNamePlateForUnit = function() plates = plates + 1 end }
        RS.Set("trashIcons", true)
        Reminders.TrashIcons.Set("nameplate1", { spellID = 9201, cd = 20 }, clock + 9)
        Check(plates == 0, "and so do the nameplate icons")
        Reminders.TrashIcons.Set("nameplate1", { spellID = 9202, cd = 20 }, clock + 9)
        Check(plates == 1, "which still show the rest")
        RS.Set("trashIcons", false)
        instance[2] = place

        Reminders.TANK_HITS[9201], Reminders.TANK_HITS[1111] = nil, nil
        for _, key in ipairs({ "bossBars", "bossTrack" }) do RS.Set(key, false) end
        for _, key in ipairs({ "hideTank", "bossTrackSeconds" }) do RS.Set(key, nil) end
        for key, value in pairs(real) do env[key] = value or nil end
        env.C_Timer.NewTimer = realTimer
        db.abilityBindings, db.raidReminders, Reminders.TIMELINE[3001] = bindings, plans, timeline
        ns.Apply()
        Flush()
    end
    TestTimerNames()
end

do
    local function TestRehearsal()
        local Reminders, real, game, waits, nextID = ns.Reminders, {}, {}, {}, 100
        local Rehearsal, Timeline, Alert = Reminders.Rehearsal, Reminders.Timeline, Reminders.Alert
        for _, key in ipairs({ "Enum", "C_EncounterEvents", "C_EncounterTimeline", "Constants", "InCombatLockdown" }) do
            real[key] = env[key]
        end
        local realTimer, realFire, realShow = env.C_Timer.NewTimer, Alert.Fire, Reminders.RaidDisplay.Show
        local db, spec = ns.DB(), tostring(ns.CurrentSpec())
        local bindings, plans, off = db.abilityBindings, db.raidReminders, db.bossOff
        local fired, planned, casts, early, combat = {}, {}, {}, false, false
        env.Enum = setmetatable({ EncounterEventColorTrigger = { TimelineEvent = 1 },
            EncounterEventIconmask = { MagicEffect = 8, DiseaseEffect = 16, CurseEffect = 32, PoisonEffect = 64,
                TankRole = 128, HealerRole = 256 } },
            { __index = real.Enum })
        env.Constants = { EncounterTimelineIconMasks = { EncounterTimelineAllIcons = 1023 } }
        env.InCombatLockdown = function() return combat end
        env.C_EncounterEvents = { GetEventList = function() return { 1, 2 } end, SetEventColor = function() end,
            GetEventInfo = function(id)
                return id == 1 and { spellID = 1332768, icons = 256 } or { spellID = 5, icons = 1 }
            end }
        env.C_EncounterTimeline = {
            AddScriptEvent = function(ask)
                nextID = nextID + 1
                local id = nextID
                casts[ask.spellID] = (casts[ask.spellID] or 0) + 1
                game[id] = { ask = ask, state = 0, ends = clock + ask.duration, info = { id = id, source = 1,
                    spellID = ask.spellID, spellName = "Spell " .. ask.spellID, iconFileID = ask.iconFileID,
                    duration = ask.duration } }
                if early then Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", game[id].info) else game[id].tell = true end
                return id
            end,
            CancelScriptEvent = function(id)
                if not game[id] then return end
                game[id].state = 3
                Fire("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", id)
                game[id] = nil
            end,
            GetEventState = function(id) return game[id] and game[id].state end,
            IsEventBlocked = function() return false end,
            GetEventTimeRemaining = function(id) return game[id] and game[id].ends - clock end,
            GetEventInfo = function(id) return game[id] and game[id].info end,
            GetEventList = function()
                local ids = {}
                for id in pairs(game) do ids[#ids + 1] = id end
                return ids
            end,
            GetEventColor = function() return { r = 0.01, g = 0, b = 0 } end,
            SetEventIconTextures = function(id) game[id].tracked = true end,
        }
        env.C_Timer.NewTimer = function(delay, fn)
            local t = { at = clock + delay, fn = fn, Cancel = function(self) self.off = true end }
            waits[#waits + 1] = t
            return t
        end
        Alert.Fire = function(trigger) fired[#fired + 1] = trigger .. "@" .. clock end
        Reminders.RaidDisplay.Show = function(entry) planned[#planned + 1] = entry.name end
        local function Tell()
            for _, event in pairs(game) do
                if event.tell then
                    event.tell = nil
                    Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", event.info)
                end
            end
        end
        local function Pass(seconds)
            for _ = 1, seconds do
                clock = clock + 1
                for id, event in pairs(game) do if event.ends <= clock then game[id] = nil end end
                for i = #waits, 1, -1 do
                    local t = waits[i]
                    if t.off or t.at <= clock then
                        table.remove(waits, i)
                        if not t.off then t.fn() end
                    end
                end
                Tell()
            end
        end
        local function Lengths(sid)
            local out = {}
            for _, event in pairs(game) do if event.ask.spellID == sid then out[#out + 1] = event.ask.duration end end
            return table.concat(out, ",")
        end
        local function Active()
            local n = 0
            for _, t in ipairs(waits) do if not t.off then n = n + 1 end end
            return n
        end

        Reminders.TIMELINE[7777] = { [0] = { { spellID = 1, durations = { 9 } } }, [8] = {
            { spellID = 1332768, durations = { 38, 5 } }, { spellID = 1332768, durations = { 5.4 }, round = 0 },
            { spellID = 1335079, durations = { 12 }, listed = false },
            { spellID = 9, durations = { 3 }, listed = false } } }
        db.abilityBindings, db.bossOff = { [spec] = { ["7777"] = {
            [1335079] = { enabled = false, countdownText = "Short" } } } }, nil
        RS.Set("bossSource", "bigwigs")
        db.raidReminders = { ["7777"] = { a = { name = "Plan", trigger = { type = "pull", delay = 4 }, display = {} } } }
        RS.Set("leadTime", 3)
        RS.Set("bossBars", true)
        RS.Set("bossBarMax", 6)
        RS.Set("abilityColors", true)
        Flush()
        Check(Rehearsal.Has(7777) and not Rehearsal.Has(7778), "a boss we have timings for can be rehearsed")
        combat = true
        Rehearsal.Start(7777, "Boss")
        Check(not Rehearsal.Boss() and not next(game), "but not in combat")
        combat, clock = false, math.ceil(clock)
        local start = clock
        Rehearsal.Start(7777, "Boss")
        Tell()
        Check(Lengths(1332768) == "5" and Lengths(1335079) == "12" and Lengths(1) == "",
            "every ability starts on its shortest timer, from the keystone's own list")
        local id
        for i, event in pairs(game) do if event.ask.spellID == 1332768 then id = i end end
        Check(game[id].ask.icons == 256 and game[id].ask.iconFileID, "with the game's icons for it")
        Check(Reminders.EventColor(id).r == RS.Get("abilityPlayerColor").r, "and its color")
        Check(not Timeline.InEncounter() and Timeline.Encounter() == 7777, "nothing takes it for a real pull")
        for _, f in ipairs(frames) do
            local fn = f.scripts.OnUpdate
            if fn and f:IsShown() and debug.getinfo(fn, "S").source:find("BossBars") then fn(f, 1) end
        end
        Check(Text("Spell 1332768") and Text("Short"), "both get a boss timer, under the name you gave it")
        game[id].tracked = nil
        RS.Set("bossTrack", true)
        Check(game[id].tracked, "and a place on the boss timeline")
        Pass(5)
        Check(fired[1] == "timeline:1332768@" .. start + 2 and #fired == 1,
            "an ability on the boss calls a defensive when a pull would, and one that is not stays quiet")
        Check(planned[1] == "Plan", "reminders set to the pull run")
        Check(Lengths(1332768) == "38", "then the next length, without the near double")
        Pass(38)
        Check(Lengths(1332768) == "38" and #fired == 2, "and the longest repeats")
        Check(casts[9] == 3, "but a very short one waits before it comes back")
        early = true
        Pass(76)
        Check(#fired == 4, "it works when the game announces an event at once too")

        local foreign = { id = 5, source = 1, spellID = 1332768, spellName = "Foreign", iconFileID = 5, duration = 20 }
        Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", foreign)
        Check(not Reminders.IsBossEvent(foreign), "another addon's events are still left alone")
        Fire("PLAYER_REGEN_DISABLED")
        Check(not Rehearsal.Boss() and not next(game) and Timeline.Encounter() == nil and Active() == 0,
            "combat ends it, with nothing left running")
        fired = {}
        Pass(60)
        Check(#fired == 0 and not next(game), "and it stays over")

        Rehearsal.Start(7777, "Boss")
        Fire("ENCOUNTER_START", 7777, "Boss", 8, 5)
        Check(not Rehearsal.Boss() and not next(game) and Timeline.InEncounter(), "a real pull takes over")
        planned = {}
        Pass(5)
        Check(#planned == 1, "and keeps its own reminders")
        Fire("ENCOUNTER_END", 7777, "Boss", 8, 5, 1)
        Rehearsal.Start(7777, "Boss")
        Rehearsal.Stop()
        Check(Active() == 0, "stopping early drops the reminders still to come")
        local realPrint, printed = ns.Print, 0
        ns.Print = function() printed = printed + 1 end
        Fire("ENCOUNTER_START", 7777, "Boss", 8, 5)
        Fire("ENCOUNTER_END", 7777, "Boss", 8, 5, 1)
        ns.Print = realPrint
        Check(printed == 0, "a later pull has nothing to say about it")

        local said, realChat, realChoose, realCovered = 0, env.C_ChatInfo, Reminders.Pick.Choose, Reminders.Pick.Covered
        env.C_ChatInfo = { InChatMessagingLockdown = function() return false end,
            SendChatMessage = function() said = said + 1 end }
        local realGroup = env.IsInGroup
        env.IsInGroup = function(category) return category == nil end
        Reminders.Pick.Choose, Reminders.Pick.Covered = function() end, function() return false end
        Alert.Fire = realFire
        local chat = RS.Get("externalChat")
        RS.Set("externalChat", true)
        Rehearsal.Start(7777, "Boss")
        Alert.Fire("rehearsed", nil, true)
        Check(said == 0, "a rehearsal never writes in group chat")
        env.SlashCmdList.NAOWHSMARTREMINDERS("stop")
        Check(not Rehearsal.Boss(), "/nsr stop ends it")
        clock = clock + 60
        Alert.Fire("real", nil, true)
        Check(said == 1, "a real call still does")
        RS.Set("externalChat", chat)
        env.C_ChatInfo, env.IsInGroup = realChat, realGroup
        Reminders.Pick.Choose, Reminders.Pick.Covered = realChoose, realCovered

        Alert.Fire = function() end
        Reminders.CASTS[7777] = { length = 40, [1332768] = { 6, 30 } }
        Rehearsal.Start(7777, "Boss")
        Tell()
        Check(Lengths(1332768) == "6" and Lengths(1335079) == "", "a boss we recorded plays the casts of the recording")
        Pass(6)
        Check(Lengths(1332768) == "24", "each at its own time")
        Pass(24)
        Check(Lengths(1332768) == "16" and Rehearsal.Elapsed() == 30, "and starts over once the recording runs out")
        Pass(12)
        Check(Rehearsal.Elapsed() == 2, "with the timeline's marker back at the pull")
        Rehearsal.Stop()
        Check(Rehearsal.Elapsed() == nil, "which goes when it stops")
        local pulls = #fired
        Alert.Fire = function(...) fired[#fired + 1] = { ... }; return true end
        Rehearsal.SetSpeed(2)
        Rehearsal.Start(7777, "Boss")
        Tell()
        Check(Lengths(1332768) == "3", "at twice the speed the casts come twice as soon")
        Pass(2)
        Check(#fired == pulls + 1, "and so does a reminder set to the pull")
        Pass(1)
        Check(Lengths(1332768) == "12" and Rehearsal.Elapsed() == 6, "and the marker keeps up")
        Rehearsal.Stop()
        Rehearsal.SetSpeed(1)
        local laid = Rehearsal.Casts(7777)
        Check(#laid == 1 and table.concat(laid[1].times, " ") == "6 30" and Rehearsal.Length(7777) == 40,
            "the timeline lays out the same casts")
        Reminders.CASTS[7777] = nil
        Alert.Fire = realFire
        env.C_Timer.NewTimer = realTimer
        ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
        Flush()
        Text("Rehearse"):GetParent()._onClick()
        Flush()
        Check(Rehearsal.Boss() == 3001 and Text("Stop Rehearsal") and not Text("Rehearse"),
            "a boss's page has the button")
        BossPage.Press("4x")
        Check(Rehearsal.Speed() == 4 and Rehearsal.Boss() == 3001, "changing the speed plays on from the pull")
        BossPage.Press("1x")
        Text("Stop Rehearsal"):GetParent()._onClick()
        Flush()
        Check(not Rehearsal.Boss() and Text("Rehearse"), "which stops it as well")
        Text("Rehearse"):GetParent()._onClick()
        Flush()
        local realRefresh, refreshed = ns.UI.RefreshPage, false
        ns.UI.RefreshPage = function() refreshed = true end
        Rehearsal.Stop()
        ns.UI.RefreshPage = realRefresh
        Check(refreshed, "and the page hears when the rehearsal ends elsewhere")
        ns.UI:RefreshPage(true)
        Flush()
        RS.Set("enabled", false)
        Text("Rehearse"):GetParent()._onClick()
        Check(not Rehearsal.Boss(), "with Smart Reminders off there is nothing to rehearse")
        RS.Set("enabled", true)

        Reminders.TIMELINE[7777] = nil
        RS.Set("bossSource", "timeline")
        RS.Set("bossTrack", false)
        RS.Set("bossBars", false)
        RS.Set("abilityColors", false)
        Flush()
        for key, value in pairs(real) do env[key] = value end
        Reminders.RaidDisplay.Show = realShow
        db.abilityBindings, db.raidReminders, db.bossOff = bindings, plans, off
        ns.Apply()
        Flush()
    end
    TestRehearsal()
end

do
    local function TestForecast()
        local Reminders, db, spec = ns.Reminders, ns.DB(), tostring(ns.CurrentSpec())
        local Pick, bindings, off = Reminders.Pick, db.abilityBindings, db.bossOff
        local realList, realUsable, realCooldown, realCharges = Pick.List, Pick.Usable, env.GetSpellBaseCooldown,
            env.C_Spell.GetSpellCharges
        local kept = {}
        for _, key in ipairs({ "leadTime", "coveredSkip", "coveredCastWindow" }) do kept[key] = RS.Get(key) end
        Pick.List, Pick.Usable = function() return { 871, 12975 } end, function(list) return list end
        env.GetSpellBaseCooldown = function(sid) return sid == 871 and 60000 or 180000, 0 end
        env.C_Spell.GetSpellCharges = function() end
        local own = { [1] = { enabled = true }, [2] = { enabled = true } }
        db.abilityBindings, db.bossOff = { [spec] = { ["7777"] = own } }, nil
        RS.Set("leadTime", 3)
        RS.Set("coveredSkip", false)
        RS.Set("coveredCastWindow", 8)
        local function Picks()
            local out = {}
            for _, cast in ipairs(Reminders.Forecast.Build(7777, { { spellID = 1, times = { 10, 20, 70 } },
                { spellID = 2, times = { 15 } }, { spellID = 3, times = { 40 } } })) do
                out[#out + 1] = cast.at .. ":" .. (cast.pick or "none") .. (cast.covered and "+" or "")
            end
            return table.concat(out, " ")
        end
        Check(Picks() == "10:871 15:12975 20:none 70:871",
            "the forecast gives each cast the first defensive that is ready, in the order they come")
        RS.Set("coveredSkip", true)
        Check(Picks() == "10:871 15:871+ 20:12975 70:871", "and none to a cast the last one still covers")
        RS.Set("coveredSkip", false)
        env.C_Spell.GetSpellCharges = function(sid)
            return sid == 871 and { maxCharges = 2, cooldownDuration = 60 } or nil
        end
        Check(Picks() == "10:871 15:871 20:12975 70:871", "it counts charges")
        own[1].leadTime, own[2].mode = -10, "sound"
        Check(Picks() == "10:871 20:871 70:871", "an ability's own warning time, and leaves out the sound only ones")
        db.bossOff = { ["7777"] = true }
        Check(Picks() == "", "and has nothing for a boss that is switched off")
        for key, value in pairs(kept) do RS.Set(key, value) end
        db.abilityBindings, db.bossOff = bindings, off
        Pick.List, Pick.Usable, env.GetSpellBaseCooldown = realList, realUsable, realCooldown
        env.C_Spell.GetSpellCharges = realCharges
    end
    TestForecast()

    local function TestBossTabs()
        local realLoaded = env.C_AddOns.IsAddOnLoaded
        env.C_AddOns.IsAddOnLoaded = function(name) return name == "Blizzard_EncounterJournal" end
        Flush()
        local bosses = ns.Reminders.Bosses.Journal()[1].bosses
        bosses[2] = { name = "Second Boss", encounterID = 3999, abilities = {}, portrait = 5 }
        ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
        ns.UI:RefreshPage(true)
        Flush()
        local function Tab(name)
            for _, f in ipairs(frames) do if f.portrait and f:IsShown() and f.label.text == name then return f end end
        end
        Check(Tab("Big Boss").line.visible and not Tab("Second Boss").line.visible, "the header has a tab for each boss")
        Tab("Second Boss").scripts.OnClick(Tab("Second Boss"))
        Flush()
        Check(Tab("Second Boss").line.visible and Starting("No abilities listed in the journal"), "which opens that boss")
        Tab("Big Boss").scripts.OnClick(Tab("Big Boss"))
        Flush()
        bosses[2] = nil
        ns.OpenOptionsWindow("Callouts")
        Flush()
        Check(not Tab("Big Boss") and Text("What tells you to press a defensive, and the colors of the abilities behind it."),
            "and they go on the other pages")
        env.C_AddOns.IsAddOnLoaded = realLoaded
    end
    TestBossTabs()
end

do
    local function TestGameWarnings()
        local cvars, shown, custom = { encounterTimelineEnabled = "1" }, true, false
        local realCVar, realWarnings = env.C_CVar, env.C_EncounterWarnings
        env.C_CVar = { GetCVarBool = function(name) return cvars[name] == "1" end,
            SetCVar = function(name, value) cvars[name] = value end }
        env.C_EncounterWarnings = { SetWarningsShown = function(on) shown = on end,
            SetPlayCustomSoundsWhenHidden = function(on) custom = on end }
        local timeline, warnings
        for _, row in ipairs(ns.Shared.Settings.pages["Smart Reminders/Setup"].cards.gameWarnings.rows) do
            if row.label == "Hide the Game's Boss Timeline" then timeline = row end
            if row.label == "Hide the Game's Boss Warnings" then warnings = row end
        end
        shown = "untouched"
        ns.Apply()
        Check(not timeline.get() and not warnings.get() and shown == "untouched" and cvars.encounterTimelineEnabled == "1",
            "the game's timeline and warnings are left alone by default")
        timeline.set(true)
        Check(timeline.get() and cvars.encounterTimelineEnabled == "0", "the timeline can be hidden")
        timeline.set(false)
        Check(not timeline.get() and cvars.encounterTimelineEnabled == "1", "and brought back")
        cvars.encounterTimelineEnabled = "0"
        Check(timeline.get(), "and the switch follows the game's own option")
        warnings.set(true)
        Check(warnings.get() and shown == false and custom == true and cvars.encounterWarningsEnabled == nil,
            "hiding the warnings keeps custom sounds playing")
        shown, custom = true, false
        ns.Apply()
        Check(shown == false and custom == true, "they are hidden again at the next login")
        warnings.set(false)
        Check(not warnings.get() and shown == true and ns.AccountSettings().gameWarningsHidden == nil, "and can be brought back")
        shown = "untouched"
        ns.Apply()
        Check(shown == "untouched", "after which they are left alone again")
        env.C_CVar, env.C_EncounterWarnings = realCVar, realWarnings
    end
    TestGameWarnings()
end

local muteRow
for _, row in ipairs(ns.Shared.Settings.pages["Smart Reminders/Setup"].cards.sound.rows) do
    if row.label == "Mute Game Sounds" then muteRow = row end
end
local muteFrame
for _, f in ipairs(frames) do
    local fn = f.scripts.OnUpdate
    if fn and debug.getinfo(fn, "S").source:find("Engine[/\\]SoundMute%.lua") then muteFrame = f end
end
local soundMuted, soundCalls = {}, 0
local realMute, realUnmute = env.MuteSoundFile, env.UnmuteSoundFile
local function Track(id) return id <= 3 or id == 5339002 or id >= 9999998 end
env.MuteSoundFile = function(id) soundCalls = soundCalls + 1; if Track(id) then soundMuted[id] = true end end
env.UnmuteSoundFile = function(id) soundCalls = soundCalls + 1; if Track(id) then soundMuted[id] = nil end end
local muteClock = 0
env.debugprofilestop = function() muteClock = muteClock + 0.5; return muteClock end
local function RunMute()
    local steps = 0
    while muteFrame.visible do muteFrame.scripts.OnUpdate(muteFrame); steps = steps + 1 end
    return steps
end
Check(muteRow and not muteRow.get() and not muteFrame.visible, "Mute Game Sounds is off and idle by default")
muteRow.set(true)
muteFrame.scripts.OnUpdate(muteFrame)
Check(soundMuted[10000000] and not soundMuted[1] and ns.AccountSettings().soundMute.low > 1,
    "switching it on mutes the newest files first and saves how far it got")
Check(ns.AccountSettings().muteNpcDialogue == true and RunMute() > 1,
    "it saves the setting for the account and mutes over several frames")
Check(soundMuted[1] and soundMuted[9999999] and not soundMuted[5339002] and soundCalls == 10000000 - 7,
    "and mutes every file ID but the pings")
Fire("PLAYER_ENTERING_WORLD")
Flush()
Check(not muteFrame.visible, "applying again leaves it alone")
muteRow.set(false)
RunMute()
Check(not soundMuted[1] and not soundMuted[10000000] and ns.AccountSettings().muteNpcDialogue == nil
    and ns.AccountSettings().soundMute == nil, "switching it off unmutes them")
env.MuteSoundFile, env.UnmuteSoundFile = realMute, realUnmute

-- In a function of its own: the file is near the limit on locals.
-- calls: every callout and custom reminder fired since Reset, by trigger. BigWigs is the chosen source.
local function TestBossModFixes(Pass, Count, Reset)
    local R, db = ns.Reminders, ns.DB()
    local custom, raids, off, timeline = db.customReminders, db.raidReminders, db.bossOff, R.TIMELINE[3001]
    local raidShow, shown = R.RaidDisplay.Show, {}
    R.RaidDisplay.Show = function(entry) shown[#shown + 1] = entry.name end
    local bindings = { [1111] = { enabled = true, leadTime = 3 }, [2222] = { enabled = true, leadTime = 3 } }
    db.abilityBindings, db.customReminders = { ["73"] = { ["3001"] = bindings } }, nil
    local module = { IsEncounterID = function(_, enc) return enc == 3001 end }
    local function Start()
        Pass(60)
        Reset()
        Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
    end
    local function End() Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1) end

    -- Raid reminders follow BigWigs whatever times the callouts.
    db.raidReminders = { ["3001"] = {
        bar = { name = "Bar", trigger = { type = "bwtimer", spellID = 1111, leadTime = 5 }, display = {} },
        msg = { name = "Message", trigger = { type = "bwmsg", spellID = 1111 }, display = {} },
        phase = { name = "Phase", trigger = { type = "stage", stage = 2 }, display = {} } } }
    for _, source in ipairs({ "timeline", "dbm" }) do
        RS.Set("bossSource", source)
        Start()
        BW("BigWigs_Timer", module, 1111, 20, 20, "Slam", 0, 1, false)
        BW("BigWigs_Timer", module, 1111, 20, 20, "Stopped", 0, 1, false)
        BW("BigWigs_StopBar", module, "Stopped")
        Pass(16)
        BW("BigWigs_Message", module, 1111, "Slam")
        Check(#shown == 2 and shown[1] == "Bar" and shown[2] == "Message" and Count("bossmod:1111") == 0,
            "a raid reminder follows BigWigs with callouts from " .. source)
        if source == "timeline" then BW("BigWigs_SetStage", module, 2) else DBMEvent("DBM_SetStage", nil, nil, 2) end
        Pass(1)
        Check(shown[3] == "Phase", "and so does one for a phase")
        BW("BigWigs_Timer", module, 1111, 20, 20, "Slam", 0, 1, false)
        BW("BigWigs_OnBossDisable", { IsEncounterID = function() return nil end })
        Pass(16)
        Check(shown[4] == "Bar", "a trash module turning off leaves its bars alone")
        BW("BigWigs_Timer", module, 1111, 20, 20, "Slam", 0, 1, false)
        BW("BigWigs_OnBossDisable", module)
        Pass(20)
        Check(#shown == 4, "the boss's own turning off ends them")
        End()
        shown = {}
    end
    db.raidReminders = nil

    -- DBM correcting a timer.
    Start()
    DBMEvent("DBM_TimerBegin", "T", "Slam", 30, nil, nil, 1111)
    Pass(10)
    DBMEvent("DBM_TimerUpdate", "T", 10, 50)
    Pass(36)
    Check(Count("bossmod:1111") == 0, "a DBM timer given more time calls later")
    Pass(2)
    Check(Count("bossmod:1111") == 1, "three seconds before its new end")
    DBMEvent("DBM_TimerUpdate", "T", 48, 60)
    Pass(20)
    Check(Count("bossmod:1111") == 1, "and does not call again when corrected after its call")
    DBMEvent("DBM_TimerBegin", "T2", "Wave", 30, nil, nil, 2222)
    DBMEvent("DBM_TimerPause", "T2")
    DBMEvent("DBM_TimerUpdate", "T2", 0, 13)
    Pass(20)
    Check(Count("bossmod:2222") == 0, "a paused timer that is corrected stays paused")
    DBMEvent("DBM_TimerResume", "T2")
    Pass(11)
    Check(Count("bossmod:2222") == 1, "and resumes with the corrected time")
    db.customReminders = { ["3001"] = { mine = { name = "Mine", trigger = { type = "bwtimer", spellID = 1111, timeleft = 5 } } } }
    DBMEvent("DBM_TimerBegin", "T", "Slam", 30, nil, nil, 1111)
    DBMEvent("DBM_TimerUpdate", "T", 0, 12)
    Pass(8)
    Check(Count("custom:mine") == 1, "a reminder written for the timer moves with it")
    End()

    -- A reminder belongs to the first boss mod that names it, not the whole pull.
    db.customReminders = { ["3001"] = { one = { name = "One", trigger = { type = "bwmsg", spellID = 7001 } },
        two = { name = "Two", trigger = { type = "bwmsg", spellID = 7002 } } } }
    Start()
    BW("BigWigs_Message", module, 7001, "One")
    DBMEvent("DBM_Announce", nil, nil, nil, 7001)
    DBMEvent("DBM_Announce", nil, nil, nil, 7002)
    Check(Count("custom:one") == 1 and Count("custom:two") == 1,
        "both boss mods running fire one reminder once, and each can fire those the other does not")
    End()

    -- Changes made while something waits.
    RS.Set("bossSource", "bigwigs")
    db.customReminders["3001"].one.trigger.delay = "5"
    db.customReminders["3001"].two.trigger.delay = "5"
    Start()
    BW("BigWigs_Message", module, 7001, "One")
    BW("BigWigs_Message", module, 7002, "Two")
    db.customReminders["3001"].one = nil
    db.bossOff = { ["3001"] = true }
    Pass(6)
    Check(Count("custom:one") == 0 and Count("custom:two") == 0, "a deleted reminder, or a boss switched off, stays quiet")
    db.bossOff, db.customReminders = nil, nil
    for i, change in ipairs({ function() bindings[1111].enabled = false end, function() db.bossOff = { ["3001"] = true } end,
        function() RS.Set("bossSource", "timeline") end }) do
        BW("BigWigs_Timer", module, 1111, 20, 20, "Slam", 0, 1, false)
        change()
        Pass(20)
        Check(Count("bossmod:1111") == 0, "a bar already running heeds a change to its ability, boss or source, " .. i)
        bindings[1111].enabled, db.bossOff = true, nil
        RS.Set("bossSource", "bigwigs")
    end
    End()

    -- One hit under two bars, and our own timeline until the boss mod names an ability.
    Start()
    BW("BigWigs_Timer", module, 1111, 20, 20, "Slam", 0, 1, false)
    BW("BigWigs_Timer", module, 1111, 20.5, 20.5, "Slam (Boss)", 0, 1, false)
    BW("BigWigs_Timer", module, 1111, 26, 26, "Slam (2)", 0, 1, false)
    Pass(18)
    Check(Count("bossmod:1111") == 1, "two bars ending on one hit call once")
    Pass(6)
    Check(Count("bossmod:1111") == 2, "the next hit calls again, however soon")
    End()
    R.TIMELINE[3001] = { [0] = { { spellID = 1111, durations = { 20 } }, { spellID = 2222, durations = { 30 } } } }
    RS.Set("bossSource", "bigwigs")
    Start()
    Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 901, source = 0, duration = 20 })
    Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 902, source = 0, duration = 30 })
    BW("BigWigs_Timer", module, nil, 20, 20, "Unnamed", 0, 1, false)
    BW("BigWigs_Message", module, "stages", "Phase 1")
    Pass(18)
    Check(Count("timeline:1111") == 1, "a boss the chosen boss mod has no timers for is called from the game's timeline")
    BW("BigWigs_Timer", module, 2222, 12, 12, "Wave", 0, 1, false)
    Pass(12)
    Check(Count("timeline:2222") == 0 and Count("bossmod:2222") == 1, "until it names an ability, which is called once")
    End()
    RS.Set("bossSource", "timeline")
    Start()
    Fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 903, source = 0, duration = 20 })
    bindings[1111].enabled = false
    Pass(20)
    Check(Count("timeline:1111") == 0, "a timeline callout heeds the ability being switched off as well")
    End()

    -- What can be pressed.
    local usable, cooldown = env.C_Spell.IsSpellUsable, env.C_Spell.GetSpellCooldown
    Check(Pick.Ready(871), "a defensive off cooldown is ready")
    env.C_Spell.IsSpellUsable = function() return false, false end
    Check(not Pick.Ready(871), "one the game will not let you cast is not")
    env.C_Spell.IsSpellUsable = function() return false, true end
    Check(Pick.Ready(871), "one only short of power is")
    env.C_Spell.IsSpellUsable, env.C_Spell.GetSpellCooldown = usable, function() end
    Check(not Pick.Ready(871), "one the game knows no cooldown for is not")
    env.C_Spell.GetSpellCooldown = cooldown

    R.RaidDisplay.Show = raidShow
    R.RaidDisplay.Show({ display = { type = "text", text = "Run Out", dur = 15 } })
    Check(Text("Run Out"), "a raid reminder is up")
    End()
    Check(not Text("Run Out"), "the end of the fight takes it down")
    db.customReminders, db.raidReminders, db.bossOff, R.TIMELINE[3001] = custom, raids, off, timeline
    RS.Set("bossSource", "bigwigs")
end

local function TestReviewFixes()
    local R, db = ns.Reminders, ns.DB()
    local waits, calls = {}, {}
    local realTimer, fireAlert, realChat = env.C_Timer.NewTimer, Alert.Fire, env.C_ChatInfo.SendChatMessage
    local bindings, custom, presets, active, bossSource = db.abilityBindings, db.customReminders, db.presets,
        db.activePreset, RS.Get("bossSource")
    env.C_Timer.NewTimer = function(delay, fn)
        local t = { fn = fn, at = clock + delay, Cancel = function(self) self.cancelled = true end }
        waits[#waits + 1] = t
        return t
    end
    local function Pass(seconds)
        local till = clock + seconds
        while true do
            local due
            for _, t in ipairs(waits) do
                if not (t.cancelled or t.done) and t.at <= till and (not due or t.at < due.at) then due = t end
            end
            if not due then break end
            clock, due.done = due.at, true
            due.fn()
        end
        clock = till
        Flush()
    end
    local function Count(trigger)
        local n = 0
        for _, call in ipairs(calls) do if call == trigger then n = n + 1 end end
        return n
    end

    -- Every switch the settings pages draw, through its own click path.
    local clicked = 0
    for _, page in ipairs({ "General", "Callouts", "Timers", "Casts & Interrupts", "Warnings", "Sound" }) do
        ns.OpenOptionsWindow(page)
        Flush()
        for i = 1, #frames do
            local f = frames[i]
            local setting = rawget(f, "setting")
            if type(setting) == "table" and setting.kind == "toggle" and rawget(f, "Set") and f:IsShown() then
                local was = setting.get()
                f.Set(true)
                Check(setting.get() == true, "switching a setting on in the window works (" .. tostring(setting.key) .. ")")
                f.Set(was)
                clicked = clicked + 1
            end
        end
        Flush()
    end
    Check(clicked > 0, "the settings pages have switches to click")

    Alert.Fire = function(trigger) calls[#calls + 1] = trigger end
    db.customReminders = nil
    db.abilityBindings = { ["73"] = { ["3001"] = { [1111] = { enabled = true, leadTime = 3 },
        [3333] = { enabled = true, leadTime = 1 }, [4444] = { enabled = true, leadTime = -2 } } } }
    RS.Set("bossSource", "bigwigs")
    Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
    BW("BigWigs_Timer", {}, 1111, 30, 30, "Slam", 0, 1, false)
    Pass(30)
    BW("BigWigs_Message", {}, 1111, "Slam")
    Check(Count("bossmod:1111") == 1, "the message of a cast its bar already called stays quiet")
    Pass(10)
    BW("BigWigs_Timer", {}, 1111, 4, 4, "Slam", 0, 1, false)
    BW("BigWigs_Message", {}, 1111, "Slam")
    Pass(10)
    Check(Count("bossmod:1111") == 2, "a message takes over from the same cast's waiting bar")
    BW("BigWigs_Message", {}, 1111, "Slam")
    Check(Count("bossmod:1111") == 3, "and a later cast's message calls again")
    calls = {}
    BW("BigWigs_Timer", {}, 4444, 5, 5, "Late", 0, 1, false)
    Pass(5)
    BW("BigWigs_Message", {}, 4444, "Late")
    Check(#calls == 0, "a warning set to come after the hit is not brought forward by the message")
    Pass(3)
    Check(Count("bossmod:4444") == 1, "and comes when it was set to")

    calls = {}
    Pass(20)
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (1)", 0, 1, true)
    Pass(5)
    BW("BigWigs_Timer", {}, 1111, 8, 8, "Debuffs", 0, 1, false)
    BW("BigWigs_StopBar", {}, "Debuffs")
    Pass(15)
    Check(Count("bossmod:1111") == 1, "a debuff's bar during the countdown neither calls nor stops the callout")
    BW("BigWigs_Timer", {}, 1111, 15, 15, "Slam", 0, 1, false)
    Pass(20)
    Check(Count("bossmod:1111") == 1, "a buff's bar as the countdown ends does not call")
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (2)", 0, 1, true)
    Pass(10)
    BW("BigWigs_Timer", {}, 1111, 10, 10, "Slam (2)", 0, 1, false)
    Pass(10)
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (3)", 0, 1, false)
    Pass(20)
    Check(Count("bossmod:1111") == 3, "an estimate made exact calls once, and so does the exact bar after it")

    calls = {}
    Pass(10)
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (4)", 0, 1, true)
    Pass(5)
    BW("BigWigs_StopBar", {}, "Slam (4)")
    Pass(20)
    Check(Count("bossmod:1111") == 1, "an estimate BigWigs drops still calls")
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (5)", 0, 1, true)
    BW("BigWigs_StopBar", {}, "Slam (5)")
    BW("BigWigs_Timer", {}, 1111, 15, 15, "Slam (6)", 0, 1, true)
    Pass(30)
    Check(Count("bossmod:1111") == 2, "unless a nearer bar takes its place")
    BW("BigWigs_Timer", {}, 1111, 20, 20, "Slam (7)", 0, 1, false)
    BW("BigWigs_StopBar", {}, "Slam (7)")
    Pass(30)
    Check(Count("bossmod:1111") == 2, "an exact bar that stops does not call")
    local rage = { GetRename = function(_, _, slot) return slot == 3 and "Rage on Boss" or "Rage" end }
    db.abilityBindings["73"]["3001"][474197] = { enabled = true }
    BW("BigWigs_Timer", rage, 474197, 15, 15, "Rage on Boss", 0, 1, false)
    BW("BigWigs_Message", rage, 474197, "Rage on Boss")
    Pass(20)
    Check(Count("bossmod:474197") == 0, "a bar and message known to be about a buff do not call")
    BW("BigWigs_Message", rage, 474197, "Rage")
    Check(Count("bossmod:474197") == 1, "that ability's cast does")
    Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)

    -- Two tanks. threat: what the game says of each boss frame, "sealed" being hidden.
    local threat, target = { boss1 = 0 }, {}
    local realRaid, realSecret, exists, threats, same = env.IsInRaid, env.issecretvalue, env.UnitExists,
        env.UnitThreatSituation, env.UnitIsUnit
    env.IsInRaid = function() return true end
    env.issecretvalue = function(v) return v == "sealed" end
    env.UnitExists = function(unit) return threat[unit] ~= nil end
    env.UnitThreatSituation = function(_, unit) return threat[unit] end
    env.UnitIsUnit = function(unit) return target[unit] end
    local hits, hitUnits, tankHit = R.TANK_HITS, R.TANK_HIT_UNIT, R.IsTankHit
    R.IsTankHit = function(sid) return sid ~= 1111 end
    R.TANK_HIT_UNIT[3333] = "boss2"
    local function Called(sid, source)
        calls = {}
        R.Timeline.Call(source or "timeline", sid, { enabled = true }, 3)
        return #calls == 1
    end
    Pass(100)
    Check(not Called(5555), "a tank hit is left to the other tank when they have the boss")
    Check(Called(1111) and Called(5555, "test"), "but not a hit on everyone, nor a test")
    threat.boss1 = 3
    Check(Called(5555), "it calls for the tank who has the boss")
    threat.boss1 = 0
    Pass(5)
    Check(Called(5555), "and still does through a short drop in threat")
    Pass(5)
    Check(not Called(5555), "until the other tank has clearly taken over")
    threat.boss1, target.boss1target = "sealed", "sealed"
    Check(Called(5555), "a hidden answer calls")
    target.boss1target = false
    Check(not Called(5555), "with threat hidden, the boss's target answers")
    threat.boss1, threat.boss2 = 3, 0
    Check(not Called(3333) and Called(5555), "a hit known to come from one boss frame asks about that one")
    env.IsInRaid = function() return false end
    threat.boss1 = 0
    Check(Called(5555), "a dungeon's only tank is always called")
    R.IsTankHit, R.TANK_HIT_UNIT[3333] = tankHit, nil
    env.IsInRaid, env.issecretvalue, env.UnitExists, env.UnitThreatSituation, env.UnitIsUnit = realRaid, realSecret,
        exists, threats, same

    TestBossModFixes(Pass, Count, function() calls = {} end)

    -- Raid.Stage before ENCOUNTER_START.
    local raids, raidShow, shownRaid = db.raidReminders, R.RaidDisplay.Show, 0
    db.raidReminders = { ["3001"] = { a = { name = "One", trigger = { type = "stage", stage = 1 }, target = { all = true },
        display = { type = "text", text = "Go" } } } }
    R.RaidDisplay.Show = function() shownRaid = shownRaid + 1 end
    BW("BigWigs_SetStage", {}, 1)
    Fire("ENCOUNTER_START", 3001, "Boss", 16, 20)
    Flush()
    Pass(1)
    Check(shownRaid == 1, "a phase named a frame before the pull still shows its raid reminder")
    Fire("ENCOUNTER_END", 3001, "Boss", 16, 20, 1)
    db.raidReminders, R.RaidDisplay.Show = raids, raidShow
    RS.Set("bossSource", "timeline")

    -- /nsr keys names a rehearsal's boss.
    local printed, realPrint = {}, ns.Print
    ns.Print = function(msg) printed[#printed + 1] = msg end
    R.Timeline.Rehearse(4242, {})
    R.Diagnostics.Key("timeline", 1111, "calls")
    R.Timeline.Rehearse(nil)
    env.SlashCmdList.NAOWHSMARTREMINDERS("keys")
    Check(printed[1] and printed[1]:find("4242", 1, true) and #printed == 2,
        "/nsr keys reads back a rehearsal, under its own boss")
    ns.Print = realPrint

    -- Muting, and the chat line on a test.
    Alert.Fire = realFire
    local realPick = { List = Pick.List, Covered = Pick.Covered, Choose = Pick.Choose, Members = Pick.Members }
    local realSpeak, spoke, sent = R.Speak, nil, 0
    R.Speak = function(text) spoke = text end
    Pick.List, Pick.Covered = function() return { 871, 1160 } end, function() return false end
    Pick.Choose, Pick.Members = function() return 871 end, function() return { 871, 1160 } end
    local off, own, on = db.audioOff, db.sounds, { RS.Get("enabled"), RS.Get("voiceOn"), RS.Get("externalChat") }
    RS.Set("enabled", true)
    RS.Set("voiceOn", true)
    RS.Set("externalChat", true)
    db.sounds, db.audioOff = nil, { ["871"] = true }
    Pass(60)
    Alert.Fire("mute:1")
    Check(spoke ~= nil and not spoke:find(" and ", 1, true), "muting one of a group leaves the others spoken")
    db.audioOff["1160"], spoke = true, nil
    Pass(60)
    Alert.Fire("mute:2")
    Check(spoke == nil, "muting all of them is silent")
    env.C_ChatInfo.SendChatMessage = function() sent = sent + 1 end
    Pick.Choose = function() end
    Pass(60)
    Alert.Fire("test:5", nil, true)
    Alert.Fire("test", nil, true)
    Check(sent == 0, "a test never writes to the group")
    Pass(60)
    Alert.Fire("timeline:5", nil, true)
    Check(sent == 1, "a real call for an external does")
    env.C_ChatInfo.SendChatMessage, R.Speak = realChat, realSpeak
    for name, fn in pairs(realPick) do Pick[name] = fn end
    db.audioOff, db.sounds = off, own
    RS.Set("enabled", on[1])
    RS.Set("voiceOn", on[2])
    RS.Set("externalChat", on[3])

    -- Abilities as the first 1.x builds saved them, and ones shared by role or class.
    local realSpecs, realInfo = env.C_SpecializationInfo.GetNumSpecializationsForClassID,
        env.GetSpecializationInfoForClassID
    env.C_SpecializationInfo.GetNumSpecializationsForClassID = function() return 2 end
    env.GetSpecializationInfoForClassID = function(class, i)
        return class * 100 + i, "", "", 1, i == 1 and "TANK" or "DAMAGER"
    end
    db.abilityBindings = { ["2902"] = { [11] = { enabled = true, preset = "p1" },
            [12] = { enabled = true, scope = { specs = { [250] = true } } } },
        ["250"] = { ["2902"] = { [13] = { enabled = true } } } }
    ns.Apply()
    local split = db.abilityBindings
    Check(split["2902"] == nil and split["73"]["2902"][11].preset == "p1" and split["250"]["2902"][12].enabled
        and split["250"]["2902"][13].enabled and not split["73"]["2902"][12],
        "abilities saved without a spec go to the specs they name, or this one")
    db.abilityBindings = { ["73"] = { ["3001"] = { [1] = { enabled = true, scope = { roles = { TANK = true } } },
            [2] = { enabled = true, scope = { classes = { PRIEST = true } } }, [1284103] = { enabled = false } } },
        ["201"] = { ["3001"] = { [1] = { enabled = false } } } }
    ns.Apply()
    local out = db.abilityBindings
    Check(out["101"]["3001"][1].enabled and not out["102"] and out["202"]["3001"][2].enabled
        and out["201"]["3001"][1].enabled == false and out["201"]["3001"][2].enabled
        and out["73"]["3001"][1].scope == nil, "abilities shared by role or class reach those specs, except over their own")
    Check(out["73"]["3001"][1292036].enabled == false and out["73"]["3001"][1284103] == nil,
        "Possession Barrage moves to the ID it is timed by")
    out["101"]["3001"][1] = nil
    ns.Apply()
    Check(db.abilityBindings == out and out["101"]["3001"][1] == nil, "all of it happens once")
    env.C_SpecializationInfo.GetNumSpecializationsForClassID, env.GetSpecializationInfoForClassID = realSpecs, realInfo

    -- A damaged profile string.
    local broken = { format = 1, name = "Broken", parts = { settings = { tankReminder = { iconSize = "big",
        textSize = 30, bossCastPos = 7, onYouPos = { point = "TOP", relPoint = "TOP", x = 1, y = 2 },
        phaseBarColor = { r = "red" }, callouts = { [871] = "Wall", [872] = {} }, sounds = 5,
        presets = { ["73"] = { p1 = { name = "Main", list = { 871 } }, p2 = "no" } },
        abilityBindings = { ["73"] = { ["3001"] = { [1] = { enabled = true }, [2] = { enabled = "yes" } } } } } } } }
    local text = "NSRPROFILE1:" .. LD:EncodeForPrint(LD:CompressDeflate(LS:Serialize(broken)))
    local safe = ns.DecodeProfile(text).parts.settings.tankReminder
    Check(safe.bossCastPos == nil and safe.onYouPos.x == 1, "a display's broken position is left out, a good one kept")
    Check(safe.iconSize == nil and safe.phaseBarColor == nil and safe.sounds == nil and safe.callouts[872] == nil
        and safe.presets["73"].p2 == nil and safe.abilityBindings["73"]["3001"][2] == nil,
        "a profile string's broken settings are left out")
    Check(safe.textSize == 30 and safe.callouts[871] == "Wall" and safe.presets["73"].p1.list[1] == 871
        and safe.abilityBindings["73"]["3001"][1].enabled, "and the rest comes in")

    -- Resetting the profile in use.
    local realApply, applied = ns.Apply, 0
    local root = ns.SettingsRoot()
    ns.Apply = function() applied = applied + 1 end
    ns.ResetProfileNamed(ns.ActiveProfileName())
    Flush()
    Check(applied == 1, "resetting the profile in use applies it")
    ns.Apply, root.tankReminder = realApply, db

    db.abilityBindings, db.customReminders, db.presets, db.activePreset = bindings, custom, presets, active
    RS.Set("bossSource", bossSource)
    env.C_Timer.NewTimer, Alert.Fire = realTimer, fireAlert
end
TestReviewFixes()

function BossPage.TestOptionsFixes()
    local R, db = ns.Reminders, ns.DB()
    local I, currentSpec = R.Integrations, ns.CurrentSpec
    local was = {}
    for _, field in ipairs({ "presets", "activePreset", "bossPreset", "abilityBindings", "customReminders",
        "integrationRules" }) do was[field] = db[field] end
    local source, timeline, realPrint, said = RS.Get("bossSource"), R.TIMELINE[3001], ns.Print, nil
    ns.Print = function(text) said = text end
    ns.CurrentSpec = function() return 73, true end
    db.presets = { ["73"] = { p1 = { name = "Main", list = { 871, 12975, 6673 },
            together = { ["871"] = true, ["12975"] = true } }, p2 = { name = "Raid", list = { 871 } } },
        ["71"] = { p1 = { name = "Raid", list = { 871 } }, p2 = { name = "Arms Only", list = { 871 } } } }
    db.activePreset, db.bossPreset = { ["73"] = "p1", ["71"] = "p2" }, {}

    -- Presets are matched by name between specs.
    local function Trash(sid, preset)
        return { name = "T" .. sid, enabled = true, preset = preset, trigger = { type = "exboss", spellID = sid, mapID = 0,
            timeleft = 3 }, display = { type = "icon", text = "", dur = 3 } }
    end
    db.integrationRules = { ["71"] = { a = Trash(61, "p1"), b = Trash(62, "p2") } }
    I.CopyFromSpec("71", "exboss")
    local got = {}
    for _, rule in pairs(db.integrationRules["73"]) do got[rule.trigger.spellID] = rule.preset or "active" end
    Check(got[61] == "p2" and got[62] == "active", "a copied trash alert takes this spec's preset of the same name, or none")

    R.TIMELINE[3001] = { normal = { { spellID = 1111, durations = { 5 } } } }
    RS.Set("bossSource", "timeline")
    db.abilityBindings = { ["71"] = { ["3001"] = { [1111] = { enabled = true, preset = "p1" },
        [2222] = { enabled = true, preset = "p2" } } } }
    db.customReminders = { ["3001"] = { arms = { name = "Arms", specID = 71, preset = "p1", enabled = true,
        trigger = { type = "bwmsg", spellID = 1111 } } } }
    ns.OpenOptionsWindow("Bosses > Dungeon Bosses")
    ns.UI:RefreshPage(true)
    Flush()
    BossPage.Press("Copy From Spec")
    for _, f in ipairs(frames) do
        if f._onClick and f:IsShown() and f.label and f.label.text and Text("Cancel")
            and f.parent == Text("Cancel"):GetParent().parent and f.label.text ~= "Cancel" then f._onClick() break end
    end
    Flush()
    local mine = db.abilityBindings["73"]["3001"]
    Check(mine[1111].preset == "p2" and mine[2222].enabled and mine[2222].preset == nil, "and so does a copied ability")
    local copy
    for uid, r in pairs(db.customReminders["3001"]) do if uid ~= "arms" then copy = r end end
    Check(copy and copy.specID == 73 and copy.preset == "p2", "and a copied reminder")

    -- A switched-on ability that can never be called says so.
    Check(Text("1 of 2 abilities called") and BossPage.Lane(2222).ability.blocked and not BossPage.Lane(1111).ability.blocked,
        "an ability with no timing is not counted while our own timeline calls")
    RS.Set("bossSource", "bigwigs")
    ns.UI:RefreshPage(true)
    Flush()
    Check(Text("2 of 2 abilities called"), "a boss mod can call it")
    mine[1111].healerReminder = true
    R.SetHealerRemindersEnabled(false)
    ns.UI:RefreshPage(true)
    Flush()
    Check(Text("1 of 2 abilities called") and BossPage.Lane(1111).on and BossPage.Lane(1111).ability.blocked,
        "a Healer Reminder says so while those are off")
    R.SetHealerRemindersEnabled(true)
    ns.UI:RefreshPage(true)
    Flush()

    -- The boss's preset, there and back.
    local view
    local build = R.BossTimeline.Build
    R.BossTimeline.Build = function(parent, v)
        view = v
        return build(parent, v)
    end
    ns.UI:RefreshPage(true)
    Flush()
    R.BossTimeline.Build = build
    local usual = view.presetOrder[1]
    Check(view.presets[usual] == "Active (Main)" and view.getPreset() == usual, "a boss starts on the active preset")
    view.setPreset("p2")
    Check(db.bossPreset["73:3001"] == "p2" and view.getPreset() == "p2", "it can have one of its own")
    view.setPreset(usual)
    Check(db.bossPreset["73:3001"] == nil, "and go back")

    -- A Called Together row moves whole.
    ns.OpenOptionsWindow("Cooldown Presets")
    ns.UI:RefreshPage(true)
    Flush()
    local list = db.presets["73"].p1.list
    local function Order() return table.concat(list, " ") end
    local function RowOf(sid)
        for _, f in ipairs(frames) do
            if f.spells and f.spells[1] == sid and f:IsShown() and f.cog:IsShown() then return f end
        end
    end
    RowOf(6673).action._onClick()
    Flush()
    Check(Order() == "6673 871 12975", "a row moves above a Called Together set")
    RowOf(871).action._onClick()
    Flush()
    Check(Order() == "871 12975 6673", "the set moves up together")
    local set, last = RowOf(871), RowOf(6673)
    set.GetTop, set.GetBottom = function() return 100 end, function() return 60 end
    last.GetTop, last.GetBottom = function() return 60 end, function() return 20 end
    env.GetCursorPosition = function() return 0, 40 end
    set.scripts.OnDragStart(set)
    set.scripts.OnDragStop(set)
    Flush()
    Check(Order() == "6673 871 12975", "and is dragged together")

    -- The reminder editor.
    ns.OpenOptionsWindow("Bosses > Custom Reminders")
    ns.UI:RefreshPage(true)
    Flush()
    Text("Arms"):GetParent().edit._onClick()
    Flush()
    local choices = Text("Cooldown Preset"):GetParent()._cfg
    Check(choices.values.p2 == "Arms Only" and choices.getValue() == "p1", "another spec's reminder offers that spec's presets")
    local panel, counter = Text("Edit Reminder"):GetParent(), nil
    for _, f in ipairs(frames) do
        if f.kind == "EditBox" and f.parent == panel and f._tipTitle == "Counter" then counter = f end
    end
    counter:SetText(">x")
    Text("Save"):GetParent()._onClick()
    Check(said:find("Enter a counter") and db.customReminders["3001"].arms.trigger.counter == nil and Text("Edit Reminder"),
        "a counter that cannot be read is refused")
    counter:SetText(">3,+<7")
    Text("Save"):GetParent()._onClick()
    Flush()
    Check(db.customReminders["3001"].arms.trigger.counter == ">3,+<7", "one that can is saved")
    local bigWigs, dbm = env.BigWigsLoader, env.DBM
    env.BigWigsLoader, env.DBM = nil, nil
    ns.UI:RefreshPage(true)
    Flush()
    Check(Starting("Message: Sample 1111  |cffff6060Needs BigWigs or DBM|r"), "a reminder that needs a boss mod says so without one")
    env.BigWigsLoader, env.DBM = bigWigs, dbm

    -- A dialog does not outlive the spec it was opened for.
    ns.QueueReapply()
    Flush()
    Text("Arms"):GetParent().edit._onClick()
    Flush()
    ns.QueueReapply()
    Flush()
    Check(Text("Edit Reminder"), "a dialog stays open while nothing changed")
    ns.CurrentSpec = function() return 71 end
    ns.QueueReapply()
    Flush()
    Check(not Text("Edit Reminder"), "changing spec closes it")

    ns.CurrentSpec, ns.Print, R.TIMELINE[3001] = currentSpec, realPrint, timeline
    for field, value in pairs(was) do db[field] = value end
    RS.Set("bossSource", source)
    ns.QueueReapply()
    Flush()
end
BossPage.TestOptionsFixes()

Check(rawget(env, "_") == nil, "nothing writes the global _")

print(("test-shell: %d checks passed"):format(cases))
