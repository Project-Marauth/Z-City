--- Project: Resilience ULX commands for Z-City: rounds, player condition, ragdolls, classes, the Half-Life 2 campaign and voice lines, all under the Z-City category with ULX permissions and logging.
if ( !ulx or !ULib ) then return end

local CATEGORY_NAME = "Z-City"

--- Mode names offered as completions, filled once the modes have loaded.
---@type string[]
local modeNames = {}

--- Player class names offered as completions, filled once the classes have loaded.
---@type string[]
local classNames = {}

--- Voice situations offered as completions.
---@type string[]
local situationNames = {"greet", "agree", "disagree", "question", "warn", "help", "combat", "taunt", "misc"}

--- Refills the mode and class completions from what is loaded now.
local function RefreshCompletions()
    table.Empty(modeNames)
    table.Empty(classNames)

    for name in SortedPairs(zb and zb.modes or {}) do
        table.insert(modeNames, name)
    end

    table.insert(modeNames, "random")

    for name in SortedPairs(player.classList or {}) do
        table.insert(classNames, name)
    end
end

hook.Add("InitPostEntity", "zb.ulx.Completions", RefreshCompletions)
hook.Add("ZB_GamemodeLoaded", "zb.ulx.Completions", RefreshCompletions)
RefreshCompletions()

--- Returns whether a mode name is one the round system knows, or random.
---@param name string
---@return boolean
local function IsKnownMode(name)
    return name == "random" or (zb.GetMode and zb:GetMode(name) != nil)
end

--- Gets a player up from a ragdoll if they are in one.
---@param ply Player
local function GetUp(ply)
    if ( IsValid(ply.FakeRagdoll) and hg.FakeUp ) then
        hg.FakeUp(ply, true, true)
    end
end

--- Sets the next round's mode: ulx zmode <mode>.
function ulx.zmode(calling_ply, mode)
    if ( !IsKnownMode(mode) ) then
        ULib.tsayError(calling_ply, "Unknown mode: " .. mode, true)

        return
    end

    NextRound(mode)
    ulx.fancyLogAdmin(calling_ply, "#A set the next round to #s", mode)
end

local zmode = ulx.command(CATEGORY_NAME, "ulx zmode", ulx.zmode, "!zmode")
zmode:addParam{type = ULib.cmds.StringArg, completes = modeNames, hint = "mode"}
zmode:defaultAccess(ULib.ACCESS_ADMIN)
zmode:help("Sets the mode of the next round.")

--- Forces every following round to one mode until set back to random: ulx zforcemode <mode>.
function ulx.zforcemode(calling_ply, mode)
    if ( !IsKnownMode(mode) ) then
        ULib.tsayError(calling_ply, "Unknown mode: " .. mode, true)

        return
    end

    RunConsoleCommand("zb_forcemode", mode)

    if ( mode != "random" ) then
        NextRound(mode)
    end

    ulx.fancyLogAdmin(calling_ply, "#A forced every round to #s", mode)
end

local zforcemode = ulx.command(CATEGORY_NAME, "ulx zforcemode", ulx.zforcemode, "!zforcemode")
zforcemode:addParam{type = ULib.cmds.StringArg, completes = modeNames, hint = "mode, or random to stop"}
zforcemode:defaultAccess(ULib.ACCESS_SUPERADMIN)
zforcemode:help("Forces every round to one mode; random turns it off.")

--- Ends the current round: ulx zendround.
function ulx.zendround(calling_ply)
    zb:EndRound()
    ulx.fancyLogAdmin(calling_ply, "#A ended the round")
end

local zendround = ulx.command(CATEGORY_NAME, "ulx zendround", ulx.zendround, "!zendround")
zendround:defaultAccess(ULib.ACCESS_ADMIN)
zendround:help("Ends the current round.")

--- Lists the modes and the current one in the caller's console: ulx zmodes.
function ulx.zmodes(calling_ply)
    local current = CurrentRound and CurrentRound()
    local lines = {"Current mode: " .. tostring(current and current.name or "none"), "Modes: " .. table.concat(modeNames, ", ")}

    for _, line in ipairs(lines) do
        ULib.console(calling_ply, line)
    end

    ULib.tsay(calling_ply, "Mode list printed to your console.", true)
end

local zmodes = ulx.command(CATEGORY_NAME, "ulx zmodes", ulx.zmodes, "!zmodes")
zmodes:defaultAccess(ULib.ACCESS_ADMIN)
zmodes:help("Prints the current mode and every mode to your console.")

--- Starts a map vote: ulx zrtv.
function ulx.zrtv(calling_ply)
    if ( !zb.StartRTV ) then return end

    zb.StartRTV(20)
    ulx.fancyLogAdmin(calling_ply, "#A started a map vote")
end

local zrtv = ulx.command(CATEGORY_NAME, "ulx zrtv", ulx.zrtv, "!zrtv")
zrtv:defaultAccess(ULib.ACCESS_ADMIN)
zrtv:help("Starts a map vote now.")

--- Fully heals players' bodies: wounds, bleeding, blood, pain, broken bones and consciousness: ulx zheal <players>.
function ulx.zheal(calling_ply, target_plys)
    local healed = {}

    for _, ply in ipairs(target_plys) do
        if ( !ply:Alive() ) then continue end

        if ( ply.organism and hg.organism and hg.organism.Clear ) then
            hg.organism.Clear(ply.organism)
        end

        ply:SetHealth(ply:GetMaxHealth())
        GetUp(ply)
        table.insert(healed, ply)
    end

    ulx.fancyLogAdmin(calling_ply, "#A fully healed #T", healed)
end

local zheal = ulx.command(CATEGORY_NAME, "ulx zheal", ulx.zheal, "!zheal")
zheal:addParam{type = ULib.cmds.PlayersArg}
zheal:defaultAccess(ULib.ACCESS_ADMIN)
zheal:help("Fully heals the body: wounds, bleeding, blood, pain and bones.")

--- Wakes players from unconsciousness and clears their pain without healing wounds: ulx zwake <players>.
function ulx.zwake(calling_ply, target_plys)
    local woken = {}

    for _, ply in ipairs(target_plys) do
        local organism = ply.organism

        if ( !ply:Alive() or !organism ) then continue end

        organism.otrub = false
        organism.consciousness = 1
        organism.pain = 0
        organism.brain = 0
        GetUp(ply)
        table.insert(woken, ply)
    end

    ulx.fancyLogAdmin(calling_ply, "#A woke up #T", woken)
end

local zwake = ulx.command(CATEGORY_NAME, "ulx zwake", ulx.zwake, "!zwake")
zwake:addParam{type = ULib.cmds.PlayersArg}
zwake:defaultAccess(ULib.ACCESS_ADMIN)
zwake:help("Wakes players up and clears their pain, leaving wounds alone.")

--- Drops players into a ragdoll, or with the opposite flag gets them back up: ulx zragdoll <players>, ulx zgetup <players>.
function ulx.zragdoll(calling_ply, target_plys, bGetUp)
    local affected = {}

    for _, ply in ipairs(target_plys) do
        if ( !ply:Alive() ) then continue end

        if ( bGetUp ) then
            GetUp(ply)
        elseif ( hg.Fake ) then
            hg.Fake(ply, nil, nil, true)
        end

        table.insert(affected, ply)
    end

    if ( bGetUp ) then
        ulx.fancyLogAdmin(calling_ply, "#A got #T back up", affected)
    else
        ulx.fancyLogAdmin(calling_ply, "#A ragdolled #T", affected)
    end
end

local zragdoll = ulx.command(CATEGORY_NAME, "ulx zragdoll", ulx.zragdoll, "!zragdoll")
zragdoll:addParam{type = ULib.cmds.PlayersArg}
zragdoll:addParam{type = ULib.cmds.BoolArg, invisible = true}
zragdoll:defaultAccess(ULib.ACCESS_ADMIN)
zragdoll:help("Drops players into a ragdoll.")
zragdoll:setOpposite("ulx zgetup", {_, _, true}, "!zgetup")

--- Brings dead players back where the mode spawns them: ulx zrespawn <players>.
function ulx.zrespawn(calling_ply, target_plys)
    local respawned = {}

    for _, ply in ipairs(target_plys) do
        if ( ply:Alive() ) then continue end

        ply:Spawn()

        if ( ApplyAppearance ) then
            ApplyAppearance(ply, nil, nil, nil, true)
        end

        ply:Give("weapon_hands_sh")
        ply:SelectWeapon("weapon_hands_sh")
        table.insert(respawned, ply)
    end

    ulx.fancyLogAdmin(calling_ply, "#A respawned #T", respawned)
end

local zrespawn = ulx.command(CATEGORY_NAME, "ulx zrespawn", ulx.zrespawn, "!zrespawn")
zrespawn:addParam{type = ULib.cmds.PlayersArg}
zrespawn:defaultAccess(ULib.ACCESS_ADMIN)
zrespawn:help("Respawns dead players.")

--- Sends living players back to a spawn point: ulx zsendtospawn <players>.
function ulx.zsendtospawn(calling_ply, target_plys)
    local sent = {}

    for _, ply in ipairs(target_plys) do
        if ( !ply:Alive() ) then continue end

        GetUp(ply)
        ply:Spawn()
        table.insert(sent, ply)
    end

    ulx.fancyLogAdmin(calling_ply, "#A sent #T to spawn", sent)
end

local zsendtospawn = ulx.command(CATEGORY_NAME, "ulx zsendtospawn", ulx.zsendtospawn, "!zsendtospawn")
zsendtospawn:addParam{type = ULib.cmds.PlayersArg}
zsendtospawn:defaultAccess(ULib.ACCESS_ADMIN)
zsendtospawn:help("Sends living players back to a spawn point.")

--- Sets players' Z-City class: ulx zclass <players> <class>.
function ulx.zclass(calling_ply, target_plys, class)
    if ( !player.classList or !player.classList[class] ) then
        ULib.tsayError(calling_ply, "Unknown class: " .. class, true)

        return
    end

    for _, ply in ipairs(target_plys) do
        ply:SetPlayerClass(class)
    end

    ulx.fancyLogAdmin(calling_ply, "#A made #T a #s", target_plys, class)
end

local zclass = ulx.command(CATEGORY_NAME, "ulx zclass", ulx.zclass, "!zclass")
zclass:addParam{type = ULib.cmds.PlayersArg}
zclass:addParam{type = ULib.cmds.StringArg, completes = classNames, hint = "class"}
zclass:defaultAccess(ULib.ACCESS_SUPERADMIN)
zclass:help("Sets the Z-City player class, such as Rebel, Combine or Gordon.")

--- Gives living players a weapon or item by class name: ulx zgive <players> <class>.
function ulx.zgive(calling_ply, target_plys, class)
    local given = {}

    for _, ply in ipairs(target_plys) do
        if ( !ply:Alive() ) then continue end

        local ent = ply:Give(class)

        if ( IsValid(ent) ) then
            ent:Use(ply)
            table.insert(given, ply)
        end
    end

    if ( #given == 0 ) then
        ULib.tsayError(calling_ply, "Nothing was given; check the class name: " .. class, true)

        return
    end

    ulx.fancyLogAdmin(calling_ply, "#A gave #T #s", given, class)
end

local zgive = ulx.command(CATEGORY_NAME, "ulx zgive", ulx.zgive, "!zgive")
zgive:addParam{type = ULib.cmds.PlayersArg}
zgive:addParam{type = ULib.cmds.StringArg, hint = "weapon class"}
zgive:defaultAccess(ULib.ACCESS_SUPERADMIN)
zgive:help("Gives a weapon or item by class name.")

--- Makes players say a random voice line of a situation: ulx zvoice <players> <situation>.
function ulx.zvoice(calling_ply, target_plys, situation)
    if ( !hg.voices or !table.HasValue(situationNames, situation) ) then
        ULib.tsayError(calling_ply, "Unknown situation: " .. situation, true)

        return
    end

    local spoken = {}

    for _, ply in ipairs(target_plys) do
        local set = hg.voices.GetSet(ply)
        local lines = set and hg.voices.lines[set]

        if ( !lines ) then continue end

        local indices = {}

        for index, line in ipairs(lines) do
            if ( line[1] == situation ) then
                table.insert(indices, index)
            end
        end

        if ( #indices == 0 ) then continue end

        ply.phrCld = 0

        if ( hg.voices.Say(ply, indices[math.random(#indices)]) ) then
            table.insert(spoken, ply)
        end
    end

    ulx.fancyLogAdmin(calling_ply, true, "#A made #T say a #s line", spoken, situation)
end

local zvoice = ulx.command(CATEGORY_NAME, "ulx zvoice", ulx.zvoice, "!zvoice")
zvoice:addParam{type = ULib.cmds.PlayersArg}
zvoice:addParam{type = ULib.cmds.StringArg, completes = situationNames, hint = "situation", ULib.cmds.restrictToCompletes}
zvoice:defaultAccess(ULib.ACCESS_ADMIN)
zvoice:help("Makes players say a random voice line of a situation.")

--- Mounts a Workshop addon on the server and every player without a restart: ulx zaddon <workshop id>.
function ulx.zaddon(calling_ply, id)
    if ( !zb.addons or !zb.addons.HotLoad ) then return end

    zb.addons.HotLoad(id, function(bMounted, detail)
        if ( bMounted ) then
            ulx.fancyLogAdmin(calling_ply, "#A mounted Workshop addon #s (#s files)", id, tostring(detail))
        else
            ULib.tsayError(calling_ply, "Could not mount " .. id .. ": " .. tostring(detail), true)
        end
    end)
end

local zaddon = ulx.command(CATEGORY_NAME, "ulx zaddon", ulx.zaddon, "!zaddon")
zaddon:addParam{type = ULib.cmds.StringArg, hint = "workshop id"}
zaddon:defaultAccess(ULib.ACCESS_SUPERADMIN)
zaddon:help("Mounts a Workshop addon live; its file must be in data/zb_addons first.")

--- Returns whether the current round is the Half-Life 2 campaign, telling the caller when it is not.
---@param calling_ply Player
---@return boolean
local function RequireCoop(calling_ply)
    local round = CurrentRound and CurrentRound()

    if ( round and round.name == "coop" and zb.coop ) then
        return true
    end

    ULib.tsayError(calling_ply, "This only works during the Half-Life 2 campaign.", true)

    return false
end

--- Ends the campaign map now and moves everyone on to the next one, as if they had all reached the exit: ulx zcoopskip.
function ulx.zcoopskip(calling_ply)
    if ( !RequireCoop(calling_ply) ) then return end

    local exit = ents.FindByClass("coop_mapend")[1]
    local nextMap = hg.NextMap != "" and hg.NextMap or (IsValid(exit) and exit.map) or ""

    if ( nextMap == "" ) then
        ULib.tsayError(calling_ply, "This map has no exit to skip to.", true)

        return
    end

    for _, ply in player.Iterator() do
        if ( zb.coop.IsSquadAlive(ply) ) then
            zb.coop.ReachExit(ply, nextMap, true)
        end
    end

    ulx.fancyLogAdmin(calling_ply, "#A skipped the squad ahead to #s", nextMap)
end

local zcoopskip = ulx.command(CATEGORY_NAME, "ulx zcoopskip", ulx.zcoopskip, "!zcoopskip")
zcoopskip:defaultAccess(ULib.ACCESS_ADMIN)
zcoopskip:help("Campaign: ends this map and moves the squad on to the next one.")

--- Brings dead players back next to the squad straight away: ulx zcooprespawn <players>.
function ulx.zcooprespawn(calling_ply, target_plys)
    if ( !RequireCoop(calling_ply) ) then return end

    local respawned = {}

    for _, ply in ipairs(target_plys) do
        if ( ply:Alive() or ply:GetNW2Bool("zb.coop.reached", false) ) then continue end

        if ( zb.coop.Respawn(ply) ) then
            table.insert(respawned, ply)
        end
    end

    if ( #respawned == 0 ) then
        ULib.tsayError(calling_ply, "Nobody was respawned; they need to be dead and a squad member needs to be alive.", true)

        return
    end

    ulx.fancyLogAdmin(calling_ply, "#A brought #T back to the squad", respawned)
end

local zcooprespawn = ulx.command(CATEGORY_NAME, "ulx zcooprespawn", ulx.zcooprespawn, "!zcooprespawn")
zcooprespawn:addParam{type = ULib.cmds.PlayersArg}
zcooprespawn:defaultAccess(ULib.ACCESS_ADMIN)
zcooprespawn:help("Campaign: respawns dead players next to the squad now.")

--- Makes a player Freeman, turning the current Freeman back into a rebel: ulx zfreeman <player>.
function ulx.zfreeman(calling_ply, target_ply)
    if ( !RequireCoop(calling_ply) ) then return end

    if ( !target_ply:Alive() ) then
        ULib.tsayError(calling_ply, target_ply:Nick() .. " has to be alive to become Freeman.", true)

        return
    end

    local mode = zb.modes.coop
    local mapData = mode.Maps and mode.Maps[game.GetMap()] or {PlayerEqipment = "rebel"}

    for _, ply in player.Iterator() do
        if ( ply != target_ply and ply.PlayerClassName == "Gordon" and ply:Alive() ) then
            ply:SetPlayerClass("Rebel")
            zb.GiveRole(ply, "Rebel", Color(255, 155, 0))
        end
    end

    target_ply:SetPlayerClass("Gordon", {equipment = mapData.PlayerEqipment})
    zb.GiveRole(target_ply, "Freeman", Color(255, 155, 0))

    ulx.fancyLogAdmin(calling_ply, "#A made #T Freeman", target_ply)
end

local zfreeman = ulx.command(CATEGORY_NAME, "ulx zfreeman", ulx.zfreeman, "!zfreeman")
zfreeman:addParam{type = ULib.cmds.PlayerArg}
zfreeman:defaultAccess(ULib.ACCESS_ADMIN)
zfreeman:help("Campaign: makes a player Freeman; the current Freeman becomes a rebel.")

--- Forgets the campaign's completed maps and the kit carried between maps, for a fresh run: ulx zcoopreset.
function ulx.zcoopreset(calling_ply)
    if ( hg.ClearMapsTable ) then
        hg.ClearMapsTable()
    end

    if ( hg.CoopPersistence and hg.CoopPersistence.ClearSavedData ) then
        hg.CoopPersistence.ClearSavedData()
    end

    ulx.fancyLogAdmin(calling_ply, "#A reset the campaign's progress and carried kit")
end

local zcoopreset = ulx.command(CATEGORY_NAME, "ulx zcoopreset", ulx.zcoopreset, "!zcoopreset")
zcoopreset:defaultAccess(ULib.ACCESS_SUPERADMIN)
zcoopreset:help("Campaign: forgets completed maps and the kit players carry between maps.")
