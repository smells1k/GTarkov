if SERVER then AddCSLuaFile() end
SWEP.PrintName="Медицинская сумка" SWEP.Author="Zombie Defense"
SWEP.Spawnable=false SWEP.AdminOnly=false SWEP.UseHands=true
SWEP.ViewModel="models/weapons/c_slam.mdl" SWEP.WorldModel="models/Items/HealthKit.mdl"
SWEP.Primary.ClipSize=3 SWEP.Primary.DefaultClip=3 SWEP.Primary.Automatic=false SWEP.Primary.Ammo="none"
SWEP.Secondary.ClipSize=-1 SWEP.Secondary.DefaultClip=-1 SWEP.Secondary.Automatic=false SWEP.Secondary.Ammo="none"
function SWEP:Initialize() self:SetHoldType("slam") end
function SWEP:PrimaryAttack()
 if not SERVER then return end
 self:SetNextPrimaryFire(CurTime()+1)
 local p=self:GetOwner();if not IsValid(p) or not p:Alive() or p:GetNWBool("ZDF_Downed") or p:GetNWBool("ZDF_Reviving") then return end
 if self:Clip1()<=0 then p:ChatPrint("[Сумка] Лечения закончились, купите пополнение у ПК.") return end
 local tr=p:GetEyeTrace();local target=tr.Entity
 if not IsValid(target) or not target:IsPlayer() or not target:Alive() or target:GetNWBool("ZDF_Downed") or p:GetPos():DistToSqr(target:GetPos())>120*120 then target=p end
 if target:Health()>=target:GetMaxHealth() then p:ChatPrint("[Сумка] Здоровье полное.") return end
 self:SetClip1(self:Clip1()-1);target:SetHealth(math.min(target:GetMaxHealth(),target:Health()+45));target:EmitSound("items/smallmedkit1.wav")
 p:ChatPrint("[Сумка] Осталось лечений: "..self:Clip1())
end
function SWEP:SecondaryAttack() end
