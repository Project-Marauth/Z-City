--- Project: Resilience voice chat indicator in the style of the campaign's cinematic screens: the names of the people talking, set wide in the lower right with a small level meter, fading in and out instead of the stock voice panels.
zb = zb or {}
zb.voice = zb.voice or {}

--- Warm off-white of a speaker's name.
local colorInk = Color(236, 230, 218)

--- Muted amber of the level meter.
local colorAmber = Color(212, 158, 88)

--- Colour of the name of a speaker who is dead or spectating.
local colorAsh = Color(158, 154, 146)

--- Seconds a name takes to fade in and to fade out.
local FADE_IN = 0.25
local FADE_OUT = 0.4

--- Most names shown at once, newest at the bottom.
local MAX_SHOWN = 8

--- Bars of the level meter beside each name.
local METER_BARS = 4

---@type table[]
zb.voice.entries = zb.voice.entries or {}

---@type table<string, table>
local glyphCache = {}

local glyphCacheSize = 0

--- Returns a size in pixels scaled from a 1080p screen.
---@param px number
---@return number
local function Scale(px)
    return math.Round(px * ScrH() / 1080)
end

--- Creates the indicator's font at the current resolution and forgets the measured text of the old one.
local function CreateFonts()
    surface.CreateFont("ZB_Voice.Name", {font = "Roboto", size = Scale(18), weight = 500, antialias = true, extended = true})

    glyphCache = {}
    glyphCacheSize = 0
end

CreateFonts()

hook.Add("OnScreenSizeChanged", "zb.voice.Fonts", CreateFonts)

--- Eases a value between 0 and 1 so it starts and settles gently.
---@param fraction number
---@return number
local function Smooth(fraction)
    fraction = math.Clamp(fraction, 0, 1)

    return fraction * fraction * (3 - 2 * fraction)
end

--- Returns the characters of a name with their widths, measured once and kept.
---@param text string
---@return table glyphs Each with char and width, plus the total width and the height of the line.
local function GetGlyphs(text)
    local glyphs = glyphCache[text]

    if ( glyphs ) then return glyphs end

    if ( glyphCacheSize > 128 ) then
        glyphCache = {}
        glyphCacheSize = 0
    end

    surface.SetFont("ZB_Voice.Name")

    local _, height = surface.GetTextSize("W")

    glyphs = {height = height, total = 0}

    for _, code in utf8.codes(text) do
        local char = utf8.char(code)
        local width = surface.GetTextSize(char)

        table.insert(glyphs, {char = char, width = width})
        glyphs.total = glyphs.total + width
    end

    glyphCache[text] = glyphs
    glyphCacheSize = glyphCacheSize + 1

    return glyphs
end

--- Draws a name with extra space between its letters, right-aligned on a point, with a soft shadow under it.
---@param text string
---@param right number
---@param y number Centre of the line.
---@param color Color
---@param spacing number
local function DrawTrackedRight(text, right, y, color, spacing)
    local glyphs = GetGlyphs(text)
    local width = glyphs.total + spacing * math.max(#glyphs - 1, 0)
    local textY = math.Round(y - glyphs.height * 0.5)
    local shadow = math.max(1, Scale(2))

    surface.SetFont("ZB_Voice.Name")

    for pass = 1, 2 do
        local offset = pass == 1 and shadow or 0
        local cursor = right - width

        if ( pass == 1 ) then
            surface.SetTextColor(0, 0, 0, color.a * 0.5)
        else
            surface.SetTextColor(color.r, color.g, color.b, color.a)
        end

        for _, glyph in ipairs(glyphs) do
            surface.SetTextPos(math.Round(cursor + offset), textY + offset)
            surface.DrawText(glyph.char)
            cursor = cursor + glyph.width + spacing
        end
    end
end

--- Returns the entry of a speaker, if they are on the list.
---@param ply Player
---@return table|nil
local function FindEntry(ply)
    for _, entry in ipairs(zb.voice.entries) do
        if ( entry.ply == ply ) then
            return entry
        end
    end
end

--- Puts a speaker on the list, or brings back one who was fading out.
---@realm client
---@param ply Player
function zb.voice.Start(ply)
    if ( !IsValid(ply) ) then return end

    local entry = FindEntry(ply)

    if ( entry ) then
        if ( entry.endedAt ) then
            entry.endedAt = nil
            entry.startedAt = RealTime() - FADE_IN * entry.alpha
        end

        return
    end

    table.insert(zb.voice.entries, {
        ply = ply,
        name = string.upper(ply:Nick()),
        startedAt = RealTime(),
        level = 0,
        alpha = 0,
    })
end

--- Starts fading a speaker out once they stop talking.
---@realm client
---@param ply Player
function zb.voice.End(ply)
    local entry = FindEntry(ply)

    if ( entry and !entry.endedAt ) then
        entry.endedAt = RealTime()
    end
end

--- The gamemode table, which is GAMEMODE once the gamemode has loaded and this file is reloaded on its own.
local gamemodeTable = GM or GAMEMODE

--- Shows a speaker the way the campaign's screens would, in place of the stock voice panel; players the server's rules hide never reach here, since those hooks stop the call first.
---@param ply Player
function gamemodeTable:PlayerStartVoice(ply)
    zb.voice.Start(ply)
end

--- Fades a speaker out when they stop talking.
---@param ply Player
function gamemodeTable:PlayerEndVoice(ply)
    zb.voice.End(ply)
end

--- Updates every entry's fade and level, and drops the ones that have faded out, left or stopped talking without saying so.
local function UpdateEntries()
    local now = RealTime()
    local entries = zb.voice.entries

    for i = #entries, 1, -1 do
        local entry = entries[i]
        local ply = entry.ply

        if ( !IsValid(ply) ) then
            table.remove(entries, i)

            continue
        end

        if ( !entry.endedAt and !ply:IsSpeaking() and now - entry.startedAt > 1 ) then
            entry.endedAt = now
        end

        if ( entry.endedAt ) then
            entry.alpha = math.min(entry.alpha, 1 - Smooth((now - entry.endedAt) / FADE_OUT))
        else
            entry.alpha = Smooth((now - entry.startedAt) / FADE_IN)
        end

        if ( entry.endedAt and entry.alpha <= 0 ) then
            table.remove(entries, i)

            continue
        end

        local target = ply:IsSpeaking() and math.Clamp(ply:VoiceVolume() * 4, 0, 1) or 0

        entry.level = Lerp(math.min(FrameTime() * 14, 1), entry.level, target)
    end
end

--- Draws a small level meter of thin upright bars, each moving a little out of step with the others.
---@param right number
---@param y number Centre of the meter.
---@param level number From 0 to 1.
---@param alpha number From 0 to 1.
---@param seed number
local function DrawMeter(right, y, level, alpha, seed)
    local barW = math.max(2, Scale(2))
    local gap = Scale(3)
    local maxH = Scale(16)
    local minH = math.max(2, Scale(2))
    local now = RealTime()

    surface.SetDrawColor(colorAmber.r, colorAmber.g, colorAmber.b, 230 * alpha)

    for i = 1, METER_BARS do
        local wobble = 0.55 + 0.45 * math.abs(math.sin(now * (7 + i * 2.3) + seed + i))
        local barH = math.Round(math.max(minH, maxH * level * wobble))
        local x = right - (METER_BARS - i + 1) * (barW + gap) + gap

        surface.DrawRect(x, math.Round(y - barH * 0.5), barW, barH)
    end
end

--- Draws the names of the people talking in the lower right, newest at the bottom, each with its level meter.
function zb.voice.Draw()
    UpdateEntries()

    local entries = zb.voice.entries

    if ( #entries == 0 ) then return end

    local w, h = ScrW(), ScrH()
    local right = w - Scale(48)
    local bottom = h * 0.78
    local rowH = Scale(32)
    local meterW = METER_BARS * (math.max(2, Scale(2)) + Scale(3))
    local first = math.max(1, #entries - MAX_SHOWN + 1)
    local row = 0

    for i = #entries, first, -1 do
        local entry = entries[i]
        local alpha = entry.alpha
        local y = bottom - row * rowH
        local slide = Scale(14) * (1 - alpha)
        local bAlive = entry.ply:Alive() and entry.ply:Team() != TEAM_SPECTATOR
        local color = bAlive and colorInk or colorAsh

        DrawMeter(right + slide, y, entry.level, alpha, entry.ply:EntIndex())
        DrawTrackedRight(entry.name, right + slide - meterW - Scale(12), y, Color(color.r, color.g, color.b, 255 * alpha), Scale(4))

        row = row + 1
    end
end

hook.Add("HUDPaint", "zb.voice.Draw", zb.voice.Draw)

if ( IsValid(g_VoicePanelList) ) then
    g_VoicePanelList:Clear()
end
