--- Project: Resilience squad rules for the Half-Life 2 campaign: dead players rejoin near the squad, the exit starts a countdown that brings everyone along, and each map ends on a results screen.
zb = zb or {}
zb.coop = zb.coop or {}

util.AddNetworkString("zb.coop.result")

local respawnTime = CreateConVar("zb_coop_respawn_time", "120", FCVAR_PROTECTED, "Seconds a dead player waits before rejoining the squad in Half-Life 2 CO-OP; 0 turns respawning off", 0, 600)
local exitTime = CreateConVar("zb_coop_exit_time", "90", FCVAR_PROTECTED, "Seconds the rest of the squad has to reach the exit once the first player gets there in Half-Life 2 CO-OP", 10, 900)

--- Hull of a standing player, used to check that a respawn spot is free.
zb.coop.HULL_MINS = Vector(-16, -16, 0)
zb.coop.HULL_MAXS = Vector(16, 16, 72)

--- Distances from the squad member a respawn tries, nearest first.
zb.coop.RESPAWN_DISTANCES = {80, 140, 200}

--- Nearest and farthest a respawn looks for a hiding spot on the navigation mesh, measured from the squad member it joins.
zb.coop.HIDDEN_MIN = 160
zb.coop.HIDDEN_MAX = 900

--- Most hiding spots a respawn checks against the squad's sight before giving up on them.
zb.coop.HIDDEN_TRIES = 40

--- Farthest a hiding spot can be from where the squad has been, so a respawn never lands past a door or gate the squad has not opened yet.
zb.coop.TRAIL_REACH = 350

--- Spots further from a squad member than this never count as seen by them.
zb.coop.SIGHT_RANGE = 3000

--- How far off a squad member's aim a spot can be and still count as in front of them, as the cosine of the angle.
zb.coop.SIGHT_CONE = 0.35

--- Most positions kept in the squad's trail, which respawns fall back on when nothing near a squad member is free.
zb.coop.TRAIL_LENGTH = 60

--- Seconds between two positions recorded in the trail.
zb.coop.TRAIL_INTERVAL = 1

zb.coop.trail = zb.coop.trail or {}
zb.coop.nextTrail = zb.coop.nextTrail or 0
zb.coop.nextExitScan = zb.coop.nextExitScan or 0
zb.coop.nextFreeman = zb.coop.nextFreeman or 0

--- Seconds between two updates of Freeman's position for players who are too far away to see him.
zb.coop.FREEMAN_INTERVAL = 0.5

--- Clears the squad state for a new map or a restart: counters, the exit countdown, the trail and every player's respawn timer.
---@realm server
function zb.coop.Reset()
    hg.MapCompleted = false
    zb.coop.trail = {}

    SetGlobalFloat("zb.coop.exitDeadline", 0)
    SetGlobalInt("zb.coop.exitCount", 0)
    SetGlobalVector("zb.coop.exitPos", vector_origin)
    zb.coop.SetFreemanVehicle(nil)

    for _, ply in player.Iterator() do
        ply.zbCoopKills = 0
        ply.zbCoopDeaths = 0
        ply:SetNW2Bool("zb.coop.reached", false)
        ply:SetNW2Float("zb.coop.respawnAt", 0)
    end
end

--- Returns whether a player-sized hull fits at a position without touching the world or anyone.
---@realm server
---@param pos Vector
---@return boolean
function zb.coop.IsClear(pos)
    local start = pos + Vector(0, 0, 4)
    local tr = util.TraceHull({
        start = start,
        endpos = start,
        mins = zb.coop.HULL_MINS,
        maxs = zb.coop.HULL_MAXS,
        mask = MASK_PLAYERSOLID,
    })

    return !tr.Hit
end

--- Returns the living squad member a respawn should join: Freeman when he is alive, otherwise anyone on the squad.
---@realm server
---@return Player|nil
function zb.coop.FindAnchor()
    local fallback

    for _, ply in RandomPairs(player.GetAll()) do
        if ( !zb.coop.IsSquadAlive(ply) ) then continue end

        if ( ply.PlayerClassName == "Gordon" ) then
            return ply
        end

        fallback = fallback or ply
    end

    return fallback
end

--- Returns whether any living squad member could see a standing player at a position: it lies in front of them, within sight range and with nothing between their eyes and its body or head.
---@realm server
---@param pos Vector
---@return boolean
function zb.coop.IsSeenBySquad(pos)
    local body = pos + Vector(0, 0, 36)
    local head = pos + Vector(0, 0, 64)

    for _, ply in player.Iterator() do
        if ( !zb.coop.IsSquadAlive(ply) ) then continue end

        local eye = ply:EyePos()
        local toBody = body - eye

        if ( toBody:LengthSqr() > zb.coop.SIGHT_RANGE * zb.coop.SIGHT_RANGE ) then continue end
        if ( ply:GetAimVector():Dot(toBody:GetNormalized()) < zb.coop.SIGHT_CONE ) then continue end

        local character = hg.GetCurrentCharacter(ply)
        local filter = {ply, character}

        for _, target in ipairs({body, head}) do
            local tr = util.TraceLine({
                start = eye,
                endpos = target,
                mask = MASK_VISIBLE,
                filter = filter,
            })

            if ( !tr.Hit ) then
                return true
            end
        end
    end

    return false
end

--- Returns whether a position lies close to where the squad stands or has recently been.
---@realm server
---@param pos Vector
---@param origin Vector Where the squad member the respawn joins stands.
---@return boolean
function zb.coop.IsNearTrail(pos, origin)
    local reachSqr = zb.coop.TRAIL_REACH * zb.coop.TRAIL_REACH

    if ( pos:DistToSqr(origin) <= reachSqr ) then
        return true
    end

    for _, point in ipairs(zb.coop.trail) do
        if ( pos:DistToSqr(point) <= reachSqr ) then
            return true
        end
    end

    return false
end

--- Returns a free hiding spot on the navigation mesh near where the squad has been that no squad member can see, nearest first; nothing when the map has no navigation mesh.
---@realm server
---@param origin Vector
---@return Vector|nil
function zb.coop.FindHiddenNavSpot(origin)
    if ( !navmesh.IsLoaded() ) then return end

    local candidates = {}

    for _, area in ipairs(navmesh.Find(origin, zb.coop.HIDDEN_MAX, 72, 72)) do
        for _, spot in ipairs(area:GetHidingSpots()) do
            table.insert(candidates, spot)
        end

        if ( area:GetSizeX() >= 48 and area:GetSizeY() >= 48 ) then
            table.insert(candidates, area:GetCenter())
        end
    end

    local minSqr = zb.coop.HIDDEN_MIN * zb.coop.HIDDEN_MIN
    local maxSqr = zb.coop.HIDDEN_MAX * zb.coop.HIDDEN_MAX
    local usable = {}

    for _, spot in ipairs(candidates) do
        local distSqr = spot:DistToSqr(origin)

        if ( distSqr >= minSqr and distSqr <= maxSqr and math.abs(spot.z - origin.z) < 160 and zb.coop.IsNearTrail(spot, origin) ) then
            table.insert(usable, {pos = spot, distSqr = distSqr})
        end
    end

    table.SortByMember(usable, "distSqr", true)

    for i = 1, math.min(#usable, zb.coop.HIDDEN_TRIES) do
        local pos = usable[i].pos

        if ( zb.coop.IsClear(pos) and !zb.coop.IsSeenBySquad(pos) ) then
            return pos
        end
    end
end

--- Returns a free spot near a squad member to bring a player back at, out of the squad's sight where it can: a hiding spot on the navigation mesh, then a spot around them that can be walked to, then the squad's recent trail, and only then a spot someone can see.
---@realm server
---@param anchor Player
---@return Vector|nil
function zb.coop.FindSpawnNear(anchor)
    local character = hg.GetCurrentCharacter(anchor)
    local origin = IsValid(character) and character:GetPos() or anchor:GetPos()
    local hidden = zb.coop.FindHiddenNavSpot(origin)

    if ( hidden ) then
        return hidden
    end

    local yaw = anchor:EyeAngles().y + 180
    local lift = Vector(0, 0, 16)
    local players = player.GetAll()
    local fallback

    for _, distance in ipairs(zb.coop.RESPAWN_DISTANCES) do
        for step = 0, 7 do
            local direction = Angle(0, yaw + step * 45, 0):Forward()
            local target = origin + direction * distance
            local path = util.TraceHull({
                start = origin + lift,
                endpos = target + lift,
                mins = zb.coop.HULL_MINS,
                maxs = zb.coop.HULL_MAXS,
                mask = MASK_PLAYERSOLID,
                filter = players,
            })

            if ( path.Fraction < 1 ) then continue end

            local ground = util.TraceLine({
                start = target + lift,
                endpos = target - Vector(0, 0, 96),
                mask = MASK_PLAYERSOLID,
                filter = players,
            })

            if ( !ground.Hit or ground.StartSolid or !zb.coop.IsClear(ground.HitPos) ) then continue end

            if ( !zb.coop.IsSeenBySquad(ground.HitPos) ) then
                return ground.HitPos
            end

            fallback = fallback or ground.HitPos
        end
    end

    for i = #zb.coop.trail, 1, -1 do
        local pos = zb.coop.trail[i]

        if ( !zb.coop.IsClear(pos) ) then continue end

        if ( !zb.coop.IsSeenBySquad(pos) ) then
            return pos
        end

        fallback = fallback or pos
    end

    return fallback
end

--- Returns the class, role name and role colour a player comes back as: Freeman stays Freeman, medics and grenadiers keep their kit, everyone else returns as this map's rebel or refugee.
---@realm server
---@param ply Player
---@return string class
---@return table options SetPlayerClass options.
---@return string role
---@return Color color
function zb.coop.GetRespawnClass(ply)
    local mode = zb.modes and zb.modes.coop
    local mapData = mode and mode.Maps and mode.Maps[game.GetMap()] or {PlayerEqipment = "rebel"}
    local equipment = mapData.PlayerEqipment
    local bRefugee = equipment == "refugee" or equipment == "citizen"
    local class = bRefugee and "Refugee" or "Rebel"
    local options = bRefugee and {bNoEquipment = equipment == "citizen"} or {}

    if ( ply.zbCoopLastClass == "Gordon" ) then
        return "Gordon", {equipment = equipment}, "Freeman", Color(255, 155, 0)
    end

    if ( ply.subClass == "medic" ) then
        return class, options, "Medic", Color(190, 0, 0)
    end

    if ( ply.subClass == "grenadier" ) then
        return class, options, "Grenadier", Color(190, 90, 0)
    end

    return class, options, class, Color(255, 155, 0)
end

--- Names of the campaign's vehicles by model, as Freeman's marker shows them.
---@type table<string, string>
zb.coop.VEHICLE_NAMES = {
    ["models/buggy.mdl"] = "JEEP",
    ["models/airboat.mdl"] = "AIRBOAT",
    ["models/vehicle.mdl"] = "JALOPY",
}

--- Remembers the vehicle Freeman last drove, so he gets a marker back to it once he leaves it behind; nil forgets it.
---@realm server
---@param vehicle Entity|nil
function zb.coop.SetFreemanVehicle(vehicle)
    zb.coop.freemanVehicle = vehicle

    SetGlobalEntity("zb.coop.vehicle", IsValid(vehicle) and vehicle or NULL)
    SetGlobalString("zb.coop.vehicleName", IsValid(vehicle) and (zb.coop.VEHICLE_NAMES[string.lower(vehicle:GetModel() or "")] or "VEHICLE") or "")

    if ( IsValid(vehicle) ) then
        SetGlobalVector("zb.coop.vehiclePos", vehicle:GetPos() + Vector(0, 0, 60))
    else
        SetGlobalVector("zb.coop.vehiclePos", vector_origin)
    end
end

--- Returns how well a player is doing from 0 (about to go down) to 1 (unhurt), taking the worst of their health, blood and consciousness, so Freeman can see who needs help.
---@realm server
---@param ply Player
---@return number
function zb.coop.GetCondition(ply)
    local condition = math.Clamp(ply:Health() / math.max(ply:GetMaxHealth(), 1), 0, 1)
    local organism = ply.organism

    if ( istable(organism) ) then
        if ( organism.blood ) then
            condition = math.min(condition, math.Clamp((organism.blood - 2500) / 2500, 0, 1))
        end

        if ( organism.consciousness ) then
            condition = math.min(condition, math.Clamp(organism.consciousness, 0, 1))
        end

        if ( organism.otrub ) then
            condition = math.min(condition, 0.1)
        end
    end

    return condition
end

--- Returns whether any person, not a bot, is still alive on the squad's side, so bots alone never hold up the exit countdown.
---@realm server
---@return boolean
function zb.coop.HasHumanSquad()
    for _, ply in player.Iterator() do
        if ( !ply:IsBot() and zb.coop.IsSquadAlive(ply) ) then
            return true
        end
    end

    return false
end

--- Brings a dead player back next to the squad with a fresh kit; returns whether it found a squad member and a free spot.
---@realm server
---@param ply Player
---@return boolean bRespawned
function zb.coop.Respawn(ply)
    local anchor = zb.coop.FindAnchor()

    if ( !anchor ) then return false end

    local pos = zb.coop.FindSpawnNear(anchor)

    if ( !pos ) then return false end

    local class, options, role, color = zb.coop.GetRespawnClass(ply)

    ply:SetNW2Float("zb.coop.respawnAt", 0)
    ply:Spawn()
    ply:SetPos(pos)
    ply:SetEyeAngles(Angle(0, (anchor:GetPos() - pos):Angle().y, 0))

    timer.Simple(0, function()
        if ( !IsValid(ply) or !ply:Alive() ) then return end

        ply:SetSuppressPickupNotices(true)
        ply.noSound = true

        local inventory = ply:GetNetVar("Inventory")

        if ( istable(inventory) ) then
            inventory["Weapons"] = inventory["Weapons"] or {}
            inventory["Weapons"]["hg_sling"] = true
            inventory["Weapons"]["hg_flashlight"] = true
            ply:SetNetVar("Inventory", inventory)
        end

        ply:SetPlayerClass(class, options)
        zb.GiveRole(ply, role, color)
        ply:Give("weapon_hands_sh")
        ply:SelectWeapon("weapon_hands_sh")

        timer.Simple(0.1, function()
            if ( !IsValid(ply) ) then return end

            ply.noSound = false
            ply:SetSuppressPickupNotices(false)
        end)
    end)

    return true
end

--- Takes a player through the exit: saves what they carry for the next map, takes them out of play and starts the countdown for everyone else if they are the first.
---@realm server
---@param ply Player
---@param map string|nil The map the exit leads to.
---@param bQuiet boolean|nil Leave out the chat notice, for players brought along when the countdown ends.
function zb.coop.ReachExit(ply, map, bQuiet)
    if ( !zb.coop.IsSquadAlive(ply) ) then return end

    if ( IsValid(ply:GetVehicle()) ) then
        ply:ExitVehicle()
    end

    if ( hg.CoopPersistence and hg.CoopPersistence.SavePlayerData ) then
        hg.CoopPersistence.SavePlayerData(ply)
    end

    print(string.format("[Resilience] %s reached the exit to %s at %s, %d seconds into the round%s.", ply:Name(), tostring(map), tostring(ply:GetPos()), math.floor(CurTime() - (zb.ROUND_START or CurTime())), bQuiet and " (countdown ended)" or ""))

    ply:SetNW2Bool("zb.coop.reached", true)
    ply:SetNW2Float("zb.coop.respawnAt", 0)
    ply:KillSilent()

    hg.MapCompleted = true

    if ( map and map != "" ) then
        hg.NextMap = map
    end

    SetGlobalInt("zb.coop.exitCount", GetGlobalInt("zb.coop.exitCount", 0) + 1)

    if ( GetGlobalFloat("zb.coop.exitDeadline", 0) == 0 ) then
        SetGlobalFloat("zb.coop.exitDeadline", CurTime() + exitTime:GetFloat())

        for _, other in player.Iterator() do
            other:SetNW2Float("zb.coop.respawnAt", 0)
        end

        PrintMessage(HUD_PRINTTALK, ply:Name() .. " reached the exit. Everyone else has " .. exitTime:GetInt() .. " seconds to follow.")
    elseif ( !bQuiet ) then
        PrintMessage(HUD_PRINTTALK, ply:Name() .. " reached the exit.")
    end
end

--- Runs every round tick: keeps the exit's position published, records the squad's trail, brings dead players back and closes the exit countdown.
---@realm server
function zb.coop.Think()
    local now = CurTime()

    if ( now >= zb.coop.nextExitScan ) then
        zb.coop.nextExitScan = now + 1

        local exit = ents.FindByClass("coop_mapend")[1]
        local exitPos = IsValid(exit) and exit:GetPos() or vector_origin

        if ( GetGlobalVector("zb.coop.exitPos", vector_origin) != exitPos ) then
            SetGlobalVector("zb.coop.exitPos", exitPos)
        end
    end

    if ( now >= zb.coop.nextFreeman ) then
        zb.coop.nextFreeman = now + zb.coop.FREEMAN_INTERVAL

        local freeman

        for _, ply in player.Iterator() do
            if ( ply.PlayerClassName == "Gordon" and zb.coop.IsSquadAlive(ply) ) then
                freeman = ply

                break
            end
        end

        SetGlobalEntity("zb.coop.freeman", freeman or NULL)

        local vehicle = zb.coop.freemanVehicle

        if ( IsValid(vehicle) ) then
            SetGlobalVector("zb.coop.vehiclePos", vehicle:GetPos() + Vector(0, 0, 60))
        elseif ( vehicle != nil ) then
            zb.coop.SetFreemanVehicle(nil)
        end

        for _, ply in player.Iterator() do
            if ( !zb.coop.IsSquadAlive(ply) ) then continue end

            local condition = math.Round(zb.coop.GetCondition(ply) * 20) / 20

            if ( ply:GetNW2Float("zb.coop.condition", 1) != condition ) then
                ply:SetNW2Float("zb.coop.condition", condition)
            end
        end

        if ( IsValid(freeman) ) then
            local character = hg.GetCurrentCharacter(freeman)

            SetGlobalVector("zb.coop.freemanPos", (IsValid(character) and character:GetPos() or freeman:GetPos()) + Vector(0, 0, 80))
        end
    end

    if ( now >= zb.coop.nextTrail ) then
        zb.coop.nextTrail = now + zb.coop.TRAIL_INTERVAL

        for _, ply in player.Iterator() do
            if ( !zb.coop.IsSquadAlive(ply) or !ply:IsOnGround() or IsValid(ply:GetVehicle()) or IsValid(ply.FakeRagdoll) ) then continue end

            table.insert(zb.coop.trail, ply:GetPos())

            if ( #zb.coop.trail > zb.coop.TRAIL_LENGTH ) then
                table.remove(zb.coop.trail, 1)
            end
        end
    end

    local deadline = GetGlobalFloat("zb.coop.exitDeadline", 0)

    if ( deadline > 0 and (now >= deadline or !zb.coop.HasHumanSquad()) ) then
        for _, ply in player.Iterator() do
            if ( zb.coop.IsSquadAlive(ply) ) then
                zb.coop.ReachExit(ply, hg.NextMap, true)
            end
        end

        return
    end

    local delay = respawnTime:GetFloat()

    if ( delay <= 0 or zb.ROUND_STATE != 1 or hg.MapCompleted ) then return end

    for _, ply in player.Iterator() do
        if ( ply:Alive() ) then
            if ( ply:GetNW2Float("zb.coop.respawnAt", 0) != 0 ) then
                ply:SetNW2Float("zb.coop.respawnAt", 0)
            end

            continue
        end

        if ( ply:Team() == TEAM_SPECTATOR or ply:GetNW2Bool("zb.coop.reached", false) ) then continue end

        local respawnAt = ply:GetNW2Float("zb.coop.respawnAt", 0)

        if ( respawnAt == 0 ) then
            ply:SetNW2Float("zb.coop.respawnAt", now + delay)
        elseif ( now >= respawnAt ) then
            zb.coop.Respawn(ply)
        end
    end
end

--- Sends everyone the results of the map that just ended: whether the squad got through, how long it took and each player's kills and deaths.
---@realm server
---@param bCompleted boolean
---@param nextMap string
---@param duration number Seconds the map took.
function zb.coop.SendResult(bCompleted, nextMap, duration)
    local players = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR ) then
            table.insert(players, ply)
        end
    end

    table.sort(players, function(a, b)
        return (a.zbCoopKills or 0) > (b.zbCoopKills or 0)
    end)

    net.Start("zb.coop.result")
    net.WriteBool(bCompleted)
    net.WriteString(game.GetMap())
    net.WriteString(nextMap or "")
    net.WriteUInt(math.max(0, math.floor(duration)), 20)
    net.WriteUInt(math.min(#players, 32), 6)

    for i = 1, math.min(#players, 32) do
        local ply = players[i]

        net.WriteString(ply:Name())
        net.WriteUInt(math.Clamp(ply.zbCoopKills or 0, 0, 65535), 16)
        net.WriteUInt(math.Clamp(ply.zbCoopDeaths or 0, 0, 65535), 16)
        net.WriteBool(ply:GetNW2Bool("zb.coop.reached", false))
    end

    net.Broadcast()
end

hook.Add("PlayerDeath", "zb.coop.Stats", function(victim)
    if ( CurrentRound().name != "coop" or !IsValid(victim) ) then return end

    victim.zbCoopDeaths = (victim.zbCoopDeaths or 0) + 1
    victim.zbCoopLastClass = victim.PlayerClassName
end)

hook.Add("OnNPCKilled", "zb.coop.Stats", function(_, attacker)
    if ( CurrentRound().name != "coop" or !IsValid(attacker) or !attacker:IsPlayer() ) then return end

    attacker.zbCoopKills = (attacker.zbCoopKills or 0) + 1
end)

hook.Add("PlayerEnteredVehicle", "zb.coop.FreemanVehicle", function(ply, vehicle)
    if ( CurrentRound().name != "coop" or ply.PlayerClassName != "Gordon" or !IsValid(vehicle) ) then return end

    if ( zb.coop.VEHICLE_NAMES[string.lower(vehicle:GetModel() or "")] ) then
        zb.coop.SetFreemanVehicle(vehicle)
    end
end)
