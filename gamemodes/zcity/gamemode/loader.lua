-- Write time each client file had when it was last sent to clients, so a Lua refresh only re-sends files that actually changed instead of the whole gamemode, which overflows every player's connection.
zb.clientFileTimes = zb.clientFileTimes or {}

local function SendToClients(fileName)
	local fileTime = file.Time(fileName, "LUA")

	if zb.gamemodeLoaded and zb.clientFileTimes[fileName] == fileTime then return end

	zb.clientFileTimes[fileName] = fileTime
	AddCSLuaFile(fileName)
end

local function IncluderFunc(fileName)
	if (fileName:find("sv_")) then
		include(fileName)
	elseif (fileName:find("shared.lua") or fileName:find("sh_")) then
		if (SERVER) then
			SendToClients(fileName)
		end

		include(fileName)
	elseif (fileName:find("cl_")) then
		if (SERVER) then
			SendToClients(fileName)
		else
			include(fileName)
		end
	end
end

-- Lists a folder's Lua files and subfolders, adding files the hot patcher delivered this session, since a client cannot find a file that was added after it joined.
local function FindLua(directory)
	if zb.hotpatch and zb.hotpatch.FindLua then
		return zb.hotpatch.FindLua(directory)
	end

	local files, folders = file.Find(directory .. "/*", "LUA")

	return files or {}, folders or {}
end

--прошу обратить внимание что файлы внутри папок загружаются первыми
local function LoadFromDir(directory)
	local files, folders = FindLua(directory)

	for _, v in ipairs(folders) do
		LoadFromDir(directory .. "/" .. v)
	end

	for _, v in ipairs(files) do
		IncluderFunc(directory .. "/" .. v)
	end
end


zb.modesHooks = {}
zb.modes = zb.modes or {}

local function addModeHook( MODE, hookName, func )
	zb.modesHooks[MODE.name] = zb.modesHooks[MODE.name] or {}
	zb.modesHooks[MODE.name][hookName] = func

	hook.Add( hookName, "zb_modehook_" .. hookName, function( ... )
		local Current = zb.CROUND_MAIN or zb.CROUND or "tdm"

		local modeHooks = zb.modesHooks[Current]
		if modeHooks and modeHooks[hookName] then
			local ModeTable = zb.modes[Current]
			local a, b, c, d, e, f = modeHooks[hookName]( ModeTable, ... )

			if a ~= nil then
				return a, b, c, d, e, f
			end
		end
	end )
end

-- Which mode each mode file or folder defined last time, so a Lua refresh can run the file over the mode's live table and keep the round in progress.
zb.modeSources = zb.modeSources or {}

-- Keys each mode took from its base the last time it loaded, so a reload can drop the stale copies and take the base's current functions.
zb.modeInherited = zb.modeInherited or {}

-- Functions each mode's own files defined the last time it loaded, so a function removed from a file is removed from the live mode too.
zb.modeOwn = zb.modeOwn or {}

-- Returns the functions a mode table holds before its files run again, so the reload can tell which ones the files defined.
local function SnapshotFunctions(mode)
	local snapshot = {}

	for key, value in pairs(mode) do
		if isfunction(value) then
			snapshot[key] = value
		end
	end

	return snapshot
end

local function InitMode(source, snapshot)
	if table.IsEmpty(MODE) then return end

	local name = MODE.name

	if source then
		zb.modeSources[source] = name
	end
	local saved = zb.modes[name] and zb.modes[name].saved or {} -- saved table is used for saving data between hotloads

	if snapshot then
		local stale = {}

		for key in pairs(zb.modeInherited[name] or {}) do stale[key] = true end
		for key in pairs(zb.modeOwn[name] or {}) do stale[key] = true end

		for key in pairs(stale) do
			if isfunction(MODE[key]) and MODE[key] == snapshot[key] then
				MODE[key] = nil
			end
		end
	end

	local own = {}

	for key, value in pairs(MODE) do
		if isfunction(value) and (!snapshot or value != snapshot[key]) then
			own[key] = true
		end
	end

	zb.modeOwn[name] = own

	if MODE.base then
		local base = zb.modes[MODE.base]
		local inherited = {}

		for key in pairs(base) do
			if MODE[key] == nil then
				inherited[key] = true
			end
		end

		zb.modeInherited[name] = inherited

		table.Inherit(MODE, base)

		for i, tbl in pairs(MODE) do
			if istable(MODE[i]) and istable(zb.modes[MODE.base][i]) then
				tbl2 = {}

				table.CopyFromTo(MODE[i], tbl2)

				MODE[i] = tbl2
			end
		end

		if MODE.AfterBaseInheritance then
			MODE:AfterBaseInheritance()
		end
	end

	zb.modes[name] = MODE
	zb.modes[name].saved = saved

	if SERVER then
		if MODE.SetupChances then
			MODE:SetupChances()
		else
			zb.ModesChances[name] = zb.ModesChances[name] or MODE.Chance
		end
	end

	zb.modesHooks[name] = {}

	for k, v2 in pairs(MODE) do
		if isfunction(v2) then
			addModeHook(MODE, k, v2)
		end
	end
end

local chancesfile = "zbattle/modeschances.json"

if SERVER then
	hook.Add("ShutDown", "savechances", function()
		file.Write(chancesfile, util.TableToJSON(zb.ModesChances or {}, true))
	end)

	concommand.Add("zb_getmodeschances", function(ply, cmd, args)
		if not ply:IsAdmin() then
			return
		end

		ply:zChatPrint(util.TableToJSON(zb.ModesChances, true))
	end)

	concommand.Add("zb_setmodechance", function(ply, cmd, args)
		if not ply:IsAdmin() then
			return
		end

		local mode = args[1]
		local chance = tonumber(args[2])

		if !zb.ModesChances[mode] or !chance then return end

		zb.ModesChances[mode] = chance
	end)

	concommand.Add("zb_savemodeschances", function(ply, cmd, args)
		if not ply:IsAdmin() then
			return
		end

		file.Write(chancesfile, util.TableToJSON(zb.ModesChances or {}, true))
	end)
end

-- Copies each base mode's current functions into the modes built on it, base first, so a reload reaches a derived mode even when it loaded before its base.
local function RefreshInheritance()
	local done = {}

	local function Refresh(name, depth)
		if done[name] or depth > 16 then return end

		done[name] = true

		local mode = zb.modes[name]
		local base = mode and mode.base and zb.modes[mode.base]

		if !base then return end

		Refresh(mode.base, depth + 1)

		for key in pairs(zb.modeInherited[name] or {}) do
			local value = base[key]

			if isfunction(value) and mode[key] != value then
				mode[key] = value
				addModeHook(mode, key, value)
			end
		end
	end

	for name in pairs(zb.modes) do
		Refresh(name, 0)
	end
end

local function LoadModes()
	local directory = "zcity/gamemode/modes"
	local files, folders = FindLua(directory)

	if SERVER then
		zb.ModesChances = util.JSONToTable(file.Read(chancesfile,  "DATA") or "") or {}
	end

	for _, v in ipairs(files) do
		local source = directory .. "/" .. v
		MODE = zb.modes[zb.modeSources[source] or ""] or {}
		local snapshot = SnapshotFunctions(MODE)
		IncluderFunc(source)
		InitMode(source, snapshot)
		MODE = nil
	end

	for _, v in ipairs(folders) do
		local source = directory .. "/" .. v
		MODE = zb.modes[zb.modeSources[source] or ""] or {}
		local snapshot = SnapshotFunctions(MODE)
		LoadFromDir(source)
		InitMode(source, snapshot)
		MODE = nil
	end

	RefreshInheritance()

	if SERVER and !file.Exists(chancesfile,  "DATA") then
		file.Write(chancesfile, util.TableToJSON(zb.ModesChances, true))
	end
end

-- Seconds a Lua refresh waits for more changed files before reloading, so a burst of saves or a large update reloads once instead of once per file.
local RELOAD_DEBOUNCE = 0.5

-- Loads the libraries and modes, then tells listeners the gamemode is ready.
local function LoadAll()
	LoadFromDir("zcity/gamemode/libraries")
	LoadModes()

	print("Z-City modes loaded!")

	hook.Run("ZB_GamemodeLoaded")
end

-- Lets the Resilience hot patcher reload the libraries and modes after it has swapped in changed files.
zb.ReloadGamemode = LoadAll

if not zb.gamemodeLoaded then
	zb.gamemodeLoaded = true
	LoadAll()
else
	timer.Create("zb.loader.reload", RELOAD_DEBOUNCE, 1, LoadAll)
end
