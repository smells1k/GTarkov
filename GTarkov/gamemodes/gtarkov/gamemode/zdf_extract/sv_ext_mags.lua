if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_MagReload")
util.AddNetworkString("ZDF_Ext_MagInsertReq")
util.AddNetworkString("ZDF_Ext_MagPackReq")
util.AddNetworkString("ZDF_Ext_MagUnloadReq")
util.AddNetworkString("ZDF_Ext_WeaponUnloadReq")
util.AddNetworkString("ZDF_Ext_MagPackCancel")
util.AddNetworkString("ZDF_Ext_MagPackState")
util.AddNetworkString("ZDF_Ext_FastReloadFX")
util.AddNetworkString("ZDF_Ext_ChamberReq")

local function getEffectiveMagCap(cls, magIt, eqIt, wep)
    -- Если передан конкретный предмет магазина — его реальная ёмкость приоритетнее заводского GetMaxClip1() оружия!
    if magIt then
        local itCap = tonumber(magIt.magCap)
        if itCap and itCap > 1 then return math.floor(itCap) end
        local mDef = (E.GetDef and magIt.id) and E.GetDef(magIt.id) or nil
        if mDef and mDef.magCap and mDef.magCap > 1 then return math.floor(mDef.magCap) end
    end
    if eqIt then
        local eqCap = tonumber(eqIt.magCap)
        if eqCap and eqCap > 1 then return math.floor(eqCap) end
        if eqIt.magItemId and E.GetDef then
            local mDefEq = E.GetDef(eqIt.magItemId)
            if mDefEq and mDefEq.magCap and mDefEq.magCap > 1 then return math.floor(mDefEq.magCap) end
        end
    end
    if IsValid(wep) then
        local wMax = tonumber(wep:GetMaxClip1()) or 0
        if wMax > 1 then return math.floor(wMax) end
    end
    local lowerCls = isstring(cls) and string.lower(cls) or nil
    if lowerCls and E.REAL_MAG_CAPS and E.REAL_MAG_CAPS[lowerCls] and E.REAL_MAG_CAPS[lowerCls] > 0 then
        return math.floor(E.REAL_MAG_CAPS[lowerCls])
    end
    local wDef = (cls and E.GetWeaponDef) and E.GetWeaponDef(cls) or nil
    if wDef and wDef.clipSize and wDef.clipSize > 0 then return math.floor(wDef.clipSize) end
    return 15
end

local function syncWeaponMagAttachment(ply, wep, eqIt)
    if not IsValid(wep) or not eqIt then return false end
    local magDef = eqIt.magItemId and E.GetDef and E.GetDef(eqIt.magItemId) or nil
    local wantAtt = (magDef and isstring(magDef.magAttId) and magDef.magAttId ~= "") and magDef.magAttId or ""
    local wantCap = math.floor(tonumber((magDef and magDef.magCap) or eqIt.magCap) or 0)
    local curAtt = wep:GetNW2String("ZDF_MagAttId", "")
    local curCap = wep:GetNW2Int("ZDF_MagCap", 0)
    wep:SetNW2String("ZDF_MagAttId", wantAtt)
    if wep.SetNW2Int then wep:SetNW2Int("ZDF_MagCap", wantCap) end
    if (wantAtt ~= curAtt or wantCap ~= curCap) and E.ApplyWeaponAttachments then
        E.ApplyWeaponAttachments(ply, wep, eqIt, true)
        return true
    end
    return false
end

local function isMagCompatWithWeapon(cls, magId)
    if not cls or not magId then return false end
    if E.AreMagsCompatible then return E.AreMagsCompatible(magId, cls) end
    return E.MakeMagItemId(cls) == magId
end

local PACK_TIME_PER_ROUND = 0.18
E.ActivePack = E.ActivePack or {} -- [ply] = { magGridName, magUid, boxGridName, boxUid, magName, cal, added, target, nextAt }
E.ReloadGuard = E.ReloadGuard or {} -- [ply] = { wep, cls, aid, targetClip, endsAt, eqSlot }

local function sendPackState(ply, active, info)
    if not IsValid(ply) then return end
    net.Start("ZDF_Ext_MagPackState")
        net.WriteBool(active and true or false)
        if active and info then
            net.WriteString(tostring(info.magName or ""))
            net.WriteString(tostring(info.cal or ""))
            net.WriteUInt(math.Clamp(info.cur or 0, 0, 500), 10)
            net.WriteUInt(math.Clamp(info.max or 1, 1, 500), 10)
        end
    net.Send(ply)
end

local function findEquipSlotForClass(prof, cls)
    if not prof or not prof.equip then return nil, nil end
    for _, sn in ipairs({ "primary1", "primary2", "pistol", "melee" }) do
        local it = prof.equip[sn]
        if it and E.IsWeaponItem(it.id) and E.WeaponClassOf(it.id) == cls then
            return sn, it
        end
    end
    return nil, nil
end

local function isMagFedWeapon(cls, sw)
    if not cls or cls == "" then return false end
    if cls == "weapon_crowbar" or cls == "weapon_stunstick" or cls == "weapon_zdf_medbag" or cls == "weapon_frag"
       or cls == "weapon_physgun" or cls == "weapon_physcannon" or cls == "gmod_tool" or cls == "gmod_camera" then
        return false
    end
    local def = E.GetWeaponDef(cls)
    if not def or def.isGrenade or def.tierKey == "melee" or def.tierKey == "utility" then return false end
    if def.isTube or def.tierKey == "nade" then return false end
    return true
end

-- Очищаем резерв патронов для магазинного оружия (анти-бесконечные патроны!)
function E.ZeroReserveForWeapon(ply, wep)
    if not IsValid(ply) or not IsValid(wep) then return end
    if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wep then return end
    local cls = wep:GetClass()
    if isMagFedWeapon(cls, wep) then
        local aid = wep:GetPrimaryAmmoType()
        if aid and aid >= 0 and ply:GetAmmoCount(aid) > 0 then
            ply:SetAmmo(0, aid)
        end
    elseif E.TUBE_WEAPONS[string.lower(cls)] or (E.GetWeaponDef(cls) and E.GetWeaponDef(cls).isTube) then
        -- Для дробовиков с трубчатым магазином резерв управляется при [R] из карманов/разгрузки
        local aid = wep:GetPrimaryAmmoType()
        if aid and aid >= 0 and ply:GetAmmoCount(aid) > 0 then
            ply:SetAmmo(0, aid)
        end
    end
end

-- Сохраняем текущее количество патронов в магазине оружия в профайл
function E.CaptureWeaponClips(ply)
    if not IsValid(ply) then return end
    local prof = E.Profiles[ply]
    if not prof or not prof.equip then return end
    for _, wep in ipairs(ply:GetWeapons()) do
        if IsValid(wep) then
            local cls = wep:GetClass()
            local _, eqIt = findEquipSlotForClass(prof, cls)
            local wMax = wep:GetMaxClip1() or 0
            if eqIt and wMax > 0 then
                local g = E.ReloadGuard[ply]
                local realCap = E.REAL_MAG_CAPS and E.REAL_MAG_CAPS[string.lower(cls)] or 0
                if not (g and g.wep == wep) and not (wMax <= 1 and realCap > 1) then
                    local mDefEq = eqIt.magItemId and E.GetDef and E.GetDef(eqIt.magItemId) or nil
                    if mDefEq and mDefEq.magCap and mDefEq.magCap > 1 then
                        eqIt.magCap = math.floor(mDefEq.magCap)
                    elseif wMax > 1 and not (eqIt.magCap and eqIt.magCap > wMax) then
                        eqIt.magCap = math.floor(wMax)
                    end
                    local curClip = math.max(0, wep:Clip1())
                    if eqIt.magRemoved then
                        -- Реальный патронник EFT: даже без магазина 1 патрон может оставаться в стволе!
                        eqIt.clipAmmo = math.Clamp(curClip, 0, 1)
                    elseif wep._zdfSpawnClipLock and CurTime() < wep._zdfSpawnClipLock and curClip ~= (wep._zdfSpawnClipWant or 0) then
                        -- SWEP сам изменил Clip1 (досыпал в полный или срезал +1 в патроннике!) после выдачи — возвращаем сохранённое!
                        local want = math.max(0, math.floor(tonumber(wep._zdfSpawnClipWant) or 0))
                        wep:SetClip1(want)
                        eqIt.clipAmmo = want
                    else
                        eqIt.clipAmmo = curClip
                    end
                end
            end
        end
    end
end

local function resolveLooseRoundId(realCal, fallbackBoxId)
    if realCal and E.CALIBER_TO_ROUND and E.CALIBER_TO_ROUND[realCal] then
        return E.CALIBER_TO_ROUND[realCal]
    end
    if fallbackBoxId and E.Items and E.Items[fallbackBoxId] and E.Items[fallbackBoxId].unpackTo then
        return E.Items[fallbackBoxId].unpackTo
    end
    return fallbackBoxId or "round_9x19"
end

local function hasSealedCompatibleBox(prof, realCal, containers)
    if not prof or not realCal or not E.CanUnpackFeedCaliber then return false end
    for _, gn in ipairs(containers or {}) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef(it.id)
                if d and E.CanUnpackFeedCaliber(d, realCal) and (it.amt or 0) > 0 then
                    return true
                end
            end
        end
    end
    return false
end

local function findCompatibleAmmoBoxes(prof, realCal, containers, preferredUid)
    local out = {}
    for _, gn in ipairs(containers) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef(it.id)
                if d and E.CanAmmoFeedCaliber(d, realCal) and (it.amt or 0) > 0 then
                    out[#out + 1] = { gridName = gn, grid = g, item = it, def = d, pref = (it.uid == preferredUid) and 1 or 0 }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.pref ~= b.pref then return a.pref > b.pref end
        return (a.item.amt or 0) > (b.item.amt or 0)
    end)
    return out
end

-- Отмена активной набивки магазина
function E.CancelMagPack(ply, silent)
    if not E.ActivePack[ply] then return end
    E.ActivePack[ply] = nil
    sendPackState(ply, false)
    if not silent and IsValid(ply) then
        E.Notify(ply, "Зарядка магазина остановлена.")
        E.SyncPlayer(ply)
    end
end

-- Начать зарядку магазина патронами (МГНОВЕННО если есть Спидлоадер, иначе по патрону!)
function E.StartMagPack(ply, magGridName, magUid, boxGridName, boxUid)
    if not IsValid(ply) or not ply:Alive() then return false end
    local prof = E.GetProfile(ply)
    local mg = E.GetGridFor(ply, magGridName)
    if not prof or not mg then return false end
    local magIt = G.FindItem(mg, magUid)
    if not magIt or not E.IsMagItem(magIt.id) then return false end
    local mDef = E.GetDef(magIt.id)
    if not mDef then return false end

    local cap = math.max(1, math.floor(tonumber(magIt.magCap) or mDef.magCap or 15))
    local cur = math.Clamp(math.floor(tonumber(magIt.magAmmo) or 0), 0, cap)
    if cur >= cap then
        E.Notify(ply, "Магазин уже полон (" .. cur .. "/" .. cap .. ").")
        return false
    end

    local inBunker = E.IsSafeHub(ply)
    local searchConts = inBunker and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }
    local boxes = findCompatibleAmmoBoxes(prof, mDef.realCal, searchConts, boxUid)
    if #boxes == 0 then
        if hasSealedCompatibleBox(prof, mDef.realCal, searchConts) then
            E.Notify(ply, "Сначала распакуйте коробку с патронами " .. mDef.realCal .. " (ПКМ → Распаковать или двойной клик)!", "err")
        else
            E.Notify(ply, "Нет одиночных патронов калибра " .. mDef.realCal .. " для этого магазина!", "err")
        end
        return false
    end

    -- МГНОВЕННАЯ набивка со Спидлоадером (в бункере учитывается и схрон)!
    if E.HasSpeedloader(prof, inBunker) then
        local added = 0
        for _, bx in ipairs(boxes) do
            if cur >= cap then break end
            local isUniv = (bx.def.ammoType == "__ACTIVE__")
            local take = isUniv and 1 or math.min(cap - cur, bx.item.amt or 0)
            if take > 0 then
                local fill = isUniv and (cap - cur) or take
                cur = math.min(cap, cur + fill)
                added = added + fill
                bx.item.amt = (bx.item.amt or 0) - take
                if bx.item.amt <= 0 then G.RemoveItem(bx.grid, bx.item.uid) end
            end
        end
        magIt.magAmmo = cur
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        if E.PlayUISound then E.PlayUISound("ammo_load", ply) else ply:EmitSound("items/ammo_pickup.wav", 68, 112, 0.9) end
        E.Notify(ply, string.format("Спидлоадер: %s заряжен мгновенно (+%d → %d/%d)!", mDef.name, added, cur, cap))
        E.SyncPlayer(ply)
        return true
    end

    -- Пошаговая зарядка по 1 патрону (Tarkov-стиль!)
    E.ActivePack[ply] = {
        magGridName = magGridName,
        magUid      = magUid,
        boxUid      = boxUid,
        realCal     = mDef.realCal,
        magName     = mDef.name,
        cap         = cap,
        added       = 0,
        nextAt      = CurTime() + PACK_TIME_PER_ROUND,
        conts       = searchConts,
    }
    sendPackState(ply, true, { magName = mDef.name, cal = mDef.realCal, cur = cur, max = cap })
    E.Notify(ply, "Зарядка по патрону (купите «Спидлоадер» для мгновенной!)...")
    return true
end

local CONT_LABELS = { rig = "разгрузку", pockets = "карманы", backpack = "рюкзак", stash = "схрон" }

-- Докладываем патроны сначала в уже лежащие неполные коробки, остаток — новой коробкой (без потерь и дублей!)
local function tryAddAmmoStack(prof, boxId, amount, order)
    local bDef = E.GetDef(boxId)
    if not bDef or amount <= 0 then return false end
    local maxSt = math.max(1, bDef.maxStack or 120)
    local rem = amount
    local touched = {}

    for _, gn in ipairs(order) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if rem <= 0 then break end
                if it.id == boxId and (it.amt or 0) < maxSt then
                    local add = math.min(rem, maxSt - (it.amt or 0))
                    if add > 0 then
                        it.amt = (it.amt or 0) + add
                        touched[#touched + 1] = { it = it, add = add }
                        rem = rem - add
                    end
                end
            end
        end
        if rem <= 0 then break end
    end

    local created = {}
    while rem > 0 do
        local chunk = math.min(rem, maxSt)
        local ammoIt = G.NewItem(boxId, chunk)
        local placed, placedG
        if ammoIt then
            for _, gn in ipairs(order) do
                local g = G.GetContainer(prof, gn)
                if g and g.w > 0 and G.AddItem(g, ammoIt) then
                    placed, placedG = true, g
                    break
                end
            end
        end
        if not placed then
            -- Откатываем всё, если для остатка нет места
            for _, c in ipairs(created) do G.RemoveItem(c.g, c.uid) end
            for _, t in ipairs(touched) do t.it.amt = (t.it.amt or 0) - t.add end
            return false
        end
        created[#created + 1] = { g = placedG, uid = ammoIt.uid }
        rem = rem - chunk
    end
    return true
end

-- Разрядить магазин обратно в коробку патронов (поддержка частичной разрядки: amount = 0 значит все!)
function E.UnloadMag(ply, magGridName, magUid, amount)
    if not IsValid(ply) or not ply:Alive() then return false end
    local prof = E.GetProfile(ply)
    local mg = E.GetGridFor(ply, magGridName)
    if not prof or not mg then return false end
    local magIt = G.FindItem(mg, magUid)
    if not magIt or not E.IsMagItem(magIt.id) then return false end
    local mDef = E.GetDef(magIt.id)
    local cap = math.max(1, math.floor(tonumber(magIt.magCap) or (mDef and mDef.magCap) or 15))
    local cur = math.floor(tonumber(magIt.magAmmo) or 0)
    if cur <= 0 then E.Notify(ply, "Магазин пуст."); return false end

    local req = math.floor(tonumber(amount) or 0)
    local pull = (req > 0) and math.min(cur, req) or cur
    local boxId = resolveLooseRoundId(mDef and mDef.realCal, (mDef and mDef.boxId) or E.CALIBER_TO_BOX[mDef and mDef.realCal or "9×19"] or "ammo_9x19")
    local order = E.IsSafeHub(ply) and { "stash", "backpack", "rig", "pockets" } or { "backpack", "rig", "pockets" }
    if not tryAddAmmoStack(prof, boxId, pull, order) then
        E.Notify(ply, "Нет места для выгруженных патронов!", "err")
        return false
    end

    local left = cur - pull
    magIt.magAmmo = left
    if E.IsSafeHub(ply) then E.SaveProfile(ply) end
    if E.PlayUISound then E.PlayUISound("ammo_load", ply) else ply:EmitSound("items/ammo_pickup.wav", 60, 88, 0.7) end
    if left <= 0 then
        E.Notify(ply, string.format("Разряжено: +%d патр. (магазин пуст • %s)", pull, mDef and mDef.realCal or ""))
    else
        E.Notify(ply, string.format("Разряжено: +%d патр. (осталось %d/%d • %s)", pull, left, cap, mDef and mDef.realCal or ""))
    end
    E.SyncPlayer(ply)
    return true
end

-- Разрядить оружие: снять магазин (в разгрузку/карманы/рюкзак/схрон) либо выгрузить патроны из трубчатого магазина
function E.UnloadWeapon(ply, srcName, uid, isSlot, slotId)
    if not IsValid(ply) or not ply:Alive() then return false end
    local prof = E.GetProfile(ply)
    if not prof then return false end

    local wIt
    if isSlot or srcName == "equip" then
        wIt = prof.equip and prof.equip[slotId]
    else
        local sg = E.GetGridFor(ply, srcName)
        wIt = sg and G.FindItem(sg, uid) or nil
    end
    if not wIt or not E.IsWeaponItem(wIt.id) then return false end
    local wDef = E.GetDef(wIt.id)
    if not wDef or wDef.isGrenade or wDef.tierKey == "melee" or wDef.tierKey == "utility" then return false end

    local cls = E.WeaponClassOf(wIt.id)
    local equippedWep = nil
    if isSlot or srcName == "equip" then
        for _, w in ipairs(ply:GetWeapons()) do
            if IsValid(w) and w:GetClass() == cls then equippedWep = w; break end
        end
    end
    local realCap = getEffectiveMagCap(cls, nil, wIt, equippedWep)

    local maxWithChamber = wDef.isTube and realCap or (realCap + 1)
    local curAmmo = math.max(0, math.floor(tonumber(wIt.clipAmmo) or 0))
    if IsValid(equippedWep) then
        local wMax = equippedWep:GetMaxClip1() or 0
        if wMax > 1 or realCap <= 1 then
            curAmmo = math.max(0, equippedWep:Clip1())
        end
    end
    curAmmo = math.Clamp(curAmmo, 0, maxWithChamber)

    -- 1) Трубчатые дробовики/револьверы: выгружаем патроны напрямую в коробку
    if wDef.isTube then
        if curAmmo <= 0 then E.Notify(ply, "Оружие уже пусто."); return false end
        local boxId = resolveLooseRoundId(wDef.realCal, E.CALIBER_TO_BOX[wDef.realCal or "12×70"] or "ammo_12x70")
        local order = E.IsSafeHub(ply) and { "stash", "backpack", "rig", "pockets" } or { "rig", "pockets", "backpack" }
        if not tryAddAmmoStack(prof, boxId, curAmmo, order) then
            E.Notify(ply, "Нет места для выгруженных патронов!", "err")
            return false
        end
        wIt.clipAmmo = 0
        if IsValid(equippedWep) then
            equippedWep:SetClip1(0)
            local aid = equippedWep:GetPrimaryAmmoType()
            if aid and aid >= 0 then ply:SetAmmo(0, aid) end
        end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        ply:EmitSound("items/ammo_pickup.wav", 62, 92, 0.75)
        E.Notify(ply, string.format("Разряжено оружие: +%d патр. (%s)", curAmmo, wDef.realCal or ""))
        E.SyncPlayer(ply)
        return true
    end

    -- 2) Магазинное оружие: снимаем настоящий магазин (защита от дюпа через magRemoved!)
    if wIt.magRemoved then
        E.Notify(ply, "Магазин уже снят.")
        return false
    end

    -- Реальный патронник EFT: 1 патрон остаётся в стволе, остальные уходят в снятый магазин!
    local chambered = (curAmmo > 0) and 1 or 0
    local magRounds = math.Clamp(curAmmo - chambered, 0, realCap)
    local magId = wIt.magItemId or E.MakeMagItemId(cls)
    local baseMagDef = E.GetDef(magId)
    local magExtra = { magAmmo = magRounds }
    if baseMagDef and (baseMagDef.magCap or 0) ~= realCap then
        magExtra.magCap = realCap
    elseif wIt.magCap and wIt.magCap > 1 then
        magExtra.magCap = math.floor(wIt.magCap)
    end
    local magIt = G.NewItem(magId, 1, magExtra)
    if not magIt then return false end

    local order = E.IsSafeHub(ply) and { "rig", "pockets", "backpack", "stash" } or { "rig", "pockets", "backpack" }
    local placedIn = nil
    for _, gn in ipairs(order) do
        local g = G.GetContainer(prof, gn)
        if g and g.w > 0 and G.AddItem(g, magIt) then
            placedIn = gn
            break
        end
    end
    if not placedIn then
        E.Notify(ply, "Нет места для снятого магазина!", "err")
        return false
    end

    wIt.clipAmmo = chambered
    wIt.magRemoved = true
    if IsValid(equippedWep) then
        equippedWep:SetClip1(chambered)
        local aid = equippedWep:GetPrimaryAmmoType()
        if aid and aid >= 0 then ply:SetAmmo(0, aid) end
        if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == equippedWep then
            E.ReloadGuard[ply] = nil
        end
    end
    if E.IsSafeHub(ply) then E.SaveProfile(ply) end
    ply:EmitSound("weapons/pistol/pistol_empty.wav", 64, 96, 0.8)
    local chTag = (chambered > 0) and " (+1 в патроннике)" or ""
    E.Notify(ply, string.format("Снят магазин (%d/%d) → %s%s", magRounds, realCap, CONT_LABELS[placedIn] or placedIn, chTag))
    E.SyncPlayer(ply)
    return true
end

-- Настоящая перезарядка:
--   [R]   (dropOld = false): тактическая — старый/неполный магазин убираем в разгрузку → карманы → рюкзак
--   [R×2] (dropOld = true):  экстренная  — сбрасываем старый магазин на землю (даже пустой)
local function resolveWeaponAmmoId(wep)
    if not IsValid(wep) then return -1 end
    local aid = wep:GetPrimaryAmmoType() or -1
    if wep.GetValue then
        local ok, aName = pcall(wep.GetValue, wep, "Ammo")
        if ok and isstring(aName) and aName ~= "" then
            local a2 = game.GetAmmoID(aName)
            if a2 and a2 >= 0 then return a2 end
        end
    end
    return aid
end

local function refundAmmoBoxes(prof, boxId, amt)
    if not prof or not boxId or amt <= 0 then return end
    local left = math.floor(amt)
    for _, gn in ipairs({ "rig", "pockets", "backpack" }) do
        if left <= 0 then break end
        local g = G.GetContainer(prof, gn)
        if g and g.w > 0 then
            local d = E.GetDef(boxId)
            local maxS = (d and math.max(1, d.maxStack or 1)) or 48
            while left > 0 do
                local chunk = math.min(left, maxS)
                local it = G.NewItem(boxId, chunk)
                if not it or not G.AddItem(g, it) then break end
                left = left - chunk
            end
        end
    end
end

-- Идёт ли перезарядка на самом деле (а не «мы её заказали»)
local function reloadIsRunning(wep)
    if not IsValid(wep) then return false, nil end
    local now = CurTime()
    if wep.GetReloadFinishTime then
        local ok, v = pcall(wep.GetReloadFinishTime, wep)
        if ok and isnumber(v) and v > now then return true, v end
    end
    if wep.GetReloading then
        local ok, v = pcall(wep.GetReloading, wep)
        if ok and v then return true, nil end
    end
    if wep.IsReloading then
        local ok, v = pcall(wep.IsReloading, wep)
        if ok and v then return true, nil end
    end
    if wep.m_bReloading then return true, nil end
    return false, nil
end

-- Запуск перезарядки с проверкой: если ARC9/MW отказал — до 3 попыток, и только
-- после этого патроны выдаются без анимации (и это помечается в guard.noAnim)
local function ensureReloadStarted(ply, wep, attempt)
    attempt = attempt or 1
    local running, ft = reloadIsRunning(wep)
    local gd = E.ReloadGuard[ply]
    if running then
        if gd and ft then gd.endsAt = math.max(gd.endsAt or 0, ft + 0.30) end
        if gd then gd.animStarted = true end
        return true
    end
    if attempt > 3 then
        if gd then
            gd.noAnim = true
            gd.endsAt = math.min(gd.endsAt or 0, CurTime() + 0.30)
        end
        return false
    end
    timer.Simple(0.15, function()
        if not IsValid(ply) or not ply:Alive() or not IsValid(wep) or ply:GetActiveWeapon() ~= wep then return end
        if not E.ReloadGuard[ply] then return end
        pcall(wep.Reload, wep)
        ensureReloadStarted(ply, wep, attempt + 1)
    end)
    return false
end

-- Можно ли перебить текущую перезарядку экстренной (R+R): только если анимация ещё не пошла
local function cancelGuardIfNotStarted(ply)
    local gd = E.ReloadGuard[ply]
    if not gd then return true end
    local running = reloadIsRunning(gd.wep)
    if running then return false end
    E.ReloadGuard[ply] = nil
    return true
end

local function handleRealReload(ply, dropOld)
    if not IsValid(ply) or not ply:Alive() then return end
    E.CancelMagPack(ply, true)
    local wep = ply:GetActiveWeapon()
    if not IsValid(wep) then return end
    local cls = wep:GetClass()
    local def = E.GetWeaponDef(cls)
    if not def or def.isGrenade or def.tierKey == "melee" or def.tierKey == "utility" then return end

    local prof = E.GetProfile(ply)
    if not prof then return end
    local aid = resolveWeaponAmmoId(wep)
    local primAid = wep:GetPrimaryAmmoType() or -1
    if aid < 0 then aid = primAid end
    if aid < 0 then return end
    local wepMax = tonumber(wep:GetMaxClip1()) or 0
    local maxClip = math.max(1, (wepMax > 1 and wepMax) or tonumber(def.clipSize) or 15)
    local curClip = math.max(0, wep:Clip1())

    -- 1) Трубчатые дробовики, двустволки (MP-43) и револьверы: заряжают россыпью из разгрузки и карманов!
    if def.isTube then
        if E.ReloadGuard[ply] then return end -- перезарядка уже идёт — не сжигаем лишние патроны!
        if curClip >= maxClip then return end
        local need = maxClip - curClip
        local boxes = findCompatibleAmmoBoxes(prof, def.realCal, { "pockets", "rig" }, nil)
        if #boxes == 0 then
            ply:EmitSound("weapons/clipempty_pistol.wav", 60, 100, 0.7)
            if hasSealedCompatibleBox(prof, def.realCal, { "pockets", "rig" }) then
                E.Notify(ply, "Сначала распакуйте коробку " .. def.realCal .. " (ПКМ → Распаковать или двойной клик)!", "err")
            else
                E.Notify(ply, "Нет одиночных патронов " .. def.realCal .. " в разгрузке/карманах!", "err")
            end
            return
        end
        local loaded = 0
        local lastBoxId = nil
        for _, bx in ipairs(boxes) do
            if loaded >= need then break end
            local isUniv = (bx.def.ammoType == "__ACTIVE__")
            local take = isUniv and 1 or math.min(need - loaded, bx.item.amt or 0)
            if take > 0 then
                loaded = loaded + (isUniv and (need - loaded) or take)
                if not isUniv then lastBoxId = bx.item.id end
                bx.item.amt = (bx.item.amt or 0) - take
                if bx.item.amt <= 0 then G.RemoveItem(bx.grid, bx.item.uid) end
            end
        end
        if loaded <= 0 then return end

        local targetClip = curClip + loaded
        local eqSlot = findEquipSlotForClass(prof, cls)
        local extraAid = (primAid >= 0 and primAid ~= aid) and primAid or -1
        local now = CurTime()
        local dur = math.Clamp(1.8 + loaded * 0.55, 2.4, 9.0)
        E.ReloadGuard[ply] = {
            wep = wep, cls = cls, aid = aid, extraAid = extraAid,
            startClip = curClip, loaded = loaded, targetClip = targetClip,
            startedAt = now, endsAt = now + dur, isTube = true,
            eqSlot = eqSlot, refundBoxId = lastBoxId,
        }
        ply:SetAmmo(loaded, aid)
        if extraAid >= 0 then ply:SetAmmo(loaded, extraAid) end
        -- Небольшая пауза 0.06с, чтобы клиентский ARC9/MW успел получить обновлённый резерв Ammo1 до анимации
        timer.Simple(0.06, function()
            if IsValid(ply) and ply:Alive() and IsValid(wep) and ply:GetActiveWeapon() == wep then
                wep:Reload()
            end
        end)
        E.SyncPlayer(ply)
        return
    end

    -- 2) Магазинное оружие: совместимые магазины того же семейства/калибра из разгрузки и карманов!
    if E.ReloadGuard[ply] then
        -- R+R: если анимация ещё не пошла — перебиваем тактическую экстренной, иначе игнорируем
        if not (dropOld and cancelGuardIfNotStarted(ply)) then return end
    end
    local magId = E.MakeMagItemId(cls)
    local eqSlot, eqIt = findEquipSlotForClass(prof, cls)
    local oldCap = getEffectiveMagCap(cls, nil, eqIt, wep)
    local best, bestGrid, bestGridName
    for _, gn in ipairs({ "rig", "pockets" }) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if E.IsMagItem(it.id) and isMagCompatWithWeapon(cls, it.id) and (it.magAmmo or 0) > 0 then
                    if not best or (it.magAmmo or 0) > (best.magAmmo or 0) then
                        best, bestGrid, bestGridName = it, g, gn
                    end
                end
            end
        end
    end

    if not best then
        local _, bpCnt = E.CountCompatibleMags(prof, cls, true)
        ply:EmitSound("weapons/clipempty_pistol.wav", 65, 100, 0.8)
        if bpCnt > 0 then
            E.Notify(ply, "Заряженные магазины в РЮКЗАКЕ! Переложите в разгрузку или нажмите ПКМ → Вставить (перетащите на оружие).", "err")
        else
            E.Notify(ply, "Нет заряженных магазинов для " .. def.name .. " в разгрузке/карманах!", "err")
        end
        return
    end

    local bestCap = getEffectiveMagCap(cls, best, nil, wep)
    local newMagAmmo = math.Clamp(math.floor(best.magAmmo or 0), 1, bestCap)
    -- Реальный патронник EFT: если в стволе есть хотя бы 1 патрон, 1 остаётся в патроннике (+1)!
    local oldTotal = math.Clamp(curClip, 0, oldCap + 1)
    local chambered = (oldTotal > 0) and 1 or 0
    local oldMagRounds = math.Clamp(oldTotal - chambered, 0, oldCap)
    local oldMagId = (eqIt and eqIt.magItemId) or magId
    local oldBaseDef = E.GetDef(oldMagId)
    local hadNoMag = (eqIt and eqIt.magRemoved) and true or false
    local targetTotal = newMagAmmo + chambered

    -- Не тратим перезарядку впустую, только если уже стоит точно такой же полный магазин
    if not hadNoMag and not dropOld and oldMagRounds >= newMagAmmo and oldCap == bestCap and eqIt and eqIt.magItemId == best.id then
        return
    end

    -- Убираем новый магазин из разгрузки/карманов
    G.RemoveItem(bestGrid, best.uid)

    -- Старый магазин: если стоял — при [R×2] сбрасываем на землю (EFT быстрый сброс), при [R] убираем в разгрузку → карманы → рюкзак.
    -- 1 патрон остался в патроннике, поэтому в снятом магазине на 1 патрон меньше (29/30 вместо 30/30)!
    if not hadNoMag then
        local ejExtra = { magAmmo = oldMagRounds }
        if oldBaseDef and (oldBaseDef.magCap or 0) ~= oldCap then
            ejExtra.magCap = oldCap
        elseif eqIt and eqIt.magCap and eqIt.magCap > 1 then
            ejExtra.magCap = math.floor(eqIt.magCap)
        end
        local ejected = G.NewItem(oldMagId, 1, ejExtra)
        if ejected then
            if dropOld then
                -- Синхронизируем физический сброс магазина с моментом анимации R×2 (~0.38с после старта вытаскивания)!
                local dropPly = ply
                local fallbackPos = ply:GetShootPos() + ply:GetAimVector() * 20 - Vector(0, 0, 12)
                local fallbackVel = ply:GetAimVector() * 35 + ply:GetRight() * 45 + Vector(0, 0, -55)
                local dropItem = ejected
                timer.Simple(0.38, function()
                    local sp, vel = fallbackPos, fallbackVel
                    if IsValid(dropPly) and dropPly:Alive() then
                        local fwd = dropPly:GetAimVector()
                        local right = dropPly:GetRight()
                        sp = dropPly:GetShootPos() + fwd * 22 + right * 6 - Vector(0, 0, 12)
                        vel = fwd * 35 + right * 45 + Vector(0, 0, -55)
                        if E.PlayUISound then E.PlayUISound("mag_drop", dropPly) end
                        dropPly:EmitSound("physics/metal/weapon_impact_soft1.wav", 68, 128, 0.85)
                    end
                    E.SpawnWorldItem(sp, vel, dropItem)
                end)
                E.Notify(ply, string.format("Быстрый сброс магазина (%d/%d) — R×2!", oldMagRounds, oldCap))
            else
                local placed = G.AddItem(bestGrid, ejected)
                local placedIn = bestGridName
                if not placed then
                    local otherGn = (bestGridName == "rig") and "pockets" or "rig"
                    local og = G.GetContainer(prof, otherGn)
                    if og and og.w > 0 then
                        placed = G.AddItem(og, ejected)
                        if placed then placedIn = otherGn end
                    end
                end
                if not placed then
                    local bp = G.GetContainer(prof, "backpack")
                    if bp and bp.w > 0 then
                        placed = G.AddItem(bp, ejected)
                        if placed then placedIn = "backpack" end
                    end
                end
                if not placed then
                    E.SpawnWorldItem(ply:GetShootPos() + ply:GetAimVector() * 24 - Vector(0, 0, 12), Vector(0, 0, -40), ejected)
                    E.Notify(ply, "Нет места даже в рюкзаке — магазин упал на землю!", "err")
                elseif placedIn == "backpack" then
                    E.Notify(ply, string.format("Магазин (%d/%d) убран в рюкзак.", oldMagRounds, oldCap))
                end
            end
        end
    end

    if eqIt then
        eqIt.clipAmmo = targetTotal
        eqIt.magRemoved = nil
        eqIt.magItemId = best.id
        eqIt.magCap = bestCap
    end

    -- Подменяем 3D-модель магазина на самом оружии EFT/MW, если вставлен расширенный/барабанный магазин (или возвращаем сток)!
    local switchedMagAtt = eqIt and syncWeaponMagAttachment(ply, wep, eqIt) or false
    local needForceTarget = switchedMagAtt or (targetTotal > (wep:GetMaxClip1() or 0)) or (chambered > 0)

    -- Даём ровно число патронов в новом магазине в резерв для анимации перезарядки.
    -- Оставляя 1 патрон в патроннике (SetClip1(1)), ARC9/MW играет тактическую перезарядку БЕЗ дёрганья затвора!
    ply:SetAmmo(newMagAmmo, aid)
    wep._zdfSpawnClipLock = nil
    wep._zdfSpawnClipWant = nil
    wep:SetClip1(chambered)
    local guardLen = dropOld and 2.15 or 3.6
    E.ReloadGuard[ply] = {
        wep = wep, cls = cls, aid = aid,
        startClip = chambered, startedAt = CurTime(),
        targetClip = targetTotal, endsAt = CurTime() + guardLen,
        hardEndsAt = CurTime() + 12.0,   -- страховка от залипания в «вечной перезарядке»
        eqSlot = eqSlot, forceTarget = needForceTarget,
        dropOld = dropOld,
    }
    -- Пауза 0.06с (0.12с если менялся 3D-магазин): клиент гарантированно успеет получить новый Ammo1/Clip1
    -- и НЕ оборвёт анимацию перезарядки ARC9 HK416!
    local animDelay = switchedMagAtt and 0.12 or 0.06
    timer.Simple(animDelay, function()
        if not IsValid(ply) or not ply:Alive() or not IsValid(wep) or ply:GetActiveWeapon() ~= wep then return end
        local arc9ServerScaled = false
        if dropOld and wep.ARC9 then
            local origGPV = wep.GetProcessedValue
            local origSel = wep.Hook_SelectReloadAnimation
            local usedFastAnim = false
            if origGPV then
                wep.GetProcessedValue = function(self, val, ...)
                    local r = origGPV(self, val, ...)
                    if val == "ReloadTime" and not usedFastAnim and isnumber(r) then
                        return r * 0.72
                    end
                    return r
                end
            end
            wep.Hook_SelectReloadAnimation = function(self, anim, ...)
                local baseAnim = isfunction(origSel) and (origSel(self, anim, ...) or anim) or anim
                local tr = (self.TranslateAnimation and baseAnim) and self:TranslateAnimation(baseAnim) or baseAnim
                if isstring(tr) and tr:find("^reload") and not tr:find("fast") and self.HasAnimation then
                    local cand = tr .. "_fast"
                    if self:HasAnimation(cand) then
                        usedFastAnim = true
                        return cand
                    end
                end
                return baseAnim
            end
            pcall(wep.Reload, wep)
            if origGPV then wep.GetProcessedValue = origGPV end
            wep.Hook_SelectReloadAnimation = origSel
            arc9ServerScaled = true
        else
            pcall(wep.Reload, wep)
            if dropOld and wep.GetNextPrimaryFire then
                local rem = wep:GetNextPrimaryFire() - CurTime()
                if rem > 0.45 and rem < 8 then
                    wep:SetNextPrimaryFire(CurTime() + rem * 0.72)
                end
            end
        end
        -- Проверяем, реально ли пошла анимация; если нет — до 3 ретраев Reload()
        if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wep then
            ensureReloadStarted(ply, wep, 1)
        end
        if dropOld then
            net.Start("ZDF_Ext_FastReloadFX")
                net.WriteUInt(wep:EntIndex(), 16)
                net.WriteFloat(1.38)
                net.WriteBool(chambered <= 0)
                net.WriteBool(arc9ServerScaled)
            net.Send(ply)
        end
    end)

    if E.IsSafeHub(ply) then E.SaveProfile(ply) end
    E.SyncPlayer(ply)
end

-- Вставить конкретный магазин из инвентаря/рюкзака/схрона напрямую в надетое оружие (выручает для барабанов 2×2!)
function E.InsertMagIntoWeapon(ply, magGridName, magUid, slotId)
    if not IsValid(ply) or not ply:Alive() then return false end
    if magGridName == "container" or magGridName == "equip" then return false end
    if magGridName == "stash" and not E.IsSafeHub(ply) then return false end
    local prof = E.GetProfile(ply)
    local mg = E.GetGridFor(ply, magGridName)
    if not prof or not mg or not prof.equip then return false end
    local magIt = G.FindItem(mg, magUid)
    if not magIt or not E.IsMagItem(magIt.id) then return false end
    local mDef = E.GetDef(magIt.id)
    if not mDef then return false end

    local targetSlot, eqIt, cls = nil, nil, nil
    if isstring(slotId) and slotId ~= "" and prof.equip[slotId] then
        local cand = prof.equip[slotId]
        if cand and E.IsWeaponItem(cand.id) then
            local c = E.WeaponClassOf(cand.id)
            if isMagCompatWithWeapon(c, magIt.id) then
                targetSlot, eqIt, cls = slotId, cand, c
            end
        end
    else
        for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
            local cand = prof.equip[sn]
            if cand and E.IsWeaponItem(cand.id) then
                local c = E.WeaponClassOf(cand.id)
                if isMagCompatWithWeapon(c, magIt.id) then
                    targetSlot, eqIt, cls = sn, cand, c
                    break
                end
            end
        end
    end
    if not targetSlot or not eqIt or not cls then
        E.Notify(ply, "Нет подходящего надетого оружия для этого магазина!", "err")
        return false
    end

    local wDef = E.GetDef(eqIt.id)
    local equippedWep = nil
    for _, w in ipairs(ply:GetWeapons()) do
        if IsValid(w) and w:GetClass() == cls then equippedWep = w; break end
    end
    local oldCap = getEffectiveMagCap(cls, nil, eqIt, equippedWep)
    local newCap = getEffectiveMagCap(cls, magIt, nil, equippedWep)

    local oldClip = math.max(0, math.floor(tonumber(eqIt.clipAmmo) or 0))
    if IsValid(equippedWep) then
        local wMax = equippedWep:GetMaxClip1() or 0
        if wMax > 1 or oldCap <= 1 then
            oldClip = math.max(0, equippedWep:Clip1())
        end
    end
    -- Реальный патронник EFT: 1 патрон остаётся в стволе, новый магазин добавляет +1!
    local oldTotal = math.Clamp(oldClip, 0, oldCap + 1)
    local chambered = (oldTotal > 0) and 1 or 0
    local oldMagRounds = math.Clamp(oldTotal - chambered, 0, oldCap)
    local hadNoMag = eqIt.magRemoved and true or false
    local newMagAmmo = math.Clamp(math.floor(tonumber(magIt.magAmmo) or 0), 0, newCap)
    local targetTotal = newMagAmmo + chambered
    local savedX, savedY, savedRot, savedPIdx = magIt.x, magIt.y, magIt.rot, magIt.p or 1

    -- Временно вынимаем новый магазин, чтобы старый мог занять его же клетку (swap 1-в-1)
    G.RemoveItem(mg, magIt.uid)

    if not hadNoMag then
        local oldMagId = eqIt.magItemId or E.MakeMagItemId(cls) or magIt.id
        local oldBaseDef = E.GetDef(oldMagId)
        local ejExtra = { magAmmo = oldMagRounds }
        if oldBaseDef and (oldBaseDef.magCap or 0) ~= oldCap then
            ejExtra.magCap = oldCap
        elseif eqIt.magCap and eqIt.magCap > 1 then
            ejExtra.magCap = math.floor(eqIt.magCap)
        end
        local ejected = G.NewItem(oldMagId, 1, ejExtra)
        local placed = false
        if ejected then
            local ew, eh = G.GetDims(ejected, savedRot)
            if savedX and savedY and G.CanPlace(mg, savedX, savedY, ew, eh, nil, savedPIdx) then
                ejected.x, ejected.y, ejected.rot, ejected.p = savedX, savedY, savedRot, savedPIdx
                mg.items[#mg.items + 1] = ejected
                placed = true
            else
                local order = E.IsSafeHub(ply) and { magGridName, "rig", "pockets", "backpack", "stash" } or { magGridName, "rig", "pockets", "backpack" }
                local seen = {}
                for _, gn in ipairs(order) do
                    if not seen[gn] then
                        seen[gn] = true
                        local g = G.GetContainer(prof, gn)
                        if g and g.w > 0 and G.AddItem(g, ejected) then
                            placed = true
                            break
                        end
                    end
                end
            end
        end
        if not placed then
            -- Откатываем вставку, если старый магазин некуда деть
            local mw, mh = G.GetDims(magIt, savedRot)
            if savedX and savedY and G.CanPlace(mg, savedX, savedY, mw, mh, nil, savedPIdx) then
                magIt.x, magIt.y, magIt.rot, magIt.p = savedX, savedY, savedRot, savedPIdx
                mg.items[#mg.items + 1] = magIt
            else
                G.AddItem(mg, magIt)
            end
            E.Notify(ply, "Нет места для снятого старого магазина!", "err")
            return false
        end
    end

    eqIt.clipAmmo = targetTotal
    eqIt.magRemoved = nil
    eqIt.magItemId = magIt.id
    eqIt.magCap = newCap
    local playedReload = false
    if IsValid(equippedWep) then
        equippedWep._zdfSpawnClipLock = nil
        equippedWep._zdfSpawnClipWant = nil
        syncWeaponMagAttachment(ply, equippedWep, eqIt)
        local aid = resolveWeaponAmmoId(equippedWep)
        local isHolding = (ply:GetActiveWeapon() == equippedWep)
        if isHolding and newMagAmmo > 0 and aid and aid >= 0 then
            -- Запускаем настоящую анимацию перезарядки (тактическую при +1 в патроннике, полную при пустом патроннике)!
            ply:SetAmmo(newMagAmmo, aid)
            equippedWep:SetClip1(chambered)
            equippedWep:Reload()
            E.ReloadGuard[ply] = {
                wep = equippedWep, cls = cls, aid = aid,
                startClip = chambered, startedAt = CurTime(),
                targetClip = targetTotal, endsAt = CurTime() + 3.4,
                eqSlot = targetSlot, forceTarget = true,
            }
            playedReload = true
        else
            equippedWep:SetClip1(targetTotal)
            equippedWep._zdfSpawnClipWant = targetTotal
            equippedWep._zdfSpawnClipLock = CurTime() + 1.0
            timer.Simple(0.18, function()
                if IsValid(equippedWep) and not eqIt.magRemoved and not (E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == equippedWep) then
                    if equippedWep:Clip1() ~= targetTotal then
                        equippedWep:SetClip1(targetTotal)
                    end
                end
            end)
            if aid and aid >= 0 then ply:SetAmmo(0, aid) end
            local primAid = equippedWep:GetPrimaryAmmoType()
            if primAid and primAid >= 0 then ply:SetAmmo(0, primAid) end
            if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == equippedWep then
                E.ReloadGuard[ply] = nil
            end
        end
    end
    if E.IsSafeHub(ply) then E.SaveProfile(ply) end
    if not playedReload then
        if E.PlayUISound then E.PlayUISound("mag_install", ply) else ply:EmitSound("weapons/smg1/smg1_reload.wav", 64, 102, 0.8) end
    end
    local chTag = (chambered > 0) and "+1" or ""
    E.Notify(ply, string.format("Вставлен %s (%d/%d%s) в %s", mDef.name, newMagAmmo, newCap, chTag, (wDef and wDef.name) or cls))
    E.SyncPlayer(ply)
    return true
end

net.Receive("ZDF_Ext_MagReload", function(_, ply)
    local dropOld = net.ReadBool()
    handleRealReload(ply, dropOld)
end)

net.Receive("ZDF_Ext_MagInsertReq", function(_, ply)
    local magGridName = net.ReadString()
    local magUid      = net.ReadString()
    local slotId      = net.ReadString()
    E.InsertMagIntoWeapon(ply, magGridName, magUid, slotId)
end)

net.Receive("ZDF_Ext_MagPackReq", function(_, ply)
    local magGridName = net.ReadString()
    local magUid      = net.ReadString()
    local boxGridName = net.ReadString()
    local boxUid      = net.ReadString()
    E.StartMagPack(ply, magGridName, magUid, boxGridName ~= "" and boxGridName or nil, boxUid ~= "" and boxUid or nil)
end)

net.Receive("ZDF_Ext_MagUnloadReq", function(_, ply)
    local magGridName = net.ReadString()
    local magUid      = net.ReadString()
    local amount      = net.ReadUInt(10)
    E.UnloadMag(ply, magGridName, magUid, amount)
end)

-- Работа напрямую с патронником из окна «Сведения» (дослать 1 патрон или разрядить патронник!)
function E.ChamberAction(ply, srcName, uid, isSlot, slotId, action)
    if not IsValid(ply) or not ply:Alive() then return false end
    local prof = E.GetProfile(ply)
    if not prof then return false end
    local wIt
    if isSlot and slotId ~= "" and prof.equip then
        wIt = prof.equip[slotId]
    elseif srcName == "equip" and prof.equip then
        wIt = prof.equip[uid]
    else
        local g = E.GetGridFor(ply, srcName)
        wIt = g and G.FindItem(g, uid) or nil
    end
    if not wIt or not E.IsWeaponItem(wIt.id) then return false end
    local wDef = E.GetDef(wIt.id)
    if not wDef or wDef.isGrenade or wDef.isTube or wDef.tierKey == "melee" or wDef.tierKey == "utility" then return false end

    local cls = E.WeaponClassOf(wIt.id)
    local equippedWep = nil
    if isSlot or srcName == "equip" then
        for _, w in ipairs(ply:GetWeapons()) do
            if IsValid(w) and w:GetClass() == cls then equippedWep = w; break end
        end
    end
    local realCap = getEffectiveMagCap(cls, nil, wIt, equippedWep)
    local curAmmo = math.max(0, math.floor(tonumber(wIt.clipAmmo) or 0))
    if IsValid(equippedWep) then
        local wMax = equippedWep:GetMaxClip1() or 0
        if wMax > 1 or realCap <= 1 then curAmmo = math.max(0, equippedWep:Clip1()) end
    end
    curAmmo = math.Clamp(curAmmo, 0, realCap + 1)

    local realCal = wDef.realCal or "9×19"
    local order = E.IsSafeHub(ply) and { "rig", "pockets", "backpack", "stash" } or { "rig", "pockets", "backpack" }

    if action == "unload" then
        if curAmmo <= 0 then
            E.Notify(ply, "Патронник уже пуст.")
            return false
        end
        if not wIt.magRemoved and curAmmo > 1 then
            E.Notify(ply, "Сначала снимите магазин, чтобы полностью разрядить патронник!", "err")
            return false
        end
        local boxId = resolveLooseRoundId(realCal, (E.CALIBER_TO_BOX and E.CALIBER_TO_BOX[realCal]) or "ammo_556x45")
        if not tryAddAmmoStack(prof, boxId, 1, order) then
            E.Notify(ply, "Нет места для извлечённого патрона!", "err")
            return false
        end
        local newAmmo = math.max(0, curAmmo - 1)
        wIt.clipAmmo = newAmmo
        if IsValid(equippedWep) then
            equippedWep:SetClip1(newAmmo)
            if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == equippedWep then E.ReloadGuard[ply] = nil end
        end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        ply:EmitSound("weapons/pistol/pistol_empty.wav", 62, 108, 0.8)
        E.Notify(ply, string.format("Извлечён патрон из патронника (+1 %s)", realCal))
        E.SyncPlayer(ply)
        return true
    elseif action == "load" then
        if curAmmo > 0 then
            E.Notify(ply, "В патроннике уже есть патрон.")
            return false
        end
        local boxes = findCompatibleAmmoBoxes(prof, realCal, order, nil)
        if not boxes or #boxes == 0 then
            if hasSealedCompatibleBox(prof, realCal, order) then
                E.Notify(ply, "Сначала распакуйте коробку с патронами " .. realCal .. " (ПКМ → Распаковать или двойной клик)!", "err")
            else
                E.Notify(ply, "Нет одиночных патронов калибра " .. realCal .. "!", "err")
            end
            return false
        end
        local bx = boxes[1]
        bx.item.amt = (bx.item.amt or 1) - 1
        if bx.item.amt <= 0 then G.RemoveItem(bx.grid, bx.item.uid) end
        wIt.clipAmmo = 1
        if IsValid(equippedWep) then
            equippedWep._zdfSpawnClipLock = nil
            equippedWep._zdfSpawnClipWant = nil
            equippedWep:SetClip1(1)
            local aid = resolveWeaponAmmoId(equippedWep)
            if aid and aid >= 0 then ply:SetAmmo(0, aid) end
        end
        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
        ply:EmitSound("items/ammo_pickup.wav", 62, 112, 0.8)
        E.Notify(ply, string.format("Дослан 1 патрон в патронник (%s)", realCal))
        E.SyncPlayer(ply)
        return true
    end
    return false
end

net.Receive("ZDF_Ext_ChamberReq", function(_, ply)
    local srcName = net.ReadString()
    local uid     = net.ReadString()
    local isSlot  = net.ReadBool()
    local slotId  = net.ReadString()
    local action  = net.ReadString()
    E.ChamberAction(ply, srcName, uid, isSlot, slotId, action)
end)

net.Receive("ZDF_Ext_WeaponUnloadReq", function(_, ply)
    local srcName = net.ReadString()
    local uid     = net.ReadString()
    local isSlot  = net.ReadBool()
    local slotId  = net.ReadString()
    E.UnloadWeapon(ply, srcName, uid, isSlot, slotId)
end)

net.Receive("ZDF_Ext_MagPackCancel", function(_, ply)
    E.CancelMagPack(ply, false)
end)

-- Тик пошаговой набивки магазинов + страж резерва патронов
local nextGuardTick = 0
hook.Add("Think", "ZDF_Ext_MagThink", function()
    local now = CurTime()

    -- 1. Пошаговая зарядка магазинов
    for ply, pk in pairs(E.ActivePack) do
        if not IsValid(ply) or not ply:Alive() then
            E.ActivePack[ply] = nil
        elseif now >= pk.nextAt then
            local prof = E.GetProfile(ply)
            local mg = prof and E.GetGridFor(ply, pk.magGridName) or nil
            local magIt = mg and G.FindItem(mg, pk.magUid) or nil
            if not magIt then
                E.ActivePack[ply] = nil; sendPackState(ply, false)
            else
                local cur = math.floor(tonumber(magIt.magAmmo) or 0)
                if cur >= pk.cap then
                    E.ActivePack[ply] = nil; sendPackState(ply, false)
                    if E.IsSafeHub(ply) then E.SaveProfile(ply) end
                    E.Notify(ply, string.format("%s заряжен (%d/%d)!", pk.magName, cur, pk.cap))
                    E.SyncPlayer(ply)
                else
                    local boxes = findCompatibleAmmoBoxes(prof, pk.realCal, pk.conts, pk.boxUid)
                    if #boxes == 0 then
                        E.ActivePack[ply] = nil; sendPackState(ply, false)
                        if E.IsSafeHub(ply) then E.SaveProfile(ply) end
                        E.Notify(ply, string.format("Патроны кончились (%d/%d).", cur, pk.cap))
                        E.SyncPlayer(ply)
                    else
                        local bx = boxes[1]
                        local isUniv = (bx.def.ammoType == "__ACTIVE__")
                        local fill = isUniv and math.min(5, pk.cap - cur) or 1
                        cur = cur + fill
                        magIt.magAmmo = cur
                        bx.item.amt = (bx.item.amt or 0) - 1
                        if bx.item.amt <= 0 then G.RemoveItem(bx.grid, bx.item.uid) end
                        pk.added = pk.added + fill
                        pk.nextAt = now + PACK_TIME_PER_ROUND
                        ply:EmitSound("weapons/pistol/pistol_empty.wav", 48, math.random(138, 158), 0.55)
                        sendPackState(ply, true, { magName = pk.magName, cal = pk.realCal, cur = cur, max = pk.cap })
                        if pk.added % 4 == 0 or cur >= pk.cap then E.SyncPlayer(ply) end
                    end
                end
            end
        end
    end

    -- 2. Страж перезарядки + защита от бесконечного резерва
    if now < nextGuardTick then return end
    nextGuardTick = now + 0.12
    for ply, gd in pairs(E.ReloadGuard) do
        -- СТРАХОВКА: если флаг «идёт анимация» залип у оружия, страж с forceTarget
        -- каждый тик возвращал clip к targetClip -> патроны вообще не тратились.
        -- Через 6 секунд после старта страж закрывается принудительно.
        if not gd.hardEndsAt then gd.hardEndsAt = (gd.startedAt or now) + 6 end
        if not IsValid(ply) or not ply:Alive() or not IsValid(gd.wep) or ply:GetActiveWeapon() ~= gd.wep then
            if IsValid(ply) then
                if gd.isTube and gd.refundBoxId and gd.loaded then
                    local actual = IsValid(gd.wep) and math.max(0, (gd.wep:Clip1() or 0) - (gd.startClip or 0)) or 0
                    local refund = math.max(0, gd.loaded - actual)
                    if refund > 0 then
                        refundAmmoBoxes(E.GetProfile(ply), gd.refundBoxId, refund)
                        E.SyncPlayer(ply)
                    end
                end
                if gd.aid and gd.aid >= 0 then ply:SetAmmo(0, gd.aid) end
                if gd.extraAid and gd.extraAid >= 0 then ply:SetAmmo(0, gd.extraAid) end
            end
            E.ReloadGuard[ply] = nil
        else
            local wepClip = gd.wep:Clip1() or 0
            local tubeDone = false
            if gd.isTube then
                local w = gd.wep
                local isReloading = (w.GetReloading and w:GetReloading())
                    or (w.IsReloading and w:IsReloading())
                    or (w.GetIsReloading and w:GetIsReloading())
                    or (w.m_bReloading and true or false)
                    or (wepClip > (gd.startClip or 0) and wepClip < gd.targetClip)
                tubeDone = (wepClip >= gd.targetClip)
                    or (not isReloading and now >= (gd.startedAt or now) + 1.15)
                    or (now >= gd.endsAt)
            end
            local startClip = gd.startClip or 0
            -- Продлеваем страж по РЕАЛЬНОЙ анимации, а не по фиксированным 3.6с:
            -- иначе патроны выдавались мгновенно, пока оружие ещё перезаряжалось.
            local animRunning, animFinish = reloadIsRunning(gd.wep)
            if animRunning then
                if animFinish then
                    gd.endsAt = math.max(gd.endsAt or 0, animFinish + 0.30)
                else
                    gd.endsAt = math.max(gd.endsAt or 0, now + 0.30)
                end
            end
            local hitHardCap = now >= (gd.hardEndsAt or (now + 1))
            local stillBlocked = animRunning and not hitHardCap
            local magDone = (not gd.isTube) and (wepClip > startClip
                or (now >= gd.endsAt and not stillBlocked))
            if magDone or tubeDone then
                if gd.isTube then
                    -- Если ARC9/MW проиграл анимацию, но оставил 0 в стволе — честно дозаписываем targetClip!
                    if wepClip < gd.targetClip then
                        gd.wep:SetClip1(gd.targetClip)
                    elseif wepClip > gd.targetClip then
                        gd.wep:SetClip1(gd.targetClip)
                    end
                else
                    if gd.forceTarget and wepClip ~= gd.targetClip then
                        gd.wep:SetClip1(gd.targetClip)
                    else
                        local clamped = math.min(wepClip, gd.targetClip)
                        if wepClip > gd.targetClip then gd.wep:SetClip1(clamped) end
                        -- досыпаем только когда анимация действительно закончилась (или сработал hardEndsAt)
                        if clamped <= startClip and now >= gd.endsAt and (not stillBlocked or gd.noAnim) then
                            gd.wep:SetClip1(gd.targetClip)
                        end
                    end
                end
                if gd.aid and gd.aid >= 0 then ply:SetAmmo(0, gd.aid) end
                if gd.extraAid and gd.extraAid >= 0 then ply:SetAmmo(0, gd.extraAid) end
                E.ReloadGuard[ply] = nil
                E.CaptureWeaponClips(ply)
                if E.IsSafeHub(ply) then E.SaveProfile(ply) end
                E.SyncPlayer(ply)
            end
        end
    end

    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() and not E.ReloadGuard[ply] then
            local aw = ply:GetActiveWeapon()
            if IsValid(aw) then E.ZeroReserveForWeapon(ply, aw) end
        end
    end
end)

hook.Add("PlayerDisconnected", "ZDF_Ext_MagCleanup", function(ply)
    E.ActivePack[ply] = nil
    E.ReloadGuard[ply] = nil
end)

-- ── Диагностика патронов ───────────────────────────────────────────────────
concommand.Add("zdf_mag_status", function(ply)
    local function out(t)
        if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, t) else print(t) end
    end
    if not IsValid(ply) then return end
    local w = ply:GetActiveWeapon()
    out("[ZDF] === патроны ===")
    out("оружие: " .. (IsValid(w) and (w:GetClass() .. " | " .. tostring(w.PrintName)) or "нет в руках"))
    if IsValid(w) then
        local aid = w:GetPrimaryAmmoType()
        out(string.format("Clip1=%s Clip2=%s | тип патронов=%s резерв=%s",
            tostring(w:Clip1()), tostring(w:Clip2()), tostring(aid),
            tostring(aid and aid >= 0 and ply:GetAmmoCount(aid) or -1)))
        out(string.format("lock=%.2f want=%s", tonumber(w._zdfSpawnClipLock) or 0, tostring(w._zdfSpawnClipWant)))
    end
    local gd = E.ReloadGuard and E.ReloadGuard[ply]
    if gd then
        out(string.format("СТРАЖ ПЕРЕЗАРЯДКИ АКТИВЕН: cls=%s start=%s target=%s elapsed=%.1f c force=%s",
            tostring(gd.cls), tostring(gd.startClip), tostring(gd.targetClip),
            CurTime() - (gd.startedAt or CurTime()), tostring(gd.forceTarget)))
    else
        out("страж перезарядки: нет (норма)")
    end
    out("зарядка магазина: " .. (E.ActivePack and E.ActivePack[ply] and "идёт" or "нет"))
    out("ARC9=" .. tostring(ARC9 ~= nil))
end)

concommand.Add("zdf_mag_fix", function(ply)
    local n = 0
    for p, gd in pairs(E.ReloadGuard or {}) do
        if IsValid(p) then
            if IsValid(gd.wep) then gd.wep:SetClip1(gd.targetClip or gd.wep:Clip1()) end
            n = n + 1
        end
        E.ReloadGuard[p] = nil
    end
    for p in pairs(E.ActivePack or {}) do E.ActivePack[p] = nil end
    local msg = "Сброшено зависших стражей перезарядки: " .. n
    if IsValid(ply) then E.Notify(ply, msg, "ok") else print("[ZDF] " .. msg) end
end)
