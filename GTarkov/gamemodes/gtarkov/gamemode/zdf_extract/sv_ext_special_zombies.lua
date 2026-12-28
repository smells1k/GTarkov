-- Необычные зомби GTarkov (5 архетипов) + лимиты редких NPC + фикс HP хедкрабов
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

E.SpecialZombies = E.SpecialZombies or {}
local SZ = E.SpecialZombies

local ARCHETYPES = {
    armored = {
        id = "armored",
        cls = "npc_zombine",
        label = "БРОНЕНОСЕЦ",
        hp = 420,
        scale = 1.12,
        color = Color(138, 150, 162),
        rewardMult = 2.8,
        weight = 30,
        maxAlive = 1,
        cooldown = 55,
        dropChance = 0.80,
        bagTitle = "Снаряжение броненосца",
    },
    runner = {
        id = "runner",
        cls = "npc_fastzombie",
        label = "ГОНЧАЯ",
        hp = 105,
        scale = 0.94,
        color = Color(166, 186, 212),
        rewardMult = 1.8,
        weight = 34,
        maxAlive = 2,
        cooldown = 30,
        dropChance = 0.65,
        bagTitle = "Хабар с гончей",
    },
    toxic = {
        id = "toxic",
        cls = "npc_zombie",
        label = "КИСЛОТНИК",
        hp = 195,
        scale = 1.04,
        color = Color(128, 206, 98),
        rewardMult = 2.4,
        weight = 18,
        maxAlive = 1,
        cooldown = 60,
        dropChance = 0.75,
        bagTitle = "Химнабор кислотника",
    },
    screamer = {
        id = "screamer",
        cls = "npc_zombie",
        label = "БАНШИ",
        hp = 165,
        scale = 1.06,
        color = Color(172, 136, 210),
        rewardMult = 2.3,
        weight = 14,
        maxAlive = 1,
        cooldown = 65,
        dropChance = 0.75,
        bagTitle = "Вещи крикуна",
    },
    pyro = {
        id = "pyro",
        cls = "npc_zombine",
        label = "УГОЛЁК",
        hp = 210,
        scale = 1.05,
        color = Color(112, 74, 58),
        rewardMult = 2.6,
        weight = 12,
        maxAlive = 1,
        cooldown = 75,
        dropChance = 0.80,
        bagTitle = "Трофеи уголька",
    },
}

SZ.ARCHETYPES = ARCHETYPES

local RARE_LIMITS = {
    npc_poisonzombie = { maxAlive = 1, cooldown = 95 },
    npc_antlionguard = { maxAlive = 1, cooldown = 180 },
}

local lastSpawnById = {}
local lastRareByCls = {}
local MAX_SPECIAL_ALIVE = 3

function SZ.ResetState()
    lastSpawnById = {}
    lastRareByCls = {}
end

local function countAlive(pred)
    local c = 0
    for _, ent in ipairs(ents.GetAll()) do
        if IsValid(ent) and (ent:IsNPC() or ent:IsNextBot()) and ent:Health() > 0 then
            if pred(ent) then c = c + 1 end
        end
    end
    return c
end

function SZ.CanSpawnRareClass(cls)
    local cfg = RARE_LIMITS[cls]
    if not cfg then return true end
    local now = CurTime()
    if now < (lastRareByCls[cls] or 0) + cfg.cooldown then return false end
    local alive = countAlive(function(e) return string.lower(e:GetClass() or "") == cls end)
    return alive < cfg.maxAlive
end

function SZ.MarkRareClassSpawned(cls)
    if RARE_LIMITS[cls] then
        lastRareByCls[cls] = CurTime()
    end
end

function SZ.PickVariant()
    if E.CV and E.CV.specialZombies and not E.CV.specialZombies:GetBool() then return nil end
    local totalAlive = countAlive(function(e) return e:GetNWString("ZDF_SpecZ", "") ~= "" end)
    if totalAlive >= MAX_SPECIAL_ALIVE then return nil end

    local now = CurTime()
    local cands = {}
    local totalW = 0
    for id, cfg in pairs(ARCHETYPES) do
        if now >= (lastSpawnById[id] or -999) + cfg.cooldown then
            local alive = countAlive(function(e) return e:GetNWString("ZDF_SpecZ", "") == id end)
            if alive < cfg.maxAlive then
                cands[#cands + 1] = cfg
                totalW = totalW + cfg.weight
            end
        end
    end
    if totalW <= 0 or #cands == 0 then return nil end
    local r = math.random() * totalW
    local acc = 0
    for _, cfg in ipairs(cands) do
        acc = acc + cfg.weight
        if r <= acc then return cfg end
    end
    return cands[#cands]
end

local function spawnAcidPool(pos, attacker)
    if not scripted_ents.GetStored("ent_zdf_acid") then return nil end
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 28),
        endpos = pos - Vector(0, 0, 120),
        mask = MASK_SOLID_BRUSHONLY,
    })
    local p = tr.Hit and tr.HitPos or pos
    local acid = ents.Create("ent_zdf_acid")
    if not IsValid(acid) then return nil end
    acid:SetPos(p + Vector(0, 0, 1))
    acid:SetAngles(Angle(0, 0, 0))
    acid._zdfAttacker = attacker
    acid:Spawn()
    acid:Activate()
    return acid
end

function SZ.Apply(npc, cfg)
    if not IsValid(npc) or not cfg then return end
    npc._zdfSpec = cfg.id
    npc:SetNWString("ZDF_SpecZ", cfg.id)
    npc:SetNWString("ZDF_SpecZLabel", cfg.label)
    npc:SetNWInt("ZDF_SpecZMaxHP", math.Round(cfg.hp * math.Clamp(E.CV and E.CV.enemyHP and E.CV.enemyHP:GetFloat() or 1.0, 0.5, 4.0)))
    local hpMult = math.Clamp(E.CV and E.CV.enemyHP and E.CV.enemyHP:GetFloat() or 1.0, 0.5, 4.0)
    local hp = math.Round(cfg.hp * hpMult)
    npc:SetMaxHealth(hp)
    npc:SetHealth(hp)
    if cfg.scale and cfg.scale ~= 1.0 then
        npc:SetModelScale(cfg.scale, 0)
    end
    if cfg.color then
        npc:SetColor(cfg.color)
        npc:SetRenderMode(RENDERMODE_NORMAL)
    end
    npc._zdfNextAbility = CurTime() + math.Rand(4.5, 7.5)
    lastSpawnById[cfg.id] = CurTime()
end

-- Ослабляем чрезмерное HP всех хедкрабов в рейде (включая выпавших из ядовитых зомби)
hook.Add("OnEntityCreated", "ZDF_Ext_HeadcrabBalanceHP", function(ent)
    if not IsValid(ent) then return end
    timer.Simple(0, function()
        if not IsValid(ent) then return end
        if E.IsBunkerMap and E.IsBunkerMap() then return end
        local cls = string.lower(ent:GetClass() or "")
        if cls == "npc_headcrab_fast" then
            ent:SetMaxHealth(18)
            ent:SetHealth(18)
        elseif cls == "npc_headcrab" then
            ent:SetMaxHealth(22)
            ent:SetHealth(22)
        elseif cls == "npc_headcrab_black" or cls == "npc_headcrab_poison" then
            ent:SetMaxHealth(35)
            ent:SetHealth(35)
        end
    end)
end)

-- ============================================================
-- Надёжное определение выстрела в голову у NPC/зомби
-- (npc:LastHitGroup() в Source/GMod часто возвращает 0 или теряется к OnNPCKilled!)
-- ============================================================
local function detectNPCHeadHit(npc, hitgroup, dmg)
    if not IsValid(npc) then return false end
    if hitgroup == HITGROUP_HEAD then return true end
    if dmg and (dmg:IsExplosionDamage() or dmg:IsDamageType(DMG_BURN) or dmg:IsDamageType(DMG_BLAST) or dmg:IsDamageType(DMG_ACID) or dmg:IsDamageType(DMG_FALL)) then
        return false
    end
    local dpos = dmg and dmg:GetDamagePosition() or nil
    if not dpos or dpos == vector_origin then return false end

    -- 1. Проверка дистанции до реальной кости головы
    local boneIdx = npc:LookupBone("ValveBiped.Bip01_Head1") or npc:LookupBone("Bip01_Head1") or npc:LookupBone("head")
    if boneIdx and boneIdx >= 0 then
        local bpos = npc:GetBonePosition(boneIdx)
        if bpos then
            if dpos:DistToSqr(bpos) <= 17 * 17 then return true end
        end
    end

    -- 2. Запасная проверка по высоте хитбокса (у HL2 зомби / хедкраба на голове хитгруп часто = 0)
    local cls = string.lower(npc:GetClass() or "")
    if string.find(cls, "zombie", 1, true) or string.find(cls, "zombine", 1, true) then
        local lo, hi = npc:OBBMins(), npc:OBBMaxs()
        local h = math.max(40, (hi.z or 72) - (lo.z or 0))
        local relZ = dpos.z - (npc:GetPos().z + (lo.z or 0))
        if relZ >= h * 0.72 and relZ <= h * 1.25 then
            return true
        end
    end
    return false
end

function E.IsNPCHeadshot(npc)
    if not IsValid(npc) then return false end
    if npc._zdfLastHitHead ~= nil then
        return npc._zdfLastHitHead == true
    end
    if npc._zdfLastHitGroup == HITGROUP_HEAD then return true end
    return (npc.LastHitGroup and npc:LastHitGroup() == HITGROUP_HEAD) or false
end

hook.Add("ScaleNPCDamage", "ZDF_Ext_TrackNPCHitgroup", function(npc, hitgroup, dmg)
    if not IsValid(npc) then return end
    npc._zdfLastHitGroup = hitgroup
    npc._zdfLastHitHead = detectNPCHeadHit(npc, hitgroup, dmg)
    npc._zdfLastHitTime = CurTime()
end)

-- Урон ПО особым зомби и ОТ особых зомби
hook.Add("EntityTakeDamage", "ZDF_Ext_SpecialZombiesDmg", function(ent, dmg)
    if not IsValid(ent) then return end

    -- Подстраховка трекинга хедшотов, если ScaleNPCDamage не вызывался (часть ARC9/кастомных снарядов)
    if (ent:IsNPC() or ent:IsNextBot()) and (not ent._zdfLastHitTime or (CurTime() - ent._zdfLastHitTime) > 0.05) then
        local hg = ent.LastHitGroup and ent:LastHitGroup() or HITGROUP_GENERIC
        ent._zdfLastHitGroup = hg
        ent._zdfLastHitHead = detectNPCHeadHit(ent, hg, dmg)
        ent._zdfLastHitTime = CurTime()
    end

    -- 1. Игрок атакует особого зомби
    if ent._zdfSpec then
        local spec = ent._zdfSpec
        local isHead = E.IsNPCHeadshot(ent)
        if spec == "armored" then
            if isHead then
                dmg:ScaleDamage(1.6)
                ent:EmitSound("physics/metal/metal_solid_impact_bullet1.wav", 68, math.random(120, 140), 0.7)
            elseif not dmg:IsExplosionDamage() and not dmg:IsDamageType(DMG_BURN) then
                dmg:ScaleDamage(0.45)
                ent:EmitSound("physics/metal/metal_sheet_impact_bullet" .. math.random(1, 2) .. ".wav", 70, math.random(95, 118), 0.85)
                local pos = dmg:GetDamagePosition()
                if pos and pos ~= vector_origin then
                    local ed = EffectData()
                    ed:SetOrigin(pos)
                    ed:SetNormal(-dmg:GetDamageForce():GetNormalized())
                    ed:SetScale(0.75)
                    ed:SetMagnitude(1)
                    util.Effect("MetalSpark", ed, true, true)
                end
            end
        elseif spec == "runner" then
            if isHead or dmg:IsDamageType(DMG_BUCKSHOT) then
                dmg:ScaleDamage(1.25)
            end
        end
        return
    end

    -- 2. Особый зомби атакует игрока
    if ent:IsPlayer() and ent:Alive() then
        local att = dmg:GetAttacker()
        if not IsValid(att) or not att._zdfSpec then return end
        local bunkerGod = E.IsSafeHub and E.IsSafeHub(ent) and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool()
        if bunkerGod then return end
        local spec = att._zdfSpec
        if spec == "runner" then
            -- Гончая бьёт слабее за удар, но с шансом оставляет лёгкое кровотечение
            dmg:ScaleDamage(0.80)
            if math.random() < 0.26 and E.TM and E.TM.HasHealth and E.TM.HasHealth() and ent.TH and ent.TH.bleed then
                local limb = ({ "leftarm", "rightarm", "leftleg", "rightleg" })[math.random(4)]
                if (ent.TH.hp and (ent.TH.hp[limb] or 0) > 0) and (ent.TH.bleed[limb] or 0) == 0 then
                    ent.TH.bleed[limb] = 1
                    if TarkovHealth and TarkovHealth.Sync then TarkovHealth.Sync(ent) end
                    if E.Notify then E.Notify(ent, "Гончая оставила рваную рану — лёгкое кровотечение!", "err") end
                end
            end
        elseif spec == "toxic" then
            if math.random() < 0.55 then
                local pos = ent:GetPos()
                timer.Simple(0.15, function()
                    if IsValid(att) and att:Health() > 0 then
                        spawnAcidPool(pos, att)
                    end
                end)
            end
        end
    end
end)

-- Периодические способности Банши, Кислотника и Уголька
timer.Create("ZDF_Ext_SpecialZombiesThink", 1.0, 0, function()
    if E.IsBunkerMap and E.IsBunkerMap() then return end
    local now = CurTime()
    for _, npc in ipairs(ents.GetAll()) do
        if IsValid(npc) and npc._zdfSpec and npc:Health() > 0 then
            local spec = npc._zdfSpec
            if spec == "pyro" then
                if math.random() < 0.65 then
                    local ed = EffectData()
                    ed:SetOrigin(npc:WorldSpaceCenter() + Vector(math.Rand(-6, 6), math.Rand(-6, 6), math.Rand(0, 12)))
                    ed:SetScale(0.55)
                    ed:SetMagnitude(1)
                    util.Effect("Sparks", ed, true, true)
                end
            elseif spec == "toxic" and now >= (npc._zdfNextAbility or 0) then
                local en = npc:GetEnemy()
                if IsValid(en) and en:IsPlayer() and en:Alive() then
                    local d = npc:GetPos():Distance(en:GetPos())
                    if d > 110 and d < 360 and npc:Visible(en) then
                        npc._zdfNextAbility = now + math.Rand(10.5, 14.5)
                        npc:EmitSound("npc/headcrab_poison/ph_scream" .. math.random(1, 3) .. ".wav", 78, 86, 0.85)
                        spawnAcidPool(en:GetPos(), npc)
                    end
                end
            elseif spec == "screamer" and now >= (npc._zdfNextAbility or 0) then
                local en = npc:GetEnemy()
                if IsValid(en) and en:IsPlayer() and en:Alive() then
                    local d = npc:GetPos():Distance(en:GetPos())
                    if d < 640 and npc:Visible(en) then
                        npc._zdfNextAbility = now + math.Rand(12, 16)
                        local sPos = npc:GetPos()
                        npc:EmitSound("npc/stalker/go_alert2a.wav", 95, 112, 0.9)
                        -- Небольшая контузия ближайшим игрокам в радиусе визга
                        for _, p in ipairs(player.GetAll()) do
                            if IsValid(p) and p:Alive() and p._zdfInHub == false and p:GetPos():DistToSqr(sPos) <= 460 * 460 then
                                p:ViewPunch(Angle(math.Rand(-4, 4), math.Rand(-5, 5), math.Rand(-4, 4)))
                                if E.Notify then E.Notify(p, "Крик Банши! Привлекает ближайших заражённых!", "err") end
                            end
                        end
                        -- Подтягиваем до 2 ближайших обычных зомби
                        local lured = 0
                        for _, other in ipairs(ents.GetAll()) do
                            if lured >= 2 then break end
                            if IsValid(other) and other ~= npc and other:IsNPC() and other:Health() > 0 then
                                local oc = string.lower(other:GetClass() or "")
                                if (oc == "npc_zombie" or oc == "npc_fastzombie" or oc == "npc_zombine") and other:GetPos():DistToSqr(sPos) <= 1300 * 1300 then
                                    if other.SetEnemy then other:SetEnemy(en) end
                                    if other.UpdateEnemyMemory then other:UpdateEnemyMemory(en, en:GetPos()) end
                                    lured = lured + 1
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)

-- Смерть особого зомби: способности при гибели + честный лут БЕЗ завала шприцами!
function SZ.HandleDeath(npc, ply, lootMult)
    if not IsValid(npc) or not npc._zdfSpec then return false end
    local cfg = ARCHETYPES[npc._zdfSpec]
    if not cfg then return false end

    local pos = npc:GetPos()
    local isHs = (E.IsNPCHeadshot and E.IsNPCHeadshot(npc)) or (npc.LastHitGroup and npc:LastHitGroup() == HITGROUP_HEAD) or false

    -- Способности при смерти
    if cfg.id == "toxic" then
        spawnAcidPool(pos, npc)
        npc:EmitSound("npc/headcrab_poison/ph_poisonbite" .. math.random(1, 3) .. ".wav", 80, 82, 0.9)
    elseif cfg.id == "pyro" then
        if isHs then
            npc:EmitSound("buttons/blip1.wav", 75, 130, 0.7)
            if IsValid(ply) and E.Notify then
                E.Notify(ply, "Точный выстрел в голову — Уголёк обезврежен!", "ok")
            end
        else
            -- Телеграфирующий отложенный взрыв (1.25с, легко отбежать, но круто разносит толпу зомби!)
            local bPos = pos + Vector(0, 0, 28)
            sound.Play("npc/scanner/cbot_energyexplosion1.wav", bPos, 80, 145, 0.55)
            timer.Simple(0.35, function() sound.Play("buttons/button17.wav", bPos, 80, 125, 0.75) end)
            timer.Simple(0.75, function() sound.Play("buttons/button17.wav", bPos, 82, 155, 0.85) end)
            timer.Simple(1.25, function()
                local ed = EffectData()
                ed:SetOrigin(bPos)
                util.Effect("Explosion", ed, true, true)
                sound.Play("ambient/explosions/explode_4.wav", bPos, 92, 110, 0.8)
                for _, t in ipairs(ents.FindInSphere(bPos, 155)) do
                    if IsValid(t) then
                        if t:IsPlayer() and t:Alive() then
                            local bunkerGod = E.IsSafeHub and E.IsSafeHub(t) and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool()
                            if not bunkerGod then
                                local maxHp = math.max(1, t:GetMaxHealth() or 100)
                                local dist = math.Clamp(1 - (t:GetPos():Distance(bPos) / 165), 0.2, 1)
                                local dmgVal = math.Round(((maxHp > 150) and 48 or 24) * dist)
                                local di = DamageInfo()
                                di:SetDamage(dmgVal)
                                di:SetDamageType(DMG_BLAST)
                                di:SetAttacker(game.GetWorld())
                                di:SetInflictor(game.GetWorld())
                                t:TakeDamageInfo(di)
                            end
                        elseif (t:IsNPC() or t:IsNextBot()) and t:Health() > 0 then
                            local di = DamageInfo()
                            di:SetDamage(140)
                            di:SetDamageType(DMG_BLAST)
                            di:SetAttacker(IsValid(ply) and ply or game.GetWorld())
                            di:SetInflictor(game.GetWorld())
                            t:TakeDamageInfo(di)
                        end
                    end
                end
            end)
        end
    end

    -- Награда $
    if IsValid(ply) and E.GetProfile then
        local prof = E.GetProfile(ply)
        if prof then
            local rew = math.floor((E.CV and E.CV.killReward and E.CV.killReward:GetInt() or 10) * cfg.rewardMult)
            prof.cash = (prof.cash or 0) + rew
            ply:SetNWInt("ZDF_Cash", prof.cash)
        end
    end

    -- Сбалансированный лут (БЕЗ завала шприцами!)
    if math.random() < math.min(0.90, cfg.dropChance * math.Clamp(lootMult or 1, 0.4, 2.0)) then
        local items = {}
        local ammoPool = { "ammo_9x19", "ammo_545x39", "ammo_556x45", "ammo_762x39", "ammo_12x70", "ammo_45acp", "ammo_762x51" }
        if cfg.id == "armored" then
            items[#items + 1] = G.NewItem(({ "loot_bolts", "loot_wrench", "loot_nuts", "loot_metal_scrap", "loot_car_alt" })[math.random(5)], 1)
            local aid = ammoPool[math.random(#ammoPool)]
            local ad = E.GetDef(aid)
            items[#items + 1] = G.NewItem(aid, ad and math.min(ad.packAmt or 20, 20) or 15)
            if math.random() < 0.24 and E.Atts and E.Atts.BuildLootPool then
                local ap = E.Atts.BuildLootPool(2)
                if #ap > 0 then items[#items + 1] = G.NewItem(ap[math.random(#ap)], 1) end
            end
        elseif cfg.id == "runner" then
            local pool = { "food_cracker", "food_water", "food_choco", "med_bandage", "med_esmarch", "med_analgin" }
            items[#items + 1] = G.NewItem(pool[math.random(#pool)], 1)
            if math.random() < 0.45 then
                local aid = ammoPool[math.random(#ammoPool)]
                local ad = E.GetDef(aid)
                items[#items + 1] = G.NewItem(aid, ad and math.min(ad.packAmt or 18, 16) or 12)
            end
        elseif cfg.id == "toxic" then
            items[#items + 1] = G.NewItem("loot_reagent", 1)
            local pool = { "med_bandage", "med_ai2", "med_analgin", "food_water" }
            items[#items + 1] = G.NewItem(pool[math.random(#pool)], 1)
            -- Антидот — редкий бонус (12%), никаких пачек шприцов!
            if math.random() < 0.12 then
                items[#items + 1] = G.NewItem("med_tg12", 1)
            end
        elseif cfg.id == "screamer" then
            local pool = { "loot_wire", "loot_radio", "loot_pda", "loot_cpu", "loot_battery", "loot_usb", "loot_powerbank" }
            items[#items + 1] = G.NewItem(pool[math.random(#pool)], 1)
            if math.random() < 0.55 then
                items[#items + 1] = G.NewItem(({ "med_analgin", "food_energy", "med_bandage" })[math.random(3)], 1)
            end
        elseif cfg.id == "pyro" then
            local pool = { "loot_fuel", "loot_solvent", "loot_spray", "loot_paint", "loot_bolts", "loot_metal_scrap" }
            items[#items + 1] = G.NewItem(pool[math.random(#pool)], 1)
            local aid = ammoPool[math.random(#ammoPool)]
            local ad = E.GetDef(aid)
            items[#items + 1] = G.NewItem(aid, ad and math.min(ad.packAmt or 20, 20) or 15)
            if math.random() < 0.18 and E.GetDef("ammo_grenade") then
                items[#items + 1] = G.NewItem("ammo_grenade", 1)
            end
        end
        -- Фильтруем только реально существующие ID предметов
        local valid = {}
        for _, it in ipairs(items) do
            if it and E.GetDef(it.id) then valid[#valid + 1] = it end
        end
        if #valid > 0 then
            E.SpawnLootBag(pos, cfg.bagTitle, valid)
        end
    end
    return true
end
