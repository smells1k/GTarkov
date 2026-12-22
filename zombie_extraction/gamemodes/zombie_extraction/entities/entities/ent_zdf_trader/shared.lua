ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Торговец"
ENT.Spawnable = false
ENT.AdminOnly = true

if CLIENT then
    function ENT:Draw()
        self:DrawModel()
        local pos = self:GetPos() + Vector(0, 0, 84)
        local ang = (EyePos() - pos):Angle()
        ang:RotateAroundAxis(ang:Up(), -90)
        ang:RotateAroundAxis(ang:Forward(), 90)
        cam.Start3D2D(pos, ang, 0.12)
            draw.SimpleTextOutlined(" ТОРГОВЕЦ", "DermaDefaultBold", 0, 0, Color(120, 255, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0))
            draw.SimpleTextOutlined("[E] — магазин оружия", "DermaDefault", 0, 22, Color(230, 240, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0))
        cam.End3D2D()
    end
end
