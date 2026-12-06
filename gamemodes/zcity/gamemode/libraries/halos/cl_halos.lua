-- Player / corpse halos (client side).
--
-- Spectators see a neutral halo around every living player and every player
-- corpse, with the player's Steam name, in-game name (if different) and avatar.
-- Nothing here depends on role data, so it never gives away a traitor or a team.
--
-- Admins (and superadmins) additionally receive role info from the server and
-- see role coloured halos + role / sub-role / profession, in every mode.

local cv_enabled = CreateClientConVar("zb_halos", "1", true, false, "Show halos and names around players and corpses while spectating", 0, 1)
local cv_distance = CreateClientConVar("zb_halos_distance", "3000", true, false, "Max distance for halo name labels", 250, 20000)
local cv_adminAlive = CreateClientConVar("zb_halos_admin_alive", "0", true, false, "Admins only: also show halos and roles while alive", 0, 1)

local COLOR_ALIVE = Color(235, 235, 235)
local COLOR_CORPSE = Color(150, 150, 150)
local COLOR_OUTLINE = Color(0, 0, 0)

-- Kept on zb so a live Lua refresh does not forget who had which role until the next change arrives.
zb.HaloAdminInfo = zb.HaloAdminInfo or {players = {}, corpses = {}}
local adminInfo = zb.HaloAdminInfo

net.Receive("ZB_HaloAdminInfo", function()
	local len = net.ReadUInt(32)
	local data = net.ReadData(len)
	local lply = LocalPlayer()
	if not IsValid(lply) or not lply:IsAdmin() then return end

	local json = util.Decompress(data or "")
	local tbl = json and util.JSONToTable(json)
	if not istable(tbl) then return end

	adminInfo.players = tbl.players or {}
	adminInfo.corpses = tbl.corpses or {}
end)

local function IsAdminViewer()
	local lply = LocalPlayer()
	return IsValid(lply) and lply:IsAdmin()
end

local function IsSpectating()
	local lply = LocalPlayer()
	return not lply:Alive() or lply:Team() == TEAM_SPECTATOR
end

local function ShouldDraw()
	if not cv_enabled:GetBool() then return false end
	local lply = LocalPlayer()
	if not IsValid(lply) then return false end

	if IsSpectating() then return true end
	return IsAdminViewer() and cv_adminAlive:GetBool()
end

--\\ Fonts
local function FontName()
	local cv = GetConVar("hg_font")
	local f = cv and cv:GetString() or ""
	return f ~= "" and f or "Bahnschrift"
end

local function CreateFonts()
	surface.CreateFont("ZB_HaloName", {font = FontName(), size = math.max(ScreenScale(6.5), 14), weight = 600, antialias = true, extended = true})
	surface.CreateFont("ZB_HaloSmall", {font = FontName(), size = math.max(ScreenScale(5), 12), weight = 500, antialias = true, extended = true})
end
CreateFonts()
hook.Add("OnScreenSizeChanged", "ZB_Halos_Fonts", CreateFonts)
--//

--\\ Targets
local corpseCache = {}
local nextCorpseScan = 0

local function IsLivingCharacter(ent)
	local owner = ent:GetNWEntity("ply")
	return IsValid(owner) and owner:IsPlayer() and owner:Alive() and hg.GetCurrentCharacter(owner) == ent
end

local function ScanCorpses()
	corpseCache = {}

	for _, ent in ipairs(ents.FindByClass("prop_ragdoll")) do
		if ent:GetNWString("ZB_CorpseSteamID64", "") ~= "" then
			corpseCache[ent] = true
		end
	end

	-- fallback for bodies whose mark has not arrived yet
	for _, ply in player.Iterator() do
		if not ply:Alive() then
			local rag = ply:GetNWEntity("RagdollDeath")
			if IsValid(rag) then corpseCache[rag] = ply end
		end
	end
end

local function CorpseOwner(rag)
	local owner = corpseCache[rag]
	if isentity(owner) and IsValid(owner) then return owner end

	local sid = rag:GetNWString("ZB_CorpseSteamID64", "")
	if sid ~= "" then
		local ply = player.GetBySteamID64(sid)
		if IsValid(ply) then return ply end
	end

	owner = rag:GetNWEntity("ply")
	return IsValid(owner) and owner:IsPlayer() and owner or nil
end

-- returns a list of {ent, ply, sid64, corpse}
local function CollectTargets()
	local lply = LocalPlayer()
	local admin = IsAdminViewer()
	local targets = {}

	local spect = lply:GetNWEntity("spect")
	local firstPersonSpect = IsSpectating() and IsValid(spect) and lply:GetNWInt("viewmode", viewmode or 1) == 1

	for _, ply in player.Iterator() do
		if not ply:Alive() or ply:Team() == TEAM_SPECTATOR then continue end
		if ply == lply then continue end
		if firstPersonSpect and ply == spect then continue end

		local ent = hg.GetCurrentCharacter(ply)
		if not IsValid(ent) or ent:IsDormant() then continue end
		if not admin and (ply:GetNoDraw() or ent:GetNoDraw()) then continue end

		targets[#targets + 1] = {ent = ent, ply = ply, sid = ply:SteamID64(), corpse = false}
	end

	if nextCorpseScan < CurTime() then
		nextCorpseScan = CurTime() + 0.5
		ScanCorpses()
	end

	for rag in pairs(corpseCache) do
		if not IsValid(rag) or rag:IsDormant() then continue end
		if IsLivingCharacter(rag) then continue end
		if not admin and rag:GetNoDraw() then continue end

		local owner = CorpseOwner(rag)
		local sid = rag:GetNWString("ZB_CorpseSteamID64", "")
		if sid == "" and IsValid(owner) then sid = owner:SteamID64() end

		targets[#targets + 1] = {ent = rag, ply = owner, sid = sid, corpse = true}
	end

	return targets
end

-- admin-only role info for a target, or nil
local function GetRoleInfo(t)
	if not IsAdminViewer() then return end

	if t.corpse then
		local info = adminInfo.corpses[t.ent:EntIndex()]
		if info then return info end
		-- body that was not snapshotted yet, use the owner's live info
		if IsValid(t.ply) and not t.ply:Alive() then
			return adminInfo.players[t.ply:EntIndex()]
		end
		return
	end

	return IsValid(t.ply) and adminInfo.players[t.ply:EntIndex()] or nil
end

local function TargetColor(t, info)
	if info and info.color then
		local c = info.color
		local r, g, b = c[1] or c.r or 255, c[2] or c.g or 255, c[3] or c.b or 255

		-- make sure dark role colours stay readable on top of the black outline
		local h, s, v = ColorToHSV(Color(r, g, b))
		local col = HSVToColor(h, s, math.max(v, 0.75))

		if t.corpse then
			col = HSVToColor(h, s * 0.6, math.max(v, 0.75) * 0.75)
		end

		return Color(col.r, col.g, col.b)
	end

	return t.corpse and COLOR_CORPSE or COLOR_ALIVE
end
--//

local frameTargets = {}
local frameTargetsTime = -1

local function GetFrameTargets()
	if frameTargetsTime ~= FrameNumber() then
		frameTargetsTime = FrameNumber()
		frameTargets = ShouldDraw() and CollectTargets() or {}

		for _, t in ipairs(frameTargets) do
			t.info = GetRoleInfo(t)
			t.color = TargetColor(t, t.info)
		end
	end

	return frameTargets
end

local controllableCache = {}
local nextControllableScan = 0

--- NPCs the local player can take over right now, outlined like living players while spectating.
local function CollectControllableNPCs()
	local lply = LocalPlayer()
	local list = {}

	if not cv_enabled:GetBool() or not IsValid(lply) or lply:Alive() then return list end
	if not lply:GetNWBool("ZB_CanPossessNPCs", false) then return list end

	if nextControllableScan < CurTime() then
		nextControllableScan = CurTime() + 0.5
		controllableCache = {}

		for _, ent in ents.Iterator() do
			if ent:IsNPC() and ent:GetNWBool("ZB_Controllable", false) then
				controllableCache[#controllableCache + 1] = ent
			end
		end
	end

	for _, ent in ipairs(controllableCache) do
		if IsValid(ent) and not ent:IsDormant() and not ent:GetNoDraw() and ent:GetNWBool("ZB_Controllable", false) then
			list[#list + 1] = ent
		end
	end

	return list
end

--\\ Halos
hook.Add("PreDrawHalos", "ZB_PlayerHalos", function()
	local targets = GetFrameTargets()
	local npcs = CollectControllableNPCs()
	if #targets == 0 and #npcs == 0 then return end

	local groups = {}

	if #npcs > 0 then
		local key = COLOR_ALIVE.r .. "_" .. COLOR_ALIVE.g .. "_" .. COLOR_ALIVE.b
		groups[key] = {color = COLOR_ALIVE, ents = npcs}
	end

	for _, t in ipairs(targets) do
		local c = t.color
		local key = c.r .. "_" .. c.g .. "_" .. c.b
		groups[key] = groups[key] or {color = c, ents = {}}
		table.insert(groups[key].ents, t.ent)
	end

	for _, grp in pairs(groups) do
		halo.Add(grp.ents, grp.color, 2, 2, 1, true, true)
	end
end)
--//

--\\ Avatars
local avatars = {}

local function GetAvatar(t, size)
	local key = (t.sid ~= nil and t.sid ~= "" and t.sid) or (IsValid(t.ply) and "ent" .. t.ply:EntIndex()) or nil
	if not key then return end

	local pnl = avatars[key]
	if not IsValid(pnl) then
		pnl = vgui.Create("AvatarImage")
		pnl:SetPaintedManually(true)
		pnl:SetMouseInputEnabled(false)
		pnl:SetKeyboardInputEnabled(false)

		if IsValid(t.ply) then
			pnl:SetPlayer(t.ply, 64)
		else
			pnl:SetSteamID(t.sid, 64)
		end

		avatars[key] = pnl
	end

	if pnl:GetWide() ~= size then pnl:SetSize(size, size) end
	pnl.lastUsed = RealTime()

	return pnl
end

timer.Create("ZB_Halos_AvatarCleanup", 10, 0, function()
	for key, pnl in pairs(avatars) do
		if not IsValid(pnl) then
			avatars[key] = nil
		elseif RealTime() - (pnl.lastUsed or 0) > 30 then
			pnl:Remove()
			avatars[key] = nil
		end
	end
end)
--//

--\\ Labels
local function LabelPos(t)
	local ent = t.ent
	local bone = ent:LookupBone("ValveBiped.Bip01_Head1")
	local pos

	if bone then
		local mat = ent:GetBoneMatrix(bone)
		pos = mat and mat:GetTranslation()
	end

	if not pos or pos == vector_origin then
		pos = t.corpse and ent:WorldSpaceCenter() or (ent.EyePos and ent:EyePos() or ent:WorldSpaceCenter())
	end

	return pos + Vector(0, 0, t.corpse and 10 or 14)
end

local function DrawText(text, font, x, y, color, alpha)
	local col = Color(color.r, color.g, color.b, alpha)
	local outline = Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, alpha)

	draw.SimpleTextOutlined(text, font, x, y, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, outline)
end

local function BuildLines(t)
	local steamName, gameName

	if t.corpse then
		steamName = t.ent:GetNWString("ZB_CorpseSteamName", "")
		if steamName == "" and IsValid(t.ply) then steamName = t.ply:Nick() end
		gameName = t.ent:GetNWString("PlayerName", "")
	else
		steamName = t.ply:Nick()
		gameName = t.ply.GetPlayerName and t.ply:GetPlayerName() or ""
	end

	if steamName == "" then steamName = gameName ~= "" and gameName or "Unknown" end

	local lines = {{text = steamName, font = "ZB_HaloName", color = t.color}}

	if gameName ~= "" and string.lower(string.Trim(gameName)) ~= string.lower(string.Trim(steamName)) then
		lines[#lines + 1] = {text = gameName, font = "ZB_HaloSmall", color = t.color}
	end

	local info = t.info
	if info then
		local roleText = info.name and info.name ~= "" and info.name or "No role"
		if t.corpse then roleText = roleText .. " (dead)" end

		lines[#lines + 1] = {text = roleText, font = "ZB_HaloSmall", color = t.color}

		for _, extra in ipairs(info.extras or {}) do
			lines[#lines + 1] = {text = extra, font = "ZB_HaloSmall", color = t.color}
		end
	end

	return lines
end

hook.Add("HUDPaint", "ZB_PlayerHaloLabels", function()
	local targets = GetFrameTargets()
	if #targets == 0 then return end

	local eye = EyePos()
	local maxDist = cv_distance:GetFloat()
	local fadeStart = maxDist * 0.75
	local labels = {}

	for _, t in ipairs(targets) do
		local pos = LabelPos(t)
		local dist = eye:Distance(pos)
		if dist > maxDist then continue end

		local scr = pos:ToScreen()
		if not scr.visible then continue end

		local alpha = dist > fadeStart and 255 * (1 - (dist - fadeStart) / (maxDist - fadeStart)) or 255
		if t.corpse then alpha = alpha * 0.85 end

		labels[#labels + 1] = {t = t, x = scr.x, y = scr.y, dist = dist, alpha = alpha}
	end

	-- far first, so the closest label ends up on top
	table.sort(labels, function(a, b) return a.dist > b.dist end)

	local avatarSize = math.Round(math.max(ScreenScale(11), 24))
	local gap = math.Round(avatarSize * 0.2)

	for _, lbl in ipairs(labels) do
		local t = lbl.t
		local lines = BuildLines(t)

		local textW, textH = 0, 0
		for _, line in ipairs(lines) do
			surface.SetFont(line.font)
			local w, h = surface.GetTextSize(line.text)
			line.h = h
			textW = math.max(textW, w)
			textH = textH + h
		end

		local avatar = GetAvatar(t, avatarSize)
		local blockW = textW + (avatar and avatarSize + gap or 0)
		local blockH = math.max(textH, avatar and avatarSize or 0)

		local x = math.Round(lbl.x - blockW * 0.5)
		local y = math.Round(lbl.y - blockH)

		if avatar then
			local ay = y + math.Round((blockH - avatarSize) * 0.5)

			surface.SetDrawColor(0, 0, 0, lbl.alpha)
			surface.DrawOutlinedRect(x - 1, ay - 1, avatarSize + 2, avatarSize + 2, 1)

			avatar:SetPos(x, ay)
			avatar:SetAlpha(lbl.alpha)
			avatar:PaintManual()

			x = x + avatarSize + gap
		end

		local ty = y + math.Round((blockH - textH) * 0.5)
		for _, line in ipairs(lines) do
			DrawText(line.text, line.font, x, ty, line.color, lbl.alpha)
			ty = ty + line.h
		end
	end
end)
--//
