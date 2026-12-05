--- Civil Unrest client side: the round intro and the result banner.
MODE.name = "unrest"
MODE.PrintName = "Civil Unrest"

local MODE = MODE

--- Seconds the result banner stays on screen.
local RESULT_DURATION = 8

--- Role name, colour and objective for each team, keyed by team index.
---@type table<number, table>
local teams = {
    [0] = {
        name = "a Citizen",
        color = Color(200, 120, 40),
        objective = "Overwhelm Civil Protection before they restore order.",
    },
    [1] = {
        name = "Civil Protection",
        color = Color(40, 110, 200),
        objective = "Suppress the uprising. Cuff or neutralise every citizen.",
    },
}

--- Result text for each winner value sent by the server.
---@type table<number, string>
local results = {
    [0] = "Neither side could claim the streets.",
    [1] = "The citizens have taken the streets.",
    [2] = "Civil Protection has restored order.",
    [3] = "Nobody is left standing.",
}

---@type table|nil
local currentResult

net.Receive("unrest.start", function()
    currentResult = nil
    surface.PlaySound("ambient/alarms/klaxon1.wav")
    zb.RemoveFade()
end)

net.Receive("unrest.roundend", function()
    currentResult = {
        text = results[net.ReadUInt(2)] or results[0],
        shownAt = CurTime(),
    }

    surface.PlaySound("ambient/alarms/warningbell1.wav")
end)

--- Fades the screen in from black at the start of the round.
---@realm client
function MODE:RenderScreenspaceEffects()
    if ( zb.ROUND_START + 7.5 < CurTime() ) then return end

    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1)

    surface.SetDrawColor(0, 0, 0, 255 * fade)
    surface.DrawRect(-1, -1, ScrW() + 1, ScrH() + 1)
end

--- Draws the round result for a few seconds after the round ends.
---@realm client
function MODE:DrawResult()
    if ( !currentResult ) then return end

    local elapsed = CurTime() - currentResult.shownAt

    if ( elapsed > RESULT_DURATION ) then
        currentResult = nil

        return
    end

    local alpha = 255 * math.Clamp(RESULT_DURATION - elapsed, 0, 1)

    draw.SimpleText(currentResult.text, "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.2, Color(255, 255, 255, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Shows the mode name, the player's side and their objective at the start of the round.
---@realm client
function MODE:HUDPaint()
    self:DrawResult()

    if ( zb.ROUND_START + 8.5 < CurTime() ) then return end

    local client = LocalPlayer()

    if ( !client:Alive() ) then return end

    local info = teams[client:Team()]

    if ( !info ) then return end

    zb.RemoveFade()

    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
    local roleColor = ColorAlpha(info.color, 255 * fade)

    draw.SimpleText("Civil Unrest", "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.1, Color(220, 220, 220, 255 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText("You are " .. info.name, "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.5, roleColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(info.objective, "ZB_HomicideMedium", ScrW() * 0.5, ScrH() * 0.9, roleColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Clears a leftover result banner when a new round begins.
---@realm client
function MODE:RoundStart()
    currentResult = nil
end
