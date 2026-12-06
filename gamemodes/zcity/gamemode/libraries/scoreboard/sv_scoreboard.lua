--- Lets staff receive everyone's roles while their scoreboard is open, through the same admin-only role feed the spectator halos use.
util.AddNetworkString("ZB_ScoreboardOpen")

--- Records whether a staff member's scoreboard is open; anyone else is ignored.
---@realm server
---@param len number
---@param ply Player
local function ReceiveScoreboardOpen(len, ply)
    if ( !IsValid(ply) ) then return end

    local bOpen = net.ReadBool()

    if ( !bOpen or !ply:IsAdmin() ) then
        ply.ZB_ScoreboardOpen = nil

        return
    end

    if ( (ply.ZB_ScoreboardNextOpen or 0) > CurTime() ) then return end

    ply.ZB_ScoreboardNextOpen = CurTime() + 0.1

    ply.ZB_ScoreboardOpen = true
    ply.ZB_HaloSynced = nil
end

net.Receive("ZB_ScoreboardOpen", ReceiveScoreboardOpen)
