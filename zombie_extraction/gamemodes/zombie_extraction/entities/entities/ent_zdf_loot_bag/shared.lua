AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Сумка с хабаром"
ENT.Category = "Zombie Extraction"
ENT.Spawnable = false

if SERVER then
    function ENT:Initialize()
        self:SetModel("models/props_c17/BriefCase001a.mdl")
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:SetUseType(SIMPLE_USE)
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then phys:Wake() end
        self._expire = CurTime() + 600
    end

    function ENT:SetBagData(title, grid)
        self._title = title or "Сумка с хабаром"
        self._grid = grid
        self:SetNWString("ZDF_BagTitle", self._title)
    end

    function ENT:Use(activator)
        if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
        if not self._grid or #self._grid.items == 0 then self:Remove(); return end
        if activator:GetPos():DistToSqr(self:GetPos()) > 195 * 195 then return end
        ZDF.Extract.OpenContainer(activator, self, self._title or "СУМКА С ЛУТОМ", self._grid)
    end

    function ENT:OnExtContainerEmpty()
        self:Remove()
    end

    function ENT:Think()
        if self._expire and CurTime() >= self._expire then self:Remove(); return end
        self:NextThink(CurTime() + 5)
        return true
    end
end

if CLIENT then
    function ENT:Draw()
        self:DrawModel()
        local ply = LocalPlayer()
        if not IsValid(ply) or self:GetPos():DistToSqr(ply:GetPos()) > 260 * 260 then return end
        local sc = (self:GetPos() + Vector(0, 0, 18)):ToScreen()
        if sc.visible then
            cam.Start2D()
                draw.SimpleTextOutlined((self:GetNWString("ZDF_BagTitle", "Сумка с лутом")) .. " [E]", "ZDF_Ext_Small", sc.x, sc.y, Color(245, 220, 125), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
            cam.End2D()
        end
    end
end
