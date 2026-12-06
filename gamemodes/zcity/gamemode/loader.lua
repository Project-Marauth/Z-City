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

--прошу обратить внимание что файлы внутри папок загружаются первыми
local function LoadFromDir(directory)
	local files, folders = file.Find(directory .. "/*", "LUA")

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

local function InitMode(source)
	if table.IsEmpty(MODE) then return end

	local name = MODE.name

	if source then
		zb.modeSources[source] = name
	end
	local saved = zb.modes[name] and zb.modes[name].saved or {} -- saved table is used for saving data between hotloads

	if MODE.base then
		table.Inherit(MODE, zb.modes[MODE.base])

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

local function LoadModes()
	local directory = "zcity/gamemode/modes"
	local files, folders = file.Find(directory .. "/*", "LUA")

	if SERVER then
		zb.ModesChances = util.JSONToTable(file.Read(chancesfile,  "DATA") or "") or {}
	end

	for _, v in ipairs(files) do
		local source = directory .. "/" .. v
		MODE = zb.modes[zb.modeSources[source] or ""] or {}
		IncluderFunc(source)
		InitMode(source)
		MODE = nil
	end

	for _, v in ipairs(folders) do
		local source = directory .. "/" .. v
		MODE = zb.modes[zb.modeSources[source] or ""] or {}
		LoadFromDir(source)
		InitMode(source)
		MODE = nil
	end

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
