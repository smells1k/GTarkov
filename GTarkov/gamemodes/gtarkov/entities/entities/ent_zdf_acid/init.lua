AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

function ENT:Initialize()
    self:SetModel("models/hunter/plates/plate025x025.mdl")
    self:SetNoDraw(false)
    self:SetSolid(SOLID_NONE)
    self:SetNWFloat("ZDF_AcidBorn", CurTime())
    self:SetNWFloat("ZDF_AcidDur", 7.5)
    self._end = CurTime() + 7.5
    self._hurt = CurTime() + 1.4
    self:SetCollisionBounds(Vector(-78, -78, 0), Vector(78, 78, 12))
end

function ENT:Think()
    if CurTime() > self._end then
        self:Remove()
        return
    end
    if CurTime() > self._hurt then
        self._hurt = CurTime() + 0.85
        for _, p in ipairs(ents.FindInSphere(self:GetPos(), 76)) do
            if IsValid(p) and p:IsPlayer() and p:Alive() then
                local E = ZDF and ZDF.Extract
                local bunkerGod = E and E.IsBunkerMap and E.IsBunkerMap() and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool()
                if not bunkerGod then
                    local tr = util.TraceLine({
                        start = self:GetPos() + Vector(0, 0, 8),
                        endpos = p:WorldSpaceCenter(),
                        filter = self,
                        mask = MASK_SOLID,
                    })
                    if not tr.Hit or tr.Entity == p then
                        local maxHp = math.max(1, p:GetMaxHealth() or 100)
                        local dmgVal = (maxHp > 150) and 14 or 5
                        local d = DamageInfo()
                        d:SetDamage(dmgVal)
                        d:SetDamageType(DMG_ACID)
                        d:SetAttacker(IsValid(self._zdfAttacker) and self._zdfAttacker or self)
                        d:SetInflictor(self)
                        p:TakeDamageInfo(d)
                    end
                end
            end
        end
    end
    self:NextThink(CurTime() + 0.2)
    return true
end
