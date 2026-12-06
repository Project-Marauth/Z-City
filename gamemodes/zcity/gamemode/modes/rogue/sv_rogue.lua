--- Rogue Unit server logic: one squad member is secretly a rogue who wins by killing everyone else.
MODE.name = "rogue"
MODE.PrintName = "Rogue Unit"

MODE.OverideSpawnPos = true
MODE.randomSpawns = true
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.05
MODE.ROUND_TIME = 300

--- Fewest players that can start a round.
MODE.MIN_PLAYERS = 4

--- Squad setup per map: which player class the squad uses and what each side is called.
---@type table<string, table>
MODE.Squads = {
    combine = {
        class = "Combine",
        unitName = "Overwatch Soldier",
        squadName = "Overwatch",
    },
    metrocop = {
        class = "Metrocop",
        unitName = "Civil Protection",
        squadName = "Civil Protection",
    },
}

--- Which squad each supported map uses: Combine soldiers inside the Citadel and Combine facilities, Civil Protection on the streets.
---@type table<string, string>
MODE.MapSquads = {
    ttt_citadel = "combine",
    ttt_combinebasev1 = "combine",
    ttt_combine_prison = "combine",
    ttt_prospekt_fix1 = "combine",
    ttt_overwatch = "combine",
    ttt_city17 = "metrocop",
    ttt_city17_06b = "metrocop",
    ttt_combine_subway = "metrocop",
    ttt_trainstationcourtyard = "metrocop",
    ttt_hl2_office = "metrocop",
}

--- Kit every squad member carries, the rogue included, so nobody stands out.
---@type string[]
local squadKit = {
    "weapon_hg_stunstick",
    "weapon_walkie_talkie",
    "weapon_bandage_sh",
}

--- Extra kit only the rogue carries: Homicide's traitor tools, so one rogue can take on a whole squad.
---@type string[]
local rogueKit = {
    "weapon_sogknife",
    "weapon_hg_smokenade_tpik",
    "weapon_hg_type59_tpik",
    "weapon_traitor_ied",
    "weapon_traitor_poison2",
    "weapon_traitor_poison3",
    "weapon_traitor_poison_consumable",
    "weapon_adrenaline",
}

--- Stamina range the rogue gets, matching Homicide's traitor.
local ROGUE_STAMINA_RANGE = 220

local colorUnit = Color(70, 140, 220)
local colorRogue = Color(200, 30, 30)

util.AddNetworkString("rogue.start")
util.AddNetworkString("rogue.role")
util.AddNetworkString("rogue.roundend")

--- Squad used on maps that are not listed in the map table.
MODE.DEFAULT_SQUAD = "metrocop"

--- Returns the squad setup for the current map, using Civil Protection on maps that are not listed.
---@realm server
---@return table
function MODE:GetSquad()
    return self.Squads[self.MapSquads[game.GetMap()] or self.DEFAULT_SQUAD]
end

--- The rogue's kills and kills of the rogue carry no guilt; every other kill inside the squad does.
---@realm server
function MODE.GuiltCheck(attacker, victim, add, harm, amt)
    local mode = zb.modes.rogue

    if ( attacker == mode.rogue or victim == mode.rogue ) then
        return 0
    end

    return 1, true
end

--- Resets the map and the round state before the round.
---@realm server
function MODE:Intermission()
    game.CleanUpMap()

    self.rogue = nil

    for _, ply in player.Iterator() do
        if ( ply:Team() == TEAM_SPECTATOR ) then continue end

        ply:SetupTeam(0)
    end

    net.Start("rogue.start")
    net.Broadcast()
end

--- Returns the squad members still standing and whether the rogue is still in the fight.
---@realm server
---@return table units, boolean rogueAlive
function MODE:GetSurvivors()
    local units = {}
    local rogueAlive = false

    for _, ply in ipairs(team.GetPlayers(0)) do
        if ( !ply:Alive() or ply:GetNetVar("handcuffed", false) ) then continue end

        if ( ply == self.rogue ) then
            rogueAlive = true
        else
            table.insert(units, ply)
        end
    end

    return units, rogueAlive
end

--- Returns the winning side: 1 for the squad, 2 for the rogue, 3 when nobody is left.
---@realm server
---@return number
function MODE:GetWinner()
    local units, rogueAlive = self:GetSurvivors()

    if ( #units == 0 and !rogueAlive ) then return 3 end
    if ( #units == 0 ) then return 2 end

    return 1
end

--- Ends the round when the rogue is down or the rogue is the only one left; running out the clock is a squad win.
---@realm server
---@return boolean|nil
function MODE:ShouldRoundEnd()
    if ( !IsValid(self.rogue) ) then return true end

    local units, rogueAlive = self:GetSurvivors()

    if ( !rogueAlive or #units == 0 ) then return true end

    return nil
end

--- Tells every player who won and who the rogue was.
---@realm server
function MODE:EndRound()
    local winner = self:GetWinner()
    local rogueName = IsValid(self.rogue) and self.rogue:Nick() or ""

    timer.Simple(2, function()
        net.Start("rogue.roundend")
        net.WriteUInt(winner, 2)
        net.WriteString(rogueName)
        net.Broadcast()
    end)
end

function MODE:RoundStart()
end

function MODE:RoundThink()
end

--- Tells one player privately whether they are the rogue.
---@realm server
---@param ply Player
---@param bIsRogue boolean
function MODE:SendRole(ply, bIsRogue)
    net.Start("rogue.role")
    net.WriteBool(bIsRogue)
    net.Send(ply)
end

--- Equips one squad member, giving the rogue their hidden kit on top of the standard one.
---@realm server
---@param ply Player
---@param squad table
---@param bIsRogue boolean
---@param bIsLeader boolean Whether this member leads the squad and carries the squad's only pistol
function MODE:EquipMember(ply, squad, bIsRogue, bIsLeader)
    ply:SetupTeam(0)
    ply:SetPlayerClass(squad.class, {bNoEquipment = true})

    ply:Give("weapon_hands_sh")

    for _, weaponClass in ipairs(squadKit) do
        ply:Give(weaponClass)
    end

    if ( bIsLeader ) then
        ply:Give("weapon_hk_usp")
    end

    if ( bIsRogue ) then
        local pistol = ply:Give("weapon_p22")

        if ( IsValid(pistol) ) then
            hg.AddAttachmentForce(ply, pistol, "supressor4")
        end

        for _, weaponClass in ipairs(rogueKit) do
            ply:Give(weaponClass)
        end

        if ( ply.organism ) then
            ply.organism.recoilmul = 1
            ply.organism.stamina.range = ROGUE_STAMINA_RANGE
        end

        zb.GiveRole(ply, "Rogue Unit", colorRogue)
    else
        zb.GiveRole(ply, squad.unitName, colorUnit)
    end

    ply:SelectWeapon("weapon_hg_stunstick")
    self:SendRole(ply, bIsRogue)
end

--- Picks the rogue and the squad leader at random and equips everyone.
---@realm server
function MODE:GiveEquipment()
    local squad = self:GetSquad()
    local players = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR ) then
            table.insert(players, ply)
        end
    end

    table.Shuffle(players)

    self.rogue = players[1]

    for index, ply in ipairs(players) do
        self:EquipMember(ply, squad, index == 1, index == 2)
    end
end

--- Unused while every squad member spawns alone at a random spot; kept for the round system, which calls it.
---@realm server
---@return table, table
function MODE:GetTeamSpawn()
    return {}, {}
end

--- Starts on any map once there are enough players.
---@realm server
---@return boolean
function MODE:CanLaunch()
    local playing = 0

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR ) then
            playing = playing + 1
        end
    end

    return playing >= self.MIN_PLAYERS
end

return MODE
