-- BossTimeline.lua: a boss's fight laid out from the pull, with a lane for each ability and one for what you would press.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local MEDIA = ns.MEDIA

local PAD, GUTTER, END_ROOM = 14, 270, 22
local BAR_H, RULER_H, PRESS_H, LANE_H = 48, 22, 50, 34
local MARK, PRESS_ICON, RING = 22, 32, 36
local STEPS, STEP_ROOM = { 10, 20, 30, 60 }, 44
local LANE_FILL, LANE_HOVER = 0.16, 0.06
local OFF_ALPHA, COVERED_ALPHA, NONE_ALPHA = 0.4, 0.35, 0.6
local CROP, CROP_HIGH = 0.08, 0.92
local WHITE = { r = 1, g = 1, b = 1 }
local GOLD = { r = 1, g = 0.79, b = 0.31 }

local TEXT_PRESS = ns.L("You Press")
local TEXT_FIRST_READY = ns.L("The first defensive on your preset that is ready.")
local TEXT_COVERED = ns.L("Still covered by the last one, so nothing is called.")
local TEXT_NOTHING = ns.L("Nothing Ready")
local TEXT_NOTHING_HELP = ns.L("Every defensive on the preset is still on cooldown by then.")
local TEXT_FOR = ns.L("%s at %s")
local TEXT_COOLDOWNS = ns.L("Worked out from base cooldowns. Talents that shorten one are not counted, so you may have "
    .. "more ready than this.")
local RED = "|cffff6060%s|r"
local TEXT_NO_CASTS = ns.L("No timing for this one")
local TEXT_NO_TIMINGS = ns.L("We have no timings for this boss yet, so its timeline is empty.")

local Timeline = {}
Reminders.BossTimeline = Timeline
Timeline.GOLD, Timeline.BAR_H = GOLD, BAR_H

local function Clock(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60))
end
Timeline.Clock = Clock

local function Panel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    ns.Solid(panel, "BACKGROUND", T.panel, 1):SetAllPoints()
    ns.Border(panel)
    return panel
end
Timeline.Panel = Panel

local function Line(layer, color, alpha)
    return function(p) return ns.Solid(p, layer, color, alpha) end
end

local function NewLane(panel)
    local lane = CreateFrame("Button", nil, panel)
    lane:SetHeight(LANE_H)
    lane.fill = ns.Solid(lane, "BACKGROUND", T.accent, LANE_FILL)
    lane.fill:SetAllPoints()
    lane.hover = ns.Solid(lane, "HIGHLIGHT", T.fg, LANE_HOVER)
    lane.hover:SetAllPoints()
    local line = ns.Solid(lane, "BORDER", T.line, 1)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    ns.Hairline(line, "h")
    lane.edge = lane:CreateTexture(nil, "ARTWORK", nil, 1)
    lane.edge:SetSize(MARK, MARK)
    lane.edge:SetPoint("LEFT", PAD, 0)
    lane.icon = lane:CreateTexture(nil, "ARTWORK", nil, 2)
    lane.icon:SetSize(MARK - 2, MARK - 2)
    lane.icon:SetPoint("CENTER", lane.edge)
    lane.icon:SetTexCoord(CROP, CROP_HIGH, CROP, CROP_HIGH)
    lane.toggle = UI.BuildToggleControl(lane, nil, function() return lane.on end, function(v) lane.onToggle(v) end)
    lane.toggle:SetPoint("RIGHT", lane, "LEFT", GUTTER - PAD, 0)
    lane.title = ns.Font(lane, 13)
    lane.title:SetPoint("LEFT", lane.edge, "RIGHT", 8, 0)
    lane.title:SetPoint("RIGHT", lane.toggle, "LEFT", -8, 0)
    lane.title:SetJustifyH("LEFT")
    lane.title:SetWordWrap(false)
    lane:SetScript("OnClick", function(self) self.onSelect() end)
    return lane
end

local function NewMark(layer)
    return function(lane)
        local mark = lane:CreateTexture(nil, "ARTWORK", nil, layer)
        if layer == 2 then mark:SetTexCoord(CROP, CROP_HIGH, CROP, CROP_HIGH) end
        return mark
    end
end

function Timeline.NewPress(lane)
    local press = CreateFrame("Frame", nil, lane)
    press:SetSize(PRESS_ICON, PRESS_ICON)
    press:EnableMouse(true)
    press.icon = press:CreateTexture(nil, "ARTWORK")
    press.icon:SetAllPoints()
    press.icon:SetTexCoord(CROP, CROP_HIGH, CROP, CROP_HIGH)
    local mask = press:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle_mask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints()
    press.icon:AddMaskTexture(mask)
    press.ring = press:CreateTexture(nil, "OVERLAY")
    press.ring:SetTexture(MEDIA .. "circle_ring.tga", nil, nil, "TRILINEAR")
    press.ring:SetPoint("CENTER")
    return press
end

-- One without a place on the timeline: gold when it is one to press, grey when it is not.
function Timeline.KeepPress(parent, sid, size, bright)
    local press = UI.Keep(parent, "press", Timeline.NewPress)
    local color = bright and GOLD or T.muted
    press:EnableMouse(false)
    press:SetSize(size, size)
    press.icon:SetTexture(Reminders.Pick.Texture(sid))
    press.icon:SetDesaturated(not bright)
    press.ring:SetSize(size + 3, size + 3)
    press.ring:SetVertexColor(color.r, color.g, color.b)
    press:SetAlpha(bright and 1 or 0.6)
    return press
end

local function NewMarker(over)
    local marker = CreateFrame("Frame", nil, over)
    marker:SetWidth(2)
    ns.Solid(marker, "ARTWORK", WHITE, 1):SetAllPoints()
    marker.tag = ns.Solid(marker, "ARTWORK", WHITE, 1)
    marker.tag:SetSize(38, 18)
    marker.tag:SetPoint("TOP", 0, -2)
    marker.time = ns.Font(marker, 12, nil, T.bg)
    marker.time:SetPoint("CENTER", marker.tag)
    marker:SetScript("OnUpdate", function(self)
        local at = Reminders.Rehearsal.Elapsed()
        self:SetAlpha(at and 1 or 0)
        if not at then return end
        self:SetPoint("TOPLEFT", GUTTER + at * self.scale, -BAR_H)
        self.time:SetText(Clock(at))
    end)
    return marker
end

local function Ruler(panel, length, scale, height)
    local step
    for _, s in ipairs(STEPS) do
        step = s
        if s * scale >= STEP_ROOM then break end
    end
    for at = step, length, step do
        local label = UI.KeepFont(panel, "tick", 11, nil, T.muted)
        label:SetPoint("CENTER", panel, "TOPLEFT", GUTTER + at * scale, -BAR_H - RULER_H / 2)
        label:SetText(Clock(at))
        local grid = UI.Keep(panel, "grid", Line("BACKGROUND", T.line, 0.6))
        grid:SetPoint("TOPLEFT", GUTTER + at * scale, -BAR_H - RULER_H)
        grid:SetSize(1, height - BAR_H - RULER_H)
    end
end

local function PressLane(panel, view, scale)
    local lane = UI.Keep(panel, "pressLane", function(p)
        local f = CreateFrame("Frame", nil, p)
        f:SetHeight(PRESS_H)
        ns.Solid(f, "BACKGROUND", GOLD, 0.08):SetAllPoints()
        return f
    end)
    lane:SetPoint("TOPLEFT", 0, -BAR_H - RULER_H)
    lane:SetPoint("TOPRIGHT", 0, -BAR_H - RULER_H)
    local title = UI.KeepFont(lane, "title", 14, nil, GOLD)
    title:SetPoint("LEFT", PAD, 0)
    title:SetText(TEXT_PRESS)
    if #view.presetOrder > 0 then
        local preset = UI.KeepDropdown(lane, "preset", 150, view.presets, view.presetOrder, view.getPreset, view.setPreset)
        preset:SetPoint("RIGHT", lane, "LEFT", GUTTER - PAD, 0)
        ns.Tooltip(preset, "Cooldown Preset", "Which of your spec's presets this boss calls its defensives from. An "
            .. "ability's own settings can pick another.")
    end
    for _, cast in ipairs(view.forecast) do
        local press = UI.Keep(lane, "press", Timeline.NewPress)
        press:SetPoint("CENTER", lane, "LEFT", GUTTER + cast.at * scale, 0)
        press.icon:SetShown(cast.pick ~= nil)
        if cast.pick then press.icon:SetTexture(Reminders.Pick.Texture(cast.pick)) end
        press:SetAlpha(cast.pick and (cast.covered and COVERED_ALPHA or 1) or NONE_ALPHA)
        local color, size = cast.pick and GOLD or T.muted, cast.pick and RING or MARK
        press.ring:SetSize(size, size)
        press.ring:SetVertexColor(color.r, color.g, color.b)
        local when = TEXT_FOR:format(C_Spell.GetSpellName(cast.spellID) or "", Clock(cast.at))
        ns.Tooltip(press, cast.pick and (C_Spell.GetSpellName(cast.pick) or "") or TEXT_NOTHING, when .. "\n\n"
            .. (cast.covered and TEXT_COVERED or cast.pick and TEXT_FIRST_READY or TEXT_NOTHING_HELP) .. "\n\n"
            .. TEXT_COOLDOWNS)
    end
end

local function Marks(lane, ability, scale)
    local calls = ability.on and not ability.blocked
    for _, at in ipairs(ability.times) do
        local edge = UI.Keep(lane, "markEdge", NewMark(1))
        edge:SetSize(MARK, MARK)
        edge:SetPoint("CENTER", lane, "LEFT", GUTTER + at * scale, 0)
        edge:SetColorTexture(ability.color.r, ability.color.g, ability.color.b, 1)
        edge:SetAlpha(calls and 1 or 0)
        local icon = UI.Keep(lane, "markIcon", NewMark(2))
        icon:SetSize(MARK - 3, MARK - 3)
        icon:SetPoint("CENTER", edge)
        icon:SetTexture(ability.icon)
        icon:SetDesaturated(not calls)
        icon:SetAlpha(calls and 1 or OFF_ALPHA)
    end
end

local function Lane(panel, y, ability, view, scale)
    local lane = UI.Keep(panel, "lane", NewLane)
    lane:SetPoint("TOPLEFT", 0, y)
    lane:SetPoint("TOPRIGHT", 0, y)
    lane.ability, lane.on = ability, ability.on
    lane.onSelect = function() view.onSelect(ability) end
    lane.onToggle = function(v) view.onToggle(ability, v) end
    lane.toggle._refreshValue()
    lane.fill:SetShown(ability.spellID == view.selected)
    lane.edge:SetColorTexture(ability.color.r, ability.color.g, ability.color.b, 1)
    lane.edge:SetAlpha(ability.on and 1 or 0)
    lane.icon:SetTexture(ability.icon)
    lane.icon:SetDesaturated(not ability.on)
    lane.icon:SetAlpha(ability.on and 1 or OFF_ALPHA)
    local c = ability.on and T.fg or T.muted
    lane.title:SetTextColor(c.r, c.g, c.b, 1)
    lane.title:SetText(ability.title)
    ns.Tooltip(lane, ability.title, ability.blocked and RED:format(ability.blocked) .. "\n\n" .. ability.tip
        or ability.tip)
    if ability.times then
        Marks(lane, ability, scale)
    elseif view.length or ability.blocked then
        local none = UI.KeepFont(lane, "none", 11, nil, T.muted)
        none:SetPoint("LEFT", GUTTER, 0)
        none:SetText(ability.blocked and RED:format(ability.blocked) or TEXT_NO_CASTS)
    end
    return y - LANE_H
end

local function Connectors(over, view, scale, laneY)
    for _, cast in ipairs(view.forecast) do
        local top = -BAR_H - RULER_H - PRESS_H / 2 - RING / 2
        local bottom = laneY[cast.spellID] - (LANE_H - MARK) / 2
        if cast.pick and not cast.covered then
            local link = UI.Keep(over, "link", Line("ARTWORK", GOLD, 0.5))
            link:SetPoint("TOPLEFT", GUTTER + cast.at * scale, top)
            link:SetSize(1, top - bottom)
        end
    end
end

-- view: enc; abilities = { { spellID, title, icon, color, on, tip, times = seconds from the pull or nil,
-- blocked = why one that is on can't be called }, ... };
-- length = seconds laid out, or nil without timings; forecast from Forecast.Build; selected = a spell ID; presets,
-- presetOrder, getPreset and setPreset; onSelect(ability) and onToggle(ability, on). The bar along the top is left for
-- the page to fill. Returns the panel.
function Timeline.Build(parent, view)
    local panel = UI.Keep(parent, "bossTimeline", Panel)
    local height = BAR_H + RULER_H + PRESS_H + #view.abilities * LANE_H
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("TOPRIGHT")
    panel:SetHeight(height)
    local over = UI.Keep(panel, "over", function(p) return CreateFrame("Frame", nil, p) end)
    over:SetAllPoints(panel)
    over:SetFrameLevel(panel:GetFrameLevel() + 8)

    local scale = (parent:GetWidth() - GUTTER - END_ROOM) / (view.length or 1)
    if view.length then
        Ruler(panel, view.length, scale, height)
    else
        local none = UI.KeepFont(panel, "noTimings", 12, nil, T.muted)
        none:SetPoint("LEFT", panel, "TOPLEFT", GUTTER, -BAR_H - RULER_H / 2)
        none:SetText(TEXT_NO_TIMINGS)
    end
    PressLane(panel, view, scale)
    local y, laneY = -BAR_H - RULER_H - PRESS_H, {}
    for _, ability in ipairs(view.abilities) do
        laneY[ability.spellID] = y
        y = Lane(panel, y, ability, view, scale)
    end
    Connectors(over, view, scale, laneY)
    if view.enc and Reminders.Rehearsal.Boss() == view.enc then
        local marker = UI.Keep(over, "marker", NewMarker)
        marker.scale = scale
        marker:SetHeight(height - BAR_H)
        marker:SetPoint("TOPLEFT", GUTTER, -BAR_H)
    end
    return panel
end
