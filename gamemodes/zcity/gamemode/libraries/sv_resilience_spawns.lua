--- Project: Resilience: gives maps with only a handful of player spawns a spread of spawn points generated from their navmesh, so rounds do not start with everyone in one room.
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

hook.Add("InitPostEntity", "zb.resilience.GenerateSpawnPoints", function()
    zb.resilience.GenerateSpawnPoints()
end)
