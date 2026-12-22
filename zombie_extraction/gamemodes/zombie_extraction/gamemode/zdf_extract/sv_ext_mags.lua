if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_MagReload")
util.AddNetworkString("ZDF_Ext_MagPackReq")
util.AddNetworkString("ZDF_Ext_MagUnloadReq")
util.AddNetworkString("ZDF_Ext_WeaponUnloadReq")
util.AddNetworkString("ZDF_Ext_MagPackCancel")
util.AddNetworkString("ZDF_Ext_MagPackState")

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
                    eqIt.clipAmmo = math.max(0, wep:Clip1())
                end
            end
        end
    end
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

    local cap = mDef.magCap or 15
    local cur = math.Clamp(math.floor(tonumber(magIt.magAmmo) or 0), 0, cap)
    if cur >= cap then
        E.Notify(ply, "Магазин уже полон (" .. cur .. "/" .. cap .. ").")
        return false
    end

    local searchConts = E.IsBunkerMap() and { "pockets", "rig", "backpack", "stash" } or { "pockets", "rig", "backpack" }
    local boxes = findCompatibleAmmoBoxes(prof, mDef.realCal, searchConts, boxUid)
    if #boxes == 0 then
        E.Notify(ply, "Нет патронов калибра " .. mDef.realCal .. " для этого магазина!", "err")
        return false
    end

    -- МГНОВЕННАЯ набивка со Спидлоадером!
    if E.HasSpeedloader(prof) then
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
        if E.IsBunkerMap() then E.SaveProfile(ply) end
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
    local cap = (mDef and mDef.magCap) or 15
    local cur = math.floor(tonumber(magIt.magAmmo) or 0)
    if cur <= 0 then E.Notify(ply, "Магазин пуст."); return false end

    local req = math.floor(tonumber(amount) or 0)
    local pull = (req > 0) and math.min(cur, req) or cur
    local boxId = (mDef and mDef.boxId) or E.CALIBER_TO_BOX[mDef and mDef.realCal or "9×19"] or "ammo_9x19"
    local order = E.IsBunkerMap() and { "stash", "backpack", "rig", "pockets" } or { "backpack", "rig", "pockets" }
    if not tryAddAmmoStack(prof, boxId, pull, order) then
        E.Notify(ply, "Нет места для выгруженных патронов!", "err")
        return false
    end

    local left = cur - pull
    magIt.magAmmo = left
    if E.IsBunkerMap() then E.SaveProfile(ply) end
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
    local realCap = (E.REAL_MAG_CAPS and E.REAL_MAG_CAPS[string.lower(cls)]) or wDef.clipSize or 15
    local equippedWep = nil
    if isSlot or srcName == "equip" then
        for _, w in ipairs(ply:GetWeapons()) do
            if IsValid(w) and w:GetClass() == cls then equippedWep = w; break end
        end
    end

    local curAmmo = math.max(0, math.floor(tonumber(wIt.clipAmmo) or 0))
    if IsValid(equippedWep) then
        local wMax = equippedWep:GetMaxClip1() or 0
        if wMax > 1 or realCap <= 1 then
            curAmmo = math.max(0, equippedWep:Clip1())
        end
    end
    curAmmo = math.Clamp(curAmmo, 0, realCap)

    -- 1) Трубчатые дробовики/револьверы: выгружаем патроны напрямую в коробку
    if wDef.isTube then
        if curAmmo <= 0 then E.Notify(ply, "Оружие уже пусто."); return false end
        local boxId = E.CALIBER_TO_BOX[wDef.realCal or "12×70"] or "ammo_12x70"
        local order = E.IsBunkerMap() and { "stash", "backpack", "rig", "pockets" } or { "rig", "pockets", "backpack" }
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
        if E.IsBunkerMap() then E.SaveProfile(ply) end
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

    local magId = E.MakeMagItemId(cls)
    local magIt = G.NewItem(magId, 1, { magAmmo = curAmmo })
    if not magIt then return false end

    local order = E.IsBunkerMap() and { "rig", "pockets", "backpack", "stash" } or { "rig", "pockets", "backpack" }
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

    wIt.clipAmmo = 0
    wIt.magRemoved = true
    if IsValid(equippedWep) then
        equippedWep:SetClip1(0)
        local aid = equippedWep:GetPrimaryAmmoType()
        if aid and aid >= 0 then ply:SetAmmo(0, aid) end
        if E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == equippedWep then
            E.ReloadGuard[ply] = nil
        end
    end
    if E.IsBunkerMap() then E.SaveProfile(ply) end
    ply:EmitSound("weapons/pistol/pistol_empty.wav", 64, 96, 0.8)
    E.Notify(ply, string.format("Снят магазин (%d/%d) → %s", curAmmo, realCap, CONT_LABELS[placedIn] or placedIn))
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
            E.Notify(ply, "Нет патронов " .. def.realCal .. " в разгрузке/карманах!", "err")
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

    -- 2) Магазинное оружие: ТОЛЬКО магазины для ЭТОГО оружия из разгрузки и карманов!
    if E.ReloadGuard[ply] then return end -- перезарядка уже идёт
    local magId = E.MakeMagItemId(cls)
    local best, bestGrid, bestGridName
    for _, gn in ipairs({ "rig", "pockets" }) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.id == magId and (it.magAmmo or 0) > 0 then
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
            E.Notify(ply, "Заряженные магазины лежат в РЮКЗАКЕ! Переложите их в разгрузку/карманы.", "err")
        else
            E.Notify(ply, "Нет заряженных магазинов для " .. def.name .. " в разгрузке/карманах!", "err")
        end
        return
    end

    local newAmmo = math.Clamp(math.floor(best.magAmmo or 0), 1, maxClip)
    local oldClip = math.Clamp(curClip, 0, maxClip)
    local eqSlot, eqIt = findEquipSlotForClass(prof, cls)
    local hadNoMag = (eqIt and eqIt.magRemoved) and true or false
    -- Убираем новый магазин из разгрузки/карманов
    G.RemoveItem(bestGrid, best.uid)

    -- Старый магазин: если стоял — при [R×2] сбрасываем на землю, при [R] убираем в разгрузку → карманы → рюкзак.
    -- Если магазин был ранее снят (magRemoved), фантомный старый магазин не создаём!
    if not hadNoMag then
        local ejected = G.NewItem(magId, 1, { magAmmo = oldClip })
        if ejected then
            if dropOld then
                E.SpawnWorldItem(ply:GetShootPos() + ply:GetAimVector() * 24 - Vector(0, 0, 12), Vector(0, 0, -40), ejected)
                ply:EmitSound("physics/metal/weapon_impact_soft1.wav", 62, 125, 0.75)
                E.Notify(ply, string.format("Сброс магазина (%d/%d) — R×2!", oldClip, maxClip))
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
                    E.Notify(ply, string.format("Магазин (%d/%d) убран в рюкзак.", oldClip, maxClip))
                end
            end
        end
    end

    if eqIt then
        eqIt.clipAmmo = newAmmo
        eqIt.magRemoved = nil
    end

    -- Даём ровно нужное число патронов в резерв для анимации перезарядки, затем сбрасываем резерв в 0!
    ply:SetAmmo(newAmmo, aid)
    if wep:Clip1() >= newAmmo then
        -- Если в стволе было больше/равно патронов (редкий случай), просто обновляем клип напрямую
        wep:SetClip1(newAmmo)
        ply:SetAmmo(0, aid)
        if E.PlayUISound then E.PlayUISound("mag_install", ply) else ply:EmitSound("weapons/smg1/smg1_reload.wav", 62, 105, 0.7) end
    else
        wep:SetClip1(0)
        wep:Reload()
        E.ReloadGuard[ply] = { wep = wep, cls = cls, aid = aid, targetClip = newAmmo, endsAt = CurTime() + (dropOld and 2.6 or 3.4), eqSlot = eqSlot }
    end

    if E.IsBunkerMap() then E.SaveProfile(ply) end
    E.SyncPlayer(ply)
end

net.Receive("ZDF_Ext_MagReload", function(_, ply)
    local dropOld = net.ReadBool()
    handleRealReload(ply, dropOld)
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
                    if E.IsBunkerMap() then E.SaveProfile(ply) end
                    E.Notify(ply, string.format("%s заряжен (%d/%d)!", pk.magName, cur, pk.cap))
                    E.SyncPlayer(ply)
                else
                    local boxes = findCompatibleAmmoBoxes(prof, pk.realCal, pk.conts, pk.boxUid)
                    if #boxes == 0 then
                        E.ActivePack[ply] = nil; sendPackState(ply, false)
                        if E.IsBunkerMap() then E.SaveProfile(ply) end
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
            if (not gd.isTube and (wepClip > 0 or now >= gd.endsAt)) or tubeDone then
                if gd.isTube then
                    -- Если ARC9/MW проиграл анимацию, но оставил 0 в стволе — честно дозаписываем targetClip!
                    if wepClip < gd.targetClip then
                        gd.wep:SetClip1(gd.targetClip)
                    elseif wepClip > gd.targetClip then
                        gd.wep:SetClip1(gd.targetClip)
                    end
                else
                    local clamped = math.min(wepClip, gd.targetClip)
                    if wepClip > gd.targetClip then gd.wep:SetClip1(clamped) end
                    if clamped <= 0 and now >= gd.endsAt then gd.wep:SetClip1(gd.targetClip) end
                end
                if gd.aid and gd.aid >= 0 then ply:SetAmmo(0, gd.aid) end
                if gd.extraAid and gd.extraAid >= 0 then ply:SetAmmo(0, gd.extraAid) end
                E.ReloadGuard[ply] = nil
                E.CaptureWeaponClips(ply)
                if E.IsBunkerMap() then E.SaveProfile(ply) end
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
