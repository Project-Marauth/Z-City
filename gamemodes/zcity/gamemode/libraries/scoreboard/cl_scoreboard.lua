--- The Tab scoreboard, plus the shared frame, row and text pieces the end-of-round results screen draws with. Secret details (roles, character names, kills, who is alive) stay hidden in rounds whose mode sets MODE.ScoreboardHidden, except for staff, who see everything.
---@class hg.Scoreboard
hg.Scoreboard = hg.Scoreboard or {}

local Scoreboard = hg.Scoreboard

Scoreboard.COLOR_BACKGROUND = Color(18, 18, 24, 225)
Scoreboard.COLOR_PANEL = Color(8, 8, 12, 140)
Scoreboard.COLOR_OUTLINE = Color(155, 0, 0, 240)
Scoreboard.COLOR_OUTLINE_SOFT = Color(255, 0, 0, 70)
Scoreboard.COLOR_ACCENT = Color(210, 35, 35)
Scoreboard.COLOR_TEXT = Color(255, 255, 255)
Scoreboard.COLOR_TEXT_DIM = Color(255, 255, 255, 140)
Scoreboard.COLOR_TEXT_FAINT = Color(255, 255, 255, 60)
Scoreboard.COLOR_SHADOW = Color(0, 0, 0, 200)
Scoreboard.COLOR_GOOD = Color(110, 220, 120)
Scoreboard.COLOR_WARN = Color(240, 200, 80)
Scoreboard.COLOR_BAD = Color(240, 80, 70)

--- Two-tone row fills (top half, bottom half) in the classic Z-City look, by row state.
Scoreboard.TONES = {
    alive = {Color(160, 30, 30), Color(130, 10, 10)},
    dead = {Color(72, 72, 76), Color(56, 56, 60)},
    spectator = {Color(50, 50, 56), Color(40, 40, 45)},
    gold = {Color(170, 120, 20), Color(135, 90, 10)},
    blue = {Color(40, 40, 160), Color(10, 10, 130)},
}

--- Badge colours for well-known usergroups; any other non-default group gets a neutral badge.
Scoreboard.GROUP_COLORS = {
    superadmin = Color(220, 40, 40),
    admin = Color(230, 120, 30),
    operator = Color(90, 150, 230),
    moderator = Color(90, 150, 230),
}

Scoreboard.REFRESH_INTERVAL = 0.4

local matGradientRight = Material("gui/gradient")
local matGradientDown = Material("gui/gradient_down")
local matSound = Material("icon16/sound.png")
local matSoundMute = Material("icon16/sound_mute.png")

--- Returns the face the interface fonts use, following the hg_font setting.
---@realm client
---@return string
local function FontFace()
    local convar = GetConVar("hg_font")
    local face = convar and convar:GetString() or ""

    return face != "" and face or "Bahnschrift"
end

--- Creates the scoreboard fonts, sized for the current screen height.
---@realm client
function Scoreboard.CreateFonts()
    local face = FontFace()
    local scale = ScrH() / 1080

    local function Make(name, size, weight)
        surface.CreateFont(name, {
            font = face,
            size = math.max(10, math.Round(size * scale)),
            weight = weight or 400,
            antialias = true,
            extended = true,
        })
    end

    Make("ZB_Score_Title", 42, 500)
    Make("ZB_Score_Name", 25, 500)
    Make("ZB_Score_Body", 20)
    Make("ZB_Score_Small", 16)
    Make("ZB_Score_Tiny", 13, 700)
end

--- Creates the fonts the first time a scoreboard screen opens, once the hg_font setting exists.
---@realm client
function Scoreboard.EnsureFonts()
    if ( Scoreboard.fontsReady ) then return end

    Scoreboard.fontsReady = true
    Scoreboard.CreateFonts()
end

hook.Add("OnScreenSizeChanged", "ZB_Scoreboard.Fonts", function()
    Scoreboard.CreateFonts()
end)

--- Eases a 0-1 progress value out with a cubic curve.
---@realm client
---@param fraction number
---@return number
function Scoreboard.Ease(fraction)
    fraction = math.Clamp(fraction, 0, 1)

    return 1 - (1 - fraction) ^ 3
end

--- Moves a value towards a target at a frame-rate independent speed.
---@realm client
---@param current number
---@param target number
---@param speed number
---@return number
function Scoreboard.Approach(current, target, speed)
    return current + (target - current) * math.min(FrameTime() * speed, 1)
end

--- Draws text with a soft drop shadow and returns its size.
---@realm client
---@param text string
---@param font string
---@param x number
---@param y number
---@param color Color
---@param alignX number|nil
---@param alignY number|nil
---@return number width
---@return number height
function Scoreboard.Text(text, font, x, y, color, alignX, alignY)
    Scoreboard.COLOR_SHADOW.a = math.min(200, color.a or 255)
    draw.SimpleText(text, font, x + 1, y + 1, Scoreboard.COLOR_SHADOW, alignX, alignY)

    return draw.SimpleText(text, font, x, y, color, alignX, alignY)
end

--- Draws a small rounded label with a coloured fill and returns its width.
---@realm client
---@param text string
---@param x number
---@param centerY number
---@param color Color
---@return number
function Scoreboard.Badge(text, x, centerY, color)
    surface.SetFont("ZB_Score_Tiny")

    local textW, textH = surface.GetTextSize(text)
    local padX = math.Round(textH * 0.45)
    local boxW, boxH = textW + padX * 2, textH + math.Round(textH * 0.3)

    draw.RoundedBox(4, x, centerY - boxH / 2, boxW, boxH, ColorAlpha(color, 210))
    draw.SimpleText(text, "ZB_Score_Tiny", x + padX, centerY, Scoreboard.COLOR_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    return boxW
end

--- Draws the shared frame look: dark blurred panel, red outline and a red glow along the top edge.
---@realm client
---@param panel Panel
---@param w number
---@param h number
function Scoreboard.PaintFrame(panel, w, h)
    hg.DrawBlur(panel, 3)

    surface.SetDrawColor(Scoreboard.COLOR_BACKGROUND)
    surface.DrawRect(0, 0, w, h)

    surface.SetMaterial(matGradientDown)
    surface.SetDrawColor(120, 0, 0, 70)
    surface.DrawTexturedRect(0, 0, w, h * 0.18)

    surface.SetDrawColor(Scoreboard.COLOR_OUTLINE)
    surface.DrawOutlinedRect(0, 0, w, h, 2)
end

--- Returns the centre x of each stat column at the right end of a row, with index 1 as the leftmost column.
---@realm client
---@param w number Row width
---@param h number Row height
---@param count number How many columns
---@param reserved number Width kept free at the right edge
---@return table
function Scoreboard.ColumnCenters(w, h, count, reserved)
    local unit = math.max(h * 1.9, 64)
    local centers = {}

    for index = 1, count do
        centers[index] = w - reserved - unit * (count - index + 0.5)
    end

    return centers
end

--- Draws one player row from a view table so the scoreboard and the results screen look the same.
---@realm client
---@param w number
---@param h number
---@param view table tone, accent, nick, badges, details, columns, speaking, isLocal, hover, reserved
function Scoreboard.PaintRow(w, h, view)
    local tone = Scoreboard.TONES[view.tone] or view.tone or Scoreboard.TONES.alive

    surface.SetDrawColor(tone[1])
    surface.DrawRect(0, 0, w, h)
    surface.SetDrawColor(tone[2])
    surface.DrawRect(0, h / 2, w, h / 2)

    surface.SetMaterial(matGradientRight)
    surface.SetDrawColor(0, 0, 0, 90)
    surface.DrawTexturedRectUV(0, 0, w, h, 1, 0, 0, 1)

    local hover = view.hover or 0

    if ( hover > 0.01 ) then
        surface.SetDrawColor(255, 255, 255, 22 * hover)
        surface.DrawRect(0, 0, w, h)
    end

    local accent = view.accent or Scoreboard.COLOR_ACCENT
    local accentW = math.max(3, math.Round(h * 0.07))

    surface.SetDrawColor(accent.r, accent.g, accent.b, 255)
    surface.DrawRect(0, 0, accentW, h)

    if ( view.isLocal ) then
        surface.SetDrawColor(255, 255, 255, 70 + 50 * math.abs(math.sin(RealTime() * 2)))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end

    local pad = math.Round(h * 0.16)
    local textX = view.textX or (accentW + pad)
    local nameY = view.details and h * 0.32 or h * 0.5
    local nameW = Scoreboard.Text(view.nick or "", "ZB_Score_Name", textX, nameY, Scoreboard.COLOR_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    local badgeX = textX + nameW + pad

    for _, badge in ipairs(view.badges or {}) do
        badgeX = badgeX + Scoreboard.Badge(badge[1], badgeX, nameY, badge[2]) + pad * 0.5
    end

    if ( view.speaking ) then
        local barW = math.max(2, math.Round(h * 0.06))

        for bar = 1, 3 do
            local barH = h * (0.12 + 0.14 * math.abs(math.sin(RealTime() * 9 + bar * 1.3)))

            surface.SetDrawColor(Scoreboard.COLOR_GOOD)
            surface.DrawRect(badgeX + (bar - 1) * barW * 1.8, nameY - barH / 2, barW, barH)
        end
    end

    if ( view.details ) then
        local detailX = textX
        local detailY = h * 0.7

        for index, detail in ipairs(view.details) do
            if ( index > 1 ) then
                detailX = detailX + Scoreboard.Text("  ·  ", "ZB_Score_Small", detailX, detailY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end

            detailX = detailX + Scoreboard.Text(detail[1], "ZB_Score_Small", detailX, detailY, detail[2] or Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    local columns = view.columns or {}
    local centers = Scoreboard.ColumnCenters(w, h, #columns, view.reserved or pad)

    for index, column in ipairs(columns) do
        Scoreboard.Text(column[1], column.font or "ZB_Score_Body", centers[index], h * 0.5, column[2] or Scoreboard.COLOR_TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

--- Whether the current round keeps roles, kills and alive state secret from ordinary players; everything is shown again once the round is over.
---@realm client
---@return boolean
function Scoreboard.IsHiddenRound()
    if ( zb.ROUND_STATE == 2 ) then return false end

    local mode = CurrentRound and CurrentRound()

    return istable(mode) and mode.ScoreboardHidden == true
end

--- Whether the local player is staff and may see everything on the scoreboard.
---@realm client
---@return boolean
function Scoreboard.IsStaffViewer()
    local viewer = LocalPlayer()

    return IsValid(viewer) and viewer:IsAdmin()
end

--- Whether the local player may see a player's secret round details: their role, character, kills and whether they are alive.
---@realm client
---@param ply Player
---@return boolean
function Scoreboard.CanSeeDetails(ply)
    if ( ply == LocalPlayer() ) then return true end
    if ( Scoreboard.IsStaffViewer() ) then return true end

    return !Scoreboard.IsHiddenRound()
end

--- Whether a player should be listed at all, honouring modes that hide the dead or everyone but yourself.
---@realm client
---@param ply Player
---@return boolean
function Scoreboard.ShouldList(ply)
    local viewer = LocalPlayer()

    if ( ply == viewer or Scoreboard.IsStaffViewer() ) then return true end
    if ( viewer.GetNetVar and viewer:GetNetVar("disappearance", nil) ) then return false end

    local mode = CurrentRound and CurrentRound()

    if ( istable(mode) and mode.name == "fear" and !ply:Alive() ) then return false end

    return true
end

--- Returns the staff-only role details the server sent about a player, if any.
---@realm client
---@param ply Player
---@return table|nil
function Scoreboard.GetStaffInfo(ply)
    local info = zb.HaloAdminInfo

    if ( !istable(info) or !istable(info.players) ) then return end

    local index = ply:EntIndex()

    return info.players[index] or info.players[tostring(index)]
end

--- Returns the role the local player may see for a player: their own, everyone's for staff, or a public one in open rounds.
---@realm client
---@param ply Player
---@return string|nil name
---@return Color|nil color
---@return table|nil extras
function Scoreboard.GetRole(ply)
    local viewer = LocalPlayer()

    if ( ply == viewer and istable(viewer.role) and isstring(viewer.role.name) ) then
        local color = viewer.role.color

        return viewer.role.name, istable(color) and Color(color.r or 255, color.g or 255, color.b or 255) or nil
    end

    if ( Scoreboard.IsStaffViewer() ) then
        local info = Scoreboard.GetStaffInfo(ply)

        if ( istable(info) and isstring(info.name) and info.name != "" ) then
            local color = istable(info.color) and Color(info.color[1] or 255, info.color[2] or 255, info.color[3] or 255) or nil

            return info.name, color, info.extras
        end
    end

    if ( Scoreboard.IsHiddenRound() ) then return end

    local publicRole = ply:GetNWString("PlayerRole", "")

    if ( publicRole != "" ) then
        return publicRole
    end
end

--- Returns a player's in-game character name and colour, or nil when it matches their Steam name.
---@realm client
---@param ply Player
---@return string|nil
---@return Color
function Scoreboard.GetCharacter(ply)
    local name = ply.GetPlayerName and ply:GetPlayerName() or ""
    local color = ply.GetPlayerColor and ply:GetPlayerColor():ToColor() or Scoreboard.COLOR_TEXT

    if ( name == "" or string.lower(string.Trim(name)) == string.lower(string.Trim(ply:Nick())) ) then
        return nil, color
    end

    return name, color
end

--- Returns the badge label and colour for a player's usergroup, or nil for regular players.
---@realm client
---@param ply Player
---@return string|nil
---@return Color|nil
function Scoreboard.GetGroupBadge(ply)
    local group = ply:GetUserGroup() or "user"

    if ( group == "" or group == "user" ) then return end

    return string.upper(group), Scoreboard.GROUP_COLORS[group] or Color(110, 110, 120)
end

--- Returns the colour a ping value is drawn in.
---@realm client
---@param ping number
---@return Color
function Scoreboard.PingColor(ping)
    if ( ping < 80 ) then return Scoreboard.COLOR_GOOD end
    if ( ping < 160 ) then return Scoreboard.COLOR_WARN end

    return Scoreboard.COLOR_BAD
end

--- Formats seconds as m:ss, or h:mm:ss past an hour.
---@realm client
---@param seconds number
---@return string
function Scoreboard.FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds))

    if ( seconds >= 3600 ) then
        return string.format("%d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
    end

    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

--- Returns a readable name for the round being played.
---@realm client
---@return string
function Scoreboard.GetModeName()
    local mode = CurrentRound and CurrentRound()

    if ( !istable(mode) ) then return "Unknown mode" end
    if ( isstring(mode.PrintName) and mode.PrintName != "" ) then return mode.PrintName end

    local name = tostring(mode.name or "Unknown mode")

    return string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
end

--- Returns the round state line shown under the server name.
---@realm client
---@return string
function Scoreboard.GetRoundText()
    local state = zb.ROUND_STATE or 0

    if ( state == 0 ) then return "Waiting for players" end
    if ( state == 2 ) then return "Round over" end

    return "Round " .. Scoreboard.FormatTime(CurTime() - (zb.ROUND_START or CurTime()))
end

--- Sorts players for display: in open rounds the living and highest scoring first, in secret rounds by name only so the order gives nothing away.
---@realm client
---@param players table
function Scoreboard.SortPlayers(players)
    local revealed = !Scoreboard.IsHiddenRound() or Scoreboard.IsStaffViewer()

    table.sort(players, function(a, b)
        if ( revealed ) then
            local aliveA, aliveB = a:Alive(), b:Alive()

            if ( aliveA != aliveB ) then return aliveA end
            if ( a:Frags() != b:Frags() ) then return a:Frags() > b:Frags() end
        end

        return string.lower(a:Nick()) < string.lower(b:Nick())
    end)
end

--- Builds the view table a scoreboard row paints for a player, leaving out anything the local player may not see.
---@realm client
---@param ply Player
---@return table
function Scoreboard.BuildPlayerView(ply)
    local viewer = LocalPlayer()
    local spectator = ply:Team() == TEAM_SPECTATOR
    local revealed = Scoreboard.CanSeeDetails(ply)
    local staff = Scoreboard.IsStaffViewer()
    local view = {
        nick = ply:Nick(),
        isLocal = ply == viewer,
        badges = {},
        columns = {},
    }

    local groupText, groupColor = Scoreboard.GetGroupBadge(ply)

    if ( groupText ) then
        view.badges[#view.badges + 1] = {groupText, groupColor}
    end

    if ( ply:IsBot() ) then
        view.badges[#view.badges + 1] = {"BOT", Color(90, 90, 100)}
    end

    if ( ply:IsMuted() ) then
        view.badges[#view.badges + 1] = {"MUTED", Color(120, 40, 40)}
    end

    view.speaking = ply:IsSpeaking() and (view.isLocal or staff)

    local details = {}
    local statusText, statusColor

    if ( spectator ) then
        view.tone = "spectator"
        view.accent = Color(120, 120, 130)
        statusText, statusColor = "Spectating", Scoreboard.COLOR_TEXT_DIM
    elseif ( revealed ) then
        local characterName, characterColor = Scoreboard.GetCharacter(ply)
        local roleName, roleColor, extras = Scoreboard.GetRole(ply)

        if ( characterName ) then
            details[#details + 1] = {characterName, characterColor}
        end

        if ( roleName ) then
            details[#details + 1] = {roleName, roleColor or Scoreboard.COLOR_TEXT_DIM}
        end

        for _, extra in ipairs(staff and extras or {}) do
            details[#details + 1] = {tostring(extra), Scoreboard.COLOR_TEXT_DIM}
        end

        local alive = ply:Alive()

        view.tone = alive and "alive" or "dead"
        view.accent = roleColor or characterColor
        statusText = alive and "Alive" or "Dead"
        statusColor = alive and Scoreboard.COLOR_TEXT or Scoreboard.COLOR_TEXT_DIM
    else
        view.tone = "alive"
        view.accent = Scoreboard.COLOR_ACCENT
        statusText, statusColor = "In round", Scoreboard.COLOR_TEXT_DIM
    end

    if ( #details > 0 ) then
        view.details = details
    end

    local hiddenStat = {"—", Scoreboard.COLOR_TEXT_FAINT}
    local showStats = revealed and !spectator
    local ping = ply:Ping()

    view.columns[1] = {statusText, statusColor, font = "ZB_Score_Small"}
    view.columns[2] = showStats and {tostring(ply:Frags())} or hiddenStat
    view.columns[3] = showStats and {tostring(ply:Deaths())} or hiddenStat
    view.columns[4] = ply:IsBot() and {"BOT", Scoreboard.COLOR_TEXT_DIM} or {tostring(ping), Scoreboard.PingColor(ping)}

    return view
end

--- Tells the server whether the scoreboard is open, so staff receive everyone's roles while they look at it.
---@realm client
---@param bOpen boolean
function Scoreboard.SendOpenState(bOpen)
    if ( !Scoreboard.IsStaffViewer() ) then return end

    net.Start("ZB_ScoreboardOpen")
        net.WriteBool(bOpen)
    net.SendToServer()
end

local ROW = {}

function ROW:Init()
    self:SetText("")
    self.hover = 0
    self.bornAt = RealTime()
    self.currentY = nil

    self.avatar = vgui.Create("AvatarImage", self)
    self.avatar:SetMouseInputEnabled(false)

    self.muteButton = vgui.Create("DButton", self)
    self.muteButton:SetText("")

    self.muteButton.Paint = function(button, w, h)
        self:PaintMuteButton(button, w, h)
    end

    self.muteButton.DoClick = function(button)
        if ( IsValid(self.player) and hg.OpenPlayerSoundSettings ) then
            hg.OpenPlayerSoundSettings(button, self.player)
        end
    end
end

--- Binds the row to a player.
---@param ply Player
function ROW:SetPlayer(ply)
    self.player = ply
    self.avatar:SetPlayer(ply, 64)
    self.muteButton:SetVisible(ply != LocalPlayer() and !ply:IsBot())
end

function ROW:PerformLayout(w, h)
    local pad = math.Round(h * 0.12)
    local accentW = math.max(3, math.Round(h * 0.07))
    local avatarSize = h - pad * 2

    self.avatar:SetPos(accentW + pad, pad)
    self.avatar:SetSize(avatarSize, avatarSize)
    self.textX = accentW + pad * 2 + avatarSize

    local buttonSize = math.Round(h * 0.6)

    self.reserved = buttonSize + pad * 2
    self.muteButton:SetSize(buttonSize, buttonSize)
    self.muteButton:SetPos(w - pad - buttonSize, (h - buttonSize) / 2)
end

--- Draws the speaker button with the player's voice volume.
---@param button Panel
---@param w number
---@param h number
function ROW:PaintMuteButton(button, w, h)
    local ply = self.player

    if ( !IsValid(ply) ) then return end

    local showVolume = Scoreboard.CanSeeDetails(ply)
    local muted = ply:IsMuted() or (showVolume and ply:GetVoiceVolumeScale() <= 0)
    local hovered = button:IsHovered()

    draw.RoundedBox(4, 0, 0, w, h, hovered and Color(0, 0, 0, 140) or Color(0, 0, 0, 80))

    local iconSize = math.Round(h * 0.6)

    surface.SetMaterial(muted and matSoundMute or matSound)
    surface.SetDrawColor(255, 255, 255, hovered and 255 or 200)
    surface.DrawTexturedRect((w - iconSize) / 2, (h - iconSize) / 2, iconSize, iconSize)

    if ( muted or !showVolume ) then return end

    local volume = math.Clamp(ply:GetVoiceVolumeScale(), 0, 1)

    surface.SetDrawColor(Scoreboard.COLOR_GOOD)
    surface.DrawRect(2, h - 3, (w - 4) * volume, 2)
end

function ROW:Think()
    local hovered = self:IsHovered() or self:IsChildHovered()

    self.hover = Scoreboard.Approach(self.hover, hovered and 1 or 0, 14)

    local appear = Scoreboard.Ease((RealTime() - self.bornAt) / 0.35)
    local fade = self.removing and Scoreboard.Ease(1 - (RealTime() - self.removing) / 0.25) or 1

    self:SetAlpha(255 * appear * fade)

    if ( self.removing and RealTime() - self.removing > 0.25 ) then
        self:Remove()
    end
end

function ROW:Paint(w, h)
    local ply = self.player

    if ( !IsValid(ply) ) then return end

    local view = Scoreboard.BuildPlayerView(ply)

    view.hover = self.hover
    view.textX = self.textX
    view.reserved = self.reserved

    Scoreboard.PaintRow(w, h, view)
end

function ROW:DoClick()
    local ply = self.player

    if ( !IsValid(ply) or ply:IsBot() ) then return end

    gui.OpenURL("https://steamcommunity.com/profiles/" .. ply:SteamID64())
end

function ROW:DoRightClick()
    local ply = self.player

    if ( !IsValid(ply) ) then return end

    local menu = DermaMenu()

    if ( !ply:IsBot() ) then
        menu:AddOption("Steam profile", function()
            if ( IsValid(ply) ) then
                gui.OpenURL("https://steamcommunity.com/profiles/" .. ply:SteamID64())
            end
        end):SetIcon("icon16/user.png")
    end

    if ( zb.Experience and zb.Experience.AccountMenu ) then
        menu:AddOption("Account", function()
            if ( IsValid(ply) ) then
                zb.Experience.AccountMenu(ply)
            end
        end):SetIcon("icon16/vcard.png")
    end

    menu:AddOption("Copy SteamID", function()
        if ( IsValid(ply) ) then
            SetClipboardText(ply:SteamID())
        end
    end):SetIcon("icon16/page_copy.png")

    menu:AddOption("Copy name", function()
        if ( IsValid(ply) ) then
            SetClipboardText(ply:Nick())
        end
    end):SetIcon("icon16/textfield.png")

    menu:Open()
end

vgui.Register("ZBScoreboardRow", ROW, "DButton")

local SECTION = {}

function SECTION:Init()
    self.text = ""
    self.count = 0
    self.bornAt = RealTime()
    self:SetMouseInputEnabled(false)
end

function SECTION:Think()
    local fade = self.removing and Scoreboard.Ease(1 - (RealTime() - self.removing) / 0.25) or 1

    self:SetAlpha(255 * Scoreboard.Ease((RealTime() - self.bornAt) / 0.3) * fade)

    if ( self.removing and RealTime() - self.removing > 0.25 ) then
        self:Remove()
    end
end

function SECTION:Paint(w, h)
    local textW = Scoreboard.Text(string.upper(self.text), "ZB_Score_Small", 2, h / 2, Scoreboard.COLOR_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    local countW = Scoreboard.Text(tostring(self.count), "ZB_Score_Small", textW + 10, h / 2, Scoreboard.COLOR_ACCENT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    local lineX = textW + countW + 22

    surface.SetMaterial(matGradientRight)
    surface.SetDrawColor(Scoreboard.COLOR_OUTLINE_SOFT)
    surface.DrawTexturedRectUV(lineX, h / 2, w - lineX, 1, 1, 0, 0, 1)
end

vgui.Register("ZBScoreboardSection", SECTION, "Panel")

local COLUMN_HEADER = {}

function COLUMN_HEADER:Init()
    self:SetMouseInputEnabled(false)
    self.labels = {"Status", "Kills", "Deaths", "Ping"}
end

function COLUMN_HEADER:Paint(w, h)
    local rowH = self.rowHeight or h
    local pad = math.Round(rowH * 0.12)
    local reserved = math.Round(rowH * 0.6) + pad * 2
    local centers = Scoreboard.ColumnCenters(w, rowH, #self.labels, reserved)

    Scoreboard.Text("PLAYER", "ZB_Score_Tiny", math.Round(rowH * 0.07) + pad, h / 2, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    for index, label in ipairs(self.labels) do
        Scoreboard.Text(string.upper(label), "ZB_Score_Tiny", centers[index], h / 2, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

vgui.Register("ZBScoreboardColumns", COLUMN_HEADER, "Panel")

--- Creates a small outlined toggle or action button in the Z-City style.
---@realm client
---@param parent Panel
---@param text string|function Label, or a function returning it
---@param isActive function|nil Returns whether the toggle is on
---@param onClick function
---@return Panel
function Scoreboard.CreateButton(parent, text, isActive, onClick)
    local button = vgui.Create("DButton", parent)

    button:SetText("")
    button.hover = 0
    button.DoClick = onClick

    button.Paint = function(self, w, h)
        self.hover = Scoreboard.Approach(self.hover, self:IsHovered() and 1 or 0, 14)

        local active = isActive and isActive() or false
        local label = isfunction(text) and text() or text

        draw.RoundedBox(4, 0, 0, w, h, Color(active and 140 or 0, active and 20 or 0, active and 20 or 0, 120 + 60 * self.hover))

        surface.SetDrawColor(active and Color(255, 60, 60, 220) or Color(255, 0, 0, 90 + 110 * self.hover))
        surface.DrawOutlinedRect(0, 0, w, h, 1)

        Scoreboard.Text(label, "ZB_Score_Small", w / 2, h / 2, Scoreboard.COLOR_TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    return button
end

local FRAME = {}

function FRAME:Init()
    self.progress = 0
    self.target = 1
    self.entries = {}
    self.nextRefresh = 0
    self.serverName = GetHostName() or "Z-City"

    local frameW = math.min(ScrW() * 0.66, 1500)
    local frameH = ScrH() * 0.82

    self:SetSize(frameW, frameH)
    self:Center()
    self.baseY = self:GetY()

    local pad = math.Round(frameH * 0.02)

    self.pad = pad
    self.headerH = math.Round(frameH * 0.12)
    self.footerH = math.Round(frameH * 0.06)
    self.rowH = math.Clamp(math.Round(frameH * 0.06), 40, 72)
    self.rowGap = math.max(4, math.Round(self.rowH * 0.1))

    self.teamButton = Scoreboard.CreateButton(self, function()
        return LocalPlayer():Team() == TEAM_SPECTATOR and "Join the game" or "Spectate"
    end, nil, function()
        net.Start("ZB_SpecMode")
            net.WriteBool(LocalPlayer():Team() != TEAM_SPECTATOR)
        net.SendToServer()

        GAMEMODE:ScoreboardHide()
    end)

    self.muteAllButton = Scoreboard.CreateButton(self, "Mute all", function()
        return hg.muteall
    end, function()
        if ( hg.ToggleMuteAll ) then
            hg.ToggleMuteAll()
        end
    end)

    self.muteSpectatorsButton = Scoreboard.CreateButton(self, "Mute spectators", function()
        return hg.mutespect
    end, function()
        if ( hg.ToggleMuteSpectators ) then
            hg.ToggleMuteSpectators()
        end
    end)

    self.columns = vgui.Create("ZBScoreboardColumns", self)
    self.columns.rowHeight = self.rowH

    self.scroll = vgui.Create("DScrollPanel", self)
    self.scroll.Paint = function(panel, w, h)
        surface.SetDrawColor(Scoreboard.COLOR_PANEL)
        surface.DrawRect(0, 0, w, h)
    end

    local bar = self.scroll:GetVBar()

    bar:SetWide(6)
    bar:SetHideButtons(true)

    bar.Paint = function(panel, w, h)
        surface.SetDrawColor(0, 0, 0, 100)
        surface.DrawRect(0, 0, w, h)
    end

    bar.btnGrip.Paint = function(panel, w, h)
        draw.RoundedBox(3, 0, 0, w, h, Color(200, 30, 30, panel:IsHovered() and 230 or 160))
    end

    self.canvas = self.scroll:Add("Panel")
    self.canvas:Dock(TOP)

    self:Refresh(true)
end

function FRAME:PerformLayout(w, h)
    local pad = self.pad
    local buttonH = math.Round(self.footerH * 0.62)
    local buttonW = math.Round(buttonH * 5.2)

    self.teamButton:SetSize(buttonW, buttonH)
    self.teamButton:SetPos(w - pad - buttonW, pad + (self.headerH - pad - buttonH) * 0.5)

    local footerY = h - self.footerH + (self.footerH - buttonH) / 2

    self.muteSpectatorsButton:SetSize(buttonW, buttonH)
    self.muteSpectatorsButton:SetPos(w - pad - buttonW, footerY)
    self.muteAllButton:SetSize(math.Round(buttonW * 0.7), buttonH)
    self.muteAllButton:SetPos(w - pad * 1.5 - buttonW - self.muteAllButton:GetWide(), footerY)

    local columnsH = math.Round(self.rowH * 0.55)
    local listY = self.headerH + columnsH

    self.columns:SetPos(pad + pad / 2, self.headerH)
    self.columns:SetSize(w - pad * 3 - 6, columnsH)

    self.scroll:SetPos(pad, listY)
    self.scroll:SetSize(w - pad * 2, h - listY - self.footerH)
end

--- Rebuilds the ordered list of sections and rows, adding and removing panels so only changes animate.
---@param bInstant boolean|nil Skip the slide for rows that already exist
function FRAME:Refresh(bInstant)
    local playing, spectating = {}, {}

    for _, ply in player.Iterator() do
        if ( !Scoreboard.ShouldList(ply) ) then continue end

        if ( ply:Team() == TEAM_SPECTATOR ) then
            spectating[#spectating + 1] = ply
        else
            playing[#playing + 1] = ply
        end
    end

    Scoreboard.SortPlayers(playing)
    Scoreboard.SortPlayers(spectating)

    local order = {}

    local function AddSection(key, text, players)
        if ( #players == 0 ) then return end

        order[#order + 1] = {key = key, section = true, text = text, count = #players}

        for _, ply in ipairs(players) do
            order[#order + 1] = {key = ply, player = ply}
        end
    end

    AddSection("section.playing", "Playing", playing)
    AddSection("section.spectating", "Spectators", spectating)

    local wanted = {}

    for _, entry in ipairs(order) do
        wanted[entry.key] = true
    end

    for key, panel in pairs(self.entries) do
        if ( !wanted[key] or !IsValid(panel) ) then
            if ( IsValid(panel) and !panel.removing ) then
                panel.removing = RealTime()
            end

            self.entries[key] = nil
        end
    end

    local stagger = 0

    for _, entry in ipairs(order) do
        local panel = self.entries[entry.key]

        if ( !IsValid(panel) ) then
            if ( entry.section ) then
                panel = vgui.Create("ZBScoreboardSection", self.canvas)
            else
                panel = vgui.Create("ZBScoreboardRow", self.canvas)
                panel:SetPlayer(entry.player)
            end

            panel.bornAt = RealTime() + stagger
            stagger = stagger + (bInstant and 0.03 or 0)
            self.entries[entry.key] = panel
        end

        if ( entry.section ) then
            panel.text = entry.text
            panel.count = entry.count
        end
    end

    self.order = order
end

function FRAME:Think()
    self.progress = Scoreboard.Approach(self.progress, self.target, 10)

    local eased = Scoreboard.Ease(self.progress)

    self:SetAlpha(255 * eased)
    self:SetY(self.baseY + (1 - eased) * ScrH() * 0.03)

    if ( self.target == 0 and self.progress < 0.02 ) then
        self:Remove()

        return
    end

    if ( RealTime() >= self.nextRefresh ) then
        self.nextRefresh = RealTime() + Scoreboard.REFRESH_INTERVAL
        self.serverName = GetHostName() or self.serverName
        self:Refresh(false)
    end

    self:LayoutEntries()
end

--- Glides every row and section towards its place in the list.
function FRAME:LayoutEntries()
    local width = self.scroll:GetCanvas():GetWide()
    local pad = self.pad / 2
    local y = pad

    for _, entry in ipairs(self.order or {}) do
        local panel = self.entries[entry.key]

        if ( !IsValid(panel) ) then continue end

        local height = entry.section and math.Round(self.rowH * 0.6) or self.rowH

        panel.currentY = panel.currentY and Scoreboard.Approach(panel.currentY, y, 14) or y
        panel:SetPos(pad, math.Round(panel.currentY))
        panel:SetSize(width - pad * 2, height)

        y = y + height + self.rowGap
    end

    if ( self.canvas:GetTall() != y ) then
        self.canvas:SetTall(y)
    end
end

function FRAME:Paint(w, h)
    Scoreboard.PaintFrame(self, w, h)

    local pad = self.pad
    local titleY = pad + self.headerH * 0.28

    Scoreboard.Text(self.serverName, "ZB_Score_Title", pad * 1.5, titleY, Scoreboard.COLOR_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local infoParts = {game.GetMap(), Scoreboard.GetModeName(), Scoreboard.GetRoundText()}
    local infoX = pad * 1.5
    local infoY = pad + self.headerH * 0.62

    for index, part in ipairs(infoParts) do
        if ( index > 1 ) then
            infoX = infoX + Scoreboard.Text("   /   ", "ZB_Score_Body", infoX, infoY, Scoreboard.COLOR_OUTLINE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        infoX = infoX + Scoreboard.Text(part, "ZB_Score_Body", infoX, infoY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    local statsX = self.teamButton:GetX() - pad
    local statsY = self.teamButton:GetY() + self.teamButton:GetTall() / 2
    local tick = math.Round(1 / math.max(engine.ServerFrameTime(), 0.001))
    local stats = {
        {"TICK", tostring(tick)},
        {"PLAYERS", player.GetCount() .. " / " .. game.MaxPlayers()},
    }

    for _, stat in ipairs(stats) do
        local valueW = Scoreboard.Text(stat[2], "ZB_Score_Name", statsX, statsY, Scoreboard.COLOR_TEXT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        local labelW = Scoreboard.Text(stat[1], "ZB_Score_Tiny", statsX - valueW - 8, statsY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

        statsX = statsX - valueW - labelW - pad * 1.5
    end

    if ( Scoreboard.IsHiddenRound() ) then
        local staff = Scoreboard.IsStaffViewer()
        local note = staff and "STAFF VIEW: SECRET ROLES SHOWN" or "SECRET ROLES: DETAILS HIDDEN"

        surface.SetFont("ZB_Score_Tiny")

        local noteW, noteH = surface.GetTextSize(note)

        Scoreboard.Badge(note, statsX - noteW - noteH, statsY, staff and Color(170, 25, 25) or Color(70, 70, 80))
    end

    surface.SetMaterial(matGradientRight)
    surface.SetDrawColor(Scoreboard.COLOR_OUTLINE)
    surface.DrawTexturedRectUV(pad, self.headerH - 1, w - pad * 2, 1, 1, 0, 0, 1)

    local version = hg.Version and ("ZC Version: " .. hg.Version) or ""

    Scoreboard.Text(version, "ZB_Score_Small", pad * 1.5, h - self.footerH / 2, Scoreboard.COLOR_TEXT_FAINT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

--- Plays the open animation again, for example when Tab is pressed while the board is still fading out.
function FRAME:Open()
    self.target = 1
    self:MakePopup()
    self:SetKeyboardInputEnabled(false)
    self:SetMouseInputEnabled(true)
    Scoreboard.SendOpenState(true)
end

--- Fades the board out and removes it once hidden.
function FRAME:Close()
    if ( self.target == 0 ) then return end

    self.target = 0
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
    Scoreboard.SendOpenState(false)
end

function FRAME:OnRemove()
    if ( self.target != 0 ) then
        Scoreboard.SendOpenState(false)
    end
end

vgui.Register("ZBScoreboard", FRAME, "EditablePanel")

--- Opens the scoreboard, reusing the one still fading out if there is one.
---@realm client
---@return Panel
function Scoreboard.Show()
    Scoreboard.EnsureFonts()

    if ( !IsValid(scoreBoardMenu) ) then
        scoreBoardMenu = vgui.Create("ZBScoreboard")
    end

    scoreBoardMenu:Open()

    return scoreBoardMenu
end

--- Starts closing the scoreboard.
---@realm client
function Scoreboard.Hide()
    if ( IsValid(scoreBoardMenu) ) then
        scoreBoardMenu:Close()
    end
end

if ( IsValid(scoreBoardMenu) ) then
    scoreBoardMenu:Remove()
    scoreBoardMenu = nil
end
