AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Терминал бункера"
ENT.Category = "Zombie Extraction"
ENT.Spawnable = true
ENT.AdminOnly = true

if SERVER then
    function ENT:Initialize()
        self:SetModel("models/props_combine/combine_interface001.mdl")
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_NONE)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then phys:EnableMotion(false) end
    end

    function ENT:Use(activator)
        if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
        if activator:GetPos():DistToSqr(self:GetPos()) > 200 * 200 then return end
        if ZDF and ZDF.Extract and ZDF.Extract.OpenRaidMenu then
            ZDF.Extract.OpenRaidMenu(activator)
        end
    end
end

if CLIENT then
    function ENT:Draw()
        self:DrawModel()
    end
end
