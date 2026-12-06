--- Project: Resilience voice lines: Half-Life 2 recordings sorted by situation in the Q menu's Talk category, spoken in a voice that fits the player's role.
---@class hg.voices
---@field lines table<string, table[]> Voice lines of each set, each {situation, transcript, sound, duration}; filled by lua/homigrad/voices.
hg = hg or {}
hg.voices = hg.voices or {}
hg.voices.lines = hg.voices.lines or {}

--- Situations in the order the Talk category lists them.
hg.voices.SITUATIONS = {
    {key = "greet", name = "Greet"},
    {key = "agree", name = "Agree"},
    {key = "disagree", name = "Disagree"},
    {key = "question", name = "Question"},
    {key = "warn", name = "Warn"},
    {key = "help", name = "Help"},
    {key = "combat", name = "Combat"},
    {key = "taunt", name = "Taunt"},
    {key = "misc", name = "Misc"},
}

--- Voice set of each player class that has its own; every other human class speaks as a citizen of the player's gender.
hg.voices.CLASS_SETS = {
    Metrocop = "civil_protection",
    Combine = "combine_soldier",
}

--- Name of each voice set as the Q menu shows it.
hg.voices.SET_NAMES = {
    citizen_male = "Citizen",
    citizen_female = "Citizen",
    civil_protection = "Civil Protection",
    combine_soldier = "Overwatch",
}

--- Player classes that cannot speak human lines at all.
hg.voices.SILENT_CLASSES = {
    Gordon = true,
    furry = true,
    Slugcat = true,
    headcrabzombie = true,
}

--- Longest transcript shown in the menu before it is cut short.
hg.voices.MAX_LABEL = 46

--- Shortest time in seconds between two lines from one player, however short the line.
hg.voices.MIN_INTERVAL = 0.5

--- Returns the voice set a player speaks with, or nothing when they cannot speak right now.
---@realm shared
---@param ply Player
---@return string|nil set
function hg.voices.GetSet(ply)
    if ( !IsValid(ply) or !ply:Alive() ) then return end

    local organism = ply.organism

    if ( organism and (organism.otrub or (organism.brain or 0) >= 0.1) ) then return end

    local class = ply.PlayerClassName

    if ( class and hg.voices.SILENT_CLASSES[class] ) then return end

    if ( class and hg.voices.CLASS_SETS[class] ) then
        return hg.voices.CLASS_SETS[class]
    end

    return ThatPlyIsFemale(ply) and "citizen_female" or "citizen_male"
end

if ( SERVER ) then
    util.AddNetworkString("hg.voices.say")

    --- Makes a player speak one voice line from their own set, the way Z-City plays phrases: from their body, muffled by masks, with the phrase cooldown set to the line's length.
    ---@realm server
    ---@param ply Player
    ---@param index number Index of the line in the player's set.
    ---@return boolean bSpoken
    function hg.voices.Say(ply, index)
        local set = hg.voices.GetSet(ply)
        local line = set and hg.voices.lines[set] and hg.voices.lines[set][index]

        if ( !line ) then return false end

        if ( hook.Run("HG_CanDoPhrase", ply) ) then return false end

        local sound = line[3]
        local _, _, bMuffled, bPitched = hook.Run("HG_ReplacePhrase", ply, sound, false, nil)
        local ent = hg.GetCurrentCharacter(ply)

        if ( !IsValid(ent) ) then return false end

        ent:EmitSound(sound, bMuffled and 65 or 75, ply.VoicePitch or 100, 1, CHAN_AUTO, 0, bPitched and 56 or bMuffled and 14 or 0)

        ply.phrCld = CurTime() + math.max(line[4], hg.voices.MIN_INTERVAL)
        ply.lastPhr = sound

        return true
    end

    net.Receive("hg.voices.say", function(_, ply)
        if ( !IsValid(ply) or (ply.hgVoicesNext or 0) > CurTime() ) then return end

        ply.hgVoicesNext = CurTime() + hg.voices.MIN_INTERVAL

        hg.voices.Say(ply, net.ReadUInt(12))
    end)
else
    hg.voices.available = hg.voices.available or {}

    --- Returns the lines of a set this player can hear, grouped by situation as lists of indices; lines from games they have not mounted are left out.
    ---@realm client
    ---@param set string
    ---@return table<string, number[]> bySituation
    function hg.voices.GetAvailable(set)
        local lines = hg.voices.lines[set]

        if ( !lines ) then return {} end

        local cached = hg.voices.available[set]

        if ( cached and cached.lines == lines ) then
            return cached.bySituation
        end

        local bySituation = {}

        for index, line in ipairs(lines) do
            if ( !file.Exists("sound/" .. line[3], "GAME") ) then continue end

            bySituation[line[1]] = bySituation[line[1]] or {}
            table.insert(bySituation[line[1]], index)
        end

        hg.voices.available[set] = {lines = lines, bySituation = bySituation}

        return bySituation
    end

    --- Asks the server to have the local player speak one line of their set.
    ---@realm client
    ---@param index number
    function hg.voices.Request(index)
        net.Start("hg.voices.say")
        net.WriteUInt(index, 12)
        net.SendToServer()
    end

    --- Returns a transcript cut to fit the menu.
    ---@realm client
    ---@param text string
    ---@return string
    function hg.voices.Label(text)
        if ( #text <= hg.voices.MAX_LABEL ) then
            return text
        end

        return string.Trim(string.sub(text, 1, hg.voices.MAX_LABEL - 3)) .. "..."
    end

    --- Returns the Talk entries of the local player's voice: one entry per situation, each opening Random followed by its lines.
    ---@realm client
    ---@return table[] options Entries in the Q menu's format, empty when the player cannot speak.
    function hg.voices.BuildOptions()
        local set = hg.voices.GetSet(lply)

        if ( !set ) then return {} end

        local lines = hg.voices.lines[set]
        local bySituation = hg.voices.GetAvailable(set)
        local options = {}

        for _, situation in ipairs(hg.voices.SITUATIONS) do
            local indices = bySituation[situation.key]

            if ( !indices or #indices == 0 ) then continue end

            local labels = {"Random"}

            for _, index in ipairs(indices) do
                table.insert(labels, hg.voices.Label(lines[index][2]))
            end

            table.insert(options, {
                function(_, choice)
                    local index = choice > 1 and indices[choice - 1] or indices[math.random(#indices)]

                    if ( index ) then
                        hg.voices.Request(index)
                    end
                end,
                situation.name,
                true,
                labels,
            })
        end

        return options
    end

    --- Opens the voice box straight on the situations; returns whether there was anything to say.
    ---@realm client
    ---@return boolean bOpened
    function hg.voices.OpenMenu()
        local options = hg.voices.BuildOptions()

        if ( #options == 0 or !hg.ActionBox ) then return false end

        hg.ActionBox.Open(options)

        return true
    end

    --- Speaks a random line of one situation at once, for binding to a key.
    ---@realm client
    ---@param key string Situation key, such as warn or greet.
    function hg.voices.SayRandom(key)
        local set = hg.voices.GetSet(lply)
        local indices = set and hg.voices.GetAvailable(set)[key]

        if ( indices and #indices > 0 ) then
            hg.voices.Request(indices[math.random(#indices)])
        end
    end

    --- Console command: hg_voices. Opens the voice box on its situations; bind it to a key for the quickest way in.
    concommand.Add("hg_voices", function()
        hg.voices.OpenMenu()
    end)

    --- Console command: hg_voice <situation>. Says a random line of greet, agree, disagree, question, warn, help, combat, taunt or misc straight away.
    concommand.Add("hg_voice", function(_, _, args)
        hg.voices.SayRandom(string.lower(tostring(args[1] or "")))
    end, function(cmd)
        local list = {}

        for _, situation in ipairs(hg.voices.SITUATIONS) do
            table.insert(list, cmd .. " " .. situation.key)
        end

        return list
    end)

    hook.Add("radialOptions", "4.voices", function()
        local set = hg.voices.GetSet(lply)

        if ( !set ) then return end

        hg.radialOptions[#hg.radialOptions + 1] = {
            function()
                hg.voices.OpenMenu()

                return -1
            end,
            "Voices\n" .. hg.voices.SET_NAMES[set],
        }
    end)
end
