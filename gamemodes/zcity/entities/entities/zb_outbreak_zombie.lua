--- A computer-controlled headcrab zombie for Outbreak that walks the navmesh, chases the nearest rebel and claws them at close range.
AddCSLuaFile()

ENT.Base = "base_nextbot"
ENT.Type = "nextbot"
ENT.PrintName = "Outbreak Zombie"
ENT.Spawnable = false
ENT.AdminOnly = true

--- Model the zombie uses.
ENT.MODEL = "models/zombie/classic.mdl"

--- Starting and maximum health.
ENT.HEALTH = 120

--- Walking speed in units per second.
ENT.WALK_SPEED = 95

--- How close a rebel has to be for the zombie to swing at them.
ENT.ATTACK_RANGE = 72

--- Damage of one claw hit.
ENT.ATTACK_DAMAGE = 28

--- Seconds between the start of a swing and the hit landing.
ENT.ATTACK_WINDUP = 0.45

--- Seconds the zombie recovers after a swing.
ENT.ATTACK_RECOVERY = 0.7

--- Seconds before a chase path is recomputed towards the target's new position.
ENT.REPATH_INTERVAL = 0.5

--- How far away the zombie notices rebels.
ENT.SEARCH_RADIUS = 5000

--- Seconds between idle moans.
ENT.MOAN_INTERVAL = 9

--- Squared speed below which the zombie counts as standing still and stops playing its walk animation.
ENT.STILL_SPEED_SQR = 400

function ENT:Initialize()
    self:SetModel(self.MODEL)
    self:SetCollisionBounds(Vector(-13, -13, 0), Vector(13, 13, 72))

    if ( CLIENT ) then return end

    self:SetHealth(self.HEALTH)
    self:SetMaxHealth(self.HEALTH)

    self.loco:SetStepHeight(18)
    self.loco:SetJumpHeight(48)
    self.loco:SetDeathDropHeight(400)
    self.loco:SetAcceleration(400)
    self.loco:SetDeceleration(600)

    self.nextMoan = CurTime() + math.Rand(1, self.MOAN_INTERVAL)
end

--- Returns whether a player is a living rebel the zombie may go after.
---@realm server
---@param ply Player
---@return boolean
function ENT:IsValidTarget(ply)
    if ( !IsValid(ply) or !ply:IsPlayer() or !ply:Alive() ) then return false end

    local mode = zb.modes and zb.modes.outbreak

    return ply:Team() == (mode and mode.TEAM_REBELS or 0)
end

--- Returns the nearest living rebel within the search radius, or nil.
---@realm server
---@return Player|nil
function ENT:FindTarget()
    local best, bestDist = nil, self.SEARCH_RADIUS * self.SEARCH_RADIUS
    local pos = self:GetPos()

    for _, ply in player.Iterator() do
        if ( !self:IsValidTarget(ply) ) then continue end

        local dist = pos:DistToSqr(ply:GetPos())

        if ( dist < bestDist ) then
            best, bestDist = ply, dist
        end
    end

    return best
end

--- Moans now and then so rebels can hear zombies coming.
---@realm server
function ENT:Moan()
    if ( CurTime() < self.nextMoan ) then return end

    self.nextMoan = CurTime() + self.MOAN_INTERVAL + math.Rand(0, 4)
    self:EmitSound("Zombie.Idle")
end

--- Swings at a rebel in range and damages them if they are still close when the claw lands.
---@realm server
---@param target Player
function ENT:Attack(target)
    self.loco:FaceTowards(target:GetPos())
    self:StartActivity(ACT_MELEE_ATTACK1)
    self:EmitSound("Zombie.Attack")

    coroutine.wait(self.ATTACK_WINDUP)

    if ( self:IsValidTarget(target) and self:GetPos():DistToSqr(target:GetPos()) <= (self.ATTACK_RANGE * 1.3) ^ 2 ) then
        local dmg = DamageInfo()
        dmg:SetDamage(self.ATTACK_DAMAGE)
        dmg:SetDamageType(DMG_SLASH)
        dmg:SetAttacker(self)
        dmg:SetInflictor(self)
        dmg:SetDamagePosition(target:WorldSpaceCenter())
        dmg:SetDamageForce((target:GetPos() - self:GetPos()):GetNormalized() * 4000)

        target:TakeDamageInfo(dmg)
        self:EmitSound("Zombie.AttackHit")
    else
        self:EmitSound("Zombie.AttackMiss")
    end

    coroutine.wait(self.ATTACK_RECOVERY)
end

--- Plays the walk animation while the zombie is moving and the idle one while it waits, for example below a ledge it cannot climb.
---@realm server
function ENT:UpdateMovementActivity()
    local activity = self.loco:GetVelocity():Length2DSqr() > self.STILL_SPEED_SQR and ACT_WALK or ACT_IDLE

    if ( self:GetActivity() != activity ) then
        self:StartActivity(activity)
    end
end

--- Follows a navmesh path towards a rebel, recomputing it as they move, until the zombie is close enough to swing.
---@realm server
---@param target Player
function ENT:ChaseTarget(target)
    local path = Path("Follow")
    path:SetMinLookAheadDistance(300)
    path:SetGoalTolerance(24)
    path:Compute(self, target:GetPos())

    if ( !path:IsValid() ) then
        coroutine.wait(1)

        return
    end

    self:StartActivity(ACT_WALK)
    self.loco:SetDesiredSpeed(self.WALK_SPEED)

    while ( path:IsValid() and self:IsValidTarget(target) ) do
        self:Moan()

        if ( self:GetPos():DistToSqr(target:GetPos()) <= self.ATTACK_RANGE * self.ATTACK_RANGE ) then
            self:Attack(target)

            return
        end

        if ( path:GetAge() > self.REPATH_INTERVAL ) then
            path:Compute(self, target:GetPos())
        end

        path:Update(self)
        self:UpdateMovementActivity()

        if ( self.loco:IsStuck() ) then
            self:HandleStuck()

            return
        end

        coroutine.yield()
    end
end

--- Hunts rebels for as long as the zombie exists, idling while there is nobody to chase.
---@realm server
function ENT:RunBehaviour()
    while ( true ) do
        local target = self:FindTarget()

        if ( target ) then
            self:ChaseTarget(target)
        else
            self:StartActivity(ACT_IDLE)
            self:Moan()
            coroutine.wait(1)
        end

        coroutine.yield()
    end
end

--- Plays a pain sound now and then when hurt.
---@realm server
---@param dmginfo CTakeDamageInfo
function ENT:OnInjured(dmginfo)
    if ( math.random(3) == 1 ) then
        self:EmitSound("Zombie.Pain")
    end
end

--- Drops a ragdoll and reports the kill like any other NPC death.
---@realm server
---@param dmginfo CTakeDamageInfo
function ENT:OnKilled(dmginfo)
    hook.Run("OnNPCKilled", self, dmginfo:GetAttacker(), dmginfo:GetInflictor())

    self:EmitSound("Zombie.Die")
    self:BecomeRagdoll(dmginfo)
end
