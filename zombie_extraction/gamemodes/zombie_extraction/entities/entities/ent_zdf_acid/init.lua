AddCSLuaFile("shared.lua");AddCSLuaFile("cl_init.lua");include("shared.lua")
function ENT:Initialize()
 self:SetModel("models/hunter/plates/plate025x025.mdl");self:SetNoDraw(false);self:SetSolid(SOLID_NONE)
 self:SetNWFloat("ZDF_AcidBorn",CurTime());self._end=CurTime()+7;self._hurt=CurTime()+1.5
 self:SetCollisionBounds(Vector(-75,-75,0),Vector(75,75,12))
end
function ENT:Think()
 if CurTime()>self._end then self:Remove() return end
 if CurTime()>self._hurt then
  self._hurt=CurTime()+0.75
  for _,p in ipairs(ents.FindInSphere(self:GetPos(),75)) do
   if p:IsPlayer() and p:Alive() then
    local tr=util.TraceLine({start=self:GetPos()+Vector(0,0,8),endpos=p:WorldSpaceCenter(),filter=self,mask=MASK_SOLID})
    if not tr.Hit or tr.Entity==p then
     local d=DamageInfo();d:SetDamage(8);d:SetDamageType(DMG_ACID);d:SetAttacker(IsValid(self._zdfAttacker) and self._zdfAttacker or self);d:SetInflictor(self);p:TakeDamageInfo(d)
    end
   end
  end
 end
 self:NextThink(CurTime()+0.2);return true
end
