--- Outbreak server logic: rebels hold out against headcrab zombies, and fallen rebels come back as zombies.
MODE.name = "outbreak"
MODE.PrintName = "Outbreak"

MODE.OverideSpawnPos = true
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.03
MODE.ROUND_TIME = 240

--- Team index of the rebels.
MODE.TEAM_REBELS = 0

--- Team index of the zombies.
MODE.TEAM_ZOMBIES = 1

--- Fewest players that can start a round.
MODE.MIN_PLAYERS = 4

--- One starting zombie for every this many players.
MODE.PLAYERS_PER_ZOMBIE = 4

--- Seconds before a fallen rebel rises as a zombie.
MODE.RISE_DELAY = 5

--- Sidearms handed to some rebels at the start of the round.
---@type string[]
local rebelSidearms = {
    "weapon_hk_usp",
    "weapon_revolver357",
}

local colorRebel = Color(200, 150, 40)
local colorZombie = Color(120, 20, 20)

util.AddNetworkString("outbreak.start")
util.AddNetworkString("outbreak.roundend")

--- Every kill counts towards guilt, so teamkilling is punished as usual.
---@realm server
function MODE.GuiltCheck(attacker, victim, add, harm, amt)
    return 1, true
end

--- Resets the map and puts every playing player back on their team before the round.
---@realm server
function MODE:Intermission()
    game.CleanUpMap()

    self.risingCount = 0

    for _, ply in player.Iterator() do
        if ( ply:Team() == TEAM_SPECTATOR ) then continue end

        ply:SetupTeam(ply:Team())
    end

    net.Start("outbreak.start")
    net.Broadcast()
end

--- Returns the living players of each side.
---@realm server
---@return table sides Rebels first, then zombies
function MODE:CheckAlivePlayers()
    local sides = {{}, {}}

    for index, teamIndex in ipairs({self.TEAM_REBELS, self.TEAM_ZOMBIES}) do
        for _, ply in ipairs(team.GetPlayers(teamIndex)) do
            if ( ply:Alive() ) then
                table.insert(sides[index], ply)
            end
        end
    end

    return sides
end

--- Returns the winning side: 1 for the rebels, 2 for the zombies, or 3 when nobody is left.
---@realm server
---@return number
function MODE:GetWinner()
    local sides = self:CheckAlivePlayers()
    local rebels, zombies = #sides[1], #sides[2] + (self.risingCount or 0)

    if ( rebels == 0 and zombies == 0 ) then return 3 end
    if ( rebels == 0 ) then return 2 end

    return 1
end

--- Ends the round when the rebels are wiped out or the zombies are cleared; running out the clock is a rebel win.
---@realm server
---@return boolean|nil
function MODE:ShouldRoundEnd()
    if ( (self.risingCount or 0) > 0 ) then return nil end

    local shouldEnd = zb:CheckWinner(self:CheckAlivePlayers())

    return shouldEnd
end

--- Tells every player who won.
---@realm server
function MODE:EndRound()
    local winner = self:GetWinner()

    timer.Simple(2, function()
        net.Start("outbreak.roundend")
        net.WriteUInt(winner, 2)
        net.Broadcast()
    end)
end

function MODE:RoundStart()
end

function MODE:RoundThink()
end

--- Turns a player into a headcrab zombie, dressed as a zombified rebel so the class always has a skin to fall back on.
---@realm server
---@param ply Player
function MODE:MakeZombie(ply)
    ply:SetupTeam(self.TEAM_ZOMBIES)
    ply.PreZombClass = "Rebel"
    ply:SetPlayerClass("headcrabzombie")
    zb.GiveRole(ply, "Zombie", colorZombie)
end

--- Equips a rebel with a crowbar, a bandage and, for one rebel in four, a sidearm with a spare magazine.
---@realm server
---@param ply Player
---@param index number Position of the rebel in the shuffled list, used to hand out sidearms
function MODE:EquipRebel(ply, index)
    ply:SetupTeam(self.TEAM_REBELS)
    ply:SetPlayerClass("Refugee", {bNoEquipment = true})
    zb.GiveRole(ply, "Rebel", colorRebel)

    ply:Give("weapon_hands_sh")
    ply:Give("weapon_bandage_sh")

    if ( index % 4 == 1 ) then
        local sidearm = ply:Give(rebelSidearms[math.random(#rebelSidearms)])

        if ( IsValid(sidearm) ) then
            ply:GiveAmmo(sidearm:GetMaxClip1(), sidearm:GetPrimaryAmmoType(), true)
        end
    end

    local crowbar = ply:Give("weapon_hg_crowbar")

    if ( IsValid(crowbar) ) then
        ply:SelectWeapon(crowbar:GetClass())
    end
end

--- Picks the starting zombies and equips everyone else as a rebel.
---@realm server
function MODE:GiveEquipment()
    self.risingCount = 0

    local players = {}

    for _, ply in player.Iterator() do
        if ( ply:Team() != TEAM_SPECTATOR ) then
            table.insert(players, ply)
        end
    end

    table.Shuffle(players)

    local zombieCount = math.max(math.floor(#players / self.PLAYERS_PER_ZOMBIE), 1)

    for index, ply in ipairs(players) do
        if ( index <= zombieCount ) then
            self:MakeZombie(ply)
        else
            self:EquipRebel(ply, index - zombieCount)
        end
    end
end

--- Raises a fallen rebel as a zombie where they died, unless the round has moved on.
---@realm server
---@param ply Player
---@param deathPos Vector
function MODE:RiseAsZombie(ply, deathPos)
    self.risingCount = math.max((self.risingCount or 1) - 1, 0)

    if ( !IsValid(ply) or ply:Alive() ) then return end
    if ( zb.ROUND_STATE != 1 or CurrentRound() != self ) then return end

    ply:Spawn()
    self:MakeZombie(ply)
    ply:SetPos(deathPos)
end

--- Schedules a fallen rebel to rise as a zombie after a short delay.
---@realm server
---@param ply Player
function MODE:PlayerDeath(ply)
    if ( zb.ROUND_STATE != 1 ) then return end
    if ( ply:Team() != self.TEAM_REBELS ) then return end

    local deathPos = ply:GetPos()

    self.risingCount = (self.risingCount or 0) + 1

    timer.Simple(self.RISE_DELAY, function()
        self:RiseAsZombie(ply, deathPos)
    end)
end

--- Spawns each side at the map's team points, falling back to random spawns when the map has none.
---@realm server
---@return table rebels, table zombies
function MODE:GetTeamSpawn()
    return zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_T")), zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_CT"))
end

--- Starts only with enough players for a fair outbreak.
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
