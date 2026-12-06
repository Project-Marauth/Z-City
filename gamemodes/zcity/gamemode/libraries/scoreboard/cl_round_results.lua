--- The end-of-round results screen every mode opens, drawn with the same rows and frame as the scoreboard. Everything is revealed here because the round is over.
---@class hg.RoundResults
hg.RoundResults = hg.RoundResults or {}

local RoundResults = hg.RoundResults
hg.Scoreboard = hg.Scoreboard or {}

local Scoreboard = hg.Scoreboard

local matGradientRight = Material("gui/gradient")

--- Builds a results row for a player with the usual defaults: character, role colour, alive or died, and kills as the score.
---@realm client
---@param ply Player
---@return table
function RoundResults.PlayerRow(ply)
    local characterName, characterColor = Scoreboard.GetCharacter(ply)
    local alive = ply:Alive()

    return {
        nick = ply:Nick(),
        steamID64 = !ply:IsBot() and ply:SteamID64() or nil,
        characterName = characterName,
        characterColor = characterColor,
        status = alive and "Alive" or "Died",
        statusColor = alive and Scoreboard.COLOR_TEXT or Scoreboard.COLOR_TEXT_DIM,
        score = ply:Frags(),
        tone = alive and "alive" or "dead",
        accent = characterColor,
        alive = alive,
        isLocal = ply == LocalPlayer(),
        badges = {},
    }
end

--- Collects a row for every player who took part, lets the mode adjust each one, and sorts survivors and top scorers first.
---@realm client
---@param customize function|nil Called as customize(ply, row) to change a row before it is shown
---@return table
function RoundResults.CollectPlayers(customize)
    local rows = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() == TEAM_SPECTATOR ) then continue end

        local row = RoundResults.PlayerRow(ply)

        if ( customize ) then
            customize(ply, row)
        end

        rows[#rows + 1] = row
    end

    table.sort(rows, function(a, b)
        if ( a.pinned != b.pinned ) then return a.pinned == true end
        if ( a.alive != b.alive ) then return a.alive == true end

        local scoreA, scoreB = tonumber(a.score) or 0, tonumber(b.score) or 0

        if ( scoreA != scoreB ) then return scoreA > scoreB end

        return string.lower(a.nick or "") < string.lower(b.nick or "")
    end)

    return rows
end

local ROW = {}

function ROW:Init()
    self:SetText("")
    self.hover = 0
    self.bornAt = RealTime()

    self.avatar = vgui.Create("AvatarImage", self)
    self.avatar:SetMouseInputEnabled(false)
end

--- Binds the row to a results entry.
---@param data table
function ROW:SetData(data)
    self.data = data

    if ( data.steamID64 ) then
        self.avatar:SetSteamID(data.steamID64, 64)
    else
        self.avatar:SetVisible(false)
    end
end

function ROW:PerformLayout(w, h)
    local pad = math.Round(h * 0.12)
    local accentW = math.max(3, math.Round(h * 0.07))
    local avatarSize = h - pad * 2

    self.avatar:SetPos(accentW + pad, pad)
    self.avatar:SetSize(avatarSize, avatarSize)
    self.textX = accentW + pad * 2 + avatarSize
end

function ROW:Think()
    self.hover = Scoreboard.Approach(self.hover, self:IsHovered() and 1 or 0, 14)

    local appear = Scoreboard.Ease((RealTime() - self.bornAt) / 0.4)

    self:SetAlpha(255 * appear)
end

function ROW:Paint(w, h)
    local data = self.data

    if ( !data ) then return end

    local details = {}

    if ( data.characterName ) then
        details[#details + 1] = {data.characterName, data.characterColor}
    end

    if ( data.roleName ) then
        details[#details + 1] = {data.roleName, data.roleColor or Scoreboard.COLOR_TEXT_DIM}
    end

    Scoreboard.PaintRow(w, h, {
        tone = data.tone,
        accent = data.accent,
        nick = data.nick,
        badges = data.badges,
        details = #details > 0 and details or nil,
        isLocal = data.isLocal,
        hover = self.hover,
        textX = self.textX,
        reserved = math.Round(h * 0.2),
        columns = {
            {data.status or "", data.statusColor or Scoreboard.COLOR_TEXT_DIM, font = "ZB_Score_Small"},
            {tostring(data.score or ""), data.scoreColor},
        },
    })
end

function ROW:DoClick()
    if ( !self.data or !self.data.steamID64 ) then return end

    gui.OpenURL("https://steamcommunity.com/profiles/" .. self.data.steamID64)
end

vgui.Register("ZBRoundResultsRow", ROW, "DButton")

local FRAME = {}

function FRAME:Init()
    self.progress = 0
    self.target = 1

    local frameW = math.min(ScrW() / 2.5, 900)
    local frameH = ScrH() / 1.2

    self:SetSize(frameW, frameH)
    self:SetPos(ScrW() / 1.3 - frameW / 2, ScrH() / 2 - frameH / 2)
    self.baseX = self:GetX()

    self.pad = math.Round(frameH * 0.02)
    self.headerH = math.Round(frameH * 0.13)
    self.rowH = math.Clamp(math.Round(frameH * 0.065), 40, 72)

    self.closeButton = Scoreboard.CreateButton(self, "Close", nil, function()
        self:Close()
    end)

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
end

--- Fills the screen with a round's results.
---@param data table title, subtitle, subtitleColor, statusLabel, scoreLabel, rows
function FRAME:SetResults(data)
    self.data = data

    local gap = math.max(4, math.Round(self.rowH * 0.1))

    for index, rowData in ipairs(data.rows or {}) do
        local row = self.scroll:Add("ZBRoundResultsRow")

        row:SetTall(self.rowH)
        row:Dock(TOP)
        row:DockMargin(self.pad / 2, index == 1 and self.pad / 2 or 0, self.pad / 2, gap)
        row:SetData(rowData)
        row.bornAt = RealTime() + 0.15 + index * 0.04
    end
end

function FRAME:PerformLayout(w, h)
    local pad = self.pad
    local buttonH = math.Round(self.rowH * 0.6)
    local buttonW = math.Round(buttonH * 3)
    local columnsH = math.Round(self.rowH * 0.55)

    self.closeButton:SetSize(buttonW, buttonH)
    self.closeButton:SetPos(w - pad - buttonW, pad)

    self.scroll:SetPos(pad, self.headerH + columnsH)
    self.scroll:SetSize(w - pad * 2, h - self.headerH - columnsH - pad)
end

function FRAME:Think()
    self.progress = Scoreboard.Approach(self.progress, self.target, 8)

    local eased = Scoreboard.Ease(self.progress)

    self:SetAlpha(255 * eased)
    self:SetX(self.baseX + (1 - eased) * ScrW() * 0.04)

    if ( self.target == 0 and self.progress < 0.02 ) then
        self:Remove()
    end
end

function FRAME:Paint(w, h)
    Scoreboard.PaintFrame(self, w, h)

    local data = self.data or {}
    local pad = self.pad
    local titleY = pad + self.headerH * 0.3

    Scoreboard.Text(data.title or "Round over", "ZB_Score_Title", pad * 1.5, titleY, Scoreboard.COLOR_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    if ( data.subtitle ) then
        Scoreboard.Text(data.subtitle, "ZB_Score_Body", pad * 1.5, pad + self.headerH * 0.68, data.subtitleColor or Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    surface.SetMaterial(matGradientRight)
    surface.SetDrawColor(Scoreboard.COLOR_OUTLINE)
    surface.DrawTexturedRectUV(pad, self.headerH - 1, w - pad * 2, 1, 1, 0, 0, 1)

    local columnsH = math.Round(self.rowH * 0.55)
    local columnsY = self.headerH + columnsH / 2
    local rowW = self.scroll:GetCanvas():GetWide() - pad
    local centers = Scoreboard.ColumnCenters(rowW, self.rowH, 2, math.Round(self.rowH * 0.2))
    local originX = pad + pad / 2

    Scoreboard.Text("PLAYER", "ZB_Score_Tiny", originX + math.Round(self.rowH * 0.19), columnsY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    Scoreboard.Text(string.upper(data.statusLabel or "Status"), "ZB_Score_Tiny", originX + centers[1], columnsY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    Scoreboard.Text(string.upper(data.scoreLabel or "Kills"), "ZB_Score_Tiny", originX + centers[2], columnsY, Scoreboard.COLOR_TEXT_DIM, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Fades the results out and removes them.
function FRAME:Close()
    if ( self.target == 0 ) then return end

    self.target = 0
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
end

vgui.Register("ZBRoundResults", FRAME, "EditablePanel")

--- Opens the results screen, replacing any that is still up, and stores it in hmcdEndMenu so modes can close it when the next round starts.
---@realm client
---@param data table title, subtitle, subtitleColor, statusLabel, scoreLabel, rows (from CollectPlayers or built by the mode)
---@return Panel
function RoundResults.Open(data)
    Scoreboard.EnsureFonts()

    if ( IsValid(hmcdEndMenu) ) then
        hmcdEndMenu:Remove()
    end

    local panel = vgui.Create("ZBRoundResults")

    panel:SetResults(data)
    panel:MakePopup()
    panel:SetKeyboardInputEnabled(false)

    hmcdEndMenu = panel

    return panel
end
