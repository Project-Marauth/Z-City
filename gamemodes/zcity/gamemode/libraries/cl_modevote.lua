--- Client side of the next-mode vote: the vote panel, its toggle key and console command, the spectator hint and the result message.
---@class zb.modeVote
---@field state table Last vote state the server sent: active, candidates, tallies, voters and choice.
---@field panel Panel|nil The open vote panel.
zb = zb or {}
zb.modeVote = zb.modeVote or {}
zb.modeVote.state = zb.modeVote.state or {
    active = false,
    candidates = {},
    tallies = {},
    voters = 0,
    choice = 0,
}

--- Console binding that toggles the panel while a vote is open (F4 by default).
local TOGGLE_BIND = "gm_showspare2"

--- Seconds between two votes sent from this client.
local CAST_COOLDOWN = 0.3

local COLOR_ACCENT = Color(239, 47, 47, 255)
local COLOR_OUTLINE = Color(255, 0, 0, 128)
local COLOR_FILL = Color(169, 0, 0, 100)
local COLOR_CHOSEN = Color(239, 47, 47, 70)
local COLOR_HOVER = Color(255, 255, 255, 15)
local COLOR_ROW = Color(0, 0, 0, 50)
local COLOR_DIM = Color(255, 255, 255, 150)
local COLOR_HINT_BG = Color(0, 0, 0, 160)

local nextCast = 0

--- Returns whether the vote panel is open and not on its way out.
---@realm client
---@return boolean
function zb.modeVote.IsOpen()
    local panel = zb.modeVote.panel

    return IsValid(panel) and !panel.Closing
end

--- Returns the key bound to the toggle, or nil when it is unbound.
---@realm client
---@return string|nil
function zb.modeVote.GetToggleKey()
    local key = input.LookupBinding(TOGGLE_BIND)

    return key and string.upper(key) or nil
end

--- Returns a line saying how many of the players who may vote have voted.
---@realm client
---@return string
function zb.modeVote.GetTurnoutText()
    local state = zb.modeVote.state
    local total = 0

    for _, tally in ipairs(state.tallies) do
        total = total + tally
    end

    return total .. " of " .. state.voters .. " voted"
end

--- Sends a vote for a candidate to the server; voting for the current choice again withdraws it.
---@realm client
---@param index integer
function zb.modeVote.Cast(index)
    if ( nextCast > CurTime() ) then return end

    nextCast = CurTime() + CAST_COOLDOWN

    net.Start("zb.modevote.cast")
    net.WriteUInt(index, 4)
    net.SendToServer()

    surface.PlaySound("buttons/lightswitch2.wav")
end

--- Draws the panel's title and turnout line.
---@realm client
---@param width number
---@param headerHeight number
function zb.modeVote.PaintHeader(width, headerHeight)
    draw.SimpleText("Vote for the next mode", "ZB_InterfaceMedium", width * 0.5, headerHeight * 0.4, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(zb.modeVote.GetTurnoutText(), "ZB_InterfaceSmall", width * 0.5, headerHeight * 0.8, COLOR_DIM, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Draws one candidate row: a bar filled by its share of the voters, its name and its vote count, highlighted when it is this player's choice.
---@realm client
---@param button Panel
---@param width number
---@param height number
function zb.modeVote.PaintRow(button, width, height)
    local state = zb.modeVote.state
    local index = button.candidateIndex
    local tally = state.tallies[index] or 0
    local bChosen = state.choice == index
    local padding = ScreenScale(4)

    button.fill = Lerp(FrameTime() * 5, button.fill or 0, width * (tally / math.max(state.voters, 1)))

    surface.SetDrawColor(COLOR_ROW)
    surface.DrawRect(0, 0, width, height)

    surface.SetDrawColor(COLOR_FILL)
    surface.DrawRect(0, 0, button.fill, height)

    if ( bChosen ) then
        surface.SetDrawColor(COLOR_CHOSEN)
        surface.DrawRect(0, 0, width, height)
    end

    if ( button:IsHovered() ) then
        surface.SetDrawColor(COLOR_HOVER)
        surface.DrawRect(0, 0, width, height)
    end

    surface.SetDrawColor(bChosen and COLOR_ACCENT or COLOR_OUTLINE)
    surface.DrawOutlinedRect(0, 0, width, height, bChosen and 2 or 1)

    draw.SimpleText(state.candidates[index] or "", "ZB_InterfaceMedium", padding, height * 0.5, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText(tostring(tally), "ZB_InterfaceMedium", width - padding, height * 0.5, color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

--- Draws the close button in the style of the map vote's exit button.
---@realm client
---@param width number
---@param height number
function zb.modeVote.PaintCloseButton(width, height)
    local key = zb.modeVote.GetToggleKey()
    local label = key and ("Close (" .. key .. ")") or "Close"

    surface.SetDrawColor(COLOR_OUTLINE)
    surface.DrawOutlinedRect(0, 0, width, height, 2)

    draw.SimpleText(label, "ZB_InterfaceSmall", width * 0.5, height * 0.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Opens the vote panel on the right of the screen when a vote is open for this player.
---@realm client
function zb.modeVote.Open()
    local state = zb.modeVote.state

    if ( !state.active or zb.modeVote.IsOpen() ) then return end

    if ( IsValid(zb.modeVote.panel) ) then
        zb.modeVote.panel:Remove()
    end

    local padding = ScreenScale(4)
    local headerHeight = ScreenScale(24)
    local rowHeight = ScreenScale(16)
    local gap = ScreenScale(2)
    local footerHeight = ScreenScale(12)
    local width = math.max(ScrW() * 0.26, ScreenScale(140))
    local height = headerHeight + #state.candidates * (rowHeight + gap) + gap + footerHeight + padding

    ---@type Panel
    local frame = vgui.Create("ZFrame")
    frame:SetSize(width, height)
    frame:SetPos(ScrW() - width - ScrW() * 0.02, ScrH() * 0.5 - height * 0.5)
    frame:SetTitle("")
    frame:ShowCloseButton(false)
    frame:SetDraggable(false)
    frame:DockPadding(padding, headerHeight, padding, padding)
    frame:MakePopup()
    frame:SetKeyboardInputEnabled(false)

    frame.PaintOver = function(_, w)
        zb.modeVote.PaintHeader(w, headerHeight)
    end

    for index = 1, #state.candidates do
        ---@type Panel
        local row = vgui.Create("DButton", frame)
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, gap)
        row:SetTall(rowHeight)
        row:SetText("")
        row.candidateIndex = index
        row.Paint = zb.modeVote.PaintRow

        row.DoClick = function(self)
            zb.modeVote.Cast(self.candidateIndex)
        end
    end

    ---@type Panel
    local closeButton = vgui.Create("DButton", frame)
    closeButton:Dock(BOTTOM)
    closeButton:SetTall(footerHeight)
    closeButton:SetText("")

    closeButton.Paint = function(_, w, h)
        zb.modeVote.PaintCloseButton(w, h)
    end

    closeButton.DoClick = function()
        zb.modeVote.Close()
    end

    zb.modeVote.panel = frame
end

--- Closes the vote panel if it is open.
---@realm client
function zb.modeVote.Close()
    if ( zb.modeVote.IsOpen() ) then
        zb.modeVote.panel:Close()
    end
end

--- Opens the vote panel when it is closed and closes it when it is open.
---@realm client
function zb.modeVote.Toggle()
    if ( zb.modeVote.IsOpen() ) then
        zb.modeVote.Close()
    else
        zb.modeVote.Open()
    end
end

--- Reads a vote state message from the server.
---@realm client
---@return table state
---@return boolean bAutoOpen
function zb.modeVote.ReadState()
    local state = {
        active = net.ReadBool(),
        candidates = {},
        tallies = {},
        voters = 0,
        choice = 0,
    }

    if ( !state.active ) then
        return state, false
    end

    local count = net.ReadUInt(4)

    for i = 1, count do
        state.candidates[i] = net.ReadString()
        state.tallies[i] = net.ReadUInt(8)
    end

    state.voters = net.ReadUInt(8)
    state.choice = net.ReadUInt(4)

    return state, net.ReadBool()
end

--- Applies a vote state from the server: closes the panel when the vote is over for this player, rebuilds it when the candidates changed, and opens it when the server asks.
---@realm client
function zb.modeVote.HandleSync()
    local previous = zb.modeVote.state
    local state, bAutoOpen = zb.modeVote.ReadState()

    zb.modeVote.state = state

    if ( !state.active ) then
        zb.modeVote.Close()

        return
    end

    local bChanged = table.concat(previous.candidates, "\n") != table.concat(state.candidates, "\n")

    if ( bChanged and IsValid(zb.modeVote.panel) ) then
        local bWasOpen = zb.modeVote.IsOpen()

        zb.modeVote.panel:Remove()

        if ( bWasOpen ) then
            zb.modeVote.Open()
        end
    end

    if ( bAutoOpen ) then
        zb.modeVote.Open()
    end
end

--- Prints the vote result in chat.
---@realm client
function zb.modeVote.HandleResult()
    local message = net.ReadString()
    local label = net.ReadString()

    chat.AddText(COLOR_ACCENT, "[Mode vote] ", color_white, message, COLOR_ACCENT, label)
end

--- Toggles the panel when the toggle key is pressed during a vote, and swallows that key press.
---@realm client
---@param bind string
---@param bPressed boolean
---@return boolean|nil
function zb.modeVote.HandleBind(bind, bPressed)
    if ( bind != TOGGLE_BIND or !bPressed ) then return end
    if ( !zb.modeVote.state.active ) then return end

    zb.modeVote.Toggle()

    return true
end

--- Draws a hint on the spectator screen telling the player how to open the vote while it is closed.
---@realm client
function zb.modeVote.PaintHint()
    if ( !zb.modeVote.state.active or zb.modeVote.IsOpen() ) then return end

    local key = zb.modeVote.GetToggleKey()
    local action = key and ("Press " .. key) or "Type zb_modevote in the console"
    local text = action .. " to vote for the next mode (" .. zb.modeVote.GetTurnoutText() .. ")"

    surface.SetFont("ZB_InterfaceSmall")

    local textWidth, textHeight = surface.GetTextSize(text)
    local padding = ScreenScale(3)
    local boxWidth = textWidth + padding * 2
    local boxHeight = textHeight + padding
    local x = ScrW() * 0.5 - boxWidth * 0.5
    local y = ScrH() * 0.8 - boxHeight

    surface.SetDrawColor(COLOR_HINT_BG)
    surface.DrawRect(x, y, boxWidth, boxHeight)

    surface.SetDrawColor(COLOR_OUTLINE)
    surface.DrawOutlinedRect(x, y, boxWidth, boxHeight, 1)

    draw.SimpleText(text, "ZB_InterfaceSmall", ScrW() * 0.5, y + boxHeight * 0.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Asks the server for the vote state, so players who join mid-round see a vote that is already open.
---@realm client
function zb.modeVote.RequestState()
    net.Start("zb.modevote.request")
    net.SendToServer()
end

net.Receive("zb.modevote.sync", function()
    zb.modeVote.HandleSync()
end)

net.Receive("zb.modevote.result", function()
    zb.modeVote.HandleResult()
end)

concommand.Add("zb_modevote", function()
    zb.modeVote.Toggle()
end, nil, "Open or close the vote for the next mode while you are dead or spectating.")

hook.Add("PlayerBindPress", "zb.modevote.PlayerBindPress", function(_, bind, bPressed)
    return zb.modeVote.HandleBind(bind, bPressed)
end)

hook.Add("HUDPaint", "zb.modevote.HUDPaint", function()
    zb.modeVote.PaintHint()
end)

hook.Add("InitPostEntity", "zb.modevote.InitPostEntity", function()
    zb.modeVote.RequestState()
end)

if ( IsValid(LocalPlayer()) ) then
    zb.modeVote.RequestState()
end
