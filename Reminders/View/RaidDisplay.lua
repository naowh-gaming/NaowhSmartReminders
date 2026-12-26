-- RaidDisplay.lua: what a raid reminder shows: a message, timer, icon, bar or circle at its own spot in the
-- HUD Editor, a chat line, or a glow on a player's nameplate or raid frame. Abilities with their own text use the
-- message.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local MEDIA = "Interface\\AddOns\\NaowhSmartReminders\\Core\\Media\\"
local CIRCLE_MASK, CIRCLE_HALF, CIRCLE_HOLE = MEDIA .. "circle_mask.tga", MEDIA .. "circle_half.tga",
    MEDIA .. "circle_hole.tga"
local BAR_TEXTURE = MEDIA .. "NaowhGradient.tga"
local PAGE = "Smart Reminders/Setup:raidDisplays"
local DEFAULT_DUR = 4
local QUESTION_MARK = 134400
local STACK_GAP = 4
local PREVIEW_LOOP = 8
local PREVIEW_SPELL = 31821
local GLOW_COLOR = { r = 1, g = 0.82, b = 0 }
local KINDS = { "text", "timer", "icon", "bar", "circle" }
local LABELS = { text = "Raid Reminder Message", timer = "Raid Reminder Timer", icon = "Raid Reminder Icon",
    bar = "Raid Reminder Bar", circle = "Raid Reminder Circle" }
local DEFAULT_POS = { text = { x = 0, y = 40 }, timer = { x = -120, y = 40 }, icon = { x = 120, y = 40 },
    bar = { x = 0, y = -60 }, circle = { x = 120, y = -60 } }

local RaidDisplay = {}
Reminders.RaidDisplay = RaidDisplay

local anchors, glowPool, glows = {}, {}, {}
local previewTicker

local function Font(fs, size)
    fs:SetFont(UI.FontPath(S.Get("fontName")), size, "OUTLINE")
end

local function Size(kind)
    if kind == "text" then
        return S.Get("raidReminderTextWidth"), S.Get("raidReminderTextFontSize") + 10
    elseif kind == "timer" then
        local num = S.Get("raidReminderTimerNumberSize")
        return math.max(120, num * 3), S.Get("raidReminderTimerTextSize") + num + 8
    elseif kind == "icon" then
        local s = S.Get("raidReminderIconSize")
        return s, s + S.Get("raidReminderIconTextSize") + 6
    elseif kind == "bar" then
        return S.Get("raidReminderBarWidth"), S.Get("raidReminderBarHeight") + S.Get("raidReminderBarTextSize") + 4
    end
    local s = S.Get("raidReminderCircleSize")
    return s, s + S.Get("raidReminderCircleTextSize") + 6
end

-- The ring is two half-disc textures, each clipped to one half and rotated so its straight edge sits on the
-- sweep angle. Masking a Cooldown swipe draws an opaque black square on this client, so it is not used.
local function SetSweep(r, elapsed)
    if elapsed >= 360 then
        r.fillR:Hide()
        r.fillL:Hide()
        return
    end
    r.fillR:SetShown(elapsed < 180)
    r.fillR:SetRotation(-math.rad(math.min(elapsed, 180)))
    r.fillL:Show()
    r.fillL:SetRotation(-math.pi - math.rad(math.max(elapsed - 180, 0)))
end

local BUILD = {
    text = function(r)
        r.text = r:CreateFontString(nil, "OVERLAY")
        r.text:SetPoint("CENTER")
    end,
    timer = function(r)
        r.label = r:CreateFontString(nil, "OVERLAY")
        r.label:SetPoint("TOP")
        r.number = r:CreateFontString(nil, "OVERLAY")
        r.number:SetPoint("TOP", r.label, "BOTTOM", 0, -2)
    end,
    icon = function(r)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetPoint("TOP")
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.label = r:CreateFontString(nil, "OVERLAY")
        r.label:SetPoint("TOP", r.icon, "BOTTOM", 0, -2)
    end,
    bar = function(r)
        r.label = r:CreateFontString(nil, "OVERLAY")
        r.label:SetPoint("TOP")
        r.bar = CreateFrame("StatusBar", nil, r)
        r.bar:SetPoint("BOTTOM")
        r.bar:SetStatusBarTexture(BAR_TEXTURE)
        r.bar:GetStatusBarTexture():SetVertexColor(T.accent.r, T.accent.g, T.accent.b, 1)
        local bg = ns.Solid(r.bar, "BACKGROUND", T.bg, 0.9)
        bg:SetPoint("TOPLEFT", -1, 1)
        bg:SetPoint("BOTTOMRIGHT", 1, -1)
        ns.Border(r.bar)
    end,
    circle = function(r)
        r.ring = CreateFrame("Frame", nil, r)
        r.ring:SetPoint("BOTTOM")
        r.hole = r.ring:CreateMaskTexture()
        r.hole:SetPoint("CENTER")
        r.hole:SetTexture(CIRCLE_HOLE, "CLAMPTOWHITE", "CLAMPTOWHITE")
        r.bg = r.ring:CreateTexture(nil, "BACKGROUND")
        r.bg:SetPoint("CENTER")
        r.bg:SetTexture(CIRCLE_MASK)
        r.bg:SetVertexColor(0, 0, 0, 0.5)
        r.bg:AddMaskTexture(r.hole)
        r.clipL = CreateFrame("Frame", nil, r.ring)
        r.clipL:SetPoint("TOPLEFT")
        r.clipL:SetClipsChildren(true)
        r.clipR = CreateFrame("Frame", nil, r.ring)
        r.clipR:SetPoint("TOPRIGHT")
        r.clipR:SetClipsChildren(true)
        for side, clip in pairs({ L = r.clipL, R = r.clipR }) do
            local fill = clip:CreateTexture(nil, "ARTWORK")
            fill:SetTexture(CIRCLE_HALF)
            fill:SetPoint("CENTER", r.ring, "CENTER")
            fill:AddMaskTexture(r.hole)
            r["fill" .. side] = fill
        end
        r.label = r:CreateFontString(nil, "OVERLAY")
        r.label:SetPoint("BOTTOM", r.ring, "TOP", 0, 4)
    end,
}

local LAYOUT = {
    text = function(r) Font(r.text, S.Get("raidReminderTextFontSize")) end,
    timer = function(r)
        Font(r.label, S.Get("raidReminderTimerTextSize"))
        Font(r.number, S.Get("raidReminderTimerNumberSize"))
    end,
    icon = function(r)
        local s = S.Get("raidReminderIconSize")
        r.icon:SetSize(s, s)
        Font(r.label, S.Get("raidReminderIconTextSize"))
    end,
    bar = function(r)
        r.bar:SetSize(S.Get("raidReminderBarWidth"), S.Get("raidReminderBarHeight"))
        Font(r.label, S.Get("raidReminderBarTextSize"))
    end,
    circle = function(r)
        local s = S.Get("raidReminderCircleSize")
        -- A hole at least 2px across, or the mask stops reading as a ring.
        local thickness = math.min(S.Get("raidReminderCircleThickness"), s / 2 - 1)
        for _, part in ipairs({ r.ring, r.bg, r.fillL, r.fillR }) do part:SetSize(s, s) end
        r.clipL:SetSize(s / 2, s)
        r.clipR:SetSize(s / 2, s)
        r.hole:SetSize(s - 2 * thickness, s - 2 * thickness)
        Font(r.label, S.Get("raidReminderCircleTextSize"))
    end,
}

local function IconOf(sid)
    return sid and C_Spell.GetSpellTexture(sid)
end

local function Countdown(r, dur, tick)
    r.expires = GetTime() + dur
    r:SetScript("OnUpdate", function(self)
        local left = self.expires - GetTime()
        tick(self, left > 0 and left or 0)
    end)
end

local FILL = {
    text = function(r, d, text)
        r.text:SetText(text or "")
        local c = d.color
        r.text:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1, c and c.a or 1)
    end,
    timer = function(r, _, text, dur)
        r.label:SetText(text or "")
        r.shown = nil
        Countdown(r, dur, function(self, left)
            local sec = math.ceil(left)
            if sec ~= self.shown then
                self.shown = sec
                self.number:SetText(sec)
            end
        end)
    end,
    icon = function(r, d, text)
        r.icon:SetTexture(IconOf(d.spellID) or QUESTION_MARK)
        r.label:SetText(text or "")
    end,
    bar = function(r, _, text, dur)
        r.label:SetText(text or "")
        r.bar:SetMinMaxValues(0, dur)
        Countdown(r, dur, function(self, left) self.bar:SetValue(left) end)
    end,
    circle = function(r, d, text, dur)
        local icon = IconOf(d.spellID)
        r.caption = (icon and ("|T%s:0|t "):format(icon) or "") .. (text or "")
        local c = d.color or T.accent
        r.fillL:SetVertexColor(c.r, c.g, c.b)
        r.fillR:SetVertexColor(c.r, c.g, c.b)
        if d.color then r.label:SetTextColor(c.r, c.g, c.b) else r.label:SetTextColor(1, 1, 1) end
        r.shown = nil
        -- Truncated tenths, so 9.2 means at least 9.2 seconds left.
        Countdown(r, dur, function(self, left)
            SetSweep(self, (1 - left / dur) * 360)
            local tenth = math.floor(left * 10)
            if tenth ~= self.shown then
                self.shown = tenth
                self.label:SetFormattedText("%s (%.1f)", self.caption, tenth / 10)
            end
        end)
    end,
}

local function Restack(a)
    local y = 0
    for _, r in ipairs(a.active) do
        r:ClearAllPoints()
        r:SetPoint("TOP", a, "TOP", 0, y)
        y = y - r:GetHeight() - STACK_GAP
    end
end

local function Release(a, r)
    tDeleteItem(a.active, r)
    r:Hide()
    r:SetScript("OnUpdate", nil)
    if r.timer then r.timer:Cancel() end
    r.timer, r.entry, r.hideAfterCastID = nil, nil, nil
    a.pool[#a.pool + 1] = r
    if #a.active == 0 and not a.staged then a:SetFrameStrata("HIGH") end
    Restack(a)
end

local function Acquire(a)
    local r = table.remove(a.pool)
    if not r then
        r = CreateFrame("Frame", nil, a)
        BUILD[a.kind](r)
    end
    r:SetSize(Size(a.kind))
    LAYOUT[a.kind](r)
    a.active[#a.active + 1] = r
    return r
end

local function Place(a)
    local all = S.Get("raidReminderAnchorPos")
    local pos = all and all[a.kind]
    pos = pos or DEFAULT_POS[a.kind]
    Reminders.Stage.Place(a, { point = pos.point or "CENTER", relPoint = pos.relPoint or "CENTER", x = pos.x or 0,
        y = pos.y or 0 })
end

local function SavePos(kind, pos)
    local all = CopyTable(S.Get("raidReminderAnchorPos") or {})
    all[kind] = pos
    S.Set("raidReminderAnchorPos", all)
end

local function Restyle()
    for _, a in pairs(anchors) do
        a:SetSize(Size(a.kind))
        for _, list in ipairs({ a.pool, a.active }) do
            for _, r in ipairs(list) do
                r:SetSize(Size(a.kind))
                LAYOUT[a.kind](r)
            end
        end
        Restack(a)
    end
end

local function Build()
    if next(anchors) then return end
    for _, kind in ipairs(KINDS) do
        local a = CreateFrame("Frame", nil, UIParent)
        a.kind, a.pool, a.active = kind, {}, {}
        a:SetFrameStrata("HIGH")
        a:SetMovable(true)
        a:SetClampedToScreen(true)
        a:SetSize(Size(kind))
        Place(a)
        a.mover = UI.AttachMover(a, LABELS[kind], function(pos) SavePos(kind, pos) end, PAGE)
        anchors[kind] = a
    end
end

-- %name is the viewer's own name in class colour, %specicon their spec, %time the linger, {spell:ID} an icon and name.
local function Format(text, d)
    if type(text) ~= "string" or text == "" then return text end
    if text:find("%%name") then
        local name = UnitName("player") or ""
        local color = C_ClassColor.GetClassColor(UnitClassBase("player"))
        if color then name = color:WrapTextInColorCode(name) end
        text = text:gsub("%%name", name)
    end
    if text:find("%%specicon") then
        local index = C_SpecializationInfo.GetSpecialization()
        local icon = index and select(4, C_SpecializationInfo.GetSpecializationInfo(index))
        text = text:gsub("%%specicon", icon and ("|T%s:16|t"):format(icon) or "")
    end
    if text:find("%%time") then
        text = text:gsub("%%time", tostring(math.floor((d.dur or DEFAULT_DUR) + 0.5)))
    end
    return (text:gsub("{spell:(%d+)}", function(id)
        local sid = tonumber(id)
        local icon = IconOf(sid)
        return (icon and ("|T%s:16|t"):format(icon) or "") .. (C_Spell.GetSpellName(sid) or id)
    end))
end
RaidDisplay.Format = Format

local function UnitByName(name)
    if not name or name == "" then return nil end
    if UnitName("player") == name then return "player" end
    local prefix, count = "party", 4
    if IsInRaid() then prefix, count = "raid", MAX_RAID_MEMBERS end
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) and UnitName(unit) == name then return unit end
    end
end

-- LibGetFrame's scan never caches EllesmereUI's raid buttons (seen live on two accounts), so those are
-- looked up by their unit attribute when it finds nothing.
local ERF_BUTTONS
local function EllesmereFrame(unit)
    if not ERF_BUTTONS then
        ERF_BUTTONS = {}
        for i = 1, 40 do ERF_BUTTONS[#ERF_BUTTONS + 1] = "ERFFlatHeaderUnitButton" .. i end
        for g = 1, 8 do
            for i = 1, 5 do ERF_BUTTONS[#ERF_BUTTONS + 1] = "ERFGroupHeader" .. g .. "UnitButton" .. i end
        end
        for i = 1, 20 do ERF_BUTTONS[#ERF_BUTTONS + 1] = "ERFExtraFrame" .. i end
        for i = 1, 5 do ERF_BUTTONS[#ERF_BUTTONS + 1] = "ERFPartyHeaderUnitButton" .. i end
        ERF_BUTTONS[#ERF_BUTTONS + 1] = "ERFPartySelfButton"
    end
    for _, name in ipairs(ERF_BUTTONS) do
        local button = _G[name]
        if button and button:IsVisible() then
            local u = button:GetAttribute("unit")
            if type(u) == "string" and not issecretvalue(u) then
                if u == unit then return button end
                if unit == "player" then
                    local same = UnitIsUnit(u, "player")
                    if not issecretvalue(same) and same == true then return button end
                end
            end
        end
    end
end

local function GlowFrame(kind, unit)
    if kind == "nameplateGlow" then
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        return plate and (plate.UnitFrame or plate)
    end
    return LibStub("LibGetFrame-1.0").GetUnitFrame(unit) or EllesmereFrame(unit)
end

local function StopGlow(w)
    LibStub("LibCustomGlow-1.0").PixelGlow_Stop(w)
    if w.timer then w.timer:Cancel() end
    w:Hide()
    w:ClearAllPoints()
    w:SetParent(UIParent)
    w.timer, w.entry, w.hideAfterCastID = nil, nil, nil
    tDeleteItem(glows, w)
    glowPool[#glowPool + 1] = w
end

-- The glow sits on an overlay of our own, so nothing is left on the player's frame when it ends.
local function Glow(d, dur, entry)
    local unit = UnitByName(d.glowTarget)
    local target = unit and GlowFrame(d.type, unit)
    if not target then return end
    local w = table.remove(glowPool) or CreateFrame("Frame", nil, UIParent)
    w:SetParent(target)
    w:SetAllPoints(target)
    w:Show()
    w.entry, w.hideAfterCastID = entry, d.hideAfterCastID
    glows[#glows + 1] = w
    local c = d.color or GLOW_COLOR
    LibStub("LibCustomGlow-1.0").PixelGlow_Start(w, { c.r, c.g, c.b, 1 })
    w.timer = C_Timer.NewTimer(dur, function() StopGlow(w) end)
end

-- preview skips nothing the player would see; it replaces the last preview and sits above the editor.
function RaidDisplay.Show(entry, preview)
    local d = entry.display
    if not d then return end
    Build()
    local text = Format(d.text, d)
    local dur = d.dur and d.dur > 0 and d.dur or DEFAULT_DUR
    if d.type == "chat" then
        if text and text ~= "" then ns.Print(text) end
    elseif d.type == "nameplateGlow" or d.type == "raidframeGlow" then
        Glow(d, dur, entry)
    else
        local a = anchors[d.type]
        if not a then return end
        if preview then
            while #a.active > 0 do Release(a, a.active[#a.active]) end
            if not a.staged then a:SetFrameStrata("FULLSCREEN_DIALOG") end
        end
        local r = Acquire(a)
        FILL[d.type](r, d, text, dur)
        r.entry, r.hideAfterCastID = entry, d.hideAfterCastID
        r:Show()
        Restack(a)
        r.timer = C_Timer.NewTimer(dur, function() Release(a, r) end)
    end
    if d.sound and d.sound ~= "none" then UI.PlaySoundKey(d.sound) end
    if d.tts and text and text ~= "" then Reminders.Speak(text) end
end

-- An ability's own text, among the messages and in the ability's color.
function RaidDisplay.Ability(text, spellID, dur)
    RaidDisplay.Show({ display = { type = "text", text = text, color = Reminders.AbilityColor(spellID), dur = dur } })
end

local function Sample(kind)
    RaidDisplay.Show({ display = { type = kind, text = ns.L(LABELS[kind]), spellID = PREVIEW_SPELL,
        dur = PREVIEW_LOOP } }, true)
end

local function Preview()
    for _, kind in ipairs(KINDS) do Sample(kind) end
end

local function ReleaseAll(a)
    while #a.active > 0 do Release(a, a.active[#a.active]) end
end

local function Unlock()
    Build()
    for _, a in pairs(anchors) do a.mover:Show() end
    Preview()
    previewTicker = C_Timer.NewTicker(PREVIEW_LOOP, Preview)
end

local function Lock()
    if not previewTicker then return end
    previewTicker:Cancel()
    previewTicker = nil
    for _, a in pairs(anchors) do
        a.mover:Hide()
        ReleaseAll(a)
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_LOGIN")
watch:RegisterEvent("ENCOUNTER_END")
watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
watch:SetScript("OnEvent", function(_, event, _, _, spellID)
    if event == "PLAYER_LOGIN" then return Build() end
    if event == "ENCOUNTER_END" then
        if previewTicker then return end
        for _, a in pairs(anchors) do ReleaseAll(a) end
        while #glows > 0 do StopGlow(glows[#glows]) end
        return
    end
    for _, a in pairs(anchors) do
        for i = #a.active, 1, -1 do
            if a.active[i].hideAfterCastID == spellID then Release(a, a.active[i]) end
        end
    end
    for i = #glows, 1, -1 do
        if glows[i].hideAfterCastID == spellID then StopGlow(glows[i]) end
    end
end)

S.OnChange(function(key)
    if key == "raidReminderAnchorPos" then
        for _, a in pairs(anchors) do Place(a) end
    else
        Restyle()
    end
end)
ns.OnApply(function()
    Restyle()
    for _, a in pairs(anchors) do Place(a) end
end)
hooksecurefunc(ns, "ShowUnlockMode", Unlock)
hooksecurefunc(ns, "HideUnlockMode", Lock)

for _, kind in ipairs(KINDS) do
    local ticker
    Reminders.Stage.Add("raid:" .. kind, {
        On = function() return S.Get("enabled") end,
        Show = function()
            Sample(kind)
            ticker = C_Timer.NewTicker(PREVIEW_LOOP, function() Sample(kind) end)
        end,
        Hide = function()
            ticker:Cancel()
            ReleaseAll(anchors[kind])
        end,
        Frame = function() return anchors[kind] end,
        Extent = function()
            local width, height = Size(kind)
            return width / 2, width / 2, height / 2, height / 2
        end,
    })
end
