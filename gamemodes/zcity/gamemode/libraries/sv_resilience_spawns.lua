--- Project: Resilience: spreads players across the map, both on maps with only a handful of spawns and, in Homicide-like modes, on every map with a navmesh.
zb = zb or {}
zb.resilience = zb.resilience or {}

--- Maps with fewer player spawns than this get generated spawn points.
zb.resilience.MIN_MAP_SPAWNS = 12

--- How many spawn points to generate on such a map.
zb.resilience.GENERATED_SPAWNS = 24

--- Smallest navmesh area, in units along each side, that can hold a spawn.
zb.resilience.MIN_SPAWN_AREA_SIZE = 40

--- Height above the navmesh at which a generated spawn sits.
zb.resilience.SPAWN_HEIGHT = 8

--- How many spread-out positions Homicide-like modes pick player spawns from.
zb.resilience.SPREAD_SPAWNS = 48

--- Modes where every player spawns alone somewhere on the map rather than near the map's own spawns, keyed by mode name.
---@type table<string, boolean>
zb.resilience.spreadSpawnModes = {
    hmcd = true,
    fear = true,
    rogue = true,
}

--- Spread-out spawn positions for this map, built from its navmesh once it has loaded.
---@type Vector[]
zb.resilience.spreadSpawns = zb.resilience.spreadSpawns or {}

--- Seconds between checks for the navmesh after the map loads, since it finishes loading after the map's entities.
zb.resilience.NAVMESH_POLL_INTERVAL = 1

--- How many times to check for the navmesh before giving up on a map that has none.
zb.resilience.NAVMESH_POLL_ATTEMPTS = 30

--- Entity classes counted as the map's own player spawns.
---@type string[]
local mapSpawnClasses = {
    "info_player_start",
    "info_player_deathmatch",
    "info_player_combine",
    "info_player_rebel",
    "info_player_counterterrorist",
    "info_player_terrorist",
    "gmod_player_start",
    "info_player_teamspawn",
}

--- Returns how many player spawns the map itself places.
---@realm server
---@return number
function zb.resilience.CountMapSpawns()
    local count = 0

    for _, class in ipairs(mapSpawnClasses) do
        count = count + #ents.FindByClass(class)
    end

    return count
end

--- Returns the navmesh areas big enough to spawn a player on, leaving out water.
---@realm server
---@return table areas
function zb.resilience.GetSpawnableAreas()
    local minSize = zb.resilience.MIN_SPAWN_AREA_SIZE
    local areas = {}

    for _, area in ipairs(navmesh.GetAllNavAreas()) do
        if ( area:IsUnderwater() or area:GetSizeX() < minSize or area:GetSizeY() < minSize ) then continue end

        table.insert(areas, area)
    end

    return areas
end

--- Picks areas spread as far from each other as possible, starting from a random one.
---@realm server
---@param areas table
---@param count number
---@return table picked
function zb.resilience.PickSpreadAreas(areas, count)
    local picked = {}
    local nearest = {}
    local first = areas[math.random(#areas)]

    table.insert(picked, first)

    for i, area in ipairs(areas) do
        nearest[i] = area:GetCenter():DistToSqr(first:GetCenter())
    end

    while ( #picked < math.min(count, #areas) ) do
        local bestIndex, bestDist = nil, -1

        for i, dist in ipairs(nearest) do
            if ( dist > bestDist ) then
                bestIndex, bestDist = i, dist
            end
        end

        if ( !bestIndex or bestDist <= 0 ) then break end

        local chosen = areas[bestIndex]
        table.insert(picked, chosen)

        local chosenCenter = chosen:GetCenter()

        for i, area in ipairs(areas) do
            nearest[i] = math.min(nearest[i], area:GetCenter():DistToSqr(chosenCenter))
        end
    end

    return picked
end

--- Rebuilds Z-City's list of spawn positions from the map's saved spawn points.
---@realm server
function zb.resilience.ReloadSpawns()
    local hooks = hook.GetTable().InitPostEntity
    local reload = hooks and hooks.OwOmooooove

    if ( reload ) then
        reload()
    end
end

--- Generates and saves spread-out spawn points for this map when it has few spawns of its own, a navmesh and no saved spawn points yet.
---@realm server
---@return number generated How many spawn points were generated, 0 when the map did not need them
function zb.resilience.GenerateSpawnPoints()
    if ( #zb.GetMapPoints("Spawnpoint") > 0 ) then return 0 end
    if ( !navmesh.IsLoaded() ) then return 0 end
    if ( zb.resilience.CountMapSpawns() >= zb.resilience.MIN_MAP_SPAWNS ) then return 0 end

    local areas = zb.resilience.GetSpawnableAreas()

    if ( #areas == 0 ) then return 0 end

    local points = {}
    local lift = Vector(0, 0, zb.resilience.SPAWN_HEIGHT)

    for _, area in ipairs(zb.resilience.PickSpreadAreas(areas, zb.resilience.GENERATED_SPAWNS)) do
        table.insert(points, {
            pos = area:GetCenter() + lift,
            ang = Angle(0, math.random(0, 359), 0),
        })
    end

    zb.SaveMapPoints("Spawnpoint", points)
    zb.GetMapPoints("Spawnpoint", true)
    zb.resilience.ReloadSpawns()

    return #points
end

--- Builds the spread-out spawn positions Homicide-like modes use on this map, leaving the list empty when the map has no navmesh.
---@realm server
function zb.resilience.BuildSpreadSpawns()
    zb.resilience.spreadSpawns = {}

    if ( !navmesh.IsLoaded() ) then return end

    local areas = zb.resilience.GetSpawnableAreas()

    if ( #areas == 0 ) then return end

    local lift = Vector(0, 0, zb.resilience.SPAWN_HEIGHT)

    for _, area in ipairs(zb.resilience.PickSpreadAreas(areas, zb.resilience.SPREAD_SPAWNS)) do
        table.insert(zb.resilience.spreadSpawns, area:GetCenter() + lift)
    end
end

--- Returns whether the current round spawns every player alone somewhere on the map.
---@realm server
---@return boolean
function zb.resilience.UsesSpreadSpawns()
    local mode = CurrentRound and CurrentRound()

    return mode != nil and zb.resilience.spreadSpawnModes[mode.name] == true and #zb.resilience.spreadSpawns > 0
end

--- Makes Z-City's random spawn pick from the spread-out positions during Homicide-like rounds, still choosing the one furthest from everyone.
---@realm server
function zb.resilience.HookRandomSpawn()
    if ( !zb.GetRandomSpawn or zb.GetRandomSpawn == zb.resilience.randomSpawnWrapper ) then return end

    local baseGetRandomSpawn = zb.GetRandomSpawn

    zb.resilience.randomSpawnWrapper = function(self, target, spawns)
        if ( (!spawns or table.IsEmpty(spawns)) and zb.resilience.UsesSpreadSpawns() ) then
            return baseGetRandomSpawn(self, target, zb.resilience.spreadSpawns)
        end

        return baseGetRandomSpawn(self, target, spawns)
    end

    zb.GetRandomSpawn = zb.resilience.randomSpawnWrapper
end

--- Generates the spawn points and the spread-out spawns once the map's navmesh has finished loading, checking every second for a while.
---@realm server
function zb.resilience.PrepareSpawnsWhenNavmeshLoads()
    timer.Create("zb.resilience.PrepareSpawns", zb.resilience.NAVMESH_POLL_INTERVAL, zb.resilience.NAVMESH_POLL_ATTEMPTS, function()
        if ( !navmesh.IsLoaded() or #navmesh.GetAllNavAreas() == 0 ) then return end

        timer.Remove("zb.resilience.PrepareSpawns")
        zb.resilience.GenerateSpawnPoints()
        zb.resilience.BuildSpreadSpawns()
    end)
end

hook.Add("InitPostEntity", "zb.resilience.PrepareSpawns", function()
    zb.resilience.HookRandomSpawn()
    zb.resilience.PrepareSpawnsWhenNavmeshLoads()
end)

hook.Add("ZB_GamemodeLoaded", "zb.resilience.PrepareSpawns", function()
    zb.resilience.HookRandomSpawn()
end)
