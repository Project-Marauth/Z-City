--- Project: Resilience live addon mounting, ported from the Marauth framework's devload service: mounts a Workshop addon while the server runs, registers its single-file entities, runs its autorun Lua, and has every player do the same from their own download, so new content needs no restart.
---@class zb.addons
---@field mounted table<string, string> Lua files of addons mounted this session, LUA-relative path mapped to the path under GAME.
---@field ids string[] Workshop ids mounted this session, in order, so players who join later mount them too.
---@field loaded table<string, boolean> Workshop ids this machine has already mounted.
zb = zb or {}
zb.addons = zb.addons or {}
zb.addons.mounted = zb.addons.mounted or {}
zb.addons.ids = zb.addons.ids or {}
zb.addons.loaded = zb.addons.loaded or {}

--- Where the server reads an addon's file from, relative to the game folder; the host puts it there before mounting.
zb.addons.SERVER_PATH = "data/zb_addons/%s.gma"

--- Autorun folders this realm runs from a mounted addon, in the engine's order: shared first, then its own.
zb.addons.AUTORUN_FOLDERS = SERVER and {"lua/autorun/", "lua/autorun/server/"} or {"lua/autorun/", "lua/autorun/client/"}

--- Seconds a player has to wait between two requests for the mounted list.
zb.addons.REQUEST_COOLDOWN = 5

zb.addons.baseInclude = zb.addons.baseInclude or include
zb.addons.baseAddCSLuaFile = zb.addons.baseAddCSLuaFile or AddCSLuaFile

---@type string[]
local includeStack = {}

--- Stands in for AddCSLuaFile while a mounted addon's file runs on the server: players cannot be sent a file this late, so each one reads its own mounted copy.
local function SkipAddCSLuaFile()
end

--- Returns the GAME path of a Lua file from a mounted addon, trying the path as given and then relative to the file that is including it.
---@realm shared
---@param path string LUA-relative path.
---@return string|nil diskPath
function zb.addons.Resolve(path)
    if ( zb.addons.mounted[path] ) then
        return zb.addons.mounted[path]
    end

    local current = includeStack[#includeStack]

    if ( current ) then
        return zb.addons.mounted[current .. path]
    end
end

--- Runs a Lua file, reading it from a mounted addon when it belongs to one and handing it to the normal include otherwise; files it includes resolve the same way.
---@realm shared
---@param path string LUA-relative path.
---@return any result What the file returned.
function zb.addons.Include(path)
    local diskPath = zb.addons.Resolve(path)

    if ( !diskPath ) then
        return zb.addons.baseInclude(path)
    end

    local code = file.Read(diskPath, "GAME")

    if ( !isstring(code) ) then
        return zb.addons.baseInclude(path)
    end

    local chunk = CompileString(code, diskPath, false)

    if ( !isfunction(chunk) ) then
        error(tostring(chunk), 0)
    end

    local depth = #includeStack
    includeStack[depth + 1] = string.GetPathFromFilename(string.StartsWith(diskPath, "lua/") and string.sub(diskPath, 5) or path)
    include = zb.addons.Include

    if ( SERVER ) then
        AddCSLuaFile = SkipAddCSLuaFile
    end

    local bOk, result = pcall(chunk)

    includeStack[depth + 1] = nil

    if ( depth == 0 ) then
        include = zb.addons.baseInclude
        AddCSLuaFile = zb.addons.baseAddCSLuaFile
    end

    if ( !bOk ) then
        error(tostring(result), 0)
    end

    return result
end

--- Registers the single-file scripted entities (lua/entities/<class>.lua) of a mounted addon, which the engine only loads at startup.
---@realm shared
---@param files string[] Paths inside the mounted addon.
function zb.addons.RegisterEntities(files)
    for _, name in ipairs(files) do
        local class = string.match(name, "^lua/entities/([^/]+)%.lua$")

        if ( !class ) then continue end

        ENT = {
            Folder = "entities/" .. class,
        }

        local bOk, err = pcall(zb.addons.Include, "entities/" .. class .. ".lua")

        if ( bOk ) then
            scripted_ents.Register(ENT, class)
        else
            ErrorNoHalt("[Resilience] Mounted entity failed: " .. class .. " - " .. tostring(err) .. "\n")
        end

        ENT = nil
    end
end

--- Mounts an addon's .gma, registers its single-file entities and runs its autorun Lua for this realm.
---@realm shared
---@param path string The .gma, relative to the game folder.
---@return boolean bMounted
---@return number|string detail How many files it mounted, or why it failed.
function zb.addons.Mount(path)
    local bMounted, files = game.MountGMA(path)

    if ( !bMounted or !istable(files) ) then
        return false, "the game refused to mount " .. path
    end

    table.sort(files)

    for _, name in ipairs(files) do
        if ( string.StartsWith(name, "lua/") and string.EndsWith(name, ".lua") ) then
            zb.addons.mounted[string.sub(name, 5)] = name
        end
    end

    zb.addons.RegisterEntities(files)

    for _, folder in ipairs(zb.addons.AUTORUN_FOLDERS) do
        for _, name in ipairs(files) do
            if ( !string.StartsWith(name, folder) or string.find(name, "/", #folder + 1, true) or !string.EndsWith(name, ".lua") ) then continue end

            local bOk, err = pcall(zb.addons.Include, string.sub(name, 5))

            if ( !bOk ) then
                ErrorNoHalt("[Resilience] Mounted addon file failed: " .. name .. " - " .. tostring(err) .. "\n")
            end
        end
    end

    return true, #files
end

--- Mounts a Workshop addon on this machine: the server reads its file from data/zb_addons, a player downloads their own copy first.
---@realm shared
---@param id string Workshop id.
---@param callback fun(bMounted: boolean, detail: number|string)|nil
function zb.addons.Load(id, callback)
    callback = callback or function() end

    if ( !isstring(id) or !string.match(id, "^%d+$") ) then
        callback(false, "that is not a Workshop id")

        return
    end

    if ( SERVER ) then
        local path = string.format(zb.addons.SERVER_PATH, id)

        if ( !file.Exists(path, "GAME") ) then
            callback(false, "put the addon's file at garrysmod/" .. path .. " first")

            return
        end

        callback(zb.addons.Mount(path))

        return
    end

    steamworks.DownloadUGC(id, function(path)
        if ( !isstring(path) ) then
            callback(false, "the Workshop download failed")

            return
        end

        callback(zb.addons.Mount(path))
    end)
end

if ( SERVER ) then
    util.AddNetworkString("zb.addons.list")
    util.AddNetworkString("zb.addons.request")

    --- Sends the Workshop ids mounted this session to one player, or to everyone.
    ---@realm server
    ---@param target Player|nil
    function zb.addons.SendList(target)
        net.Start("zb.addons.list")
        net.WriteUInt(#zb.addons.ids, 8)

        for _, id in ipairs(zb.addons.ids) do
            net.WriteString(id)
        end

        if ( target ) then
            net.Send(target)
        else
            net.Broadcast()
        end
    end

    --- Mounts a Workshop addon on the server and has every player mount it too, remembering it so players who join later do the same.
    ---@realm server
    ---@param id string Workshop id.
    ---@param callback fun(bMounted: boolean, detail: number|string)|nil
    function zb.addons.HotLoad(id, callback)
        zb.addons.Load(id, function(bMounted, detail)
            if ( bMounted ) then
                zb.addons.loaded[id] = true

                if ( !table.HasValue(zb.addons.ids, id) ) then
                    table.insert(zb.addons.ids, id)
                end

                zb.addons.SendList()
            end

            if ( callback ) then
                callback(bMounted, detail)
            end
        end)
    end

    net.Receive("zb.addons.request", function(_, ply)
        if ( !IsValid(ply) or (ply.zbAddonsNextRequest or 0) > CurTime() ) then return end

        ply.zbAddonsNextRequest = CurTime() + zb.addons.REQUEST_COOLDOWN

        if ( #zb.addons.ids > 0 ) then
            zb.addons.SendList(ply)
        end
    end)

    --- Console command: zb_addon_mount <workshop id>. Mounts the addon at garrysmod/data/zb_addons/<id>.gma on the server and on every player without a restart; only the server console or a superadmin may run it.
    concommand.Add("zb_addon_mount", function(ply, _, args)
        if ( IsValid(ply) and !ply:IsSuperAdmin() ) then return end

        local id = tostring(args[1] or "")

        zb.addons.HotLoad(id, function(bMounted, detail)
            local message = bMounted and ("Mounted addon " .. id .. ": " .. detail .. " file(s).") or ("Could not mount addon " .. id .. ": " .. tostring(detail) .. ".")

            if ( IsValid(ply) ) then
                ply:ChatPrint(message)
            end

            print("[Resilience] " .. message)
        end)
    end)
else
    net.Receive("zb.addons.list", function()
        local count = net.ReadUInt(8)

        for _ = 1, count do
            local id = net.ReadString()

            if ( !string.match(id, "^%d+$") or zb.addons.loaded[id] ) then continue end

            zb.addons.loaded[id] = true

            zb.addons.Load(id, function(bMounted, detail)
                if ( bMounted ) then
                    print("[Resilience] Mounted addon " .. id .. ": " .. detail .. " file(s).")
                else
                    zb.addons.loaded[id] = nil
                    print("[Resilience] Could not mount addon " .. id .. ": " .. tostring(detail) .. ".")
                end
            end)
        end
    end)

    hook.Add("InitPostEntity", "zb.addons.Request", function()
        net.Start("zb.addons.request")
        net.SendToServer()
    end)
end
