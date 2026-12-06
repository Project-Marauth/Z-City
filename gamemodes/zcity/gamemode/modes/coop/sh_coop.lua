local MODE = MODE

zb = zb or {}
zb.Points = zb.Points or {}

zb.Points.HMCD_COOP_SPAWN = zb.Points.HMCD_COOP_SPAWN or {}
zb.Points.HMCD_COOP_SPAWN.Color = Color(255,255,255)
zb.Points.HMCD_COOP_SPAWN.Name = "HMCD_COOP_SPAWN"

MODE.Maps = {
    ["d1_trainstation_01"] = {PlayerEqipment = "citizen"},
    ["d1_trainstation_02"] = {PlayerEqipment = "citizen"},
    ["d1_trainstation_03"] = {PlayerEqipment = "citizen"},
    ["d1_trainstation_04"] = {PlayerEqipment = "citizen"},
    ["d1_trainstation_05"] = {PlayerEqipment = "citizen"},
    ["d1_trainstation_06"] = {PlayerEqipment = "refugee"},
    ["d1_canals_01"] = {PlayerEqipment = "refugee"},
    ["d1_canals_01a"] = {PlayerEqipment = "refugee"},
    ["d1_canals_02"] = {PlayerEqipment = "refugee"},
    ["d1_canals_03"] = {PlayerEqipment = "refugee"},
    ["d1_canals_05"] = {PlayerEqipment = "refugee"},
    ["d1_canals_06"] = {PlayerEqipment = "refugee"},
    ["d1_canals_07"] = {PlayerEqipment = "refugee"},
    ["d1_canals_08"] = {PlayerEqipment = "refugee"},
    ["d1_canals_09"] = {PlayerEqipment = "refugee"},
    ["d1_canals_10"] = {PlayerEqipment = "refugee"},
    ["d1_canals_11"] = {PlayerEqipment = "refugee"},
    ["d1_canals_12"] = {PlayerEqipment = "refugee"},
    ["d1_canals_13"] = {PlayerEqipment = "refugee"},
    ["d1_eli_01"] = {PlayerEqipment = "refugee"},
    ["d1_town_01"] = {PlayerEqipment = "rebel"},
    ["d1_town_01a"] = {PlayerEqipment = "rebel"},
    ["d1_town_02"] = {PlayerEqipment = "rebel"},
    ["d1_town_02a"] = {PlayerEqipment = "rebel"},
    ["d1_town_03"] = {PlayerEqipment = "rebel"},
    ["d1_town_04"] = {PlayerEqipment = "rebel"},
    ["d1_town_05"] = {PlayerEqipment = "rebel"},
    ["d2_*"] = {PlayerEqipment = "rebel"}
}

zb.coop = zb.coop or {}

--- Seconds from the end of a map to the next map or the restart, long enough for the closing credits to play out.
zb.coop.CREDITS_TIME = 16

--- Seconds from the end of a map to the closing credits showing up.
zb.coop.RESULT_DELAY = 1.5

MODE.end_time = zb.coop.CREDITS_TIME

--- Half-Life 2's chapters in order, each with the campaign maps it covers, for the intro card and the results screen.
---@type table[]
zb.coop.CHAPTERS = {
    {name = "Point Insertion", maps = {"d1_trainstation_01", "d1_trainstation_02", "d1_trainstation_03", "d1_trainstation_04"}},
    {name = "A Red Letter Day", maps = {"d1_trainstation_05", "d1_trainstation_06"}},
    {name = "Route Kanal", maps = {"d1_canals_01", "d1_canals_01a", "d1_canals_02", "d1_canals_03", "d1_canals_05"}},
    {name = "Water Hazard", maps = {"d1_canals_06", "d1_canals_07", "d1_canals_08", "d1_canals_09", "d1_canals_10", "d1_canals_11", "d1_canals_12", "d1_canals_13"}},
    {name = "Black Mesa East", maps = {"d1_eli_01", "d1_eli_02"}},
    {name = "We Don't Go to Ravenholm", maps = {"d1_town_01", "d1_town_01a", "d1_town_02", "d1_town_02a", "d1_town_03", "d1_town_04", "d1_town_05"}},
    {name = "Highway 17", maps = {"d2_coast_01", "d2_coast_03", "d2_coast_04", "d2_coast_05", "d2_coast_07", "d2_coast_08"}},
    {name = "Sandtraps", maps = {"d2_coast_09", "d2_coast_10", "d2_coast_11", "d2_coast_12", "d2_prison_01"}},
    {name = "Nova Prospekt", maps = {"d2_prison_02", "d2_prison_03", "d2_prison_04", "d2_prison_05"}},
    {name = "Entanglement", maps = {"d2_prison_06", "d2_prison_07", "d2_prison_08", "d3_c17_01"}},
    {name = "Anticitizen One", maps = {"d3_c17_02", "d3_c17_03", "d3_c17_04", "d3_c17_05", "d3_c17_06a", "d3_c17_06b", "d3_c17_07", "d3_c17_08"}},
    {name = "\"Follow Freeman!\"", maps = {"d3_c17_09", "d3_c17_10a", "d3_c17_10b", "d3_c17_11", "d3_c17_12", "d3_c17_12b", "d3_c17_13"}},
    {name = "Our Benefactors", maps = {"d3_citadel_01", "d3_citadel_02", "d3_citadel_03", "d3_citadel_04", "d3_citadel_05"}},
    {name = "Dark Energy", maps = {"d3_breen_01"}},
}

--- Player classes on the enemy side, played by people who took over an NPC; they never count as the squad.
---@type table<string, boolean>
zb.coop.ENEMY_CLASSES = {
    Combine = true,
    Metrocop = true,
    headcrabzombie = true,
}

--- Returns the chapter a campaign map belongs to.
---@realm shared
---@param map string|nil Map name, the current map when left out.
---@return number|nil number Chapter number.
---@return string|nil name Chapter name.
function zb.coop.GetChapter(map)
    map = map or game.GetMap()

    for number, chapter in ipairs(zb.coop.CHAPTERS) do
        if ( table.HasValue(chapter.maps, map) ) then
            return number, chapter.name
        end
    end
end

--- Returns whether a map opens its chapter, or lies outside the campaign's chapters, so it gets the full chapter card rather than a caption.
---@realm shared
---@param map string|nil Map name, the current map when left out.
---@return boolean
function zb.coop.IsChapterStart(map)
    map = map or game.GetMap()

    for _, chapter in ipairs(zb.coop.CHAPTERS) do
        if ( table.HasValue(chapter.maps, map) ) then
            return chapter.maps[1] == map
        end
    end

    return true
end

--- Returns whether a player is alive on the squad's side: not a taken-over enemy and not already through the exit.
---@realm shared
---@param ply Player
---@return boolean
function zb.coop.IsSquadAlive(ply)
    return IsValid(ply) and ply:Alive() and !zb.coop.ENEMY_CLASSES[ply.PlayerClassName] and !ply:GetNW2Bool("zb.coop.reached", false)
end
