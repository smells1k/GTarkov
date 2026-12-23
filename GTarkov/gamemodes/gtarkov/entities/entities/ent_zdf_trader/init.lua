AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

function ENT:Initialize()
    self:SetModel("models/player/group01/male_07.mdl")
    local idle = self:LookupSequence("idle_all_01")
    if idle and idle >= 0 then self:ResetSequence(idle) end
    self.AutomaticFrameAdvance = true
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_NONE)
    self:SetSolid(SOLID_BBOX)
    self:SetUseType(SIMPLE_USE)
    self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then phys:EnableMotion(false) end
end

function ENT:Use(activator)
    if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
    -- открыть то же B-меню: при открытом торговце в нём доступно оружие
    if activator:GetPos():DistToSqr(self:GetPos()) > 180 * 180 then return end
    activator:ConCommand("zdf_trader_menu")
end

function ENT:Think()
    if self._zdfExpire and CurTime() > self._zdfExpire then
        self:Remove()
        return
    end
    -- лёгкая анимация «оживления»
    self:SetPlaybackRate(1)
    self:NextThink(CurTime() + 1)
    return true
end
