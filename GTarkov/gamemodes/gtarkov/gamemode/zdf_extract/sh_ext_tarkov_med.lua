-- =========================================================
-- GTarkov: Мост к Tarkov Health System (3821461534)
-- и Tarkov Consumables (3857452012).
-- Чужие файлы/код НЕ копируются: всё работает поверх
-- смонтированных аддонов Workshop с мягким откатом на
-- встроенную систему HP/еды/воды при их отсутствии.
-- =========================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
E.TM = E.TM or {}
local TM = E.TM

local PART_RU = {
    head    = "Голова",
    thorax  = "Грудь",
    stomach = "Живот",
    larm    = "Левая рука",
    rarm    = "Правая рука",
    lleg    = "Левая нога",
    rleg    = "Правая нога",
}
TM.PART_RU = PART_RU

local PART_ORDER = { "head", "thorax", "stomach", "larm", "rarm", "lleg", "rleg" }
TM.PART_ORDER = PART_ORDER

function TM.HasHealth()
    return TarkovHealth ~= nil and TarkovHealth.Enabled ~= nil and TarkovHealth.Enabled()
end

function TM.HasSurvival()
    return TM.HasHealth() and TarkovHealth.SurvivalOn ~= nil and TarkovHealth.SurvivalOn()
end

function TM.HasSupplies()
    return TarkovSupplies ~= nil and TarkovSupplies.Enabled ~= nil and TarkovSupplies.Enabled()
end

function TM.CanAnim()
    return SERVER and TM.HasSupplies() and TarkovSupplies.StartUse ~= nil and istable(TarkovSupplies.Meds)
end

-- Поиск предмета по UID во всех контейнерах игрока (включая вложенные кейсы)
local function findItemDeep(prof, uid, allowStash)
    if not prof or not uid then return nil, nil, nil end
    local order = allowStash and { "pouch", "pockets", "rig", "backpack", "stash" } or { "pouch", "pockets", "rig", "backpack" }
    for _, gn in ipairs(order) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.uid == uid then return it, g, gn end
                if it.inner and it.inner.items then
                    for _, cit in ipairs(it.inner.items) do
                        if cit.uid == uid then return cit, it.inner, "case:" .. it.uid end
                    end
                end
            end
        end
    end
    return nil, nil, nil
end

if SERVER then
    local hooksInstalled = false

    -- Единый список ConVar TarkovHealth, которыми может управлять админ из меню gtarkov_set
    TM.ALLOWED_TH_CVARS = {
        tarkov_health_real_hp        = true,
        tarkov_health_bleeding       = true,
        tarkov_health_fractures      = true,
        tarkov_health_survival       = true,
        tarkov_health_fall_damage    = true,
        tarkov_health_sprint_damage  = true,
    }

    -- Возвращает текущий множитель переносимого веса от стимуляторов TH (M.U.L.E. +0.50, Obdolbos 2 +0.45, 2A2 +0.15)
    function TM.GetWeightBonus(ply)
        if not IsValid(ply) or not ply.TH then return 0 end
        return math.max(tonumber(ply.TH.weightBonus) or 0, -0.9)
    end

    -- Держим настройки TarkovHealth синхронно с gtarkov:
    -- 1) tarkov_health_armor = 0 (бронеплиты 2–6 кл. полностью контролирует ZDF_Ext_ArmorProtect!)
    -- 2) пороги перевеса overweight/crit = наши E.CV.weightSoft / E.CV.weightMax
    function TM.SyncTHConVars()
        if not TM.HasHealth() then return end
        local cvArm = GetConVar("tarkov_health_armor")
        if cvArm and cvArm:GetBool() then
            RunConsoleCommand("tarkov_health_armor", "0")
        end
        if E.CV and E.CV.weightSoft and E.CV.weightMax then
            local wantSoft = math.max(5, math.Round(E.CV.weightSoft:GetFloat()))
            local wantMax  = math.max(wantSoft + 1, math.Round(E.CV.weightMax:GetFloat()))
            local cvOver = GetConVar("tarkov_health_overweight_kg")
            local cvCrit = GetConVar("tarkov_health_overweight_crit_kg")
            if cvOver and math.abs(cvOver:GetFloat() - wantSoft) > 0.4 then
                RunConsoleCommand("tarkov_health_overweight_kg", tostring(wantSoft))
            end
            if cvCrit and math.abs(cvCrit:GetFloat() - wantMax) > 0.4 then
                RunConsoleCommand("tarkov_health_overweight_crit_kg", tostring(wantMax))
            end
        end
    end

    -- Поиск лучшего подходящего расходника для чат-команд (!bandage, !tourniquet, !splint, !surgery, !painkiller, !medkit)
    local function findBestMedForTreatKind(ply, prof, kind, part)
        if not prof or not TM.CanAnim() then return nil end
        local TSU = TarkovSupplies
        local best = nil
        local function consider(it, gn)
            if not it or not it.id then return end
            local d = E.GetDef and E.GetDef(it.id)
            if not d or not d.tsuId then return end
            local m = TSU.Meds and TSU.Meds[d.tsuId]
            if not m then return end
            local okKind = false
            if kind == "painkiller" then
                okKind = (m.kind == "drug" and (m.pk ~= nil or d.tsuId == "med_analgin" or d.tsuId == "med_ibuprofen" or d.tsuId == "med_augmentin" or d.tsuId == "med_goldstar" or d.tsuId == "med_vaseline" or d.tsuId == "med_morphine" or d.tsuId == "med_propital" or d.tsuId == "med_adrenaline" or d.tsuId == "med_l1"))
            else
                okKind = (m.kind == kind)
            end
            if not okKind then return end
            if not TSU.CanUse(ply, m, part) then return end
            -- Отдаём приоритет быстрым/простым средствам с меньшим остатком (чтобы не тратить Grizzly на царапину)
            local score = (m.time or 5) + ((m.pool or 0) * 0.002)
            if not best or score < best.score then
                best = { it = it, d = d, gName = gn, score = score }
            end
        end
        local containers = { "pockets", "rig", "backpack", "pouch" }
        for _, gn in ipairs(containers) do
            local g = prof[gn]
            if g and g.items then
                for _, it in ipairs(g.items) do
                    consider(it, gn)
                    if it.inner and it.inner.items then
                        for _, cit in ipairs(it.inner.items) do
                            consider(cit, "case:" .. it.uid)
                        end
                    end
                end
            end
        end
        return best
    end

    local KIND_RU = {
        bandage    = "бинт",
        tourniquet = "жгут / гемостатик",
        splint     = "шину",
        surgery    = "хирургический набор (CMS/Surv12)",
        painkiller = "обезболивающее",
        medkit     = "аптечку",
    }

    -- Переопределяем вес и чат-команды лечения для TarkovHealth: всё идёт строго из нашего инвентаря!
    function TM.InstallHooks()
        if TarkovHealth and not TarkovHealth._zdfWeightPatched then
            local origWeight = TarkovHealth.CarriedWeight
            TarkovHealth._zdfWeightPatched = true
            TarkovHealth.CarriedWeight = function(ply)
                if not IsValid(ply) then return nil end
                if ply.TH_WTest then return ply.TH_WTest end
                local prof = E.Profiles and E.Profiles[ply]
                if prof and E.Grid and E.Grid.CalcProfileWeight then
                    return E.Grid.CalcProfileWeight(prof)
                end
                if origWeight then return origWeight(ply) end
                return nil
            end
        end
        if TarkovHealth and not TM._treatCmdPatched then
            TM._treatCmdPatched = true
            local prevCmds = concommand.GetTable()
            local origTreat = prevCmds and prevCmds["tarkov_health_treat"]
            concommand.Add("tarkov_health_treat", function(ply, cmd, args, argStr)
                if not IsValid(ply) or not ply:Alive() then return end
                local kind = string.lower(args[1] or "")
                local part = string.lower(table.concat(args, "", 2))
                if part == "" then part = nil end
                if kind == "cancel" then
                    if TarkovSupplies and TarkovSupplies.CancelMedUse and ply.TSU_Using then
                        TarkovSupplies.CancelMedUse(ply)
                        return
                    end
                    if origTreat then origTreat(ply, cmd, args, argStr) end
                    return
                end
                -- Если TarkovSupplies активен, все !bandage / !medkit / !splint / !surgery / !painkiller
                -- честно берут предметы ТОЛЬКО из инвентаря gtarkov!
                if TM.CanAnim() and KIND_RU[kind] then
                    local prof = E.Profiles and E.Profiles[ply]
                    local found = findBestMedForTreatKind(ply, prof, kind, part)
                    if not found then
                        if E.Notify then E.Notify(ply, "В инвентаре нет подходящего предмета: " .. KIND_RU[kind] .. " (или лечить нечего).", "err") end
                        return
                    end
                    local g = E.GetGridFor and E.GetGridFor(ply, found.gName)
                    TM.UseItem(ply, found.gName, found.it.uid, found.it, found.d, g, part)
                    return
                end
                if origTreat then origTreat(ply, cmd, args, argStr) end
            end)
        end
        TM.SyncTHConVars()
        if not hooksInstalled then
            hooksInstalled = true
            -- Единая синхронизация e/h, брони, порогов перевеса, godmode и полного лечения в бункере
            timer.Create("ZDF_Ext_THSurvSync", 0.5, 0, function()
                if not TM.HasHealth() then return end
                TM.SyncTHConVars()
                local survOn = TM.HasSurvival()
                local inBunker = E.IsBunkerMap and E.IsBunkerMap() or false
                local bunkerGod = inBunker and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool() or false
                local now = CurTime()
                local sprintDmgCV = GetConVar("tarkov_health_sprint_damage")
                local sprintDmgOn = (not sprintDmgCV) or sprintDmgCV:GetBool()
                for _, ply in ipairs(player.GetAll()) do
                    if not IsValid(ply) or not ply:Alive() then continue end
                    if bunkerGod then
                        if not ply:HasGodMode() then ply:GodEnable() end
                        ply._zdfBunkerGodSet = true
                    elseif ply._zdfBunkerGodSet then
                        ply:GodDisable()
                        ply._zdfBunkerGodSet = false
                    end
                    local prof = E.Profiles and E.Profiles[ply]
                    if not prof then continue end
                    if bunkerGod then
                        -- GodMode в бункере/меню защищает от НОВОГО урона, но НЕ лечит автоматически
                        -- ранения, выбитые конечности, кровотечения и переломы, вынесенные из рейда!
                        if survOn then
                            local en = TarkovHealth.GetEnergy and TarkovHealth.GetEnergy(ply)
                            local hy = TarkovHealth.GetHydration and TarkovHealth.GetHydration(ply)
                            if en and prof.hunger then prof.hunger = math.Clamp(tonumber(prof.hunger) or en, 0, 100) end
                            if hy and prof.water then prof.water = math.Clamp(tonumber(prof.water) or hy, 0, 100) end
                            if math.abs((en or 100) - (prof.hunger or 100)) > 0.6 or math.abs((hy or 100) - (prof.water or 100)) > 0.6 then
                                TarkovHealth.SetSurvival(ply, prof.hunger or 100, prof.water or 100)
                            end
                        end
                    else
                        if survOn then
                            local en = TarkovHealth.GetEnergy and TarkovHealth.GetEnergy(ply)
                            local hy = TarkovHealth.GetHydration and TarkovHealth.GetHydration(ply)
                            if en then prof.hunger = math.Clamp(en, 0, 100) end
                            if hy then prof.water = math.Clamp(hy, 0, 100) end
                        end
                        -- Предупреждаем игрока, если он бежит на обезболивающем с выбитыми/сломанными ногами (чтобы не умер "внезапно")
                        local st = ply.TH
                        if sprintDmgOn and st and st.hp and st.cond and (st.pkEnd or 0) > now and ply:KeyDown(IN_SPEED) and ply:IsOnGround() and ply:GetVelocity():Length2D() > 180 then
                            local badLeg = (st.hp.lleg or 1) <= 0 or (st.hp.rleg or 1) <= 0
                                or bit.band(st.cond.lleg or 0, TarkovHealth.C_FRACTURE or 4) ~= 0
                                or bit.band(st.cond.rleg or 0, TarkovHealth.C_FRACTURE or 4) ~= 0
                            if badLeg and now >= (ply._zdfLegSprintWarn or 0) then
                                ply._zdfLegSprintWarn = now + 4.0
                                if E.Notify then E.Notify(ply, "Бег на выбитых/сломанных ногах добивает вас! Остановитесь или зашейте ноги!", "err") end
                            end
                        end
                    end
                    ply:SetNWFloat("ZDF_Hunger", prof.hunger or 100)
                    ply:SetNWFloat("ZDF_Water", prof.water or 100)
                end
            end)
        end
    end

    -- Защита от неадекватного урона от касания/прыжка на сундуки, мелких падений и глитч-краша (DMG_CRUSH / DMG_FALL)
    hook.Add("EntityTakeDamage", "ZDF_Ext_FallAndCrushGuard", function(ent, dmg)
        if not IsValid(ent) or not ent:IsPlayer() or not ent:Alive() then return end
        local inBunker = E.IsBunkerMap and E.IsBunkerMap() or false
        if inBunker and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool() then
            return true
        end
        local att = dmg:GetAttacker()
        local inf = dmg:GetInflictor()
        -- Блокируем глитч-урон DMG_CRUSH от сундуков лута, сумок, предметов и медленных/статичных пропов
        if dmg:IsDamageType(DMG_CRUSH) then
            local aCls = IsValid(att) and string.lower(att:GetClass() or "") or ""
            local iCls = IsValid(inf) and string.lower(inf:GetClass() or "") or ""
            local isLootObj = string.find(aCls, "loot", 1, true) or string.find(iCls, "loot", 1, true)
                or string.find(aCls, "zdf_world_item", 1, true) or string.find(iCls, "zdf_world_item", 1, true)
                or string.find(aCls, "chest", 1, true) or string.find(iCls, "chest", 1, true)
            if isLootObj then return true end
            local isVeh = (IsValid(att) and att:IsVehicle()) or (IsValid(inf) and inf:IsVehicle())
            if not isVeh then
                local srcEnt = IsValid(inf) and inf or att
                local spd = (IsValid(srcEnt) and srcEnt:GetVelocity()) and srcEnt:GetVelocity():Length() or 0
                if spd < 260 then return true end
            end
        end
        -- Мягкая калибровка DMG_FALL: спрыгивание с ящика/уступа не должно ломать обе ноги и выбивать руки
        if dmg:IsDamageType(DMG_FALL) then
            local raw = dmg:GetDamage()
            if raw <= 8 or (ent.TH_FallFrac and ent.TH_FallFrac < 0.08) then
                ent.TH_FallFrac = nil
                return true
            end
            if raw < 65 then
                dmg:SetDamage(raw * 0.55)
                if ent.TH_FallFrac and ent.TH_FallFrac < 0.28 then
                    ent.TH_FallFrac = ent.TH_FallFrac * 0.55
                end
            end
        end
    end)

    hook.Add("InitPostEntity", "ZDF_Ext_TMHooks", function() timer.Simple(0.2, TM.InstallHooks) end)
    hook.Add("OnReloaded", "ZDF_Ext_TMHooks", function() timer.Simple(0.2, TM.InstallHooks) end)
    timer.Simple(0.2, TM.InstallHooks)

    -- Защита от ваншота ядовитым хедкрабом (npc_headcrab_black / npc_headcrab_poison / DMG_POISON)
    -- с аутентичным восстановлением здоровья как в Half-Life 2:
    -- 1) Первый укус наносит 10 постоянного урона (в масштабе maxHP) и роняет здоровье до 1 HP (не убивая мгновенно).
    -- 2) После короткой паузы (4 с) временный яд отходит и за 16 с здоровье само восстанавливается
    --    обратно к (было - 10) по живым частям тела (выбитые в 0 конечности НЕ воскресают).
    -- 3) Любой реальный урон на 1 HP (взрыв/пуля/удар/кровоток) добивает игрока.
    -- 4) Повторный укус отнимает ещё 10 от пула восстановления и сдвигает таймер; при исчерпании пула — убивает.
    -- 5) Антидот (xTG-12 / Перфторан) блокирует укус и мгновенно снимает уже действующий яд.
    local POISON_PERM_DMG = 10
    local POISON_PAUSE_SEC = 4.0
    local POISON_REC_SEC = 16.0
    local POISON_TOTAL_SEC = POISON_PAUSE_SEC + POISON_REC_SEC

    local function clearPoisonRec(ply)
        if IsValid(ply) then
            ply._zdfPoisonRec = nil
        end
    end

    local function restorePoisonPool(ply, st, pool)
        if not IsValid(ply) or not st or not st.hp or not pool then return end
        for _, p in ipairs(PART_ORDER) do
            local add = pool[p] or 0
            local cur = st.hp[p] or 0
            if add > 0 and cur > 0.001 then
                local capMax = (st.max and st.max[p] or cur + add) * ((st.cap and st.cap[p]) or 1)
                st.hp[p] = math.min(capMax, cur + add)
            end
        end
        if TarkovHealth and TarkovHealth.Sync then TarkovHealth.Sync(ply) end
    end

    local function isPoisonHeadcrabHit(dmg)
        if not dmg then return false end
        local att = dmg:GetAttacker()
        local inf = dmg:GetInflictor()
        local aCls = IsValid(att) and string.lower(att:GetClass() or "") or ""
        local iCls = IsValid(inf) and string.lower(inf:GetClass() or "") or ""
        if string.find(aCls, "headcrab_black", 1, true) or string.find(aCls, "headcrab_poison", 1, true)
            or string.find(iCls, "headcrab_black", 1, true) or string.find(iCls, "headcrab_poison", 1, true) then
            return true
        end
        if dmg:IsDamageType(DMG_POISON) and (string.find(aCls, "headcrab", 1, true) or string.find(aCls, "poisonzombie", 1, true)) then
            return true
        end
        return false
    end

    hook.Add("PlayerDeath", "ZDF_Ext_PoisonRecClearDeath", clearPoisonRec)
    hook.Add("PlayerSpawn", "ZDF_Ext_PoisonRecClearSpawn", clearPoisonRec)

    timer.Create("ZDF_Ext_PoisonRecTick", 0.5, 0, function()
        if not TM.HasHealth() then return end
        local inBunker = E.IsBunkerMap and E.IsBunkerMap() or false
        local bunkerGod = inBunker and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool() or false
        local now = CurTime()
        for _, ply in ipairs(player.GetAll()) do
            local rec = ply._zdfPoisonRec
            if rec then
                local st = ply.TH
                if bunkerGod or not ply:Alive() or not st or st.dead or not st.hp then
                    ply._zdfPoisonRec = nil
                elseif st.antidote then
                    -- Антидот мгновенно снимает яд и возвращает оставшийся пул восстановления
                    restorePoisonPool(ply, st, rec.pool)
                    st.poisonEnd = 0
                    st.poisonDebt = nil
                    ply._zdfPoisonRec = nil
                    if E.Notify then
                        E.Notify(ply, "Антидот нейтрализовал яд — здоровье восстановлено!", "ok")
                    end
                elseif now >= rec.startAt then
                    local dt = math.min(1.5, math.max(0.05, now - (rec.lastTick or now)))
                    rec.lastTick = now
                    local remDur = math.max(0.05, rec.endAt - now)
                    local frac = (now >= rec.endAt) and 1 or math.Clamp(dt / remDur, 0, 1)
                    local remTotal = 0
                    local changed = false
                    for _, p in ipairs(PART_ORDER) do
                        local left = rec.pool[p] or 0
                        local cur = st.hp[p] or 0
                        if left > 0.001 then
                            if cur <= 0.001 then
                                -- Конечность была выбита в 0 — не воскрешаем её регеном яда
                                rec.pool[p] = 0
                            else
                                local add = (frac >= 1) and left or (left * frac)
                                local capMax = (st.max and st.max[p] or cur + add) * ((st.cap and st.cap[p]) or 1)
                                local nextHP = math.min(capMax, cur + add)
                                if nextHP ~= cur then
                                    st.hp[p] = nextHP
                                    changed = true
                                end
                                local newLeft = left - add
                                if newLeft <= 0.001 then newLeft = 0 end
                                rec.pool[p] = newLeft
                                remTotal = remTotal + newLeft
                            end
                        end
                    end
                    if changed and TarkovHealth and TarkovHealth.Sync then
                        TarkovHealth.Sync(ply)
                    end
                    if now >= rec.endAt or remTotal <= 0.05 then
                        ply._zdfPoisonRec = nil
                        if (st.poisonEnd or 0) > now then st.poisonEnd = 0 end
                    end
                else
                    rec.lastTick = now
                end
            end
        end
    end)

    hook.Add("EntityTakeDamage", "ZDF_Ext_PoisonHeadcrabGuard", function(ent, dmg)
        if not IsValid(ent) or not ent:IsPlayer() or not ent:Alive() then return end
        local inBunker = E.IsBunkerMap and E.IsBunkerMap() or false
        if inBunker and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool() then return end
        if not isPoisonHeadcrabHit(dmg) then return end

        local st = ent.TH
        -- Антидот (xTG-12 / Перфторан) полностью блокирует ядовитый укус
        if st and st.antidote then
            return true
        end

        -- Повторный тик того же прыжка в пределах 0.45 с игнорируем
        local now = CurTime()
        if now < (ent._zdfPoisonFeedback or 0) then
            return true
        end
        ent._zdfPoisonFeedback = now + 0.45
        ent:ViewPunch(Angle(-5.5, math.Rand(-3, 3), math.Rand(-2, 2)))
        ent:EmitSound("npc/headcrab_poison/ph_poisonbite1.wav", 70, math.random(96, 104), 0.85)

        if TM.HasHealth() and st and st.hp then
            -- Всегда считаем 10 постоянного урона как 10% от maxHP (44 из 440 HP),
            -- независимо от tarkov_health_real_hp (0 или 1).
            local scale = (st.total or 440) / 100
            local permTH = POISON_PERM_DMG * scale
            local oldRec = ent._zdfPoisonRec
            local oldPool = (oldRec and oldRec.pool) or nil

            -- Единый расчёт для первого и повторного укуса:
            -- учитываем текущее HP + ещё не отыгравший пул восстановления по живым частям тела
            local living = {}
            local effHP = {}
            local effTotal = 0
            for _, p in ipairs(PART_ORDER) do
                local cur = st.hp[p] or 0
                if cur > 0.001 then
                    local ep = cur + (oldPool and oldPool[p] or 0)
                    living[#living + 1] = p
                    effHP[p] = ep
                    effTotal = effTotal + ep
                end
            end

            -- Повторный укус, когда постоянного запаса здоровья уже не осталось — добивает
            if oldPool and effTotal <= permTH + 1.0 then
                ent._zdfPoisonRec = nil
                st.poisonDebt = nil
                st.poisonEnd = 0
                st.hp.head = 0
                st.hp.thorax = 0
                st.dead = true
                dmg:SetDamage(math.max(50, ent:Health() + 50))
                return
            end

            -- Опускаем живые части до ~1 HP и откладываем (effTotal - permTH - floor) в пул восстановления
            local floors = { head = 0.2, thorax = 0.3, stomach = 0.1, larm = 0.1, rarm = 0.1, lleg = 0.1, rleg = 0.1 }
            local pool = {}
            local totalPool = 0
            if effTotal > 1.0 then
                local afterPermTotal = math.max(1.0, effTotal - permTH)
                local permRatio = afterPermTotal / effTotal
                for _, p in ipairs(living) do
                    local cur = st.hp[p] or 0
                    local afterPerm = effHP[p] * permRatio
                    local floorVal = math.min(cur, math.min(afterPerm, floors[p] or 0.1))
                    st.hp[p] = floorVal
                    local pPool = math.max(0, afterPerm - floorVal)
                    pool[p] = pPool
                    totalPool = totalPool + pPool
                end
            end

            if totalPool > 0.05 then
                ent._zdfPoisonRec = {
                    pool = pool,
                    startAt = now + POISON_PAUSE_SEC,
                    endAt = now + POISON_TOTAL_SEC,
                    lastTick = now,
                }
            else
                ent._zdfPoisonRec = nil
            end

            st.dead = false
            st.poisonDebt = nil
            st.poisonEnd = now + POISON_TOTAL_SEC
            st.expect, st.snap, st.setDmg = nil, nil, nil
            ent.TH_Pending = nil
            if ent:Health() > 1 then ent:SetHealth(1) end
            st.mirror = 1
            if TarkovHealth and TarkovHealth.Sync then TarkovHealth.Sync(ent) end
            if ent:Health() > 1 then ent:SetHealth(1); st.mirror = 1 end
            if E.Notify then
                local msg = oldPool
                    and "Повторный укус ядовитого хедкраба! 1 HP (ещё -10 HP от предела восстановления)."
                    or  "Укус ядовитого хедкраба! 1 HP (-10 HP пост. урона) — здоровье восстановится само."
                E.Notify(ent, msg, "err")
            end
            return true
        end

        -- Откат без TarkovHealth: ванильная механика HL2 — DMG_POISON роняет до 1 HP, движок сам восстанавливает (кроме ~10 пост. урона)
        if ent:Health() <= 1 then
            return true
        end
        local maxAllowed = math.max(0, ent:Health() - 1)
        if dmg:GetDamage() > maxAllowed then
            dmg:SetDamage(maxAllowed)
        end
        if E.Notify then
            E.Notify(ent, "Укус ядовитого хедкраба! 1 HP (-10 HP пост. урона) — здоровье восстановится само.", "err")
        end
    end)

    function TM.PushSurvivalToTH(ply, prof)
        if not IsValid(ply) or not prof or not TM.HasSurvival() then return end
        if TarkovHealth.SetSurvival then
            TarkovHealth.SetSurvival(ply, math.Clamp(tonumber(prof.hunger) or 100, 0, 100), math.Clamp(tonumber(prof.water) or 100, 0, 100))
        end
        ply._zdfSurvRestored = true
    end

    function TM.PullSurvivalFromTH(ply, prof)
        if not IsValid(ply) or not prof or not TM.HasSurvival() then return end
        local en = TarkovHealth.GetEnergy and TarkovHealth.GetEnergy(ply)
        local hy = TarkovHealth.GetHydration and TarkovHealth.GetHydration(ply)
        if en then prof.hunger = math.Clamp(en, 0, 100) end
        if hy then prof.water = math.Clamp(hy, 0, 100) end
    end

    -- Остановка и очистка всех кровотечений (лёгких и тяжёлых) при успешной эвакуации, KIA или входе в безопасный хаб/бункер
    function TM.ClearBleeds(ply, prof)
        if not IsValid(ply) and not prof then return end
        local TH = TM.HasHealth() and TarkovHealth or nil
        local mask = 0
        if TH then
            mask = bit.bor(TH.C_BLEED or 0, TH.C_HEAVYBLEED or 0)
        end
        if mask == 0 then mask = 3 end -- резервная битовая маска (C_BLEED=1 | C_HEAVYBLEED=2)
        if IsValid(ply) and ply.TH and ply.TH.cond then
            local st = ply.TH
            local changed = false
            for _, p in ipairs(PART_ORDER) do
                local c = tonumber(st.cond[p]) or 0
                local nc = bit.band(c, bit.bnot(mask))
                if nc ~= c then
                    st.cond[p] = nc
                    changed = true
                end
                if st.bleedNext then
                    st.bleedNext[p] = nil
                    st.bleedNext[p .. "_h"] = nil
                    st.bleedNext[p .. "_l"] = nil
                end
            end
            if st.bleedNext then st.bleedNext = {} end
            if st.bleedBlack then st.bleedBlack = {} end
            -- Выход из рейда / хаб: снимаем хирургический штраф макс. ХП конечностей (1/20 -> 1/60), само текущее ХП не лечим!
            if st.cap then
                for _, p in ipairs(PART_ORDER) do
                    if (st.cap[p] or 1) < 1 then
                        st.cap[p] = 1
                        changed = true
                    end
                end
            end
            if changed and TH and TH.Sync then pcall(TH.Sync, ply) end
        end
        if prof and prof.thState and prof.thState.cond then
            for _, p in ipairs(PART_ORDER) do
                local c = tonumber(prof.thState.cond[p]) or 0
                prof.thState.cond[p] = bit.band(c, bit.bnot(mask))
            end
        end
        if prof and prof.thState and prof.thState.cap then
            for _, p in ipairs(PART_ORDER) do
                prof.thState.cap[p] = 1
            end
        end
    end

    -- Сохранение точного состояния HP, конечностей, кровотечений, переломов, обезбола, контузии, яда, еды и воды
    function TM.CaptureHealthState(ply, prof)
        if not IsValid(ply) or not prof then return end
        prof.hp = math.max(1, math.floor(ply:Health()))
        prof.maxHp = math.max(1, math.floor(ply:GetMaxHealth()))
        if TM.HasSurvival() then
            local en = TarkovHealth.GetEnergy and TarkovHealth.GetEnergy(ply)
            local hy = TarkovHealth.GetHydration and TarkovHealth.GetHydration(ply)
            if en then prof.hunger = math.Clamp(en, 0, 100) end
            if hy then prof.water = math.Clamp(hy, 0, 100) end
        end
        if TM.HasHealth() and ply.TH and ply.TH.hp then
            local src = ply.TH
            local now = CurTime()
            local snap = {
                hp = {}, max = {}, cap = {}, cond = {},
                pkLeft = math.max(0, (tonumber(src.pkEnd) or 0) - now),
                concLeft = math.max(0, (tonumber(src.concEnd) or 0) - now),
                poisonLeft = math.max(0, (tonumber(src.poisonEnd) or 0) - now),
                toxin = (src.toxin == true) or nil,
            }
            for _, p in ipairs(PART_ORDER) do
                snap.hp[p]   = math.max(0, tonumber(src.hp[p]) or 0)
                snap.max[p]  = math.max(1, tonumber(src.max and src.max[p]) or 60)
                snap.cap[p]  = math.Clamp(tonumber(src.cap and src.cap[p]) or 1, 0.1, 1)
                snap.cond[p] = math.floor(tonumber(src.cond and src.cond[p]) or 0)
            end
            prof.thState = snap
        end
    end

    -- Восстановление сохранённого HP/конечностей и активных таймеров эффектов (ничего не хилит и не продлевает эффекты сверх срока!)
    function TM.ApplyHealthState(ply, prof)
        if not IsValid(ply) or not prof then return end
        if TM.HasHealth() and prof.thState and prof.thState.hp then
            if (not ply.TH or not ply.TH.hp) and TarkovHealth.Init then
                pcall(TarkovHealth.Init, ply, false)
            end
            local st = ply.TH
            if st and st.hp then
                st.dead = false
                local inSafeApply = (ply._zdfInHub == true) or (E.IsSafeHub and E.IsSafeHub(ply)) or (E.IsBunkerMap and E.IsBunkerMap()) or false
                local totCur, totMax = 0, 0
                for _, p in ipairs(PART_ORDER) do
                    local mx = math.max(1, tonumber(prof.thState.max and prof.thState.max[p]) or (st.max and st.max[p]) or 60)
                    local cap = inSafeApply and 1 or math.Clamp(tonumber(prof.thState.cap and prof.thState.cap[p]) or 1, 0.1, 1)
                    local cur = math.Clamp(tonumber(prof.thState.hp[p]) or mx, 0, mx * cap)
                    st.max[p] = mx
                    if st.cap then st.cap[p] = cap end
                    st.hp[p] = cur
                    if st.cond then st.cond[p] = math.floor(tonumber(prof.thState.cond and prof.thState.cond[p]) or 0) end
                    totCur = totCur + cur
                    totMax = totMax + mx
                end
                -- Таймеры обезбола/контузии/яда восстанавливаем один раз при заходе на карту/подключении,
                -- чтобы живой таймер на сервере не сбрасывался обратно вверх при высадке на той же карте.
                if not ply._zdfThEffectsRestored then
                    ply._zdfThEffectsRestored = true
                    local now = CurTime()
                    local pkL = tonumber(prof.thState.pkLeft) or 0
                    local concL = tonumber(prof.thState.concLeft) or 0
                    local poisL = tonumber(prof.thState.poisonLeft) or 0
                    if pkL > 0.5 then st.pkEnd = math.max(tonumber(st.pkEnd) or 0, now + pkL) end
                    if concL > 0.5 then st.concEnd = math.max(tonumber(st.concEnd) or 0, now + concL) end
                    if poisL > 0.5 then st.poisonEnd = math.max(tonumber(st.poisonEnd) or 0, now + poisL) end
                    if prof.thState.toxin then st.toxin = true end
                end
                local mirrorHp = math.max(1, math.Round(totCur))
                st.mirror = mirrorHp
                ply:SetMaxHealth(math.max(1, math.Round(totMax)))
                ply:SetHealth(math.Clamp(mirrorHp, 1, ply:GetMaxHealth()))
                if ply._zdfInHub == true then
                    TM.ClearBleeds(ply, prof)
                end
                if TarkovHealth.Sync then pcall(TarkovHealth.Sync, ply) end
            end
        elseif prof.hp then
            ply:SetHealth(math.Clamp(math.floor(tonumber(prof.hp) or ply:GetMaxHealth()), 1, ply:GetMaxHealth()))
        end
        TM.PushSurvivalToTH(ply, prof)
    end

    -- После гибели в рейде: без мгновенного повторного убийства (убираем кровотечения/переломы),
    -- в режиме без потерь — фулл, иначе как в EFT — ранен (~35% HP), чтобы можно было долечиться.
    function TM.SetPostDeathHealth(ply, prof, fullHeal)
        if not IsValid(ply) or not prof then return end
        if fullHeal then
            TM.HealFullForBunker(ply)
            prof.hp = ply:GetMaxHealth()
            prof.thState = nil
            prof.hunger = 100
            prof.water = 100
            return
        end
        if TM.HasHealth() then
            if TarkovHealth.Init then pcall(TarkovHealth.Init, ply, false) end
            local st = ply.TH
            if st and st.hp and st.max then
                st.dead = false
                local totCur = 0
                for _, p in ipairs(PART_ORDER) do
                    local mx = tonumber(st.max[p]) or 60
                    local cur = math.max(1, math.Round(mx * 0.35))
                    st.hp[p] = cur
                    if st.cap then st.cap[p] = 1 end
                    if st.cond then st.cond[p] = 0 end
                    totCur = totCur + cur
                end
                st.mirror = math.max(1, math.Round(totCur))
                st.pkEnd = 0
                st.concEnd = 0
                st.poisonEnd = 0
                st.toxin = nil
                st.bleedBlack = {}
                st.bleedNext = {}
                ply:SetHealth(math.Clamp(st.mirror, 1, ply:GetMaxHealth()))
                if TarkovHealth.Sync then pcall(TarkovHealth.Sync, ply) end
            end
        else
            ply:SetHealth(math.max(1, math.Round(ply:GetMaxHealth() * 0.35)))
        end
        ply._zdfThEffectsRestored = true
        TM.CaptureHealthState(ply, prof)
    end

    -- Полное восстановление тела/воды/еды (только по явному действию админа «Вылечить всех»)
    function TM.HealFullForBunker(ply)
        if not IsValid(ply) then return end
        ply._zdfPoisonRec = nil
        if TM.HasHealth() and TarkovHealth.Init then
            pcall(TarkovHealth.Init, ply, false)
        end
        if TM.HasSurvival() and TarkovHealth.SetSurvival then
            TarkovHealth.SetSurvival(ply, 100, 100)
        end
    end

    -- Возвращает true, если предмет успешно запущен через TarkovSupplies (с 1P/3P анимацией)
    -- Возвращает false, "blocked" если не нужно откатываться на legacy (напр. уже идёт анимация или нечего лечить)
    -- Возвращает false, "fallback" если TS/TH не смонтированы или item не имеет tsuId
    function TM.UseItem(ply, fromName, uid, it, d, g, targetPart, reqAmt)
        if not d or not d.tsuId or not TM.CanAnim() then
            return false, "fallback"
        end
        local TSU = TarkovSupplies
        local m = TSU.Meds and TSU.Meds[d.tsuId]
        if not m then
            return false, "fallback"
        end
        if ply.TSU_Using or (TSU.IsUsingMed and TSU.IsUsingMed(ply)) then
            if E.Notify then E.Notify(ply, "Уже применяется предмет! ЛКМ/ПКМ — отмена.", "err") end
            return false, "blocked"
        end
        if targetPart == "" then targetPart = nil end
        local inSafeZone = (ply._zdfInHub == true) or (E.IsSafeHub and E.IsSafeHub(ply)) or (E.IsBunkerMap and E.IsBunkerMap()) or false
        -- В хабе/бункере разрешаем операцию CMS/Surv12 даже на выбитых голове/груди (если tarkov_health_vital_surgery = 0),
        -- чтобы игрок не застревал с 0/85 «ВЫБИТО» после вылазки. Для рук/ног в ходибельном бункере сохраняем 1P-анимацию.
        local safeVitalSurgery = false
        if inSafeZone and m.kind == "surgery" and TM.HasHealth() and ply.TH and ply.TH.hp then
            local function needsVitalOverride(p)
                return p and (ply.TH.hp[p] or 0) <= 0 and (TarkovHealth.CanOperate and not TarkovHealth.CanOperate(p))
            end
            if targetPart and needsVitalOverride(targetPart) then
                safeVitalSurgery = true
            elseif not targetPart then
                for _, p in ipairs(PART_ORDER) do
                    if needsVitalOverride(p) then
                        targetPart = p
                        safeVitalSurgery = true
                        break
                    end
                end
            end
        end
        if not safeVitalSurgery and not TSU.CanUse(ply, m, targetPart) then
            if E.Notify then
                if m.kind == "surgery" then
                    E.Notify(ply, "Нет выбитых конечностей для операции!", "err")
                elseif m.kind == "splint" then
                    E.Notify(ply, "Нет переломов!", "err")
                elseif m.kind == "tourniquet" then
                    E.Notify(ply, "Нет тяжёлого кровотечения!", "err")
                elseif m.kind == "bandage" then
                    E.Notify(ply, "Нет лёгкого кровотечения!", "err")
                else
                    E.Notify(ply, "Здоровье и части тела уже в порядке!", "err")
                end
            end
            return false, "blocked"
        end

        local mx = TSU.MedMax and TSU.MedMax(m) or 1
        local isPool = (mx > 1)
        local curRes = isPool and math.Clamp(tonumber(it.medRes) or mx, 0.01, mx) or 1
        local useCap = curRes
        local partialFood = false
        reqAmt = tonumber(reqAmt) or 0
        if isPool and d.cat == "food" and reqAmt > 0 then
            local want = math.Clamp(math.Round(reqAmt), 1, math.max(1, math.ceil(curRes)))
            if want < curRes then
                useCap = want
                partialFood = true
            end
        end
        local G = E.Grid
        local inMenuHub = (ply._zdfInHub == true)
        local allowStash = inMenuHub or (E.IsSafeHub and E.IsSafeHub(ply)) or (E.IsBunkerMap and E.IsBunkerMap()) or false
        local itemId = it.id
        local itemName = d.name
        local stamBonus = d.stam

        -- В полноэкранном меню-хабе (и при операции выбитых головы/груди в безопасном бункере)
        -- применяем эффект сразу со звуком, списывая заряд и сохраняя состояние в профиль!
        if (inMenuHub or (safeVitalSurgery and inSafeZone)) and TM.HasHealth() then
            local TH = TarkovHealth
            if (not ply.TH or not ply.TH.hp) and TH.Init then pcall(TH.Init, ply, false) end
            local st = ply.TH
            if not st or not st.hp then return false, "fallback" end
            local used = 0
            local part = targetPart
            if not part and m.kind ~= "drug" and m.kind ~= "food" and TSU.MedPickPart then
                part = TSU.MedPickPart(TH, st, m)
            end
            local detail = ""
            if m.kind == "drug" then
                if m.pain and TH.Painkiller then
                    TH.Painkiller(ply, m.pain)
                    detail = string.format(" (+%d с обезбол.)", math.floor(m.pain))
                end
                if m.stim and TH.Stim and TH.Stims and TH.Stims[m.stim] then
                    TH.Stim(ply, m.stim)
                    if detail == "" then detail = " (эффект активен)" end
                end
                if m.cureConcussion and TH.CureConcussion then TH.CureConcussion(ply) end
                used = 1
            elseif m.kind == "food" then
                local ratio = isPool and (useCap / mx) or 1
                local enAdd = (tonumber(m.energy) or tonumber(d.hunger) or 0) * ratio
                local hyAdd = (tonumber(m.hydration) or tonumber(d.water) or 0) * ratio
                if TH.Consume then
                    TH.Consume(ply, enAdd, hyAdd)
                elseif TH.SetSurvival then
                    local en = (TH.GetEnergy and TH.GetEnergy(ply)) or 100
                    local hy = (TH.GetHydration and TH.GetHydration(ply)) or 100
                    TH.SetSurvival(ply, en + enAdd, hy + hyAdd)
                end
                if TSU.EatEffects then pcall(TSU.EatEffects, ply, m) end
                used = isPool and useCap or 1
            elseif m.kind == "medkit" then
                if not part then return false, "blocked" end
                local c = (st.cond and st.cond[part]) or 0
                local function has(flag) return flag and bit.band(c, flag) ~= 0 end
                if m.heavy and has(TH.C_HEAVYBLEED) and curRes - used > 0 and TH.ClearConditions then
                    TH.ClearConditions(ply, part, TH.C_HEAVYBLEED)
                    used = used + math.min(m.heavy, curRes - used)
                end
                if m.light and has(TH.C_BLEED) and curRes - used > 0 and TH.ClearConditions then
                    TH.ClearConditions(ply, part, TH.C_BLEED)
                    used = used + math.min(m.light, curRes - used)
                end
                if m.fracture and has(TH.C_FRACTURE) and curRes - used > 0 and TH.ClearConditions then
                    TH.ClearConditions(ply, part, TH.C_FRACTURE)
                    used = used + math.min(m.fracture, curRes - used)
                end
                local hp = st.hp[part] or 0
                if hp > 0 and curRes - used > 0 and TH.HealPart then
                    local mxP = (st.max[part] or 60) * ((st.cap and st.cap[part]) or 1)
                    local heal = math.min(m.maxHeal or 9999, mxP - hp, curRes - used)
                    if heal > 0 then
                        TH.HealPart(ply, part, heal)
                        used = used + heal
                    end
                end
            elseif m.kind == "bandage" then
                if part and TH.ClearConditions and TH.C_BLEED then TH.ClearConditions(ply, part, TH.C_BLEED); used = 1 end
            elseif m.kind == "tourniquet" then
                if part and TH.ClearConditions and TH.C_HEAVYBLEED then TH.ClearConditions(ply, part, TH.C_HEAVYBLEED); used = 1 end
            elseif m.kind == "splint" then
                if part and TH.ClearConditions and TH.C_FRACTURE then TH.ClearConditions(ply, part, TH.C_FRACTURE); used = 1 end
            elseif m.kind == "surgery" then
                if part then
                    if (st.hp[part] or 0) <= 0 and TH.Repair then
                        TH.Repair(ply, part, false)
                        -- В меню/хабе/бункере макс. ХП конечности НЕ урезается — штраф CMS/Surv12 действует только в рейде!
                        if not inSafeZone and TH.cvSurgeryCap and TH.cvSurgeryCap:GetBool() and m.capMin and m.capMax then
                            st.cap = st.cap or {}
                            st.cap[part] = math.max(0.1, (st.cap[part] or 1) * math.Rand(m.capMin, m.capMax))
                        end
                    end
                    if m.fixFracture and TH.ClearConditions and TH.C_FRACTURE then TH.ClearConditions(ply, part, TH.C_FRACTURE) end
                    used = 1
                end
            end
            if used <= 0.001 then
                if E.Notify then E.Notify(ply, "Нечего лечить этим предметом.", "err") end
                return false, "blocked"
            end
            if TH.Sync then pcall(TH.Sync, ply) end
            local pr = E.Profiles and E.Profiles[ply]
            if pr then
                local found, fg = findItemDeep(pr, uid, true)
                if found and fg then
                    if isPool then
                        local left = (tonumber(found.medRes) or mx) - used
                        if left <= 0.5 then
                            found.amt = math.max(0, (tonumber(found.amt) or 1) - 1)
                            found.medRes = nil
                            if found.amt <= 0 then G.RemoveItem(fg, uid) end
                        else
                            found.medRes = math.Round(left, 1)
                        end
                    else
                        found.amt = math.max(0, (tonumber(found.amt) or 1) - 1)
                        if found.amt <= 0 then G.RemoveItem(fg, uid) end
                    end
                end
                if stamBonus and stamBonus > 0 then
                    local stRatio = (isPool and partialFood and mx > 0) and (used / mx) or 1
                    pr.stamina = math.min(100, (pr.stamina or 100) + math.Round(stamBonus * stRatio))
                end
                ply._zdfThEffectsRestored = true
                ply._zdfSurvRestored = true
                TM.CaptureHealthState(ply, pr)
                if E.SaveProfile then E.SaveProfile(ply) end
                if E.SyncPlayer then E.SyncPlayer(ply) end
            end
            local snd = m.useSound or (m.use and ("tarkov_inventory/use/" .. m.use .. ".ogg")) or nil
            if snd and file.Exists("sound/" .. snd, "GAME") then
                ply:EmitSound(snd, 65, 100, 0.85)
            elseif m.kind == "food" then
                ply:EmitSound("npc/barnacle/barnacle_crunch2.wav", 60, 105, 0.75)
            else
                ply:EmitSound("items/smallmedkit1.wav", 62, 100, 0.85)
            end
            local pLabel = (part and PART_RU[part]) and (" → " .. PART_RU[part]) or ""
            if E.Notify then E.Notify(ply, "Применено: " .. itemName .. pLabel .. detail, "ok") end
            return true, "started"
        end

        -- В безопасном бункере запоминаем cap конечности, чтобы TSU (CMS/Surv12) не урезал макс. ХП вне рейда
        local prevSurgeryCap = (inSafeZone and m.kind == "surgery" and TM.HasHealth() and ply.TH and istable(ply.TH.cap)) and table.Copy(ply.TH.cap) or nil

        -- Закрываем старую привязку к одному слоту и ищем по UID глубоко — даже если игрок переложит предмет во время анимации
        local src = {
            uid = 0,
            res = useCap,
            amount = useCap,
            valid = function()
                if not IsValid(ply) or not ply:Alive() then return false end
                local pr = E.Profiles and E.Profiles[ply]
                if not pr then return false end
                local found = findItemDeep(pr, uid, allowStash)
                return found ~= nil and found.id == itemId
            end,
            done = function(used)
                used = tonumber(used) or 0
                if partialFood then used = math.min(used, useCap) end
                if used <= 0.001 then return end
                local pr = IsValid(ply) and E.Profiles and E.Profiles[ply]
                if not pr then return end
                local found, fg = findItemDeep(pr, uid, allowStash)
                if not found or not fg then return end
                if isPool then
                    local left = (tonumber(found.medRes) or mx) - used
                    if left <= 0.5 then
                        found.amt = math.max(0, (tonumber(found.amt) or 1) - 1)
                        found.medRes = nil
                        if found.amt <= 0 then G.RemoveItem(fg, uid) end
                    else
                        found.medRes = math.Round(left, 1)
                    end
                else
                    found.amt = math.max(0, (tonumber(found.amt) or 1) - 1)
                    if found.amt <= 0 then G.RemoveItem(fg, uid) end
                end
                if stamBonus and stamBonus > 0 then
                    local stRatio = (isPool and partialFood and mx > 0) and (used / mx) or 1
                    pr.stamina = math.min(100, (pr.stamina or 100) + math.Round(stamBonus * stRatio))
                end
                if prevSurgeryCap and ply.TH and istable(ply.TH.cap) then
                    local restored = false
                    for p, v in pairs(prevSurgeryCap) do
                        if (ply.TH.cap[p] or 1) < (v or 1) then
                            ply.TH.cap[p] = v
                            restored = true
                        end
                    end
                    if restored and TarkovHealth and TarkovHealth.Sync then pcall(TarkovHealth.Sync, ply) end
                end
                TM.PullSurvivalFromTH(ply, pr)
                if E.IsBunkerMap and E.IsBunkerMap() and E.SaveProfile then E.SaveProfile(ply) end
                if E.SyncPlayer then E.SyncPlayer(ply) end
            end,
        }

        local ok = TSU.StartUse(ply, d.tsuId, targetPart, src)
        if not ok then
            if E.Notify then E.Notify(ply, "Не удалось применить: " .. itemName, "err") end
            return false, "blocked"
        end
        local pLabel = (targetPart and PART_RU[targetPart]) and (" → " .. PART_RU[targetPart]) or ""
        if E.Notify then E.Notify(ply, "Применяется: " .. itemName .. pLabel .. " (ЛКМ/ПКМ — отмена)") end
        return true, "started"
    end
end

if CLIENT then
    -- Список повреждённых/кровоточащих/сломанных частей тела для ПКМ-меню
    function TM.GetTreatOptions(tsuId)
        if not TM.HasHealth() or not tsuId then return {} end
        local TH = TarkovHealth
        local TSU = TarkovSupplies
        if not (TH and TH.GetLocalState and TSU and TSU.Meds) then return {} end
        local m = TSU.Meds[tsuId]
        if not m or m.kind == "drug" or m.kind == "food" then return {} end
        local st = TH.GetLocalState()
        if not st or not st.hp then return {} end
        local out = {}
        for _, p in ipairs(PART_ORDER) do
            local hp = st.hp[p] or 0
            local mx = (st.max and st.max[p] or 100) * ((st.cap and st.cap[p]) or 1)
            local c = (st.cond and st.cond[p]) or 0
            local tags = {}
            if TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0 then tags[#tags + 1] = "тяж. кровь" end
            if TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0 then tags[#tags + 1] = "кровь" end
            if TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0 then tags[#tags + 1] = "перелом" end
            if hp <= 0 then tags[#tags + 1] = "ВЫБИТО" end
            local canThis = false
            if m.kind == "bandage" then canThis = (TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0)
            elseif m.kind == "tourniquet" then canThis = (TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0)
            elseif m.kind == "splint" then canThis = (TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
            elseif m.kind == "surgery" then
                canThis = (hp <= 0 and (not TH.CanOperate or TH.CanOperate(p))) or (m.fixFracture and hp > 0 and TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
            elseif m.kind == "medkit" then
                canThis = (hp > 0 and hp < mx - 0.5)
                    or (m.light and TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0)
                    or (m.heavy and TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0)
                    or (m.fracture and TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
            end
            if canThis then
                local suffix = (#tags > 0) and (" [" .. table.concat(tags, ", ") .. "]") or string.format(" (%d/%d)", math.ceil(hp), math.ceil(mx))
                out[#out + 1] = { part = p, label = (PART_RU[p] or p) .. suffix }
            end
        end
        return out
    end

    function TM.OpenHealthScreen()
        if E.OpenInventory then
            E.OpenInventory("health")
            return true
        end
        if not TM.HasHealth() or not TarkovHealth.SetScreen then return false end
        TarkovHealth.SetScreen(true)
        return true
    end

    -- По умолчанию TarkovHealth ставит tarkov_health_hud_mode = 1 (силуэт тела скрыт при полном HP),
    -- а наш HUD при активном TarkovHealth прячет собственные полоски HP/Еда/Вода.
    -- Один раз переключаем дефолт 1 -> 2 (всегда показывать цветной силуэт), не мешая ручному выбору игрока потом.
    local cvHudAlwaysInit = CreateClientConVar("zdf_th_hud_always_init", "0", true, false, "1=дефолт tarkov_health_hud_mode уже переключён на 2 (всегда показывать силуэт тела)")
    local function ensureTHPaperdollVisible()
        if cvHudAlwaysInit:GetBool() then return end
        if not TM.HasHealth() then return end
        local cvMode = GetConVar("tarkov_health_hud_mode")
        if not cvMode then return end
        if cvMode:GetInt() == 1 then
            RunConsoleCommand("tarkov_health_hud_mode", "2")
        end
        RunConsoleCommand("zdf_th_hud_always_init", "1")
    end
    hook.Add("InitPostEntity", "ZDF_Ext_THPaperdollDefault", function()
        timer.Simple(1.5, ensureTHPaperdollVisible)
    end)
    timer.Simple(2.0, ensureTHPaperdollVisible)
end
