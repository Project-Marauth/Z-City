--- Lets dead and spectating players vote on which mode plays next, replacing the weighted random pick when they agree on one.
---@class zb.modeVote
---@field active boolean Whether a vote is running this round.
---@field candidates table[] Candidates offered this round, each with a key and a label; the last one is always "random".
---@field votes table<Player, integer> Candidate index each voter picked.
---@field synced table<Player, boolean> Players who have been sent an open vote and have not been told it closed.
---@field queuedRound string|nil The next round the round system picked before the vote opened.
zb = zb or {}
zb.modeVote = zb.modeVote or {}
zb.modeVote.active = zb.modeVote.active or false
zb.modeVote.candidates = zb.modeVote.candidates or {}
zb.modeVote.votes = zb.modeVote.votes or {}
zb.modeVote.synced = zb.modeVote.synced or {}

--- Number of modes offered in each vote, not counting the "Random" option.
local CANDIDATE_COUNT = 4

--- Seconds a player must wait between two votes.
local CAST_COOLDOWN = 0.3

--- Seconds a player must wait between two requests for the vote state.
local REQUEST_COOLDOWN = 2

--- Round count after which the map vote takes over, matching the round system.
local MAP_VOTE_ROUNDS = 15

--- Key of the option that keeps the round system's own random pick.
local RANDOM_KEY = "random"

--- Display names for mode variants that share one mode table.
---@type table<string, string>
local VARIANT_NAMES = {
    standard = "Standard",
    standard2 = "Standard",
    soe = "State of Emergency",
    soe2 = "State of Emergency",
    gunfreezone = "Gun Free Zone",
    wildwest = "Wild West",
    suicidelunatic = "Suicide Lunatic",
    supermario = "Super Mario",
}

local enabledConVar = CreateConVar("zb_modevote_enabled", "1", FCVAR_ARCHIVE, "Let dead and spectating players vote on the next mode (0 to keep the random pick)", 0, 1)

util.AddNetworkString("zb.modevote.sync")
util.AddNetworkString("zb.modevote.cast")
util.AddNetworkString("zb.modevote.request")
util.AddNetworkString("zb.modevote.result")

--- Returns whether a player may vote right now: a human who is dead or spectating while a vote runs.
---@realm server
---@param ply Player
---@return boolean
function zb.modeVote.CanVote(ply)
    if ( !zb.modeVote.active ) then return false end
    if ( !IsValid(ply) or ply:IsBot() ) then return false end

    return !ply:Alive() or ply:Team() == TEAM_SPECTATOR
end

--- Returns the players who may vote right now.
---@realm server
---@return Player[]
function zb.modeVote.GetVoters()
    local voters = {}

    for _, ply in player.Iterator() do
        if ( zb.modeVote.CanVote(ply) ) then
            voters[#voters + 1] = ply
        end
    end

    return voters
end

--- Returns the display name of a mode or mode variant key.
---@realm server
---@param key string
---@return string
function zb.modeVote.GetLabel(key)
    local modeName = zb:GetMode(key)
    local mode = modeName and zb.modes[modeName]
    local printName = mode and (mode.PrintName or mode.name) or key

    if ( mode and mode.Types and mode.Types[key] ) then
        return printName .. ": " .. (VARIANT_NAMES[key] or key)
    end

    return printName
end

--- Returns whether voting is switched off or an admin has forced every round to one mode.
---@realm server
---@return boolean
function zb.modeVote.IsOverridden()
    if ( !enabledConVar:GetBool() ) then return true end

    local forceMode = GetConVar("zb_forcemode")

    return forceMode != nil and forceMode:GetString() != "" and forceMode:GetString() != RANDOM_KEY
end

--- Returns whether this round's vote should not open, because a forced mode, a co-op map, the coming map vote or a match in progress decides the next round instead.
---@realm server
---@return boolean
function zb.modeVote.IsBlocked()
    if ( zb.modeVote.IsOverridden() ) then return true end
    if ( IsValid(ents.FindByClass("trigger_changelevel")[1]) ) then return true end

    local devConVar = GetConVar("zb_dev")
    local bDev = devConVar and devConVar:GetBool()

    if ( (zb.Roundscount or 0) >= MAP_VOTE_ROUNDS and !bDev ) then return true end

    local mode = CurrentRound()

    return zb.RoundsLeft != nil and mode != nil and mode.name == "cstrike"
end

--- Picks one entry from a table of weights, keyed by name, in proportion to its weight.
---@realm server
---@param weights table<string, number>
---@return string|nil
local function PickWeighted(weights)
    local total = 0

    for _, weight in pairs(weights) do
        total = total + weight
    end

    if ( total <= 0 ) then return end

    local roll = math.Rand(0, total)
    local count = 0
    local last

    for name, weight in pairs(weights) do
        count = count + weight
        last = name

        if ( roll <= count ) then
            return name
        end
    end

    return last
end

--- Builds the candidate list for this round: one variant from each of up to four mode families that can launch now, drawn by the round system's own weights, plus "Random".
---@realm server
---@return table[] candidates
function zb.modeVote.BuildCandidates()
    local families = {}
    local addTable = {rounds = zb.RoundList}

    for _, key in ipairs(zb.GetAvailableModes()) do
        local weight = tonumber(zb.GetChance(key, addTable)) or 0
        local family = zb:GetMode(key)

        if ( weight > 0 and family ) then
            families[family] = families[family] or {}
            families[family][key] = weight
        end
    end

    local familyWeights = {}

    for family, members in pairs(families) do
        local total = 0

        for _, weight in pairs(members) do
            total = total + weight
        end

        familyWeights[family] = total
    end

    local candidates = {}

    while ( #candidates < CANDIDATE_COUNT ) do
        local family = PickWeighted(familyWeights)

        if ( !family ) then break end

        familyWeights[family] = nil

        local key = PickWeighted(families[family])

        if ( key ) then
            candidates[#candidates + 1] = {
                key = key,
                label = zb.modeVote.GetLabel(key),
            }
        end
    end

    return candidates
end

--- Counts the votes for each candidate.
---@realm server
---@return integer[] tallies
---@return integer total
function zb.modeVote.GetTallies()
    local tallies = {}
    local total = 0

    for i = 1, #zb.modeVote.candidates do
        tallies[i] = 0
    end

    for ply, index in pairs(zb.modeVote.votes) do
        if ( IsValid(ply) and tallies[index] ) then
            tallies[index] = tallies[index] + 1
            total = total + 1
        end
    end

    return tallies, total
end

--- Sends one player the vote state: the candidates, the tallies, how many may vote and their own choice, or that no vote is open for them.
---@realm server
---@param ply Player
---@param bAutoOpen boolean|nil Whether the client should open the vote panel.
function zb.modeVote.SendState(ply, bAutoOpen)
    if ( !IsValid(ply) ) then return end

    local bOpen = zb.modeVote.CanVote(ply)

    if ( !bOpen and !zb.modeVote.synced[ply] ) then return end

    zb.modeVote.synced[ply] = bOpen or nil

    net.Start("zb.modevote.sync")
    net.WriteBool(bOpen)

    if ( bOpen ) then
        local tallies = zb.modeVote.GetTallies()

        net.WriteUInt(#zb.modeVote.candidates, 4)

        for i, candidate in ipairs(zb.modeVote.candidates) do
            net.WriteString(candidate.label)
            net.WriteUInt(math.min(tallies[i], 255), 8)
        end

        net.WriteUInt(math.min(#zb.modeVote.GetVoters(), 255), 8)
        net.WriteUInt(zb.modeVote.votes[ply] or 0, 4)
        net.WriteBool(bAutoOpen == true)
    end

    net.Send(ply)
end

--- Sends the current state to everyone who may vote, and tells anyone who no longer may that their vote closed.
---@realm server
function zb.modeVote.SyncAll()
    for _, ply in player.Iterator() do
        zb.modeVote.SendState(ply)
    end
end

--- Schedules one state broadcast shortly after a burst of changes.
---@realm server
function zb.modeVote.QueueSync()
    timer.Create("zb.modevote.sync", 0.15, 1, zb.modeVote.SyncAll)
end

--- Re-checks one player after a death, spawn or team change: drops their vote if they can no longer vote, sends them the new state and updates everyone's tallies.
---@realm server
---@param ply Player
---@param bAutoOpen boolean|nil Whether the client should open the vote panel.
function zb.modeVote.Refresh(ply, bAutoOpen)
    if ( !IsValid(ply) ) then return end

    if ( !zb.modeVote.CanVote(ply) ) then
        zb.modeVote.votes[ply] = nil
    end

    zb.modeVote.SendState(ply, bAutoOpen)

    if ( zb.modeVote.active ) then
        zb.modeVote.QueueSync()
    end
end

--- Opens a new vote when a round starts, unless something else already decides the next round.
---@realm server
function zb.modeVote.Start()
    zb.modeVote.active = false
    zb.modeVote.votes = {}
    zb.modeVote.candidates = {}
    zb.modeVote.queuedRound = zb.nextround

    if ( zb.modeVote.IsBlocked() ) then
        zb.modeVote.SyncAll()

        return
    end

    local candidates = zb.modeVote.BuildCandidates()

    if ( #candidates < 2 ) then
        zb.modeVote.SyncAll()

        return
    end

    candidates[#candidates + 1] = {
        key = RANDOM_KEY,
        label = "Random",
    }

    zb.modeVote.candidates = candidates
    zb.modeVote.active = true
    zb.modeVote.SyncAll()
end

--- Tells every player how the vote ended.
---@realm server
---@param message string
---@param label string|nil Name of the winning mode, highlighted in the message.
local function Announce(message, label)
    net.Start("zb.modevote.result")
    net.WriteString(message)
    net.WriteString(label or "")
    net.Broadcast()
end

--- Closes the vote when a round ends and makes the most-voted mode that can still launch the next round, breaking ties at random; no votes or a "Random" win keep the round system's pick.
---@realm server
function zb.modeVote.Finish()
    if ( !zb.modeVote.active ) then return end

    zb.modeVote.active = false

    local tallies, total = zb.modeVote.GetTallies()
    local candidates = zb.modeVote.candidates

    zb.modeVote.votes = {}
    zb.modeVote.SyncAll()

    if ( total == 0 or !enabledConVar:GetBool() ) then return end

    if ( zb.modeVote.IsOverridden() or zb.nextround != zb.modeVote.queuedRound ) then
        Announce("An admin picked the next mode, so the vote was set aside.")

        return
    end

    local launchable = {}

    for _, key in ipairs(zb.GetAvailableModes()) do
        launchable[key] = true
    end

    local best = 0
    local leaders = {}

    for i, candidate in ipairs(candidates) do
        local votes = tallies[i]

        if ( candidate.key != RANDOM_KEY and !launchable[candidate.key] ) then continue end

        if ( votes > best ) then
            best = votes
            leaders = {i}
        elseif ( votes == best and votes > 0 ) then
            leaders[#leaders + 1] = i
        end
    end

    if ( best == 0 ) then
        Announce("None of the voted modes can start now, so the next mode is random.")

        return
    end

    local winner = candidates[leaders[math.random(#leaders)]]
    local suffix = " (" .. best .. (best == 1 and " vote)" or " votes)")

    if ( winner.key == RANDOM_KEY ) then
        Announce("The dead voted for a random mode" .. suffix .. ".")

        return
    end

    NextRound(winner.key)
    Announce("The dead voted. Next mode: ", winner.label .. suffix)

    if ( zb.SyncForceModeToAdmins ) then
        zb.SyncForceModeToAdmins()
    end
end

--- Records a vote from a client after checking that the player may vote, the cooldown has passed and the index names a candidate; voting for the current choice again withdraws it.
---@realm server
---@param ply Player
function zb.modeVote.HandleCast(ply)
    if ( !IsValid(ply) ) then return end
    if ( (ply.zbModeVoteNextCast or 0) > CurTime() ) then return end

    ply.zbModeVoteNextCast = CurTime() + CAST_COOLDOWN

    local index = net.ReadUInt(4)

    if ( !zb.modeVote.CanVote(ply) ) then
        zb.modeVote.SendState(ply)

        return
    end

    if ( !zb.modeVote.candidates[index] ) then return end

    if ( zb.modeVote.votes[ply] == index ) then
        zb.modeVote.votes[ply] = nil
    else
        zb.modeVote.votes[ply] = index
    end

    zb.modeVote.QueueSync()
end

--- Answers a client that finished loading with the vote state, rate limited.
---@realm server
---@param ply Player
function zb.modeVote.HandleRequest(ply)
    if ( !IsValid(ply) ) then return end
    if ( (ply.zbModeVoteNextRequest or 0) > CurTime() ) then return end

    ply.zbModeVoteNextRequest = CurTime() + REQUEST_COOLDOWN
    zb.modeVote.SendState(ply)
end

--- Drops a leaving player's vote and updates the tallies.
---@realm server
---@param ply Player
function zb.modeVote.HandleDisconnect(ply)
    zb.modeVote.synced[ply] = nil

    if ( zb.modeVote.votes[ply] ) then
        zb.modeVote.votes[ply] = nil
        zb.modeVote.QueueSync()
    end
end

--- Re-checks a player on the next tick, once the death, spawn or team change has settled.
---@realm server
---@param ply Player
---@param bAutoOpen boolean|nil Whether the client should open the vote panel.
function zb.modeVote.RefreshLater(ply, bAutoOpen)
    if ( !zb.modeVote.active and !zb.modeVote.synced[ply] ) then return end

    timer.Simple(0, function()
        zb.modeVote.Refresh(ply, bAutoOpen)
    end)
end

net.Receive("zb.modevote.cast", function(_, ply)
    zb.modeVote.HandleCast(ply)
end)

net.Receive("zb.modevote.request", function(_, ply)
    zb.modeVote.HandleRequest(ply)
end)

hook.Add("ZB_StartRound", "zb.modevote.Start", function()
    zb.modeVote.Start()
end)

hook.Add("ZB_EndRound", "zb.modevote.Finish", function()
    zb.modeVote.Finish()
end)

hook.Add("PlayerDeath", "zb.modevote.PlayerDeath", function(ply)
    zb.modeVote.RefreshLater(ply, true)
end)

hook.Add("PlayerSilentDeath", "zb.modevote.PlayerSilentDeath", function(ply)
    zb.modeVote.RefreshLater(ply)
end)

hook.Add("PlayerSpawn", "zb.modevote.PlayerSpawn", function(ply)
    zb.modeVote.RefreshLater(ply)
end)

hook.Add("PlayerChangedTeam", "zb.modevote.PlayerChangedTeam", function(ply)
    zb.modeVote.RefreshLater(ply)
end)

hook.Add("PlayerDisconnected", "zb.modevote.PlayerDisconnected", function(ply)
    zb.modeVote.HandleDisconnect(ply)
end)
