-- Player / corpse halos (server side).
--
-- Everyone who is spectating gets neutral halos + names (drawn client side,
-- no role data needed). Role data is ONLY ever networked to admins, so a
-- regular player can never learn who the traitor is through this system.

util.AddNetworkString("ZB_HaloAdminInfo")

zb.HaloRoles = zb.HaloRoles or {}     -- [SteamID64] = {name = string, color = Color}
zb.HaloCorpses = zb.HaloCorpses or {} -- [ragdoll EntIndex] = snapshot of the owner's info at death

local function CanSeeRoles(ply)
	return IsValid(ply) and ply:IsAdmin() and (not ply:Alive() or ply:Team() == TEAM_SPECTATOR or ply.ZB_ScoreboardOpen == true) -- IsAdmin() is true for superadmins as well
end

-- zb.GiveRole is used by every mode (homicide, tdm, riot, coop, custom modes...),
-- so hooking it gives us the role of everyone in every mode.
hook.Add("ZB_GettingRole", "ZB_Halos_StoreRole", function(ply, name, color)
	if not IsValid(ply) then return end

	zb.HaloRoles[ply:SteamID64()] = {
		name = name or "",
		color = color and Color(color.r, color.g, color.b) or nil,
	}
end)

hook.Add("ZB_PreRoundStart", "ZB_Halos_ResetRoles", function()
	zb.HaloRoles = {}
	zb.HaloCorpses = {}
end)

hook.Add("PlayerDisconnected", "ZB_Halos_ForgetRole", function(ply)
	-- keep corpse snapshots (the body stays around), drop the live entry
	zb.HaloRoles[ply:SteamID64()] = nil
end)

local function CurrentMode()
	return zb.modes and zb.CROUND and zb.modes[zb.CROUND]
end

-- Extra admin-only details. Modes can append their own lines through the
-- "ZB_HaloAdminExtras" hook: hook.Add("ZB_HaloAdminExtras", "x", function(ply, extras) ... end)
local function GetExtras(ply)
	local extras = {}
	local mode = CurrentMode()

	-- homicide (and modes based on it). These fields are left over from older
	-- rounds in other modes, so only trust them while a homicide mode is running.
	if istable(mode) and istable(mode.SubRoles) then
		if ply.isTraitor and ply.MainTraitor then
			extras[#extras + 1] = "Main traitor"
		end

		if ply.isGunner then
			extras[#extras + 1] = "Gunner"
		end

		if ply.SubRole and mode.SubRoles[ply.SubRole] then
			extras[#extras + 1] = "Sub-role: " .. (mode.SubRoles[ply.SubRole].Name or ply.SubRole)
		end

		if ply.Profession then
			local prof = istable(mode.Professions) and mode.Professions[ply.Profession]
			extras[#extras + 1] = "Profession: " .. (prof and prof.Name or ply.Profession)
		end
	end

	hook.Run("ZB_HaloAdminExtras", ply, extras)

	return extras
end

local function BuildInfo(ply)
	local role = zb.HaloRoles[ply:SteamID64()]
	local info = {}

	if role and role.name ~= "" then
		info.name = role.name
		info.color = role.color
	elseif ply:Team() ~= TEAM_SPECTATOR and ply:Team() ~= TEAM_UNASSIGNED then
		-- mode never handed out a role, fall back to the team
		info.name = team.GetName(ply:Team())
		info.color = team.GetColor(ply:Team())
	end

	if info.color then
		info.color = {info.color.r, info.color.g, info.color.b}
	end

	local extras = GetExtras(ply)
	if #extras > 0 then info.extras = extras end

	return info
end

-- Snapshot the role onto the corpse at the moment of death, so a corpse keeps
-- showing what the player was even after they respawn with a new role.
hook.Add("PlayerDeath", "ZB_Halos_MarkCorpse", function(ply)
	local ragdoll = ply.RagdollDeath
	if not IsValid(ragdoll) then ragdoll = ply:GetNWEntity("RagdollDeath") end
	if not IsValid(ragdoll) then return end

	-- public info only: who the body belonged to (names are shown to everyone anyway)
	ragdoll:SetNWString("ZB_CorpseSteamID64", ply:SteamID64() or "")
	ragdoll:SetNWString("ZB_CorpseSteamName", ply:Nick())

	zb.HaloCorpses[ragdoll:EntIndex()] = BuildInfo(ply)
	ragdoll:CallOnRemove("ZB_Halos_Corpse", function(ent)
		zb.HaloCorpses[ent:EntIndex()] = nil
	end)
end)

--- Keeps every living player and every tracked corpse networked to dead and spectating players, so their halos and labels stay visible anywhere on the map instead of vanishing when the entity leaves the viewer's PVS.
---@realm server
---@param ply Player
local function AddHaloTargetsToPVS(ply)
	if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR then return end

	for _, other in player.Iterator() do
		if other == ply or not other:Alive() then continue end

		local ent = hg.GetCurrentCharacter and hg.GetCurrentCharacter(other) or other
		AddOriginToPVS((IsValid(ent) and ent or other):GetPos())
	end

	for idx in pairs(zb.HaloCorpses) do
		local ragdoll = Entity(idx)

		if IsValid(ragdoll) then
			AddOriginToPVS(ragdoll:GetPos())
		end
	end
end

hook.Add("SetupPlayerVisibility", "ZB_Halos_PVS", AddHaloTargetsToPVS)

local lastPayload
local nextSync = 0

local function SendPayload(recipients, compressed)
	if #recipients == 0 then return end

	net.Start("ZB_HaloAdminInfo")
		net.WriteUInt(#compressed, 32)
		net.WriteData(compressed, #compressed)
	net.Send(recipients)
end

hook.Add("Think", "ZB_Halos_SyncAdmins", function()
	if nextSync > CurTime() then return end
	nextSync = CurTime() + 0.5

	local admins, newAdmins = {}, {}

	for _, ply in player.Iterator() do
		if CanSeeRoles(ply) then
			admins[#admins + 1] = ply

			if not ply.ZB_HaloSynced then
				newAdmins[#newAdmins + 1] = ply
			end
		else
			ply.ZB_HaloSynced = nil -- lost admin, resync if they get it back
		end
	end

	if #admins == 0 then
		lastPayload = nil
		return
	end

	local players = {}
	for _, ply in player.Iterator() do
		players[ply:EntIndex()] = BuildInfo(ply)
	end

	for idx in pairs(zb.HaloCorpses) do
		if not IsValid(Entity(idx)) then zb.HaloCorpses[idx] = nil end
	end

	local json = util.TableToJSON({players = players, corpses = zb.HaloCorpses})
	if not json then return end

	local changed = json ~= lastPayload
	lastPayload = json

	local recipients = changed and admins or newAdmins
	if #recipients == 0 then return end

	local compressed = util.Compress(json)
	if not compressed then return end

	SendPayload(recipients, compressed)

	for _, ply in ipairs(recipients) do
		ply.ZB_HaloSynced = true
	end
end)
