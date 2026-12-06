--- Project: Resilience cinematic cues of the Half-Life 2 campaign: tells the squad when one of the campaign's big enemies first comes into view, so their screens can frame and name it.
zb = zb or {}
zb.coop = zb.coop or {}

util.AddNetworkString("zb.coop.arrival")

--- The campaign's big enemies by class, with the name their arrival shows.
---@type table<string, string>
zb.coop.ARRIVALS = {
    npc_combinegunship = "COMBINE GUNSHIP",
    npc_helicopter = "HUNTER-CHOPPER",
    npc_strider = "STRIDER",
    npc_antlionguard = "ANTLION GUARD",
    npc_combinedropship = "COMBINE DROPSHIP",
    prop_vehicle_apc = "COMBINE APC",
    npc_hunter = "HUNTER",
}

--- Seconds between two looks for big enemies coming into view.
zb.coop.ARRIVAL_INTERVAL = 0.5

--- Farthest a big enemy can be from a squad member and still count as arriving in view.
zb.coop.ARRIVAL_RANGE = 5000

--- Seconds into the round before arrivals are announced, so they never share the screen with the opening.
zb.coop.ARRIVAL_GRACE = 12

--- How far off a squad member's aim a big enemy can be and still count as seen, as the cosine of the angle.
zb.coop.ARRIVAL_CONE = 0.6

zb.coop.nextArrivalScan = zb.coop.nextArrivalScan or 0
zb.coop.announced = zb.coop.announced or {}

--- Forgets which big enemies have been announced, for a new map or a restart.
---@realm server
function zb.coop.ResetArrivals()
    zb.coop.announced = {}
end

--- Returns the first living squad member who can see an entity: in front of them, in range and with a clear line to its centre.
---@realm server
---@param ent Entity
---@return Player|nil
function zb.coop.FindWitness(ent)
    local target = ent:WorldSpaceCenter()

    for _, ply in player.Iterator() do
        if ( !zb.coop.IsSquadAlive(ply) ) then continue end

        local eye = ply:EyePos()
        local toTarget = target - eye

        if ( toTarget:LengthSqr() > zb.coop.ARRIVAL_RANGE * zb.coop.ARRIVAL_RANGE ) then continue end
        if ( ply:GetAimVector():Dot(toTarget:GetNormalized()) < zb.coop.ARRIVAL_CONE ) then continue end

        local tr = util.TraceLine({
            start = eye,
            endpos = target,
            mask = MASK_VISIBLE,
            filter = {ply, hg.GetCurrentCharacter(ply)},
        })

        if ( !tr.Hit or tr.Entity == ent ) then
            return ply
        end
    end
end

--- Looks for big enemies the squad sees for the first time and announces each kind once a map.
---@realm server
function zb.coop.ThinkArrivals()
    local now = CurTime()

    if ( now < zb.coop.nextArrivalScan or now < (zb.ROUND_START or 0) + zb.coop.ARRIVAL_GRACE ) then return end

    zb.coop.nextArrivalScan = now + zb.coop.ARRIVAL_INTERVAL

    for class, name in pairs(zb.coop.ARRIVALS) do
        if ( zb.coop.announced[class] ) then continue end

        for _, ent in ipairs(ents.FindByClass(class)) do
            if ( ent:IsNPC() and ent:Health() <= 0 ) then continue end
            if ( ent:GetNoDraw() or !zb.coop.FindWitness(ent) ) then continue end

            zb.coop.announced[class] = true

            net.Start("zb.coop.arrival")
            net.WriteString(name)
            net.Broadcast()

            break
        end
    end
end
