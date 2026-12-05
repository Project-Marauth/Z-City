--- Rogue Unit client side: the private role intro and the result banner.
MODE.name = "rogue"
MODE.PrintName = "Rogue Unit"

local MODE = MODE

--- Seconds the result banner stays on screen.
local RESULT_DURATION = 8

local colorUnit = Color(70, 140, 220)
local colorRogue = Color(200, 30, 30)

--- Result text for each winner value sent by the server.
---@type table<number, string>
local results = {
    [1] = "The squad stopped the rogue unit.",
    [2] = "The rogue unit wiped out the squad.",
    [3] = "Nobody walked out alive.",
}

---@type boolean
local bIsRogue = false

---@type table|nil
local currentResult

net.Receive("rogue.start", function()
    bIsRogue = false
    currentResult = nil
    surface.PlaySound("npc/overwatch/radiovoice/on1.wav")
    zb.RemoveFade()
end)

net.Receive("rogue.role", function()
    bIsRogue = net.ReadBool()
end)

net.Receive("rogue.roundend", function()
    local winner = net.ReadUInt(2)
    local rogueName = net.ReadString()
    local text = results[winner] or results[3]

    if ( rogueName != "" ) then
        text = text .. " The rogue was " .. rogueName .. "."
    end

    currentResult = {
        text = text,
        shownAt = CurTime(),
    }

    surface.PlaySound("npc/overwatch/radiovoice/off4.wav")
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

--- Shows the mode name, the player's own role and their objective at the start of the round.
---@realm client
function MODE:HUDPaint()
    self:DrawResult()

    if ( zb.ROUND_START + 8.5 < CurTime() ) then return end

    local client = LocalPlayer()

    if ( !client:Alive() ) then return end

    zb.RemoveFade()

    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
    local roleColor = ColorAlpha(bIsRogue and colorRogue or colorUnit, 255 * fade)
    local roleText = bIsRogue and "You are the Rogue Unit" or "You are part of the squad"
    local objective = bIsRogue and "Eliminate the whole squad without being caught. You carry a silenced pistol, a knife, poisons and explosives." or "One of your squad has gone rogue. Find them before they kill you all."

    draw.SimpleText("Rogue Unit", "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.1, Color(220, 220, 220, 255 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(roleText, "ZB_HomicideMediumLarge", ScrW() * 0.5, ScrH() * 0.5, roleColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(objective, "ZB_HomicideMedium", ScrW() * 0.5, ScrH() * 0.9, roleColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Clears a leftover result banner when a new round begins.
---@realm client
function MODE:RoundStart()
    currentResult = nil
end
