--- Project: Resilience NPC relationships: every NPC treats each player by the Source engine class that player's role belongs to, so Combine NPCs leave Combine players alone, rebels side with rebel players, and zombies go for everyone living.
---@class zb.relations
zb = zb or {}
zb.relations = zb.relations or {}

--- Seconds between checks for players whose role, and so faction, has changed.
zb.relations.SWEEP_INTERVAL = 1

--- Priority given to every relationship this system sets, high enough to win over the NPC's defaults.
zb.relations.PRIORITY = 99

--- Source engine class (the CLASS enum NPC:Classify returns) a player counts as, keyed by Z-City player class name; players without a listed class count as CLASS_PLAYER.
---@type table<string, number>
zb.relations.playerClasses = {
    Combine = CLASS_COMBINE,
    Metrocop = CLASS_METROPOLICE,
    Rebel = CLASS_PLAYER_ALLY,
    Refugee = CLASS_PLAYER_ALLY,
    Gordon = CLASS_PLAYER,
    headcrabzombie = CLASS_ZOMBIE,
}

--- Faction each Source engine class belongs to, following Half-Life 2's own relationship table; classes not listed are left to the engine.
---@type table<number, string>
zb.relations.classFactions = {
    [CLASS_PLAYER] = "resistance",
    [CLASS_PLAYER_ALLY] = "resistance",
    [CLASS_PLAYER_ALLY_VITAL] = "resistance",
    [CLASS_CITIZEN_REBEL] = "resistance",
    [CLASS_VORTIGAUNT] = "resistance",
    [CLASS_HACKED_ROLLERMINE] = "resistance",
    [CLASS_CITIZEN_PASSIVE] = "passive",
    [CLASS_COMBINE] = "combine",
    [CLASS_COMBINE_GUNSHIP] = "combine",
    [CLASS_COMBINE_HUNTER] = "combine",
    [CLASS_METROPOLICE] = "combine",
    [CLASS_MANHACK] = "combine",
    [CLASS_SCANNER] = "combine",
    [CLASS_STALKER] = "combine",
    [CLASS_PROTOSNIPER] = "combine",
    [CLASS_MILITARY] = "combine",
    [CLASS_ZOMBIE] = "zombie",
    [CLASS_HEADCRAB] = "zombie",
    [CLASS_ANTLION] = "antlion",
}

--- How an NPC of one faction feels about a player of another, as dispositions keyed by NPC faction then player faction.
---@type table<string, table<string, number>>
zb.relations.dispositions = {
    combine = {
        combine = D_LI,
        resistance = D_HT,
        passive = D_NU,
        zombie = D_HT,
        antlion = D_HT,
    },
    resistance = {
        combine = D_HT,
        resistance = D_LI,
        passive = D_LI,
        zombie = D_HT,
        antlion = D_HT,
    },
    passive = {
        combine = D_NU,
        resistance = D_LI,
        passive = D_LI,
        zombie = D_FR,
        antlion = D_FR,
    },
    zombie = {
        combine = D_HT,
        resistance = D_HT,
        passive = D_HT,
        zombie = D_LI,
        antlion = D_HT,
    },
    antlion = {
        combine = D_HT,
        resistance = D_HT,
        passive = D_HT,
        zombie = D_HT,
        antlion = D_LI,
    },
}

--- Faction each player was last given, so relationships are only rebuilt when it changes.
---@type table<Player, string>
zb.relations.playerFactions = zb.relations.playerFactions or {}

--- Returns whether a player is in play: alive, not on the spectator team and not in an observer mode; everyone else is invisible to NPCs.
---@realm server
---@param ply Player
---@return boolean
function zb.relations.IsInPlay(ply)
    return ply:Alive() and ply:Team() != TEAM_SPECTATOR and ply:GetObserverMode() == OBS_MODE_NONE
end

--- Hides a player who is out of play from every NPC, and shows them again once they are back in play, only undoing what this system did.
---@realm server
---@param ply Player
function zb.relations.UpdateTargetability(ply)
    local bInPlay = zb.relations.IsInPlay(ply)

    if ( !bInPlay and !ply.zbRelationsHidden ) then
        ply.zbRelationsHidden = true
        ply:SetNoTarget(true)
    elseif ( bInPlay and ply.zbRelationsHidden ) then
        ply.zbRelationsHidden = nil
        ply:SetNoTarget(false)
    end
end

--- Returns the faction a player currently belongs to.
---@realm server
---@param ply Player
---@return string
function zb.relations.GetPlayerFaction(ply)
    local class = zb.relations.playerClasses[ply.PlayerClassName or ""] or CLASS_PLAYER

    return zb.relations.classFactions[class] or "resistance"
end

--- Returns the faction an NPC belongs to, or nil when its class is left to the engine.
---@realm server
---@param npc NPC
---@return string|nil
function zb.relations.GetNPCFaction(npc)
    return zb.relations.classFactions[npc:Classify()]
end

--- Sets how one NPC feels about one player from their factions.
---@realm server
---@param npc NPC
---@param ply Player
---@param npcFaction string|nil Faction of the NPC, looked up when omitted
---@param playerFaction string|nil Faction of the player, looked up when omitted
function zb.relations.Apply(npc, ply, npcFaction, playerFaction)
    npcFaction = npcFaction or zb.relations.GetNPCFaction(npc)

    if ( !npcFaction ) then return end

    local disposition = zb.relations.dispositions[npcFaction][playerFaction or zb.relations.GetPlayerFaction(ply)]

    if ( disposition ) then
        npc:AddEntityRelationship(ply, disposition, zb.relations.PRIORITY)
    end
end

--- Sets how one NPC feels about every living player.
---@realm server
---@param npc NPC
function zb.relations.ApplyNPC(npc)
    if ( !IsValid(npc) or !npc:IsNPC() ) then return end

    local npcFaction = zb.relations.GetNPCFaction(npc)

    if ( !npcFaction ) then return end

    for _, ply in player.Iterator() do
        if ( zb.relations.IsInPlay(ply) ) then
            zb.relations.Apply(npc, ply, npcFaction)
        end
    end
end

--- Sets how every NPC feels about one player.
---@realm server
---@param ply Player
function zb.relations.ApplyPlayer(ply)
    local playerFaction = zb.relations.GetPlayerFaction(ply)

    zb.relations.playerFactions[ply] = playerFaction

    for _, npc in ipairs(ents.GetAll()) do
        if ( npc:IsNPC() ) then
            zb.relations.Apply(npc, ply, nil, playerFaction)
        end
    end
end

--- Hides players who are out of play from NPCs and rebuilds relationships for every player in play whose faction changed, for example after a role or class change.
---@realm server
function zb.relations.Sweep()
    for _, ply in player.Iterator() do
        zb.relations.UpdateTargetability(ply)

        if ( !zb.relations.IsInPlay(ply) ) then continue end

        if ( zb.relations.playerFactions[ply] != zb.relations.GetPlayerFaction(ply) ) then
            zb.relations.ApplyPlayer(ply)
        end
    end
end

--- Forgets a player's faction when they die and hides them from NPCs straight away, so they are set up afresh when they come back.
---@realm server
---@param ply Player
function zb.relations.Forget(ply)
    zb.relations.playerFactions[ply] = nil

    if ( IsValid(ply) and !ply.zbRelationsHidden ) then
        ply.zbRelationsHidden = true
        ply:SetNoTarget(true)
    end
end

hook.Add("OnEntityCreated", "zb.relations.NewNPC", function(ent)
    timer.Simple(0, function()
        if ( IsValid(ent) and ent:IsNPC() ) then
            zb.relations.ApplyNPC(ent)
        end
    end)
end)

hook.Add("PlayerDeath", "zb.relations.Forget", zb.relations.Forget)

hook.Add("PlayerDisconnected", "zb.relations.Forget", function(ply)
    zb.relations.playerFactions[ply] = nil
end)

hook.Add("PlayerSpawn", "zb.relations.Spawn", function(ply)
    timer.Simple(0, function()
        if ( IsValid(ply) ) then
            zb.relations.UpdateTargetability(ply)
        end
    end)
end)

timer.Create("zb.relations.Sweep", zb.relations.SWEEP_INTERVAL, 0, zb.relations.Sweep)
