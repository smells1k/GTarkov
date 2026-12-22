include("shared.lua")
function ENT:Initialize() self:SetRenderBounds(Vector(-80,-80,0),Vector(80,80,20)) end
function ENT:DrawTranslucent()
 local warning=CurTime()-self:GetNWFloat("ZDF_AcidBorn")<1.5
 render.SetColorMaterial()
 render.DrawQuadEasy(self:GetPos()+Vector(0,0,2),Vector(0,0,1),145,145,warning and Color(255,150,30,90) or Color(100,210,35,140),0)
 render.DrawWireframeSphere(self:GetPos(),72,16,6,warning and Color(255,190,40) or Color(140,255,65),true)
end
