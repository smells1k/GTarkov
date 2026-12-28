if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid
local A = E.Atts

util.AddNetworkString("ZDF_Ext_AttInstall")
util.AddNetworkString("ZDF_Ext_AttRemove")
util.AddNetworkString("ZDF_Ext_AttSync")
util.AddNetworkString("ZDF_Ext_AttRequest")

local function clearArc9Caches(wep)
    if not IsValid(wep) then return end
    -- Обходим баг ARC9 sh_subatts.lua:45 (`+ 3 < CurTime()` возвращает старый GetSubSlotListCache навсегда)
    wep.GetSubSlotListCache = nil
    wep.ElementTablesCache  = nil
    wep.ElementsCache       = nil
    wep.AffectorsCache      = nil
    wep.AttPosCache         = {}
    wep.CacheLastInvalidation = CurTime()
end

local function patchArc9Entity(wep)
    if not IsValid(wep) then return end
    if not wep._zdfArc9Patched then
        wep._zdfArc9Patched = true
        -- Мы сами валидируем слоты через ZDF_Ext_AttInstall; не даём ARC9 PruneAttachments молча срезать саб-слоты
        if wep.PruneAttachments then
            wep.PruneAttachments = function() return end
        end
    end
    -- Глушим автозагрузку/сохранение пресетов ARC9 из песочницы (не трогая сами файлы и настройки песочницы!)
    for _, pn in ipairs({ "LoadPreset", "LoadPresetFromTable", "SavePreset", "ImportPreset" }) do
        if isfunction(wep[pn]) and not wep["_zdfBlocked_" .. pn] then
            wep["_zdfBlocked_" .. pn] = true
            wep[pn] = function() return false end
        end
    end
end

local function patchArc9BaseTable()
    if not weapons or not weapons.GetStored then return end
    local arc9Base = weapons.GetStored("arc9_base")
    if istable(arc9Base) and not arc9Base._zdfBasePresetPatched then
        arc9Base._zdfBasePresetPatched = true
        for _, pn in ipairs({ "LoadPreset", "LoadPresetFromTable", "SavePreset", "ImportPreset" }) do
            if isfunction(arc9Base[pn]) then
                arc9Base[pn] = function() return false end
            end
        end
        if arc9Base.PruneAttachments then
            arc9Base.PruneAttachments = function() return end
        end
    end
end

local function getFactoryArcTree(cls, fallbackSlots)
    if weapons and weapons.Get then
        local sw = weapons.Get(cls)
        if istable(sw) and istable(sw.Attachments) and #sw.Attachments > 0 then
            return sw.Attachments
        end
    end
    return fallbackSlots
end

local function sendAttSyncToClient(ply, wep, itemAtts, btype)
    if not IsValid(wep) then return end
    local norm = (A.NormalizeAttMap and A.NormalizeAttMap(itemAtts)) or {}
    local json = util.TableToJSON(norm) or "{}"
    net.Start("ZDF_Ext_AttSync")
        net.WriteEntity(wep)
        net.WriteUInt(wep:EntIndex(), 16)
        net.WriteString(wep:GetClass() or "")
        net.WriteString(btype or "")
        net.WriteString(json)
    if IsValid(ply) then
        net.Send(ply)
    else
        net.Broadcast()
    end
end

local function canUseStash(ply)
    return E.IsSafeHub(ply)
end

local function findWeaponItem(ply, prof, wepLoc, wepUid, isSlot, slotId)
    if isSlot then
        if not prof.equip or not slotId or slotId == "" then return nil, nil end
        return prof.equip[slotId], "equip"
    end
    if wepLoc == "stash" and not canUseStash(ply) then return nil, nil end
    if wepLoc == "container" then return nil, nil end
    local fg = E.GetGridFor(ply, wepLoc)
    if not fg then return nil, nil end
    return G.FindItem(fg, wepUid), fg
end

local function tryGiveBackItem(ply, prof, itemId, preferGrid)
    local it = G.NewItem(itemId, 1)
    if not it then return false end
    local order = {}
    if preferGrid and preferGrid ~= "equip" and (preferGrid ~= "stash" or canUseStash(ply)) then
        order[#order + 1] = preferGrid
    end
    if canUseStash(ply) then order[#order + 1] = "stash" end
    order[#order + 1] = "backpack"
    order[#order + 1] = "rig"
    order[#order + 1] = "pockets"
    local tried = {}
    for _, gn in ipairs(order) do
        if not tried[gn] then
            tried[gn] = true
            local g = G.GetContainer(prof, gn)
            if g and g.w > 0 and G.AddItem(g, it) then return true end
        end
    end
    return false
end

local function parsePath(pathStr)
    local parts = {}
    for seg in string.gmatch(tostring(pathStr or ""), "%d+") do
        parts[#parts + 1] = tonumber(seg)
    end
    return parts
end

local function isSkippedArcSlot(sl)
    local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
    local cl = string.lower(catStr)
    if string.find(cl, "universal_camo", 1, true)
        or string.find(cl, "charm", 1, true)
        or string.find(cl, "sticker", 1, true)
        or string.find(cl, "cosmetic", 1, true)
        or string.find(cl, "ammo", 1, true)
        or (string.find(cl, "extra", 1, true) and not string.find(cl, "extract", 1, true)) then
        return true
    end
    if string.find(cl, "magwell", 1, true) or string.find(cl, "magcatch", 1, true)
        or string.find(cl, "magrelease", 1, true) or string.find(cl, "magpouch", 1, true)
        or string.find(cl, "maglock", 1, true) or string.find(cl, "magbutton", 1, true) then
        return false
    end
    return string.find(cl, "_mag", 1, true)
        or string.find(cl, "mag_", 1, true)
        or cl == "mag"
        or string.find(cl, "stanag", 1, true)
        or string.find(cl, "akmag", 1, true)
        or string.find(cl, "pmag", 1, true)
        or string.find(cl, "glockmag", 1, true)
end

local function catOverlapArc(a, b)
    if not a or not b then return false end
    local sa = {}
    if istable(a) then for _, v in ipairs(a) do if isstring(v) then sa[string.lower(v)] = true end end
    elseif isstring(a) then sa[string.lower(a)] = true end
    if istable(b) then for _, v in ipairs(b) do if isstring(v) and sa[string.lower(v)] then return true end end
    elseif isstring(b) then if sa[string.lower(b)] then return true end end
    return false
end

local function matchDefSubArc(defList, idx, sl)
    if not istable(defList) then return nil end
    local d = defList[idx]
    if istable(d) and (not sl or not sl.Category or not d.Category or catOverlapArc(sl.Category, d.Category)) then
        return d
    end
    if sl and sl.Category then
        for _, cand in ipairs(defList) do
            if istable(cand) and cand.Category and catOverlapArc(sl.Category, cand.Category) then
                return cand
            end
        end
    end
    return istable(d) and d or nil
end

local function attFitsArcSlot(attId, sl)
    if not isstring(attId) or attId == "" or not ARC9 or not istable(ARC9.Attachments) then return false end
    local at = ARC9.Attachments[attId]
    if not istable(at) then return false end
    return catOverlapArc(at.Category, sl and sl.Category)
end

local function snapshotArcTree(slotList)
    local out = {}
    if not istable(slotList) then return out end
    for i, sl in ipairs(slotList) do
        if istable(sl) then
            local node = {
                Installed = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil,
                Category = sl.Category,
                SubAttachments = {},
            }
            if istable(sl.SubAttachments) then
                node.SubAttachments = snapshotArcTree(sl.SubAttachments)
            end
            out[i] = node
        end
    end
    return out
end

-- ═══ EFT "extras" (доп. аксессуары/слоты) — вырезаем полностью ═══
-- Они ломают сборку ARC9 (нулевые модели, сдвиг костей, битые элементы) и в EFT-логике
-- не нужны: трофейные «приблуды» на стволах. Фильтруем и в пулах, и в сохранённых обвесах.
local function isExtraAttId(attId)
    if not isstring(attId) or attId == "" then return false end
    local idl = string.lower(attId)
    if string.find(idl, "eft_extra", 1, true) or string.find(idl, "_extras", 1, true) or string.find(idl, "extras_", 1, true) then return true end
    local at = ARC9 and istable(ARC9.Attachments) and ARC9.Attachments[attId] or nil
    if istable(at) then
        local cs = istable(at.Category) and string.lower(table.concat(at.Category, ",")) or string.lower(tostring(at.Category or ""))
        if string.find(cs, "extra", 1, true) and not string.find(cs, "extract", 1, true) then return true end
    end
    return false
end
E.IsExtraAttId = isExtraAttId

function E.PruneExtraAtts(attMap)
    if not istable(attMap) then return attMap end
    for k, v in pairs(attMap) do
        if isstring(v) and isExtraAttId(v) then
            attMap[k] = nil
        elseif istable(v) then
            E.PruneExtraAtts(v)
        end
    end
    return attMap
end

-- Применение установленных обвесов на живое оружие ARC9 / MW Base (официальное API: BuildSubAttachments + SendWeapon / CreateAttachmentEntity)
function E.ApplyWeaponAttachments(ply, wep, item, force)
    if not IsValid(wep) or not item then return end
    local cls = wep:GetClass()
    local btype = A.GetWeaponBaseType(cls)
    if not btype then return end
    local itemAtts = A.NormalizeAttMap(item.atts) or {}
    -- чистим EFT-extras, которые могли попасть в профиль раньше (иначе ствол остаётся поломанным)
    if E.PruneExtraAtts then E.PruneExtraAtts(itemAtts) end
    item.atts = (not table.IsEmpty(itemAtts)) and itemAtts or nil

    local magDef = (item.magItemId and E.GetDef) and E.GetDef(item.magItemId) or nil
    local wantMagAtt = (magDef and isstring(magDef.magAttId) and magDef.magAttId ~= "") and magDef.magAttId or ""
    local wantMagCap = math.floor(tonumber((magDef and magDef.magCap) or item.magCap) or 0)
    local wantMagHint = (magDef and isstring(magDef.name) and string.find(string.lower(magDef.name), "big", 1, true)) and "bigstick" or ""
    if wep.SetNW2String then wep:SetNW2String("ZDF_MagAttId", wantMagAtt) end
    if wep.SetNW2Int then wep:SetNW2Int("ZDF_MagCap", wantMagCap) end

    local attHash = (util.TableToJSON(itemAtts) or "{}") .. "|mag:" .. wantMagAtt .. ":" .. tostring(wantMagCap)
    if not force and wep._zdfAppliedHash == attHash then return end

    wep._zdfAllowMod = true
    wep._zdfAppliedHash = attHash

    -- Глушим встроенное меню кастомизации прямо на уровне энтити
    if wep.GetCustomize and wep:GetCustomize() and wep.SetCustomize then
        pcall(wep.SetCustomize, wep, false)
    end
    if wep.GetIsCustomizing and wep:GetIsCustomizing() and wep.SetIsCustomizing then
        pcall(wep.SetIsCustomizing, wep, false)
    end

    local savedClip = wep.Clip1 and wep:Clip1() or nil

    if btype == "arc9" then
        patchArc9Entity(wep)
        local ok, err = pcall(function()
            local slots = wep.Attachments
            if not istable(slots) then return end

            -- Берём ЧИСТОЕ заводское дерево из weapons.Get(cls), а НЕ из живой энтити (которую мог загрязнить автосейв песочницы ARC9!)
            if not wep._zdfDefaultTree and #slots > 0 then
                local factorySlots = getFactoryArcTree(cls, slots)
                wep._zdfDefaultTree = snapshotArcTree(factorySlots)
            end

            -- Строим дерево строго в формате SWEP:BuildSubAttachments(tbl) (из ARC9 sh_net.lua)
            -- Для саб-слотов ВСЕГДА берём каноническую attTbl.Attachments, чтобы пустой sl.SubAttachments не обнулил ветку (например, прицел на стволе!)
            local function buildTree(slotList, defList, prefix, depth)
                local out = {}
                if not istable(slotList) then return out end
                for i, sl in ipairs(slotList) do
                    if istable(sl) then
                        local defNode = matchDefSubArc(defList, i, sl)
                        local defCand = (defNode and isstring(defNode.Installed) and defNode.Installed ~= "") and defNode.Installed or nil
                        if defCand and sl.Category and not attFitsArcSlot(defCand, sl) then defCand = nil end
                        local slDef = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil
                        local path = prefix and (prefix .. "." .. i) or tostring(i)
                        local isHidden = sl.Hidden and true or false
                        local isSkipped = isSkippedArcSlot(sl)
                        local target = nil
                        if isHidden then
                            target = defCand or slDef
                        elseif isSkipped then
                            -- Для слота магазина ставим реальный вставленный магазин из инвентаря (включая кросс-семейство g17 <-> g19x по ёмкости!);
                            -- иначе сбрасываем магазины/камуфляж/чармы/стикеры на ЗАВОДСКОЙ стандарт
                            if wantMagAtt ~= "" and E.SlotAcceptsMagAtt and E.SlotAcceptsMagAtt(sl, wantMagAtt) then
                                target = wantMagAtt
                            elseif wantMagCap >= 5 and E.FindMagAttForSlotAndCap and (function()
                                local cl = string.lower(istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or ""))
                                return (string.find(cl, "_mag", 1, true) or string.find(cl, "mag_", 1, true) or cl == "mag" or string.find(cl, "stanag", 1, true) or string.find(cl, "glockmag", 1, true))
                                    and not (string.find(cl, "ammo", 1, true) or string.find(cl, "magwell", 1, true) or string.find(cl, "magcatch", 1, true) or string.find(cl, "magrelease", 1, true))
                            end)() then
                                local fbAtt = E.FindMagAttForSlotAndCap(sl, wantMagCap, wantMagHint)
                                if fbAtt then
                                    target = fbAtt
                                    if wep.SetNW2String and fbAtt ~= wantMagAtt then wep:SetNW2String("ZDF_MagAttId", fbAtt) end
                                else
                                    target = (defNode ~= nil) and (defCand or slDef) or slDef
                                end
                            elseif defNode ~= nil then
                                target = defCand or slDef
                            else
                                target = slDef
                            end
                        else
                            local want = A.GetAtt(itemAtts, path)
                            local defAtt = defCand or slDef
                            if want == false then
                                target = sl.Integral and defAtt or nil
                            elseif isstring(want) and want ~= "" and ARC9 and ARC9.Attachments and ARC9.Attachments[want] then
                                target = want
                            else
                                target = defAtt
                            end
                        end

                        local node = { Installed = target, SubAttachments = {} }
                        if target and depth < 5 then
                            local attTbl = ARC9 and ARC9.Attachments and ARC9.Attachments[target] or nil
                            if attTbl and istable(attTbl.Attachments) and #attTbl.Attachments > 0 then
                                -- Сохраняем совместимые заводские саб-слоты (напр. газблок HK416 при замене ствола 14.5" -> 20"!)
                                local subDef = (defNode and istable(defNode.SubAttachments) and #defNode.SubAttachments > 0) and defNode.SubAttachments
                                    or (istable(sl.SubAttachments) and sl.SubAttachments or nil)
                                node.SubAttachments = buildTree(attTbl.Attachments, subDef, path, depth + 1)
                            end
                        end
                        out[i] = node
                    end
                end
                return out
            end

            local tree = buildTree(slots, wep._zdfDefaultTree, nil, 0)
            -- Запрещаем ARC9 PostModify перезаписать магазин полным патронником
            wep.AlreadyGaveAmmo = true

            if wep.BuildSubAttachments then
                wep:BuildSubAttachments(tree)
            else
                local function directApply(slotList, nodeList)
                    for i, node in pairs(nodeList or {}) do
                        local sl = slotList[i]
                        if istable(sl) then
                            sl.Installed = node.Installed
                            if istable(sl.SubAttachments) and istable(node.SubAttachments) then
                                directApply(sl.SubAttachments, node.SubAttachments)
                            end
                        end
                    end
                end
                directApply(slots, tree)
            end

            clearArc9Caches(wep)
            if wep.BuildAttachmentAddresses then pcall(wep.BuildAttachmentAddresses, wep) end
            if wep.InvalidateCache then wep:InvalidateCache() end
            if wep.DoInvalidateCache then wep:DoInvalidateCache() end
            if wep.PostModify then wep:PostModify() end
            clearArc9Caches(wep)
            if wep.SendWeapon then wep:SendWeapon()
            elseif wep.NetworkWeapon then wep:NetworkWeapon() end
        end)
        if not ok then
            print("[ZDF_ATTS ERR] arc9 " .. tostring(cls) .. ": " .. tostring(err))
        end

        -- Прямой синк на клиент в обход arc9_atts_nocustomize / ValidateInventoryForNewTree
        sendAttSyncToClient(nil, wep, itemAtts, "arc9")

        -- Контрольный повтор SendWeapon + ZDF_Ext_AttSync + защита от сброса Clip1 (с защитой от устаревших таймеров)
        wep._zdfSvSyncSeq = (wep._zdfSvSyncSeq or 0) + 1
        local mySeq = wep._zdfSvSyncSeq
        timer.Simple(0.12, function()
            if not IsValid(wep) or wep._zdfSvSyncSeq ~= mySeq then return end
            if E.ReloadGuard and E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wep then return end
            local authClip = tonumber(item.clipAmmo)
            local baseClip = (authClip ~= nil) and math.floor(authClip) or savedClip
            if baseClip ~= nil and wep.SetClip1 then
                local wMax = (wep.GetMaxClip1 and wep:GetMaxClip1()) or 0
                local maxAllow = math.max(wMax, tonumber(item.magCap) or 0) + 1
                local c = item.magRemoved and math.Clamp(baseClip, 0, 1) or ((maxAllow > 2) and math.min(baseClip, maxAllow) or baseClip)
                if wep:Clip1() ~= c then wep:SetClip1(c) end
            end
        end)
        if force then
            for _, delay in ipairs({ 0.30, 1.0, 2.2, 4.0 }) do
                timer.Simple(delay, function()
                    if not IsValid(wep) or wep._zdfSvSyncSeq ~= mySeq then return end
                    if IsValid(ply) and E.ReloadGuard and E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wep then return end
                    if wep.SendWeapon then pcall(wep.SendWeapon, wep) end
                    sendAttSyncToClient(nil, wep, itemAtts, "arc9")
                end)
            end
        end
    elseif btype == "mw" then
        -- Если обвесы пустые и мы ещё ни разу не трогали это MW-оружие — не спавним лишних сущностей
        if not force and table.IsEmpty(itemAtts) and not wep._zdfTouchedMW then
            timer.Simple(0.1, function() if IsValid(wep) then wep._zdfAllowMod = false end end)
            return
        end
        wep._zdfTouchedMW = true
        local ok, err = pcall(function()
            local cust = wep.Customization
            if not istable(cust) then return end
            local changed = false
            for i, grp in ipairs(cust) do
                if istable(grp) and #grp >= 2 then
                    local path = tostring(i)
                    local want = A.GetAtt(itemAtts, path)
                    local targetIdx = 1
                    if isstring(want) and want ~= "" then
                        for k = 2, #grp do
                            if grp[k] == want then targetIdx = k; break end
                        end
                    elseif wantMagAtt ~= "" then
                        for k = 2, #grp do
                            if grp[k] == wantMagAtt then targetIdx = k; break end
                        end
                    end
                    local curIdx = (wep.GetAttachmentIndex and wep:GetAttachmentIndex(i)) or nil
                    if curIdx == nil and istable(wep.m_CustomizationInUse) and wep.m_CustomizationInUse[i] then
                        curIdx = wep.m_CustomizationInUse[i].Index or wep.m_CustomizationInUse[i]
                    end
                    if curIdx ~= targetIdx or force then
                        local attCls = grp[targetIdx]
                        local did = false
                        if isstring(attCls) and wep.CreateAttachmentEntity then
                            local okC, errC = pcall(wep.CreateAttachmentEntity, wep, attCls)
                            if okC then did = true
                            else print("[ZDF_ATTS ERR] mw CreateAttachmentEntity " .. tostring(attCls) .. ": " .. tostring(errC)) end
                        end
                        if not did and wep.Attach then
                            pcall(wep.Attach, wep, i, targetIdx)
                            did = true
                        elseif not did and wep.SetAttachment then
                            pcall(wep.SetAttachment, wep, i, targetIdx)
                            did = true
                        end
                        if did then changed = true end
                    end
                end
            end
            if changed then
                if wep.BuildCustomizedGun then pcall(wep.BuildCustomizedGun, wep) end
                if wep.NetworkWeapon then pcall(wep.NetworkWeapon, wep) end
            end
        end)
        if not ok then
            print("[ZDF_ATTS ERR] mw " .. tostring(cls) .. ": " .. tostring(err))
        end
        sendAttSyncToClient(nil, wep, itemAtts, "mw")
        timer.Simple(0.12, function()
            if not IsValid(wep) then return end
            if E.ReloadGuard and E.ReloadGuard[ply] and E.ReloadGuard[ply].wep == wep then return end
            local authClip = tonumber(item.clipAmmo)
            local baseClip = (authClip ~= nil) and math.floor(authClip) or savedClip
            if baseClip ~= nil and wep.SetClip1 then
                local c = item.magRemoved and math.Clamp(baseClip, 0, 1) or baseClip
                if wep:Clip1() ~= c then wep:SetClip1(c) end
            end
        end)
    end

    timer.Simple(0.15, function()
        if IsValid(wep) then wep._zdfAllowMod = false end
    end)
end

local function reapplyIfEquipped(ply, wepItem, force)
    if not IsValid(ply) or not ply:Alive() or not wepItem then return end
    local cls = E.WeaponClassOf(wepItem.id)
    if not cls then return end
    local wep = ply:GetWeapon(cls)
    if IsValid(wep) then
        E.ApplyWeaponAttachments(ply, wep, wepItem, force)
    end
end

-- Установка обвеса из инвентаря/схрона на оружие
net.Receive("ZDF_Ext_AttInstall", function(_, ply)
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.GetProfile(ply)
    if not prof then return end

    local wepLoc   = net.ReadString()
    local wepUid   = net.ReadString()
    local isSlot   = net.ReadBool()
    local slotId   = net.ReadString()
    local slotPath = net.ReadString()
    local attLoc   = net.ReadString()
    local attUid   = net.ReadString()

    local wepIt = findWeaponItem(ply, prof, wepLoc, wepUid, isSlot, slotId)
    if not wepIt or not E.IsWeaponItem(wepIt.id) then
        E.Notify(ply, "Оружие не найдено!", "err"); return
    end
    local cls = E.WeaponClassOf(wepIt.id)
    local btype = A.GetWeaponBaseType(cls)
    if not btype then
        E.Notify(ply, "Это оружие не поддерживает модификацию.", "err"); return
    end

    if attLoc == "stash" and not canUseStash(ply) then
        E.Notify(ply, "Схрон доступен только в бункере!", "err"); return
    end
    local attGrid = E.GetGridFor(ply, attLoc)
    if not attGrid or attLoc == "container" then return end
    local attIt = G.FindItem(attGrid, attUid)
    if not attIt or not A.IsAttItem(attIt.id) then
        E.Notify(ply, "Обвес не найден!", "err"); return
    end

    wepIt.atts = istable(wepIt.atts) and wepIt.atts or {}
    local slots = A.GetWeaponSlots(cls, wepIt.atts)
    local slot = nil
    for _, s in ipairs(slots) do
        if s.path == slotPath then slot = s; break end
    end
    if not slot then
        E.Notify(ply, "Слот не найден!", "err"); return
    end
    if not A.IsAttCompatibleWithSlot(slot, attIt.id) then
        E.Notify(ply, "Этот обвес не подходит к выбранному слоту!", "err"); return
    end

    local _, newAid = A.ParseItemId(attIt.id)
    if slot.installed == newAid then return end

    -- Сначала забираем новый обвес (чтобы освободить место под старый при обмене)
    local removedAtt = G.RemoveItem(attGrid, attUid)
    if not removedAtt then return end

    -- Возвращаем старый НЕ-штатный обвес (+ дочерние не-штатные саб-обвесы ARC9)
    local toReturn = {}
    if slot.installed and slot.installed ~= slot.defaultId then
        toReturn[#toReturn + 1] = A.MakeItemId(btype, slot.installed)
    end
    local childPrefix = slotPath .. "."
    local removedChildren = {}
    for _, cs in ipairs(slots) do
        if string.StartWith(cs.path, childPrefix) and cs.installed and cs.installed ~= cs.defaultId then
            toReturn[#toReturn + 1] = A.MakeItemId(btype, cs.installed)
            removedChildren[#removedChildren + 1] = cs.path
        end
    end

    local returnedOk = {}
    for _, retId in ipairs(toReturn) do
        if tryGiveBackItem(ply, prof, retId, attLoc) then
            returnedOk[#returnedOk + 1] = retId
        else
            -- Откат: нет места вернуть снятые детали — отменяем операцию без потери вещей!
            G.AddItem(attGrid, removedAtt)
            E.Notify(ply, "Нет места в инвентаре для снятой детали!", "err")
            E.SyncPlayer(ply)
            return
        end
    end

    wepIt.atts = A.NormalizeAttMap(wepIt.atts) or {}
    for _, cp in ipairs(removedChildren) do
        A.SetAtt(wepIt.atts, cp, nil)
    end
    A.SetAtt(wepIt.atts, slotPath, newAid)

    if isSlot then reapplyIfEquipped(ply, wepIt, true) end
    local saved = false
    if E.IsSafeHub(ply) then saved = E.SaveProfile(ply) end
    print(string.format("[ZDF_ATTS] INSTALL cls=%s slot=%s att=%s isSlot=%s bunker=%s saved=%s atts=%s",
        tostring(cls), tostring(slotPath), tostring(newAid), tostring(isSlot), tostring(E.IsBunkerMap()), tostring(saved), util.TableToJSON(wepIt.atts) or "{}"))
    if E.IsSafeHub(ply) and not saved then
        E.Notify(ply, "Ошибка записи профиля на диск!", "err")
    end
    E.PlayUISound("att_install", ply)
    local ad = E.GetDef(attIt.id)
    E.Notify(ply, "Установлено: " .. (ad and ad.name or newAid))
    E.SyncPlayer(ply)
end)

-- Снятие обвеса обратно в инвентарь/схрон
net.Receive("ZDF_Ext_AttRemove", function(_, ply)
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.GetProfile(ply)
    if not prof then return end

    local wepLoc   = net.ReadString()
    local wepUid   = net.ReadString()
    local isSlot   = net.ReadBool()
    local slotId   = net.ReadString()
    local slotPath = net.ReadString()

    local wepIt = findWeaponItem(ply, prof, wepLoc, wepUid, isSlot, slotId)
    if not wepIt or not E.IsWeaponItem(wepIt.id) then return end
    local cls = E.WeaponClassOf(wepIt.id)
    local btype = A.GetWeaponBaseType(cls)
    if not btype then return end

    wepIt.atts = istable(wepIt.atts) and wepIt.atts or {}
    local slots = A.GetWeaponSlots(cls, wepIt.atts)
    local slot = nil
    for _, s in ipairs(slots) do
        if s.path == slotPath then slot = s; break end
    end
    if not slot or not slot.installed then return end
    if slot.required then
        E.Notify(ply, "Нельзя снять обязательную базовую деталь.", "err"); return
    end

    -- Защита от дюпа: штатную заводскую деталь можно заменить на другую, но не фармить бесплатно снятием!
    if slot.installed == slot.defaultId then
        E.Notify(ply, "Штатную деталь можно заменить другим обвесом, но нельзя продать как отдельный модуль.", "err")
        return
    end

    local prefer = canUseStash(ply) and "stash" or "backpack"
    local toReturn = { { id = A.MakeItemId(btype, slot.installed), isParent = true } }
    local childPrefix = slotPath .. "."
    local childPaths = {}
    for _, cs in ipairs(slots) do
        if string.StartWith(cs.path, childPrefix) then
            childPaths[#childPaths + 1] = cs.path
            if cs.installed and cs.installed ~= cs.defaultId then
                toReturn[#toReturn + 1] = { id = A.MakeItemId(btype, cs.installed), isParent = false }
            end
        end
    end

    -- Выдаём родителя и дочерние обвесы атомарно: если хоть один не влез, откатываем всё без потери!
    local placed = {}
    for _, rec in ipairs(toReturn) do
        local itObj = G.NewItem(rec.id, 1)
        local placedIn = nil
        local order = { prefer }
        if canUseStash(ply) then order[#order + 1] = "stash" end
        order[#order + 1] = "backpack"
        order[#order + 1] = "rig"
        order[#order + 1] = "pockets"
        local tried = {}
        for _, gn in ipairs(order) do
            if gn and not tried[gn] then
                tried[gn] = true
                local g = G.GetContainer(prof, gn)
                if g and g.w > 0 and G.AddItem(g, itObj) then
                    placedIn = g
                    break
                end
            end
        end
        if not placedIn then
            for _, p in ipairs(placed) do
                G.RemoveItem(p.grid, p.uid)
            end
            E.Notify(ply, "Нет места в инвентаре / схроне!", "err")
            return
        end
        placed[#placed + 1] = { grid = placedIn, uid = itObj.uid }
    end
    local retId = toReturn[1].id

    wepIt.atts = A.NormalizeAttMap(wepIt.atts) or {}
    for _, cp in ipairs(childPaths) do
        A.SetAtt(wepIt.atts, cp, nil)
    end

    -- Если у слота есть штатная деталь — возвращаем на место её, иначе оставляем пустым
    if slot.defaultId then
        A.SetAtt(wepIt.atts, slotPath, nil)
    else
        A.SetAtt(wepIt.atts, slotPath, false)
    end

    if isSlot then reapplyIfEquipped(ply, wepIt, true) end
    local saved = false
    if E.IsSafeHub(ply) then saved = E.SaveProfile(ply) end
    print(string.format("[ZDF_ATTS] REMOVE cls=%s slot=%s old=%s isSlot=%s bunker=%s saved=%s atts=%s",
        tostring(cls), tostring(slotPath), tostring(slot.installed), tostring(isSlot), tostring(E.IsBunkerMap()), tostring(saved), util.TableToJSON(wepIt.atts) or "{}"))
    E.PlayUISound("att_remove", ply)
    local ad = E.GetDef(retId)
    E.Notify(ply, "Снято: " .. (ad and ad.name or slot.installed))
    E.SyncPlayer(ply)
end)

-- Диагностическая команда для проверки сохранения и живых обвесов на оружии
concommand.Add("zdf_atts_debug", function(ply)
    local lines = {}
    local function log(s) lines[#lines + 1] = s; print(s) end
    log(string.format("[ZDF_ATTS DEBUG] map=%s bunkerMap=%s inBunker=%s", game.GetMap(), E.GetBunkerMap(), tostring(E.IsBunkerMap())))
    local target = IsValid(ply) and ply or player.GetAll()[1]
    if not IsValid(target) then log("no player"); return end
    local prof = E.GetProfile(target)
    if not prof then log("no profile"); return end
    for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
        local it = prof.equip and prof.equip[sn]
        if it then
            log(string.format("  equip.%s = %s | atts=%s", sn, tostring(it.id), util.TableToJSON(it.atts or {}) or "{}"))
        end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack", "stash" }) do
        local g = G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if E.IsWeaponItem(it.id) and istable(it.atts) and not table.IsEmpty(it.atts) then
                    log(string.format("  %s:%s (%s) | atts=%s", gn, tostring(it.uid), tostring(it.id), util.TableToJSON(it.atts) or "{}"))
                end
            end
        end
    end
    local w = target:GetActiveWeapon()
    if IsValid(w) then
        local bt = A.GetWeaponBaseType(w:GetClass())
        log(string.format("  active=%s base=%s clip=%s/%s", w:GetClass(), tostring(bt), tostring(w:Clip1()), tostring(w:GetMaxClip1())))
        if bt == "arc9" and istable(w.Attachments) then
            local sw = weapons and weapons.Get and weapons.Get(w:GetClass()) or nil
            local swAtts = (sw and istable(sw.Attachments)) and sw.Attachments or {}
            local subCnt = w.GetSubSlotList and #w:GetSubSlotList() or -1
            local cacheAge = CurTime() - (w.CacheLastInvalidation or 0)
            log(string.format("    arc9 subSlots=%d cacheAge=%.2f pruned=%s presetBlocked=%s", subCnt, cacheAge, tostring(w._zdfArc9Patched == true), tostring(w._zdfBlocked_LoadPreset == true)))
            for _, cvn in ipairs({ "arc9_autosave", "arc9_free_atts", "arc9_atts_nocustomize" }) do
                local cv = GetConVar(cvn)
                if cv then log("    cvar " .. cvn .. "=" .. cv:GetString()) end
            end
            local function dumpSlot(sl, defSl, pref)
                if not istable(sl) then return end
                local cat = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
                local defInst = istable(defSl) and defSl.Installed or nil
                if sl.Installed or defInst or string.find(string.lower(cat), "mag", 1, true) then
                    log(string.format("    arc9[%s] cat=%s live=%s factory=%s", pref, cat, tostring(sl.Installed), tostring(defInst)))
                end
                if istable(sl.SubAttachments) then
                    local dsubs = (istable(defSl) and istable(defSl.SubAttachments)) and defSl.SubAttachments or {}
                    for j, sub in ipairs(sl.SubAttachments) do
                        dumpSlot(sub, dsubs[j], pref .. "." .. j)
                    end
                end
            end
            for i, sl in ipairs(w.Attachments) do dumpSlot(sl, swAtts[i], tostring(i)) end
        elseif bt == "mw" then
            if istable(w.m_CustomizationInUse) then
                log("    mw m_CustomizationInUse=" .. (util.TableToJSON(w.m_CustomizationInUse) or "{}"))
            end
            for k, v in pairs(w:GetTable() or {}) do
                if isfunction(v) and string.find(string.lower(tostring(k)), "custom", 1, true) then
                    log("    mw method=" .. tostring(k))
                end
            end
        end
    end
    for name in pairs(net.Receivers or {}) do
        local nl = string.lower(tostring(name))
        if string.find(nl, "mgbase", 1, true) or string.find(nl, "mwbase", 1, true) or (string.find(nl, "mw_", 1, true) and string.find(nl, "custom", 1, true)) then
            log("  net.Receiver=" .. tostring(name))
        end
    end
    for _, cvName in ipairs({ "mgbase_sv_customization", "sv_mgbase_customization", "mgbase_allow_customization", "mgbase_sv_allow_customization", "mgbase_customization" }) do
        local cv = GetConVar(cvName)
        if cv then log("  cvar " .. cvName .. "=" .. cv:GetString()) end
    end
    local sid = target:SteamID64()
    if sid then
        local p = "zdf_raid/players/" .. tostring(sid) .. ".json"
        log(string.format("  json_exists=%s size=%d", tostring(file.Exists(p, "DATA")), file.Exists(p, "DATA") and (file.Size(p, "DATA") or 0) or 0))
    end
    if IsValid(ply) then
        ply:PrintMessage(HUD_PRINTCONSOLE, table.concat(lines, "\n") .. "\n")
    end
end)

-- Запрос клиента на повторную синхронизацию обвесов после загрузки/перезахода
local lastAttReqAt = {}
net.Receive("ZDF_Ext_AttRequest", function(_, ply)
    if not IsValid(ply) or not ply:Alive() then return end
    local now = CurTime()
    if (lastAttReqAt[ply] or 0) > now then return end
    lastAttReqAt[ply] = now + 0.5
    local prof = E.GetProfile(ply)
    if not prof or not prof.equip then return end
    for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
        local eq = prof.equip[sn]
        if eq and E.IsWeaponItem(eq.id) then
            local cls = E.WeaponClassOf(eq.id)
            local btype = cls and A.GetWeaponBaseType(cls) or nil
            if btype then
                local wep = ply:GetWeapon(cls)
                if IsValid(wep) then
                    E.ApplyWeaponAttachments(ply, wep, eq, true)
                end
            end
        end
    end
end)

hook.Add("PlayerDisconnected", "ZDF_Ext_AttReqCleanup", function(ply)
    lastAttReqAt[ply] = nil
end)

-- Применение обвесов при переключении оружия + жёсткая блокировка встроенного меню кастомизации
hook.Add("PlayerSwitchWeapon", "ZDF_Ext_AttSwitch", function(ply, _, newWep)
    if not IsValid(ply) or not IsValid(newWep) then return end
    local cls = newWep:GetClass()
    if not A.GetWeaponBaseType(cls) then return end
    timer.Simple(0.10, function()
        if not IsValid(ply) or not IsValid(newWep) then return end
        local prof = E.GetProfile(ply)
        if not prof or not prof.equip then return end
        for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
            local eq = prof.equip[sn]
            if eq and E.WeaponClassOf(eq.id) == cls then
                E.ApplyWeaponAttachments(ply, newWep, eq, true)
                break
            end
        end
    end)
end)

-- Серверная блокировка бесплатной кастомизации MW Base (mg_base) и ARC9
local svWrappedNets = {}
local function patchServerMwBase()
    for _, cvName in ipairs({ "mgbase_sv_customization", "sv_mgbase_customization", "mgbase_allow_customization", "mgbase_sv_allow_customization", "mgbase_customization" }) do
        if ConVarExists(cvName) then
            RunConsoleCommand(cvName, "0")
        end
    end

    -- Патчим общую базовую таблицу mg_base на сервере
    if weapons and weapons.GetStored then
        local mgBase = weapons.GetStored("mg_base")
        if istable(mgBase) and not mgBase._zdfSvCustomPatched then
            mgBase._zdfSvCustomPatched = true
            if isfunction(mgBase.CanCustomize) then
                mgBase.CanCustomize = function(s) return istable(s) and s._zdfAllowMod == true end
            end
            for _, mn in ipairs({ "Customize", "ToggleCustomize", "SetCustomize", "SetIsCustomizing", "SetCustomizing", "StartCustomizing" }) do
                local orig = mgBase[mn]
                if isfunction(orig) then
                    mgBase[mn] = function(s, val, ...)
                        if val == false or (istable(s) and s._zdfAllowMod) then
                            return orig(s, val, ...)
                        end
                        return false
                    end
                end
            end
        end
    end

    -- Перехватываем клиент→сервер net-пакеты кастомизации/установки обвесов MW Base (не трогая toggle прицелов/режимов огня!)
    for name, fn in pairs(net.Receivers or {}) do
        if not svWrappedNets[name] and isfunction(fn) then
            local nl = string.lower(tostring(name))
            local isMwNet = string.find(nl, "mgbase", 1, true) or string.find(nl, "mwbase", 1, true)
                or string.find(nl, "mw_", 1, true) or string.find(nl, "mg_", 1, true)
            local isModAct = string.find(nl, "custom", 1, true) or string.find(nl, "attach", 1, true)
                or string.find(nl, "preset", 1, true) or string.find(nl, "modif", 1, true)
            local isSafeToggle = string.find(nl, "scope", 1, true) or string.find(nl, "laser", 1, true)
                or string.find(nl, "firemode", 1, true) or string.find(nl, "inspect", 1, true)
            if isMwNet and isModAct and not isSafeToggle and not string.find(nl, "zdf_", 1, true) then
                svWrappedNets[name] = true
                net.Receivers[name] = function(len, ply)
                    local wep = IsValid(ply) and ply:GetActiveWeapon() or nil
                    if IsValid(wep) and A.GetWeaponBaseType(wep:GetClass()) == "mw" and not wep._zdfAllowMod then
                        E.Notify(ply, "Сборка оружия: [Tab] → ПКМ по стволу → Модифицировать", "err")
                        return
                    end
                    return fn(len, ply)
                end
            end
        end
    end
end
hook.Add("InitPostEntity", "ZDF_Ext_PatchMwServer", function()
    patchArc9BaseTable()
    patchServerMwBase()
    timer.Simple(2.0, function() patchArc9BaseTable(); patchServerMwBase() end)
end)
timer.Simple(1.0, function() patchArc9BaseTable(); patchServerMwBase() end)

-- Серверный сторож: закрывает встроенную кастомизацию ARC9/MW, если кто-то вызвал консольной командой
timer.Create("ZDF_Ext_BlockCustomServer", 0.25, 0, function()
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() then
            local wep = ply:GetActiveWeapon()
            if IsValid(wep) then
                local btype = A.GetWeaponBaseType(wep:GetClass())
                if btype then
                    local forced = false
                    if wep.GetCustomize and wep:GetCustomize() and wep.SetCustomize then
                        pcall(wep.SetCustomize, wep, false); forced = true
                    end
                    if wep.GetIsCustomizing and wep:GetIsCustomizing() and wep.SetIsCustomizing then
                        pcall(wep.SetIsCustomizing, wep, false); forced = true
                    end
                    if wep.GetCustomizing and wep:GetCustomizing() and wep.SetCustomizing then
                        pcall(wep.SetCustomizing, wep, false); forced = true
                    end
                    if wep.IsCustomizing then
                        local ok, v = pcall(wep.IsCustomizing, wep)
                        if ok and v then
                            if wep.SetCustomizing then pcall(wep.SetCustomizing, wep, false) end
                            if wep.SetIsCustomizing then pcall(wep.SetIsCustomizing, wep, false) end
                            if wep.SetCustomize then pcall(wep.SetCustomize, wep, false) end
                            if wep.ToggleCustomize then pcall(wep.ToggleCustomize, wep, false) end
                            wep.m_bCustomizing = false
                            forced = true
                        end
                    end
                    if wep.m_bCustomizing then
                        wep.m_bCustomizing = false
                        if wep.SetCustomizing then pcall(wep.SetCustomizing, wep, false) end
                        forced = true
                    end
                    if forced then
                        E.Notify(ply, "Сборка оружия: [Tab] → ПКМ по стволу → Модифицировать", "err")
                    end
                end
            end
        end
    end
end)


-- ══════════════════════════════════════════════════════════════════════════════
-- zdf_att_debug <подстрока>  — показать, ЧТО система знает о конкретных обвесах:
-- существует ли деталь в ARC9/MW, как она классифицирована, попадает ли в пул
-- торговца/бараходки и подходит ли под личное оружие. Пример: zdf_att_debug usp
-- ══════════════════════════════════════════════════════════════════════════════
concommand.Add("zdf_att_debug", function(ply, cmd, args)
    local need = string.lower(table.concat(args or {}, " "))
    local lines = {}
    local function say(fmt, ...) lines[#lines + 1] = string.format(fmt, ...) end

    -- PrintMessage(HUD_PRINTCONSOLE) режет сообщения по 255 байт — шлём пачками
    local function flushConsole()
        if not IsValid(ply) then return end
        local buf, total = nil, 0
        for _, ln in ipairs(lines) do
            if not buf or (total + #ln + 1) > 190 then
                if buf then ply:PrintMessage(HUD_PRINTCONSOLE, buf) end
                buf, total = ln, #ln
            else
                buf = buf .. "\n" .. ln
                total = total + #ln + 1
            end
        end
        if buf then ply:PrintMessage(HUD_PRINTCONSOLE, buf) end
    end

    local A = E.Atts
    if not A or not A.GetDef then say("[ZDF] E.Atts недоступен") flushConsole() return end

    local poolSet = {}
    if A.BuildLootPool then
        for _, id in ipairs(A.BuildLootPool(4, nil, nil)) do poolSet[id] = true end
    end

    local total, found = 0, 0
    local scan = { { bt = "arc9", tbl = ARC9 and ARC9.Attachments }, { bt = "mw", tbl = MW_ATTS } }
    for _, src in ipairs(scan) do
        if istable(src.tbl) then
            for aid, raw in pairs(src.tbl) do
                total = total + 1
                local nm = tostring((istable(raw) and (raw.ShortName or raw.PrintName)) or "")
                local cat = istable(raw) and (istable(raw.Category) and table.concat(raw.Category, ",") or tostring(raw.Category or "")) or "?"
                local idl = string.lower(tostring(aid))
                local hit = (need == "") or string.find(idl, need, 1, true) or string.find(string.lower(nm), need, 1, true)
                    or string.find(string.lower(cat), need, 1, true)
                if hit then
                    found = found + 1
                    if found <= 60 then
                        local itemId = A.MakeItemId(src.bt, aid)
                        local d = A.GetDef(itemId)
                        say("%s | %s [%s] cat=%s | kind=%s (%s) tier=%s | ignored=%s | %s",
                            src.bt, tostring(aid), nm, cat,
                            tostring(d and d.attKind or "?"), tostring(d and d.attKindLbl or "?"),
                            tostring(d and d.tier or "?"), tostring(A.IsIgnoredAtt(src.bt, aid, raw)),
                            poolSet[itemId] and "В ПУЛЕ" or "НЕТ")
                    end
                end
            end
        end
    end
    say("--- найдено %d из %d обвесов по '%s' ---", found, total, need)

    -- Оружие: показать ВСЕ категории и КТО в них реально вставляется (тут сразу видно глушители)
    if A.GetWeaponBaseType then
        local shown = 0
        for _, w in ipairs(weapons.GetList() or {}) do
            if shown >= 2 then break end
            if istable(w) and isstring(w.ClassName) then
                local cl = string.lower(w.ClassName)
                if need ~= "" and string.find(cl, need, 1, true) and A.GetWeaponBaseType(w.ClassName) then
                    shown = shown + 1
                    local cats = (A.GetWeaponAllCats and A.GetWeaponAllCats(w.ClassName)) or {}
                    local idx = (A.GetCatIndex and A.GetCatIndex()) or {}
                    local catList = {}
                    for c in pairs(cats) do catList[#catList + 1] = c end
                    table.sort(catList)
                    say("[WEAPON] %s — категорий: %d", w.ClassName, #catList)
                    for _, c in ipairs(catList) do
                        local cands = idx[c] or {}
                        local names = {}
                        for k = 1, math.min(#cands, 6) do
                            local aid = cands[k]
                            local d2 = A.GetDef(A.MakeItemId("arc9", aid))
                            names[#names + 1] = aid .. (d2 and (" [" .. tostring(d2.attKindLbl or "?") .. "]") or "")
                        end
                        say("   %s (%d): %s", c, #cands, table.concat(names, ", "))
                    end
                end
            end
        end
    end

    flushConsole()
    MsgN("[zdf_att_debug]\n" .. table.concat(lines, "\n"))
end)
