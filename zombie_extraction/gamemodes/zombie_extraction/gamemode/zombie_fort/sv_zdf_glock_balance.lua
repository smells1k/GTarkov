-- Limit the adjustment to this mode, wave NPCs and the actual CSS Glock bullet.
-- SWEP values and CS:S sandbox remain unchanged.
hook.Add("EntityTakeDamage", "ZDF_CSSGlockWaveBalance", function(target, dmg)
 if not engine or engine.ActiveGamemode() ~= "zombie_extraction" then return end
 if not IsValid(target) or not (target:IsNPC() or target:IsNextBot()) or not target:GetNWBool("ZDF_WaveNPC",false) then return end
 local inf=dmg:GetInflictor()
 if not IsValid(inf) or inf:GetClass()~="weapon_css_glock" or not dmg:IsBulletDamage() then return end
 local att=dmg:GetAttacker()
 if not IsValid(att) or not att:IsPlayer() then return end
 dmg:ScaleDamage(0.84)
end)
