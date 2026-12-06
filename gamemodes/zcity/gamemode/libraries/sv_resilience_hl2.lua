--- Project: Resilience round weights for the Half-Life 2 and Resilience modes, higher on the server's Half-Life 2 themed maps.
---@class zb.resilience
zb = zb or {}
zb.resilience = zb.resilience or {}

--- Half-Life 2 themed maps installed on the Resilience Z-City server, keyed by map name.
---@type table<string, boolean>
zb.resilience.hl2Maps = {
    ttt_city17 = true,
    ttt_city17_06b = true,
    ttt_citadel = true,
    ttt_combine_subway = true,
    ttt_combine_prison = true,
    ttt_combinebasev1 = true,
    ttt_overwatch = true,
    ttt_prospekt_fix1 = true,
    ttt_trainstationcourtyard = true,
    ttt_rebelbasement = true,
    gm_rebelbasement = true,
    ttt_hl2_office = true,
}

--- Round weight given to each mode on a Half-Life 2 themed map, keyed by mode name; NPC Defense stays at zero until it has been tested with players.
---@type table<string, number>
zb.resilience.hl2ModeChances = {
    hl2dm = 0.14,
    defense = 0,
    unrest = 0.16,
    outbreak = 0.14,
    rogue = 0.16,
}

--- Round weight given to the Resilience modes on every other map, keyed by mode name; NPC Defense stays at zero until it has been tested with players.
---@type table<string, number>
zb.resilience.otherModeChances = {
    defense = 0,
    unrest = 0.08,
    outbreak = 0.07,
    rogue = 0.07,
}

--- Returns whether the current map is one of the Half-Life 2 themed maps.
---@realm server
---@return boolean
function zb.resilience.IsHL2Map()
    return zb.resilience.hl2Maps[game.GetMap()] == true
end

--- Applies this map's round weights, and lets the Half-Life 2 modes run on Half-Life 2 themed maps even though those maps are small.
---@realm server
---@param bKeepQueue boolean|nil Leave the upcoming round queue as it is, as after a Lua refresh mid-session
function zb.resilience.ApplyHL2Modes(bKeepQueue)
    local bHL2Map = zb.resilience.IsHL2Map()
    local weights = bHL2Map and zb.resilience.hl2ModeChances or zb.resilience.otherModeChances

    for name, chance in pairs(weights) do
        local mode = zb.modes and zb.modes[name]

        if ( mode ) then
            if ( bHL2Map ) then
                mode.ForBigMaps = false
            end

            mode.ChanceFunction = function()
                return chance
            end
        end
    end

    if ( !bKeepQueue and zb.RerollChances ) then
        zb.RerollChances()
    end
end

hook.Add("InitPostEntity", "zb.resilience.ApplyHL2Modes", function()
    zb.resilience.ApplyHL2Modes()
end)

hook.Add("ZB_GamemodeLoaded", "zb.resilience.ApplyHL2Modes", function()
    zb.resilience.ApplyHL2Modes(true)
end)
