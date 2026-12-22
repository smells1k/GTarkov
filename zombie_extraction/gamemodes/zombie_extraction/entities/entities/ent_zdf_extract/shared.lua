AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Точка эвакуации"
ENT.Category = "Zombie Extraction"
ENT.Spawnable = true
ENT.AdminOnly = true

if SERVER then
    function ENT:Initialize()
        self:SetModel("models/props_combine/combine_mine01.mdl")
        self:SetModelScale(1.15, 0)
        self:PhysicsInit(SOLID_NONE)
        self:SetMoveType(MOVETYPE_NONE)
        self:SetSolid(SOLID_NONE)
        self:SetColor(Color(95, 245, 145))
        if self:GetNWString("ZDF_ExtractName", "") == "" then
            self:SetNWString("ZDF_ExtractName", "ТОЧКА ЭВАКУАЦИИ")
        end
    end
end

if CLIENT then
    local flareMat = Material("sprites/light_glow02_add")
    function ENT:Draw()
        self:DrawModel()
        local pos = self:GetPos()
        local pulse = 0.5 + 0.5 * math.sin(CurTime() * 3.5)
        -- Зелёный столб дыма/света (виден издалека в вылазке!)
        render.SetMaterial(flareMat)
        render.DrawSprite(pos + Vector(0, 0, 18), 96 + pulse * 30, 96 + pulse * 30, Color(90, 255, 140, 200))
        render.DrawSprite(pos + Vector(0, 0, 85), 110 + pulse * 20, 240, Color(80, 235, 125, 115))
        render.DrawSprite(pos + Vector(0, 0, 200), 140, 280, Color(70, 220, 110, 55))
        -- Круг зоны на земле
        cam.Start3D2D(pos + Vector(0, 0, 3), Angle(0, 0, 0), 1)
            local r = 140
            surface.SetDrawColor(95, 255, 145, 140 + pulse * 60)
            local segs = 32
            for i = 0, segs - 1 do
                local a1 = math.rad((i / segs) * 360)
                local a2 = math.rad(((i + 1) / segs) * 360)
                surface.DrawLine(math.cos(a1) * r, math.sin(a1) * r, math.cos(a2) * r, math.sin(a2) * r)
            end
        cam.End3D2D()
    end
end
