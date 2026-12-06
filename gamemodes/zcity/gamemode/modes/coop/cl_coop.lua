MODE.name = "coop"

local MODE = MODE

zb = zb or {}
zb.coop = zb.coop or {}

--- Accent colour of the campaign's screens.
local colorAccent = Color(255, 134, 44)

--- Colour of secondary text.
local colorDim = Color(200, 200, 200)

--- Colour of the marker over Freeman, the orange of his suit.
local colorFreeman = Color(255, 176, 60, 220)

--- Halo colours Freeman sees on the squad, from the worst condition up: the status palette's red, orange and green.
local CONDITION_COLORS = {
    {limit = 0.34, color = Color(224, 100, 100)},
    {limit = 0.67, color = Color(255, 134, 44)},
    {limit = math.huge, color = Color(82, 199, 133)},
}

--- Background of the results panel.
local colorPanel = Color(12, 12, 12, 225)

--- Seconds the intro card stays up after the round starts.
local INTRO_TIME = 8.5

--- How many units make one metre on the exit marker.
local UNITS_PER_METRE = 52.49

local freemanMarker = CreateClientConVar("zb_coop_freeman_marker", "1", true, false, "Show the marker over Freeman in Half-Life 2 CO-OP", 0, 1)

local squadHalos = CreateClientConVar("zb_coop_squad_halos", "1", true, false, "As Freeman in Half-Life 2 CO-OP, outline the squad in colours that show how hurt they are", 0, 1)

local exitMarker = CreateClientConVar("zb_coop_exit_marker", "1", true, false, "Show the marker pointing to the exit in Half-Life 2 CO-OP", 0, 1)

if ( IsValid(hmcdEndMenu) ) then
    hmcdEndMenu:Remove()
    hmcdEndMenu = nil
end

net.Receive("coop_start", function()
    surface.PlaySound("hl2mode1.wav")
    zb.RemoveFade()
    hg.DynaMusic:Start("hl_coop")
    zb.coop.result = nil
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

    surface.PlaySound(result.bCompleted and "ambient/alarms/warningbell1.wav" or "ambient/levels/citadel/strange_talk5.wav")
end)

--- Returns a colour with a different alpha, leaving the original alone.
---@param color Color
---@param alpha number
---@return Color
local function WithAlpha(color, alpha)
    return Color(color.r, color.g, color.b, alpha)
end

--- Returns the title lines of a map: the chapter heading and its name, or a plain campaign heading off the Half-Life 2 maps.
---@param map string|nil
---@return string heading
---@return string title
local function GetChapterTitle(map)
    local number, name = zb.coop.GetChapter(map)

    if ( number ) then
        return "CHAPTER " .. number, string.upper(name)
    end

    return "CAMPAIGN", string.upper(map or game.GetMap())
end

function MODE:RenderScreenspaceEffects()
    if ( zb.ROUND_START + 7.5 < CurTime() ) then return end

    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1)

    surface.SetDrawColor(0, 0, 0, 255 * fade)
    surface.DrawRect(-1, -1, ScrW() + 1, ScrH() + 1)
end

--- Draws the countdown shown while the first round waits for players to load in.
function MODE:DrawWaiting()
    local startTimer = GetGlobalVar("coop_first_round_timer", 0)

    if ( startTimer <= CurTime() ) then return end

    draw.SimpleText("WAITING FOR PLAYERS  " .. string.FormattedTime(startTimer - CurTime(), "%02i:%02i"), "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.1, colorAccent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Draws the chapter card at the start of a map: chapter, map, role and objective.
function MODE:DrawIntro()
    if ( zb.ROUND_START + INTRO_TIME < CurTime() or !lply:Alive() ) then return end

    zb.RemoveFade()

    local alpha = 255 * math.Clamp(zb.ROUND_START + INTRO_TIME - 0.5 - CurTime(), 0, 1)
    local heading, title = GetChapterTitle()
    local w, h = ScrW(), ScrH()

    draw.SimpleText(heading, "ZB_HomicideMedium", w * 0.5, h * 0.08, WithAlpha(colorAccent, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(title, "ZB_HomicideLarge", w * 0.5, h * 0.13, WithAlpha(color_white, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(game.GetMap(), "ZB_InterfaceSmall", w * 0.5, h * 0.18, WithAlpha(colorDim, alpha * 0.7), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local role = lply.role
    local roleName = role and role.name or "Rebel"
    local roleColor = role and role.color or colorAccent

    draw.SimpleText("You are " .. roleName, "ZB_HomicideMediumLarge", w * 0.5, h * 0.5, WithAlpha(roleColor, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local objective = lply.PlayerClassName == "Gordon" and "Lead the squad to the exit." or "Stay with Freeman and reach the exit."

    draw.SimpleText(objective, "ZB_HomicideMedium", w * 0.5, h * 0.88, WithAlpha(colorDim, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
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

--- Draws a marker on a point in the world with its name and distance, held at the edge of the screen when the point is off it.
---@param pos Vector
---@param label string
---@param shape function DrawDiamond or DrawChevron.
---@param color Color
local function DrawWorldMarker(pos, label, shape, color)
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
    local size = math.max(5, math.Round(h * 0.008))

    shape(x, y, size + 2, Color(0, 0, 0, 140))
    shape(x, y, size, color)
    draw.SimpleTextOutlined(label .. "  " .. metres .. " m", "ZB_InterfaceSmall", x, y + size + 4, Color(255, 255, 255, 190), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 140))
end

--- Draws the marker pointing to the exit.
function MODE:DrawExitMarker()
    if ( !exitMarker:GetBool() or !zb.coop.IsSquadAlive(lply) ) then return end

    local exitPos = GetGlobalVector("zb.coop.exitPos", vector_origin)

    if ( exitPos == vector_origin ) then return end

    DrawWorldMarker(exitPos, "EXIT", DrawDiamond, WithAlpha(colorAccent, 210))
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

    DrawWorldMarker(pos, "FREEMAN", DrawChevron, colorFreeman)
end

--- Draws the exit countdown once someone has reached the exit.
function MODE:DrawExitStatus()
    local deadline = GetGlobalFloat("zb.coop.exitDeadline", 0)

    if ( deadline <= 0 or zb.coop.result ) then return end

    local count = GetGlobalInt("zb.coop.exitCount", 0)
    local text = count .. " at the exit   |   next map in " .. string.FormattedTime(math.max(0, deadline - CurTime()), "%02i:%02i")

    draw.SimpleTextOutlined(text, "ZB_InterfaceMedium", ScrW() * 0.5, ScrH() * 0.04, colorAccent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 160))
end

--- Draws what a dead player is waiting for: the exit, or their return to the squad.
function MODE:DrawDeadStatus()
    if ( lply:Alive() or zb.coop.result ) then return end

    local text

    if ( lply:GetNW2Bool("zb.coop.reached", false) ) then
        text = "You made it to the exit. Waiting for the squad."
    else
        local respawnAt = lply:GetNW2Float("zb.coop.respawnAt", 0)

        if ( respawnAt <= 0 ) then return end

        local remaining = math.ceil(respawnAt - CurTime())

        text = remaining > 0 and ("Rejoining the squad in " .. remaining) or "Waiting for a squad member to rejoin"
    end

    draw.SimpleTextOutlined(text, "ZB_HomicideMedium", ScrW() * 0.5, ScrH() * 0.12, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 180))
end

--- Draws the results of the map that just ended: whether the squad got through, the time, and each player's kills and deaths.
function MODE:DrawResult()
    local result = zb.coop.result

    if ( !result ) then return end

    local alpha = math.Clamp((RealTime() - result.receivedAt) * 3, 0, 1)
    local w, h = ScrW(), ScrH()
    local panelW = math.min(w * 0.42, 720)
    local rowH = math.Round(h * 0.034)
    local headerH = math.Round(h * 0.17)
    local panelH = headerH + rowH * (#result.players + 2)
    local x = math.Round((w - panelW) * 0.5)
    local y = math.Round((h - panelH) * 0.45)
    local pad = math.Round(panelW * 0.04)
    local heading, title = GetChapterTitle(result.map)

    surface.SetDrawColor(colorPanel.r, colorPanel.g, colorPanel.b, colorPanel.a * alpha)
    surface.DrawRect(x, y, panelW, panelH)
    surface.SetDrawColor(colorAccent.r, colorAccent.g, colorAccent.b, 255 * alpha)
    surface.DrawRect(x, y, panelW, 3)

    local status = result.bCompleted and "MAP COMPLETE" or "SQUAD LOST"
    local statusColor = result.bCompleted and colorAccent or Color(224, 100, 100)

    draw.SimpleText(status, "ZB_HomicideMediumLarge", x + pad, y + headerH * 0.28, WithAlpha(statusColor, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText(heading .. "  |  " .. title, "ZB_InterfaceMedium", x + pad, y + headerH * 0.55, WithAlpha(color_white, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local detail = "Time " .. string.FormattedTime(result.duration, "%02i:%02i")

    if ( result.bCompleted and result.nextMap != "" ) then
        detail = detail .. "   |   Next: " .. result.nextMap
    elseif ( !result.bCompleted ) then
        detail = detail .. "   |   Restarting " .. result.map
    end

    draw.SimpleText(detail, "ZB_InterfaceSmall", x + pad, y + headerH * 0.8, WithAlpha(colorDim, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local columnKills = x + panelW - pad - panelW * 0.22
    local columnDeaths = x + panelW - pad
    local rowY = y + headerH

    draw.SimpleText("PLAYER", "ZB_InterfaceSmall", x + pad, rowY + rowH * 0.5, WithAlpha(colorDim, 200 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("KILLS", "ZB_InterfaceSmall", columnKills, rowY + rowH * 0.5, WithAlpha(colorDim, 200 * alpha), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    draw.SimpleText("DEATHS", "ZB_InterfaceSmall", columnDeaths, rowY + rowH * 0.5, WithAlpha(colorDim, 200 * alpha), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

    for i, entry in ipairs(result.players) do
        local entryY = rowY + rowH * i

        if ( i % 2 == 0 ) then
            surface.SetDrawColor(255, 255, 255, 8 * alpha)
            surface.DrawRect(x, entryY, panelW, rowH)
        end

        local suffix = (result.bCompleted and !entry.bReached) and "  (left behind)" or ""
        local nameColor = suffix == "" and color_white or colorDim

        draw.SimpleText(entry.name .. suffix, "ZB_InterfaceMedium", x + pad, entryY + rowH * 0.5, WithAlpha(nameColor, 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(tostring(entry.kills), "ZB_InterfaceMedium", columnKills, entryY + rowH * 0.5, WithAlpha(color_white, 255 * alpha), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        draw.SimpleText(tostring(entry.deaths), "ZB_InterfaceMedium", columnDeaths, entryY + rowH * 0.5, WithAlpha(color_white, 255 * alpha), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end
end

function MODE:HUDPaint()
    self:DrawWaiting()
    self:DrawExitMarker()
    self:DrawFreemanMarker()
    self:DrawExitStatus()
    self:DrawDeadStatus()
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
