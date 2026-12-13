--- Project: Resilience hot patching: applies Z-City code updates during a session without the engine's Lua refresh, which flooded every player's connection. The server watches Z-City's own files, reloads changed code for itself, and drip-feeds only the changed client files to players in small compressed chunks; players who join later get every patch made since the map started.
---@class zb.hotpatch
---@field sources table<string, string> Patched source of each changed file this session, keyed by LUA-relative path, used in place of the engine's cached copy.
---@field backlog table<string, table> Server only: every client file patched this session, so players who join later can catch up.
zb = zb or {}
zb.hotpatch = zb.hotpatch or {}
zb.hotpatch.sources = zb.hotpatch.sources or {}
zb.hotpatch.backlog = zb.hotpatch.backlog or {}

local hotpatch = zb.hotpatch

--- Folder of the Z-City addon on disk, relative to the game folder.
hotpatch.ADDON_ROOT = "addons/z-city/"

--- Folders of the addon that are watched, with the prefix that turns their files into LUA-relative paths.
---@type table[]
hotpatch.WATCHED = {
    {root = "addons/z-city/gamemodes/zcity/gamemode/", lua = "zcity/gamemode/"},
    {root = "addons/z-city/lua/", lua = ""},
}

--- Files checked for changes on each watcher tick; the whole tree is covered every few seconds.
hotpatch.CHECKS_PER_TICK = 120

--- Seconds between watcher ticks.
hotpatch.WATCH_INTERVAL = 0.5

--- Seconds between full rescans of the watched folders, which pick up files an update added.
hotpatch.RESCAN_INTERVAL = 30

--- Least number of seconds after the last change before a burst is applied; a full quiet pass over the watched files is also required, so one update applies once.
hotpatch.SETTLE_DELAY = 1.5

--- Largest piece of a patch sent in one network message, in bytes.
hotpatch.CHUNK_SIZE = 12000

--- Seconds between two chunks sent to the same player, which caps a patch at a gentle trickle.
hotpatch.CHUNK_INTERVAL = 0.1

--- Gamemode entry files that are only reloaded by a map change; a change to them is reported instead of applied.
---@type table<string, boolean>
hotpatch.ENTRY_FILES = {
    ["zcity/gamemode/init.lua"] = true,
    ["zcity/gamemode/cl_init.lua"] = true,
    ["zcity/gamemode/shared.lua"] = true,
    ["zcity/gamemode/loader.lua"] = true,
}

--- Returns which realms a Lua file runs in, read from its name the way Z-City's loaders do: cl_ or a client folder is the client's, sv_ or a server folder the server's, anything else both.
---@realm shared
---@param path string LUA-relative path.
---@return boolean bServer, boolean bClient
function hotpatch.GetRealms(path)
    local fileName = string.GetFileFromFilename(path)
    local stem = string.StripExtension(fileName)
    local bClient = string.StartsWith(fileName, "cl_") or string.EndsWith(stem, "_cl") or string.find(path, "/client/", 1, true) != nil or fileName == "cl_init.lua"
    local bServer = string.StartsWith(fileName, "sv_") or string.EndsWith(stem, "_sv") or string.find(path, "/server/", 1, true) != nil or fileName == "init.lua"

    if ( bClient == bServer ) then return true, true end

    return bServer, bClient
end

--- Returns whether a LUA-relative path belongs to the gamemode rather than the addon's lua folder.
---@realm shared
---@param path string
---@return boolean
function hotpatch.IsGamemodeFile(path)
    return string.StartsWith(path, "zcity/gamemode/")
end

--- Turns a chunk's source name (an engine file such as @addons/z-city/lua/weapons/x/init.lua, or a patched chunk named by its path) into its LUA-relative path.
---@realm shared
---@param source string
---@return string
function hotpatch.ToLuaPath(source)
    local path = string.gsub(source, "^@", "")

    path = string.match(path, "^addons/[^/]+/(.*)$") or path
    path = string.match(path, "^lua/(.*)$") or string.match(path, "^gamemodes/(.*)$") or path

    return path
end

--- Resolves an include path the way the engine does: first next to the file that called include, then from the root of the Lua folder.
---@realm shared
---@param path string Path as given to include.
---@param level number Stack level of the function that called include.
---@return string
function hotpatch.ResolvePath(path, level)
    local info = debug.getinfo(level + 1, "S")

    if ( !info or !isstring(info.source) ) then return path end

    local folder = string.GetPathFromFilename(hotpatch.ToLuaPath(info.source))

    if ( folder == "" ) then return path end

    local candidate = folder .. path

    if ( hotpatch.sources[candidate] or file.Exists(candidate, "LUA") ) then
        return candidate
    end

    return path
end

--- Lists a folder's Lua files and subfolders in the order file.Find gives them, adding files and folders that only exist as patches this session.
---@realm shared
---@param directory string LUA-relative folder, without a trailing slash.
---@return string[] files, string[] folders
function hotpatch.FindLua(directory)
    local files, folders = file.Find(directory .. "/*", "LUA")
    local fileSet, folderSet = {}, {}

    files, folders = files or {}, folders or {}

    for _, name in ipairs(files) do fileSet[name] = true end
    for _, name in ipairs(folders) do folderSet[name] = true end

    local prefix = directory .. "/"
    local bAdded = false

    for path in pairs(hotpatch.sources) do
        if ( !string.StartsWith(path, prefix) ) then continue end

        local rest = string.sub(path, #prefix + 1)
        local folder = string.match(rest, "^([^/]+)/")

        if ( folder ) then
            if ( !folderSet[folder] ) then
                folderSet[folder] = true
                table.insert(folders, folder)
                bAdded = true
            end
        elseif ( !fileSet[rest] ) then
            fileSet[rest] = true
            table.insert(files, rest)
            bAdded = true
        end
    end

    if ( bAdded ) then
        table.sort(files)
        table.sort(folders)
    end

    return files, folders
end

--- Runs a file through the normal include, but uses this session's patched source for any file that has one, including files it includes in turn. Relative paths resolve against the calling file, as the engine's include would.
---@realm shared
---@param path string Path as given to include.
---@return any result
function hotpatch.Include(path)
    path = hotpatch.ResolvePath(path, 2)

    local source = hotpatch.sources[path]

    if ( !source ) then
        return hotpatch.baseInclude(path)
    end

    local chunk = CompileString(source, path, false)

    if ( !isfunction(chunk) ) then
        error(tostring(chunk), 0)
    end

    return chunk()
end

--- Runs a function with include pointing at the patched sources, restoring the normal include afterwards even when the function fails.
---@realm shared
---@param func function
function hotpatch.WithPatches(func)
    hotpatch.baseInclude = hotpatch.baseInclude or include

    local previous = include
    include = hotpatch.Include

    local bOk, err = pcall(func)

    include = previous

    if ( !bOk ) then
        ErrorNoHalt("[Resilience] Hot patch failed: " .. tostring(err) .. "\n")
    end
end

--- Re-registers a weapon or entity whose file changed: primes its global, runs its entry file for this realm and registers the result.
---@realm shared
---@param path string LUA-relative path under weapons/ or entities/.
---@return boolean bHandled Whether the path belonged to a weapon or entity.
function hotpatch.ReloadScriptedUnit(path)
    local kind, name = string.match(path, "^(weapons)/([^/]+)")

    if ( !kind ) then
        kind, name = string.match(path, "^(entities)/([^/]+)")
    end

    if ( !kind ) then return false end

    local bSingleFile = string.EndsWith(name, ".lua")
    local class = string.lower(bSingleFile and string.StripExtension(name) or name)
    local entry = kind .. "/" .. name

    if ( !bSingleFile ) then
        local realmEntry = kind .. "/" .. name .. "/" .. (SERVER and "init.lua" or "cl_init.lua")

        entry = file.Exists(realmEntry, "LUA") and realmEntry or (kind .. "/" .. name .. "/shared.lua")
    end

    local global = kind == "weapons" and "SWEP" or "ENT"
    local unit = kind == "weapons" and {Folder = kind .. "/" .. class, Base = "weapon_base", Primary = {}, Secondary = {}} or {Folder = kind .. "/" .. class}

    _G[global] = unit

    local bOk, err = pcall(hotpatch.Include, entry)

    if ( bOk ) then
        if ( kind == "weapons" ) then
            weapons.Register(unit, class)
        else
            scripted_ents.Register(unit, class)
        end
    else
        ErrorNoHalt("[Resilience] Hot patch of " .. class .. " failed: " .. tostring(err) .. "\n")
    end

    _G[global] = nil

    return true
end

--- Applies a set of changed files in this realm: re-registers weapons and entities, re-runs other addon files, and reloads the gamemode once when any of its files changed.
---@realm shared
---@param paths string[] LUA-relative paths.
function hotpatch.Apply(paths)
    local bGamemode = false

    hotpatch.WithPatches(function()
        for _, path in ipairs(paths) do
            local bServer, bClient = hotpatch.GetRealms(path)

            if ( (SERVER and !bServer) or (CLIENT and !bClient) ) then continue end

            if ( hotpatch.IsGamemodeFile(path) ) then
                bGamemode = bGamemode or !hotpatch.ENTRY_FILES[path]

                continue
            end

            if ( hotpatch.ReloadScriptedUnit(path) ) then continue end

            local bOk, err = pcall(hotpatch.Include, path)

            if ( !bOk ) then
                ErrorNoHalt("[Resilience] Hot patch of " .. path .. " failed: " .. tostring(err) .. "\n")
            end
        end

        if ( bGamemode and zb.ReloadGamemode ) then
            zb.ReloadGamemode()
        end
    end)

    hook.Run("ZB_HotPatched", paths)
end

if ( SERVER ) then
    util.AddNetworkString("zb.hotpatch.chunk")
    util.AddNetworkString("zb.hotpatch.request")

    hotpatch.files = hotpatch.files or {}
    hotpatch.times = hotpatch.times or {}
    hotpatch.cursor = hotpatch.cursor or 1
    hotpatch.pending = hotpatch.pending or {}
    hotpatch.queues = hotpatch.queues or {}
    hotpatch.nextBatch = hotpatch.nextBatch or 1

    --- Lists every Lua file of the watched folders, mapped to its LUA-relative path; files that appear after the first scan count as changed.
    ---@realm server
    function hotpatch.ScanFiles()
        local files = {}

        local function Walk(diskFolder, luaFolder)
            local found, folders = file.Find(diskFolder .. "*", "GAME")

            for _, name in ipairs(found or {}) do
                if ( string.EndsWith(name, ".lua") ) then
                    table.insert(files, {disk = diskFolder .. name, lua = luaFolder .. name})
                end
            end

            for _, folder in ipairs(folders or {}) do
                Walk(diskFolder .. folder .. "/", luaFolder .. folder .. "/")
            end
        end

        for _, watched in ipairs(hotpatch.WATCHED) do
            Walk(watched.root, watched.lua)
        end

        local bFirstScan = #hotpatch.files == 0

        hotpatch.files = files

        for _, entry in ipairs(files) do
            if ( hotpatch.times[entry.disk] ) then continue end

            hotpatch.times[entry.disk] = file.Time(entry.disk, "GAME")

            if ( !bFirstScan ) then
                hotpatch.MarkChanged(entry)
            end
        end
    end

    --- Records a changed file for the next patch and restarts the quiet period.
    ---@realm server
    ---@param entry table {disk = string, lua = string}
    function hotpatch.MarkChanged(entry)
        hotpatch.pending[entry.lua] = entry.disk
        hotpatch.lastChange = SysTime()
        hotpatch.bSweepChanged = true
    end

    --- Runs after each full pass over the watched files: applies the pending burst only once a whole pass found nothing new and the quiet period has passed, so an update spread over the tree applies as one patch.
    ---@realm server
    function hotpatch.OnSweepDone()
        local bChanged = hotpatch.bSweepChanged

        hotpatch.bSweepChanged = false

        if ( bChanged or next(hotpatch.pending) == nil ) then return end
        if ( SysTime() - (hotpatch.lastChange or 0) < hotpatch.SETTLE_DELAY ) then return end

        hotpatch.ApplyPending()
    end

    --- Checks the next slice of files for a newer write time, collecting changed ones until a full pass over the tree comes back quiet.
    ---@realm server
    function hotpatch.Watch()
        local files = hotpatch.files

        if ( #files == 0 ) then return end

        for _ = 1, math.min(hotpatch.CHECKS_PER_TICK, #files) do
            if ( hotpatch.cursor > #files ) then
                hotpatch.cursor = 1
                hotpatch.OnSweepDone()
            end

            local entry = files[hotpatch.cursor]
            hotpatch.cursor = hotpatch.cursor + 1

            local fileTime = file.Time(entry.disk, "GAME")

            if ( fileTime != hotpatch.times[entry.disk] ) then
                hotpatch.times[entry.disk] = fileTime
                hotpatch.MarkChanged(entry)
            end
        end
    end

    --- Splits a patch into compressed chunks and queues them for players.
    ---@realm server
    ---@param entries table[] Each {path = string, code = string}.
    ---@param targets Player[]
    function hotpatch.QueueFor(entries, targets)
        if ( #entries == 0 or #targets == 0 ) then return end

        local packed = util.Compress(util.TableToJSON(entries))

        if ( !packed ) then return end

        local batch = hotpatch.nextBatch
        hotpatch.nextBatch = batch + 1

        local total = math.ceil(#packed / hotpatch.CHUNK_SIZE)

        for _, ply in ipairs(targets) do
            local queue = hotpatch.queues[ply] or {}

            for index = 1, total do
                table.insert(queue, {
                    batch = batch,
                    index = index,
                    total = total,
                    data = string.sub(packed, (index - 1) * hotpatch.CHUNK_SIZE + 1, index * hotpatch.CHUNK_SIZE),
                })
            end

            hotpatch.queues[ply] = queue
        end
    end

    --- Sends each waiting player the next chunk of their queue, one chunk per player per interval.
    ---@realm server
    function hotpatch.SendChunks()
        for ply, queue in pairs(hotpatch.queues) do
            if ( !IsValid(ply) ) then
                hotpatch.queues[ply] = nil

                continue
            end

            local chunk = table.remove(queue, 1)

            if ( !chunk ) then
                hotpatch.queues[ply] = nil

                continue
            end

            net.Start("zb.hotpatch.chunk")
            net.WriteUInt(chunk.batch, 32)
            net.WriteUInt(chunk.index, 16)
            net.WriteUInt(chunk.total, 16)
            net.WriteUInt(#chunk.data, 16)
            net.WriteData(chunk.data, #chunk.data)
            net.Send(ply)
        end
    end

    --- Applies the settled burst: reloads the changed code on the server, then trickles the changed client files to every player and records them for later joiners.
    ---@realm server
    function hotpatch.ApplyPending()
        local pending = hotpatch.pending
        hotpatch.pending = {}

        local paths = {}
        local clientEntries = {}
        local entryChanged = {}

        for luaPath, diskPath in SortedPairs(pending) do
            local code = file.Read(diskPath, "GAME")

            if ( !isstring(code) ) then continue end

            table.insert(paths, luaPath)

            if ( hotpatch.ENTRY_FILES[luaPath] ) then
                table.insert(entryChanged, luaPath)

                continue
            end

            local _, bClient = hotpatch.GetRealms(luaPath)

            if ( bClient ) then
                hotpatch.sources[luaPath] = code
                hotpatch.backlog[luaPath] = {path = luaPath, code = code}
                table.insert(clientEntries, {path = luaPath, code = code})
            end
        end

        if ( #paths == 0 ) then return end

        hotpatch.Apply(paths)
        hotpatch.QueueFor(clientEntries, player.GetHumans())

        print("[Resilience] Hot patched " .. #paths .. " file(s); " .. #clientEntries .. " sent to players.")

        if ( #entryChanged > 0 ) then
            print("[Resilience] These change on the next map only: " .. table.concat(entryChanged, ", "))
        end
    end

    net.Receive("zb.hotpatch.request", function(_, ply)
        if ( !IsValid(ply) or ply.zbHotpatchRequested ) then return end

        ply.zbHotpatchRequested = true

        local entries = {}

        for _, entry in SortedPairs(hotpatch.backlog) do
            table.insert(entries, entry)
        end

        hotpatch.QueueFor(entries, {ply})
    end)

    hook.Add("InitPostEntity", "zb.hotpatch.Start", function()
        hotpatch.ScanFiles()
    end)

    hook.Add("PlayerDisconnected", "zb.hotpatch.Forget", function(ply)
        hotpatch.queues[ply] = nil
    end)

    if ( #hotpatch.files == 0 and game.GetWorld and IsValid(game.GetWorld()) ) then
        hotpatch.ScanFiles()
    end

    timer.Create("zb.hotpatch.watch", hotpatch.WATCH_INTERVAL, 0, hotpatch.Watch)
    timer.Create("zb.hotpatch.rescan", hotpatch.RESCAN_INTERVAL, 0, hotpatch.ScanFiles)
    timer.Create("zb.hotpatch.send", hotpatch.CHUNK_INTERVAL, 0, hotpatch.SendChunks)
else
    hotpatch.incoming = hotpatch.incoming or {}

    --- Stores the files of a completed patch and applies them on this client.
    ---@realm client
    ---@param packed string Compressed JSON list of {path, code}.
    function hotpatch.Receive(packed)
        local json = util.Decompress(packed)
        local entries = json and util.JSONToTable(json)

        if ( !istable(entries) ) then return end

        local paths = {}

        for _, entry in ipairs(entries) do
            if ( isstring(entry.path) and isstring(entry.code) ) then
                hotpatch.sources[entry.path] = entry.code
                table.insert(paths, entry.path)
            end
        end

        if ( #paths > 0 ) then
            hotpatch.Apply(paths)
        end
    end

    net.Receive("zb.hotpatch.chunk", function()
        local batch = net.ReadUInt(32)
        local index = net.ReadUInt(16)
        local total = net.ReadUInt(16)
        local data = net.ReadData(net.ReadUInt(16))
        local parts = hotpatch.incoming[batch] or {}

        parts[index] = data
        hotpatch.incoming[batch] = parts

        if ( table.Count(parts) < total ) then return end

        hotpatch.incoming[batch] = nil
        hotpatch.Receive(table.concat(parts, "", 1, total))
    end)

    hook.Add("InitPostEntity", "zb.hotpatch.Request", function()
        net.Start("zb.hotpatch.request")
        net.SendToServer()
    end)
end
