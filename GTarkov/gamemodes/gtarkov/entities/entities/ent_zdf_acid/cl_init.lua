include("shared.lua")

function ENT:Initialize()
    self:SetRenderBounds(Vector(-86, -86, 0), Vector(86, 86, 20))
end

function ENT:DrawTranslucent()
    local born = self:GetNWFloat("ZDF_AcidBorn", CurTime())
    local dur = math.max(2, self:GetNWFloat("ZDF_AcidDur", 7.5))
    local age = CurTime() - born
    local warning = age < 1.4
    local fade = math.Clamp((dur - age) / 1.5, 0, 1)
    local pulse = 0.85 + 0.15 * math.sin(CurTime() * (warning and 9 or 3.2))
    local pos = self:GetPos() + Vector(0, 0, 2)
    local up = Vector(0, 0, 1)

    render.SetColorMaterial()
    if warning then
        render.DrawQuadEasy(pos, up, 148, 148, Color(235, 175, 45, math.floor(75 * pulse)), 0)
        render.DrawQuadEasy(pos + Vector(0, 0, 0.5), up, 152, 152, Color(255, 210, 80, math.floor(42 * pulse)), 0)
    else
        render.DrawQuadEasy(pos, up, 148, 148, Color(92, 196, 48, math.floor(115 * fade * pulse)), 0)
        render.DrawQuadEasy(pos + Vector(0, 0, 0.6), up, 108, 108, Color(148, 240, 72, math.floor(95 * fade)), 0)
    end
end
