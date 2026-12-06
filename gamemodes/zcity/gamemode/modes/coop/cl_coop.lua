MODE.name = "coop"

local MODE = MODE

zb = zb or {}
zb.coop = zb.coop or {}

--- Warm off-white of the campaign's titles and credits.
local colorInk = Color(236, 230, 218)

--- Muted amber of small headings, the one accent of the campaign's screens.
local colorAmber = Color(212, 158, 88)

--- Colour of secondary text.
local colorAsh = Color(158, 154, 146)

--- Colour of the title when the squad is lost.
local colorLost = Color(196, 84, 72)

--- Colour of the marker over Freeman, the orange of his suit.
local colorFreeman = Color(226, 150, 70)

--- Halo colours Freeman sees on the squad, from the worst condition up: the status palette's red, orange and green.
local CONDITION_COLORS = {
    {limit = 0.34, color = Color(224, 100, 100)},
    {limit = 0.67, color = Color(255, 134, 44)},
    {limit = math.huge, color = Color(82, 199, 133)},
}

--- Aspect ratio the letterbox frames the screen to.
local LETTERBOX_RATIO = 2.39

--- Seconds into the round of each beat of the opening: the black lifts, the title leaves, the bars and the grade let go.
local INTRO = {
    blackFrom = 5,
    blackTo = 7.5,
    titleOutFrom = 7.5,
    titleOutTo = 8.5,
    roleFrom = 6.5,
    roleTo = 10,
    barsFrom = 10,
    barsTo = 12,
    shotFrom = 5,
    shotTo = 10,
    gradeTo = 13,
}

--- Seconds the letterbox takes to close in or open when a player dies, respawns or the map ends.
local HOLD_TIME = 1.6

--- How far the letterbox and grade close in while a dead player waits to rejoin, lighter than the end of a map so the long wait stays easy on the eye.
local DEAD_HOLD = 0.6

--- Sounds of the campaign's cinematic moments, all from Half-Life 2 and Garry's Mod's own content.
local SOUNDS = {
    titleHit = "ambient/atmosphere/cave_hit2.wav",
    pictureUp = "ambient/wind/wind_hit1.wav",
    death = "ambient/atmosphere/hole_hit3.wav",
    complete = "ambient/atmosphere/cave_hit4.wav",
    completeTail = "ambient/levels/labs/teleport_postblast_winddown1.wav",
    lost = "ambient/atmosphere/hole_hit1.wav",
    lostTail = "ambient/levels/citadel/strange_talk5.wav",
    credit = "ui/buttonrollover.wav",
    transition = "ambient/levels/labs/teleport_preblast_suckin1.wav",
    heartbeat = "player/heartbeat1.wav",
    respawn = "ambient/wind/wind_snippet2.wav",
    arrival = "music/stingers/industrial_suspense1.wav",
}

--- Seconds left on the exit countdown when the bars start closing in and the heartbeat starts.
local COUNTDOWN_WARNING = 10

--- How far the letterbox closes in over the last seconds of the exit countdown and while a big enemy is named.
local COUNTDOWN_HOLD = 0.35
local ARRIVAL_HOLD = 0.45

--- Seconds a big enemy's name stays on screen.
local ARRIVAL_TIME = 5

--- Seconds a player who rejoins the squad takes to fade in from black.
local RESPAWN_FADE = 1.5

--- Sounds of the opening, by seconds into the round: a low hit as a chapter's title lands and a gust as the picture comes up.
local INTRO_CUES = {
    {at = 1.6, sound = SOUNDS.titleHit, volume = 0.55, bChapterOnly = true},
    {at = INTRO.blackFrom, sound = SOUNDS.pictureUp, volume = 0.3},
}

--- How many units make one metre on the markers.
local UNITS_PER_METRE = 52.49

--- Chapter numbers as words, for the chapter card.
local NUMBER_WORDS = {"ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN"}

local vehicleMarker = CreateClientConVar("zb_coop_vehicle_marker", "1", true, false, "As Freeman in Half-Life 2 CO-OP, show the marker back to a vehicle you left behind", 0, 1)

local freemanMarker = CreateClientConVar("zb_coop_freeman_marker", "1", true, false, "Show the marker over Freeman in Half-Life 2 CO-OP", 0, 1)

local squadHalos = CreateClientConVar("zb_coop_squad_halos", "1", true, false, "As Freeman in Half-Life 2 CO-OP, outline the squad in colours that show how hurt they are", 0, 1)

local exitMarker = CreateClientConVar("zb_coop_exit_marker", "1", true, false, "Show the marker pointing to the exit in Half-Life 2 CO-OP", 0, 1)

local cinematicGrade = CreateClientConVar("zb_coop_cinematic_grade", "1", true, false, "Grade the colours of the picture during the cinematic moments of Half-Life 2 CO-OP", 0, 1)

local cinematicCamera = CreateClientConVar("zb_coop_cinematic_camera", "1", true, false, "Fly the camera in at the start of a map and pull it away behind the closing credits in Half-Life 2 CO-OP", 0, 1)

--- Directions the opening shot tries around the player's aim, in degrees of yaw, the straightest first.
local SHOT_OFFSETS = {0, -25, 25, -45, 45}

--- Pitch the opening shot rises at from the player's eyes, negative being up.
local SHOT_PITCH = -22

--- Farthest the opening shot starts from the player's eyes, and the shortest flight worth taking.
local SHOT_REACH = 720
local SHOT_MIN = 160

--- Directions the closing shot tries for its crane up and back, as pitch and yaw away from the view.
local CRANE_DIRECTIONS = {
    {pitch = -35, yaw = 180},
    {pitch = -35, yaw = 150},
    {pitch = -35, yaw = 210},
    {pitch = -80, yaw = 180},
}

--- Farthest the closing shot cranes away from where the view was, and the shortest crane worth taking.
local CRANE_REACH = 520
local CRANE_MIN = 80

--- Half size of the box the camera's path is traced with, and how far the camera keeps from what the trace hits.
local CAMERA_HULL = Vector(10, 10, 10)
local CAMERA_MARGIN = 24

local filmGrain = CreateClientConVar("zb_coop_grain", "0", true, false, "Lay a light film grain over the picture in Half-Life 2 CO-OP", 0, 1)

local castShown = CreateClientConVar("zb_coop_cast_shown", "0", false, false, "Whether this game session has already credited the squad in a Half-Life 2 CO-OP opening", 0, 1)

local softFocus = CreateClientConVar("zb_coop_soft_focus", "1", true, false, "Soften the top and bottom of the picture during the cinematic moments of Half-Life 2 CO-OP", 0, 1)

--- Side in pixels of the square of grain tiled over the screen.
local GRAIN_SIZE = 256

--- Times a second the grain moves, the frame rate of film.
local GRAIN_RATE = 24

--- Strength of the grain during play and during the cinematic moments, as the alpha of its specks.
local GRAIN_PLAY = 7
local GRAIN_CINEMATIC = 16

local blurMaterial = Material("pp/blurscreen")

---@type table<string, table>
local glyphCache = {}

local glyphCacheSize = 0

--- Returns a size in pixels scaled from a 1080p screen.
---@param px number
---@return number
local function Scale(px)
    return math.Round(px * ScrH() / 1080)
end

--- Creates the campaign's own fonts at the current resolution and forgets the measured text of the old ones.
local function CreateFonts()
    surface.CreateFont("ZB_CoopCine.Title", {font = "Roboto Lt", size = Scale(62), weight = 300, antialias = true, extended = true})
    surface.CreateFont("ZB_CoopCine.Label", {font = "Roboto", size = Scale(19), weight = 500, antialias = true, extended = true})
    surface.CreateFont("ZB_CoopCine.Subtitle", {font = "Roboto Lt", size = Scale(28), weight = 300, antialias = true, extended = true})
    surface.CreateFont("ZB_CoopCine.Credit", {font = "Roboto Lt", size = Scale(26), weight = 300, antialias = true, extended = true})
    surface.CreateFont("ZB_CoopCine.Small", {font = "Roboto", size = Scale(15), weight = 400, antialias = true, extended = true})

    glyphCache = {}
    glyphCacheSize = 0
end

CreateFonts()

--- Plays one of the campaign's sounds to the local player alone, at the same loudness wherever they are.
---@param path string
---@param volume number|nil From 0 to 1, full when left out.
---@param pitch number|nil
local function PlayCue(path, volume, pitch)
    if ( !IsValid(lply) ) then return end

    lply:EmitSound(path, 0, pitch or 100, volume or 1, CHAN_STATIC)
end

local cueRound

---@type table<number, boolean>
local cuesPlayed = {}

--- Plays the sounds of the opening as their moments come, each once a round, and skips the ones a player joining late has already missed.
---@param now number Seconds since the round started.
local function PlayIntroCues(now)
    if ( cueRound != zb.coop.introStart ) then
        cueRound = zb.coop.introStart
        cuesPlayed = {}
    end

    for index, cue in ipairs(INTRO_CUES) do
        if ( cuesPlayed[index] or now < cue.at ) then continue end

        cuesPlayed[index] = true

        if ( now < cue.at + 1 and (!cue.bChapterOnly or zb.coop.IsChapterStart()) ) then
            PlayCue(cue.sound, cue.volume)
        end
    end
end

hook.Add("OnScreenSizeChanged", "zb.coop.CinematicFonts", CreateFonts)

if ( IsValid(hmcdEndMenu) ) then
    hmcdEndMenu:Remove()
    hmcdEndMenu = nil
end

net.Receive("coop_start", function()
    surface.PlaySound("hl2mode1.wav")
    zb.RemoveFade()
    hg.DynaMusic:Start("hl_coop")
    zb.coop.result = nil
    zb.coop.arrival = nil
    zb.coop.introStart = CurTime()
end)

net.Receive("zb.coop.arrival", function()
    zb.coop.arrival = {
        name = net.ReadString(),
        at = RealTime(),
    }

    if ( zb.coop.IsSquadAlive(lply) ) then
        PlayCue(SOUNDS.arrival, 0.5)
    end
end)

net.Receive("zb.coop.result", function()
    local result = {
        bCompleted = net.ReadBool(),
        map = net.ReadString(),
        nextMap = net.ReadString(),
        duration = net.ReadUInt(20),
        players = {},
        receivedAt = RealTime(),
    }

    for _ = 1, net.ReadUInt(6) do
        table.insert(result.players, {
            name = net.ReadString(),
            kills = net.ReadUInt(16),
            deaths = net.ReadUInt(16),
            bReached = net.ReadBool(),
        })
    end

    zb.coop.result = result

    if ( zb.coop.lastViewOrigin ) then
        result.viewOrigin = zb.coop.lastViewOrigin
        result.viewAngles = zb.coop.lastViewAngles
    end

    PlayCue(result.bCompleted and SOUNDS.complete or SOUNDS.lost, 0.7)

    timer.Simple(0.8, function()
        if ( zb.coop.result != result ) then return end

        PlayCue(result.bCompleted and SOUNDS.completeTail or SOUNDS.lostTail, 0.4)
    end)
end)

--- Returns a colour with a different alpha, leaving the original alone.
---@param color Color
---@param alpha number
---@return Color
local function WithAlpha(color, alpha)
    return Color(color.r, color.g, color.b, alpha)
end

--- Eases a value between 0 and 1 so it starts and settles gently.
---@param fraction number
---@return number
local function Smooth(fraction)
    fraction = math.Clamp(fraction, 0, 1)

    return fraction * fraction * (3 - 2 * fraction)
end

--- Returns how far a moment is through an eased ramp from one time to another, from 0 before it to 1 after it.
---@param now number
---@param from number
---@param to number
---@return number
local function Ramp(now, from, to)
    return Smooth((now - from) / (to - from))
end

--- Returns the title lines of a map: the chapter heading and its name, or a plain campaign heading off the Half-Life 2 maps.
---@param map string|nil
---@return string heading
---@return string title
local function GetChapterTitle(map)
    local number, name = zb.coop.GetChapter(map)

    if ( number ) then
        return "CHAPTER " .. (NUMBER_WORDS[number] or number), string.upper(name)
    end

    return "CAMPAIGN", string.upper(map or game.GetMap())
end

--- Returns the characters of a text in a font with their widths, measured once and kept.
---@param text string
---@param font string
---@return table glyphs Each with char and width, plus the height of the line.
local function GetGlyphs(text, font)
    local key = font .. "\0" .. text
    local glyphs = glyphCache[key]

    if ( glyphs ) then return glyphs end

    if ( glyphCacheSize > 256 ) then
        glyphCache = {}
        glyphCacheSize = 0
    end

    surface.SetFont(font)

    local _, height = surface.GetTextSize("W")

    glyphs = {height = height, total = 0}

    for _, code in utf8.codes(text) do
        local char = utf8.char(code)
        local width = surface.GetTextSize(char)

        table.insert(glyphs, {char = char, width = width})
        glyphs.total = glyphs.total + width
    end

    glyphCache[key] = glyphs
    glyphCacheSize = glyphCacheSize + 1

    return glyphs
end

--- Returns the width of a text drawn with extra space between its letters.
---@param text string
---@param font string
---@param spacing number Pixels added after every letter but the last.
---@return number
local function GetTrackedWidth(text, font, spacing)
    local glyphs = GetGlyphs(text, font)

    return glyphs.total + spacing * math.max(#glyphs - 1, 0)
end

--- Draws a text with extra space between its letters, the way film titles are set, with a soft shadow under it.
---@param text string
---@param font string
---@param x number
---@param y number Centre of the line.
---@param color Color
---@param spacing number Pixels added after every letter but the last.
---@param alignX number|nil TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER or TEXT_ALIGN_RIGHT, centred when left out.
local function DrawTracked(text, font, x, y, color, spacing, alignX)
    if ( color.a <= 0 ) then return end

    local glyphs = GetGlyphs(text, font)
    local width = glyphs.total + spacing * math.max(#glyphs - 1, 0)
    local startX = x - width * 0.5

    if ( alignX == TEXT_ALIGN_LEFT ) then
        startX = x
    elseif ( alignX == TEXT_ALIGN_RIGHT ) then
        startX = x - width
    end

    local textY = math.Round(y - glyphs.height * 0.5)
    local shadow = math.max(1, Scale(2))

    surface.SetFont(font)

    for pass = 1, 2 do
        local offset = pass == 1 and shadow or 0
        local cursor = startX

        if ( pass == 1 ) then
            surface.SetTextColor(0, 0, 0, color.a * 0.45)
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

--- Draws a plain line of text with a soft shadow under it.
---@param text string
---@param font string
---@param x number
---@param y number
---@param color Color
---@param alignX number
local function DrawShadowed(text, font, x, y, color, alignX)
    if ( color.a <= 0 ) then return end

    local shadow = math.max(1, Scale(2))

    draw.SimpleText(text, font, x + shadow, y + shadow, Color(0, 0, 0, color.a * 0.45), alignX, TEXT_ALIGN_CENTER)
    draw.SimpleText(text, font, x, y, color, alignX, TEXT_ALIGN_CENTER)
end

--- Returns the height of one letterbox bar when fully closed in.
---@return number
local function GetBarHeight()
    local w, h = ScrW(), ScrH()

    return math.max((h - w / LETTERBOX_RATIO) * 0.5, h * 0.08)
end

local hold = 0

local bWasDead = true

local respawnedAt = 0

local lastHeartbeat

local cinematicFrame = -1

local cinematic = {bars = 0, grade = 0, black = 0, focus = 0, intro = 0}

--- Returns how far a big enemy's arrival frames the picture, from 0 to 1, while its name is on screen.
---@return number
local function GetArrivalHold()
    local arrival = zb.coop.arrival

    if ( !arrival or zb.coop.result or !zb.coop.IsSquadAlive(lply) ) then return 0 end

    local elapsed = RealTime() - arrival.at

    return Ramp(elapsed, 0, 0.8) * (1 - Ramp(elapsed, ARRIVAL_TIME - 1.2, ARRIVAL_TIME))
end

--- Returns the seconds left on the exit countdown while a living squad member is in its last stretch, with a heartbeat each second; nil otherwise.
---@return number|nil
local function GetCountdownWarning()
    local deadline = GetGlobalFloat("zb.coop.exitDeadline", 0)

    if ( deadline <= 0 or zb.coop.result or !zb.coop.IsSquadAlive(lply) ) then return end

    local remaining = deadline - CurTime()

    if ( remaining > COUNTDOWN_WARNING or remaining <= 0 ) then return end

    local second = math.ceil(remaining)

    if ( lastHeartbeat != second ) then
        lastHeartbeat = second
        PlayCue(SOUNDS.heartbeat, 0.35 + 0.35 * (1 - remaining / COUNTDOWN_WARNING))
    end

    return remaining
end

--- Works out once a frame how far the picture is framed: the letterbox, the colour grade and the black of the opening and of rejoining the squad, from the round's opening, a big enemy's arrival, the end of the exit countdown, whether the player is dead and whether the map has ended.
---@return table cinematic With bars, grade, black and focus from 0 to 1, and intro, the seconds since the opening started.
local function GetCinematic()
    if ( cinematicFrame == FrameNumber() ) then return cinematic end

    cinematicFrame = FrameNumber()

    local now = zb.coop.introStart and CurTime() - zb.coop.introStart or math.huge
    local bDead = IsValid(lply) and !lply:Alive() and lply:Team() != TEAM_SPECTATOR
    local target = zb.coop.result and 1 or (bDead and DEAD_HOLD or 0)

    if ( GetCountdownWarning() ) then
        target = math.max(target, COUNTDOWN_HOLD)
    end

    hold = math.Approach(hold, target, FrameTime() / HOLD_TIME)

    if ( bDead and !bWasDead and !zb.coop.result and !lply:GetNW2Bool("zb.coop.reached", false) ) then
        PlayCue(SOUNDS.death, 0.45)
    end

    if ( !bDead and bWasDead and now > INTRO.blackTo ) then
        respawnedAt = CurTime()
        PlayCue(SOUNDS.respawn, 0.3)
    end

    bWasDead = bDead

    local held = math.max(Smooth(hold), ARRIVAL_HOLD * GetArrivalHold())
    local respawnBlack = 1 - Ramp(CurTime(), respawnedAt + 0.3, respawnedAt + RESPAWN_FADE)

    local introBars = 1 - Ramp(now, INTRO.barsFrom, INTRO.barsTo)

    cinematic.intro = now
    cinematic.black = math.max(1 - Ramp(now, INTRO.blackFrom, INTRO.blackTo), respawnBlack)
    cinematic.bars = math.max(introBars, held)
    cinematic.focus = math.max(introBars, zb.coop.result and held or 0)
    cinematic.grade = math.max(1 - Ramp(now, INTRO.barsFrom, INTRO.gradeTo), held)

    return cinematic
end

--- Darkens the edges of the screen with stacked bands, so the picture falls off toward its frame.
---@param strength number From 0 to 1.
local function DrawVignette(strength)
    if ( strength <= 0 ) then return end

    local w, h = ScrW(), ScrH()
    local steps = 20
    local depthX, depthY = w * 0.22, h * 0.26

    for i = 1, steps do
        local fraction = i / steps
        local alpha = 14 * strength * (1 - fraction) ^ 2

        surface.SetDrawColor(0, 0, 0, alpha)

        local x = math.Round(depthX * fraction)
        local y = math.Round(depthY * fraction)

        surface.DrawRect(0, 0, x, h)
        surface.DrawRect(w - x, 0, x, h)
        surface.DrawRect(x, 0, w - x * 2, y)
        surface.DrawRect(x, h - y, w - x * 2, y)
    end
end

---@type IMaterial|nil
local grainMaterial

local grainU, grainV, nextGrain = 0, 0, 0

--- Paints a square of random light and dark specks into a render target once, and makes the material that tiles it over the screen.
local function BuildGrain()
    local texture = GetRenderTargetEx("zb_coop_grain", GRAIN_SIZE, GRAIN_SIZE, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_NONE, 1, 0, IMAGE_FORMAT_RGBA8888)

    render.PushRenderTarget(texture)
    render.OverrideAlphaWriteEnable(true, true)
    render.Clear(0, 0, 0, 0, true, true)
    cam.Start2D()

    for _ = 1, GRAIN_SIZE * GRAIN_SIZE * 0.12 do
        local value = math.random(0, 1) * 255

        surface.SetDrawColor(value, value, value, 255)
        surface.DrawRect(math.random(0, GRAIN_SIZE - 1), math.random(0, GRAIN_SIZE - 1), 1, 1)
    end

    cam.End2D()
    render.OverrideAlphaWriteEnable(false)
    render.PopRenderTarget()

    grainMaterial = CreateMaterial("zb_coop_grain", "UnlitGeneric", {
        ["$basetexture"] = texture:GetName(),
        ["$translucent"] = 1,
        ["$vertexalpha"] = 1,
        ["$vertexcolor"] = 1,
    })
end

--- Tiles the grain over the screen, moving it to a new random place at the frame rate of film.
---@param strength number From 0 to 1, how far the picture is in a cinematic moment.
local function DrawGrain(strength)
    if ( !filmGrain:GetBool() ) then return end

    if ( !grainMaterial ) then
        BuildGrain()
    end

    local now = RealTime()

    if ( now >= nextGrain ) then
        nextGrain = now + 1 / GRAIN_RATE
        grainU, grainV = math.random(), math.random()
    end

    local w, h = ScrW(), ScrH()

    surface.SetMaterial(grainMaterial)
    surface.SetDrawColor(255, 255, 255, Lerp(strength, GRAIN_PLAY, GRAIN_CINEMATIC))
    surface.DrawTexturedRectUV(0, 0, w, h, grainU, grainV, grainU + w / GRAIN_SIZE, grainV + h / GRAIN_SIZE)
end

--- Softens the top and bottom of the picture toward the letterbox, so the eye settles on the middle of the frame.
---@param strength number From 0 to 1.
local function DrawSoftFocus(strength)
    if ( strength <= 0.01 or !softFocus:GetBool() ) then return end

    DrawToyTown(2, ScrH() * 0.32 * strength)
end

--- Blurs the whole picture behind the closing credits.
---@param strength number From 0 to 1.
local function DrawBlur(strength)
    if ( strength <= 0.01 or !softFocus:GetBool() ) then return end

    surface.SetMaterial(blurMaterial)
    surface.SetDrawColor(255, 255, 255, 255)

    for pass = 1, 3 do
        blurMaterial:SetFloat("$blur", pass / 3 * 4 * strength)
        blurMaterial:Recompute()
        render.UpdateScreenEffectTexture()
        surface.DrawTexturedRect(-1, -1, ScrW() + 2, ScrH() + 2)
    end
end

--- Grades the picture cooler and quieter, with a little more contrast, for the cinematic moments.
---@param strength number From 0 to 1.
local function DrawGrade(strength)
    if ( strength <= 0 or !cinematicGrade:GetBool() ) then return end

    DrawColorModify({
        ["$pp_colour_addr"] = 0,
        ["$pp_colour_addg"] = 0.002 * strength,
        ["$pp_colour_addb"] = 0.012 * strength,
        ["$pp_colour_brightness"] = -0.025 * strength,
        ["$pp_colour_contrast"] = 1 + 0.12 * strength,
        ["$pp_colour_colour"] = 1 - 0.32 * strength,
        ["$pp_colour_mulr"] = 0,
        ["$pp_colour_mulg"] = 0,
        ["$pp_colour_mulb"] = 0,
    })
end

function MODE:RenderScreenspaceEffects()
    local state = GetCinematic()
    local w, h = ScrW(), ScrH()

    DrawGrade(state.grade)
    DrawSoftFocus(state.focus)
    DrawVignette(state.grade)
    DrawGrain(state.grade)

    if ( state.black > 0 ) then
        surface.SetDrawColor(0, 0, 0, 255 * state.black)
        surface.DrawRect(-1, -1, w + 2, h + 2)
    end

    if ( state.bars > 0 ) then
        local barH = math.Round(GetBarHeight() * state.bars)

        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(-1, -1, w + 2, barH + 1)
        surface.DrawRect(-1, h - barH, w + 2, barH + 1)
    end
end

--- Returns the centre of the top or bottom letterbox bar as it stands, or a place near the edge when the bars are open.
---@param bBottom boolean
---@return number
local function GetBarCentre(bBottom)
    local h = ScrH()
    local centre = math.max(GetBarHeight() * GetCinematic().bars * 0.5, h * 0.05)

    return bBottom and h - centre or centre
end

--- Draws the countdown shown while the first round waits for players to load in.
function MODE:DrawWaiting()
    local startTimer = GetGlobalVar("coop_first_round_timer", 0)

    if ( startTimer <= CurTime() ) then return end

    local text = "WAITING FOR THE SQUAD   " .. string.FormattedTime(startTimer - CurTime(), "%02i:%02i")

    DrawTracked(text, "ZB_CoopCine.Label", ScrW() * 0.5, GetBarCentre(true), colorAmber, Scale(6))
end

local castOpening

--- Returns the squad's names as an opening credit, shown on the first opening a player sees each game session; nil on every later one or with nobody else to credit.
---@return string|nil
local function GetCastLine()
    if ( castOpening != zb.coop.introStart and castShown:GetBool() ) then return end

    local names = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR and !zb.coop.ENEMY_CLASSES[ply.PlayerClassName] ) then
            table.insert(names, string.upper(ply:Name()))
        end
    end

    if ( #names < 2 ) then return end

    castOpening = zb.coop.introStart
    castShown:SetBool(true)

    local shown = math.min(#names, 5)
    local line = table.concat(names, ",  ", 1, shown - 1)

    if ( #names > shown ) then
        return "WITH  " .. line .. ",  " .. names[shown] .. "  AND " .. (#names - shown) .. " MORE"
    end

    return "WITH  " .. line .. "  AND  " .. names[shown]
end

--- Draws the full chapter card over black: the chapter, its name set wide with a rule growing under it, the map, and the squad credited on the first opening of the session.
---@param now number Seconds since the round started.
---@param out number Fades the card out, from 1 down to 0.
local function DrawChapterCard(now, out)
    local w, h = ScrW(), ScrH()
    local heading, title = GetChapterTitle()
    local centreY = h * 0.47

    local headingAlpha = 255 * Ramp(now, 0.8, 2) * out

    DrawTracked(heading, "ZB_CoopCine.Label", w * 0.5, centreY - Scale(58), WithAlpha(colorAmber, headingAlpha), Scale(9))

    local titleAlpha = 255 * Ramp(now, 1.6, 3.2) * out
    local spacing = Scale(10) + Scale(6) * math.Clamp(now / INTRO.titleOutTo, 0, 1)
    local maxWidth = w * 0.84
    local titleWidth = GetTrackedWidth(title, "ZB_CoopCine.Title", spacing)

    if ( titleWidth > maxWidth ) then
        spacing = math.max(0, spacing - (titleWidth - maxWidth) / math.max(utf8.len(title) - 1, 1))
        titleWidth = GetTrackedWidth(title, "ZB_CoopCine.Title", spacing)
    end

    DrawTracked(title, "ZB_CoopCine.Title", w * 0.5, centreY, WithAlpha(colorInk, titleAlpha), spacing)

    local ruleWidth = math.Round(math.min(titleWidth, w * 0.5) * 0.5 * Ramp(now, 1.2, 3))

    if ( ruleWidth > 0 ) then
        surface.SetDrawColor(colorInk.r, colorInk.g, colorInk.b, 110 * out)
        surface.DrawRect(math.Round(w * 0.5 - ruleWidth * 0.5), math.Round(centreY + Scale(44)), ruleWidth, 1)
    end

    local mapAlpha = 200 * Ramp(now, 3, 4.2) * out

    DrawTracked(string.upper(game.GetMap()), "ZB_CoopCine.Small", w * 0.5, centreY + Scale(70), WithAlpha(colorAsh, mapAlpha), Scale(5))

    local cast = GetCastLine()

    if ( cast ) then
        DrawTracked(cast, "ZB_CoopCine.Small", w * 0.5, centreY + Scale(118), WithAlpha(colorInk, 190 * Ramp(now, 4, 5.2) * out), Scale(4))
    end
end

--- Draws the quiet caption a map gets when it carries on a chapter: the chapter's name and the map in the lower left of the picture, with the squad credited on the first opening of the session.
---@param now number Seconds since the round started.
local function DrawLocationCaption(now)
    local alpha = Ramp(now, 3.5, 4.7) * (1 - Ramp(now, INTRO.roleTo - 1, INTRO.roleTo))

    if ( alpha <= 0 ) then return end

    local h = ScrH()
    local x = math.Round(ScrW() * 0.06)
    local y = h - GetBarHeight() - Scale(78)
    local _, title = GetChapterTitle()

    DrawTracked(title, "ZB_CoopCine.Label", x, y, WithAlpha(colorAmber, 255 * alpha), Scale(7), TEXT_ALIGN_LEFT)
    DrawTracked(string.upper(game.GetMap()), "ZB_CoopCine.Small", x, y + Scale(26), WithAlpha(colorAsh, 210 * alpha), Scale(4), TEXT_ALIGN_LEFT)

    local cast = GetCastLine()

    if ( cast ) then
        DrawTracked(cast, "ZB_CoopCine.Small", x, y + Scale(50), WithAlpha(colorInk, 190 * alpha), Scale(3), TEXT_ALIGN_LEFT)
    end
end

--- Draws the opening: the full chapter card when the map opens a chapter or a quiet caption when it carries one on, then the player's part in the bottom bar as the picture comes up.
function MODE:DrawIntro()
    local now = GetCinematic().intro

    PlayIntroCues(now)

    if ( now > INTRO.roleTo or zb.coop.result ) then return end

    if ( now < INTRO.blackTo ) then
        zb.RemoveFade()
    end

    if ( zb.coop.IsChapterStart() ) then
        DrawChapterCard(now, 1 - Ramp(now, INTRO.titleOutFrom, INTRO.titleOutTo))
    else
        DrawLocationCaption(now)
    end

    if ( !IsValid(lply) or !lply:Alive() ) then return end

    local w = ScrW()
    local roleAlpha = 255 * Ramp(now, INTRO.roleFrom, INTRO.roleFrom + 1) * (1 - Ramp(now, INTRO.roleTo - 1, INTRO.roleTo))

    if ( roleAlpha <= 0 ) then return end

    local role = lply.role
    local roleName = role and role.name or "Rebel"
    local roleColor = role and role.color or colorAmber
    local objective = lply.PlayerClassName == "Gordon" and "Lead the squad to the exit." or "Stay with Freeman and reach the exit."
    local barY = GetBarCentre(true)

    DrawTracked(string.upper(roleName), "ZB_CoopCine.Label", w * 0.5, barY - Scale(18), WithAlpha(roleColor, roleAlpha), Scale(7))
    DrawShadowed(objective, "ZB_CoopCine.Subtitle", w * 0.5, barY + Scale(14), WithAlpha(colorInk, roleAlpha * 0.9), TEXT_ALIGN_CENTER)
end

--- Draws a small diamond.
---@param x number
---@param y number
---@param size number
---@param color Color
local function DrawDiamond(x, y, size, color)
    draw.NoTexture()
    surface.SetDrawColor(color)
    surface.DrawPoly({
        {x = x, y = y - size},
        {x = x + size, y = y},
        {x = x, y = y + size},
        {x = x - size, y = y},
    })
end

--- Draws a small triangle pointing down.
---@param x number
---@param y number
---@param size number
---@param color Color
local function DrawChevron(x, y, size, color)
    draw.NoTexture()
    surface.SetDrawColor(color)
    surface.DrawPoly({
        {x = x - size, y = y - size * 0.7},
        {x = x + size, y = y - size * 0.7},
        {x = x, y = y + size * 0.7},
    })
end

--- Draws a small square.
---@param x number
---@param y number
---@param size number
---@param color Color
local function DrawSquare(x, y, size, color)
    local half = math.Round(size * 0.8)

    surface.SetDrawColor(color)
    surface.DrawRect(x - half, y - half, half * 2, half * 2)
end

--- Draws a quiet marker on a point in the world with its name and distance, held at the edge of the screen when the point is off it, and faded out while the picture is framed.
---@param pos Vector
---@param label string
---@param shape function DrawDiamond or DrawChevron.
---@param color Color
local function DrawWorldMarker(pos, label, shape, color)
    local fade = 1 - GetCinematic().bars

    if ( fade <= 0.01 ) then return end

    local eye = EyePos()
    local angles = EyeAngles()
    local direction = (pos - eye):GetNormalized()
    local w, h = ScrW(), ScrH()
    local margin = h * 0.06
    local screen = pos:ToScreen()
    local x, y = screen.x, screen.y
    local bOnScreen = direction:Dot(angles:Forward()) > 0 and x > margin and x < w - margin and y > margin and y < h - margin

    if ( !bOnScreen ) then
        local angle = math.atan2(-direction:Dot(angles:Up()), direction:Dot(angles:Right()))

        x = w * 0.5 + math.cos(angle) * (w * 0.5 - margin)
        y = h * 0.5 + math.sin(angle) * (h * 0.5 - margin)
    end

    local metres = math.Round(eye:Distance(pos) / UNITS_PER_METRE)
    local size = math.max(4, Scale(7))
    local alpha = color.a * fade

    shape(x, y, size + 2, Color(0, 0, 0, 110 * fade))
    shape(x, y, size, WithAlpha(color, alpha))
    DrawTracked(label .. "  " .. metres .. " M", "ZB_CoopCine.Small", x, y + size + Scale(12), WithAlpha(colorInk, 200 * fade), Scale(3))
end

--- Draws the marker pointing to the exit.
function MODE:DrawExitMarker()
    if ( !exitMarker:GetBool() or !zb.coop.IsSquadAlive(lply) ) then return end

    local exitPos = GetGlobalVector("zb.coop.exitPos", vector_origin)

    if ( exitPos == vector_origin ) then return end

    DrawWorldMarker(exitPos, "EXIT", DrawDiamond, WithAlpha(colorInk, 200))
end

--- Draws the marker over Freeman for the rest of the squad, following him smoothly while he is in view and from the server's updates when he is too far away.
function MODE:DrawFreemanMarker()
    if ( !freemanMarker:GetBool() or !zb.coop.IsSquadAlive(lply) or lply.PlayerClassName == "Gordon" ) then return end

    local freeman = GetGlobalEntity("zb.coop.freeman")

    if ( !IsValid(freeman) or freeman == lply ) then return end

    local pos

    if ( !freeman:IsDormant() ) then
        local character = hg.GetCurrentCharacter(freeman)

        pos = (IsValid(character) and character:GetPos() or freeman:GetPos()) + Vector(0, 0, 80)
    else
        pos = GetGlobalVector("zb.coop.freemanPos", vector_origin)
    end

    if ( pos == vector_origin or pos:DistToSqr(EyePos()) < 150 * 150 ) then return end

    DrawWorldMarker(pos, "FREEMAN", DrawChevron, WithAlpha(colorFreeman, 220))
end

--- Draws a marker back to the vehicle Freeman last drove, for Freeman only, once he has left it more than a few metres behind.
function MODE:DrawVehicleMarker()
    if ( !vehicleMarker:GetBool() or !IsValid(lply) or !lply:Alive() or lply.PlayerClassName != "Gordon" or lply:InVehicle() ) then return end

    local vehicle = GetGlobalEntity("zb.coop.vehicle")
    local pos

    if ( IsValid(vehicle) and !vehicle:IsDormant() ) then
        pos = vehicle:GetPos() + Vector(0, 0, 60)
    else
        pos = GetGlobalVector("zb.coop.vehiclePos", vector_origin)
    end

    if ( pos == vector_origin or pos:DistToSqr(EyePos()) < 400 * 400 ) then return end

    DrawWorldMarker(pos, GetGlobalString("zb.coop.vehicleName", "VEHICLE"), DrawSquare, WithAlpha(colorFreeman, 220))
end

--- Draws the exit countdown once someone has reached the exit.
function MODE:DrawExitStatus()
    local deadline = GetGlobalFloat("zb.coop.exitDeadline", 0)

    if ( deadline <= 0 or zb.coop.result or !IsValid(lply) or !lply:Alive() ) then return end

    local remaining = math.max(0, deadline - CurTime())
    local count = GetGlobalInt("zb.coop.exitCount", 0)
    local text = count .. " AT THE EXIT      NEXT MAP IN " .. string.FormattedTime(remaining, "%02i:%02i")
    local color = colorAmber

    if ( remaining <= COUNTDOWN_WARNING ) then
        local pulse = 0.5 + 0.5 * math.cos((remaining % 1) * math.pi * 2)

        color = Color(Lerp(pulse, colorAmber.r, colorLost.r), Lerp(pulse, colorAmber.g, colorLost.g), Lerp(pulse, colorAmber.b, colorLost.b))
    end

    DrawTracked(text, "ZB_CoopCine.Label", ScrW() * 0.5, GetBarCentre(false), color, Scale(5))
end

--- Draws the name of a big enemy the squad has just seen for the first time, set wide in the bottom bar between two short rules.
function MODE:DrawArrival()
    local strength = GetArrivalHold()

    if ( strength <= 0 ) then return end

    local name = zb.coop.arrival.name
    local w = ScrW()
    local y = GetBarCentre(true)
    local spacing = Scale(10)
    local width = GetTrackedWidth(name, "ZB_CoopCine.Label", spacing)
    local ruleWidth = math.Round(Scale(60) * strength)
    local gap = Scale(24)

    DrawTracked(name, "ZB_CoopCine.Label", w * 0.5, y, WithAlpha(colorInk, 255 * strength), spacing)

    surface.SetDrawColor(colorAmber.r, colorAmber.g, colorAmber.b, 200 * strength)
    surface.DrawRect(math.Round(w * 0.5 - width * 0.5 - gap - ruleWidth), math.Round(y), ruleWidth, 1)
    surface.DrawRect(math.Round(w * 0.5 + width * 0.5 + gap), math.Round(y), ruleWidth, 1)
end

--- Draws what a dead player is waiting for, as a subtitle in the top bar: the exit, or their return to the squad, with the exit countdown once it runs.
function MODE:DrawDeadStatus()
    if ( !IsValid(lply) or lply:Alive() or zb.coop.result ) then return end

    local text

    if ( lply:GetNW2Bool("zb.coop.reached", false) ) then
        text = "You made it to the exit. Waiting for the squad."
    else
        local respawnAt = lply:GetNW2Float("zb.coop.respawnAt", 0)

        if ( respawnAt <= 0 ) then return end

        local remaining = math.ceil(respawnAt - CurTime())

        text = remaining > 0 and ("Rejoining the squad in " .. string.FormattedTime(remaining, "%i:%02i")) or "Waiting for a squad member to rejoin."
    end

    local deadline = GetGlobalFloat("zb.coop.exitDeadline", 0)

    if ( deadline > 0 ) then
        text = text .. "   Next map in " .. string.FormattedTime(math.max(0, deadline - CurTime()), "%i:%02i")
    end

    local alpha = 230 * math.min(GetCinematic().bars / (Smooth(DEAD_HOLD) * 0.8), 1)

    DrawShadowed(text, "ZB_CoopCine.Subtitle", ScrW() * 0.5, GetBarCentre(false), WithAlpha(colorInk, alpha), TEXT_ALIGN_CENTER)
end

--- Draws the results of the map that just ended like closing credits: the outcome set wide, then each player's kills and deaths, with the time and what comes next in the bottom bar.
function MODE:DrawResult()
    local result = zb.coop.result

    if ( !result ) then return end

    local elapsed = RealTime() - result.receivedAt
    local w, h = ScrW(), ScrH()
    local centreX = w * 0.5
    local duration = zb.coop.CREDITS_TIME - zb.coop.RESULT_DELAY
    local drift = -Scale(26) * Smooth(elapsed / duration)

    DrawBlur(0.45 * Ramp(elapsed, 0, 2))

    if ( !result.bTransitionCued and elapsed >= duration - 2.6 ) then
        result.bTransitionCued = true
        PlayCue(SOUNDS.transition, 0.4)
    end

    surface.SetDrawColor(0, 0, 0, 130 * Ramp(elapsed, 0, 1.6))
    surface.DrawRect(-1, -1, w + 2, h + 2)

    local heading, title = GetChapterTitle(result.map)
    local status = result.bCompleted and "MAP COMPLETE" or "SQUAD LOST"
    local statusColor = result.bCompleted and colorInk or colorLost
    local topY = h * 0.24 + drift

    DrawTracked(heading .. "    " .. title, "ZB_CoopCine.Label", centreX, topY, WithAlpha(colorAmber, 255 * Ramp(elapsed, 0.3, 1.3)), Scale(7))

    local spacing = Scale(14)

    DrawTracked(status, "ZB_CoopCine.Title", centreX, topY + Scale(62), WithAlpha(statusColor, 255 * Ramp(elapsed, 0.6, 2)), spacing)

    local ruleWidth = math.Round(w * 0.16 * Ramp(elapsed, 1, 2.4))

    if ( ruleWidth > 0 ) then
        surface.SetDrawColor(colorInk.r, colorInk.g, colorInk.b, 90)
        surface.DrawRect(math.Round(centreX - ruleWidth * 0.5), math.Round(topY + Scale(112)), ruleWidth, 1)
    end

    local gap = Scale(22)
    local rowH = Scale(40)
    local rowY = topY + Scale(160)
    local bottom = h - GetBarHeight() - Scale(30)
    local maxRows = math.max(1, math.floor((bottom - rowY + drift) / rowH))
    local players = result.players
    local shown = #players > maxRows and maxRows - 1 or #players

    for i = 1, shown do
        local entry = players[i]
        local revealAt = 1.6 + i * 0.12
        local alpha = 255 * Ramp(elapsed, revealAt, revealAt + 0.8)

        if ( elapsed >= revealAt and (result.rowsCued or 0) < i ) then
            result.rowsCued = i
            PlayCue(SOUNDS.credit, 0.2, 90 + math.min(i, 10) * 2)
        end

        local bLeftBehind = result.bCompleted and !entry.bReached
        local y = rowY + rowH * (i - 1)
        local stats = entry.kills .. (entry.kills == 1 and " KILL" or " KILLS") .. "    " .. entry.deaths .. (entry.deaths == 1 and " DEATH" or " DEATHS")

        if ( bLeftBehind ) then
            stats = stats .. "    LEFT BEHIND"
        end

        DrawShadowed(entry.name, "ZB_CoopCine.Credit", centreX - gap, y, WithAlpha(bLeftBehind and colorAsh or colorInk, alpha), TEXT_ALIGN_RIGHT)
        DrawTracked(stats, "ZB_CoopCine.Small", centreX + gap, y, WithAlpha(colorAsh, alpha), Scale(4), TEXT_ALIGN_LEFT)
    end

    if ( shown < #players ) then
        local alpha = 255 * Ramp(elapsed, 1.6 + (shown + 1) * 0.12, 2.4 + (shown + 1) * 0.12)

        DrawTracked("AND " .. (#players - shown) .. " MORE", "ZB_CoopCine.Small", centreX, rowY + rowH * shown, WithAlpha(colorAsh, alpha), Scale(4))
    end

    local detail = "TIME " .. string.FormattedTime(result.duration, "%02i:%02i")

    if ( result.bCompleted and result.nextMap != "" ) then
        detail = detail .. "      NEXT  " .. string.upper(result.nextMap)
    elseif ( !result.bCompleted ) then
        detail = detail .. "      RESTARTING  " .. string.upper(result.map)
    end

    DrawTracked(detail, "ZB_CoopCine.Small", centreX, GetBarCentre(true), WithAlpha(colorAsh, 230 * Ramp(elapsed, 2, 3)), Scale(5))
end

function MODE:HUDPaint()
    if ( !zb.coop.result ) then
        zb.coop.lastViewOrigin = EyePos()
        zb.coop.lastViewAngles = EyeAngles()
    end

    self:DrawWaiting()
    self:DrawExitMarker()
    self:DrawFreemanMarker()
    self:DrawVehicleMarker()
    self:DrawExitStatus()
    self:DrawDeadStatus()
    self:DrawArrival()
    self:DrawIntro()
    self:DrawResult()
end

function MODE:RoundStart()
    zb.coop.result = nil

    if ( IsValid(hmcdEndMenu) ) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end

--- Returns whether the round being played is the campaign.
---@return boolean
local function IsCoop()
    local round = CurrentRound and CurrentRound()

    return round != nil and round.name == "coop"
end

--- Returns whether an entity stops the camera: the world and props do, players and bodies do not.
---@param ent Entity
---@return boolean
local function CameraFilter(ent)
    return !ent:IsPlayer() and !ent:IsRagdoll()
end

--- Returns how far the camera can travel from a point in a direction before it comes too close to something solid.
---@param from Vector
---@param direction Vector
---@param reach number
---@return number
local function TraceCamera(from, direction, reach)
    local tr = util.TraceHull({
        start = from,
        endpos = from + direction * reach,
        mins = -CAMERA_HULL,
        maxs = CAMERA_HULL,
        mask = MASK_SOLID,
        filter = CameraFilter,
    })

    if ( tr.StartSolid ) then return 0 end

    return tr.Fraction * reach - CAMERA_MARGIN
end

--- Plans the opening shot: a point up and ahead of the player's eyes with a clear straight line back to them, and an angle looking out over the way ahead, so the player stays behind the lens the whole flight; nil when there is no room for one.
---@param eye Vector
---@param angles Angle
---@return table|nil
local function PlanOpeningShot(eye, angles)
    local best, bestScore

    for _, offset in ipairs(SHOT_OFFSETS) do
        local direction = Angle(SHOT_PITCH, angles.y + offset, 0):Forward()
        local distance = TraceCamera(eye, direction, SHOT_REACH)
        local score = distance - math.abs(offset) * 3

        if ( distance >= SHOT_MIN and (!bestScore or score > bestScore) ) then
            best = eye + direction * distance
            bestScore = score
        end
    end

    if ( !best ) then return end

    local ahead = eye + Angle(0, angles.y, 0):Forward() * (best:Distance(eye) + 520) - Vector(0, 0, 48)

    return {start = best, angles = (ahead - best):Angle()}
end

local openingShot = {}

--- Returns where the camera is during the opening shot, flying back along its planned line into the player's eyes; nothing outside the shot or when it has no plan.
---@param origin Vector Where the player's own view is.
---@param angles Angle
---@return Vector|nil origin
---@return Angle|nil angles
local function GetOpeningView(origin, angles)
    if ( !cinematicCamera:GetBool() or !zb.coop.introStart ) then return end

    local now = CurTime() - zb.coop.introStart

    if ( now < INTRO.shotFrom or now > INTRO.shotTo ) then return end

    if ( openingShot.opening != zb.coop.introStart ) then
        openingShot.opening = zb.coop.introStart
        openingShot.plan = now < INTRO.shotFrom + 0.5 and IsValid(lply) and lply:Alive() and PlanOpeningShot(origin, angles) or nil
    end

    local plan = openingShot.plan

    if ( !plan ) then return end

    local fraction = Smooth((now - INTRO.shotFrom) / (INTRO.shotTo - INTRO.shotFrom))

    return LerpVector(fraction, plan.start, origin), LerpAngle(fraction, plan.angles, angles)
end

--- Returns whether the opening shot is flying right now.
---@return boolean
local function IsOpeningShotActive()
    if ( !openingShot.plan or openingShot.opening != zb.coop.introStart ) then return false end

    local now = CurTime() - zb.coop.introStart

    return now >= INTRO.shotFrom and now <= INTRO.shotTo
end

--- Plans the closing shot: a crane up and back from where the view was when the map ended, keeping its eye on the spot the view looked at; nil when there is no room for one.
---@param origin Vector
---@param angles Angle
---@return table|nil
local function PlanClosingShot(origin, angles)
    local best, bestDistance

    for _, direction in ipairs(CRANE_DIRECTIONS) do
        local forward = Angle(direction.pitch, angles.y + direction.yaw, 0):Forward()
        local distance = TraceCamera(origin, forward, CRANE_REACH)

        if ( distance >= CRANE_MIN and (!bestDistance or distance > bestDistance) ) then
            best = origin + forward * distance
            bestDistance = distance
        end
    end

    if ( !best ) then return end

    return {
        from = origin,
        fromAngles = angles,
        to = best,
        focus = origin + angles:Forward() * 160,
    }
end

--- Returns the closing shot's view while the credits play and the player is dead, craning away from where the view was when the map ended; nothing otherwise.
---@param fov number
---@return table|nil
local function GetClosingView(fov)
    local result = zb.coop.result

    if ( !result or !result.viewOrigin or !cinematicCamera:GetBool() or !IsValid(lply) or lply:Alive() ) then return end

    if ( result.shot == nil ) then
        result.shot = PlanClosingShot(result.viewOrigin, result.viewAngles) or false
    end

    local shot = result.shot

    if ( !shot ) then return end

    local fraction = Smooth((RealTime() - result.receivedAt) / (zb.coop.CREDITS_TIME - zb.coop.RESULT_DELAY))
    local origin = LerpVector(fraction, shot.from, shot.to)

    return {
        origin = origin,
        angles = LerpAngle(fraction, shot.fromAngles, (shot.focus - origin):Angle()),
        fov = fov,
    }
end

hook.Add("PostPostHGCalcView", "zb.coop.OpeningShot", function(_, view)
    if ( !IsCoop() ) then return end

    local origin, angles = GetOpeningView(view.origin, view.angles)

    if ( !origin ) then return end

    view.origin = origin
    view.angles = angles

    return view
end)

hook.Add("CalcView", "zb.coop.OpeningShot", function(_, origin, angles, fov)
    if ( !IsCoop() ) then return end

    local shotOrigin, shotAngles = GetOpeningView(origin, angles)

    if ( !shotOrigin ) then return end

    return {origin = shotOrigin, angles = shotAngles, fov = fov}
end)

hook.Add("CreateMove", "zb.coop.OpeningShot", function(cmd)
    if ( !IsCoop() or !IsOpeningShotActive() ) then return end

    cmd:ClearMovement()
    cmd:RemoveKey(bit.bor(IN_ATTACK, IN_ATTACK2, IN_JUMP, IN_DUCK, IN_USE, IN_RELOAD))
end)

hook.Add("ZB_SpectatorView", "zb.coop.ClosingShot", function(_, _, _, fov)
    if ( !IsCoop() ) then return end

    return GetClosingView(fov)
end)

hook.Add("PreDrawHalos", "zb.coop.SquadHalos", function()
    if ( !squadHalos:GetBool() or !IsValid(lply) or lply.PlayerClassName != "Gordon" or !lply:Alive() ) then return end

    local round = CurrentRound and CurrentRound()

    if ( !round or round.name != "coop" ) then return end

    local groups = {}

    for _, ply in player.Iterator() do
        if ( ply == lply or !zb.coop.IsSquadAlive(ply) ) then continue end

        local ent = hg.GetCurrentCharacter(ply)

        if ( !IsValid(ent) or ent:IsDormant() or ent:GetNoDraw() ) then continue end

        local condition = ply:GetNW2Float("zb.coop.condition", 1)

        for index, band in ipairs(CONDITION_COLORS) do
            if ( condition < band.limit ) then
                groups[index] = groups[index] or {}
                table.insert(groups[index], ent)

                break
            end
        end
    end

    for index, ents in pairs(groups) do
        halo.Add(ents, CONDITION_COLORS[index].color, 2, 2, 1, true, true)
    end
end)
