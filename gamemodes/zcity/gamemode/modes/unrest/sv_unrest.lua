--- Civil Unrest server logic: citizens with improvised weapons against an outnumbered Civil Protection squad.
MODE.name = "unrest"
MODE.PrintName = "Civil Unrest"

MODE.OverideSpawnPos = true
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.03

--- Team index of the citizens.
MODE.TEAM_CITIZENS = 0

--- Team index of Civil Protection.
MODE.TEAM_CIVIL_PROTECTION = 1

--- Fewest players that can start a round.
MODE.MIN_PLAYERS = 5

--- Improvised melee weapons a citizen can start with.
---@type string[]
local citizenMelee = {
    "weapon_hg_crowbar",
    "weapon_leadpipe",
    "weapon_brick",
    "weapon_hammer",
    "weapon_pan",
    "weapon_bat",
}

--- Supplies a citizen can start with.
---@type string[]
local citizenSupplies = {
    "weapon_bandage_sh",
    "weapon_bigconsumable",
    "weapon_hg_smokenade_tpik",
}

--- Crowd-control kit every Civil Protection officer carries.
---@type string[]
local civilProtectionKit = {
    "weapon_hg_stunstick",
    "weapon_handcuffs",
    "weapon_handcuffs_key",
    "weapon_walkie_talkie",
    "weapon_bandage_sh",
}

local colorCitizen = Color(200, 120, 40)
local colorCivilProtection = Color(40, 110, 200)

util.AddNetworkString("unrest.start")
util.AddNetworkString("unrest.roundend")

--- Every kill counts towards guilt, so teamkilling is punished as usual.
---@realm server
function MODE.GuiltCheck(attacker, victim, add, harm, amt)
    return 1, true
end

--- Resets the map and puts every playing player back on their team before the round.
---@realm server
function MODE:Intermission()
    game.CleanUpMap()

    for _, ply in player.Iterator() do
        if ( ply:Team() == TEAM_SPECTATOR ) then continue end

        ply:SetupTeam(ply:Team())
    end

    net.Start("unrest.start")
    net.Broadcast()
end

--- Returns the living players of each side who are still in the fight, leaving out handcuffed players.
---@realm server
---@return table sides Citizens first, then Civil Protection
function MODE:CheckAlivePlayers()
    local sides = {{}, {}}

    for index, teamIndex in ipairs({self.TEAM_CITIZENS, self.TEAM_CIVIL_PROTECTION}) do
        for _, ply in ipairs(team.GetPlayers(teamIndex)) do
            if ( ply:Alive() and !ply:GetNetVar("handcuffed", false) ) then
                table.insert(sides[index], ply)
            end
        end
    end

    return sides
end

--- Returns the winning side: 1 for the citizens, 2 for Civil Protection, 3 when nobody is left, or 0 for a draw.
---@realm server
---@return number
function MODE:GetWinner()
    local sides = self:CheckAlivePlayers()
    local citizens, civilProtection = #sides[1], #sides[2]

    if ( citizens == 0 and civilProtection == 0 ) then return 3 end
    if ( civilProtection == 0 ) then return 1 end
    if ( citizens == 0 ) then return 2 end

    return 0
end

--- Ends the round once one side has nobody left standing.
---@realm server
---@return boolean|nil
function MODE:ShouldRoundEnd()
    local shouldEnd = zb:CheckWinner(self:CheckAlivePlayers())

    return shouldEnd
end

--- Tells every player who won.
---@realm server
function MODE:EndRound()
    local winner = self:GetWinner()

    timer.Simple(2, function()
        net.Start("unrest.roundend")
        net.WriteUInt(winner, 2)
        net.Broadcast()
    end)
end

function MODE:RoundStart()
end

function MODE:RoundThink()
end

--- Equips a citizen with an improvised weapon and a few supplies.
---@realm server
---@param ply Player
---@param index number Position of the citizen in the shuffled list, used to hand out the rare items
function MODE:EquipCitizen(ply, index)
    ply:SetupTeam(self.TEAM_CITIZENS)
    ply:SetPlayerClass("Refugee", {bNoEquipment = true})
    zb.GiveRole(ply, "Citizen", colorCitizen)

    ply:Give("weapon_hands_sh")
    ply:Give(citizenSupplies[math.random(#citizenSupplies)])

    if ( index == 1 ) then
        ply:Give("weapon_hg_molotov_tpik")
    elseif ( index == 2 ) then
        ply:Give("weapon_hk_usp")
    end

    local melee = ply:Give(citizenMelee[math.random(#citizenMelee)])

    if ( IsValid(melee) ) then
        ply:SelectWeapon(melee:GetClass())
    end
end

--- Equips a Civil Protection officer for crowd control: armour, a stunstick and cuffs, with a pistol for the squad leader only.
---@realm server
---@param ply Player
---@param isLeader boolean Whether this officer leads the squad and carries the pistol
function MODE:EquipCivilProtection(ply, isLeader)
    ply:SetupTeam(self.TEAM_CIVIL_PROTECTION)
    ply:SetPlayerClass("Metrocop", {bNoEquipment = true})
    zb.GiveRole(ply, "Civil Protection", colorCivilProtection)

    ply:Give("weapon_hands_sh")

    for _, weaponClass in ipairs(civilProtectionKit) do
        ply:Give(weaponClass)
    end

    if ( isLeader ) then
        ply:Give("weapon_hk_usp")
    end

    ply:SelectWeapon("weapon_hg_stunstick")
end

--- Splits the players into citizens and a smaller Civil Protection squad, then equips both sides.
---@realm server
function MODE:GiveEquipment()
    local players = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR ) then
            table.insert(players, ply)
        end
    end

    table.Shuffle(players)

    local civilProtectionCount = math.max(math.floor(#players / 3), 1)
    local citizenCount = #players - civilProtectionCount

    for index, ply in ipairs(players) do
        if ( index <= citizenCount ) then
            self:EquipCitizen(ply, index)
        else
            self:EquipCivilProtection(ply, index == citizenCount + 1)
        end
    end
end

--- Spawns each side at the map's team points, falling back to random spawns when the map has none.
---@realm server
---@return table citizens, table civilProtection
function MODE:GetTeamSpawn()
    return zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_T")), zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_CT"))
end

--- Starts only with enough players for both sides.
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
