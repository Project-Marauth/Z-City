SWEP.Base = "homigrad_base"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.PrintName = "Combine Sniper Rifle"
SWEP.Author = "Universal Union"
SWEP.Instructions = "A powerful combine semi-automatic sniper rifle. Fires the same pulse ammo, but the force of the bullet is much greater."
SWEP.Category = "Weapons - Sniper Rifles"
SWEP.Slot = 2
SWEP.SlotPos = 10
SWEP.ViewModel = ""
SWEP.WorldModel = "models/w_models/combine_sniper_test_huy.mdl"
SWEP.WepSelectIcon2 = Material("vgui/wep_jack_hmcd_combinesniper")
SWEP.IconOverride = "vgui/wep_jack_hmcd_combinesniper"
SWEP.ScrappersSlot = "Primary"
SWEP.weaponInvCategory = 1
SWEP.Primary.ClipSize = 5
SWEP.Primary.DefaultClip = 5
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "Pulse"
SWEP.Primary.Cone = 0
SWEP.Primary.Damage = 80
SWEP.Primary.Spread = 0
SWEP.Primary.Force = 80
SWEP.Primary.Sound = {"weapons/tfa_hl2r/ar2/ar2_secondary_fire.wav", 120, 90, 100}
SWEP.Primary.Wait = 1.0
SWEP.ShellEject = true
SWEP.MuzzleEffectType = 0
SWEP.CustomShell = "Pulse"
SWEP.HoldType = "rpg"

SWEP.addweight = 20
SWEP.podkid = 0.25

SWEP.ZoomPos = Vector(-22, 0.1, 5.0923)
SWEP.Ergonomics = 0.7
SWEP.WorldPos = Vector(19,-1.1,-5)
SWEP.WorldAng = Angle(0, 0, 0)

SWEP.attPos = Vector(-32.2,-1.3,0.1)
SWEP.attAng = Angle(-90,0,0)

SWEP.DistSound = "weapons/tfa_ins2/m40a1/m40a1_fire.wav"

SWEP.holsteredBone = "ValveBiped.Bip01_Spine2"
SWEP.holsteredPos = Vector(8,8,-3)
SWEP.holsteredAng = Angle(-150, -5, 180)

SWEP.mat = Material("combine_sniper/huyhuy")
SWEP.scopemat = Material("decals/scope.png")
SWEP.perekrestie = Material("decals/perekrestie6.png")
SWEP.sizeperekrestie = 4200

SWEP.localScopePos = Vector(-30,0.1,3.9)
SWEP.scope_blackout = 700
SWEP.rot = 0
SWEP.FOVMin = 10
SWEP.FOVMax = 20
SWEP.perekrestieSize = false
SWEP.blackoutsize = 3100
SWEP.scopedef = true

SWEP.AnimShootMul = 2
SWEP.AnimShootHandMul = 5
SWEP.addSprayMul = 5

SWEP.PenetrationMultiplier = 4
SWEP.DamageMultiplier = 3

SWEP.weight = 5
SWEP.punchmul = 0.6
SWEP.punchspeed = 4

SWEP.dort = true

if CLIENT then
	function SWEP:DrawHUDAdd()
		
	end

	local lfang2 = Angle(0, 30, 0)
	local lfang1 = Angle(0, 30, 0)
	local lfang0 = Angle(-0, -30, 10)
	local vec_zero = Vector(0,0,0)
	local l_finger02 = Angle(-10,0,0)
	function SWEP:AnimHoldPost()
		self:BoneSet("l_finger0", vec_zero, lfang0)
		self:BoneSet("l_finger02", vec_zero, l_finger02)
		self:BoneSet("l_finger1", vec_zero, lfang1)
		self:BoneSet("l_finger2", vec_zero, lfang2)
	end
end

SWEP.LocalMuzzlePos = Vector(31,0,1.2)
SWEP.LocalMuzzleAng = Angle(0,0,0)
SWEP.WeaponEyeAngles = Angle(0,0,0)

SWEP.CanSuicide = false

SWEP.RestPosition = Vector(10, -1, 4)

--local to head
SWEP.RHPos = Vector(3,-10,5)
SWEP.RHAng = Angle(0,-5,90)
--local to rh
SWEP.LHPos = Vector(14,1,-5)
SWEP.LHAng = Angle(-90,-90,-90)

local finger1 = Angle(-15,0,5)
local finger2 = Angle(-15,45,-5)
SWEP.Primary.Wait = 0.1
SWEP.ReloadTime = 4
SWEP.ReloadSoundes = {
	"none",
	"none",
	"none",
	"none",
	"weapons/ar2/ar2_magout.wav",
	"none",
	"none",
	"weapons/ar2/ar2_magin.wav",
	"none",
	"weapons/ar2/ar2_reload_rotate.wav",
	"none",
	"weapons/ar2/ar2_push.wav",
	"none",
	"none",
	"none",
	"none"
}

-- RELOAD ANIM AKM
SWEP.ReloadAnimLH = {
	Vector(0,0,0),
	Vector(0,1,-2),
	Vector(0,2,-2),
	Vector(0,3,-2),
	Vector(0,3,-8),
	Vector(-8,15,-15),
	Vector(-15,20,-25),
	Vector(-13,12,-5),
	Vector(-6,6,-3),
	Vector(-1,5,-1),
	Vector(0,4,-1),
	"fastreload",
	Vector(0,3,-3),
	Vector(0,0,0),
	Vector(0,0,0),
	Vector(0,0,0),
	"reloadend",
	Vector(0,0,0),
}

SWEP.ReloadAnimRH = {
	Vector(0,0,0)
}

SWEP.ReloadAnimLHAng = {
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
}

SWEP.ReloadAnimRHAng = {
	Angle(0,0,0),
}

SWEP.ReloadAnimWepAng = {
	Angle(0,0,0),
	Angle(-25,15,-15),
	Angle(-25,15,-25),
	Angle(-10,15,-25),
	Angle(15,0,-25),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,0),
	Angle(0,0,-5),
	Angle(0,25,-40),
	Angle(0,25,-45),
	Angle(0,25,-25),
	Angle(0,25,-25),
	Angle(0,0,2),
	Angle(0,0,0),
}

-- Inspect Assault

SWEP.InspectAnimWepAng = {
	Angle(0,0,0),
	Angle(4,4,15),
	Angle(10,15,25),
	Angle(10,15,25),
	Angle(10,15,25),
	Angle(-6,-15,-15),
	Angle(1,15,-45),
	Angle(15,25,-55),
	Angle(15,25,-55),
	Angle(15,25,-55),
	Angle(0,0,0),
	Angle(0,0,0)
}

local NET_SCOPE_STATE = "ZCity.CombineSniper.ScopeState"
local SCOPE_SYNC_INTERVAL = 0.05
local SCOPE_STATE_LIFETIME = 0.3
local LOCAL_SCOPE_OFFSET = SWEP.localScopePos

if SERVER then
	util.AddNetworkString(NET_SCOPE_STATE)
end

---Broadcasts the owner's scoped-in state and aim to every player regardless of PVS, so the laser can be drawn into rooms that cannot see the sniper.
---@realm server
function SWEP:ThinkAdd()
	if ( CLIENT ) then return end

	local owner = self:GetOwner()
	local scoped = IsValid(owner) and owner:IsPlayer() and self:IsZoom() == true

	if ( !scoped and !self.combineSniperBroadcasting ) then return end
	if ( scoped and (self.combineSniperNextSync or 0) > CurTime() ) then return end

	self.combineSniperNextSync = CurTime() + SCOPE_SYNC_INTERVAL
	self.combineSniperBroadcasting = scoped

	net.Start(NET_SCOPE_STATE, scoped)
		net.WriteUInt(self:EntIndex(), 13)
		net.WriteBool(scoped)

		if ( scoped ) then
			net.WriteUInt(owner:EntIndex(), 13)
			net.WriteVector(owner:GetShootPos())
			net.WriteAngle(owner:GetAimVector():Angle())
		end
	net.Broadcast()
end

if CLIENT then
	local LASER_MATERIAL = Material("effects/bluelaser1")
	local LASER_HALO_MATERIAL = CreateMaterial("zcity_combinesniper_halo", "UnlitGeneric", {
		["$basetexture"] = "sprites/light_glow03",
		["$additive"] = 1,
		["$vertexcolor"] = 1,
		["$vertexalpha"] = 1,
		["$ignorez"] = 1,
		["$nocull"] = 1,
	})
	local LASER_RED, LASER_GREEN, LASER_BLUE = 0, 100, 255
	local LASER_WIDTH = 1
	local LASER_HALO_SCALE = 4
	local LASER_HALO_PROXY_SIZE = 8
	local LASER_RANGE = 8192
	local LASER_MIN_PIXELS = 2
	local LASER_HALO_MIN_PIXELS = 6
	local LASER_SEGMENTS = 24
	local RENDERED_MUZZLE_MAX_DRIFT_SQR = 64 * 64

	local laserTrace = {}
	local laserTraceResult = {}
	local laserColor = Color(LASER_RED, LASER_GREEN, LASER_BLUE, 255)
	local haloColor = Color(LASER_RED, LASER_GREEN, LASER_BLUE, 255)

	laserTrace.mask = MASK_SHOT
	laserTrace.output = laserTraceResult

	local GLINT_MATERIAL = Material("sprites/light_glow02_add")
	local GLINT_MIN_FACING = 0.8
	local GLINT_SIZE_PER_UNIT = 0.03
	local GLINT_MIN_SIZE = 12
	local GLINT_MAX_SIZE = 512
	local GLINT_PROXY_SIZE = 3

	local glintColor = Color(255, 255, 255, 255)

	---@class combineSniperScopeState
	---@field ownerIndex number Entity index of the player holding the rifle.
	---@field shootPos Vector Owner's eye position as last sent by the server.
	---@field aimAng Angle Owner's aim as last sent by the server.
	---@field expires number Time after which the state is dropped if no update arrived.
	---@field pixelVis table Pixel visibility handles keyed by sprite name and render pass.

	---@type table<number, combineSniperScopeState>
	local scopeStates = {}

	---@type combineSniperScopeState
	local localScopeState = {pixelVis = {}}

	net.Receive(NET_SCOPE_STATE, function()
		local weaponIndex = net.ReadUInt(13)

		if ( !net.ReadBool() ) then
			scopeStates[weaponIndex] = nil

			return
		end

		local state = scopeStates[weaponIndex] or {pixelVis = {}}

		state.ownerIndex = net.ReadUInt(13)
		state.shootPos = net.ReadVector()
		state.aimAng = net.ReadAngle()
		state.expires = CurTime() + SCOPE_STATE_LIFETIME

		scopeStates[weaponIndex] = state
	end)

	---Returns the pixel visibility handle for one sprite of a scope state, kept apart per render pass so the scope render target does not disturb the main view.
	---@realm client
	---@param state combineSniperScopeState
	---@param key string Name of the sprite the handle belongs to.
	---@return pixelvis_handle_t
	local function GetPixelVis(state, key)
		local pass = render.GetRenderTarget() and 2 or 1

		state.pixelVis[key] = state.pixelVis[key] or {}

		local handles = state.pixelVis[key]

		handles[pass] = handles[pass] or util.GetPixelVisibleHandle()

		return handles[pass]
	end

	---Returns how many world units one screen pixel covers at the given distance from the current view.
	---@realm client
	---@param distance number
	---@return number
	local function UnitsPerPixel(distance)
		local view = render.GetViewSetup()

		return 2 * distance * math.tan(math.rad(view.fov * 0.5)) / math.max(view.width, 1)
	end

	---Draws the laser as a strip whose width never drops below a few pixels, so it stays visible from far away and from the side.
	---@realm client
	---@param from Vector
	---@param to Vector
	---@param viewOrigin Vector
	---@param color Color
	local function DrawLaserStrip(from, to, viewOrigin, color)
		render.StartBeam(LASER_SEGMENTS + 1)

		for i = 0, LASER_SEGMENTS do
			local fraction = i / LASER_SEGMENTS
			local point = LerpVector(fraction, from, to)
			local width = math.max(LASER_WIDTH, UnitsPerPixel(point:Distance(viewOrigin)) * LASER_MIN_PIXELS)

			render.AddBeam(point, width, fraction, color)
		end

		render.EndBeam()
	end

	---Returns the muzzle position and angle of a rifle as it is rendered, or nothing when the rifle is not being drawn for this client.
	---@realm client
	---@param weapon Entity
	---@return Vector|nil
	---@return Angle|nil
	local function GetRenderedMuzzle(weapon)
		if ( !IsValid(weapon) or weapon:IsDormant() or !weapon.GetTrace ) then return end
		if ( !weapon.desiredPos or weapon.desiredPos:IsZero() ) then return end

		local _, muzzlePos, muzzleAng = weapon:GetTrace(false, nil, nil, true)

		return muzzlePos, muzzleAng
	end

	---Draws the blue painting laser of the Half-Life 2 Combine sniper, ported from CProtoSniper::LaserOn and CViewRenderBeams::DrawBeamWithHalo: a beam from the target back to the muzzle that fades when viewed down its length, with a light_glow03 halo on the painted point that faces back along the beam.
	---@realm client
	---@param state combineSniperScopeState
	---@param muzzlePos Vector
	---@param muzzleAng Angle
	---@param viewOrigin Vector
	---@param filter table Entities the laser passes through.
	local function DrawLaser(state, muzzlePos, muzzleAng, viewOrigin, filter)
		laserTrace.start = muzzlePos
		laserTrace.endpos = muzzlePos + muzzleAng:Forward() * LASER_RANGE
		laserTrace.filter = filter

		util.TraceLine(laserTrace)

		local target = laserTraceResult.HitPos
		local beamDir = muzzlePos - target

		beamDir:Normalize()

		local toViewer = viewOrigin - target
		local distToLine = (toViewer - beamDir * toViewer:Dot(beamDir)):Length()

		toViewer:Normalize()

		local dot = beamDir:Dot(toViewer)
		local fade = dot < 0 and 0 or dot * 2
		local distThreshold = LASER_WIDTH * 4
		local dotScale = 1

		if ( distToLine < distThreshold ) then
			dotScale = math.Clamp(math.Remap(distToLine, distThreshold, LASER_WIDTH, 1, 0), 0, 1)
		end

		laserColor.r = LASER_RED * dotScale
		laserColor.g = LASER_GREEN * dotScale
		laserColor.b = LASER_BLUE * dotScale

		render.SetMaterial(LASER_MATERIAL)
		DrawLaserStrip(target, muzzlePos, viewOrigin, laserColor)

		if ( !laserTraceResult.Hit or fade <= 0 ) then return end

		local visible = util.PixelVisible(target, LASER_HALO_PROXY_SIZE, GetPixelVis(state, "laserHalo"))

		if ( visible <= 0 ) then return end

		local haloScale = math.Clamp(math.Remap(distToLine, distThreshold, LASER_WIDTH * 0.5, 1, 2), 1, 2) * LASER_HALO_SCALE
		local minHaloScale = UnitsPerPixel(target:Distance(viewOrigin)) * LASER_HALO_MIN_PIXELS * 0.5
		local colorFade = math.Clamp(fade * fade, 0, 1) * visible

		haloScale = math.max(haloScale, minHaloScale)

		haloColor.r = LASER_RED * colorFade
		haloColor.g = LASER_GREEN * colorFade
		haloColor.b = LASER_BLUE * colorFade

		render.SetMaterial(LASER_HALO_MATERIAL)
		render.DrawSprite(target, haloScale * 2, haloScale * 2, haloColor)
	end

	---Draws a scope glint on the lens, visible only to viewers in front of the scope; it keeps a roughly constant on-screen size so it gives a sniper away at any range.
	---@realm client
	---@param state combineSniperScopeState
	---@param muzzlePos Vector
	---@param muzzleAng Angle
	---@param viewOrigin Vector
	---@param seed number Per-rifle offset for the flicker.
	local function DrawGlint(state, muzzlePos, muzzleAng, viewOrigin, seed)
		local scopeOffset = Vector(LOCAL_SCOPE_OFFSET)

		scopeOffset:Rotate(muzzleAng)

		local lensPos = muzzlePos + scopeOffset
		local toViewer = viewOrigin - lensPos
		local distance = toViewer:Length()

		if ( distance <= 0 ) then return end

		local facing = muzzleAng:Forward():Dot(toViewer / distance)

		if ( facing <= GLINT_MIN_FACING ) then return end

		local visible = util.PixelVisible(lensPos, GLINT_PROXY_SIZE, GetPixelVis(state, "glint"))

		if ( visible <= 0 ) then return end

		local strength = ((facing - GLINT_MIN_FACING) / (1 - GLINT_MIN_FACING)) ^ 2
		local flicker = 0.85 + 0.15 * math.sin(CurTime() * 20 + seed)
		local brightness = strength * visible * flicker
		local size = math.Clamp(distance * GLINT_SIZE_PER_UNIT, GLINT_MIN_SIZE, GLINT_MAX_SIZE) * (0.5 + 0.5 * strength)

		glintColor.r = 220 * brightness
		glintColor.g = 235 * brightness
		glintColor.b = 255 * brightness

		render.SetMaterial(GLINT_MATERIAL)
		render.DrawSprite(lensPos, size, size, glintColor)
		render.DrawSprite(lensPos, size * 4, size * 0.25, glintColor)
	end

	---Builds the list of entities the laser of one rifle passes through.
	---@realm client
	---@param weapon Entity
	---@param owner Entity
	---@return table
	local function BuildLaserFilter(weapon, owner)
		local filter = {}

		if ( IsValid(owner) ) then
			filter[#filter + 1] = owner

			if ( IsValid(owner.FakeRagdoll) ) then
				filter[#filter + 1] = owner.FakeRagdoll
			end
		end

		if ( IsValid(weapon) ) then
			filter[#filter + 1] = weapon

			local gun = !weapon:IsDormant() and weapon.GetWeaponEntity and weapon:GetWeaponEntity()

			if ( IsValid(gun) ) then
				filter[#filter + 1] = gun
			end
		end

		return filter
	end

	---Draws the local player's own laser, and their glint when they are not viewing through their own eyes, straight from their input so there is no network delay.
	---@realm client
	---@param viewOrigin Vector
	local function DrawLocalEffects(viewOrigin)
		local ply = LocalPlayer()
		local weapon = ply:GetActiveWeapon()

		if ( !IsValid(weapon) or weapon:GetClass() != "weapon_combinesniper" ) then return end
		if ( !ply:Alive() or weapon.reload or weapon:IsZoom() != true ) then return end

		local muzzlePos, muzzleAng = GetRenderedMuzzle(weapon)

		if ( !muzzlePos or !muzzleAng ) then return end

		DrawLaser(localScopeState, muzzlePos, muzzleAng, viewOrigin, BuildLaserFilter(weapon, ply))

		if ( GetViewEntity() != ply ) then
			DrawGlint(localScopeState, muzzlePos, muzzleAng, viewOrigin, weapon:EntIndex())
		end
	end

	---Draws the laser and glint of every other scoped-in rifle, using the rendered muzzle when the rifle is drawn here and the server's aim when it is not.
	---@realm client
	---@param viewOrigin Vector
	local function DrawRemoteEffects(viewOrigin)
		local now = CurTime()
		local localPlayer = LocalPlayer()

		for weaponIndex, state in pairs(scopeStates) do
			if ( state.expires < now ) then
				scopeStates[weaponIndex] = nil

				continue
			end

			local owner = Entity(state.ownerIndex)

			if ( owner == localPlayer ) then continue end

			local weapon = Entity(weaponIndex)
			local muzzlePos, muzzleAng = GetRenderedMuzzle(weapon)

			if ( !muzzlePos or muzzlePos:DistToSqr(state.shootPos) > RENDERED_MUZZLE_MAX_DRIFT_SQR ) then
				muzzlePos, muzzleAng = state.shootPos, state.aimAng
			end

			DrawLaser(state, muzzlePos, muzzleAng, viewOrigin, BuildLaserFilter(weapon, owner))
			DrawGlint(state, muzzlePos, muzzleAng, viewOrigin, weaponIndex)
		end
	end

	hook.Add("PostDrawTranslucentRenderables", "ZCity.CombineSniper.DrawEffects", function(bDepth, bSkybox)
		if ( bDepth or bSkybox ) then return end

		local viewOrigin = EyePos()

		DrawLocalEffects(viewOrigin)
		DrawRemoteEffects(viewOrigin)
	end)
end
