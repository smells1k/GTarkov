if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_Sync")
util.AddNetworkString("ZDF_Ext_Action")
util.AddNetworkString("ZDF_Ext_OpenInv")
util.AddNetworkString("ZDF_Ext_Notify")

E.OpenContainers = E.OpenContainers or {}

function E.Notify(ply, msg, col)
    if not IsValid(ply) then return end
    net.Start("ZDF_Ext_Notify")
        net.WriteString(tostring(msg or ""))
        net.WriteBool(col == "err")
    net.Send(ply)
end

local function getPlayerWeightLimits(ply)
    local soft = E.CV.weightSoft:GetFloat()
    local maxW = E.CV.weightMax:GetFloat()
    if IsValid(ply) then
        -- Бонусы веса от TarkovHealth стимуляторов (M.U.L.E. +50%, Obdolbos 2 +45%, 2A2 +15%)
        if E.TM and E.TM.HasHealth and E.TM.HasHealth() and E.TM.GetWeightBonus then
            local bonus = E.TM.GetWeightBonus(ply)
            if bonus ~= 0 then
                soft = soft * (1 + bonus)
                maxW = maxW * (1 + bonus)
            end
        elseif (ply._zdfHerculesUntil or 0) > CurTime() then
            soft = soft + 18
            maxW = maxW + 18
        end
    end
    return soft, maxW
end

local function makeNetPayload(ply)
    local prof = E.GetProfile(ply)
    if not prof then return nil end
    G.SyncContainerSizes(prof)
    local w = G.CalcProfileWeight(prof)
    local wSoft, wMax = getPlayerWeightLimits(ply)
    local wi = G.WeightInfo(w, wSoft, wMax)
    local cont = E.OpenContainers[ply]
    local contData = nil
    if cont and IsValid(cont.ent) and ply:GetPos():DistToSqr(cont.ent:GetPos()) <= 200 * 200 then
        local sState = E.EnsureContainerSearch and E.EnsureContainerSearch(ply, cont.ent, cont.grid) or nil
        local maskedGrid = cont.grid
        local searchInfo = nil
        if sState and cont.grid and sState.scanning then
            -- Фаза «НЕ ОБЫСКАНО»: слоты не раскрыты вообще (как первое открытие в EFT)
            local now = CurTime()
            maskedGrid = {
                w = cont.grid.w,
                h = cont.grid.h,
                items = {},
                layoutId = cont.grid.layoutId,
            }
            local sDur = (((sState.scanStartAt or 0) > 0) and (sState.scanEndAt or 0) > (sState.scanStartAt or 0))
                and (sState.scanEndAt - sState.scanStartAt) or 0
            searchInfo = {
                done = false,
                scanning = true,
                found = 0,
                total = 0,
                activeUid = "",
                elapsed = ((sState.scanStartAt or 0) > 0) and math.Clamp(now - sState.scanStartAt, 0, sDur) or 0,
                dur = sDur,
            }
        elseif sState and cont.grid then
            local shownItems = {}
            local totalN, foundN = 0, 0
            local now = CurTime()
            for _, it in ipairs(cont.grid.items or {}) do
                totalN = totalN + 1
                if sState.done or (sState.revealed and sState.revealed[it.uid]) then
                    foundN = foundN + 1
                    shownItems[#shownItems + 1] = it
                else
                    local iw, ih = G.GetDims(it)
                    local isAct = (sState.activeUid == it.uid)
                    shownItems[#shownItems + 1] = {
                        uid = it.uid,
                        x = it.x or 1,
                        y = it.y or 1,
                        w = iw,
                        h = ih,
                        p = it.p or 1,
                        hidden = true,
                        searching = isAct,
                    }
                end
            end
            maskedGrid = {
                w = cont.grid.w,
                h = cont.grid.h,
                items = shownItems,
                layoutId = cont.grid.layoutId,
            }
            local dur = (sState.endAt and sState.startAt and sState.endAt > sState.startAt) and (sState.endAt - sState.startAt) or 0
            local elapsed = ((sState.startAt or 0) > 0) and math.Clamp(now - sState.startAt, 0, dur) or 0
            searchInfo = {
                done = sState.done and true or false,
                scanning = false,
                found = foundN,
                total = totalN,
                activeUid = sState.activeUid or "",
                elapsed = elapsed,
                dur = dur,
            }
        end
        contData = { title = cont.title or "КОНТЕЙНЕР", grid = maskedGrid, search = searchInfo }
    else
        E.OpenContainers[ply] = nil
    end
    if prof then prof._zdfInHub = E.IsSafeHub(ply) end
    -- КООП: клиенту показываем общий схрон вместо личного (сам профиль не меняем)
    local profOut = prof
    if prof and E.StashGrid and E.Coop and E.Coop.SharedStashEnabled and E.Coop.SharedStashEnabled() then
        profOut = {}
        for k, v in pairs(prof) do profOut[k] = v end
        profOut.stash = E.StashGrid(ply) or prof.stash
    end
    return {
        prof        = profOut,
        weight      = w,
        wSoft       = wSoft,
        wMax        = wMax,
        wZone       = wi.zone,
        wLabel      = wi.label,
        inBunker    = E.IsSafeHub(ply),
        deathMode   = E.GetDeathMode(),
        herculesEnd = ply._zdfHerculesUntil or 0,
        container   = contData,
    }
end

local function isBindableQuickDef(d)
    return d ~= nil and (d.cat == "med" or d.cat == "food" or d.cat == "ammo" or d.isGrenade)
end

local function findQuickItem(prof, uid)
    if not prof or not isstring(uid) or uid == "" then return nil, nil end
    for _, gName in ipairs({ "pockets", "rig" }) do
        local g = G.GetContainer(prof, gName)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.uid == uid then
                    local d = E.GetDef(it.id)
                    if isBindableQuickDef(d) then return it, gName, d end
                    return nil, nil, nil
                end
            end
        end
    end
    return nil, nil, nil
end

function E.PruneHotbar(prof)
    if not prof then return end
    if not istable(prof.hotbar) then prof.hotbar = {}; return end
    local seen = {}
    for i = 1, 4 do
        local key = tostring(i)
        local u = prof.hotbar[key]
        if not isstring(u) or u == "" or seen[u] then
            prof.hotbar[key] = nil
        else
            local found = findQuickItem(prof, u)
            if not found then
                prof.hotbar[key] = nil
            else
                seen[u] = true
            end
        end
    end
end

function E.SyncPlayer(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if ply:Alive() and E.CaptureWeaponClips then E.CaptureWeaponClips(ply) end
    if E.Profiles[ply] then E.PruneHotbar(E.Profiles[ply]) end
    local payload = makeNetPayload(ply)
    if not payload then return end
    local prof = payload.prof
    ply:SetNWInt("ZDF_Cash", prof.cash or 0)
    ply:SetNWFloat("ZDF_Weight", payload.weight)
    ply:SetNWFloat("ZDF_Hunger", prof.hunger or 100)
    ply:SetNWFloat("ZDF_Water", prof.water or 100)
    ply:SetNWFloat("ZDF_Stamina", prof.stamina or 100)
    ply:SetNWBool("ZDF_InBunker", payload.inBunker)

    local json = util.TableToJSON(payload) or "{}"
    local comp = util.Compress(json) or json
    net.Start("ZDF_Ext_Sync")
        net.WriteUInt(#comp, 32)
        net.WriteData(comp, #comp)
    net.Send(ply)
end

local ALLOWED_TOOLS = {
    weapon_physgun = true, weapon_physcannon = true, gmod_tool = true, gmod_camera = true,
}

local function resolveGrenadeAmmoID(wep, def)
    if IsValid(wep) then
        local aid = wep:GetPrimaryAmmoType()
        if aid and aid >= 0 then return aid end
        if isstring(wep.Ammo) and wep.Ammo ~= "" then
            local a2 = game.GetAmmoID(wep.Ammo)
            if a2 and a2 >= 0 then return a2 end
        end
    end
    if def and isstring(def.ammoName) and def.ammoName ~= "" then
        local a3 = game.GetAmmoID(def.ammoName)
        if a3 and a3 >= 0 then return a3 end
    end
    local ag = game.GetAmmoID("Grenade")
    return (ag and ag >= 0) and ag or -1
end

local function hasOwnedGrenadeAmmo(ply, wep)
    if not IsValid(wep) then return false end
    local cls = wep:GetClass()
    if cls ~= "weapon_frag" and not E.IsHandGrenade(cls, wep) then return false end
    local aid = wep:GetPrimaryAmmoType()
    if aid and aid >= 0 then
        return ply:GetAmmoCount(aid) > 0 or (wep:Clip1() or 0) > 0
    end
    return true
end

function E.SyncWeapons(ply)
    if not IsValid(ply) or not ply:Alive() then return end
    if ply._zdfInHub or (E.IsMenuHubEnabled and E.IsMenuHubEnabled() and ply._zdfInHub ~= false) then
        if not ply.TSU_Using then ply:StripWeapons() end
        return
    end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local want = {}
    if ply.TSU_Using and TarkovSupplies and TarkovSupplies.MED_ANIM_SWEP then
        want[TarkovSupplies.MED_ANIM_SWEP] = true
    end
    for _, slotName in ipairs({ "primary1", "primary2", "pistol", "melee" }) do
        local it = prof.equip and prof.equip[slotName]
        if it and E.IsWeaponItem(it.id) then
            local cls = E.WeaponClassOf(it.id)
            if cls and cls ~= "" then want[cls] = true end
        end
    end
    local allowTools = E.IsSafeHub(ply) and E.IsAdmin(ply)
    -- Убираем всё оружие, которого больше нет в экипировке (но не трогаем гранаты с зарядами!)
    for _, wep in ipairs(ply:GetWeapons()) do
        if IsValid(wep) then
            local cls = wep:GetClass()
            if not want[cls] and not (allowTools and ALLOWED_TOOLS[cls]) and not hasOwnedGrenadeAmmo(ply, wep) then
                ply:StripWeapon(cls)
            end
        end
    end
    -- Выдаём оружие из экипировки с его сохранённым количеством патронов в магазине (и БЕЗ бесконечного резерва!)
    for _, slotName in ipairs({ "primary1", "primary2", "pistol", "melee" }) do
        local eqIt = prof.equip and prof.equip[slotName]
        local cls = (eqIt and E.IsWeaponItem(eqIt.id)) and E.WeaponClassOf(eqIt.id) or nil
        if cls and want[cls] then
            local def = E.GetWeaponDef(cls)
            local wasMissing = not ply:HasWeapon(cls)
            local w = wasMissing and (weapons.GetStored(cls) or string.StartWith(cls, "weapon_")) and ply:Give(cls, true) or ply:GetWeapon(cls)
            if IsValid(w) then
                if def and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility" and def.tierKey ~= "nade" then
                    if eqIt.clipAmmo == nil then
                        eqIt.clipAmmo = math.max(0, w:GetMaxClip1() or def.clipSize or 15)
                    end
                    if wasMissing then
                        local rawClip = math.max(0, math.floor(tonumber(eqIt.clipAmmo) or 0))
                        local savedClip = eqIt.magRemoved and math.Clamp(rawClip, 0, 1) or rawClip
                        local maxC = w:GetMaxClip1() or 0
                        if maxC > 0 then
                            local maxAllow = math.max(maxC, tonumber(eqIt.magCap) or 0) + 1
                            savedClip = eqIt.magRemoved and math.Clamp(savedClip, 0, 1) or math.min(savedClip, maxAllow)
                            w:SetClip1(savedClip)
                        end
                        w._zdfSpawnClipWant = savedClip
                        w._zdfSpawnClipLock = CurTime() + 1.5
                        -- Некоторые SWEP (ARC9/MW/CS:S) в Initialize/Deploy сбрасывают Clip1 в полный магазин через тик
                        local wRef, eqRef = w, eqIt
                        for _, delay in ipairs({ 0.08, 0.28, 0.65 }) do
                            timer.Simple(delay, function()
                                if not IsValid(ply) or not IsValid(wRef) or not ply:Alive() then return end
                                if E.ReloadGuard and E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wRef then return end
                                local rClip = math.max(0, math.floor(tonumber(eqRef.clipAmmo) or 0))
                                local wantClip = eqRef.magRemoved and math.Clamp(rClip, 0, 1) or rClip
                                local mc = wRef:GetMaxClip1() or 0
                                if mc > 0 then
                                    local maxA = math.max(mc, tonumber(eqRef.magCap) or 0) + 1
                                    wantClip = eqRef.magRemoved and math.Clamp(wantClip, 0, 1) or math.min(wantClip, maxA)
                                end
                                if wRef:Clip1() ~= wantClip then
                                    wRef:SetClip1(wantClip)
                                end
                                if E.ZeroReserveForWeapon then E.ZeroReserveForWeapon(ply, wRef) end
                            end)
                        end
                    end
                    if E.ZeroReserveForWeapon then E.ZeroReserveForWeapon(ply, w) end
                end
                if E.ApplyWeaponAttachments and E.Atts and E.Atts.GetWeaponBaseType and E.Atts.GetWeaponBaseType(cls) then
                    local eqRef = eqIt
                    local wRef = w
                    if wasMissing then
                        -- Повторные проходы гарантируют отрисовку обвесов даже при медленной загрузке клиента/ViewModel
                        for _, delay in ipairs({ 0.30, 1.25, 2.60 }) do
                            timer.Simple(delay, function()
                                if IsValid(ply) and IsValid(wRef) and ply:Alive() then
                                    E.ApplyWeaponAttachments(ply, wRef, eqRef, true)
                                end
                            end)
                        end
                    else
                        timer.Simple(0.05, function()
                            if IsValid(ply) and IsValid(wRef) and ply:Alive() then
                                E.ApplyWeaponAttachments(ply, wRef, eqRef, false)
                            end
                        end)
                    end
                end
            end
        end
    end
    if allowTools and not ply:HasWeapon("weapon_physgun") then
        ply:Give("weapon_physgun", true)
        ply:Give("gmod_tool", true)
    end
end

function E.SyncArmor(ply)
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local armIt = prof.equip and prof.equip.armor
    local helmIt = prof.equip and prof.equip.helmet
    local faceIt = prof.equip and prof.equip.facecover
    local maxA, curA = 0, 0
    if armIt then
        local aMax, _, _, _ = E.GetEffectiveArmorStats and E.GetEffectiveArmorStats(armIt) or ((E.GetDef(armIt.id) and E.GetDef(armIt.id).armor) or 50)
        if not isnumber(aMax) or aMax <= 0 then aMax = (E.GetDef(armIt.id) and E.GetDef(armIt.id).armor) or 50 end
        maxA = maxA + aMax
        curA = curA + aMax * ((armIt.dur or 100) / 100)
    end
    if helmIt then
        local hMax = E.GetEffectiveArmorStats and select(1, E.GetEffectiveArmorStats(helmIt)) or ((E.GetDef(helmIt.id) and E.GetDef(helmIt.id).armor) or 18)
        if not isnumber(hMax) or hMax <= 0 then hMax = (E.GetDef(helmIt.id) and E.GetDef(helmIt.id).armor) or 18 end
        maxA = maxA + hMax
        curA = curA + hMax * ((helmIt.dur or 100) / 100)
    end
    if faceIt then
        local d = E.GetDef(faceIt.id)
        local a = (d and d.armor) or 16
        maxA = maxA + a
        curA = curA + a * ((faceIt.dur or 100) / 100)
    end
    if maxA > 0 then
        ply:SetMaxArmor(maxA)
        ply:SetArmor(math.Clamp(math.Round(curA), 0, maxA))
    else
        ply:SetMaxArmor(100)
        ply:SetArmor(0)
    end
    local nvgId = (prof.equip and prof.equip.nvg and prof.equip.nvg.id)
        or (helmIt and istable(helmIt.gearMods) and helmIt.gearMods.nvg)
        or ""
    ply:SetNWString("ZDF_Headset", (prof.equip and prof.equip.headset and prof.equip.headset.id) or "")
    ply:SetNWString("ZDF_NVG", nvgId)
    ply:SetNWString("ZDF_Facecover", (faceIt and faceIt.id) or "")
end

-- Настоящая классовая защита EFT вместо ванильного HL2 HEV-костюма!
-- Ванильный HEV жрёт 80% урона и сжигает по 1 броне на 2 урона даже от рук зомби.
-- Здесь: обнуляем ply:Armor() на тик расчёта урона (чтобы движок HL2 НЕ трогал HEV),
-- сами считаем поглощение/износ строго по классу пластин (2–6 кл.), разделяем шлем и жилет,
-- и мгновенно возвращаем актуальную прочность в ply:Armor() для HUD.
hook.Add("EntityTakeDamage", "ZDF_Ext_ArmorProtect", function(ply, dmginfo)
    if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
    local inBunker = E.IsSafeHub and E.IsSafeHub(ply) or false
    local bunkerGod = inBunker and E.CV and E.CV.sandboxBunker and E.CV.sandboxBunker:GetBool() or false
    if bunkerGod then return end
    -- Ядовитые, падение и стимуляторные дебаффы НЕ масштабируются Геркулесом и НЕ бьют по плитам!
    local isNoArmorDmg = dmginfo:IsDamageType(DMG_FALL) or dmginfo:IsDamageType(DMG_DROWN)
        or dmginfo:IsDamageType(DMG_POISON) or dmginfo:IsDamageType(DMG_RADIATION)
        or dmginfo:IsDamageType(DMG_PARALYZE) or dmginfo:IsDamageType(DMG_NERVEGAS)
    if isNoArmorDmg then return end

    local att = dmginfo:GetAttacker()
    local aCls = IsValid(att) and string.lower(att:GetClass() or "") or ""
    local isHeadcrab = string.find(aCls, "headcrab", 1, true) ~= nil
    local isFastHeadcrab = string.find(aCls, "headcrab_fast", 1, true) ~= nil
    local isPoisonHeadcrab = string.find(aCls, "headcrab_black", 1, true) ~= nil or string.find(aCls, "headcrab_poison", 1, true)

    -- Баланс урона обычного и быстрого хедкраба:
    -- раньше они попадали под 4.4× масштаб зомби + принудительный удар в голову (ваншот с прыжка!).
    -- Теперь: без 4.4× множителя, жёсткий честный кап и анти-спам 0.85 сек.
    if isHeadcrab and not isPoisonHeadcrab then
        local now = CurTime()
        if now < (ply._zdfHeadcrabCD or 0) then
            return true
        end
        ply._zdfHeadcrabCD = now + 0.85
        local maxHp = math.max(1, ply:GetMaxHealth() or 100)
        local cap
        if isFastHeadcrab then
            cap = (maxHp > 150) and 10 or 5
        else
            cap = (maxHp > 150) and 14 or 7
        end
        if dmginfo:GetDamage() > cap then
            dmginfo:SetDamage(cap)
        end
    end

    local isMeleeZombie = (not isHeadcrab) and (dmginfo:IsDamageType(DMG_SLASH) or dmginfo:IsDamageType(DMG_CLUB)
        or (IsValid(att) and (att:IsNPC() or att:IsNextBot())
            and not dmginfo:IsBulletDamage() and not dmginfo:IsExplosionDamage()
            and not dmginfo:IsDamageType(DMG_CRUSH) and not dmginfo:IsDamageType(DMG_BLAST)))

    -- При включённом tarkov_health_real_hp=1 (MaxHP=440) TarkovHealth не масштабирует SpreadOver-урон NPC (scale=1.0 вместо 4.4),
    -- из-за чего зомби бьют по 10/440 HP (2.3%) даже без брони! Выравниваем масштаб для ближних атак зомби/NPC.
    local npcRealHpScale = 1
    if isMeleeZombie and E.TM and E.TM.HasHealth and E.TM.HasHealth() then
        local maxHp = math.max(1, ply:GetMaxHealth() or 100)
        if maxHp > 150 then
            npcRealHpScale = math.Clamp(maxHp / 100, 1, 5)
            dmginfo:ScaleDamage(npcRealHpScale)
        end
    end

    -- Анти-спам ближних атак: гончая (npc_fastzombie) успевала всадить 3–5 когтей за секунду,
    -- и КАЖДЫЙ удар приходил в полную силу. Теперь повторные удары одного NPC в пределах 0.45с гасятся.
    if isMeleeZombie and IsValid(att) then
        local nowT = CurTime()
        local cdT = ply._zdfMeleeHitCD
        if not cdT then cdT = {} ply._zdfMeleeHitCD = cdT end
        for k, t in pairs(cdT) do if nowT - t > 4 then cdT[k] = nil end end
        local idx = att:EntIndex()
        local last = cdT[idx]
        if last and (nowT - last) < 0.45 then
            dmginfo:ScaleDamage(0.40)
        end
        -- Быстрые зомби/гончие бьют чаще остальных — режем силу каждого когтя
        if string.find(aCls, "fastzombie", 1, true) then
            dmginfo:ScaleDamage(0.80)
        end
        cdT[idx] = nowT
    end
    -- Дебафф Геркулеса (M.U.L.E.): повышенный входящий урон (+15%), работает даже без надетой брони!
    if ply._zdfHerculesDmgMul and ply._zdfHerculesDmgMul > 1 and CurTime() < (ply._zdfHerculesUntil or 0) then
        dmginfo:ScaleDamage(ply._zdfHerculesDmgMul)
    end
    local prof = E.Profiles[ply]
    if not prof or not prof.equip then return end
    local armIt, helmIt, faceIt = prof.equip.armor, prof.equip.helmet, prof.equip.facecover
    if not armIt and not helmIt and not faceIt then return end

    local rawDmg = dmginfo:GetDamage()
    if rawDmg <= 0 then return end
    local wearDmg = rawDmg / npcRealHpScale

    -- Всегда глушим ванильный HL2 HEV на этот удар (даже если броня уже 0%)
    ply._zdfRestoreArmor = true
    ply:SetArmor(0)
    timer.Simple(0, function()
        if IsValid(ply) and ply._zdfRestoreArmor then
            ply._zdfRestoreArmor = nil
            E.SyncArmor(ply)
        end
    end)

    -- ВАЖНО: раньше зомби-милишник НИКОГДА не попадал в «головную» ветку (isHead считался только
    -- для хедкрабов и пуль), поэтому коготь в лицо игнорировал шлем/забрало и сносил 35 HP головы ваншотом.
    local hitGroup = (ply.LastHitGroup and ply:LastHitGroup()) or HITGROUP_GENERIC
    local isHead = isHeadcrab or (hitGroup == HITGROUP_HEAD)

    if isHead then
        if helmIt or faceIt then
            local kept = 1
            local hitMetal = false
            for _, hPart in ipairs({ helmIt, faceIt }) do
                if hPart then
                    local dur = tonumber(hPart.dur)
                    if dur == nil then dur = 100 end
                    if dur > 0 then
                        local hd = E.GetDef(hPart.id)
                        local cls, baseProt
                        if hPart == helmIt and E.GetEffectiveArmorStats then
                            local _, hCls, hProt = E.GetEffectiveArmorStats(hPart)
                            cls = hCls
                            baseProt = hProt
                        else
                            cls = E.GetArmorClass and E.GetArmorClass(hd) or 3
                            baseProt = tonumber(hd and hd.headProtect) or 0
                        end
                        local st = (E.ARMOR_CLASS_STATS and E.ARMOR_CLASS_STATS[cls]) or { bulletReduce = 0.50, meleeReduce = 0.20, meleeWear = 2.60, bulletWear = 0.24 }
                        local cond = math.Clamp(dur / 30, 0.35, 1)
                        local reduce, wear
                        if isHeadcrab then
                            reduce = math.Clamp((st.meleeReduce or 0.20) * cond, 0.08, 0.55)
                            wear = math.max(1.2, (st.meleeWear or 2.60) * math.Clamp(wearDmg / 12, 0.7, 2.5))
                        elseif isMeleeZombie then
                            -- Когти/зубы по голове: шлем и забрало реально держат удар зомби
                            -- (класс 6 + забрало ≈ 70% среза, класс 3 ≈ 45%)
                            reduce = math.Clamp(((st.meleeReduce or 0.20) + 0.18) * cond, 0.10, 0.78)
                            wear = math.max(1.0, (st.meleeWear or 2.60) * math.Clamp(wearDmg / 10, 0.8, 3.0))
                        else
                            baseProt = math.max(baseProt, st.bulletReduce * 0.72)
                            reduce = math.Clamp(baseProt * cond, 0.10, 0.85)
                            wear = math.max(0.8, wearDmg * st.bulletWear * 1.15)
                        end
                        kept = kept * (1 - reduce)
                        hPart.dur = math.max(0, math.Round((dur - wear) * 10) / 10)
                        hitMetal = true
                    end
                end
            end
            if hitMetal then
                dmginfo:SetDamage(math.max(1, rawDmg * math.max(isHeadcrab and 0.35 or 0.15, kept)))
                ply:EmitSound("physics/metal/metal_solid_impact_bullet1.wav", 65, math.random(120, 145), 0.7)
            end
        end
        return
    end

    -- 40% ударов зомби приходятся по незащищённым конечностям/щелям — без поглощения бронеплитой
    if isMeleeZombie and math.random() < 0.40 then
        return
    end

    if armIt then
        local dur = tonumber(armIt.dur)
        if dur == nil then dur = 100 end
        if dur > 0 then
            local ad = E.GetDef(armIt.id)
            local cls
            if E.GetEffectiveArmorStats then
                local _, eCls = E.GetEffectiveArmorStats(armIt)
                cls = eCls
            else
                cls = E.GetArmorClass and E.GetArmorClass(ad) or 2
            end
            local st = (E.ARMOR_CLASS_STATS and E.ARMOR_CLASS_STATS[cls]) or { bulletReduce = 0.42, meleeReduce = 0.20, meleeWear = 2.60, bulletWear = 0.32 }
            local cond = math.Clamp(dur / 30, 0.35, 1)
            local reduce, wear
            if isMeleeZombie then
                reduce = math.Clamp((st.meleeReduce or 0.20) * cond, 0.08, 0.60)
                wear = (st.meleeWear or 2.60) * math.Clamp(wearDmg / 15, 0.8, 2.8)
            else
                reduce = math.Clamp(st.bulletReduce * cond, 0.12, 0.88)
                wear = wearDmg * st.bulletWear
            end
            dmginfo:SetDamage(math.max(1, rawDmg * (1 - reduce)))
            armIt.dur = math.max(0, math.Round((dur - wear) * 10) / 10)
        end
    end
end)

-- Диагностика смерти: запоминаем, ЧТО и КУДА ударило (пишется в консоль и в окно KIA)
hook.Add("PostEntityTakeDamage", "ZDF_Ext_LastHitRecap", function(ply, dmg, taken)
    if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
    local att = dmg:GetAttacker()
    local inf = dmg:GetInflictor()
    local cls = "world"
    if IsValid(att) then cls = att:GetClass() or "npc"
    elseif IsValid(inf) then cls = inf:GetClass() or "world" end
    ply._zdfLastHit = {
        cls = cls,
        spec = (IsValid(att) and att._zdfSpec) or "",
        hg = (ply.LastHitGroup and ply:LastHitGroup()) or HITGROUP_GENERIC,
        dmg = math.Round((tonumber(taken) or 0) * 10) / 10,
        t = CurTime(),
    }
end)

local HITGROUP_LABEL = {
    [HITGROUP_HEAD] = "ГОЛОВА", [HITGROUP_CHEST] = "ГРУДЬ", [HITGROUP_STOMACH] = "ЖИВОТ",
    [HITGROUP_LEFTARM] = "ЛЕВАЯ РУКА", [HITGROUP_RIGHTARM] = "ПРАВАЯ РУКА",
    [HITGROUP_LEFTLEG] = "ЛЕВАЯ НОГА", [HITGROUP_RIGHTLEG] = "ПРАВАЯ НОГА",
}

-- Расшифровка убийцы для окна KIA и консоли
function E.GetLastHitLabel(ply)
    if not IsValid(ply) then return "" end
    local h = ply._zdfLastHit
    if not istable(h) then return "" end
    -- устаревшие данные (старая смерть/другой рейд) не показываем
    if (CurTime() - (tonumber(h.t) or 0)) > 30 then return "" end
    local cls = string.lower(tostring(h.cls or ""))
    local nm = ({
        npc_fastzombie = "ГОНЧАЯ", npc_zombie = "ЗАРАЖЁННЫЙ", npc_zombine = "ЗОМБИН",
        npc_poisonzombie = "ЯДОВИТЫЙ", npc_antlionguard = "СТРАЖ",
        npc_headcrab = "ХЕДКРАБ", npc_headcrab_fast = "БЫСТРЫЙ ХЕДКРАБ", npc_headcrab_black = "ЯДОВИТЫЙ ХЕДКРАБ",
    })[cls]
    if h.spec and h.spec ~= "" and E.SpecialZombies and E.SpecialZombies.ARCHETYPES then
        local cfg = E.SpecialZombies.ARCHETYPES[h.spec]
        if cfg and cfg.label then nm = cfg.label end
    end
    if not nm then
        if string.find(cls, "player", 1, true) then nm = "ИГРОК" else nm = string.upper(cls) end
    end
    local zone = HITGROUP_LABEL[h.hg] or ""
    return zone ~= "" and (nm .. " • " .. zone) or nm
end

hook.Add("PlayerDeath", "ZDF_Ext_DeathRecapLog", function(ply)
    if not IsValid(ply) then return end
    local label = E.GetLastHitLabel(ply)
    if label == "" then return end
    local h = ply._zdfLastHit
    ply:PrintMessage(HUD_PRINTCONSOLE, string.format("[GTarkov] Смерть: %s | урон последнего удара: %.1f | за 30с до смерти смотри ниже", label, tonumber(h.dmg) or 0))
end)

hook.Add("PostEntityTakeDamage", "ZDF_Ext_ArmorDurSync", function(ply, dmg, taken)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if ply._zdfRestoreArmor then
        ply._zdfRestoreArmor = nil
        E.SyncArmor(ply)
    end
end)

function E.GetGridFor(ply, name)
    local prof = E.GetProfile(ply)
    if not prof then return nil end
    if name == "stash" then
        if not E.IsSafeHub(ply) then return nil end
        -- КООП: при включённом общем схроне все игроки работают с одной сеткой
        if E.StashGrid then return E.StashGrid(ply) end
        return prof.stash
    elseif name == "container" then
        local cont = E.OpenContainers[ply]
        if cont and IsValid(cont.ent) and ply:GetPos():DistToSqr(cont.ent:GetPos()) <= 200 * 200 then
            return cont.grid
        end
        return nil
    end
    return G.GetContainer(prof, name)
end

-- ============================================================
-- Пошаговый тарковский обыск контейнеров и трупов/сумок
-- (первый раз нужно обыскать, при повторном открытии — уже раскрыто!)
-- ============================================================
-- Обыск как в EFT, ДВЕ фазы (поправлено по замечаниям пользователя):
--   Фаза 1 «НЕ ОБЫСКАНО»: слоты не показаны вообще (штриховка всего контейнера),
--          0.9-2.0 с. Именно так выглядит первое открытие неноского контейнера.
--   Фаза 2 «засекреченные предметы»: вещи показываются своими габаритами (штриховка + «?»),
--          но ЧТО это — неизвестно. Дальше обыск идёт ПО ОДНОМУ предмету (0.6-1.4 с каждый),
--          и после каждого открывается настоящая иконка.
local function calcScanDur(grid)
    if not istable(grid) or not istable(grid.items) then return 1.0 end
    local cells = 0
    for _, it in ipairs(grid.items) do
        if it and it.uid then
            local iw, ih = G.GetDims(it)
            cells = cells + math.max(1, (iw or 1) * (ih or 1))
        end
    end
    return math.Clamp(0.85 + 0.05 * cells, 0.9, 2.0)
end

local function calcItemSearchDur(it)
    local d = it and E.GetDef(it.id) or nil
    local iw, ih = G.GetDims(it)
    local area = math.max(1, (iw or 1) * (ih or 1))
    local tier = d and (d.tier or 1) or 1
    local dur = 0.62 + math.min(0.42, (area - 1) * 0.11) + ((tier >= 3) and 0.20 or 0) + math.Rand(0.0, 0.14)
    return math.Clamp(dur, 0.6, 1.4)
end

local function pickNextUnrevealed(sState, grid)
    if not sState or not grid or not grid.items then return nil end
    local alive = {}
    for _, it in ipairs(grid.items) do
        if it and it.uid then alive[it.uid] = it end
    end
    for _, uid in ipairs(sState.order or {}) do
        if alive[uid] and not sState.revealed[uid] then
            return alive[uid]
        end
    end
    -- Если в контейнер доложили новые предметы позже
    for _, it in ipairs(grid.items) do
        if it and it.uid and not sState.revealed[it.uid] then
            sState.order[#sState.order + 1] = it.uid
            return it
        end
    end
    return nil
end

-- КООП: обыск контейнера можно сделать общим на всех (zdf_coop_shared_search)
function E.SearchOwnerId(ply)
    local cv = E.CV and E.CV.coopSharedSearch
    if cv and cv:GetBool() then return "coop" end
    return (IsValid(ply) and (ply:SteamID64() or tostring(ply:UserID()))) or "coop"
end

function E.EnsureContainerSearch(ply, ent, grid, resetActiveTimer)
    if not IsValid(ply) or not IsValid(ent) or not grid then return nil end
    local sid = E.SearchOwnerId(ply)
    ent._zdfSearchedBy = ent._zdfSearchedBy or {}
    local st = ent._zdfSearchedBy[sid]
    if not st then
        local order = {}
        for _, it in ipairs(grid.items or {}) do
            if it and it.uid then order[#order + 1] = it.uid end
        end
        -- Лёгкое перемешивание порядка обыска (выглядит живее и естественнее)
        for i = #order, 2, -1 do
            local j = math.random(i)
            order[i], order[j] = order[j], order[i]
        end
        local skip = (ent._zdfSkipSearchFor == sid) or (#order == 0)
        local nowT = CurTime()
        st = {
            revealed = {},
            order = order,
            activeUid = nil,
            scanning = not skip,
            scanStartAt = skip and 0 or nowT,
            scanEndAt = skip and 0 or (nowT + calcScanDur(grid)),
            startAt = 0,
            endAt = 0,
            done = skip,
        }
        if skip then
            for _, uid in ipairs(order) do st.revealed[uid] = true end
        end
        ent._zdfSearchedBy[sid] = st
    else
        -- Если предмет забрали раньше или добавили новый — актуализируем done
        local nxt = pickNextUnrevealed(st, grid)
        if not nxt then
            st.done = true
            st.activeUid = nil
            st.startAt = 0
            st.endAt = 0
        elseif st.done then
            -- Повторно открыли уже обысканный контейнер — новые добавленные предметы тоже сразу видны
            st.revealed[nxt.uid] = true
        end
    end
    if not st.done then
        -- Повторное открытие окна обыск НЕ сбрасывает: фаза скана продолжается,
        -- очередь предметов тоже. Таймер ставим только если его ещё нет.
        local nowT = CurTime()
        if st.scanning then
            if (st.scanEndAt or 0) <= (st.scanStartAt or 0) then
                st.scanStartAt = nowT
                st.scanEndAt = nowT + calcScanDur(grid)
            end
        elseif (st.endAt or 0) <= (st.startAt or 0) then
            local nxt = pickNextUnrevealed(st, grid)
            if nxt then
                st.activeUid = nxt.uid
                st.startAt = nowT
                st.endAt = nowT + calcItemSearchDur(nxt)
            end
        end
    end
    return st
end

function E.IsContainerItemRevealed(ply, ent, uid)
    if not IsValid(ply) or not IsValid(ent) or not uid then return false end
    local sid = E.SearchOwnerId(ply)
    local st = ent._zdfSearchedBy and ent._zdfSearchedBy[sid] or nil
    if not st then return false end
    return st.done == true or (st.revealed and st.revealed[uid] == true) or false
end

function E.CanTakeFromContainer(ply, fromName, uid)
    if fromName ~= "container" then return true end
    local cont = E.OpenContainers[ply]
    if not cont or not IsValid(cont.ent) then return false end
    if E.IsContainerItemRevealed(ply, cont.ent, uid) then return true end
    E.Notify(ply, "Сначала дождитесь окончания обыска контейнера!", "err")
    return false
end

timer.Create("ZDF_Ext_ContainerSearchTick", 0.1, 0, function()
    local now = CurTime()
    for ply, cont in pairs(E.OpenContainers) do
        if not IsValid(ply) or not ply:Alive() or not cont or not IsValid(cont.ent) or not cont.grid then
            if IsValid(ply) then E.OpenContainers[ply] = nil end
        elseif ply:GetPos():DistToSqr(cont.ent:GetPos()) > 200 * 200 then
            E.OpenContainers[ply] = nil
        else
            local sid = E.SearchOwnerId(ply)
            local st = cont.ent._zdfSearchedBy and cont.ent._zdfSearchedBy[sid]
            if st and not st.done then
                if st.scanning then
                    -- ФАЗА 1: скан контейнера, слоты ещё не показаны
                    if now >= (st.scanEndAt or 0) then
                        st.scanning = false
                        local nxt = pickNextUnrevealed(st, cont.grid)
                        if nxt then
                            st.activeUid = nxt.uid
                            st.startAt = now
                            st.endAt = now + calcItemSearchDur(nxt)
                        else
                            st.done = true
                        end
                        ply:EmitSound("physics/cardboard/cardboard_box_impact_soft" .. math.random(1, 3) .. ".wav", 52, 100, 0.30)
                        E.SyncPlayer(ply)
                    end
                elseif not st.activeUid then
                    local nxt = pickNextUnrevealed(st, cont.grid)
                    if nxt then
                        st.activeUid = nxt.uid
                        st.startAt = now
                        st.endAt = now + calcItemSearchDur(nxt)
                        E.SyncPlayer(ply)
                    else
                        st.done = true
                        E.SyncPlayer(ply)
                    end
                elseif now >= (st.endAt or 0) then
                    -- ФАЗА 2: очередной предмет обыскан — открываем настоящую иконку
                    local foundUid = st.activeUid
                    st.revealed[foundUid] = true
                    local foundIt = G.FindItem(cont.grid, foundUid)
                    local foundDef = foundIt and E.GetDef(foundIt.id) or nil
                    local tier = foundDef and (foundDef.tier or 1) or 1
                    ply:EmitSound("physics/cardboard/cardboard_box_impact_soft" .. math.random(1, 3) .. ".wav", 52, (tier >= 3) and 118 or 100, 0.35)
                    if tier >= 3 and E.PlayUISound then
                        E.PlayUISound("ui_click", ply)
                    end
                    local nxt = pickNextUnrevealed(st, cont.grid)
                    if nxt then
                        st.activeUid = nxt.uid
                        st.startAt = now
                        st.endAt = now + calcItemSearchDur(nxt)
                    else
                        st.activeUid = nil
                        st.startAt = 0
                        st.endAt = 0
                        st.done = true
                        ply:EmitSound("items/ammocrate_close.wav", 52, 112, 0.28)
                    end
                    E.SyncPlayer(ply)
                end
            end
        end
    end
end)

function E.OpenContainer(ply, ent, title, grid)
    if not IsValid(ply) or not IsValid(ent) or not grid then return end
    E.OpenContainers[ply] = { ent = ent, title = title or "ЛУТ", grid = grid }
    local st = E.EnsureContainerSearch(ply, ent, grid, true)
    if st and not st.done then
        ply:EmitSound("physics/cardboard/cardboard_box_impact_soft2.wav", 56, 94, 0.45)
    end
    E.SyncPlayer(ply)
    net.Start("ZDF_Ext_OpenInv")
        net.WriteBool(true)
    net.Send(ply)
end

-- Одна строка состояния обыска (для проверки без спама в консоли)
concommand.Add("zdf_search_state", function(ply)
    if not IsValid(ply) then return end
    local cont = E.OpenContainers[ply]
    if not cont or not IsValid(cont.ent) or not cont.grid then
        print("[ZDF] поиск: контейнер не открыт")
        return
    end
    local sid = ply:SteamID64() or tostring(ply:UserID())
    local st = cont.ent._zdfSearchedBy and cont.ent._zdfSearchedBy[sid]
    if not st then
        print("[ZDF] поиск: состояния нет (контейнер не обыскивался)")
        return
    end
    local n, rev = 0, 0
    for _, it in ipairs(cont.grid.items or {}) do
        n = n + 1
        if st.done or (st.revealed and st.revealed[it.uid]) then rev = rev + 1 end
    end
    print(string.format("[ZDF] поиск: скан=%s готово=%s открыто %d/%d активный=%s",
        tostring(st.scanning and true or false), tostring(st.done and true or false), rev, n, tostring(st.activeUid)))
end)

function E.ComputeSafeDrop(ply, speed)
    if not IsValid(ply) then return Vector(0, 0, 0), vector_origin end
    local eye = ply:GetShootPos()
    local aim = ply:GetAimVector()
    local tr = util.TraceHull({
        start = eye,
        endpos = eye + aim * 44,
        mins = Vector(-9, -9, -6),
        maxs = Vector(9, 9, 8),
        filter = ply,
        mask = MASK_SOLID,
    })
    local pos = tr.Hit and (tr.HitPos + tr.HitNormal * 10) or tr.HitPos
    if not util.IsInWorld(pos) then
        pos = ply:GetPos() + Vector(0, 0, 22)
    end
    local vel = tr.Hit and Vector(0, 0, 25) or (aim * (speed or 110) + Vector(0, 0, 35))
    return pos, vel
end

function E.SpawnWorldItem(pos, vel, item, dropper)
    if not item or not E.GetDef(item.id) then return nil end
    local spawnPos = pos
    -- Не спавним выброшенные предметы прямо внутри сундуков лута (чтобы [E] всегда легко брался!)
    for _, ch in ipairs(ents.FindInSphere(spawnPos, 42)) do
        if IsValid(ch) and ch:GetClass() == "ent_zd_loot_chest" then
            local diff = spawnPos - ch:GetPos()
            diff.z = 0
            if diff:LengthSqr() < 1 then diff = Vector(1, 0, 0) end
            spawnPos = ch:GetPos() + diff:GetNormalized() * 48 + Vector(0, 0, 12)
            break
        end
    end
    if IsValid(dropper) and not util.IsInWorld(spawnPos) then
        spawnPos = dropper:GetPos() + Vector(0, 0, 22)
    end
    local ent = ents.Create("ent_zdf_world_item")
    if not IsValid(ent) then return nil end
    ent._dropper = IsValid(dropper) and dropper or nil
    ent._safePos = Vector(spawnPos.x, spawnPos.y, spawnPos.z)
    ent:SetPos(spawnPos)
    ent:Spawn()
    ent:Activate()
    ent:SetupItem(item)
    local phys = ent:GetPhysicsObject()
    if IsValid(phys) and vel then phys:SetVelocity(vel) end
    return ent
end

function E.SpawnLootBag(pos, title, itemsList, cols, rows)
    local grid = G.NewGrid(math.max(4, tonumber(cols) or 6), math.max(4, tonumber(rows) or 6))
    local placed = 0
    for _, it in ipairs(itemsList or {}) do
        if it and E.GetDef(it.id) then
            local ok = G.AddItem(grid, table.Copy(it))
            if ok then placed = placed + 1 end
        end
    end
    if placed == 0 then return nil end
    local bag = ents.Create("ent_zdf_loot_bag")
    if not IsValid(bag) then return nil end
    bag:SetPos(pos + Vector(0, 0, 14))
    bag:Spawn()
    bag:Activate()
    bag:SetBagData(title or "Рюкзак с лутом", grid)
    return bag
end

function E.TryAddItemToPlayer(ply, item, preferSlot)
    local prof = E.GetProfile(ply)
    if not prof or not item then return false, "bad" end
    local d = E.GetDef(item.id)
    if not d then return false, "bad" end
    local curW = G.CalcProfileWeight(prof)
    local wSoft, wMax = getPlayerWeightLimits(ply)
    local wi = G.WeightInfo(curW, wSoft, wMax)
    if not wi.pickup then return false, "overweight" end

    if preferSlot and d.slot and d.slot ~= "none" then
        if d.slot == "primary" then
            if not prof.equip.primary1 then prof.equip.primary1 = item; E.SyncWeapons(ply); E.SyncPlayer(ply); return true, "slot" end
            if not prof.equip.primary2 then prof.equip.primary2 = item; E.SyncWeapons(ply); E.SyncPlayer(ply); return true, "slot" end
        elseif E.SLOT_BY_ID and E.SLOT_BY_ID[d.slot] and not prof.equip[d.slot] then
            prof.equip[d.slot] = item
            if d.slot == "armor" or d.slot == "helmet" or d.slot == "facecover" or d.slot == "headset" or d.slot == "nvg" or d.slot == "eyewear" or d.slot == "armband" then E.SyncArmor(ply)
            elseif d.slot == "rig" or d.slot == "backpack" or d.slot == "pouch" then G.SyncContainerSizes(prof)
            else E.SyncWeapons(ply) end
            E.SyncPlayer(ply)
            return true, "slot"
        end
    end
    for _, gName in ipairs({ "pockets", "rig", "backpack" }) do
        local g = G.GetContainer(prof, gName)
        if g and g.w > 0 and g.h > 0 then
            local ok = G.AddItem(g, item)
            if ok then
                E.SyncPlayer(ply)
                return true, gName
            end
        end
    end
    if E.IsSafeHub(ply) then
        local sg = (E.StashGrid and E.StashGrid(ply)) or prof.stash
        local ok = sg and G.AddItem(sg, item)
        if ok then E.SyncPlayer(ply); return true, "stash" end
    end
    return false, "no_space"
end

function E.TryGiveWeapon(ply, cls, extraMags)
    local item = G.NewItem(E.MakeWeaponItemId(cls), 1)
    if not item then return false end
    local ok, where = E.TryAddItemToPlayer(ply, item, true)
    if not ok then
        E.Notify(ply, where == "overweight" and "Критический перегруз — сначала выбросьте лишнее!" or "Нет места в слотах, разгрузке и рюкзаке!", "err")
        return false
    end
    if extraMags and extraMags > 0 then
        local def = E.GetWeaponDef(cls)
        if def and def.ammoName and def.ammoName ~= "" then
            local aid = game.GetAmmoID(def.ammoName)
            if aid and aid >= 0 then
                ply:GiveAmmo(math.max(10, (def.clipSize or 20)) * math.min(extraMags, 3), aid, true)
            end
        end
    end
    E.Notify(ply, "Получено: " .. (E.GetWeaponDef(cls).name or cls))
    return true
end

local function containerIsEmpty(g)
    return not g or not g.items or #g.items == 0
end

local function useItem(ply, fromName, uid, targetPart, reqAmt)
    local prof = E.GetProfile(ply)
    local g = E.GetGridFor(ply, fromName)
    if not prof or not g then return false end
    local it = G.FindItem(g, uid)
    if not it then return false end
    local d = E.GetDef(it.id)
    if not d then return false end

    -- Мост к Tarkov Health System + Tarkov Consumables: 1P/3P анимации, кровь, переломы, хирургия, 22 стима, порции!
    if (d.cat == "med" or d.cat == "food") and d.tsuId and E.TM and E.TM.CanAnim and E.TM.CanAnim() then
        local started, reason = E.TM.UseItem(ply, fromName, uid, it, d, g, targetPart, reqAmt)
        if started then return true end
        if reason == "blocked" then return false end
    end

    if d.cat == "mag" then
        if E.StartMagPack then return E.StartMagPack(ply, fromName, uid, nil, nil) end
        return false
    elseif d.isAmmoBox and d.unpackTo then
        local rDef = E.GetDef(d.unpackTo)
        if not rDef then return false end
        local total = math.max(1, math.floor(tonumber(it.amt) or d.packAmt or 1))
        local maxS = math.max(1, rDef.maxStack or 60)
        local sx, sy, sp = it.x or 1, it.y or 1, it.p or 1
        local unpacked = 0
        local order = E.IsSafeHub(ply) and { fromName, "rig", "pockets", "backpack", "stash" } or { fromName, "rig", "pockets", "backpack" }
        local seen = {}
        local uniqOrder = {}
        for _, gn in ipairs(order) do
            if not seen[gn] then seen[gn] = true; uniqOrder[#uniqOrder + 1] = gn end
        end

        -- 1) Если вся коробка помещается в 1 стак — заменяем её прямо в её же ячейке (работает даже при полном схроне!)
        if total <= maxS then
            G.RemoveItem(g, uid)
            local loose = G.NewItem(d.unpackTo, total)
            if loose and G.CanPlace(g, sx, sy, 1, 1, nil, sp) then
                loose.x, loose.y, loose.rot, loose.p = sx, sy, false, g.layoutId and sp or 1
                g.items[#g.items + 1] = loose
                unpacked = total
            elseif loose and G.AddItem(g, loose) then
                unpacked = total
            else
                -- Откат, если вдруг нельзя поместить одиночные патроны
                it.x, it.y, it.p = sx, sy, sp
                g.items[#g.items + 1] = it
                E.Notify(ply, "Нет места для распаковки коробки!", "err")
                return false
            end
        else
            -- 2) Большая пачка/цинк (> maxStack): сначала стакаем и раскладываем по свободным ячейкам
            local rem = total
            for _, gn in ipairs(uniqOrder) do
                if rem <= 0 then break end
                local cg = E.GetGridFor(ply, gn)
                if cg and cg.w > 0 and (not G.GridAllowsItem or G.GridAllowsItem(cg, d.unpackTo)) then
                    while rem > 0 do
                        local chunk = math.min(rem, maxS)
                        local loose = G.NewItem(d.unpackTo, chunk)
                        if not loose then break end
                        local startAmt = loose.amt
                        local ok = G.AddItem(cg, loose)
                        if ok then
                            unpacked = unpacked + startAmt
                            rem = rem - startAmt
                        elseif loose.amt < startAmt then
                            local moved = startAmt - loose.amt
                            unpacked = unpacked + moved
                            rem = rem - moved
                            break
                        else
                            break
                        end
                    end
                end
            end
            if unpacked <= 0 then
                E.Notify(ply, "Нет свободного места для распаковки патронов!", "err")
                return false
            end
            if rem <= 0 then
                G.RemoveItem(g, uid)
            else
                it.amt = rem
                -- Если освободилось место и остаток <= maxS, можно оставить остаток в коробке
            end
        end

        if E.PlayUISound then E.PlayUISound("ammo_pickup", ply) else ply:EmitSound("items/ammo_pickup.wav", 66, 108, 0.85) end
        if unpacked < total then
            E.Notify(ply, string.format("Распаковано: +%d × %s (в коробке осталось %d)", unpacked, rDef.name, total - unpacked))
        else
            E.Notify(ply, string.format("Распаковано: +%d × %s", unpacked, rDef.name))
        end
        return true
    elseif d.isGrenade and d.cls then
        local wep = ply:Give(d.cls, true)
        if not IsValid(wep) then wep = ply:GetWeapon(d.cls) end
        local aid = resolveGrenadeAmmoID(wep, d)
        if aid >= 0 then
            ply:GiveAmmo(1, aid, true)
        end
        if IsValid(wep) and wep:GetMaxClip1() and wep:GetMaxClip1() > 0 and wep:Clip1() <= 0 then
            wep:SetClip1(1)
        end
        it.amt = (it.amt or 1) - 1
        if it.amt <= 0 then G.RemoveItem(g, uid) end
        ply:EmitSound("items/ammo_pickup.wav", 65, 100, 0.85)
        E.Notify(ply, "В слот гранат [9]: " .. d.name)
        return true
    elseif d.cat == "med" then
        local used = false
        if d.heal and ply:Health() < ply:GetMaxHealth() then
            ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + d.heal))
            if E.TM and E.TM.CaptureHealthState then pcall(E.TM.CaptureHealthState, ply, prof) end
            used = true
        end
        if d.stam and (prof.stamina or 100) < 100 then
            prof.stamina = math.min(100, (prof.stamina or 100) + d.stam)
            used = true
        end
        if d.buff then
            ply._zdfStimUntil = CurTime() + d.buff
            used = true
        end
        if d.hercules then
            ply._zdfHerculesUntil = CurTime() + d.hercules
            ply._zdfHerculesDmgMul = d.dmgTaken or 1.15
            ply:SetNWFloat("ZDF_HerculesEnd", ply._zdfHerculesUntil)
            used = true
        end
        if not used then E.Notify(ply, "Здоровье и стамина уже полные.", "err"); return false end
        local sideParts = {}
        if d.water then
            prof.water = math.Clamp((prof.water or 100) + d.water, 0, 100)
            sideParts[#sideParts + 1] = string.format("%+d вода", d.water)
        end
        if d.hunger then
            prof.hunger = math.Clamp((prof.hunger or 100) + d.hunger, 0, 100)
            sideParts[#sideParts + 1] = string.format("%+d еда", d.hunger)
        end
        if d.dmgTaken and d.dmgTaken > 1 then
            sideParts[#sideParts + 1] = string.format("+%d%% урон", math.Round((d.dmgTaken - 1) * 100))
        end
        it.amt = it.amt - 1
        if it.amt <= 0 then G.RemoveItem(g, uid) end
        if E.PlayUISound then E.PlayUISound("med_use", ply) else ply:EmitSound("items/smallmedkit1.wav", 68, 100, 0.9) end
        local extra = #sideParts > 0 and (" (" .. table.concat(sideParts, ", ") .. ")") or (d.hercules and " (+18 кг на 3 мин)" or "")
        E.Notify(ply, "Использовано: " .. d.name .. extra)
        return true
    elseif d.cat == "food" then
        local mx = (d.medMax and d.medMax > 1) and math.floor(d.medMax) or 1
        local isPool = (mx > 1)
        local curRes = isPool and math.Clamp(tonumber(it.medRes) or mx, 0.1, mx) or 1
        local useAmt = curRes
        if isPool and tonumber(reqAmt) and tonumber(reqAmt) > 0 then
            useAmt = math.min(curRes, math.Clamp(math.Round(tonumber(reqAmt)), 1, math.max(1, math.ceil(curRes))))
        end
        local ratio = isPool and (useAmt / mx) or 1
        local dh = math.Round((d.hunger or 0) * ratio)
        local dw = math.Round((d.water or 0) * ratio)
        prof.hunger = math.Clamp((prof.hunger or 100) + dh, 0, 100)
        prof.water  = math.Clamp((prof.water or 100) + dw, 0, 100)
        if d.heal and ply:Health() < ply:GetMaxHealth() then
            ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + math.Round(d.heal * ratio)))
            if E.TM and E.TM.CaptureHealthState then pcall(E.TM.CaptureHealthState, ply, prof) end
        end
        if d.stam then prof.stamina = math.min(100, (prof.stamina or 100) + math.Round(d.stam * ratio)) end
        if d.buff then ply._zdfStimUntil = CurTime() + math.Round(d.buff * ratio) end
        if isPool then
            local left = curRes - useAmt
            if left <= 0.5 then
                it.amt = math.max(0, (it.amt or 1) - 1)
                it.medRes = nil
                if it.amt <= 0 then G.RemoveItem(g, uid) end
            else
                it.medRes = math.Round(left, 1)
            end
        else
            it.amt = it.amt - 1
            if it.amt <= 0 then G.RemoveItem(g, uid) end
        end
        local isDrink = d.isDrink or (d.water or 0) >= 30
        if E.PlayUISound then E.PlayUISound(isDrink and "drink_use" or "food_use", ply) else ply:EmitSound("npc/barnacle/barnacle_crunch2.wav", 62, 110, 0.65) end
        local parts = {}
        if dh ~= 0 then parts[#parts + 1] = string.format("%+d еда", dh) end
        if dw ~= 0 then parts[#parts + 1] = string.format("%+d вода", dw) end
        local amtTag = isPool and string.format(" %d/%d", math.Round(useAmt), mx) or ""
        E.Notify(ply, "Употреблено: " .. d.name .. amtTag .. (#parts > 0 and (" (" .. table.concat(parts, ", ") .. ")") or ""))
        return true
    elseif d.cat == "ammo" then
        if d.ammoType == "__ACTIVE__" then
            local w = ply:GetActiveWeapon()
            local aid = IsValid(w) and w:GetPrimaryAmmoType() or -1
            if not aid or aid < 0 then E.Notify(ply, "Возьмите в руки оружие с патронами!", "err"); return false end
            local clip = math.max(1, w:GetMaxClip1() or 20)
            ply:GiveAmmo(math.min(90, clip * 2), aid, true)
            it.amt = it.amt - 1
            if it.amt <= 0 then G.RemoveItem(g, uid) end
            ply:EmitSound("items/ammo_pickup.wav", 65, 100, 0.85)
            E.Notify(ply, "Заряжено: " .. d.name)
            return true
        elseif d.ammoType == "Grenade" then
            ply:Give("weapon_frag", true)
            ply:GiveAmmo(it.amt, "Grenade", true)
            G.RemoveItem(g, uid)
            ply:EmitSound("items/ammo_pickup.wav", 65, 100, 0.85)
            E.Notify(ply, "Гранаты готовы к броску!")
            return true
        else
            -- Обычные коробки патронов теперь набивают настоящие магазины (или россыпью в трубчатые дробовики/револьверы на [R])!
            local cal = d.caliber or d.ammoType or ""
            if d.isSpeedloader then
                E.Notify(ply, "Держите Спидлоадер в инвентаре — он мгновенно набивает любой магазин!")
            else
                E.Notify(ply, "Перетащите патроны (" .. cal .. ") на магазин (или ПКМ по магазину → Зарядить). Трубчатые дробовики: держите в разгрузке и жмите [R]!", "err")
            end
            return false
        end
    end
    return false
end

local function syncContainerChanged(ply, contName)
    if contName ~= "container" then return end
    local cont = E.OpenContainers[ply]
    if not cont or not IsValid(cont.ent) then return end
    -- КООП: у всех, кто держит этот же контейнер открытым, обновляем окно сразу
    if E.SyncContainerViewers then E.SyncContainerViewers(cont.ent) end
    if cont.ent.OnExtContainerChanged then cont.ent:OnExtContainerChanged(cont.grid) end
    if cont.grid and #cont.grid.items == 0 then
        if cont.ent.OnExtContainerEmpty then cont.ent:OnExtContainerEmpty() end
    end
end

local function handleQuickUse(ply, idx)
    local prof = E.GetProfile(ply)
    if not prof or not ply:Alive() then return end
    idx = math.Clamp(math.floor(tonumber(idx) or 0), 1, 4)
    E.PruneHotbar(prof)
    local uid = prof.hotbar and prof.hotbar[tostring(idx)]
    if isstring(uid) and uid ~= "" then
        local it, gName = findQuickItem(prof, uid)
        if it and gName then
            useItem(ply, gName, it.uid)
            E.PruneHotbar(prof)
            E.SyncPlayer(ply)
            return
        end
    end
    E.Notify(ply, "Быстрый слот [" .. (idx + 4) .. "] пуст — перетащите предмет из карманов/разгрузки или нажмите ПКМ → Быстрый слот.", "err")
end

E.InvOpenPlys = E.InvOpenPlys or {}
E.UIBlockUntil = E.UIBlockUntil or {}

hook.Add("StartCommand", "ZDF_Ext_BlockAttackServer", function(ply, cmd)
    if E.InvOpenPlys[ply] or CurTime() < (E.UIBlockUntil[ply] or 0) then
        cmd:RemoveKey(IN_ATTACK)
        cmd:RemoveKey(IN_ATTACK2)
        cmd:RemoveKey(IN_RELOAD)
        cmd:RemoveKey(IN_ZOOM)
    end
end)

hook.Add("PlayerDisconnected", "ZDF_Ext_ClearInvOpenDisc", function(ply)
    E.InvOpenPlys[ply] = nil
    E.UIBlockUntil[ply] = nil
end)

hook.Add("PlayerSpawn", "ZDF_Ext_ClearInvOpenSpawn", function(ply)
    E.InvOpenPlys[ply] = nil
end)

net.Receive("ZDF_Ext_Action", function(_, ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local act = net.ReadString()
    local prof = E.GetProfile(ply)
    if not prof then return end

    if act == "ui_open" then
        E.InvOpenPlys[ply] = true
        return
    elseif act == "close" then
        E.OpenContainers[ply] = nil
        E.InvOpenPlys[ply] = nil
        E.UIBlockUntil[ply] = CurTime() + 0.35
        return
    elseif act == "sync" then
        E.SyncPlayer(ply)
        return
    elseif act == "quickuse" then
        local idx = net.ReadUInt(4)
        handleQuickUse(ply, idx)
        return
    elseif act == "hotbar_set" then
        local idx = math.Clamp(net.ReadUInt(4), 1, 4)
        local uid = net.ReadString()
        local fromName = net.ReadString()
        if fromName ~= "pockets" and fromName ~= "rig" then
            local _, realG = findQuickItem(prof, uid)
            if not realG then
                E.Notify(ply, "На быстрый доступ можно ставить только предметы из карманов или разгрузки!", "err")
                return
            end
            fromName = realG
        end
        local it, foundG, def = findQuickItem(prof, uid)
        if not it or not foundG or not def then
            E.Notify(ply, "Этот предмет нельзя назначить на быстрый доступ (нужна медицина, еда, граната или спец. патроны в карманах/разгрузке).", "err")
            return
        end
        if not istable(prof.hotbar) then prof.hotbar = {} end
        for i = 1, 4 do
            if prof.hotbar[tostring(i)] == uid then prof.hotbar[tostring(i)] = nil end
        end
        prof.hotbar[tostring(idx)] = uid
        E.PruneHotbar(prof)
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.Notify(ply, string.format("Слот [%d]: %s", idx + 4, def.name or it.id))
        E.SyncPlayer(ply)
        return
    elseif act == "hotbar_clear" then
        local idx = math.Clamp(net.ReadUInt(4), 1, 4)
        if istable(prof.hotbar) then prof.hotbar[tostring(idx)] = nil end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.Notify(ply, string.format("Быстрый слот [%d] очищен.", idx + 4))
        E.SyncPlayer(ply)
        return
    elseif act == "select_slot" then
        local target = net.ReadString()
        if not ply:Alive() then return end
        local cls
        if target == "frag" then
            local owned = {}
            for _, ow in ipairs(ply:GetWeapons()) do
                if hasOwnedGrenadeAmmo(ply, ow) then owned[#owned + 1] = ow:GetClass() end
            end
            if #owned > 0 then
                table.sort(owned)
                local cur = IsValid(ply:GetActiveWeapon()) and ply:GetActiveWeapon():GetClass() or ""
                local idx = 1
                for i, c in ipairs(owned) do
                    if c == cur then idx = (i % #owned) + 1; break end
                end
                cls = owned[idx]
            end
        elseif target == "tools" then
            local cur = IsValid(ply:GetActiveWeapon()) and ply:GetActiveWeapon():GetClass() or ""
            if cur == "weapon_physgun" and ply:HasWeapon("gmod_tool") then cls = "gmod_tool"
            elseif ply:HasWeapon("weapon_physgun") then cls = "weapon_physgun"
            elseif ply:HasWeapon("gmod_tool") then cls = "gmod_tool" end
        else
            local it = prof.equip and prof.equip[target]
            if it and E.IsWeaponItem(it.id) then cls = E.WeaponClassOf(it.id) end
        end
        if cls and ply:HasWeapon(cls) then
            local aw = ply:GetActiveWeapon()
            if IsValid(aw) and aw:GetClass() ~= cls then ply._zdfLastWeapon = aw:GetClass() end
            ply:SelectWeapon(cls)
        end
        return
    end

    if not ply:Alive() then return end

    if act == "move" then
        local fromName = net.ReadString()
        local uid      = net.ReadString()
        local toName   = net.ReadString()
        local tx       = net.ReadUInt(6)
        local ty       = net.ReadUInt(6)
        local rot      = net.ReadBool()
        local tp       = math.max(1, net.ReadUInt(6) or 1)

        local fg = E.GetGridFor(ply, fromName)
        local tg = E.GetGridFor(ply, toName)
        if not fg or not tg then E.SyncPlayer(ply); return end
        if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
        local it = G.FindItem(fg, uid)
        if not it then E.SyncPlayer(ply); return end
        local w, h = G.GetDims(it, rot)

        -- Защита от вкладывания контейнера в самого себя / внутрь собственного потомка / превышения глубины
        if string.StartWith(toName, "case:") then
            local targetUid = string.sub(toName, 6)
            local targetCase, _, _, targetDepth = G.FindCaseInProfile(prof, targetUid)
            if not targetCase then
                E.SyncPlayer(ply); return
            end
            if it.uid == targetUid or (it.inner and G.HasUidInside and G.HasUidInside(it.inner, targetUid)) then
                E.Notify(ply, "Нельзя положить контейнер внутрь самого себя!", "err")
                E.SyncPlayer(ply)
                return
            end
            if E.IsCaseItem and E.IsCaseItem(it.id) and targetCase.inner and targetCase.inner.caseId then
                E.Notify(ply, "Нельзя класть кейс внутрь кейса!", "err")
                E.SyncPlayer(ply)
                return
            end
            if E.IsOpenableContainer and E.IsOpenableContainer(it.id) and (targetDepth or 1) >= 4 then
                E.Notify(ply, "Превышена макс. глубина вложенности (4)!", "err")
                E.SyncPlayer(ply)
                return
            end
        end

        -- Проверка правил подсумка / кейса / разгрузки
        if fromName ~= toName then
            local okAllow, whyAllow = G.GridAllowsItem(tg, it.id)
            if not okAllow then
                if whyAllow == "pouch_deny" then
                    E.Notify(ply, "В защищённый подсумок нельзя класть оружие, броню, разгрузки и рюкзаки!", "err")
                elseif whyAllow == "rig_deny" then
                    E.Notify(ply, "В разгрузку нельзя класть другие разгрузки, рюкзаки и подсумки!", "err")
                elseif whyAllow == "case_deny" and tg.caseId and E.CASES and E.CASES[tg.caseId] then
                    local c = E.CASES[tg.caseId]
                    E.Notify(ply, string.format("«%s» принимает %s!", c.name, c.acceptLabel or "только профильные предметы"), "err")
                else
                    E.Notify(ply, "Этот предмет не подходит для данного контейнера!", "err")
                end
                E.SyncPlayer(ply)
                return
            end
        end

        -- Проверка перегруза при заборе ИЗ контейнера или схрона
        if fromName ~= toName and (fromName == "container" or fromName == "stash") and (toName == "pockets" or toName == "rig" or toName == "backpack" or toName == "pouch") then
            local wSoft, wMax = getPlayerWeightLimits(ply)
            local wi = G.WeightInfo(G.CalcProfileWeight(prof), wSoft, wMax)
            if not wi.pickup then E.Notify(ply, "Критический перегруз! Выбросьте лишнее.", "err"); E.SyncPlayer(ply); return end
        end

        -- Перетаскивание коробки/патронов на магазин (работает И внутри одного контейнера, И между ними!)
        local moveDef = E.GetDef(it.id)
        if moveDef and moveDef.cat == "ammo" and not moveDef.isSpeedloader and tx >= 1 and ty >= 1 then
            for _, other in ipairs(tg.items) do
                if other.uid ~= uid and E.IsMagItem(other.id) and ((not tg.layoutId) or (other.p or 1) == tp) then
                    local ow, oh = G.GetDims(other)
                    if tx >= other.x and tx < other.x + ow and ty >= other.y and ty < other.y + oh then
                        if moveDef.isAmmoBox then
                            E.Notify(ply, "Сначала распакуйте коробку с патронами (ПКМ → Распаковать или двойной клик)!", "err")
                            E.SyncPlayer(ply)
                            return
                        end
                        if E.StartMagPack then E.StartMagPack(ply, toName, other.uid, fromName, it.uid) end
                        return
                    end
                end
            end
        end

        -- Авто-помещение при сбросе на закрытый кейс / контейнер (шприц -> кейс инъекторов и т.п.)
        local autoPlace = (tx == 0 or ty == 0)
        if not autoPlace and tx >= 1 and ty >= 1 then
            for _, other in ipairs(tg.items) do
                if other.uid ~= uid and E.IsOpenableContainer and E.IsOpenableContainer(other.id) and ((not tg.layoutId) or (other.p or 1) == tp) then
                    local ow, oh = G.GetDims(other)
                    if tx >= other.x and tx < other.x + ow and ty >= other.y and ty < other.y + oh then
                        local candCase, _, _, candDepth = G.FindCaseInProfile(prof, other.uid)
                        if candCase and candCase.inner and not (it.inner and G.HasUidInside and G.HasUidInside(it.inner, other.uid)) then
                            local sp = E.GetContainerSpec and E.GetContainerSpec(other.id) or nil
                            local caseBlock = (sp and sp.caseId and E.IsCaseItem and E.IsCaseItem(it.id))
                            local depthBlock = (E.IsOpenableContainer(it.id) and (candDepth or 1) >= 4)
                            local okAllow = (not caseBlock) and (not depthBlock) and G.GridAllowsItem(candCase.inner, it.id)
                            if okAllow then
                                toName = "case:" .. other.uid
                                tg = candCase.inner
                                autoPlace = true
                                break
                            end
                        end
                    end
                end
            end
        end

        if autoPlace and fromName ~= toName then
            local origAmt = math.max(1, math.floor(tonumber(it.amt) or 1))
            local okAdd, whyAdd = G.AddItem(tg, it)
            if okAdd then
                G.RemoveItem(fg, uid)
                if E.PlayUISound then E.PlayUISound("item_pickup", ply) end
            elseif (it.amt or 0) < origAmt then
                E.Notify(ply, "Часть стака сложена в контейнер (остальное не поместилось).")
            else
                if whyAdd == "case_deny" and tg.caseId and E.CASES and E.CASES[tg.caseId] then
                    local c = E.CASES[tg.caseId]
                    E.Notify(ply, string.format("«%s» принимает %s!", c.name, c.acceptLabel or "только профильные предметы"), "err")
                else
                    local cName = (tg.caseId and E.CASES and E.CASES[tg.caseId] and E.CASES[tg.caseId].name) or "контейнер"
                    E.Notify(ply, string.format("В «%s» нет свободного места!", cName), "err")
                end
            end
            syncContainerChanged(ply, fromName)
            syncContainerChanged(ply, toName)
            if E.IsSafeHub(ply) then E.SaveProfile(ply) end
            E.SyncPlayer(ply)
            return
        end

        -- Если перетащили внутри той же сетки (сначала пытаемся объединить одинаковые стаки!)
        if fromName == toName then
            local stacked = false
            local d = moveDef
            if d and (d.maxStack or 1) > 1 then
                for _, other in ipairs(tg.items) do
                    if other.uid ~= uid and other.id == it.id and (other.amt or 1) < d.maxStack and ((not tg.layoutId) or (other.p or 1) == tp) then
                        local ow, oh = G.GetDims(other)
                        if tx >= other.x and tx < other.x + ow and ty >= other.y and ty < other.y + oh then
                            local add = math.min(d.maxStack - (other.amt or 1), it.amt or 1)
                            other.amt = (other.amt or 1) + add
                            it.amt = (it.amt or 1) - add
                            if it.amt <= 0 then G.RemoveItem(fg, uid) end
                            stacked = true
                            break
                        end
                    end
                end
            end
            if not stacked and G.CanPlace(tg, tx, ty, w, h, uid, tp) then
                it.x, it.y, it.rot, it.p = tx, ty, rot, tg.layoutId and tp or 1
            end
        else
            -- Попытка стака в целевой точке
            local d = moveDef
            local stacked = false
            if d and (d.maxStack or 1) > 1 then
                for _, other in ipairs(tg.items) do
                    if other.id == it.id and other.amt < d.maxStack and ((not tg.layoutId) or (other.p or 1) == tp) then
                        local ow, oh = G.GetDims(other)
                        if tx >= other.x and tx < other.x + ow and ty >= other.y and ty < other.y + oh then
                            local add = math.min(d.maxStack - other.amt, it.amt)
                            other.amt = other.amt + add
                            it.amt = it.amt - add
                            if it.amt <= 0 then G.RemoveItem(fg, uid) end
                            stacked = true
                            break
                        end
                    end
                end
            end
            if not stacked then
                if G.CanPlace(tg, tx, ty, w, h, nil, tp) then
                    G.RemoveItem(fg, uid)
                    it.x, it.y, it.rot, it.p = tx, ty, rot, tg.layoutId and tp or 1
                    tg.items[#tg.items + 1] = it
                elseif string.StartWith(toName, "case:") then
                    -- Открытый кейс: если бросили на занятую клетку, аккуратно докладываем в первую свободную (или стакаем)!
                    local origAmt = math.max(1, math.floor(tonumber(it.amt) or 1))
                    local okAdd = G.AddItem(tg, it)
                    if okAdd then
                        G.RemoveItem(fg, uid)
                    elseif (it.amt or 0) < origAmt then
                        E.Notify(ply, "Часть стака сложена в кейс (остальное не поместилось).")
                    else
                        E.Notify(ply, "В кейсе нет свободного места!", "err")
                    end
                else
                    E.Notify(ply, "Нет места в этих ячейках!", "err")
                end
            end
        end
        syncContainerChanged(ply, fromName)
        syncContainerChanged(ply, toName)
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)

    elseif act == "equip" then
        local fromName = net.ReadString()
        local uid      = net.ReadString()
        local slotId   = net.ReadString()
        local slotInfo = E.SLOT_BY_ID[slotId]
        local fg = E.GetGridFor(ply, fromName)
        if not slotInfo or not fg then return end
        if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
        local it = G.FindItem(fg, uid)
        if not it then return end
        local d = E.GetDef(it.id)
        if not d or d.slot ~= slotInfo.accepts then
            E.Notify(ply, "Этот предмет не подходит в слот " .. slotInfo.name, "err")
            return
        end
        local isContSlot = (slotId == "rig" or slotId == "backpack" or slotId == "pouch")
        local prev = prof.equip[slotId]
        local prevItems = nil
        if isContSlot and prev and prof[slotId] and prof[slotId].items and #prof[slotId].items > 0 then
            -- Упаковываем содержимое снимаемого рюкзака/разгрузки/подсумка прямо внутрь него!
            prevItems = table.Copy(prof[slotId].items)
            prev.inner = {
                w = prof[slotId].w,
                h = prof[slotId].h,
                layoutId = prof[slotId].layoutId,
                isPouch = prof[slotId].isPouch,
                allowAll = prof[slotId].allowAll,
                kind = slotId,
                items = prevItems,
            }
        end
        local incomingInner = (isContSlot and it.inner and istable(it.inner.items)) and table.Copy(it.inner.items) or nil
        G.RemoveItem(fg, uid)
        it.inner = nil
        prof.equip[slotId] = it
        if prev then
            if not G.AddItem(fg, prev) then
                -- Откат если старая вещь не помещается обратно
                if incomingInner then
                    local sp = E.GetContainerSpec and E.GetContainerSpec(it.id) or nil
                    it.inner = { w = sp and sp.gridW or 0, h = sp and sp.gridH or 0, layoutId = sp and sp.layoutId, isPouch = sp and sp.isPouch, allowAll = sp and sp.allowAll, kind = slotId, items = incomingInner }
                end
                prev.inner = nil
                prof.equip[slotId] = prev
                G.AddItem(fg, it)
                E.Notify(ply, "Нет места для снятого предмета!", "err")
                return
            end
        end
        if isContSlot then
            prof[slotId].items = {}
        end
        G.SyncContainerSizes(prof)
        if isContSlot and incomingInner and #incomingInner > 0 then
            for _, sub in ipairs(incomingInner) do
                local iw, ih = G.GetDims(sub)
                if G.CanPlace(prof[slotId], sub.x or 1, sub.y or 1, iw, ih, nil, sub.p or 1) then
                    prof[slotId].items[#prof[slotId].items + 1] = sub
                else
                    G.AddItem(prof[slotId], sub)
                end
            end
        end
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        syncContainerChanged(ply, fromName)
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)

    elseif act == "unequip" then
        local slotId = net.ReadString()
        local toName = net.ReadString()
        local slotInfo = E.SLOT_BY_ID[slotId]
        local tg = E.GetGridFor(ply, toName)
        if not slotInfo or not tg then return end
        local it = prof.equip[slotId]
        if not it then return end
        if toName == slotId then return end
        local isContSlot = (slotId == "rig" or slotId == "backpack" or slotId == "pouch")
        -- Запрещаем снимать непустую сумку прямо внутрь другой разгрузки (правило EFT)
        if isContSlot and string.StartWith(toName, "case:") then
            local tc, _, _, tDep = G.FindCaseInProfile(prof, string.sub(toName, 6))
            if not tc or (tDep or 1) >= 4 then
                E.Notify(ply, "Нельзя вложить глубже уровня 4!", "err")
                return
            end
            local okAllow = G.GridAllowsItem(tg, it.id)
            if not okAllow then
                E.Notify(ply, "Этот контейнер сюда не подходит!", "err")
                return
            end
        end
        -- Сохраняем всё содержимое снимаемой разгрузки/рюкзака/подсумка прямо в item.inner!
        if isContSlot and prof[slotId] and prof[slotId].items and #prof[slotId].items > 0 then
            it.inner = {
                w = prof[slotId].w,
                h = prof[slotId].h,
                layoutId = prof[slotId].layoutId,
                isPouch = prof[slotId].isPouch,
                kind = slotId,
                items = table.Copy(prof[slotId].items),
            }
        else
            it.inner = nil
        end
        if not G.AddItem(tg, it) then
            it.inner = nil
            E.Notify(ply, "Нет места в целевом контейнере!", "err")
            return
        end
        if isContSlot and prof[slotId] then
            prof[slotId].items = {}
        end
        if E.CaptureWeaponClips then E.CaptureWeaponClips(ply) end
        prof.equip[slotId] = nil
        G.SyncContainerSizes(prof)
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        syncContainerChanged(ply, toName)
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)

    elseif act == "gear_mod" then
        local targetFrom = net.ReadString() -- "equip" или имя сетки / "case:<uid>"
        local targetUid  = net.ReadString() -- slotId если "equip", иначе uid предмета
        local slotKey    = net.ReadString() -- "plate_front" / "visor" / "nvg" / ...
        local modFrom    = net.ReadString() -- "" для снятия, иначе откуда берём плиту/обвес
        local modUid     = net.ReadString() -- "" для снятия, иначе uid плиты/обвеса
        local gearIt = G.FindItemAnywhere(prof, targetFrom, targetUid)
        if not gearIt or not E.IsGearModdable or not E.IsGearModdable(gearIt.id) then
            E.SyncPlayer(ply); return
        end
        local slots = E.GetGearSlots(gearIt.id)
        local validSlot = false
        for _, sl in ipairs(slots or {}) do
            if sl.key == slotKey then validSlot = true; break end
        end
        if not validSlot then E.SyncPlayer(ply); return end
        gearIt.gearMods = istable(gearIt.gearMods) and gearIt.gearMods or {}
        local curModId = gearIt.gearMods[slotKey]

        if modUid == "" then
            -- Снятие плиты / обвеса
            if not curModId or curModId == "" then E.SyncPlayer(ply); return end
            local outIt = G.NewItem(curModId, 1)
            local placed = false
            local allowStash = E.IsSafeHub and E.IsSafeHub(ply)
            local order = allowStash and { "backpack", "rig", "pockets", "stash" } or { "backpack", "rig", "pockets" }
            for _, gn in ipairs(order) do
                if prof[gn] and G.AddItem(prof[gn], outIt) then placed = true; break end
            end
            if not placed then
                E.Notify(ply, "Нет места, чтобы снять модуль/плиту!", "err")
                E.SyncPlayer(ply); return
            end
            gearIt.gearMods[slotKey] = nil
            if next(gearIt.gearMods) == nil then gearIt.gearMods = nil end
            E.SyncArmor(ply)
            if E.IsSafeHub(ply) then E.SaveProfile(ply) end
            E.SyncPlayer(ply)
        else
            -- Установка плиты / обвеса из указанной сетки
            local fg = E.GetGridFor(ply, modFrom)
            if not fg then E.SyncPlayer(ply); return end
            local modIt = G.FindItem(fg, modUid)
            if not modIt or not E.GearSlotAllows(gearIt.id, slotKey, modIt.id) then
                E.Notify(ply, "Эта плита/обвес не подходит в этот слот!", "err")
                E.SyncPlayer(ply); return
            end
            if curModId and curModId ~= "" then
                local backIt = G.NewItem(curModId, 1)
                if not G.AddItem(fg, backIt) then
                    local placed = false
                    local order = (E.IsSafeHub and E.IsSafeHub(ply)) and { "backpack", "rig", "pockets", "stash" } or { "backpack", "rig", "pockets" }
                    for _, gn in ipairs(order) do
                        if prof[gn] and G.AddItem(prof[gn], backIt) then placed = true; break end
                    end
                    if not placed then
                        E.Notify(ply, "Нет места для снятия старой плиты/обвеса!", "err")
                        E.SyncPlayer(ply); return
                    end
                end
            end
            if (modIt.amt or 1) > 1 then
                modIt.amt = modIt.amt - 1
            else
                G.RemoveItem(fg, modUid)
            end
            gearIt.gearMods[slotKey] = modIt.id
            E.SyncArmor(ply)
            if E.IsSafeHub(ply) then E.SaveProfile(ply) end
            E.SyncPlayer(ply)
        end

    elseif act == "use" then
        local fromName   = net.ReadString()
        local uid        = net.ReadString()
        local targetPart = net.ReadString()
        local reqAmt     = net.ReadUInt(16)
        if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
        if useItem(ply, fromName, uid, targetPart, reqAmt) then
            syncContainerChanged(ply, fromName)
            if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        end
        E.SyncPlayer(ply)

    elseif act == "drop" then
        local fromName = net.ReadString()
        local uid      = net.ReadString()
        local pos, vel = E.ComputeSafeDrop(ply, 110)
        if fromName == "equip" then
            if E.CaptureWeaponClips then E.CaptureWeaponClips(ply) end
            local it = prof.equip[uid]
            if not it then return end
            local ed = E.GetDef(it.id)
            if uid == "pouch" or (ed and ed.cat == "pouch") then
                E.Notify(ply, "Защищённый подсумок нельзя выбросить!", "err")
                return
            end
            if (uid == "rig" and not containerIsEmpty(prof.rig)) or (uid == "backpack" and not containerIsEmpty(prof.backpack)) or (uid == "pouch" and not containerIsEmpty(prof.pouch)) then
                E.Notify(ply, "Сначала освободите содержимое!", "err")
                return
            end
            prof.equip[uid] = nil
            G.SyncContainerSizes(prof)
            E.SyncWeapons(ply)
            E.SyncArmor(ply)
            E.SpawnWorldItem(pos, vel, it, ply)
        else
            local fg = E.GetGridFor(ply, fromName)
            if not fg then return end
            if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
            local chk = G.FindItem(fg, uid)
            if not chk then return end
            local cd = E.GetDef(chk.id)
            if cd and cd.cat == "pouch" then
                E.Notify(ply, "Защищённый подсумок нельзя выбросить!", "err")
                return
            end
            local it = G.RemoveItem(fg, uid)
            if not it then return end
            E.SpawnWorldItem(pos, vel, it, ply)
            syncContainerChanged(ply, fromName)
        end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)

    elseif act == "split" then
        local fromName = net.ReadString()
        local uid      = net.ReadString()
        local reqAmt   = net.ReadUInt(10)
        local fg = E.GetGridFor(ply, fromName)
        if not fg then return end
        if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
        local it = G.FindItem(fg, uid)
        if not it then return end
        local d = E.GetDef(it.id)
        local cur = math.floor(tonumber(it.amt) or 1)
        if not d or cur < 2 then return end
        local take = (reqAmt > 0 and reqAmt < cur) and reqAmt or math.floor(cur / 2)
        take = math.Clamp(take, 1, cur - 1)

        local newIt = G.NewItem(it.id, take)
        if not newIt then return end
        -- Сначала ищем свободное место в том же контейнере (НЕ сливая обратно в исходный стак!)
        local targetName, targetGrid = fromName, fg
        local sx, sy, srot, sp = G.FindSpace(fg, newIt)
        if not sx then
            local fallbacks = E.IsSafeHub(ply) and { "stash", "pockets", "rig", "backpack" } or { "pockets", "rig", "backpack" }
            for _, gn in ipairs(fallbacks) do
                if gn ~= fromName then
                    local gg = E.GetGridFor(ply, gn)
                    if gg then
                        sx, sy, srot, sp = G.FindSpace(gg, newIt)
                        if sx then targetName, targetGrid = gn, gg; break end
                    end
                end
            end
        end
        if not sx then
            E.Notify(ply, "Нет свободного места для разделения стака!", "err")
            return
        end
        it.amt = cur - take
        newIt.x, newIt.y, newIt.rot, newIt.p = sx, sy, srot and true or false, (targetGrid.layoutId and (sp or 1)) or 1
        targetGrid.items[#targetGrid.items + 1] = newIt
        ply:EmitSound("items/ammo_pickup.wav", 62, 110, 0.7)
        syncContainerChanged(ply, fromName)
        if targetName ~= fromName then syncContainerChanged(ply, targetName) end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)

    elseif act == "takeall" then
        local cont = E.OpenContainers[ply]
        if not cont or not IsValid(cont.ent) or not cont.grid then return end
        local moved = 0
        local hiddenLeft = 0
        for i = #cont.grid.items, 1, -1 do
            local it = cont.grid.items[i]
            if not E.IsContainerItemRevealed(ply, cont.ent, it.uid) then
                hiddenLeft = hiddenLeft + 1
            else
                local wSoft, wMax = getPlayerWeightLimits(ply)
                local wi = G.WeightInfo(G.CalcProfileWeight(prof), wSoft, wMax)
                if not wi.pickup then E.Notify(ply, "Критический перегруз!", "err"); break end
                local ok = false
                local d = E.GetDef(it.id)
                if d and d.slot and d.slot ~= "none" and d.slot ~= "primary" and E.SLOT_BY_ID and E.SLOT_BY_ID[d.slot] and not prof.equip[d.slot] then
                    prof.equip[d.slot] = it; ok = true
                    if d.slot == "armor" or d.slot == "helmet" or d.slot == "facecover" or d.slot == "headset" or d.slot == "nvg" or d.slot == "eyewear" or d.slot == "armband" then E.SyncArmor(ply)
                    elseif d.slot == "rig" or d.slot == "backpack" or d.slot == "pouch" then G.SyncContainerSizes(prof)
                    else E.SyncWeapons(ply) end
                end
                if not ok then
                    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
                        local g = G.GetContainer(prof, gn)
                        if g and g.w > 0 and G.AddItem(g, it) then ok = true; break end
                    end
                end
                if ok then
                    table.remove(cont.grid.items, i)
                    moved = moved + 1
                end
            end
        end
        syncContainerChanged(ply, "container")
        if moved > 0 then
            E.Notify(ply, "Подобрано предметов: " .. moved .. ((hiddenLeft > 0) and (" (ещё не обыскано: " .. hiddenLeft .. ")") or ""))
        elseif hiddenLeft > 0 then
            E.Notify(ply, "Контейнер ещё обыскивается — дождитесь обнаружения предметов!", "err")
        else
            E.Notify(ply, "Нет места или перегруз!", "err")
        end
        E.SyncPlayer(ply)

    elseif act == "quickmove" then
        local fromName   = net.ReadString()
        local uid        = net.ReadString()
        local targetHint = net.ReadString() or ""
        local hasHintCase = string.StartWith(targetHint, "case:") and #targetHint > 5
        local hintCaseUid = hasHintCase and string.sub(targetHint, 6) or nil
        local inBunker   = E.IsSafeHub(ply)
        local cont       = E.OpenContainers[ply]
        local hasCont    = cont and IsValid(cont.ent) and cont.grid ~= nil

        local function tryPlaceInGrid(targetName, itObj)
            local tg = E.GetGridFor(ply, targetName)
            if not tg or tg.w <= 0 then return false, "no_grid" end
            local def = E.GetDef(itObj.id)
            local maxS = def and math.max(1, def.maxStack or 1) or 1
            local startAmt = math.max(1, math.floor(tonumber(itObj.amt) or 1))
            local ok, why = G.AddItem(tg, itObj)
            if ok then return true, why, targetName end
            -- Если часть стака влилась в неполный стак целевого контейнера — фиксируем частичный перенос!
            if maxS > 1 and (itObj.amt or 0) < startAmt then
                return true, "partial", targetName
            end
            return false, why or "no_space"
        end

        local function tryFreeEquip(itObj)
            local d = E.GetDef(itObj.id)
            if not d or not d.slot or d.slot == "none" then return nil end
            if d.slot == "primary" then
                if not prof.equip.primary1 then return "primary1" end
                if not prof.equip.primary2 then return "primary2" end
                return nil
            end
            if not prof.equip[d.slot] then return d.slot end
            return nil
        end

        local function applyEquipSync(slotId)
            if slotId == "armor" or slotId == "helmet" or slotId == "facecover" or slotId == "headset" or slotId == "nvg" or slotId == "eyewear" or slotId == "armband" then
                E.SyncArmor(ply)
            elseif slotId == "rig" or slotId == "backpack" or slotId == "pouch" then
                G.SyncContainerSizes(prof)
            else
                E.SyncWeapons(ply)
            end
        end

        if fromName == "equip" then
            local slotId = uid
            local slotInfo = E.SLOT_BY_ID[slotId]
            local it = slotInfo and prof.equip[slotId] or nil
            if not it then return end
            if (slotId == "rig" and not containerIsEmpty(prof.rig)) or (slotId == "backpack" and not containerIsEmpty(prof.backpack)) or (slotId == "pouch" and not containerIsEmpty(prof.pouch)) then
                E.Notify(ply, "Сначала выложите содержимое разгрузки/рюкзака/подсумка!", "err")
                return
            end
            local targets = {}
            local hintFailMsg = nil
            if hasHintCase then
                if it.uid == hintCaseUid or (it.inner and G.HasUidInside and G.HasUidInside(it.inner, hintCaseUid)) then
                    E.Notify(ply, "Нельзя положить контейнер внутрь самого себя!", "err")
                    return
                end
                local htg = E.GetGridFor(ply, targetHint)
                if htg and htg.caseId and E.IsCaseItem and E.IsCaseItem(it.id) then
                    E.Notify(ply, "Нельзя класть кейс внутрь другого кейса!", "err")
                    return
                end
                targets = { targetHint }
                hintFailMsg = "Не помещается или не подходит для открытого контейнера!"
            else
                if hasCont then targets[#targets + 1] = "container" end
                if inBunker then targets[#targets + 1] = "stash" end
                targets[#targets + 1] = "backpack"
                targets[#targets + 1] = "rig"
                targets[#targets + 1] = "pockets"
            end
            local placedName = nil
            for _, tn in ipairs(targets) do
                if tn ~= slotId then
                    local ok, why = tryPlaceInGrid(tn, it)
                    if ok then placedName = tn; break end
                    if hasHintCase then
                        if why == "case_deny" or why == "pouch_deny" or why == "rig_deny" then
                            hintFailMsg = "Этот предмет нельзя положить в открытый контейнер!"
                        elseif why == "no_space" then
                            hintFailMsg = "В открытом контейнере нет свободного места!"
                        end
                    end
                end
            end
            if not placedName then
                E.Notify(ply, hintFailMsg or "Нет свободного места для снятия!", "err")
                return
            end
            if E.CaptureWeaponClips then E.CaptureWeaponClips(ply) end
            prof.equip[slotId] = nil
            applyEquipSync(slotId)
            syncContainerChanged(ply, placedName)
            if E.PlayUISound then
                local sndKey = (slotId == "helmet" and "helmet_equip") or (slotId == "armor" and "armor_equip") or (slotId == "facecover" and "facecover_equip") or "equip_gear"
                E.PlayUISound(sndKey, ply)
            end
            if inBunker then E.SaveProfile(ply) end
            E.SyncPlayer(ply)
            return
        end

        local fg = E.GetGridFor(ply, fromName)
        if not fg then return end
        if not E.CanTakeFromContainer(ply, fromName, uid) then E.SyncPlayer(ply); return end
        local it = G.FindItem(fg, uid)
        if not it then return end
        local d = E.GetDef(it.id)
        if not d then return end

        -- Проверка перегруза только при заборе из лут-ящика в инвентарь
        if fromName == "container" then
            local wSoft, wMax = getPlayerWeightLimits(ply)
            local wi = G.WeightInfo(G.CalcProfileWeight(prof), wSoft, wMax)
            if not wi.pickup then
                E.Notify(ply, "Критический перегруз!", "err")
                return
            end
        end

        local isCombatUtility = (d.cat == "mag" or d.cat == "ammo" or d.cat == "med" or d.isGrenade)
        local targets = {}
        local allowAutoEquip = false
        local hintFailMsg = nil

        -- Если открыто окно хранилища (кейс/рюкзак/разгрузка) и кликнули ВНЕ него:
        -- Shift+ЛКМ кидает предмет СТРОГО только в это выбранное окно!
        if hasHintCase and fromName ~= targetHint then
            if it.uid == hintCaseUid or (it.inner and G.HasUidInside and G.HasUidInside(it.inner, hintCaseUid)) then
                E.Notify(ply, "Нельзя положить контейнер внутрь самого себя!", "err")
                return
            end
            local htg = E.GetGridFor(ply, targetHint)
            if not htg or htg.w <= 0 then
                E.Notify(ply, "Открытый контейнер недоступен!", "err")
                return
            end
            if htg.caseId and E.IsCaseItem and E.IsCaseItem(it.id) then
                E.Notify(ply, "Нельзя класть кейс внутрь другого кейса!", "err")
                return
            end
            targets = { targetHint }
            hintFailMsg = "В открытом контейнере нет свободного места!"
        elseif fromName == "container" or fromName == "stash" then
            allowAutoEquip = true
            if isCombatUtility then
                targets = { "rig", "pockets", "backpack" }
            else
                targets = { "backpack", "rig", "pockets" }
            end
        elseif fromName == "pockets" or fromName == "rig" or fromName == "backpack" or fromName == "pouch" or string.StartWith(fromName, "case:") then
            if hasCont then
                targets = { "container" }
            elseif inBunker then
                targets = { "stash" }
            else
                allowAutoEquip = true
                if fromName == "pouch" or string.StartWith(fromName, "case:") then
                    targets = { "rig", "pockets", "backpack" }
                elseif fromName == "backpack" then
                    targets = { "rig", "pockets" }
                elseif fromName == "rig" then
                    targets = { "backpack", "pockets" }
                else
                    targets = { "rig", "backpack" }
                end
            end
        end

        if allowAutoEquip then
            local freeSlot = tryFreeEquip(it)
            if freeSlot then
                G.RemoveItem(fg, uid)
                prof.equip[freeSlot] = it
                applyEquipSync(freeSlot)
                syncContainerChanged(ply, fromName)
                if E.PlayUISound then
                    local sndKey = (freeSlot == "helmet" and "helmet_equip") or (freeSlot == "armor" and "armor_equip") or (freeSlot == "facecover" and "facecover_equip") or "equip_gear"
                    E.PlayUISound(sndKey, ply)
                end
                if inBunker then E.SaveProfile(ply) end
                E.SyncPlayer(ply)
                return
            end
        end

        local movedTo, partial = nil, false
        local lastWhy = nil
        local origAmt = math.max(1, math.floor(tonumber(it.amt) or 1))
        for _, tn in ipairs(targets) do
            local tg = E.GetGridFor(ply, tn)
            if tg and tg ~= fg and tg.w > 0 then
                local ok, why = tryPlaceInGrid(tn, it)
                if ok then
                    movedTo = tn
                    partial = (why == "partial")
                    break
                end
                lastWhy = why
            end
        end

        if not movedTo then
            if hasHintCase and fromName ~= targetHint then
                if lastWhy == "case_deny" or lastWhy == "pouch_deny" or lastWhy == "rig_deny" then
                    E.Notify(ply, "Этот предмет нельзя положить в открытый контейнер!", "err")
                else
                    E.Notify(ply, hintFailMsg or "В открытом контейнере нет свободного места!", "err")
                end
            else
                E.Notify(ply, "Нет свободного места!", "err")
            end
            return
        end
        if not partial then
            G.RemoveItem(fg, uid)
        elseif (it.amt or 0) <= 0 then
            it.amt = origAmt -- защитный инвариант (не должен срабатывать)
        end
        syncContainerChanged(ply, fromName)
        syncContainerChanged(ply, movedTo)
        if E.PlayUISound then E.PlayUISound("ui_click", ply) end
        if inBunker then E.SaveProfile(ply) end
        E.SyncPlayer(ply)
    elseif act == "sort" then
        local gridName = net.ReadString()
        if gridName ~= "pockets" and gridName ~= "rig" and gridName ~= "backpack" and gridName ~= "pouch" and gridName ~= "stash" and not string.StartWith(gridName, "case:") then
            return
        end
        if gridName == "stash" and not E.IsSafeHub(ply) then
            return
        end
        local g = E.GetGridFor(ply, gridName)
        if not g or (g.w or 0) <= 0 or (g.h or 0) <= 0 then return end
        local ok, merged = G.SortGrid(g)
        if not ok then
            E.Notify(ply, "Не удалось компактно отсортировать — сетка слишком плотная.", "err")
            return
        end
        if E.PlayUISound then E.PlayUISound("ui_click", ply) end
        if merged and merged > 0 then
            E.Notify(ply, string.format("Отсортировано (объединено стаков: %d).", merged))
        end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        E.SyncPlayer(ply)
    end
end)

-- Вес, перегруз, стамина и голод
hook.Add("SetupMove", "ZDF_Ext_WeightMove", function(ply, mv)
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.Profiles[ply]
    if not prof then return end
    local inBunker = E.IsSafeHub(ply)
    local wSoft, wMax = getPlayerWeightLimits(ply)
    local wi = G.WeightInfo(G.CalcProfileWeight(prof), wSoft, wMax)
    local stim = (ply._zdfStimUntil or 0) > CurTime()
    local speedMult = inBunker and 1.0 or math.min(stim and 1.12 or 1.0, stim and (wi.speed + 0.20) or wi.speed)
    local baseWalk = 210
    local baseRun  = 315
    local stam = prof.stamina or 100
    local moving = mv:GetForwardSpeed() ~= 0 or mv:GetSideSpeed() ~= 0
    local sprinting = mv:KeyDown(IN_SPEED) and moving and ply:OnGround() and (inBunker or (stam > 2 and wi.sprint))
    local maxSpd = sprinting and (baseRun * speedMult) or (baseWalk * speedMult)
    mv:SetMaxSpeed(maxSpd)
    mv:SetMaxClientSpeed(maxSpd)
    if (not wi.sprint or stam <= 2) and not inBunker then
        mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(IN_SPEED)))
    end
    if not inBunker and not wi.sprint then
        mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(IN_JUMP)))
    end
end)

timer.Create("ZDF_Ext_StaminaHunger", 0.5, 0, function()
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() then
            local prof = E.Profiles[ply]
            if prof then
                local inSafe = E.IsSafeHub(ply)
                local hungerOn = (not inSafe) and E.CV.hungerEnabled:GetBool()
                local wSoft, wMax = getPlayerWeightLimits(ply)
                local wi = G.WeightInfo(G.CalcProfileWeight(prof), wSoft, wMax)
                local thSurv = E.TM and E.TM.HasSurvival and E.TM.HasSurvival() or false
                local thOn   = E.TM and E.TM.HasHealth and E.TM.HasHealth() or false
                local maxStam = 100
                if thOn then
                    maxStam = math.Clamp(100 + (ply:GetNW2Float("tm_stam_bonus", 0) or 0), 50, 200)
                end
                if inSafe then
                    prof.stamina = maxStam
                    -- В меню-хабе и безопасном бункере энергия и вода МЕДЛЕННО ВОСПОЛНЯЮТСЯ (как в убежище EFT), а не тратятся!
                    if ply._zdfSurvRestored or not thSurv then
                        local curH = math.Clamp(tonumber(prof.hunger) or 100, 0, 100)
                        local curW = math.Clamp(tonumber(prof.water) or 100, 0, 100)
                        prof.hunger = math.min(100, curH + 0.06)   -- +0.12/с (+7.2/мин)
                        prof.water  = math.min(100, curW + 0.075)  -- +0.15/с (+9.0/мин)
                        if thSurv and TarkovHealth and TarkovHealth.SetSurvival then
                            TarkovHealth.SetSurvival(ply, prof.hunger, prof.water)
                        end
                    end
                else
                    local speed = ply:GetVelocity():Length2D()
                    local sprinting = ply:KeyDown(IN_SPEED) and speed > 180 and ply:OnGround()
                    local thDrainMul = thOn and math.Clamp(ply:GetNW2Float("th_stam_drain", 1) or 1, 0.5, 3.0) or 1.0
                    local thRegenMul = thOn and math.Clamp(ply:GetNW2Float("th_stam_regen", 1) or 1, 0, 2.5) or 1.0
                    local thStamRate = thOn and (ply:GetNW2Float("tm_stam_rate", 0) or 0) or 0
                    if sprinting then
                        local drain = 4.5 * (1 + math.max(0, wi.frac - 0.5) * 1.4) * thDrainMul
                        prof.stamina = math.max(0, (prof.stamina or maxStam) - drain)
                    else
                        local hMul = (prof.hunger or 100) > 25 and 1.0 or 0.5
                        local wMul = (prof.water or 100) > 25 and 1.0 or 0.4
                        local regen = (speed < 40 and 8.5 or 4.0) * math.min(hMul, wMul) * thRegenMul + (thStamRate * 0.5)
                        prof.stamina = math.Clamp((prof.stamina or maxStam) + regen, 0, maxStam)
                    end
                    -- Если включена система выживания TarkovHealth, она сама считает расход еды/воды и урон
                    if thSurv then
                        if E.TM.PullSurvivalFromTH then E.TM.PullSurvivalFromTH(ply, prof) end
                    elseif hungerOn then
                        prof.hunger = math.max(0, (prof.hunger or 100) - 0.055) -- ~15 мин до нуля
                        local wDrain = sprinting and 0.115 or 0.08 -- вода уходит быстрее, особенно при беге
                        prof.water = math.max(0, (prof.water or 100) - wDrain)
                        if prof.hunger <= 0 and CurTime() >= (ply._zdfStarveTick or 0) then
                            ply._zdfStarveTick = CurTime() + 12
                            ply:TakeDamage(4, game.GetWorld(), game.GetWorld())
                            E.Notify(ply, "Вы голодны! Съешьте еду из инвентаря [I].", "err")
                        end
                        if prof.water <= 0 and CurTime() >= (ply._zdfThirstTick or 0) then
                            ply._zdfThirstTick = CurTime() + 10
                            ply:TakeDamage(5, game.GetWorld(), game.GetWorld())
                            E.Notify(ply, "Обезвоживание! Выпейте воду или сок из инвентаря [I].", "err")
                        end
                    end
                end
                -- Если стоит Tarkov Movement — его стамина главная (у неё инерция, прыжки,
                -- усталость рук). Свою не симулируем, иначе две полосы расходятся.
                if E.ExtPack and E.ExtPack.HasMove and E.ExtPack.HasMove() and not inSafe then
                    local tmStam = ply:GetNW2Float("tm_stam", -1)
                    if tmStam and tmStam >= 0 then prof.stamina = math.Clamp(tmStam, 0, maxStam) end
                end
                ply:SetNWFloat("ZDF_StaminaMax", maxStam)
                ply:SetNWFloat("ZDF_Stamina", prof.stamina or 100)
                ply:SetNWFloat("ZDF_Hunger", prof.hunger or 100)
                ply:SetNWFloat("ZDF_Water", prof.water or 100)
            end
        end
    end
end)

-- Быстрый сброс активного оружия по [G] (синхронизирован с экипировкой!)
-- Слоты [1-4] и быстрый доступ [5-8] полностью перехватываются клиентом через PlayerBindPress (slot1..slot9/0).
hook.Add("PlayerButtonDown", "ZDF_Ext_Keys", function(ply, btn)
    if not IsValid(ply) or not ply:Alive() then return end
    if btn == KEY_G then
        if CurTime() < (ply._zdfDropAt or 0) then return end
        local w = ply:GetActiveWeapon()
        if not IsValid(w) then return end
        local cls = w:GetClass()
        if ALLOWED_TOOLS[cls] then return end
        local prof = E.GetProfile(ply)
        if not prof then return end
        for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee" }) do
            local it = prof.equip[slotId]
            if it and E.WeaponClassOf(it.id) == cls then
                ply._zdfDropAt = CurTime() + 0.6
                prof.equip[slotId] = nil
                E.SyncWeapons(ply)
                local pos, vel = E.ComputeSafeDrop(ply, 130)
                E.SpawnWorldItem(pos, vel, it, ply)
                if E.IsSafeHub(ply) then E.SaveProfile(ply) end
                E.SyncPlayer(ply)
                break
            end
        end
    end
end)
