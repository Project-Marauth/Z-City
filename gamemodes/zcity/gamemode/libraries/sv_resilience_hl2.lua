--- Project: Resilience settings that let the Half-Life 2 modes run on the server's Half-Life 2 themed maps.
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

--- Round weight given to each Half-Life 2 mode on a Half-Life 2 themed map, keyed by mode name.
---@type table<string, number>
zb.resilience.hl2ModeChances = {
    hl2dm = 0.14,
    defense = 0.06,
    unrest = 0.12,
    outbreak = 0.10,
}

--- Returns whether the current map is one of the Half-Life 2 themed maps.
---@realm server
---@return boolean
function zb.resilience.IsHL2Map()
    return zb.resilience.hl2Maps[game.GetMap()] == true
end

--- Lets the Half-Life 2 modes run on Half-Life 2 themed maps even though those maps are small, and weights them up there.
---@realm server
function zb.resilience.ApplyHL2Modes()
    if ( !zb.resilience.IsHL2Map() ) then return end

    for name, chance in pairs(zb.resilience.hl2ModeChances) do
        local mode = zb.modes and zb.modes[name]

        if ( mode ) then
            mode.ForBigMaps = false

            mode.ChanceFunction = function()
                return chance
            end
        end
    end

    if ( zb.RerollChances ) then
        zb.RerollChances()
    end
end

hook.Add("InitPostEntity", "zb.resilience.ApplyHL2Modes", function()
    zb.resilience.ApplyHL2Modes()
end)
