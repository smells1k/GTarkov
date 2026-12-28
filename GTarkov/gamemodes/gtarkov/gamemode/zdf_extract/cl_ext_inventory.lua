if SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

-- Аутентичная палитра Escape From Tarkov (угольно-оливковый графит, сталь, кремово-золотой акцент)
local C = {
    bg      = Color(11, 13, 11, 252),
    panel   = Color(18, 20, 17, 255),
    cell    = Color(24, 27, 22, 255),
    cellLit = Color(44, 46, 36, 255),
    bad     = Color(138, 44, 40, 205),
    good    = Color(58, 118, 66, 205),
    line    = Color(66, 72, 60, 235),
    lineDk  = Color(40, 44, 36, 210),
    green   = Color(200, 174, 120), -- основной акцент интерфейса (EFT кремовое золото)
    ok      = Color(118, 196, 132), -- тактический зелёный (успех/прибыль/бункер)
    gold    = Color(200, 174, 120),
    goldHi  = Color(232, 208, 154),
    pale    = Color(232, 228, 216),
    muted   = Color(156, 156, 144),
    dim     = Color(98, 100, 90),
}

local function drawEftBrackets(x, y, w, h, len, col)
    surface.SetDrawColor(col or C.gold)
    surface.DrawRect(x, y, len, 1); surface.DrawRect(x, y, 1, len)
    surface.DrawRect(x + w - len, y, len, 1); surface.DrawRect(x + w - 1, y, 1, len)
    surface.DrawRect(x, y + h - 1, len, 1); surface.DrawRect(x, y + h - len, 1, len)
    surface.DrawRect(x + w - len, y + h - 1, len, 1); surface.DrawRect(x + w - 1, y + h - len, 1, len)
end

-- Динамическое масштабирование под 1920×1080 как в настоящем Tarkov Inventory (3857451387)
local eftFontScale = nil
local eftBlurMat = Material("pp/blurscreen")
local eftGearSil = nil
local function getEftGearSil()
    if eftGearSil == false then return nil end
    if eftGearSil then return eftGearSil end
    if file and file.Exists and file.Exists("materials/tarkov_inventory/gear_silhouette.png", "GAME") then
        local m = Material("tarkov_inventory/gear_silhouette.png", "smooth")
        if m and not m:IsError() then eftGearSil = m; return m end
    end
    eftGearSil = false
    return nil
end

local function eftScale()
    return math.Clamp(math.min(ScrW() / 1920, ScrH() / 1080), 0.65, 1.45)
end

local function ensureEFTFonts()
    local s = eftScale()
    if eftFontScale == s then return s end
    eftFontScale = s
    local fn = (E.TI and E.TI.FontName and E.TI.FontName()) or "Roboto"
    local function mk(name, sz, wt)
        surface.CreateFont(name, {
            font = fn,
            size = math.max(10, math.Round(sz * s)),
            weight = wt or 600,
            antialias = true,
            extended = true,
        })
    end
    mk("ZDF_EFT_Tab",   21, 700)
    mk("ZDF_EFT_Back",  24, 700)
    mk("ZDF_EFT_Head",  15, 700)
    mk("ZDF_EFT_Item",  13, 600)
    mk("ZDF_EFT_Badge", 12, 700)
    mk("ZDF_EFT_Big",   22, 800)
    return s
end

local invFrame
local dragState = nil -- { from, uid, item, isSlot, slotId, rot }
local hoverOwner = nil
local hoverCompat = nil
local dragCompatUid = nil
local dragCompat = nil

local function buildItemCompatMatcher(item)
    if not istable(item) or not isstring(item.id) then return nil end
    local def = E.GetDef and E.GetDef(item.id) or nil
    local attMc = (E.Atts and E.Atts.BuildCompatMatcher) and E.Atts.BuildCompatMatcher(item) or nil

    local isWep = def and def.cat == "weapon" and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility"
    local isMag = E.IsMagItem and E.IsMagItem(item.id)
    local isAmmo = def and def.cat == "ammo" and not def.isSpeedloader and def.ammoType ~= "Grenade" and def.ammoType ~= "__ACTIVE__" and def.caliber ~= nil

    if not attMc and not isWep and not isMag and not isAmmo then return nil end

    local wepCls = isWep and (E.WeaponClassOf and E.WeaponClassOf(item.id) or def.cls) or nil
    local wepCal = isWep and def.realCal or nil
    local magCls = isMag and (E.MagWeaponOf and E.MagWeaponOf(item.id)) or nil
    local magCal = isMag and def and def.realCal or nil
    local feedFn = E.CanAmmoFeedCaliber
    local unpackFn = E.CanUnpackFeedCaliber
    local function ammoMatchesCal(aDef, cal)
        if not aDef or not cal then return false end
        if feedFn and feedFn(aDef, cal) then return true end
        if unpackFn and unpackFn(aDef, cal) then return true end
        return false
    end

    return {
        matches = function(other)
            if not istable(other) or not isstring(other.id) then return false end
            if attMc and attMc.matches and attMc.matches(other) then
                return "att"
            end
            local od = E.GetDef and E.GetDef(other.id) or nil
            if not od then return false end

            -- 1. Навели на ОРУЖИЕ -> подсвечиваем его магазины (золото) и подходящие патроны/коробки (голубой)
            if isWep then
                if E.IsMagItem and E.IsMagItem(other.id) and wepCls and ((E.AreMagsCompatible and E.AreMagsCompatible(other.id, wepCls)) or (E.MagWeaponOf(other.id) == wepCls)) then
                    return "mag"
                end
                if wepCal and od.cat == "ammo" and not od.isSpeedloader and od.ammoType ~= "__ACTIVE__" and od.ammoType ~= "Grenade" then
                    if ammoMatchesCal(od, wepCal) then return "ammo" end
                end
                return false
            end

            -- 2. Навели на МАГАЗИН -> подсвечиваем подходящее оружие (золото) и патроны/коробки под его калибр (голубой)
            if isMag then
                if od.cat == "weapon" and not od.isGrenade and od.tierKey ~= "melee" and od.tierKey ~= "utility" then
                    local oc = E.WeaponClassOf and E.WeaponClassOf(other.id) or od.cls
                    if oc and ((E.AreMagsCompatible and E.AreMagsCompatible(item.id, oc)) or (magCls and oc == magCls)) then return "weapon" end
                end
                if magCal and od.cat == "ammo" and not od.isSpeedloader and od.ammoType ~= "__ACTIVE__" and od.ammoType ~= "Grenade" then
                    if ammoMatchesCal(od, magCal) then return "ammo" end
                end
                return false
            end

            -- 3. Навели на ПАТРОНЫ / КОРОБКУ / КАЛИБР -> подсвечиваем магазины этого калибра (золото) и оружие (голубой)
            if isAmmo then
                if E.IsMagItem and E.IsMagItem(other.id) and od.realCal and ammoMatchesCal(def, od.realCal) then
                    return "mag"
                end
                if od.cat == "weapon" and not od.isGrenade and od.tierKey ~= "melee" and od.tierKey ~= "utility" and od.realCal then
                    if ammoMatchesCal(def, od.realCal) then return "weapon" end
                end
                return false
            end

            return false
        end,
    }
end

local function setHoverCompat(ownerKey, item)
    hoverOwner = ownerKey
    hoverCompat = item and buildItemCompatMatcher(item) or nil
end

local function clearHoverCompat(ownerKey)
    if hoverOwner == ownerKey then
        hoverOwner = nil
        hoverCompat = nil
    end
end

local function getActiveCompat()
    if dragState and dragState.item then
        local dk = dragState.uid or dragState.item.id
        if dragCompatUid ~= dk then
            dragCompatUid = dk
            dragCompat = buildItemCompatMatcher(dragState.item)
        end
        if dragCompat then return dragCompat, dragState.uid end
    else
        dragCompatUid = nil
        dragCompat = nil
    end
    return hoverCompat, hoverOwner
end

local function isCompatMatch(otherItem, ownerKey)
    local mc, srcKey = getActiveCompat()
    if not mc or not otherItem then return false end
    if ownerKey and srcKey and ownerKey == srcKey then return false end
    return mc.matches(otherItem)
end

local COMPAT_PALETTE = {
    att    = { fill = { 84, 228, 134 },  line = { 108, 244, 152 }, bg = Color(20, 62, 34, 238),  txt = Color(210, 255, 222) },
    mag    = { fill = { 255, 198, 72 },  line = { 255, 214, 108 }, bg = Color(68, 50, 14, 240),  txt = Color(255, 238, 178) },
    weapon = { fill = { 255, 198, 72 },  line = { 255, 214, 108 }, bg = Color(68, 50, 14, 240),  txt = Color(255, 238, 178) },
    ammo   = { fill = { 96, 206, 255 },  line = { 132, 224, 255 }, bg = Color(16, 48, 70, 240),  txt = Color(214, 244, 255) },
}

local function drawCompatGlow(w, h, badgeTxt, badgeRight, kind)
    local pal = COMPAT_PALETTE[kind] or COMPAT_PALETTE.att
    local pulse = 0.5 + 0.5 * math.sin(RealTime() * 6)
    local aFill = math.floor(32 + 28 * pulse)
    local aLine = math.floor(195 + 60 * pulse)
    surface.SetDrawColor(pal.fill[1], pal.fill[2], pal.fill[3], aFill)
    surface.DrawRect(1, 1, w - 2, h - 2)
    surface.SetDrawColor(pal.line[1], pal.line[2], pal.line[3], aLine)
    surface.DrawOutlinedRect(0, 0, w, h, 2)
    if badgeTxt and badgeTxt ~= "" then
        surface.SetFont("ZDF_Ext_Tiny")
        local tw = surface.GetTextSize(badgeTxt)
        local bw = tw + 8
        local bx = badgeRight and (w - bw - 3) or 3
        local by = 3
        draw.RoundedBox(3, bx, by, bw, 13, pal.bg)
        surface.SetDrawColor(pal.line[1], pal.line[2], pal.line[3], 230)
        surface.DrawOutlinedRect(bx, by, bw, 13, 1)
        draw.SimpleText(badgeTxt, "ZDF_Ext_Tiny", bx + bw / 2, by + 6, pal.txt, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

local traderCatalog = {}
local traderStockNum = 1
local traderRerollCost = 150
-- ═══ «Не обыскано» / засекреченный предмет ═══
-- Штриховка 1-в-1 как в Tarkov Inventory (pat_stripes.png).
-- Аддон tarkov_inventory — наша зависимость, поэтому берём ЕГО паттерн, а не свою графику.
-- Материал создаётся так же, как в cl_ext_inspect.lua (getMat: file.Exists + "noclamp smooth"
-- + тайлинг по реальному размеру текстуры). Если аддона вдруг нет — рисуем полосы кодом.
local ZDF_HATCH_STEP = 13
local _zdfHatchMat
local function zdfHatchMat()
    if _zdfHatchMat ~= nil then return _zdfHatchMat or nil end
    local cands = { "pat_stripes.png", "pat_stripes_bar.png", "slot_fill.png" }
    for _, rel in ipairs(cands) do
        local m = Material("tarkov_inventory/" .. rel, "noclamp smooth")
        if m and not m:IsError() then
            _zdfHatchMat = m
            return m
        end
    end
    _zdfHatchMat = false
    return nil
end
local function zdfDrawSecretFill(x, y, w, h, step)
    if w <= 0 or h <= 0 then return end
    surface.SetDrawColor(17, 19, 20, 255)
    surface.DrawRect(x, y, w, h)
    local m = zdfHatchMat()
    if m then
        local tw = math.max(8, m:Width() or 32)
        local th = math.max(8, m:Height() or 32)
        surface.SetMaterial(m)
        surface.SetDrawColor(255, 255, 255, 215)
        surface.DrawTexturedRectUV(x, y, w, h, 0, 0, w / tw, h / th)
    else
        -- страховка: диагональные полосы 45°, обрезанные по прямоугольнику
        local st = step or ZDF_HATCH_STEP
        surface.SetDrawColor(56, 59, 60, 255)
        local d = -h
        while d < w do
            local t0 = math.max(0, -d)
            local t1 = math.min(h, w - d)
            if t1 > t0 then
                surface.DrawLine(x + d + t0, y + t0, x + d + t1, y + t1)
            end
            d = d + st
        end
    end
    surface.SetDrawColor(0, 0, 0, 60)
    surface.DrawOutlinedRect(x, y, w, h, 1)
end
local traderTab = "all"
local traderSearch = ""
local rightMode = "stash" -- "stash" | "trader" | "sell" | "container"

function E.OpenTraderSearch(query)
    if not (E.ClientState and E.ClientState.inBunker) then
        if E.Notify then E.Notify(LocalPlayer(), "Поиск работает у торговца в бункере", "info") end
        return
    end
    traderTab = "all"
    rightMode = "trader"
    traderSearch = tostring(query or "")
    E.TraderSearchQuery = traderSearch
    net.Start("ZDF_Ext_TraderReq"); net.SendToServer()
    if IsValid(E.InvFrame) then
        if E.RebuildInventoryUI then E.RebuildInventoryUI() end
    elseif E.OpenInventory then
        E.OpenInventory("trader")
    end
end
local sellSelected = {} -- [uid] = { from = gridName, item = it, val = price }

local function compactCellTitle(def, w, off)
    if not def then return "" end
    local full = (off and off.name) or def.name or ""
    if w >= 62 then return full end
    if def.cat == "ammo" then
        if def.isSpeedloader then return "Спид" end
        if def.caliber then return def.caliber end
    elseif def.cat == "mag" and def.capacity then
        return def.capacity .. "п"
    elseif def.tsuId == "med_ai2" then return "АИ-2"
    elseif def.tsuId == "med_ifak" then return "IFAK"
    elseif def.tsuId == "med_afak" then return "AFAK"
    elseif def.tsuId == "med_cms" then return "CMS"
    elseif def.tsuId == "med_surv12" then return "Srv12"
    elseif def.tsuId == "med_calok" then return "Calok"
    elseif def.tsuId == "med_cat" then return "CAT"
    elseif def.tsuId == "med_alu" then return "Alu"
    elseif def.tsuId == "med_tigzresq" then return "Tigz"
    elseif def.tsuId == "med_sj6" then return "SJ6"
    elseif def.tsuId == "med_sj1" then return "SJ1"
    elseif def.tsuId == "med_sj9" then return "SJ9"
    elseif def.tsuId == "med_sj12" then return "SJ12"
    elseif def.tsuId == "med_etg" then return "eTG-c"
    elseif def.tsuId == "med_mule" then return "MULE"
    elseif def.tsuId == "med_propital" then return "Prop."
    elseif def.tsuId == "med_morphine" then return "Морф."
    elseif def.tsuId == "med_adrenaline" then return "Адр."
    elseif def.tsuId == "med_zagustin" then return "Zag."
    elseif def.tsuId == "med_meldonin" then return "Meld."
    elseif def.tsuId == "med_obdolbos" then return "Obd."
    elseif def.tsuId == "med_obdolbos2" then return "Obd2"
    elseif def.tsuId == "med_p22" then return "P22"
    elseif def.tsuId == "med_pnb" then return "PNB"
    elseif def.tsuId == "med_l1" then return "L1"
    elseif def.tsuId == "med_tg12" then return "xTG"
    elseif def.tsuId == "med_tg2a2" then return "2A2"
    elseif def.tsuId == "med_tg3b" then return "3bTG"
    elseif def.tsuId == "med_ahf1m" then return "AHF1"
    elseif def.tsuId == "med_perfotoran" then return "Перф."
    elseif def.tsuId == "med_trimadol" then return "Trim."
    end
    return full
end

local function fitText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local len = string.len(txt)
    while len > 0 do
        -- Remove one full UTF-8 character from the end
        while len > 0 and (string.byte(txt, len) or 0) >= 128 and (string.byte(txt, len) or 0) < 192 do
            len = len - 1
        end
        len = len - 1
        if len <= 0 then return ".." end
        local sub = string.sub(txt, 1, len) .. ".."
        if surface.GetTextSize(sub) <= maxW then return sub end
    end
    return txt
end

-- Кэш очищенных габаритов видимых треугольников (с отсечением нулевых origin-вершин (0,0,0),
-- проводов/антенн и случайных выбросов по перцентилю + медиане для мелкой головной экипировки).
local meshBoundsCache = {}
local function pctVal(sorted, frac)
    local n = #sorted
    if n == 0 then return 0 end
    local idx = math.Clamp(math.floor(n * frac + 0.5), 1, n)
    return sorted[idx]
end

local function getGearTightBounds(mdl, ent, bmin, bmax, minHeight, modeTag)
    local tag = modeTag or "std"
    local cacheKey = tostring(mdl or "") .. "#" .. tag
    local cached = meshBoundsCache[cacheKey]
    if cached ~= nil then
        if cached == false then return bmin, bmax end
        return cached[1], cached[2]
    end
    local reqZ = minHeight or 0.5
    local isHead = (tag == "head")
            local isEft = (tag == "eft" or isHead)
    local isMagTag = (tag == "mag")
    local maxSamples = isHead and 2400 or (tag == "eft" and 1600 or (isMagTag and 2000 or 1200))
    if util and util.GetModelMeshes and mdl and mdl ~= "" then
        local ok, meshes = pcall(util.GetModelMeshes, mdl, 0, 0)
        if ok and istable(meshes) and #meshes > 0 then
            local totalTris = 0
            for _, m in ipairs(meshes) do
                local tris = m and m.triangles
                if istable(tris) then totalTris = totalTris + #tris end
            end
            local step = math.max(1, math.floor(totalTris / maxSamples))
            local pts = {}
            local xs, ys, zs = {}, {}, {}
            for _, m in ipairs(meshes) do
                local tris = m and m.triangles
                if istable(tris) and #tris > 0 then
                    for i = 1, #tris, step do
                        local p = tris[i] and tris[i].pos
                        if p then
                            -- Отбрасываем нулевые bindpose/origin-вершины (0,0,0) у EFT bonemerge-экипировки и магазинов
                            if not ((isEft or isMagTag) and math.abs(p.x) < 0.05 and math.abs(p.y) < 0.05 and math.abs(p.z) < 0.05) then
                                local n = #xs + 1
                                xs[n], ys[n], zs[n] = p.x, p.y, p.z
                                if isHead then pts[n] = p end
                            end
                        end
                    end
                end
            end
            if #xs >= 6 then
                table.sort(xs); table.sort(ys); table.sort(zs)
                -- Для мелкой головной экипировки (наушники, ПНВ, маски) режем дальние выбросы (провод PTT / крепёж / bindpose)
                if isHead and #pts >= 24 then
                    local mx = pctVal(xs, 0.50)
                    local my = pctVal(ys, 0.50)
                    local mz = pctVal(zs, 0.50)
                    local fxs, fys, fzs = {}, {}, {}
                    local maxR2 = 16 * 16
                    for i = 1, #pts do
                        local p = pts[i]
                        local dx, dy, dz = p.x - mx, p.y - my, p.z - mz
                        if dx * dx + dy * dy + dz * dz <= maxR2 then
                            local n = #fxs + 1
                            fxs[n], fys[n], fzs[n] = p.x, p.y, p.z
                        end
                    end
                    if #fxs >= 12 then
                        table.sort(fxs); table.sort(fys); table.sort(fzs)
                        xs, ys, zs = fxs, fys, fzs
                    end
                end
                local loF = (#xs >= 40) and (isHead and 0.015 or (isMagTag and 0.01 or 0.02)) or 0
                local hiF = (#xs >= 40) and (isHead and 0.985 or (isMagTag and 0.99 or 0.98)) or 1
                local minX, maxX = pctVal(xs, loF), pctVal(xs, hiF)
                local minY, maxY = pctVal(ys, loF), pctVal(ys, hiF)
                local minZ, maxZ = pctVal(zs, loF), pctVal(zs, hiF)
                if minX < maxX and minY < maxY and minZ < maxZ then
                    local mmin, mmax = Vector(minX, minY, minZ), Vector(maxX, maxY, maxZ)
                    local ms = mmax - mmin
                    if ms.z >= reqZ and (ms.x > 0.25 or ms.y > 0.25) and ms:LengthSqr() > 0.25 then
                        meshBoundsCache[cacheKey] = { mmin, mmax }
                        return mmin, mmax
                    end
                end
            end
        end
    end
    meshBoundsCache[cacheKey] = false
    return bmin, bmax
end

-- Студийная автокамера для 3D/2D иконок: 6-сторонний свет, точная проекция.
-- Mesh-tight bounds применяются СТРОГО только к EFT-экипировке (armor/rig/backpack/helmet)!
local function attachItemVisual(parent, x, y, w, h, def, allow3D, isRot)
    local iconMat = (def.icon or def.cls or def.cat == "attachment") and E.GetIconMaterial(def) or nil
    if iconMat then
        if isRot and def.w ~= def.h then
            -- Повёрнутая 2D-иконка (например, Glock 17 в 1×2): честный поворот 90° + жёсткая обрезка по границам ячейки
            local panel = vgui.Create("DPanel", parent)
            panel:SetPos(x, y)
            panel:SetSize(w, h)
            panel:SetMouseInputEnabled(false)
            panel.Paint = function(self, pw, ph)
                local tw = iconMat.Width and iconMat:Width() or 128
                local th = iconMat.Height and iconMat:Height() or 128
                if not tw or tw <= 0 then tw = 128 end
                if not th or th <= 0 then th = 128 end
                local pad = 2
                local aw = math.max(8, pw - pad * 2)
                local ah = math.max(8, ph - pad * 2)
                local sc = math.min(ah / tw, aw / th)
                local sx, sy = self:LocalToScreen(0, 0)
                render.SetScissorRect(sx, sy, sx + pw, sy + ph, true)
                surface.SetDrawColor(255, 255, 255, 255)
                surface.SetMaterial(iconMat)
                surface.DrawTexturedRectRotated(pw * 0.5, ph * 0.5, tw * sc, th * sc, 90)
                render.SetScissorRect(0, 0, 0, 0, false)
            end
            return panel
        end
        -- Обычные (неповёрнутые) 2D-иконки: возвращаем родной DImage один в один как работал раньше!
        local img = vgui.Create("DImage", parent)
        local pad = 1
        img:SetPos(x + pad, y + pad)
        img:SetSize(math.max(8, w - pad * 2), math.max(8, h - pad * 2))
        img:SetMaterial(iconMat)
        if img.SetKeepAspect then img:SetKeepAspect(true) end
        img:SetMouseInputEnabled(false)
        return img
    end
    if allow3D and def.model and def.model ~= "" and (not file or not file.Exists or file.Exists(def.model, "GAME")) then
        local mp = vgui.Create("DModelPanel", parent)
        mp:SetPos(x, y)
        mp:SetSize(w, h)
        mp:SetMouseInputEnabled(false)
        mp:SetModel(def.model)
        mp:SetColor(color_white)
        mp.LayoutEntity = function() end
        local ent = mp:GetEntity()
        if IsValid(ent) and (not ent.GetModel or string.lower(ent:GetModel() or "") ~= "models/error.mdl") then
            local mins, maxs = ent:GetModelBounds()
            if (not mins or not maxs) or ((maxs - mins):LengthSqr() < 0.25) then
                mins, maxs = ent:GetRenderBounds()
            end
            mins, maxs = mins or Vector(-4, -4, -4), maxs or Vector(4, 4, 4)

            local mdlLower = string.lower(def.model or "")
            local isEftGearMdl = string.find(mdlLower, "models/eft_modular/gear/", 1, true) ~= nil
            local isHeadset = (def.slot == "headset" or string.find(mdlLower, "/headsets/", 1, true) ~= nil)
            local isNvg = (def.slot == "nvg" or string.find(mdlLower, "/nvg/", 1, true) ~= nil)
            local isFacecover = (def.slot == "facecover" or string.find(mdlLower, "/facecover/", 1, true) ~= nil)
            local isSmallHeadGear = isHeadset or isNvg or isFacecover
            local isGear = (def.cat == "armor" or def.cat == "rig" or def.cat == "backpack" or def.cat == "gear"
                or def.slot == "helmet" or isSmallHeadGear or isEftGearMdl)
            local isSngrTea = (def.cat == "food") and string.find(mdlLower, "models/sngration/sngr_tea.mdl", 1, true) ~= nil
            local isMwAttachMdl = string.find(mdlLower, "models/viper/mw/attachments/", 1, true) ~= nil
            local isSpeedloader = def.isSpeedloader or false
            if isSmallHeadGear then
                mins, maxs = getGearTightBounds(def.model, ent, mins, maxs, 0.35, "head")
            elseif isGear then
                mins, maxs = getGearTightBounds(def.model, ent, mins, maxs, isEftGearMdl and 2.5 or 1.0, isEftGearMdl and "eft" or "std")
            elseif def.cat == "mag" then
                mins, maxs = getGearTightBounds(def.model, ent, mins, maxs, 0.25, "mag")
            elseif isSngrTea or isMwAttachMdl or isSpeedloader or def.cat == "ammo" or def.cat == "food" or def.cat == "med" or def.cat == "loot" then
                mins, maxs = getGearTightBounds(def.model, ent, mins, maxs, 0.25, "std")
            end

            local baseMins, baseMaxs = mins, maxs
            local size = maxs - mins
            local sx, sy, sz = math.max(size.x, 0.5), math.max(size.y, 0.5), math.max(size.z, 0.5)
            local center = (mins + maxs) * 0.5
            local isWide = (not isSngrTea) and ((sx > sy * 1.35 and sx > sz * 1.35) or (sy > sx * 1.35 and sy > sz * 1.35) or (def.cat == "weapon" and not def.isGrenade))
            local magIsDrum = false

            -- Магазины: подбор точного ортогонального Angle(p, y, r) БЕЗ Matrix:GetAngles() и gimbal lock,
            -- с проверкой через родной Vector:Rotate(ang) движка (100% совпадение с Entity:SetAngles!).
            if def.cat == "mag" then
                if ent.SetupBones then pcall(ent.SetupBones, ent) end
                local mbMin, mbMax = ent:GetModelBounds()
                local mbSize = (mbMin and mbMax) and (mbMax - mbMin) or Vector(0, 0, 0)
                local mbAxes = { mbSize.x, mbSize.y, mbSize.z }
                table.sort(mbAxes)
                -- Если GetModelBounds адекватен (и не квадрат из-за раздутия), используем его — он в том же пространстве, что и DrawModel!
                local useMB = (mbSize:Length() >= 2 and mbSize:Length() <= 24 and mbAxes[2] > mbAxes[1] * 1.12)
                local pickSize = useMB and mbSize or size
                local axes = {
                    { idx = 1, len = math.max(pickSize.x, 0.01) },
                    { idx = 2, len = math.max(pickSize.y, 0.01) },
                    { idx = 3, len = math.max(pickSize.z, 0.01) },
                }
                table.sort(axes, function(a, b) return a.len < b.len end)
                local thinIdx, wideIdx, longIdx = axes[1].idx, axes[2].idx, axes[3].idx
                local thinLen, wideLen = axes[1].len, axes[2].len
                magIsDrum = (wideLen <= thinLen * 1.12)
                local wantLong = (isRot and (def.w ~= def.h)) and Vector(1, 0, 0) or Vector(0, 0, 1)
                local wantWide = (isRot and (def.w ~= def.h)) and Vector(0, 0, 1) or Vector(1, 0, 0)
                local eList = { Vector(1, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1) }
                local eLong, eWide, eThin = eList[longIdx], eList[wideIdx], eList[thinIdx]
                local chosenAng = Angle(0, 0, 0)
                local vals = { 0, 90, -90, 180 }
                local found = false
                for _, p in ipairs(vals) do
                    for _, y in ipairs(vals) do
                        for _, r in ipairs(vals) do
                            local a = Angle(p, y, r)
                            local vl = Vector(eLong.x, eLong.y, eLong.z); vl:Rotate(a)
                            local vw = Vector(eWide.x, eWide.y, eWide.z); vw:Rotate(a)
                            local vt = Vector(eThin.x, eThin.y, eThin.z); vt:Rotate(a)
                            if math.abs(vl:Dot(wantLong) - 1) < 0.05 and math.abs(vw:Dot(wantWide) - 1) < 0.05 and math.abs(vt.y) > 0.95 then
                                chosenAng = a
                                found = true
                                break
                            end
                        end
                        if found then break end
                    end
                    if found then break end
                end
                if not found then
                    chosenAng = (isRot and (def.w ~= def.h)) and Angle(90, 0, 0) or Angle(0, 0, 0)
                end
                ent:SetAngles(chosenAng)
                if ent.SetPos then ent:SetPos(Vector(0, 0, 0)) end
                local rmin, rmax
                local srcMin = useMB and mbMin or baseMins
                local srcMax = useMB and mbMax or baseMaxs
                for ix = 0, 1 do
                    local cx = (ix == 0) and srcMin.x or srcMax.x
                    for iy = 0, 1 do
                        local cy = (iy == 0) and srcMin.y or srcMax.y
                        for iz = 0, 1 do
                            local cz = (iz == 0) and srcMin.z or srcMax.z
                            local v = Vector(cx, cy, cz)
                            v:Rotate(chosenAng)
                            if not rmin then
                                rmin = Vector(v.x, v.y, v.z)
                                rmax = Vector(v.x, v.y, v.z)
                            else
                                if v.x < rmin.x then rmin.x = v.x end
                                if v.y < rmin.y then rmin.y = v.y end
                                if v.z < rmin.z then rmin.z = v.z end
                                if v.x > rmax.x then rmax.x = v.x end
                                if v.y > rmax.y then rmax.y = v.y end
                                if v.z > rmax.z then rmax.z = v.z end
                            end
                        end
                    end
                end
                if rmin and rmax then
                    mins, maxs = rmin, rmax
                    size = maxs - mins
                    sx, sy, sz = math.max(size.x, 0.5), math.max(size.y, 0.5), math.max(size.z, 0.5)
                    center = (mins + maxs) * 0.5
                end
            else
                -- Честный поворот 3D-модели на 90° для остальных неквадратных предметов при rot=true
                local gearFaceX = (sx <= sy * 1.12)
                if isRot and (def.w ~= def.h) then
                    if isGear then
                        ent:SetAngles(gearFaceX and Angle(0, 0, 90) or Angle(90, 0, 0))
                        mins, maxs = ent:GetRotatedAABB(baseMins, baseMaxs)
                    elseif sx >= sy then
                        ent:SetAngles(Angle(90, 0, 0))
                        mins, maxs = ent:GetRotatedAABB(baseMins, baseMaxs)
                    else
                        ent:SetAngles(Angle(0, 0, 90))
                        mins, maxs = ent:GetRotatedAABB(baseMins, baseMaxs)
                    end
                    if mins and maxs then
                        size = maxs - mins
                        sx, sy, sz = math.max(size.x, 0.5), math.max(size.y, 0.5), math.max(size.z, 0.5)
                        center = (mins + maxs) * 0.5
                    end
                end
            end
            local gearFaceX = (sx <= sy * 1.12)

            local dir
            if def.cat == "mag" then
                dir = magIsDrum and Vector(0.68, 0.85, 0.24) or Vector(0.14, 1.0, 0.08)
            elseif isNvg then
                -- ПНВ/тепловизор: крупно спереди (чуть сбоку), чтобы было видно все линзы
                dir = gearFaceX and Vector(0.95, 0.28, 0.16) or Vector(0.28, 0.95, 0.16)
            elseif isFacecover then
                dir = gearFaceX and Vector(0.92, 0.36, 0.14) or Vector(0.36, 0.92, 0.14)
            elseif isHeadset then
                -- Наушники: 3/4 спереди, чтобы было видно обе чашки, оголовье и микрофон
                dir = gearFaceX and Vector(0.86, 0.48, 0.20) or Vector(0.48, 0.86, 0.20)
            elseif isGear then
                -- Выбираем широкую плоскую сторону (фронт для броников/разгрузок/шлемов, спинку для рюкзаков)
                local back = (def.cat == "backpack") and -1 or 1
                if gearFaceX then
                    dir = Vector(back * 0.98, 0.18, 0.06)
                else
                    dir = Vector(0.18, back * 0.98, 0.06)
                end
            elseif isSpeedloader then
                -- Плоский инструмент/спидлоадер: вид сверху, а не тонкая линия сбоку!
                dir = Vector(0.24, 0.24, 1.40)
            elseif isSngrTea then
                -- Пачка армейского чая sngr_tea.mdl: смотрим 3/4 сверху с отступом, чтобы не упираться в красный бок!
                dir = Vector(0.65, 0.65, 1.15)
            elseif (def.cat == "food" or def.cat == "med" or def.cat == "loot" or def.cat == "ammo") and sz < math.min(sx, sy) * 0.60 then
                -- Любой плоский предмет (консервы, чипсы, КПК, флешка, документы, папка, пластины): вид сверху 3/4!
                dir = Vector(0.45, 0.45, 1.35)
            elseif isWide then
                dir = (sy > sx * 1.2) and Vector(1, 0, 0.08) or Vector(0, 1, 0.08)
            else
                dir = Vector(1, 0.85, 0.42)
            end
            dir:Normalize()

            -- Точная проекция габаритного бокса на оси камеры right/up (без лишних полей!)
            local worldUp = Vector(0, 0, 1)
            local right = dir:Cross(worldUp)
            if right:LengthSqr() < 0.01 then right = Vector(1, 0, 0) else right:Normalize() end
            local up = right:Cross(dir)
            up:Normalize()

            local projW = math.abs(right.x) * sx + math.abs(right.y) * sy + math.abs(right.z) * sz
            local projH = math.abs(up.x) * sx + math.abs(up.y) * sy + math.abs(up.z) * sz
            projW = math.max(projW, 0.5)
            projH = math.max(projH, 0.5)

            -- Source Engine / GMod DModelPanel:SetFOV задаётся для базового 4:3 по горизонтали -> пересчёт tv и th!
            local fov = 26
            local tv = math.tan(math.rad(fov * 0.5)) * (3 / 4)
            local th = tv * math.max(0.30, w / math.max(h, 1))
            local fill = isSngrTea and 0.72 or (isSpeedloader and 0.92 or (isNvg and 0.96 or (isSmallHeadGear and 0.94 or (isGear and 0.90 or (def.cat == "mag" and 0.90 or 0.86)))))
            local distH = (projH * 0.5) / (tv * fill)
            local distW = (projW * 0.5) / (th * fill)
            local depth = math.abs(dir.x) * sx + math.abs(dir.y) * sy + math.abs(dir.z) * sz
            local dist = math.max(distH, distW) + depth * ((isSngrTea and 0.72) or (isSpeedloader and 0.35) or (isNvg and 0.32) or (isSmallHeadGear and 0.36) or (isGear and 0.48) or (def.cat == "mag" and 0.42 or 0.50))

            mp:SetLookAt(center)
            mp:SetCamPos(center + dir * math.max(dist, 2.5))
            mp:SetFOV(fov)
            -- Яркое 6-стороннее студийное освещение (убирает чёрные силуэты на тёмных EFT-моделях!)
            if mp.SetAmbientLight then mp:SetAmbientLight(Color(235, 240, 238)) end
            if mp.SetDirectionalLight then
                mp:SetDirectionalLight(BOX_TOP,    Color(255, 255, 250))
                mp:SetDirectionalLight(BOX_BOTTOM, Color(195, 200, 205))
                mp:SetDirectionalLight(BOX_FRONT,  Color(255, 255, 255))
                mp:SetDirectionalLight(BOX_BACK,   Color(235, 240, 242))
                mp:SetDirectionalLight(BOX_LEFT,   Color(225, 230, 232))
                mp:SetDirectionalLight(BOX_RIGHT,  Color(225, 230, 232))
            end
            return mp
        end
        mp:Remove()
    end
    return nil
end

local function sendAction(act, fn)
    net.Start("ZDF_Ext_Action")
        net.WriteString(act)
        if fn then fn() end
    net.SendToServer()
end

local function itemColor(def)
    local cat = def and E.Categories[def.cat]
    return cat and cat.col or Color(150, 170, 160)
end

local function openItemMenu(fromName, item, isSlot, slotId)
    local d = E.GetDef(item.id)
    if not d then return end
    local function ci(ctxName, fb)
        return (E.TI and E.TI.CtxIconPath and E.TI.CtxIconPath(ctxName, fb)) or fb
    end
    local m = DermaMenu()
    if E.OpenInspectWindow then
        m:AddOption("Сведения", function()
            hoverOwner = nil
            hoverCompat = nil
            if RemoveTooltip then pcall(RemoveTooltip) end
            E.OpenInspectWindow(fromName, item, isSlot, slotId)
        end):SetIcon(ci("inspect", "icon16/magnifier.png"))
        m:AddSpacer()
    end
    if E.IsOpenableContainer and E.IsOpenableContainer(item.id) and E.OpenCaseWindow and fromName ~= "container" then
        local sp = E.GetContainerSpec(item.id)
        local lbl = (sp and sp.kind == "backpack") and "Открыть рюкзак"
            or ((sp and sp.kind == "rig") and "Открыть разгрузку"
            or ((sp and sp.kind == "pouch") and "Открыть подсумок" or "Открыть кейс"))
        m:AddOption(lbl, function()
            if isSlot then
                if E.Notify then E.Notify(LocalPlayer(), "Этот контейнер уже открыт в окне инвентаря справа!", "info") end
            else
                E.OpenCaseWindow(item.uid)
            end
        end):SetIcon(ci("open", "icon16/box.png"))
        m:AddSpacer()
    end
    if fromName ~= "container" and E.IsGearModdable and E.IsGearModdable(item.id) then
        local sub, subOpt = m:AddSubMenu(d.slot == "helmet" and "Обвесы шлема" or "Бронеплиты")
        subOpt:SetIcon(ci("disassemble", "icon16/shield.png"))
        local gSlots = E.GetGearSlots(item.id) or {}
        local prof = E.ClientState and E.ClientState.prof
        local targetFrom = isSlot and "equip" or fromName
        local targetUid = isSlot and slotId or item.uid
        for _, sl in ipairs(gSlots) do
            local curId = istable(item.gearMods) and item.gearMods[sl.key] or nil
            local curDef = (curId and E.GetDef) and E.GetDef(curId) or nil
            local slSub, slOpt = sub:AddSubMenu(sl.label .. ": " .. (curDef and curDef.name or "пусто"))
            slOpt:SetIcon(curDef and "icon16/tick.png" or "icon16/add.png")
            if curDef then
                slSub:AddOption("Снять (" .. curDef.name .. ")", function()
                    sendAction("gear_mod", function()
                        net.WriteString(targetFrom); net.WriteString(targetUid)
                        net.WriteString(sl.key); net.WriteString(""); net.WriteString("")
                    end)
                end):SetIcon("icon16/delete.png")
                slSub:AddSpacer()
            end
            local foundAny = false
            local allowStash = E.ClientState and E.ClientState.inBunker
            local order = allowStash and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }
            for _, gn in ipairs(order) do
                local g = prof and prof[gn]
                if g and g.items then
                    for _, cand in ipairs(g.items) do
                        if E.GearSlotAllows(item.id, sl.key, cand.id) then
                            foundAny = true
                            local cd = E.GetDef(cand.id)
                            slSub:AddOption("Установить: " .. (cd and cd.name or cand.id), function()
                                sendAction("gear_mod", function()
                                    net.WriteString(targetFrom); net.WriteString(targetUid)
                                    net.WriteString(sl.key); net.WriteString(gn); net.WriteString(cand.uid)
                                end)
                            end):SetIcon("icon16/shield_add.png")
                        end
                    end
                end
            end
            if not foundAny then
                slSub:AddOption("(нет подходящих в инвентаре)", function() end)
            end
        end
        m:AddSpacer()
    end
    if E.CustomMeshes and E.CustomMeshes.Has and E.CustomMeshes.Has(item.id) then
        m:AddOption("Осмотреть 3D", function()
            hoverOwner = nil
            hoverCompat = nil
            if RemoveTooltip then pcall(RemoveTooltip) end
            E.CustomMeshes.OpenInspect(item.id, d.name)
        end):SetIcon(ci("inspect", "icon16/eye.png"))
        m:AddSpacer()
    end
    if fromName ~= "container" and d.cat == "weapon" and E.Atts and E.Atts.IsModdableWeapon and E.Atts.IsModdableWeapon(item.id) and E.OpenModMenu then
        m:AddOption("Модифицировать (сборка)", function()
            E.OpenModMenu(fromName, item, isSlot, slotId)
        end):SetIcon(ci("disassemble", "icon16/wrench.png"))
        m:AddSpacer()
    end
    if not isSlot and d.cat == "mag" then
        local prof = E.ClientState and E.ClientState.prof
        if fromName ~= "container" and prof and prof.equip then
            for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                local wIt = prof.equip[sn]
                if wIt and E.IsWeaponItem and E.IsWeaponItem(wIt.id) then
                    local wCls = E.WeaponClassOf(wIt.id)
                    local isCompat = (E.AreMagsCompatible and E.AreMagsCompatible(item.id, wCls)) or (E.MakeMagItemId and E.MakeMagItemId(wCls) == item.id)
                    if isCompat then
                        local wDef = E.GetDef and E.GetDef(wIt.id)
                        local wName = (wDef and wDef.name) or wCls
                        m:AddOption("Вставить в " .. wName, function()
                            net.Start("ZDF_Ext_MagInsertReq")
                                net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(sn)
                            net.SendToServer()
                        end):SetIcon("icon16/arrow_in.png")
                    end
                end
            end
        end
        local inB = (E.ClientState and E.ClientState.inBunker) or false
        local hasSL = E.HasSpeedloader and E.HasSpeedloader(prof, inB)
        local curA, maxA = math.floor(tonumber(item.magAmmo) or 0), math.max(1, tonumber(item.magCap) or d.magCap or 15)
        if curA < maxA then
            m:AddOption(hasSL and "Зарядить магазин (мгновенно • Спидлоадер)" or "Зарядить магазин (по патрону)", function()
                net.Start("ZDF_Ext_MagPackReq")
                    net.WriteString(fromName); net.WriteString(item.uid)
                    net.WriteString(""); net.WriteString("")
                net.SendToServer()
            end):SetIcon("icon16/add.png")
        end
        if curA > 0 then
            local function sendUnload(cnt)
                net.Start("ZDF_Ext_MagUnloadReq")
                    net.WriteString(fromName)
                    net.WriteString(item.uid)
                    net.WriteUInt(math.Clamp(math.floor(tonumber(cnt) or 0), 0, 1023), 10)
                net.SendToServer()
            end
            local sub, subOpt = m:AddSubMenu(string.format("Разрядить (%d/%d)", curA, maxA))
            subOpt:SetIcon("icon16/arrow_out.png")
            sub:AddOption("Вытащить 1 патрон", function() sendUnload(1) end)
            if curA >= 5 then sub:AddOption("Вытащить 5 патронов", function() sendUnload(5) end) end
            if curA >= 10 then sub:AddOption("Вытащить 10 патронов", function() sendUnload(10) end) end
            if curA >= 4 then
                local half = math.floor(curA / 2)
                sub:AddOption(string.format("Вытащить половину (%d)", half), function() sendUnload(half) end)
            end
            sub:AddOption(string.format("Вытащить все (%d)", curA), function() sendUnload(0) end):SetIcon("icon16/arrow_out.png")
            sub:AddSpacer()
            sub:AddOption("Другое число...", function()
                Derma_StringRequest(
                    "Частичная разрядка",
                    string.format("Сколько патронов вытащить из %s? (1–%d):", d.name, curA),
                    tostring(math.max(1, math.floor(curA / 2))),
                    function(txt)
                        local v = math.floor(tonumber(txt) or 0)
                        if v >= 1 then sendUnload(math.min(v, curA)) end
                    end
                )
            end)
        end
    elseif d.cat == "weapon" and not d.isGrenade and d.tierKey ~= "melee" and d.tierKey ~= "utility" and fromName ~= "container" then
        local wCls = E.WeaponClassOf(item.id) or ""
        local wCap = tonumber(item.magCap)
        if not wCap or wCap <= 1 then
            wCap = (E.REAL_MAG_CAPS and E.REAL_MAG_CAPS[string.lower(wCls)]) or d.clipSize or 15
        end
        local maxWithCh = d.isTube and wCap or (wCap + 1)
        local wCur = math.Clamp(math.floor(tonumber(item.clipAmmo) or 0), 0, maxWithCh)
        if isSlot and IsValid(LocalPlayer()) then
            local pw = LocalPlayer():GetWeapon(wCls)
            if IsValid(pw) and ((pw:GetMaxClip1() or 0) > 1 or wCap <= 1) then
                wCur = math.Clamp(math.max(0, pw:Clip1()), 0, maxWithCh)
            end
        end
        local function sendWepUnload()
            net.Start("ZDF_Ext_WeaponUnloadReq")
                net.WriteString(fromName)
                net.WriteString(item.uid)
                net.WriteBool(isSlot and true or false)
                net.WriteString(slotId or "")
            net.SendToServer()
        end
        if d.isTube then
            if wCur > 0 then
                m:AddOption(string.format("Разрядить патроны (+%d)", wCur), sendWepUnload):SetIcon("icon16/arrow_out.png")
            end
        elseif item.magRemoved then
            local dis = m:AddOption((wCur > 0) and "Магазин снят (+1 в патроннике)" or "Магазин снят", function() end)
            dis:SetEnabled(false)
            dis:SetIcon("icon16/cross.png")
        else
            local magOnly = math.max(0, wCur - 1)
            local lblMag = (wCur > 0) and string.format("Снять магазин (%d/%d, +1)", magOnly, wCap) or string.format("Снять магазин (0/%d)", wCap)
            m:AddOption(lblMag, sendWepUnload):SetIcon("icon16/arrow_out.png")
        end
    elseif not isSlot and (d.cat == "med" or d.cat == "food" or d.isGrenade or (d.cat == "ammo" and (d.ammoType == "__ACTIVE__" or d.ammoType == "Grenade"))) then
        local lbl = "Использовать"
        if d.isGrenade then
            lbl = "Взять гранату в слот [9]"
        elseif d.cat == "ammo" then
            if d.ammoType == "__ACTIVE__" then lbl = "Зарядить в оружие в руках (+2 маг.)"
            elseif d.ammoType == "Grenade" then lbl = "Взять гранату в слот [9]" end
        elseif d.cat == "food" then
            lbl = d.isDrink and "Выпить" or "Съесть"
        elseif d.tsuId then
            lbl = "Применить (авто)"
        end
        local foodPoolMax = (d.cat == "food" and d.medMax and d.medMax > 1) and math.ceil(tonumber(item.medRes) or d.medMax) or 0
        if foodPoolMax > 1 and E.OpenUseAmountModal then
            m:AddOption(lbl, function()
                E.OpenUseAmountModal(fromName, item, d, function(chosen)
                    sendAction("use", function() net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(chosen, 16) end)
                end)
            end):SetIcon(ci("use", "icon16/add.png"))
            m:AddOption(d.isDrink and "Выпить всё" or "Съесть всё", function()
                sendAction("use", function() net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(foodPoolMax, 16) end)
            end):SetIcon(ci("use", "icon16/add.png"))
        else
            m:AddOption(lbl, function()
                sendAction("use", function() net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(0, 16) end)
            end):SetIcon(ci("use", "icon16/add.png"))
        end
        if d.tsuId and E.TM and E.TM.GetTreatOptions then
            local opts = E.TM.GetTreatOptions(d.tsuId)
            if opts and #opts > 0 then
                local sub, sBtn = m:AddSubMenu("Лечить часть тела")
                sBtn:SetIcon("icon16/heart.png")
                for _, o in ipairs(opts) do
                    sub:AddOption(o.label, function()
                        sendAction("use", function() net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(o.part); net.WriteUInt(0, 16) end)
                    end):SetIcon("icon16/pill.png")
                end
            end
        end
    end
    if not isSlot and d.slot and d.slot ~= "none" then
        local targetSlot = d.slot
        if d.slot == "primary" then
            local eq = E.ClientState.prof and E.ClientState.prof.equip or {}
            targetSlot = (not eq.primary1) and "primary1" or ((not eq.primary2) and "primary2" or "primary1")
        end
        m:AddOption("Надеть / Экипировать", function()
            sendAction("equip", function() net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(targetSlot) end)
        end):SetIcon(ci("equip", "icon16/shield.png"))
    end
    if isSlot then
        local dest = E.ClientState.inBunker and "stash" or "backpack"
        m:AddOption(E.ClientState.inBunker and "Снять в схрон" or "Снять в рюкзак", function()
            sendAction("unequip", function() net.WriteString(slotId); net.WriteString(dest) end)
        end):SetIcon(ci("unequip", "icon16/arrow_down.png"))
    elseif not isSlot and d.w ~= d.h then
        m:AddOption("Повернуть", function()
            sendAction("move", function()
                net.WriteString(fromName); net.WriteString(item.uid)
                net.WriteString(fromName); net.WriteUInt(item.x or 1, 6); net.WriteUInt(item.y or 1, 6)
                net.WriteBool(not item.rot)
                net.WriteUInt(item.p or 1, 6)
            end)
        end):SetIcon("icon16/arrow_rotate_clockwise.png")
    end
    local curStackAmt = math.floor(tonumber(item.amt) or 1)
    if not isSlot and curStackAmt >= 2 then
        local half = math.floor(curStackAmt / 2)
        m:AddOption(string.format("Разделить пополам (%d / %d)", curStackAmt - half, half), function()
            sendAction("split", function()
                net.WriteString(fromName)
                net.WriteString(item.uid)
                net.WriteUInt(half, 10)
            end)
        end):SetIcon("icon16/arrow_divide.png")
        if curStackAmt >= 3 then
            m:AddOption("Отделить 1 шт.", function()
                sendAction("split", function()
                    net.WriteString(fromName)
                    net.WriteString(item.uid)
                    net.WriteUInt(1, 10)
                end)
            end):SetIcon("icon16/cut.png")
        end
    end
    if E.ClientState.inBunker and not isSlot and fromName ~= "container" then
        local ratio = math.Clamp(E.CV.buySellRatio:GetFloat(), 0.2, 0.95)
        local price = math.max(5, math.floor(E.GetItemValue(item) * ratio))
        m:AddOption("Продать торговцу (+" .. E.FormatMoney(price) .. ")", function()
            net.Start("ZDF_Ext_TraderSell")
                net.WriteString(fromName)
                net.WriteString(item.uid)
            net.SendToServer()
        end):SetIcon("icon16/money.png")
    end
    local isPouchItem = (isSlot and slotId == "pouch") or (d and d.cat == "pouch")
    if not isPouchItem then
        m:AddOption("Выбросить на землю", function()
            sendAction("drop", function()
                net.WriteString(isSlot and "equip" or fromName)
                net.WriteString(isSlot and slotId or item.uid)
            end)
        end):SetIcon(ci("discard", "icon16/delete.png"))
    end
    m:Open()
end

-- Построение интерактивной сетки
-- Плавающее EFT-окно открытого кейса (Injector / Docs / Dogtag / Ammo / Mag / Food / Meds / Junk / Weapon)
E.CaseWindow = E.CaseWindow or nil
local caseWinUid = nil
local buildGridWidget

local function calcGridLayoutSize(grid, cellSize)
    local lay = (E.GetGridLayout and grid) and E.GetGridLayout(grid) or nil
    local pGap = (lay and not lay.single) and 5 or 0
    local pRects = {}
    local maxW, maxH = 0, 0
    if lay and lay.pockets then
        for pIdx, pk in ipairs(lay.pockets) do
            local pw, ph, gx, gy = pk[1], pk[2], pk[3] or 0, pk[4] or 0
            local px = 4 + gx * (cellSize + pGap)
            local py = 24 + gy * (cellSize + pGap)
            local rw = pw * cellSize
            local rh = ph * cellSize
            pRects[pIdx] = { idx = pIdx, x = px, y = py, w = rw, h = rh, gw = pw, gh = ph }
            maxW = math.max(maxW, px + rw + 4)
            maxH = math.max(maxH, py + rh + 4)
        end
    end
    local pw = math.max(196, (maxW > 0) and maxW or (math.max(1, grid and grid.w or 0) * cellSize + 8))
    local ph = math.max(58,  (maxH > 0) and maxH or (math.max(1, grid and grid.h or 0) * cellSize + 28))
    return pw, ph, pRects, lay
end

function E.RefreshCaseWindow()
    if not IsValid(E.CaseWindow) or not caseWinUid then return end
    local prof = E.ClientState and E.ClientState.prof
    local caseIt = (prof and G.FindCaseInProfile) and G.FindCaseInProfile(prof, caseWinUid) or nil
    if not caseIt or not caseIt.inner then
        E.CaseWindow:Close()
        return
    end
    local w = E.CaseWindow
    local sp = E.GetContainerSpec and E.GetContainerSpec(caseIt.id) or nil
    local cTitle = (sp and sp.name) or "КОНТЕЙНЕР"
    local gw, gh = caseIt.inner.w or 3, caseIt.inner.h or 3
    local cSz = math.Clamp(math.Round(((gw >= 8) and 50 or 60) * eftScale()), 42, 68)
    local pw, ph = calcGridLayoutSize(caseIt.inner, cSz)
    -- Подгоняем размер окна точно под фактическую сетку (с учётом зазоров между карманами!)
    local maxFW, maxFH = ScrW() - 60, ScrH() - 60
    local needV = (ph + 42) > maxFH
    local needH = (pw + 20 + (needV and 16 or 0)) > maxFW
    local fw = math.min(maxFW, math.max(270, pw + 20 + (needV and 16 or 0)))
    local fh = math.min(maxFH, math.max(160, ph + 42 + (needH and 16 or 0)))
    if w:GetWide() ~= fw or w:GetTall() ~= fh then
        w:SetSize(fw, fh)
        if IsValid(w._clsBtn) then w._clsBtn:SetPos(fw - 30, 3) end
    end
    if IsValid(w._body) then w._body:Remove() end
    local body = vgui.Create("DPanel", w)
    body:SetPos(10, 32)
    body:SetSize(w:GetWide() - 20, w:GetTall() - 42)
    body.Paint = function() end
    w._body = body
    if not needV and not needH then
        buildGridWidget(body, 0, 0, string.format("%s (%d×%d)", cTitle, gw, gh), "case:" .. caseWinUid, caseIt.inner, cSz, 24)
    else
        local sc = vgui.Create("DScrollPanel", body)
        sc:Dock(FILL)
        local scInner = vgui.Create("DPanel", sc)
        scInner:SetSize(pw, ph)
        scInner.Paint = function() end
        buildGridWidget(scInner, 0, 0, string.format("%s (%d×%d)", cTitle, gw, gh), "case:" .. caseWinUid, caseIt.inner, cSz, 24)
    end
end

function E.OpenCaseWindow(uid)
    ensureEFTFonts()
    local prof = E.ClientState and E.ClientState.prof
    if not prof or not G.FindCaseInProfile then return end
    local caseIt = G.FindCaseInProfile(prof, uid)
    if not caseIt or not caseIt.inner then return end
    local sp = E.GetContainerSpec and E.GetContainerSpec(caseIt.id) or nil
    local cTitle = (sp and sp.name) or "КОНТЕЙНЕР"
    if IsValid(E.CaseWindow) then
        if caseWinUid == uid then E.CaseWindow:Close(); return end
        E.CaseWindow:Close()
    end
    caseWinUid = uid
    if E.PlayUISound then E.PlayUISound("case_open") end
    local cSz = math.Clamp(math.Round((((caseIt.inner.w or 3) >= 8) and 50 or 60) * eftScale()), 42, 68)
    local pw, ph = calcGridLayoutSize(caseIt.inner, cSz)
    local maxFW, maxFH = ScrW() - 60, ScrH() - 60
    local needV = (ph + 42) > maxFH
    local needH = (pw + 20 + (needV and 16 or 0)) > maxFW
    local fw = math.min(maxFW, math.max(270, pw + 20 + (needV and 16 or 0)))
    local fh = math.min(maxFH, math.max(160, ph + 42 + (needH and 16 or 0)))
    local f = vgui.Create("DFrame")
    E.CaseWindow = f
    f:SetSize(fw, fh)
    f:Center()
    f:SetTitle("")
    f:ShowCloseButton(false)
    f:MakePopup()
    f.Paint = function(_, w, h)
        surface.SetDrawColor(11, 13, 12, 250)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(78, 126, 158, 230)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        if E.TI and E.TI.DrawHeader then
            E.TI.DrawHeader(string.upper(cTitle), 1, 1, w - 2, 28, Color(230, 236, 242), "ZDF_EFT_Head")
        end
    end
    local cls = vgui.Create("DButton", f)
    f._clsBtn = cls
    cls:SetPos(fw - 30, 3); cls:SetSize(26, 24); cls:SetText("")
    cls.Paint = function(s, w, h)
        surface.SetDrawColor(s:IsHovered() and Color(160, 48, 44) or Color(42, 46, 44))
        surface.DrawRect(0, 0, w, h)
        draw.SimpleText("✕", "ZDF_Ext_Small", w / 2, h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    cls.DoClick = function() f:Close() end
    f.OnClose = function()
        if E.PlayUISound then E.PlayUISound("case_close") end
        if E.CaseWindow == f then E.CaseWindow = nil; caseWinUid = nil end
    end
    f.OnKeyCodePressed = function(_, key)
        if key == KEY_ESCAPE then f:Close() end
    end
    E.RefreshCaseWindow()
end

buildGridWidget = function(parent, x, y, title, gridName, grid, cellSize, max3D)
    local panel = vgui.Create("DPanel", parent)
    local pw, ph, pRects, lay = calcGridLayoutSize(grid, cellSize)
    panel:SetPos(x, y)
    panel:SetSize(pw, ph)
    panel.gridName = gridName
    panel.gridData = grid
    panel.cellSize = cellSize

    local function hitPocket(mx, my)
        if #pRects == 0 then
            return 1, math.floor((mx - 4) / cellSize) + 1, math.floor((my - 24) / cellSize) + 1
        end
        for _, pr in ipairs(pRects) do
            if mx >= pr.x and mx < pr.x + pr.w and my >= pr.y and my < pr.y + pr.h then
                local gx = math.floor((mx - pr.x) / cellSize) + 1
                local gy = math.floor((my - pr.y) / cellSize) + 1
                return pr.idx, math.Clamp(gx, 1, pr.gw), math.Clamp(gy, 1, pr.gh), pr
            end
        end
        -- Ближайший карман при отпускании рядом с краем
        local best, bestD = nil, math.huge
        for _, pr in ipairs(pRects) do
            local cx = math.Clamp(mx, pr.x, pr.x + pr.w - 1)
            local cy = math.Clamp(my, pr.y, pr.y + pr.h - 1)
            local d = (mx - cx) ^ 2 + (my - cy) ^ 2
            if d < bestD then bestD = d; best = pr end
        end
        if best then
            local gx = math.Clamp(math.floor((mx - best.x) / cellSize) + 1, 1, best.gw)
            local gy = math.Clamp(math.floor((my - best.y) / cellSize) + 1, 1, best.gh)
            return best.idx, gx, gy, best
        end
        return 1, 1, 1, nil
    end

    local canSort = (gridName == "pockets" or gridName == "rig" or gridName == "backpack" or gridName == "pouch" or gridName == "stash" or string.StartWith(gridName, "case:"))
        and grid and (grid.w or 0) > 0 and (grid.h or 0) > 0 and istable(grid.items) and #grid.items > 1

    local used3D = 0
    panel.Paint = function(self, w, h)
        surface.SetDrawColor(14, 16, 14, 248)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(grid and grid.isPouch and Color(138, 92, 168, 220) or C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        if E.TI and E.TI.DrawHeader then
            E.TI.DrawHeader(fitText(title, "ZDF_EFT_Head", canSort and (w - 78) or (w - 14)), 1, 1, w - 2, 22, grid and grid.isPouch and Color(220, 186, 246) or C.goldHi, "ZDF_EFT_Head")
        else
            draw.SimpleText(fitText(title, "ZDF_EFT_Head", canSort and (w - 78) or (w - 14)), "ZDF_EFT_Head", 8, 11, C.green, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        if not grid or grid.w <= 0 or grid.h <= 0 or #pRects == 0 then
            if E.TI and E.TI.DrawHatch then E.TI.DrawHatch(4, 24, w - 8, h - 28, cellSize) end
            draw.SimpleText("Не надето", "ZDF_Ext_Small", w / 2, h / 2 + 8, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            return
        end
        for _, pr in ipairs(pRects) do
            if not lay.single then
                surface.SetDrawColor(10, 11, 10, 235)
                surface.DrawRect(pr.x - 1, pr.y - 1, pr.w + 2, pr.h + 2)
                surface.SetDrawColor(74, 80, 72, 220)
                surface.DrawOutlinedRect(pr.x - 1, pr.y - 1, pr.w + 2, pr.h + 2, 1)
            end
            for gy = 0, pr.gh - 1 do
                for gx = 0, pr.gw - 1 do
                    local cx, cy = pr.x + gx * cellSize, pr.y + gy * cellSize
                    if E.TI and E.TI.DrawCell then
                        E.TI.DrawCell(cx, cy, cellSize)
                    else
                        surface.SetDrawColor(C.cell)
                        surface.DrawRect(cx + 1, cy + 1, cellSize - 2, cellSize - 2)
                        surface.SetDrawColor(48, 62, 56, 255)
                        surface.DrawOutlinedRect(cx, cy, cellSize, cellSize, 1)
                    end
                end
            end
        end
        -- Подсветка места при перетаскивании (с проверкой кармана, подсумка и кейса!)
        if dragState and self:IsHovered() and grid and grid.w > 0 then
            local mx, my = self:CursorPos()
            local pIdx, gx, gy, pr = hitPocket(mx, my)
            if pr then
                local iw, ih = G.GetDims(dragState.item, dragState.rot)
                local ignore = (not dragState.isSlot and dragState.from ~= "trader" and dragState.from == gridName) and dragState.uid or nil
                local okAllow = (dragState.from == gridName) or G.GridAllowsItem(grid, dragState.item.id)
                local ok = okAllow and G.CanPlace(grid, gx, gy, iw, ih, ignore, pIdx)
                if not ok and okAllow and dragState.from == "trader" then
                    local dd = E.GetDef(dragState.item.id)
                    if dd and (dd.maxStack or 1) > 1 then
                        for _, other in ipairs(grid.items) do
                            if other.id == dragState.item.id and other.amt < dd.maxStack and ((not grid.layoutId) or (other.p or 1) == pIdx) then
                                local ow, oh = G.GetDims(other)
                                if gx >= other.x and gx < other.x + ow and gy >= other.y and gy < other.y + oh then
                                    ok = true; break
                                end
                            end
                        end
                    end
                end
                surface.SetDrawColor(ok and C.good or C.bad)
                surface.DrawRect(pr.x + (gx - 1) * cellSize, pr.y + (gy - 1) * cellSize, iw * cellSize, ih * cellSize)
            end
        end
    end

    if canSort then
        local sortBtn = vgui.Create("DButton", panel)
        sortBtn:SetPos(panel:GetWide() - 68, 2)
        sortBtn:SetSize(64, 18)
        sortBtn:SetText("")
        sortBtn:SetTooltip("Отсортировать предметы и объединить одинаковые стаки")
        sortBtn.Paint = function(s, bw, bh)
            draw.RoundedBox(2, 0, 0, bw, bh, s:IsHovered() and Color(62, 102, 78) or Color(34, 42, 36))
            surface.SetDrawColor(s:IsHovered() and Color(120, 226, 152) or C.line)
            surface.DrawOutlinedRect(0, 0, bw, bh, 1)
            draw.SimpleText("⇅ Сорт.", "ZDF_EFT_Badge", bw / 2, bh / 2, s:IsHovered() and Color(220, 255, 228) or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        sortBtn.DoClick = function()
            if E.PlayUISound then E.PlayUISound("ui_sort") end
            sendAction("sort", function()
                net.WriteString(gridName)
            end)
        end
    end

    panel.OnMouseReleased = function(self, mc)
        if mc ~= MOUSE_LEFT or not dragState or not grid or grid.w <= 0 then return end
        local mx, my = self:CursorPos()
        local pIdx, gx, gy = hitPocket(mx, my)
        local ds = dragState
        dragState = nil
        if ds.from == "trader" then
            if gridName == "container" or string.StartWith(gridName, "case:") then return end
            net.Start("ZDF_Ext_TraderBuy")
                net.WriteString(ds.offer.id)
                net.WriteString(gridName)
                net.WriteUInt(gx, 6)
                net.WriteUInt(gy, 6)
                net.WriteBool(ds.rot and true or false)
                net.WriteUInt(pIdx, 6)
            net.SendToServer()
        elseif ds.isSlot then
            sendAction("unequip", function()
                net.WriteString(ds.slotId)
                net.WriteString(gridName)
            end)
        else
            if E.TI and E.TI.PlayItemSound then E.TI.PlayItemSound(E.GetDef(ds.item.id), "drop") end
            sendAction("move", function()
                net.WriteString(ds.from); net.WriteString(ds.uid)
                net.WriteString(gridName); net.WriteUInt(gx, 6); net.WriteUInt(gy, 6)
                net.WriteBool(ds.rot and true or false)
                net.WriteUInt(pIdx, 6)
            end)
        end
    end

    if grid and grid.items and grid.w > 0 and grid.h > 0 and #pRects > 0 then
        for _, it in ipairs(grid.items) do
            -- Не обысканный предмет (тарковский поиск контейнеров / трупов)
            if it.hidden then
                local pIdx = math.Clamp(math.floor(tonumber(it.p) or 1), 1, #pRects)
                if lay and lay.single then pIdx = 1 end
                local pr = pRects[pIdx]
                local iw = math.max(1, math.floor(tonumber(it.w) or 1))
                local ih = math.max(1, math.floor(tonumber(it.h) or 1))
                local bw, bh = iw * cellSize - 2, ih * cellSize - 2
                local fog = vgui.Create("DPanel", panel)
                fog:SetPos(pr.x + ((it.x or 1) - 1) * cellSize + 1, pr.y + ((it.y or 1) - 1) * cellSize + 1)
                fog:SetSize(bw, bh)
                fog:SetTooltip(it.searching and "Идёт обыск..." or "Не обыскано — дождитесь очереди обыска")
                local isSearching = it.searching and true or false
                fog.Paint = function(self, w, h)
                    surface.SetDrawColor(isSearching and Color(22, 26, 23, 248) or Color(14, 15, 14, 248))
                    surface.DrawRect(0, 0, w, h)
                    -- засекреченный предмет: штриховка «не обыскано»
                    zdfDrawSecretFill(1, 1, w - 2, h - 2, math.max(10, math.floor(cellSize * 0.34)))
                    surface.SetDrawColor(isSearching and Color(220, 190, 118, 220) or Color(68, 72, 66, 190))
                    surface.DrawOutlinedRect(0, 0, w, h, 1)
                    if isSearching then
                        local meta = E._SearchClientMeta
                        local dur = (meta and meta.dur and meta.dur > 0) and meta.dur or 0.8
                        local elapsed = (meta and meta.startedReal) and (RealTime() - meta.startedReal) or 0
                        local frac = math.Clamp(elapsed / dur, 0, 1)
                        -- Плавный вращающийся радар/лупа поиска
                        local cx, cy = w * 0.5, h * 0.5 - (h >= 54 and 5 or 0)
                        local r = math.Clamp(math.min(w, h) * 0.24, 7, 15)
                        local baseAng = RealTime() * 4.5
                        surface.SetDrawColor(235, 206, 134, 235)
                        for seg = 0, 9 do
                            local a1 = baseAng + seg * 0.36
                            local a2 = a1 + 0.30
                            surface.DrawLine(cx + math.cos(a1) * r, cy + math.sin(a1) * r, cx + math.cos(a2) * r, cy + math.sin(a2) * r)
                        end
                        if h >= 54 then
                            draw.SimpleText("ПОИСК", "ZDF_EFT_Badge", cx, h - 13, Color(236, 212, 150), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                        end
                        -- Полоса прогресса внизу клетки
                        surface.SetDrawColor(12, 14, 12, 220)
                        surface.DrawRect(2, h - 4, w - 4, 3)
                        surface.SetDrawColor(228, 194, 112, 240)
                        surface.DrawRect(2, h - 4, math.floor((w - 4) * frac), 3)
                    else
                        draw.SimpleText("?", "ZDF_EFT_Head", w * 0.5, h * 0.5, Color(118, 124, 118, 180), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    end
                end
            else
            local def = E.GetDef(it.id)
            if def then
                local pIdx = math.Clamp(math.floor(tonumber(it.p) or 1), 1, #pRects)
                if lay and lay.single then pIdx = 1 end
                local pr = pRects[pIdx]
                local iw, ih = G.GetDims(it)
                local bw, bh = iw * cellSize - 2, ih * cellSize - 2
                local btn = vgui.Create("DButton", panel)
                btn:SetPos(pr.x + (it.x - 1) * cellSize + 1, pr.y + (it.y - 1) * cellSize + 1)
                btn:SetSize(bw, bh)
                btn:SetText("")
                local col = itemColor(def)
                local tipExtra = ""
                local stackAmt = math.floor(tonumber(it.amt) or 1)
                if def.cat == "mag" then
                    tipExtra = string.format("\nПатроны: %d / %d (%s)\n[Перетащите коробку патронов сюда или 2×клик для зарядки!]", math.floor(it.magAmmo or 0), math.max(1, tonumber(it.magCap) or def.magCap or 15), def.realCal or "")
                elseif def.cat == "case" then
                    local ic = (it.inner and it.inner.items) and #it.inner.items or 0
                    local used = it.inner and G.CountUsedCells and G.CountUsedCells(it.inner) or ic
                    local cap = it.inner and ((it.inner.w or 3) * (it.inner.h or 3)) or 9
                    tipExtra = string.format("\nЗанято: %d/%d кл. (%d предм.)\n[2×клик или ПКМ — открыть кейс]", used, cap, ic)
                elseif def.medMax and def.medMax > 1 then
                    local curR = math.ceil(tonumber(it.medRes) or def.medMax)
                    if stackAmt > 1 then
                        local totalR = curR + (stackAmt - 1) * def.medMax
                        tipExtra = string.format("\nВ стаке: ×%d шт. (верхний: %d/%d, всего: %d исп.)", stackAmt, curR, def.medMax, totalR)
                    else
                        tipExtra = string.format("\nОсталось: %d/%d исп.", curR, def.medMax)
                    end
                elseif stackAmt > 1 and def.cat ~= "ammo" then
                    tipExtra = string.format("\nВ стаке: ×%d шт.", stackAmt)
                elseif def.cat == "ammo" and def.isSpeedloader then
                    tipExtra = "\n[Пассивный предмет: мгновенная набивка ЛЮБОГО магазина!]"
                elseif def.cat == "ammo" and def.ammoType ~= "__ACTIVE__" and def.ammoType ~= "Grenade" then
                    tipExtra = "\n[Перетащите на магазин этого калибра! Для трубчатых дробовиков — держите в разгрузке и жмите [R]]"
                end
                btn:SetTooltip(string.format("%s\nВес: %.2f кг | Цена: %s\n%s%s\n[Shift+ЛКМ быстрый перенос • ЛКМ перетащить • R поворот • ПКМ меню]",
                    def.name, E.GetUnitWeight(it), E.FormatMoney(E.GetItemValue(it)), def.desc or "", tipExtra))
                local tint = (E.TI and E.TI.ItemBgColor and E.TI.ItemBgColor(def)) or Color(38, 42, 35, 246)
                btn.Paint = function(self, w, h)
                    local isDrag = dragState and dragState.uid == it.uid
                    surface.SetDrawColor(isDrag and Color(22, 24, 20, 110) or tint)
                    surface.DrawRect(0, 0, w, h)
                    surface.SetDrawColor(col)
                    surface.DrawOutlinedRect(0, 0, w, h, 1)
                    surface.DrawRect(0, 0, w, 2)
                    surface.SetDrawColor(10, 12, 10, 210)
                    surface.DrawRect(1, 2, w - 2, 15)
                end
                btn.PaintOver = function(self, w, h)
                    local label = fitText(compactCellTitle(def, w), "ZDF_EFT_Item", w - 6)
                    draw.SimpleTextOutlined(label, "ZDF_EFT_Item", 4, 9, C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    if def.cat == "mag" then
                        local curA, maxA = math.floor(tonumber(it.magAmmo) or 0), math.max(1, tonumber(it.magCap) or def.magCap or 15)
                        local frac = math.Clamp(curA / maxA, 0, 1)
                        local mc = curA <= 0 and Color(235, 85, 85) or (frac >= 0.8 and Color(115, 228, 150) or Color(245, 200, 95))
                        surface.SetDrawColor(16, 20, 20, 225)
                        surface.DrawRect(2, h - 6, w - 4, 4)
                        surface.SetDrawColor(mc)
                        surface.DrawRect(2, h - 6, math.floor((w - 4) * frac), 4)
                        draw.SimpleTextOutlined(string.format("%d/%d", curA, maxA), "ZDF_EFT_Badge", w - 3, (h < 60) and (h - 11) or (h - 13), mc, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    elseif def.cat == "case" and it.inner then
                        local used = G.CountUsedCells and G.CountUsedCells(it.inner) or (it.inner.items and #it.inner.items or 0)
                        local cap = (it.inner.w or 3) * (it.inner.h or 3)
                        draw.SimpleTextOutlined(string.format("%d/%d", used, cap), "ZDF_EFT_Badge", w - 3, h - 9, (used >= cap) and Color(240, 178, 96) or Color(148, 212, 248), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    elseif def.medMax and def.medMax > 1 then
                        local curR = math.ceil(tonumber(it.medRes) or def.medMax)
                        local frac = math.Clamp(curR / def.medMax, 0, 1)
                        local rc = frac >= 0.5 and Color(146, 224, 154) or (frac >= 0.25 and Color(242, 198, 92) or Color(232, 92, 86))
                        local txtR = (w < 64 and def.medMax >= 100) and tostring(curR) or string.format("%d/%d", curR, def.medMax)
                        draw.SimpleTextOutlined(txtR, "ZDF_EFT_Badge", w - 3, h - 9, rc, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                        if stackAmt > 1 then
                            draw.SimpleTextOutlined("×" .. stackAmt, "ZDF_EFT_Badge", 3, h - 9, Color(255, 222, 118), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240))
                        end
                    elseif stackAmt > 1 then
                        draw.SimpleTextOutlined("×" .. stackAmt, "ZDF_EFT_Badge", w - 3, h - 9, Color(245, 220, 120), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
                    end
                    if def.cat == "armor" and it.dur then
                        draw.SimpleTextOutlined(math.ceil(it.dur) .. "%", "ZDF_EFT_Badge", 3, h - 9, Color(120, 195, 245), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
                    elseif (def.cat == "backpack" or def.cat == "rig" or def.cat == "pouch") and it.inner and istable(it.inner.items) and #it.inner.items > 0 then
                        draw.SimpleTextOutlined(#it.inner.items .. " шт.", "ZDF_EFT_Badge", w - 3, h - 9, Color(148, 212, 248), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    elseif def.cat == "weapon" and istable(it.atts) and E.Atts and E.Atts.CalcModsValue then
                        local _, mc = E.Atts.CalcModsValue(E.WeaponClassOf(it.id), it.atts)
                        if mc and mc > 0 then
                            draw.SimpleTextOutlined("MOD×" .. mc, "ZDF_EFT_Badge", w - 3, h - 9, Color(200, 174, 120), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                        end
                    end
                    local matchKind = isCompatMatch(it, it.uid)
                    if matchKind then
                        local bTxt = (matchKind == "mag" and "МАГ") or (matchKind == "ammo" and "ПАТР") or (matchKind == "weapon" and "ОРУЖ") or "✓"
                        drawCompatGlow(w, h, bTxt, true, matchKind)
                    elseif hoverOwner == it.uid and hoverCompat then
                        surface.SetDrawColor(200, 174, 120, 220)
                        surface.DrawOutlinedRect(0, 0, w, h, 2)
                    end
                    local flUntil = E._RevealFlash and E._RevealFlash[it.uid]
                    if flUntil and flUntil > RealTime() then
                        local a = math.Clamp((flUntil - RealTime()) / 0.55, 0, 1)
                        surface.SetDrawColor(242, 212, 134, math.floor(170 * a))
                        surface.DrawRect(0, 0, w, h)
                        surface.SetDrawColor(255, 232, 168, math.floor(255 * a))
                        surface.DrawOutlinedRect(0, 0, w, h, 2)
                    end
                end
                btn.OnCursorEntered = function()
                    setHoverCompat(it.uid, it)
                end
                btn.OnCursorExited = function()
                    clearHoverCompat(it.uid)
                end
                local allow3D = used3D < (max3D or 32)
                local topPad = 17
                local botPad = (def.cat == "mag") and ((bh >= 60) and 32 or 24) or 19
                local vis = attachItemVisual(btn, 2, topPad, math.max(20, bw - 4), math.max(12, bh - botPad), def, allow3D, it.rot and true or false)
                if vis and vis:GetClassName() == "DModelPanel" then used3D = used3D + 1 end
                btn.OnMousePressed = function(self, mc)
                    if mc == MOUSE_LEFT then
                        if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
                            dragState = nil
                            sendAction("quickmove", function()
                                net.WriteString(gridName)
                                net.WriteString(it.uid)
                            end)
                            return
                        end
                        if E.TI and E.TI.PlayItemSound then E.TI.PlayItemSound(def, "pickup") end
                        dragState = { from = gridName, uid = it.uid, item = it, isSlot = false, rot = it.rot and true or false }
                    elseif mc == MOUSE_RIGHT then
                        if E.PlayUISound then E.PlayUISound("ui_popup") end
                        openItemMenu(gridName, it, false, nil)
                    end
                end
                btn.OnMouseReleased = function(self, mc)
                    if mc == MOUSE_LEFT and dragState and dragState.uid ~= it.uid then
                        panel:OnMouseReleased(MOUSE_LEFT)
                    end
                end
                btn.DoDoubleClick = function()
                    if E.IsOpenableContainer and E.IsOpenableContainer(it.id) then
                        E.OpenCaseWindow(it.uid)
                    elseif def.cat == "mag" then
                        net.Start("ZDF_Ext_MagPackReq")
                            net.WriteString(gridName); net.WriteString(it.uid)
                            net.WriteString(""); net.WriteString("")
                        net.SendToServer()
                    elseif def.cat == "med" or def.cat == "food" or def.isGrenade or (def.cat == "ammo" and (def.ammoType == "__ACTIVE__" or def.ammoType == "Grenade")) then
                        sendAction("use", function() net.WriteString(gridName); net.WriteString(it.uid); net.WriteString(""); net.WriteUInt(0, 16) end)
                    elseif def.slot and def.slot ~= "none" then
                        local eq = E.ClientState.prof and E.ClientState.prof.equip or {}
                        local target = (def.slot == "primary") and ((not eq.primary1) and "primary1" or "primary2") or def.slot
                        sendAction("equip", function() net.WriteString(gridName); net.WriteString(it.uid); net.WriteString(target) end)
                    end
                end
            end
            end
        end
    end
    return panel, ph
end

function E.RebuildInventoryUI()
    if not IsValid(invFrame) then return end
    hoverOwner = nil
    hoverCompat = nil
    local f = invFrame
    -- Сохраняем позицию скролла ВСЕХ DScrollPanel перед перестройкой (чтобы не отпрыгивало в самый верх!)
    f._savedScroll = f._savedScroll or {}
    if istable(f._scrollPanels) then
        for key, pnl in pairs(f._scrollPanels) do
            if IsValid(pnl) and pnl.GetVBar then
                local vb = pnl:GetVBar()
                if IsValid(vb) then f._savedScroll[key] = vb:GetScroll() end
            end
        end
    end
    f._scrollPanels = {}
    local function trackScroll(key, pnl)
        if not IsValid(pnl) then return end
        f._scrollPanels[key] = pnl
        local target = f._savedScroll and f._savedScroll[key]
        if target and target > 0 then
            timer.Simple(0, function()
                if IsValid(pnl) then
                    pnl:InvalidateLayout(true)
                    local vb = pnl.GetVBar and pnl:GetVBar() or nil
                    if IsValid(vb) then vb:SetScroll(target) end
                end
            end)
        end
    end
    local uiS = ensureEFTFonts()
    local topBarH = math.Round(50 * uiS)
    if IsValid(f.body) then f.body:Remove() end
    local body = vgui.Create("DPanel", f)
    body:SetPos(14, topBarH + 8)
    body:SetSize(f:GetWide() - 28, f:GetTall() - topBarH - 18)
    body.Paint = function() end
    f.body = body

    local st = E.ClientState
    local prof = st.prof
    if not prof then return end

    local bw, bh = body:GetWide(), body:GetTall()
    local stashWCols = (prof.stash and prof.stash.w) or 10
    local cell = math.Clamp(math.Round(62 * uiS), 42, 68)
    if bw < 1400 then
        cell = math.Clamp(math.floor(math.min((bw - 48) / 22, (bh - 100) / 11)), 38, 60)
    end

    if st.container then rightMode = "container"
    elseif not st.inBunker then rightMode = "info"
    elseif rightMode == "container" or rightMode == "info" then rightMode = "stash" end

    -- ─── РЕЖИМ «ПРОДАЖА» КАК В TARKOV: СЛЕВА СТОЛ ПРОДАЖИ, СПРАВА СХРОН ─────
    if rightMode == "sell" and st.inBunker then
        local ratio = math.Clamp((E.CV and E.CV.buySellRatio and E.CV.buySellRatio:GetFloat()) or 0.42, 0.2, 0.95)
        local srcDefs = {
            { id = "stash",    n = "СХРОН",     g = prof.stash },
            { id = "backpack", n = "РЮКЗАК",    g = prof.backpack },
            { id = "rig",      n = "РАЗГРУЗКА", g = prof.rig },
            { id = "pockets",  n = "КАРМАНЫ",   g = prof.pockets },
        }

        -- Валидируем предметы на столе продажи относительно актуального профиля
        local itemByUid = {}
        for _, s in ipairs(srcDefs) do
            if s.g and s.g.items then
                for _, it in ipairs(s.g.items) do
                    itemByUid[it.uid] = { from = s.id, item = it }
                end
            end
        end
        local validSel = {}
        for uid, info in pairs(sellSelected) do
            local found = itemByUid[uid]
            if found then
                local val = math.max(5, math.floor(E.GetItemValue(found.item) * ratio))
                validSel[uid] = { from = found.from, item = found.item, val = val }
            end
        end
        sellSelected = validSel

        local function calcSel()
            local cnt, sum = 0, 0
            for _, info in pairs(sellSelected) do
                cnt = cnt + 1
                sum = sum + (info.val or 0)
            end
            return cnt, sum
        end

        -- Верхняя панель вкладок + баланс
        local topBar = vgui.Create("DPanel", body)
        topBar:SetPos(0, 0); topBar:SetSize(bw, 34)
        topBar.Paint = function(_, w, h)
            draw.RoundedBox(5, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("БАЛАНС: " .. E.FormatMoney(prof.cash or 0), "ZDF_Ext_Big", w - 14, h / 2, C.green, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        local bt1 = vgui.Create("DButton", topBar)
        bt1:SetPos(6, 4); bt1:SetSize(134, 26); bt1:SetText("")
        bt1.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.cell)
            draw.SimpleText("СХРОН БУНКЕРА", "ZDF_Ext_Tiny", w / 2, h / 2, C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        bt1.DoClick = function() rightMode = "stash"; E.RebuildInventoryUI() end

        local bt2 = vgui.Create("DButton", topBar)
        bt2:SetPos(146, 4); bt2:SetSize(118, 26); bt2:SetText("")
        bt2.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.cell)
            draw.SimpleText("ТОРГОВЕЦ", "ZDF_Ext_Tiny", w / 2, h / 2, C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        bt2.DoClick = function()
            rightMode = "trader"
            net.Start("ZDF_Ext_TraderReq"); net.SendToServer()
            E.RebuildInventoryUI()
        end

        local bt3 = vgui.Create("DButton", topBar)
        bt3:SetPos(270, 4); bt3:SetSize(124, 26); bt3:SetText("")
        bt3.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(86, 66, 28))
            surface.SetDrawColor(245, 200, 95, 210)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("ПРОДАЖА", "ZDF_Ext_Tiny", w / 2, h / 2, Color(255, 224, 128), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local topH = 42
        local workH = bh - topH
        local sellW = math.floor(bw * 0.35)
        local midW  = math.floor(bw * 0.22)
        local stashW = bw - sellW - midW - 20
        local stashCell = math.Clamp(math.floor((stashW - 30) / math.max(1, prof.stash.w)), 30, 48)
        local midCell   = math.Clamp(math.floor((midW - 28) / 6), 28, 42)
        local sellCols  = math.max(5, math.floor((sellW - 26) / stashCell))

        -- ══ ЛЕВАЯ ПАНЕЛЬ: СТОЛ ПРОДАЖИ (сюда кидать предметы!) ══
        local sellPanel = vgui.Create("DPanel", body)
        sellPanel:SetPos(0, topH); sellPanel:SetSize(sellW, workH)
        sellPanel.Paint = function(_, w, h)
            draw.RoundedBox(6, 0, 0, w, h, Color(22, 24, 20, 255))
            surface.SetDrawColor(165, 134, 64, 210)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(string.format("СТОЛ ПРОДАЖИ (%d%% цены)", math.Round(ratio * 100)), "ZDF_Ext_Small", 10, 14, Color(255, 220, 118), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local btnLoot = vgui.Create("DButton", sellPanel)
        btnLoot:SetPos(sellW - 196, 6); btnLoot:SetSize(102, 22); btnLoot:SetText("")
        btnLoot.Paint = function(s, w, h)
            draw.RoundedBox(3, 0, 0, w, h, s:IsHovered() and Color(68, 60, 96) or Color(44, 40, 68))
            draw.SimpleText("+ Весь хабар", "ZDF_Ext_Tiny", w / 2, h / 2, Color(205, 190, 248), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        btnLoot.DoClick = function()
            for _, s in ipairs(srcDefs) do
                if s.g and s.g.items then
                    for _, it in ipairs(s.g.items) do
                        local d = E.GetDef(it.id)
                        if d and d.cat == "loot" then
                            sellSelected[it.uid] = { from = s.id, item = it, val = math.max(5, math.floor(E.GetItemValue(it) * ratio)) }
                        end
                    end
                end
            end
            E.RebuildInventoryUI()
        end

        local btnClr = vgui.Create("DButton", sellPanel)
        btnClr:SetPos(sellW - 88, 6); btnClr:SetSize(80, 22); btnClr:SetText("")
        btnClr.Paint = function(s, w, h)
            draw.RoundedBox(3, 0, 0, w, h, s:IsHovered() and C.cellLit or C.cell)
            draw.SimpleText("Очистить", "ZDF_Ext_Tiny", w / 2, h / 2, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        btnClr.DoClick = function() sellSelected = {}; E.RebuildInventoryUI() end

        -- Автоукладка отложенных предметов в визуальную сетку стола продажи
        local stageGrid = G.NewGrid(sellCols, 16)
        local stageEntries = {}
        for uid, info in pairs(sellSelected) do
            local clone = table.Copy(info.item)
            clone.uid = uid
            local x, y, rot = G.FindSpace(stageGrid, clone)
            if x then
                clone.x, clone.y, clone.rot = x, y, rot
                stageGrid.items[#stageGrid.items + 1] = clone
                stageEntries[#stageEntries + 1] = { uid = uid, from = info.from, item = clone, val = info.val }
            end
        end

        local sellRows = 6
        for _, e in ipairs(stageEntries) do
            local _, ih = G.GetDims(e.item)
            sellRows = math.max(sellRows, (e.item.y or 1) + ih)
        end
        sellRows = math.min(16, math.max(sellRows, math.floor((workH - 118) / stashCell)))

        local sScroll = vgui.Create("DScrollPanel", sellPanel)
        sScroll:SetPos(8, 32); sScroll:SetSize(sellW - 16, workH - 114)
        trackScroll("sell_stage", sScroll)
        local sCanvas = vgui.Create("DPanel", sScroll)
        sCanvas:SetSize(sellCols * stashCell + 8, sellRows * stashCell + 8)
        sCanvas.Paint = function(_, w, h)
            local over = dragState and dragState.from ~= "sell_stage" and sScroll:IsHovered()
            draw.RoundedBox(4, 0, 0, w, h, over and Color(52, 46, 26, 240) or Color(26, 28, 24, 245))
            for gy = 0, sellRows - 1 do
                for gx = 0, sellCols - 1 do
                    surface.SetDrawColor(32, 34, 28, 255)
                    surface.DrawRect(4 + gx * stashCell, 4 + gy * stashCell, stashCell - 1, stashCell - 1)
                    surface.SetDrawColor(72, 66, 46, 150)
                    surface.DrawOutlinedRect(4 + gx * stashCell, 4 + gy * stashCell, stashCell - 1, stashCell - 1, 1)
                end
            end
            if #stageEntries == 0 then
                draw.SimpleText("ПЕРЕТАЩИТЕ ПРЕДМЕТЫ СЮДА", "ZDF_Ext_Small", w / 2, math.min(h / 2, 120) - 8, Color(205, 185, 118, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText("из схрона справа (или 2×ЛКМ по предмету)", "ZDF_Ext_Tiny", w / 2, math.min(h / 2, 120) + 12, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end

        local function stageDropAccept()
            if not dragState or dragState.isSlot then return end
            local ds = dragState; dragState = nil
            if ds.from == "sell_stage" or ds.from == "container" then return end
            local val = math.max(5, math.floor(E.GetItemValue(ds.item) * ratio))
            sellSelected[ds.uid] = { from = ds.from, item = ds.item, val = val }
            surface.PlaySound("items/ammo_pickup.wav")
            E.RebuildInventoryUI()
        end
        sCanvas.OnMouseReleased = function(_, mc) if mc == MOUSE_LEFT then stageDropAccept() end end
        sScroll.OnMouseReleased = function(_, mc) if mc == MOUSE_LEFT then stageDropAccept() end end
        sellPanel.OnMouseReleased = function(_, mc) if mc == MOUSE_LEFT then stageDropAccept() end end

        local usedSell3D = 0
        for _, e in ipairs(stageEntries) do
            local it = e.item
            local def = E.GetDef(it.id)
            if def then
                local iw, ih = G.GetDims(it)
                local bw2, bh2 = iw * stashCell - 2, ih * stashCell - 2
                local btn = vgui.Create("DButton", sCanvas)
                btn:SetPos(4 + (it.x - 1) * stashCell + 1, 4 + (it.y - 1) * stashCell + 1)
                btn:SetSize(bw2, bh2)
                btn:SetText("")
                btn:SetTooltip(string.format("%s\nЦена: +%s\n[2×ЛКМ или перетащите в схрон — убрать]", def.name, E.FormatMoney(e.val)))
                btn.Paint = function(_, w, h)
                    surface.SetDrawColor(62, 54, 28, 245)
                    surface.DrawRect(0, 0, w, h)
                    surface.SetDrawColor(245, 200, 95)
                    surface.DrawOutlinedRect(0, 0, w, h, 1)
                    surface.DrawRect(0, 0, w, 3)
                    surface.SetDrawColor(16, 18, 14, 195)
                    surface.DrawRect(1, 3, w - 2, 11)
                end
                btn.PaintOver = function(_, w, h)
                    draw.SimpleTextOutlined(fitText(def.name, "ZDF_Ext_Tiny", w - 6), "ZDF_Ext_Tiny", 3, 8, C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    if (it.amt or 1) > 1 then
                        draw.SimpleTextOutlined("x" .. it.amt, "ZDF_Ext_Tiny", 3, h - 8, Color(235, 235, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                    end
                    draw.SimpleTextOutlined("+$" .. e.val, "ZDF_Ext_Tiny", w - 3, h - 8, Color(150, 255, 150), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240))
                end
                local vis = attachItemVisual(btn, 2, 13, math.max(18, bw2 - 4), math.max(18, bh2 - 18), def, usedSell3D < 48, it.rot and true or false)
                if vis and vis:GetClassName() == "DModelPanel" then usedSell3D = usedSell3D + 1 end
                btn.OnMousePressed = function(_, mc)
                    if mc == MOUSE_LEFT then
                        dragState = { from = "sell_stage", uid = e.uid, item = it, isSlot = false, rot = it.rot and true or false }
                    elseif mc == MOUSE_RIGHT then
                        sellSelected[e.uid] = nil
                        E.RebuildInventoryUI()
                    end
                end
                btn.DoDoubleClick = function()
                    sellSelected[e.uid] = nil
                    E.RebuildInventoryUI()
                end
                btn.OnMouseReleased = function(_, mc)
                    if mc == MOUSE_LEFT and dragState and dragState.from ~= "sell_stage" then
                        stageDropAccept()
                    end
                end
            end
        end

        -- Нижняя зона: ИТОГО + большая кнопка «ПРОДАТЬ»
        local foot = vgui.Create("DPanel", sellPanel)
        foot:SetPos(8, workH - 74); foot:SetSize(sellW - 16, 66)
        foot.Paint = function(_, w, h)
            local cnt, sum = calcSel()
            draw.RoundedBox(5, 0, 0, w, h, Color(28, 32, 22, 250))
            surface.SetDrawColor(cnt > 0 and Color(245, 200, 95, 220) or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(string.format("Предметов: %d шт.", cnt), "ZDF_Ext_Tiny", 12, 16, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText("ВЫ ПОЛУЧИТЕ:", "ZDF_Ext_Tiny", 12, 34, C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText("+" .. E.FormatMoney(sum), "ZDF_Ext_Title", 12, 52, cnt > 0 and Color(145, 255, 145) or C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        local confirmBtn = vgui.Create("DButton", foot)
        confirmBtn:SetPos(sellW - 16 - 166, 12); confirmBtn:SetSize(156, 42); confirmBtn:SetText("")
        confirmBtn.Paint = function(s, w, h)
            local cnt = calcSel()
            local bg = cnt > 0 and (s:IsHovered() and Color(92, 164, 72) or Color(62, 124, 52)) or Color(38, 44, 40)
            draw.RoundedBox(5, 0, 0, w, h, bg)
            surface.SetDrawColor(cnt > 0 and Color(150, 255, 150, 180) or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("ПРОДАТЬ", "ZDF_Ext_Big", w / 2, h / 2, cnt > 0 and color_white or C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        confirmBtn.DoClick = function()
            local batch = {}
            for uid, info in pairs(sellSelected) do
                batch[#batch + 1] = { from = info.from, uid = uid }
                if #batch >= 120 then break end
            end
            if #batch == 0 then return end
            sellSelected = {}
            net.Start("ZDF_Ext_TraderSellBatch")
                net.WriteUInt(#batch, 8)
                for _, entry in ipairs(batch) do
                    net.WriteString(entry.from)
                    net.WriteString(entry.uid)
                end
            net.SendToServer()
        end

        -- Вспомогательный строитель сетки-источника (Схрон / Рюкзак / Разгрузка / Карманы)
        local function buildSellSourceGrid(parent, gx, gy, title, srcName, grid, cSize, max3D)
            local gw = math.max(grid and grid.w or 0, 0) * cSize + 8
            local gh = math.max(grid and grid.h or 0, 0) * cSize + 26
            local p = vgui.Create("DPanel", parent)
            p:SetPos(gx, gy); p:SetSize(math.max(gw, 190), math.max(gh, 56))
            p.Paint = function(_, w, h)
                draw.RoundedBox(4, 0, 0, w, h, C.panel)
                surface.SetDrawColor(C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText(title, "ZDF_Ext_Tiny", 6, 11, C.green, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                if not grid or grid.w <= 0 then
                    draw.SimpleText("Пусто / не надето", "ZDF_Ext_Tiny", w / 2, h / 2 + 8, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    return
                end
                for ry = 0, grid.h - 1 do
                    for rx = 0, grid.w - 1 do
                        surface.SetDrawColor(C.cell)
                        surface.DrawRect(4 + rx * cSize, 22 + ry * cSize, cSize - 1, cSize - 1)
                        surface.SetDrawColor(40, 54, 48, 170)
                        surface.DrawOutlinedRect(4 + rx * cSize, 22 + ry * cSize, cSize - 1, cSize - 1, 1)
                    end
                end
            end
            p.OnMouseReleased = function(_, mc)
                if mc ~= MOUSE_LEFT or not dragState then return end
                if dragState.from == "sell_stage" then
                    sellSelected[dragState.uid] = nil
                    dragState = nil
                    E.RebuildInventoryUI()
                end
            end
            if grid and grid.items and grid.w > 0 then
                local used = 0
                for _, it in ipairs(grid.items) do
                    local def = E.GetDef(it.id)
                    if def then
                        local iw, ih = G.GetDims(it)
                        local bw2, bh2 = iw * cSize - 2, ih * cSize - 2
                        local val = math.max(5, math.floor(E.GetItemValue(it) * ratio))
                        local btn = vgui.Create("DButton", p)
                        btn:SetPos(4 + (it.x - 1) * cSize + 1, 22 + (it.y - 1) * cSize + 1)
                        btn:SetSize(bw2, bh2)
                        btn:SetText("")
                        local col = itemColor(def)
                        btn:SetTooltip(string.format("%s\nЦена продажи: +%s\n[ЛКМ перетащить налево • 2×ЛКМ добавить в продажу]", def.name, E.FormatMoney(val)))
                        btn.Paint = function(_, w, h)
                            local staged = sellSelected[it.uid] ~= nil
                            surface.SetDrawColor(staged and Color(36, 36, 28, 160) or Color(48, 58, 56, 244))
                            surface.DrawRect(0, 0, w, h)
                            surface.SetDrawColor(staged and Color(245, 200, 95, 190) or col)
                            surface.DrawOutlinedRect(0, 0, w, h, staged and 2 or 1)
                            surface.DrawRect(0, 0, w, 3)
                            surface.SetDrawColor(14, 20, 18, 185)
                            surface.DrawRect(1, 3, w - 2, 11)
                        end
                        btn.PaintOver = function(_, w, h)
                            local staged = sellSelected[it.uid] ~= nil
                            draw.SimpleTextOutlined(fitText(def.name, "ZDF_Ext_Tiny", w - 6), "ZDF_Ext_Tiny", 3, 8, staged and C.muted or C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                            if staged then
                                draw.SimpleTextOutlined("ПРОД.", "ZDF_Ext_Tiny", w / 2, h / 2 + 2, Color(255, 220, 105), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 245))
                            else
                                if (it.amt or 1) > 1 then
                                    draw.SimpleTextOutlined("x" .. it.amt, "ZDF_Ext_Tiny", 3, h - 8, Color(235, 235, 205), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
                                end
                                draw.SimpleTextOutlined("$" .. val, "ZDF_Ext_Tiny", w - 3, h - 8, Color(245, 215, 105), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240))
                            end
                        end
                        local vis = attachItemVisual(btn, 2, 13, math.max(16, bw2 - 4), math.max(16, bh2 - 18), def, used < max3D, it.rot and true or false)
                        if vis and vis:GetClassName() == "DModelPanel" then used = used + 1 end
                        btn.OnMousePressed = function(_, mc)
                            if mc == MOUSE_LEFT then
                                if sellSelected[it.uid] then
                                    dragState = { from = "sell_stage", uid = it.uid, item = it, isSlot = false, rot = it.rot and true or false }
                                else
                                    dragState = { from = srcName, uid = it.uid, item = it, isSlot = false, rot = it.rot and true or false }
                                end
                            elseif mc == MOUSE_RIGHT then
                                if sellSelected[it.uid] then
                                    sellSelected[it.uid] = nil
                                else
                                    sellSelected[it.uid] = { from = srcName, item = it, val = val }
                                end
                                E.RebuildInventoryUI()
                            end
                        end
                        btn.DoDoubleClick = function()
                            if sellSelected[it.uid] then
                                sellSelected[it.uid] = nil
                            else
                                sellSelected[it.uid] = { from = srcName, item = it, val = val }
                            end
                            E.RebuildInventoryUI()
                        end
                        btn.OnMouseReleased = function(_, mc)
                            if mc == MOUSE_LEFT and dragState and dragState.from == "sell_stage" then
                                p:OnMouseReleased(MOUSE_LEFT)
                            end
                        end
                    end
                end
            end
            return math.max(gh, 56)
        end

        -- ══ СРЕДНЯЯ ПАНЕЛЬ: КАРМАНЫ / РАЗГРУЗКА / РЮКЗАК ══
        local midScroll = vgui.Create("DScrollPanel", body)
        midScroll:SetPos(sellW + 10, topH); midScroll:SetSize(midW, workH)
        trackScroll("sell_mid", midScroll)
        local midCanvas = vgui.Create("DPanel", midScroll)
        midCanvas:SetSize(midW - 10, 900); midCanvas.Paint = function() end
        local mh1 = buildSellSourceGrid(midCanvas, 0, 0, "КАРМАНЫ", "pockets", prof.pockets, midCell, 10)
        local mh2 = buildSellSourceGrid(midCanvas, 0, mh1 + 8, "РАЗГРУЗКА", "rig", prof.rig, midCell, 20)
        local mh3 = buildSellSourceGrid(midCanvas, 0, mh1 + mh2 + 16, "РЮКЗАК", "backpack", prof.backpack, midCell, 32)
        midCanvas:SetTall(mh1 + mh2 + mh3 + 28)

        -- ══ ПРАВАЯ ПАНЕЛЬ: СХРОН (отсюда берём и тащим влево!) ══
        local stPanel = vgui.Create("DPanel", body)
        stPanel:SetPos(sellW + midW + 20, topH); stPanel:SetSize(stashW, workH)
        stPanel.Paint = function(_, w, h)
            draw.RoundedBox(6, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
        end
        local stScroll = vgui.Create("DScrollPanel", stPanel)
        stScroll:SetPos(6, 6); stScroll:SetSize(stashW - 12, workH - 12)
        trackScroll("sell_stash", stScroll)
        local stCanvas = vgui.Create("DPanel", stScroll)
        stCanvas:SetSize(stashW - 22, 800); stCanvas.Paint = function() end
        local sh = buildSellSourceGrid(stCanvas, 0, 0, string.format("СХРОН (%d×%d)  •  Берите и кидайте налево", prof.stash.w, prof.stash.h), "stash", prof.stash, stashCell, 64)
        stCanvas:SetTall(sh + 12)
        return
    end

    -- Переиспользуемая панель экипировки (используется и в инвентаре, и в торговле!)
    local function buildEquipPanel(parent, ex, ey, eqW, eqH, compactFooter)
        local eqPanel = vgui.Create("DPanel", parent)
        eqPanel:SetPos(ex, ey)
        eqPanel:SetSize(eqW, eqH)
        eqPanel.Paint = function(_, w, h)
            surface.SetDrawColor(10, 12, 11, 212)
            surface.DrawRect(0, 0, w, h)
            local sil = getEftGearSil()
            if sil and not compactFooter then
                local sw = math.min(w - 16, (h - 80) * 0.66)
                local sh = sw / 0.66
                surface.SetMaterial(sil)
                surface.SetDrawColor(255, 255, 255, 28)
                surface.DrawTexturedRect(math.floor((w - sw) / 2), math.floor(26 + (h - 80 - sh) / 2), sw, sh)
            end
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if E.TI and E.TI.DrawHeader then
                E.TI.DrawHeader("ЭКИПИРОВКА", 1, 1, w - 2, 22, C.goldHi, "ZDF_EFT_Head")
            else
                surface.SetDrawColor(C.gold.r, C.gold.g, C.gold.b, 175)
                surface.DrawRect(0, 0, w, 2)
                draw.SimpleText("ЭКИПИРОВКА", "ZDF_EFT_Head", 10, 12, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
            local wt = st.weight or 0
            local wm = st.wMax or 45
            local wc = (st.wZone == "over") and Color(224, 82, 74) or (st.wZone == "heavy" and Color(228, 148, 68) or (st.wZone == "warn" and Color(228, 196, 86) or C.ok))
            local wIcon = E.TI and E.TI.Mat and E.TI.Mat("icon_weight.png", "smooth") or nil
            if compactFooter then
                local tx = 10
                if wIcon then
                    surface.SetMaterial(wIcon); surface.SetDrawColor(255, 255, 255, 225)
                    surface.DrawTexturedRect(8, h - 20, 12, 12); tx = 23
                end
                draw.SimpleText(string.format("%.1f/%.0f кг • %s", wt, wm, st.wLabel or "НОРМА"), "ZDF_Ext_Tiny", tx, h - 14, wc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            else
                surface.SetDrawColor(20, 22, 19, 250)
                surface.DrawRect(2, h - 52, w - 4, 50)
                surface.SetDrawColor(48, 52, 46, 220)
                surface.DrawOutlinedRect(2, h - 52, w - 4, 50, 1)
                local tx = 10
                if wIcon then
                    surface.SetMaterial(wIcon); surface.SetDrawColor(255, 255, 255, 235)
                    surface.DrawTexturedRect(10, h - 42, 15, 15); tx = 29
                end
                draw.SimpleText(string.format("%.1f / %.0f кг", wt, wm), "ZDF_Ext_Small", tx, h - 34, wc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText(st.wLabel or "НОРМА", "ZDF_Ext_Tiny", 10, h - 16, wc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText(E.FormatMoney(prof.cash or 0), "ZDF_Ext_Big", w - 10, h - 27, C.goldHi, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
        end

        local function createEquipCard(slotId, bx, by, bw, bh, isCard)
            local slotInfo = E.SLOT_BY_ID and E.SLOT_BY_ID[slotId]
            if not slotInfo then return end
            local it = prof.equip and prof.equip[slotInfo.id]
            local def = it and E.GetDef(it.id) or nil
            local isPouch = (slotId == "pouch")
            local isGearSlot = (slotId == "helmet" or slotId == "facecover" or slotId == "headset" or slotId == "eyewear" or slotId == "armband" or slotId == "nvg" or slotId == "armor" or slotId == "rig" or slotId == "backpack" or slotId == "pouch")
            local tint = def and ((E.TI and E.TI.ItemBgColor and E.TI.ItemBgColor(def)) or Color(54, 58, 50, 240)) or nil
            local sb = vgui.Create("DButton", eqPanel)
            sb:SetPos(bx, by)
            sb:SetSize(bw, bh)
            sb:SetText("")
            sb.Paint = function(self, w, h)
                if dragState and self:IsHovered() then
                    local okHover = false
                    if dragState.from ~= "trader" then
                        local dd = E.GetDef(dragState.item.id)
                        okHover = dd and dd.slot == slotInfo.accepts
                    end
                    surface.SetDrawColor(okHover and C.good or C.bad)
                    surface.DrawRect(0, 0, w, h)
                elseif def then
                    surface.SetDrawColor(tint)
                    surface.DrawRect(0, 0, w, h)
                else
                    surface.SetDrawColor(16, 18, 16, 245)
                    surface.DrawRect(0, 0, w, h)
                    if E.TI and E.TI.DrawHatch then E.TI.DrawHatch(1, 1, w - 2, h - 2, 42) end
                end
                surface.SetDrawColor(def and itemColor(def) or (isPouch and Color(138, 92, 168, 220) or C.line))
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                if not def and slotInfo.sil and E.TI and E.TI.DrawSlotSil then
                    if isCard then
                        local sp = math.min(w - 18, h - 26)
                        E.TI.DrawSlotSil(slotInfo.sil, (w - sp) / 2, 16 + (h - 22 - sp) / 2, sp, sp, 72)
                    else
                        local sp = math.max(18, h - 8)
                        E.TI.DrawSlotSil(slotInfo.sil, 6, (h - sp) / 2, sp, sp, 68)
                    end
                end
                if isCard then
                    surface.SetDrawColor(10, 12, 10, 215)
                    surface.DrawRect(1, 1, w - 2, 13)
                    draw.SimpleText(fitText(slotInfo.name, "ZDF_Ext_Tiny", def and (w - 42) or (w - 8)), "ZDF_Ext_Tiny", 4, 7, isPouch and Color(220, 186, 246) or C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    if def then
                        draw.SimpleText(string.format("%.1fкг", E.GetUnitWeight(it)), "ZDF_Ext_Tiny", w - 4, 7, C.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                        surface.SetDrawColor(10, 12, 10, 210)
                        surface.DrawRect(1, h - 15, w - 2, 14)
                        local botTxt = def.name
                        local botCol = C.pale
                        if def.cat == "weapon" and def.realCal then
                            if it.magRemoved then
                                local c = math.floor(tonumber(it.clipAmmo) or 0)
                                botTxt = def.name .. ((c > 0) and " • б/маг. (+1)" or " • б/маг.")
                                botCol = (c > 0) and Color(242, 188, 92) or Color(235, 120, 100)
                            elseif not def.isTube then
                                local c = math.floor(it.clipAmmo or def.clipSize or 0)
                                local lbl = (c > 0) and string.format("%d+1/%d", c - 1, it.magCap or def.clipSize or 0) or string.format("0/%d", it.magCap or def.clipSize or 0)
                                botTxt = lbl .. " • " .. def.name
                            end
                        elseif def.slot == "armor" and def.armor then
                            botTxt = string.format("+%d • %d%% • %s", def.armor, math.ceil(it.dur or 100), def.name); botCol = Color(148, 206, 248)
                        elseif (def.slot == "helmet" or def.slot == "facecover") and def.armor then
                            botTxt = string.format("+%d • %d%%", def.armor, math.ceil(it.dur or 100)); botCol = Color(148, 206, 248)
                        elseif def.slot == "pouch" and prof.pouch then
                            botTxt = string.format("%d×%d ЗАЩ.", prof.pouch.w or 2, prof.pouch.h or 2); botCol = Color(220, 186, 246)
                        end
                        draw.SimpleText(fitText(botTxt, "ZDF_Ext_Tiny", w - 8), "ZDF_Ext_Tiny", 4, h - 8, botCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    end
                else
                    local slotIconW = (eqW < 218) and 42 or 52
                    local textX = slotIconW + 6
                    local rowLblY = math.max(6, math.floor(h * 0.22))
                    local rowNameY = math.floor(h * 0.62)
                    if def then
                        draw.SimpleText(slotInfo.name, "ZDF_Ext_Tiny", textX, rowLblY, isPouch and Color(220, 186, 246) or C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                        draw.SimpleText(fitText(def.name, "ZDF_Ext_Tiny", w - textX - 4), "ZDF_Ext_Tiny", textX, rowNameY, C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                        draw.SimpleText(string.format("%.1f", E.GetUnitWeight(it)), "ZDF_Ext_Tiny", w - 4, rowLblY, C.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    else
                        draw.SimpleText(slotInfo.name, "ZDF_Ext_Tiny", textX, rowLblY, isPouch and Color(200, 168, 224) or C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                        draw.SimpleText("Пусто", "ZDF_Ext_Tiny", textX, rowNameY, C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    end
                end
            end
            if def then
                if isCard then
                    attachItemVisual(sb, 4, 15, math.max(20, bw - 8), math.max(20, bh - 31), def, true, false)
                else
                    local slotIconW = (eqW < 218) and 42 or 52
                    attachItemVisual(sb, 3, 3, slotIconW - 2, math.max(18, bh - 6), def, true, false)
                end
                local tipE = (isPouch and "\nЗащищённый подсумок — не теряется при смерти!") or ""
                sb:SetTooltip(string.format("%s — %s\nВес: %.2f кг | Цена: %s\n%s%s\n[Shift+ЛКМ снять • ЛКМ перетащить • ПКМ меню]",
                    slotInfo.name, def.name, E.GetUnitWeight(it), E.FormatMoney(E.GetItemValue(it)), def.desc or "", tipE))
            end
            sb.PaintOver = function(_, w, h)
                if not it then return end
                local matchKind = isCompatMatch(it, it.uid)
                if matchKind then
                    local pal = COMPAT_PALETTE[matchKind] or COMPAT_PALETTE.att
                    drawCompatGlow(w, h, nil, false, matchKind)
                    local bTxt = (matchKind == "mag" and "✓ МАГ.") or (matchKind == "ammo" and "✓ ПАТР.") or (matchKind == "weapon" and "✓ ОРУЖ.") or "✓ МОД"
                    local bwid = 46
                    draw.RoundedBox(2, 4, h - 16, bwid, 13, pal.bg)
                    surface.SetDrawColor(pal.line[1], pal.line[2], pal.line[3], 235)
                    surface.DrawOutlinedRect(4, h - 16, bwid, 13, 1)
                    draw.SimpleText(bTxt, "ZDF_Ext_Tiny", 4 + bwid / 2, h - 10, pal.txt, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                elseif hoverOwner == it.uid and hoverCompat then
                    surface.SetDrawColor(200, 174, 120, 225)
                    surface.DrawOutlinedRect(0, 0, w, h, 2)
                end
            end
            sb.OnCursorEntered = function()
                if it then setHoverCompat(it.uid, it) end
            end
            sb.OnCursorExited = function()
                if it then clearHoverCompat(it.uid) end
            end
            sb.OnMousePressed = function(_, mc)
                if mc == MOUSE_LEFT and it then
                    if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
                        dragState = nil
                        sendAction("quickmove", function()
                            net.WriteString("equip")
                            net.WriteString(slotInfo.id)
                        end)
                        return
                    end
                    if E.TI and E.TI.PlayItemSound then E.TI.PlayItemSound(def, "pickup") end
                    dragState = { from = "equip", uid = it.uid, item = it, isSlot = true, slotId = slotInfo.id, rot = false }
                elseif mc == MOUSE_RIGHT and it then
                    if E.PlayUISound then E.PlayUISound("ui_popup") end
                    openItemMenu("equip", it, true, slotInfo.id)
                end
            end
            sb.OnMouseReleased = function(_, mc)
                if mc ~= MOUSE_LEFT or not dragState or dragState.isSlot or dragState.from == "trader" then return end
                local ds = dragState; dragState = nil
                local dd = E.GetDef and E.GetDef(ds.item.id)
                local curProf = E.ClientState and E.ClientState.prof
                if dd and dd.cat == "mag" and ds.from ~= "container" and curProf and curProf.equip then
                    local eqIt = curProf.equip[slotInfo.id]
                    if eqIt and E.IsWeaponItem and E.IsWeaponItem(eqIt.id) and ((E.AreMagsCompatible and E.AreMagsCompatible(ds.item.id, E.WeaponClassOf(eqIt.id))) or (E.MakeMagItemId and E.MakeMagItemId(E.WeaponClassOf(eqIt.id)) == ds.item.id)) then
                        net.Start("ZDF_Ext_MagInsertReq")
                            net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(slotInfo.id)
                        net.SendToServer()
                        return
                    end
                end
                sendAction("equip", function()
                    net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(slotInfo.id)
                end)
            end
        end

        if not compactFooter and eqW >= 260 then
            -- Полноценная EFT-сетка слотов 6 рядов с крупными силуэтами!
            local pad, gap = 6, 4
            local innerW = eqW - pad * 2
            local availH = eqH - 26 - 56
            local rows = {
                { { "helmet", 1 }, { "headset", 1 }, { "facecover", 1 } },
                { { "eyewear", 1 }, { "nvg", 1 }, { "armband", 1 } },
                { { "armor", 2 }, { "pouch", 1 } },
                { { "rig", 1 }, { "backpack", 1 } },
                { { "primary1", 2 }, { "pistol", 1 } },
                { { "primary2", 2 }, { "melee", 1 } },
            }
            local rowH = math.max(54, math.floor((availH - gap * (#rows - 1)) / #rows))
            local ry = 25
            for _, row in ipairs(rows) do
                local totalUnits = 0
                for _, cellDef in ipairs(row) do totalUnits = totalUnits + cellDef[2] end
                local cx = pad
                local usableW = innerW - gap * (#row - 1)
                for idx, cellDef in ipairs(row) do
                    local cw = (idx == #row) and (pad + innerW - cx) or math.floor(usableW * (cellDef[2] / totalUnits))
                    createEquipCard(cellDef[1], cx, ry, cw, rowH, true)
                    cx = cx + cw + gap
                end
                ry = ry + rowH + gap
            end
        else
            local sy = 23
            local nSlots = #E.EQUIP_SLOTS
            local footPad = compactFooter and 50 or 78
            local slotH = math.Clamp(math.floor((eqH - footPad) / nSlots) - 2, 27, 44)
            for _, slotInfo in ipairs(E.EQUIP_SLOTS) do
                createEquipCard(slotInfo.id, 6, sy, eqW - 12, slotH, false)
                sy = sy + slotH + 2
            end
        end
        return eqPanel
    end

    -- ══ ОТДЕЛЬНЫЙ ЭКРАН ТОРГОВЛИ (EFT): СЛЕВА ЭКИПИРОВКА + ИГРОК + СХРОН, СПРАВА СЕТКА ТОРГОВЦА ══
    if st.inBunker and rightMode == "trader" then
        local topH = 38
        local topBar = vgui.Create("DPanel", body)
        topBar:SetPos(0, 0); topBar:SetSize(bw, topH - 4)
        topBar.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            surface.SetDrawColor(224, 176, 86, 200)
            surface.DrawRect(0, 0, w, 2)
            draw.SimpleText("БАЛАНС: " .. E.FormatMoney(prof.cash or 0), "ZDF_Ext_Big", w - 14, h / 2, C.goldHi, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            draw.SimpleText(string.format("ЗАВОЗ #%d", traderStockNum), "ZDF_Ext_Tiny", 392, h / 2, C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local function makeTopTab(tx, tw, label, active, fn)
            local tb = vgui.Create("DButton", topBar)
            tb:SetPos(tx, 4); tb:SetSize(tw, topH - 12); tb:SetText("")
            tb.Paint = function(s, w, h)
                surface.SetDrawColor(active and Color(74, 58, 28) or (s:IsHovered() and C.cellLit or C.cell))
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(active and Color(224, 176, 86) or C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                if active then surface.SetDrawColor(224, 176, 86); surface.DrawRect(0, h - 2, w, 2) end
                draw.SimpleText(label, "ZDF_Ext_Tiny", w / 2, h / 2, active and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            tb.DoClick = function()
                if E.PlayUISound then E.PlayUISound("ui_tab") end
                fn()
            end
        end
        makeTopTab(8,   136, "СХРОН БУНКЕРА", false, function() rightMode = "stash"; E.RebuildInventoryUI() end)
        makeTopTab(148, 112, "ТОРГОВЕЦ",      true,  function() net.Start("ZDF_Ext_TraderReq"); net.SendToServer() end)
        makeTopTab(264, 112, "ПРОДАЖА",       false, function() rightMode = "sell"; E.RebuildInventoryUI() end)

        local isAdm = IsValid(LocalPlayer()) and LocalPlayer():IsAdmin()
        local btnRestock = vgui.Create("DButton", topBar)
        btnRestock:SetPos(476, 4); btnRestock:SetSize(166, topH - 12); btnRestock:SetText("")
        btnRestock.Paint = function(s, w, h)
            draw.RoundedBox(3, 0, 0, w, h, s:IsHovered() and Color(62, 74, 56) or C.cell)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            local lbl = isAdm and "ОБНОВИТЬ ЗАВОЗ" or string.format("ОБНОВИТЬ ($%d)", traderRerollCost)
            draw.SimpleText(lbl, "ZDF_Ext_Tiny", w / 2, h / 2, C.goldHi, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        btnRestock.DoClick = function()
            if E.PlayUISound then E.PlayUISound("ui_click") end
            net.Start("ZDF_Ext_TraderRotate"); net.SendToServer()
        end

        local workH = bh - topH
        local eqW = math.Clamp(math.floor(bw * 0.205), 230, 360)
        local midW = math.floor((bw - eqW - 20) * 0.40)
        local trW = bw - eqW - midW - 20
        local midX = eqW + 10
        local trX = midX + midW + 10
        local playerH = math.floor((workH - 10) * 0.46)
        local stashH = workH - playerH - 10

        -- ══ КОЛОНКА 1 (СЛЕВА): НАДЕТАЯ ЭКИПИРОВКА (ОРУЖИЕ, БРОНЯ, ШЛЕМ, НАУШНИКИ, ПНВ...) ══
        buildEquipPanel(body, 0, topH, eqW, workH, true)

        -- ══ КОЛОНКА 2 (СЕРЕДИНА ВЕРХ): КАРМАНЫ + РАЗГРУЗКА + РЮКЗАК ══
        local pPanel = vgui.Create("DPanel", body)
        pPanel:SetPos(midX, topH); pPanel:SetSize(midW, playerH)
        pPanel.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            surface.SetDrawColor(115, 200, 145, 190)
            surface.DrawRect(0, 0, w, 2)
            draw.SimpleText("КАРМАНЫ / РАЗГРУЗКА / РЮКЗАК / ПОДСУМОК", "ZDF_Ext_Tiny", 10, 11, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        local pScroll = vgui.Create("DScrollPanel", pPanel)
        pScroll:SetPos(6, 22); pScroll:SetSize(midW - 12, playerH - 28)
        trackScroll("trader_player", pScroll)
        local pCanvas = vgui.Create("DPanel", pScroll)
        pCanvas:SetSize(midW - 22, 600); pCanvas.Paint = function() end
        local maxPCols = math.max(prof.pockets.w, (prof.rig and prof.rig.w or 0), (prof.backpack and prof.backpack.w or 0), 5)
        local pCell = math.Clamp(math.floor((midW - 44) / maxPCols), 34, 62)
        local _, ph1 = buildGridWidget(pCanvas, 0, 0, "КАРМАНЫ", "pockets", prof.pockets, pCell, 12)
        local _, ph2 = buildGridWidget(pCanvas, 0, ph1 + 6, "РАЗГРУЗКА", "rig", prof.rig, pCell, 20)
        local _, ph3 = buildGridWidget(pCanvas, 0, ph1 + ph2 + 12, "РЮКЗАК", "backpack", prof.backpack, pCell, 32)
        local _, ph4 = buildGridWidget(pCanvas, 0, ph1 + ph2 + ph3 + 18, "ПОДСУМОК (ЗАЩ.)", "pouch", prof.pouch, pCell, 16)
        pCanvas:SetTall(ph1 + ph2 + ph3 + ph4 + 28)

        -- ══ КОЛОНКА 2 (СЕРЕДИНА НИЗ): СХРОН БУНКЕРА ══
        local sPanel = vgui.Create("DPanel", body)
        sPanel:SetPos(midX, topH + playerH + 8); sPanel:SetSize(midW, stashH)
        sPanel.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            surface.SetDrawColor(C.gold.r, C.gold.g, C.gold.b, 190)
            surface.DrawRect(0, 0, w, 2)
            draw.SimpleText(string.format("СХРОН БУНКЕРА (%d×%d)", prof.stash.w, prof.stash.h), "ZDF_Ext_Tiny", 10, 11, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText("Кидайте покупки", "ZDF_Ext_Tiny", w - 10, 11, C.dim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        local sScroll = vgui.Create("DScrollPanel", sPanel)
        sScroll:SetPos(6, 22); sScroll:SetSize(midW - 12, stashH - 28)
        trackScroll("trader_stash", sScroll)
        local sCanvas = vgui.Create("DPanel", sScroll)
        sCanvas:SetSize(midW - 22, 800); sCanvas.Paint = function() end
        local stCell = math.Clamp(math.floor((midW - 44) / math.max(1, prof.stash.w)), 30, 62)
        local _, sh = buildGridWidget(sCanvas, 0, 0, "СХРОН", "stash", prof.stash, stCell, 52)
        sCanvas:SetTall(sh + 12)

        -- ══ КОЛОНКА 3 (СПРАВА): АССОРТИМЕНТ ТОРГОВЦА В СЕТКЕ (EFT) ══
        local trPanel = vgui.Create("DPanel", body)
        trPanel:SetPos(trX, topH); trPanel:SetSize(trW, workH)
        local shownCount = 0
        trPanel.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.panel)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            surface.SetDrawColor(224, 176, 86, 200)
            surface.DrawRect(0, 0, w, 2)
            draw.SimpleText("АССОРТИМЕНТ ТОРГОВЦА (" .. shownCount .. ")", "ZDF_Ext_Small", 12, 13, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText("Тащить • 2×ЛКМ купить • ПКМ меню", "ZDF_Ext_Tiny", w - 12, 13, C.dim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end

        local cats = {
            { "all", "Всё" }, { "weapon", "Оружие" }, { "melee", "Ножи" }, { "grenade", "Гранаты" }, { "mag", "Магазины" }, { "attachment", "Обвесы" },
            { "armor", "Броня" }, { "rig", "Разгрузки" }, { "backpack", "Рюкзаки" }, { "med", "Медицина" }, { "food", "Еда" }, { "ammo", "Патроны" },
        }
        local catOrder = { weapon = 1, melee = 2, grenade = 3, armor = 4, rig = 5, backpack = 6, mag = 7, attachment = 8, ammo = 9, med = 10, food = 11, loot = 12 }
        local colsPerRow = 6
        local tabGap = 3
        local tabW = math.floor((trW - 20 - tabGap * (colsPerRow - 1)) / colsPerRow)
        local populateTraderGrid, trScroll

        for idx, c in ipairs(cats) do
            local r = math.floor((idx - 1) / colsPerRow)
            local col = (idx - 1) % colsPerRow
            local tb = vgui.Create("DButton", trPanel)
            tb:SetPos(10 + col * (tabW + tabGap), 26 + r * 24)
            tb:SetSize(tabW, 21)
            tb:SetText("")
            tb.Paint = function(s, w, h)
                local act = (traderTab == c[1])
                draw.RoundedBox(3, 0, 0, w, h, act and Color(74, 60, 32) or (s:IsHovered() and C.cellLit or C.cell))
                surface.SetDrawColor(act and C.gold or C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText(c[2], "ZDF_Ext_Tiny", w / 2, h / 2, act and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            tb.DoClick = function()
                if E.PlayUISound then E.PlayUISound("ui_tab") end
                traderTab = c[1]
                if IsValid(f) and f._savedScroll then f._savedScroll["trader_shop"] = 0 end
                if IsValid(trScroll) and IsValid(trScroll:GetVBar()) then trScroll:GetVBar():SetScroll(0) end
                if populateTraderGrid then populateTraderGrid() end
            end
        end

        local srch = vgui.Create("DTextEntry", trPanel)
        srch:SetPos(10, 76); srch:SetSize(trW - 20, 22)
        srch:SetPlaceholderText("Поиск по всему завозу (AK, M4, MP-133, броня, патроны, магазины...)")
        srch:SetValue(traderSearch)

        trScroll = vgui.Create("DScrollPanel", trPanel)
        trScroll:SetPos(8, 104); trScroll:SetSize(trW - 16, workH - 112)
        trackScroll("trader_shop", trScroll)

        local gridHolder = vgui.Create("DPanel", trScroll)
        gridHolder:SetPos(0, 0); gridHolder:SetSize(trW - 30, 300)
        gridHolder.Paint = function() end

        local trCell = math.Clamp(math.floor((trW - 36) / 14), 34, 46)
        local trCols = math.max(10, math.floor((trW - 34) / trCell))

        local function getBarterStatus(pProf, barter)
            local grids = { "stash", "backpack", "rig", "pockets", "pouch" }
            local okAll = true
            local lines = {}
            for _, req in ipairs(barter) do
                local have = 0
                for _, gn in ipairs(grids) do
                    local g = pProf and G.GetContainer and G.GetContainer(pProf, gn) or nil
                    if g and g.items then
                        for _, it in ipairs(g.items) do
                            if it.id == req.id then have = have + (tonumber(it.amt) or 1) end
                        end
                    end
                end
                local need = req.amt or 1
                if have < need then okAll = false end
                local rd = E.GetDef(req.id)
                lines[#lines + 1] = string.format("• %s: %d/%d%s", rd and rd.name or req.id, have, need, have >= need and " ✓" or "")
            end
            return okAll, lines
        end

        local function sendTraderBuy(offId, targetName)
            net.Start("ZDF_Ext_TraderBuy")
                net.WriteString(offId)
                net.WriteString(targetName or "")
                net.WriteUInt(0, 6)
                net.WriteUInt(0, 6)
                net.WriteBool(false)
                net.WriteUInt(1, 6)
            net.SendToServer()
        end

        populateTraderGrid = function()
            gridHolder:Clear()
            local q = string.lower(string.Trim(traderSearch or ""))
            local filtered = {}
            for _, off in ipairs(traderCatalog) do
                if (traderTab == "all" or off.cat == traderTab) then
                    local def = E.GetDef(off.id)
                    if def then
                        local hay = string.lower((off.name or def.name or "") .. " " .. (off.id or "") .. " " .. (def.caliberName or "") .. " " .. (def.tierName or ""))
                        if q == "" or string.find(hay, q, 1, true) then
                            filtered[#filtered + 1] = { off = off, def = def }
                        end
                    end
                end
            end
            table.sort(filtered, function(a, b)
                if (a.off.forOwned and true or false) ~= (b.off.forOwned and true or false) then
                    return a.off.forOwned and true or false
                end
                if traderTab == "all" then
                    local oa = catOrder[a.off.cat] or 20
                    local ob = catOrder[b.off.cat] or 20
                    if oa ~= ob then return oa < ob end
                end
                local ah, bh = (a.def.h or 1), (b.def.h or 1)
                if ah ~= bh then return ah > bh end
                local aa = (a.def.w or 1) * ah
                local ab = (b.def.w or 1) * bh
                if aa ~= ab then return aa > ab end
                return (a.off.price or 0) < (b.off.price or 0)
            end)

            shownCount = #filtered
            local shopGrid = G.NewGrid(trCols, 400)
            local placed = {}
            local maxRow = 6
            local curAppendY = 1
            for _, entry in ipairs(filtered) do
                local def = entry.def
                local iw = math.min(math.max(1, def.w or 1), trCols)
                local ih = math.max(1, def.h or 1)
                local fx, fy, frot = nil, nil, false
                -- Стараемся раскладывать горизонтально (как в EFT), поворот только если не влезло
                for y = 1, 390 do
                    for x = 1, trCols - iw + 1 do
                        if G.CanPlace(shopGrid, x, y, iw, ih, nil) then
                            fx, fy, frot = x, y, false
                            break
                        end
                    end
                    if fx then break end
                end
                if not fx then
                    local tmp = { id = entry.off.id, uid = "trp", rot = false }
                    fx, fy, frot = G.FindSpace(shopGrid, tmp)
                    if fx then
                        iw, ih = G.GetDims(tmp, frot)
                    end
                end
                if not fx then
                    fx, fy, frot = 1, curAppendY, false
                end
                local rec = { uid = "tr:" .. entry.off.id, id = entry.off.id, x = fx, y = fy, rot = frot, amt = entry.off.amt or 1 }
                shopGrid.items[#shopGrid.items + 1] = rec
                maxRow = math.max(maxRow, fy + ih - 1)
                curAppendY = maxRow + 1
                placed[#placed + 1] = { off = entry.off, def = def, x = fx, y = fy, w = iw, h = ih, rot = frot }
            end

            local bgW = trCols * trCell + 4
            local bgH = maxRow * trCell + 4
            gridHolder:SetSize(bgW, bgH + 8)
            gridHolder.Paint = function(_, w, h)
                surface.SetDrawColor(16, 19, 17, 255)
                surface.DrawRect(0, 0, bgW, bgH)
                surface.SetDrawColor(C.lineDk)
                for gx = 0, trCols - 1 do
                    for gy = 0, maxRow - 1 do
                        surface.DrawOutlinedRect(2 + gx * trCell, 2 + gy * trCell, trCell, trCell, 1)
                    end
                end
                surface.SetDrawColor(C.line)
                surface.DrawOutlinedRect(0, 0, bgW, bgH, 1)
            end

            if #placed == 0 then
                gridHolder:SetSize(math.max(bgW, trW - 36), 120)
                gridHolder.PaintOver = function(_, w, h)
                    draw.SimpleText("В этом разделе пусто — выберите «Всё» или обновите завоз.", "ZDF_Ext_Small", w / 2, h / 2, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                return
            else
                gridHolder.PaintOver = nil
            end

            local used3D = 0
            local myCash = prof.cash or 0
            for _, p in ipairs(placed) do
                local off, def = p.off, p.def
                local px, py = 2 + (p.x - 1) * trCell, 2 + (p.y - 1) * trCell
                local pw, ph = p.w * trCell, p.h * trCell
                local isBarter = istable(off.barter) and #off.barter > 0
                local barterLines = nil
                local canAfford = (myCash >= (off.price or 0))
                if isBarter then
                    canAfford, barterLines = getBarterStatus(prof, off.barter)
                end
                local cc = (E.Categories[def.cat] and E.Categories[def.cat].col) or C.gold
                local offKey = "tr:" .. off.id
                local offItem = { id = off.id, uid = offKey, amt = off.amt or 1, rot = p.rot }

                local btn = vgui.Create("DButton", gridHolder)
                btn:SetPos(px + 1, py + 1)
                btn:SetSize(pw - 2, ph - 2)
                btn:SetText("")
                local tip = (off.name or def.name)
                if def.caliberName then tip = tip .. "\nКалибр: " .. def.caliberName end
                tip = tip .. string.format("\nРазмер: %d×%d  •  Вес: %.2f кг", def.w or 1, def.h or 1, def.weight or 0)
                if off.amt and off.amt > 1 then tip = tip .. "  •  В пачке: ×" .. off.amt end
                if isBarter then
                    tip = tip .. "\n\nБАРТЕР" .. (canAfford and " (готово к обмену):" or " (не хватает лута):") .. "\n" .. table.concat(barterLines, "\n")
                    tip = tip .. "\n\nЛКМ — перетащить в схрон / рюкзак\n2×ЛКМ / Shift+ЛКМ — обменять сразу\nПКМ — меню обмена"
                else
                    tip = tip .. "\nЦена: " .. E.FormatMoney(off.price or 0) .. (canAfford and "" or " (не хватает денег)")
                    tip = tip .. "\n\nЛКМ — перетащить в схрон / рюкзак\n2×ЛКМ / Shift+ЛКМ — купить сразу\nПКМ — меню покупки"
                end
                btn:SetTooltip(tip)

                btn.Paint = function(s, w, h)
                    local isDragged = (dragState and dragState.uid == offKey)
                    local bg = canAfford and (s:IsHovered() and Color(36, 44, 38, 250) or Color(22, 26, 23, 245))
                        or (s:IsHovered() and Color(48, 28, 28, 250) or Color(30, 19, 19, 245))
                    if off.forOwned then
                        bg = s:IsHovered() and Color(46, 56, 38, 250) or Color(32, 40, 26, 245)
                    end
                    surface.SetDrawColor(isDragged and Color(50, 74, 54, 150) or bg)
                    surface.DrawRect(0, 0, w, h)
                    surface.SetDrawColor(cc.r, cc.g, cc.b, off.forOwned and 230 or (canAfford and 130 or 90))
                    surface.DrawRect(0, 0, w, 2)
                    surface.SetDrawColor(s:IsHovered() and C.gold or (off.forOwned and Color(224, 192, 92) or Color(54, 60, 52, 220)))
                    surface.DrawOutlinedRect(0, 0, w, h, 1)
                end

                local showTitle = fitText((off.forOwned and "★ " or "") .. compactCellTitle(def, pw, off), "ZDF_Ext_Tiny", math.max(24, pw - 6))
                local badgeLeft = ""
                if off.cat == "ammo" and (off.amt or 1) > 1 then badgeLeft = "×" .. off.amt
                elseif off.cat == "mag" and def.capacity then badgeLeft = def.capacity .. "п."
                elseif def.gridW and def.gridH then badgeLeft = def.gridW .. "×" .. def.gridH
                elseif def.armorPts then badgeLeft = "+" .. def.armorPts
                elseif def.caliberName and pw >= 110 then badgeLeft = def.caliberName
                end

                local allow3D = (used3D < 36)
                local vis = attachItemVisual(btn, 2, 13, math.max(20, pw - 4), math.max(20, ph - 26), def, allow3D, p.rot and true or false)
                if vis and vis:GetClassName() == "DModelPanel" then used3D = used3D + 1 end

                local priceTxt = isBarter and "БАРТЕР" or E.FormatMoney(off.price or 0)
                btn.PaintOver = function(_, w, h)
                    local matchKind = isCompatMatch(offItem, offKey)
                    if matchKind then
                        local bTxt = (matchKind == "mag" and "✓ МАГАЗИН") or (matchKind == "ammo" and "✓ ПАТРОНЫ") or (matchKind == "weapon" and "✓ ОРУЖИЕ") or "✓ МОДУЛЬ"
                        drawCompatGlow(w, h, bTxt, true, matchKind)
                    elseif hoverOwner == offKey and hoverCompat then
                        surface.SetDrawColor(200, 174, 120, 225)
                        surface.DrawOutlinedRect(0, 0, w, h, 2)
                    end
                    -- Верхняя полоска названия
                    surface.SetDrawColor(10, 12, 11, 200)
                    surface.DrawRect(1, 2, w - 2, 12)
                    draw.SimpleText(showTitle, "ZDF_Ext_Tiny", 3, 8, off.forOwned and C.goldHi or (canAfford and C.pale or Color(205, 160, 155)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    -- Нижняя полоска: тег слева + цена справа
                    surface.SetDrawColor(10, 12, 11, 208)
                    surface.DrawRect(1, h - 13, w - 2, 12)
                    if badgeLeft ~= "" and w >= 72 then
                        draw.SimpleText(badgeLeft, "ZDF_Ext_Tiny", 3, h - 7, C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    end
                    local priceCol = isBarter and (canAfford and Color(235, 198, 92) or Color(230, 108, 104)) or (canAfford and Color(138, 226, 150) or Color(230, 108, 104))
                    draw.SimpleText(priceTxt, "ZDF_Ext_Tiny", w - 3, h - 7, priceCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                end

                btn.OnCursorEntered = function() setHoverCompat(offKey, offItem) end
                btn.OnCursorExited  = function() clearHoverCompat(offKey) end
                btn._lastClick = 0
                btn.OnMousePressed = function(s, mc)
                    if mc == MOUSE_LEFT then
                        if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
                            sendTraderBuy(off.id, "")
                            return
                        end
                        local now = SysTime()
                        if now - (s._lastClick or 0) < 0.34 then
                            s._lastClick = 0
                            dragState = nil
                            sendTraderBuy(off.id, "")
                            return
                        end
                        s._lastClick = now
                        dragState = {
                            from = "trader",
                            uid = offKey,
                            item = offItem,
                            offer = off,
                            isSlot = false,
                            rot = false,
                        }
                    elseif mc == MOUSE_RIGHT then
                        local m = DermaMenu()
                        if E.OpenInspectWindow then
                            m:AddOption("Сведения", function()
                                hoverOwner = nil; hoverCompat = nil
                                if RemoveTooltip then pcall(RemoveTooltip) end
                                E.OpenInspectWindow("trader", offItem, false, nil, off)
                            end):SetIcon((E.TI and E.TI.CtxIconPath and E.TI.CtxIconPath("inspect", "icon16/magnifier.png")) or "icon16/magnifier.png")
                            m:AddSpacer()
                        end
                        if E.CustomMeshes and E.CustomMeshes.Has and E.CustomMeshes.Has(off.id) then
                            m:AddOption("Осмотреть 3D", function()
                                hoverOwner = nil; hoverCompat = nil
                                if RemoveTooltip then pcall(RemoveTooltip) end
                                E.CustomMeshes.OpenInspect(off.id, off.name or def.name)
                            end):SetIcon("icon16/eye.png")
                            m:AddSpacer()
                        end
                        local actVerb = isBarter and "Обменять" or "Купить"
                        m:AddOption(actVerb .. " в схрон (" .. priceTxt .. ")", function() sendTraderBuy(off.id, "stash") end):SetIcon("icon16/box.png")
                        if prof.backpack and prof.backpack.w > 0 then
                            m:AddOption(actVerb .. " в рюкзак (" .. priceTxt .. ")", function() sendTraderBuy(off.id, "backpack") end):SetIcon("icon16/briefcase.png")
                        end
                        if prof.rig and prof.rig.w > 0 then
                            m:AddOption(actVerb .. " в разгрузку (" .. priceTxt .. ")", function() sendTraderBuy(off.id, "rig") end):SetIcon("icon16/shield.png")
                        end
                        m:AddOption(actVerb .. " в карманы (" .. priceTxt .. ")", function() sendTraderBuy(off.id, "pockets") end):SetIcon("icon16/user.png")
                        m:Open()
                    end
                end
            end
        end

        srch.OnChange = function(s)
            traderSearch = s:GetValue() or ""
            if IsValid(f) and f._savedScroll then f._savedScroll["trader_shop"] = 0 end
            if IsValid(trScroll) and IsValid(trScroll:GetVBar()) then trScroll:GetVBar():SetScroll(0) end
            populateTraderGrid()
        end
        populateTraderGrid()
        return
    end

    -- ─── КОЛОНКА 1: ЭКИПИРОВКА (EFT ~30% экрана) ─────────────────
    local col1W = math.Clamp(math.floor(bw * 0.295), 300, 560)
    buildEquipPanel(body, 0, 0, col1W, bh, false)

    -- ─── КОЛОНКА 2: КАРМАНЫ + РАЗГРУЗКА + РЮКЗАК + ПОДСУМОК ────
    local col2X = col1W + 12
    local col2W = math.max(300, math.min(math.floor(bw * 0.295), math.max(6 * cell + 58, 5 * (cell + 5) + 34)))
    local midScroll = vgui.Create("DScrollPanel", body)
    midScroll:SetPos(col2X, 0)
    midScroll:SetSize(col2W, bh)
    trackScroll("mid", midScroll)
    local midCanvas = vgui.Create("DPanel", midScroll)
    midCanvas:SetSize(col2W - 14, 900)
    midCanvas.Paint = function() end

    local _, h1 = buildGridWidget(midCanvas, 0, 0, "КАРМАНЫ [5–8]", "pockets", prof.pockets, cell, 10)
    local _, h2 = buildGridWidget(midCanvas, 0, h1 + 10, "РАЗГРУЗКА [5–8]", "rig", prof.rig, cell, 24)
    local _, h3 = buildGridWidget(midCanvas, 0, h1 + h2 + 20, "РЮКЗАК", "backpack", prof.backpack, cell, 36)
    local _, h4 = buildGridWidget(midCanvas, 0, h1 + h2 + h3 + 30, "ПОДСУМОК (ЗАЩИЩЁН)", "pouch", prof.pouch, cell, 16)
    midCanvas:SetTall(h1 + h2 + h3 + h4 + 44)

    -- ─── КОЛОНКА 3: СХРОН / ТОРГОВЕЦ / ЛУТ-КОНТЕЙНЕР ───────────
    local col3X = col2X + col2W + 12
    local col3W = bw - col3X
    local rightPanel = vgui.Create("DPanel", body)
    rightPanel:SetPos(col3X, 0)
    rightPanel:SetSize(col3W, bh)
    rightPanel.Paint = function(_, w, h)
        surface.SetDrawColor(10, 12, 11, 212)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(C.gold.r, C.gold.g, C.gold.b, 175)
        surface.DrawRect(0, 0, w, 2)
    end

    if st.container then rightMode = "container"
    elseif not st.inBunker then rightMode = "info"
    elseif rightMode == "container" or rightMode == "info" then rightMode = "stash" end

    if st.inBunker then
        local t1 = vgui.Create("DButton", rightPanel)
        t1:SetPos(8, 6); t1:SetSize(124, 26); t1:SetText("")
        t1.Paint = function(s, w, h)
            local act = (rightMode == "stash")
            surface.SetDrawColor(act and Color(62, 54, 34) or (s:IsHovered() and C.cellLit or C.cell))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and C.gold or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if act then surface.SetDrawColor(C.gold); surface.DrawRect(0, h - 2, w, 2) end
            draw.SimpleText("СХРОН БУНКЕРА", "ZDF_Ext_Tiny", w / 2, h / 2, act and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        t1.DoClick = function() if E.PlayUISound then E.PlayUISound("ui_tab") end; rightMode = "stash"; E.RebuildInventoryUI() end

        local t2 = vgui.Create("DButton", rightPanel)
        t2:SetPos(138, 6); t2:SetSize(112, 26); t2:SetText("")
        t2.Paint = function(s, w, h)
            local act = (rightMode == "trader")
            surface.SetDrawColor(act and Color(62, 54, 34) or (s:IsHovered() and C.cellLit or C.cell))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and C.gold or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if act then surface.SetDrawColor(C.gold); surface.DrawRect(0, h - 2, w, 2) end
            draw.SimpleText("ТОРГОВЕЦ", "ZDF_Ext_Tiny", w / 2, h / 2, act and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        t2.DoClick = function()
            if E.PlayUISound then E.PlayUISound("ui_tab") end
            rightMode = "trader"
            net.Start("ZDF_Ext_TraderReq"); net.SendToServer()
            E.RebuildInventoryUI()
        end

        local t3 = vgui.Create("DButton", rightPanel)
        t3:SetPos(256, 6); t3:SetSize(112, 26); t3:SetText("")
        t3.Paint = function(s, w, h)
            local act = (rightMode == "sell")
            surface.SetDrawColor(act and Color(74, 58, 28) or (s:IsHovered() and C.cellLit or C.cell))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and Color(224, 176, 86) or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if act then surface.SetDrawColor(224, 176, 86); surface.DrawRect(0, h - 2, w, 2) end
            draw.SimpleText("ПРОДАЖА", "ZDF_Ext_Tiny", w / 2, h / 2, act and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        t3.DoClick = function()
            if E.PlayUISound then E.PlayUISound("ui_tab") end
            rightMode = "sell"
            E.RebuildInventoryUI()
        end
    end

    if rightMode == "stash" and st.inBunker then
        local sc = vgui.Create("DScrollPanel", rightPanel)
        sc:SetPos(6, 36); sc:SetSize(col3W - 12, bh - 44)
        trackScroll("stash", sc)
        local scCanvas = vgui.Create("DPanel", sc)
        scCanvas:SetSize(col3W - 22, 800)
        scCanvas.Paint = function() end
        local stashCell = math.min(cell, math.max(36, math.floor((col3W - 38) / math.max(1, prof.stash.w))))
        local _, sh = buildGridWidget(scCanvas, 0, 0, string.format("СХРОН (%d×%d • %d яч.)", prof.stash.w, prof.stash.h, prof.stash.w * prof.stash.h), "stash", prof.stash, stashCell, 64)
        scCanvas:SetTall(sh + 12)
    elseif rightMode == "container" and st.container then
        local sInfo = st.container.search
        local isDone = (not sInfo) or (sInfo.done == true)
        local isScanning = (sInfo and sInfo.scanning and not isDone) and true or false
        local foundN = sInfo and (sInfo.found or 0) or 0
        local totalN = sInfo and (sInfo.total or 0) or 0

        local statusBar = vgui.Create("DPanel", rightPanel)
        statusBar:SetPos(8, 6); statusBar:SetSize(col3W - 144, 26)
        statusBar.Paint = function(_, w, h)
            surface.SetDrawColor(18, 21, 18, 225)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(isDone and Color(78, 118, 88, 180) or Color(190, 160, 92, 200))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if isScanning then
                -- Фаза 1: слоты ещё не раскрыты, идёт скан контейнера
                local meta = E._SearchClientMeta
                local sfrac = (meta and meta.scanDur and meta.scanDur > 0)
                    and math.Clamp((RealTime() - meta.scanStartedReal) / meta.scanDur, 0, 1) or 0
                surface.SetDrawColor(186, 152, 82, 58)
                surface.DrawRect(1, 1, math.floor((w - 2) * sfrac), h - 2)
                local dots = string.rep(".", (math.floor(RealTime() * 3) % 3) + 1)
                draw.SimpleText("ИДЁТ ПОИСК" .. dots, "ZDF_Ext_Tiny", 10, h / 2, Color(242, 216, 148), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText(math.Round(sfrac * 100) .. "%", "ZDF_Ext_Tiny", w - 10, h / 2, Color(214, 196, 150), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            elseif not isDone and totalN > 0 then
                local meta = E._SearchClientMeta
                local frac = (meta and meta.dur and meta.dur > 0)
                    and math.Clamp((RealTime() - meta.startedReal) / meta.dur, 0, 1) or 0
                surface.SetDrawColor(186, 152, 82, 58)
                surface.DrawRect(1, 1, math.floor((w - 2) * frac), h - 2)
                local spin = ({ "-", "\\", "|", "/" })[(math.floor(RealTime() * 8) % 4) + 1]
                draw.SimpleText("НЕ ОБЫСКАНО  " .. spin, "ZDF_Ext_Tiny", 10, h / 2, Color(242, 216, 148), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText(math.Round(frac * 100) .. "%", "ZDF_Ext_Tiny", w - 10, h / 2, Color(214, 196, 150), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            else
                draw.SimpleText("ОБЫСКАНО", "ZDF_Ext_Tiny", 10, h / 2, Color(148, 214, 158), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        end

        local btnAll = vgui.Create("DButton", rightPanel)
        btnAll:SetPos(col3W - 128, 6); btnAll:SetSize(120, 26); btnAll:SetText("")
        local canTakeAny = isDone or foundN > 0
        btnAll.Paint = function(s, w, h)
            local bg = canTakeAny and (s:IsHovered() and Color(68, 138, 90) or Color(55, 118, 76)) or Color(38, 42, 38)
            draw.RoundedBox(4, 0, 0, w, h, bg)
            local txt = isDone and "ВЗЯТЬ ВСЁ" or (foundN > 0 and string.format("ВЗЯТЬ (%d)", foundN) or "ОБЫСК…")
            draw.SimpleText(txt, "ZDF_Ext_Tiny", w / 2, h / 2, canTakeAny and color_white or Color(150, 156, 150), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        btnAll.DoClick = function()
            if not canTakeAny then return end
            sendAction("takeall")
        end
        local sc = vgui.Create("DScrollPanel", rightPanel)
        sc:SetPos(6, 36); sc:SetSize(col3W - 12, bh - 44)
        trackScroll("container", sc)
        if isScanning then
            -- Слоты ещё не известны: контейнер в штриховку, шапка «ДОБЫЧА» + ИДЕТ ПОИСК
            local gw = math.max(1, st.container.grid.w or 1)
            local gh = math.max(1, st.container.grid.h or 1)
            local headH = 28
            local canvas = vgui.Create("DPanel", sc)
            canvas:SetSize(col3W - 22, headH + 8 + gh * cell + 14)
            canvas.Paint = function(_, w, h)
                local gW, gH = gw * cell, gh * cell
                local gy = headH + 8
                -- шапка панели
                surface.SetDrawColor(15, 16, 17, 245)
                surface.DrawRect(0, 0, gW, headH)
                surface.SetDrawColor(58, 61, 62, 230)
                surface.DrawOutlinedRect(0, 0, gW, headH, 1)
                draw.SimpleText(string.upper(st.container.title or "ЛУТ"), "ZDF_EFT_Head", 9, headH / 2,
                    C.goldHi, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                local spin = ({ "-", "\\", "|", "/" })[(math.floor(RealTime() * 8) % 4) + 1]
                draw.SimpleText("ИДЁТ ПОИСК " .. spin, "ZDF_Ext_Tiny", gW - 9, headH / 2,
                    Color(228, 208, 158), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                -- штриховка всей площади контейнера
                zdfDrawSecretFill(0, gy, gW, gH, math.max(11, math.floor(cell * 0.42)))
                -- линии клеток
                surface.SetDrawColor(0, 0, 0, 120)
                for cxi = 1, gw - 1 do
                    surface.DrawLine(cxi * cell, gy, cxi * cell, gy + gH)
                end
                for cyi = 1, gh - 1 do
                    surface.DrawLine(0, gy + cyi * cell, gW, gy + cyi * cell)
                end
                surface.SetDrawColor(74, 77, 78, 220)
                surface.DrawOutlinedRect(0, gy, gW, gH, 1)
            end
        else
            local _, ch = buildGridWidget(sc, 0, 0, st.container.title or "ЛУТ", "container", st.container.grid, cell, 24)
            sc:InvalidateLayout()
        end
    elseif rightMode == "trader" and st.inBunker then
        -- Заголовок ротации завоза + кнопка обновления ассортимента
        local isAdm = IsValid(LocalPlayer()) and LocalPlayer():IsAdmin()
        local rotBtn = vgui.Create("DButton", rightPanel)
        rotBtn:SetPos(col3W - 178, 6); rotBtn:SetSize(170, 26); rotBtn:SetText("")
        rotBtn.Paint = function(s, w, h)
            draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(62, 102, 78) or Color(42, 74, 58))
            local lbl = isAdm and string.format("Завоз #%d • Обновить", traderStockNum) or string.format("Обновить ($%d)", traderRerollCost)
            draw.SimpleText(lbl, "ZDF_Ext_Tiny", w / 2, h / 2, C.green, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        rotBtn.DoClick = function()
            net.Start("ZDF_Ext_TraderRotate"); net.SendToServer()
        end

        local cats = {
            { id = "weapon",   n = "Оружие"  },
            { id = "melee",    n = "Ножи"    },
            { id = "grenade",  n = "Гран."   },
            { id = "mag",        n = "Маг."    },
            { id = "attachment", n = "Обв."    },
            { id = "armor",      n = "Броня"   },
            { id = "rig",      n = "Разгр."  },
            { id = "backpack", n = "Рюкз."   },
            { id = "med",      n = "Мед"     },
            { id = "food",     n = "Еда"     },
            { id = "ammo",     n = "Патроны" },
        }
        local cw = math.floor((col3W - 16) / #cats)
        for i, cat in ipairs(cats) do
            local cb = vgui.Create("DButton", rightPanel)
            cb:SetPos(8 + (i - 1) * cw, 38); cb:SetSize(cw - 2, 24); cb:SetText("")
            cb.Paint = function(_, w, h)
                draw.RoundedBox(3, 0, 0, w, h, traderTab == cat.id and Color(42, 74, 58) or C.cell)
                draw.SimpleText(cat.n, "ZDF_Ext_Tiny", w / 2, h / 2, traderTab == cat.id and C.green or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            cb.DoClick = function() traderTab = cat.id; E.RebuildInventoryUI() end
        end
        local srch = vgui.Create("DTextEntry", rightPanel)
        srch:SetPos(8, 66); srch:SetSize(col3W - 16, 24); srch:SetText(traderSearch)
        srch:SetPlaceholderText("Поиск в завозе #" .. traderStockNum .. " (CS:S / EFT / MW)...")

        local trScroll = vgui.Create("DScrollPanel", rightPanel)
        trScroll:SetPos(8, 96); trScroll:SetSize(col3W - 16, bh - 104)
        trackScroll("trader", trScroll)

        local function populateTraderRows()
            trScroll:Clear()
            local q = string.lower(traderSearch)
            local shown = 0
            for _, off in ipairs(traderCatalog) do
                if off.cat == traderTab and (q == "" or string.find(string.lower(off.name or ""), q, 1, true)) then
                    local def = E.GetDef(off.id)
                    if def then
                        shown = shown + 1
                        local sub = string.format("%d×%d  •  %.2f кг", def.w, def.h, E.GetUnitWeight({ id = off.id, amt = off.amt }))
                        if off.pack and off.pack ~= "" then sub = sub .. "  •  " .. off.pack end
                        if off.cat == "weapon" then
                            if def.isLauncher then
                                local lInfo = (def.cls == "arc9_eft_rshg2" or def.cls == "m9kr_at4") and "однораз." or ("выстр. " .. (def.clipSize or 1))
                                sub = sub .. "  •  Гранатомёт • " .. (def.realCal or "RPG") .. " • " .. lInfo
                            elseif def.realCal then
                                sub = sub .. "  •  " .. def.realCal .. (def.isTube and " • трубч." or (" • маг. " .. (def.clipSize or 0)))
                            elseif def.tierKey and ZDF.BuyTierNames and ZDF.BuyTierNames[def.tierKey] then
                                sub = sub .. "  •  " .. ZDF.BuyTierNames[def.tierKey]
                            end
                        elseif off.cat == "mag" then
                            sub = sub .. string.format("  •  %s  •  ёмк. %d патр. (пустой)", off.cal or def.realCal or "", off.cap or def.magCap or 15)
                        elseif off.cat == "attachment" then
                            sub = sub .. "  •  " .. (off.kind or def.attKindLbl or "Модуль")
                        elseif off.cat == "armor" and def.slot == "helmet" then
                            sub = sub .. string.format("  •  Шлем  •  +%d броня  •  -%d%% гол.", def.armor or 0, math.Round((def.headProtect or 0) * 100))
                        elseif off.cat == "armor" and def.armor then
                            sub = sub .. string.format("  •  +%d броня", def.armor)
                        elseif (off.cat == "rig" or off.cat == "backpack") and def.gridW then
                            sub = sub .. string.format("  •  вместим. %d×%d", def.gridW, def.gridH)
                        elseif off.cat == "grenade" then
                            sub = sub .. "  •  слот [9]"
                        elseif off.cat == "ammo" and def.desc then
                            sub = sub .. "  •  " .. def.desc
                        end
                        local isBarter = istable(off.barter) and #off.barter > 0
                        local barterOk, barterLines = false, nil
                        if isBarter then
                            barterOk, barterLines = true, {}
                            for _, req in ipairs(off.barter) do
                                local have = 0
                                for _, gn in ipairs({ "stash", "backpack", "rig", "pockets", "pouch" }) do
                                    local g = prof and G.GetContainer and G.GetContainer(prof, gn) or nil
                                    if g and g.items then
                                        for _, it in ipairs(g.items) do
                                            if it.id == req.id then have = have + (tonumber(it.amt) or 1) end
                                        end
                                    end
                                end
                                local need = req.amt or 1
                                if have < need then barterOk = false end
                                local rd = E.GetDef(req.id)
                                barterLines[#barterLines + 1] = string.format("• %s: %d/%d%s", rd and rd.name or req.id, have, need, have >= need and " ✓" or "")
                            end
                        end
                        local rowTitle = (off.cat == "mag" and off.forOwned and "★ " or "") .. def.name .. ((off.amt or 1) > 1 and (" x" .. off.amt) or "")
                        local row = trScroll:Add("DButton")
                        row:Dock(TOP); row:DockMargin(0, 0, 0, 5); row:SetTall(64); row:SetText("")
                        if isBarter then
                            row:SetTooltip(def.name .. "\n" .. (def.desc or "") .. "\n\nБАРТЕР:\n" .. table.concat(barterLines, "\n"))
                        elseif def.desc and def.desc ~= "" then
                            row:SetTooltip(def.name .. "\n" .. def.desc)
                        end
                        row.Paint = function(s, w, h)
                            local bg = (off.cat == "mag" and off.forOwned) and (s:IsHovered() and Color(62, 74, 48) or Color(44, 54, 36)) or (s:IsHovered() and C.cellLit or C.cell)
                            draw.RoundedBox(4, 0, 0, w, h, bg)
                            if off.cat == "mag" and off.forOwned then
                                surface.SetDrawColor(235, 195, 95, 180)
                                surface.DrawOutlinedRect(0, 0, w, h, 1)
                            end
                            draw.RoundedBox(3, 4, 4, 72, 56, C.bg)
                            draw.SimpleText(fitText(rowTitle, "ZDF_Ext_Small", w - 190), "ZDF_Ext_Small", 84, 20, (off.cat == "mag" and off.forOwned) and Color(255, 228, 130) or C.pale)
                            draw.SimpleText(fitText(sub, "ZDF_Ext_Tiny", w - 190), "ZDF_Ext_Tiny", 84, 42, C.muted)
                            draw.SimpleText(isBarter and "БАРТЕР" or E.FormatMoney(off.price), "ZDF_Ext_Big", w - 10, h / 2, isBarter and (barterOk and Color(235, 198, 92) or Color(230, 108, 104)) or C.green, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                        end
                        -- Крупная 2D/3D-иконка товара
                        attachItemVisual(row, 4, 4, 72, 56, def, shown <= 28)
                        local offItem = { id = off.id, uid = "tr:" .. off.id }
                        local offKey = "tr:" .. off.id
                        row.PaintOver = function(_, w, h)
                            local matchKind = isCompatMatch(offItem, offKey)
                            if matchKind then
                                local bTxt = (matchKind == "mag" and "✓ МАГАЗИН") or (matchKind == "ammo" and "✓ ПАТРОНЫ") or (matchKind == "weapon" and "✓ ОРУЖИЕ") or "✓ МОДУЛЬ"
                                drawCompatGlow(w, h, bTxt, true, matchKind)
                            elseif hoverOwner == offKey and hoverCompat then
                                surface.SetDrawColor(200, 174, 120, 225)
                                surface.DrawOutlinedRect(0, 0, w, h, 2)
                            end
                        end
                        row.OnCursorEntered = function()
                            setHoverCompat(offKey, offItem)
                        end
                        row.OnCursorExited = function()
                            clearHoverCompat(offKey)
                        end
                        row.DoClick = function()
                            net.Start("ZDF_Ext_TraderBuy")
                                net.WriteString(off.id)
                                net.WriteString("")
                                net.WriteUInt(0, 6)
                                net.WriteUInt(0, 6)
                                net.WriteBool(false)
                                net.WriteUInt(1, 6)
                            net.SendToServer()
                        end
                    end
                end
            end
            if shown == 0 then
                local empty = trScroll:Add("DPanel")
                empty:Dock(TOP); empty:SetTall(44)
                empty.Paint = function(_, w, h)
                    draw.SimpleText("В этом разделе пусто — попробуйте другой фильтр или обновите завоз.", "ZDF_Ext_Small", w / 2, h / 2, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
            end
        end
        srch.OnChange = function(s)
            traderSearch = s:GetValue() or ""
            populateTraderRows()
        end
        populateTraderRows()
    else
        draw.SimpleText("В ВЫЛАЗКЕ", "ZDF_Ext_Big", col3W / 2, bh / 2 - 22, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Схрон и торговец доступны только в бункере.", "ZDF_Ext_Small", col3W / 2, bh / 2 + 4, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Откройте ящик [E] для лутания.", "ZDF_Ext_Small", col3W / 2, bh / 2 + 24, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

function E.OpenInventory(mode)
    if IsValid(invFrame) then
        if mode and mode ~= rightMode then
            rightMode = mode
            E.RebuildInventoryUI()
            return
        end
        invFrame:Close()
        return
    end
    rightMode = mode or (E.ClientState.container and "container" or (E.ClientState.inBunker and "stash" or "info"))
    if E.PlayUISound then E.PlayUISound("ui_open") end
    if rightMode == "trader" then
        net.Start("ZDF_Ext_TraderReq"); net.SendToServer()
    end

    local uiS = ensureEFTFonts()
    local topBarH = math.Round(50 * uiS)
    local fw, fh = ScrW(), ScrH()
    local f = vgui.Create("DFrame")
    invFrame = f
    E.InvFrame = f
    f:SetSize(fw, fh)
    f:SetPos(0, 0)
    f:SetTitle("")
    f:ShowCloseButton(false)
    f:SetDraggable(false)
    f:MakePopup()
    f.Paint = function(_, w, h)
        -- Полноэкранный размытый фон как в настоящем Escape from Tarkov (pp/blurscreen)
        if eftBlurMat and not eftBlurMat:IsError() then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(eftBlurMat)
            for i = 1, 3 do
                eftBlurMat:SetFloat("$blur", i * 2)
                eftBlurMat:Recompute()
                render.UpdateScreenEffectTexture()
                surface.DrawTexturedRect(0, 0, w, h)
            end
        end
        surface.SetDrawColor(6, 8, 9, 198)
        surface.DrawRect(0, 0, w, h)
        -- Верхняя градиентная полоса EFT
        for yy = 0, topBarH - 1 do
            local a = math.Round(175 + 65 * (yy / math.max(1, topBarH)))
            surface.SetDrawColor(8, 10, 9, a)
            surface.DrawRect(0, yy, w, 1)
        end
        surface.SetDrawColor(C.gold)
        surface.DrawRect(0, 0, w, 2)
        surface.SetDrawColor(56, 62, 54, 210)
        surface.DrawRect(0, topBarH, w, 1)
        draw.SimpleText(E.ClientState.inBunker and "ПЕРСОНАЖ  //  СХРОН И ЭКИПИРОВКА" or "ПЕРСОНАЖ  //  ПОЛЕВОЙ ИНВЕНТАРЬ", "ZDF_EFT_Tab", 18, math.floor(topBarH / 2), C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if not E.ClientState.inBunker then
            local endT = GetGlobalFloat("ZDF_RaidEnd", 0)
            local rem = endT > 0 and math.max(0, endT - CurTime()) or -1
            local tStr = rem >= 0 and string.format("%02d:%02d", math.floor(rem / 60), math.floor(rem % 60)) or "∞"
            local pulse = 0.5 + 0.5 * math.sin(CurTime() * 8)
            local tCol = C.goldHi
            local bgT = Color(24, 27, 22, 245)
            local brT = Color(142, 124, 86, 220)
            if rem >= 0 and rem <= 60 then
                tCol = Color(235, math.floor(70 + 45 * pulse), 60)
                bgT = Color(math.floor(62 + 40 * pulse), 16, 16, 245)
                brT = Color(235, 75, 65, 245)
            elseif rem >= 0 and rem <= 120 then
                tCol = Color(235, 132, 72)
                bgT = Color(50, 24, 16, 240)
                brT = Color(224, 120, 68, 230)
            elseif rem >= 0 and rem <= 300 then
                tCol = Color(235, 196, 82)
                bgT = Color(42, 34, 16, 240)
                brT = Color(224, 176, 86, 220)
            end
            local pw, ph = math.Round(230 * uiS), math.Round(30 * uiS)
            local px, py = math.floor((w - pw) / 2), math.floor((topBarH - ph) / 2)
            surface.SetDrawColor(bgT)
            surface.DrawRect(px, py, pw, ph)
            surface.SetDrawColor(brT)
            surface.DrawOutlinedRect(px, py, pw, ph, 1)
            draw.SimpleText("ОСТАЛОСЬ: " .. tStr, "ZDF_EFT_Big", px + pw / 2, py + ph / 2, tCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        local hasTH = E.TM and E.TM.HasHealth and E.TM.HasHealth() or false
        if w >= 1420 then
            draw.SimpleText("[Shift+ЛКМ] Перенос  •  [R] Поворот  •  [ПКМ] Меню  •  [5–8] Быстрый слот", "ZDF_EFT_Badge", hasTH and (w - math.Round(270 * uiS)) or (w - math.Round(135 * uiS)), math.floor(topBarH / 2), C.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
    end
    f.OnClose = function()
        if E.PlayUISound then E.PlayUISound("ui_close") end
        if IsValid(E.CaseWindow) then E.CaseWindow:Close() end
        dragState = nil
        hoverOwner = nil
        hoverCompat = nil
        E.InvFrame = nil
        E._UIBlockAttackUntil = CurTime() + 0.35
        sendAction("close")
    end
    f.OnKeyCodePressed = function(_, key)
        if key == KEY_R and dragState and not dragState.isSlot then
            local d = E.GetDef(dragState.item.id)
            if d and d.w ~= d.h then dragState.rot = not dragState.rot end
        elseif key == KEY_H then
            f:Close()
            timer.Simple(0.05, function() if E.OpenInventory then E.OpenInventory("health") end end)
        elseif key == KEY_X and E.MagPackState and E.MagPackState.active then
            net.Start("ZDF_Ext_MagPackCancel"); net.SendToServer()
        elseif key == KEY_I or key == KEY_F2 or key == KEY_TAB or key == KEY_ESCAPE then
            if key == KEY_F2 then E._lastInvKeyToggle = RealTime() end
            f:Close()
        end
    end
    f.PaintOver = function()
        if E.MagPackState and E.MagPackState.active then
            local pk = E.MagPackState
            local pw, ph = 320, 34
            local px, py = (f:GetWide() - pw) / 2, f:GetTall() - ph - 12
            draw.RoundedBox(6, px, py, pw, ph, Color(14, 16, 13, 248))
            surface.SetDrawColor(235, 175, 85, 240)
            surface.DrawOutlinedRect(px, py, pw, ph, 1)
            local frac = math.Clamp((pk.cur or 0) / math.max(1, pk.max or 1), 0, 1)
            draw.RoundedBox(3, px + 8, py + 20, pw - 16, 9, Color(26, 29, 24))
            draw.RoundedBox(3, px + 8, py + 20, math.floor((pw - 16) * frac), 9, Color(235, 175, 85))
            draw.SimpleText(string.format("ЗАРЯДКА: %s (%s)  %d/%d  •  [X] стоп", pk.magName or "Маг.", pk.cal or "", pk.cur or 0, pk.max or 1),
                "ZDF_Ext_Tiny", px + pw / 2, py + 10, Color(245, 225, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        if dragState then
            if not input.IsMouseDown(MOUSE_LEFT) then dragState = nil; return end
            local d = E.GetDef(dragState.item.id)
            if not d then return end
            local mx, my = gui.MousePos()
            local iw, ih = G.GetDims(dragState.item, dragState.rot)
            local px, py = f:ScreenToLocal(mx, my)
            local isTr = (dragState.from == "trader")
            local curCash = (E.ClientState and E.ClientState.prof and E.ClientState.prof.cash) or 0
            local affordable = (not isTr) or (curCash >= (dragState.offer and dragState.offer.price or 0))
            local gc = affordable and C.green or Color(224, 86, 82)
            local bg = affordable and Color(42, 74, 58, 190) or Color(86, 36, 36, 200)
            local dsz = math.Round(50 * eftScale())
            draw.RoundedBox(4, px - math.floor(dsz / 2), py - math.floor(dsz / 2), iw * dsz, ih * dsz, bg)
            surface.SetDrawColor(gc)
            surface.DrawOutlinedRect(px - math.floor(dsz / 2), py - math.floor(dsz / 2), iw * dsz, ih * dsz, 2)
            draw.SimpleText(d.name, "ZDF_EFT_Item", px - math.floor(dsz / 2) + 6, py - math.floor(dsz / 2) + 6, color_white)
            if isTr and dragState.offer then
                draw.SimpleText(E.FormatMoney(dragState.offer.price or 0), "ZDF_EFT_Badge", px - math.floor(dsz / 2) + 6, py - math.floor(dsz / 2) + 22, affordable and Color(156, 240, 168) or Color(255, 130, 124))
            end
        end
    end

    if E.TM and E.TM.HasHealth and E.TM.HasHealth() then
        local btnHp = vgui.Create("DButton", f)
        local hbw, hbh = math.Round(132 * uiS), math.Round(30 * uiS)
        btnHp:SetPos(fw - math.Round(122 * uiS) - hbw, math.floor((topBarH - hbh) / 2)); btnHp:SetSize(hbw, hbh); btnHp:SetText("")
        btnHp.Paint = function(s, w, h)
            draw.RoundedBox(3, 0, 0, w, h, s:IsHovered() and Color(96, 42, 38) or Color(62, 32, 30))
            surface.SetDrawColor(s:IsHovered() and Color(242, 132, 118) or Color(192, 92, 84))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("[H] ЗДОРОВЬЕ", "ZDF_EFT_Badge", w / 2, h / 2, Color(250, 224, 218), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        btnHp.DoClick = function()
            if E.PlayUISound then E.PlayUISound("ui_tab") end
            f:Close()
            timer.Simple(0.05, function() E.TM.OpenHealthScreen() end)
        end
    end

    local close = vgui.Create("DButton", f)
    local cw, ch = math.Round(104 * uiS), math.Round(32 * uiS)
    close:SetPos(fw - cw - 12, math.floor((topBarH - ch) / 2)); close:SetSize(cw, ch); close:SetText("")
    close.Paint = function(s, w, h)
        draw.SimpleText("НАЗАД", "ZDF_EFT_Back", w / 2, h / 2, s:IsHovered() and color_white or Color(224, 226, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    close.DoClick = function() f:Close() end

    sendAction("ui_open")
    sendAction("sync")
    E.RebuildInventoryUI()
end

-- Полная защита от случайной стрельбы/перезарядки/прицеливания при клике по UI (включая ARC9!)
function E.IsAnyUIOpen()
    if IsValid(invFrame) or IsValid(E.InvFrame) or IsValid(E._InspectFrame) or IsValid(E._RaidFrame) or IsValid(E._ResultFrame) or IsValid(E._ModFrame) then
        return true
    end
    if vgui.CursorVisible() then return true end
    if CurTime() < (E._UIBlockAttackUntil or 0) then return true end
    return false
end

hook.Add("CreateMove", "ZDF_Ext_BlockAttackInUI", function(cmd)
    if E.IsAnyUIOpen() then
        cmd:RemoveKey(IN_ATTACK)
        cmd:RemoveKey(IN_ATTACK2)
        cmd:RemoveKey(IN_RELOAD)
        cmd:RemoveKey(IN_ZOOM)
    end
end)

hook.Add("PlayerBindPress", "ZDF_Ext_BlockAttackBindInUI", function(_, bind, pressed)
    if pressed and E.IsAnyUIOpen() and isstring(bind) then
        local b = string.lower(bind)
        if string.find(b, "+attack", 1, true) or b == "+reload" or b == "+zoom" then
            return true
        end
    end
end)

net.Receive("ZDF_Ext_Sync", function()
    local len = net.ReadUInt(32)
    local comp = net.ReadData(len)
    local json = util.Decompress(comp) or comp
    local data = util.JSONToTable(json)
    if not istable(data) then return end

    -- Отслеживаем прогресс обыска контейнера + вспышку при раскрытии нового предмета
    E._RevealFlash = E._RevealFlash or {}
    local prevHidden = E._PrevHiddenUids or {}
    local nextHidden = {}
    if data.container and data.container.grid and istable(data.container.grid.items) then
        for _, it in ipairs(data.container.grid.items) do
            if it.hidden and it.uid then
                nextHidden[it.uid] = true
            elseif it.uid and prevHidden[it.uid] then
                E._RevealFlash[it.uid] = RealTime() + 0.55
            end
        end
        local sr = data.container.search
        if sr then
            E._SearchClientMeta = {
                activeUid = sr.activeUid or "",
                startedReal = RealTime() - (tonumber(sr.elapsed) or 0),
                dur = tonumber(sr.dur) or 0,
                scanning = sr.scanning and true or false,
                scanStartedReal = RealTime() - (tonumber(sr.elapsed) or 0),
                scanDur = tonumber(sr.dur) or 0,
            }
        else
            E._SearchClientMeta = nil
        end
    else
        E._SearchClientMeta = nil
    end
    E._PrevHiddenUids = nextHidden

    E.ClientState = data
    if IsValid(invFrame) then
        E.RebuildInventoryUI()
    end
    if E.RefreshCaseWindow then
        E.RefreshCaseWindow()
    end
    if E.RefreshModMenuIfOpen then
        E.RefreshModMenuIfOpen()
    end
end)

net.Receive("ZDF_Ext_OpenInv", function()
    local isCont = net.ReadBool()
    if isCont then
        rightMode = "container"
        if IsValid(invFrame) then E.RebuildInventoryUI() else E.OpenInventory("container") end
    else
        -- Не дублируем переключение, если клиентский Think только что обработал F2/I
        if (RealTime() - (E._lastInvKeyToggle or -10)) < 0.25 then return end
        E.OpenInventory()
    end
end)

net.Receive("ZDF_Ext_TraderList", function()
    local len = net.ReadUInt(32)
    local comp = net.ReadData(len)
    local json = util.Decompress(comp) or comp
    local data = util.JSONToTable(json) or {}
    if istable(data.items) then
        traderCatalog = data.items
        traderStockNum = tonumber(data.stockNum) or 1
        traderRerollCost = tonumber(data.rerollCost) or 150
    else
        traderCatalog = data
    end
    E.TraderData = {
        items = traderCatalog,
        stockNum = traderStockNum,
        rerollCost = traderRerollCost,
    }
    if IsValid(invFrame) and rightMode == "trader" then
        E.RebuildInventoryUI()
    end
end)

concommand.Add("zdf_inventory", function() E.OpenInventory() end)
concommand.Add("zdf_trader_menu", function() E.OpenInventory("trader") end)

concommand.Add("zdf_mag_debug", function()
    local st = E.ClientState
    local prof = st and st.prof
    if not prof then print("[ZDF] No profile"); return end
    for _, gn in ipairs({ "pockets", "rig", "backpack", "stash" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef(it.id)
                if d and d.cat == "mag" then
                    local ok, meshes = pcall(util.GetModelMeshes, d.model or "", 0, 0)
                    local sx, sy, sz = -1, -1, -1
                    if ok and istable(meshes) and #meshes > 0 then
                        local b1, b2 = getGearTightBounds(d.model, nil, Vector(), Vector(), 0.25, "mag")
                        local s = b2 - b1
                        sx, sy, sz = s.x, s.y, s.z
                    end
                    local ce = ClientsideModel(d.model or "", RENDERGROUP_OTHER)
                    local mbs, b0name, b0ang = "nil", "none", "none"
                    if IsValid(ce) then
                        ce:SetupBones()
                        local bm1, bm2 = ce:GetModelBounds()
                        if bm1 and bm2 then
                            local ms = bm2 - bm1
                            mbs = string.format("(%.2f, %.2f, %.2f)", ms.x, ms.y, ms.z)
                        end
                        if (ce:GetBoneCount() or 0) > 0 then
                            b0name = tostring(ce:GetBoneName(0))
                            local bm = ce:GetBoneMatrix(0)
                            if bm then b0ang = tostring(bm:GetAngles()) end
                        end
                        ce:Remove()
                    end
                    print(string.format("[ZDF MAG] %s (%s) rot=%s mb=%s tight=(%.2f, %.2f, %.2f) bone0=%s(%s) mdl=%s",
                        gn, it.id, tostring(it.rot), mbs, sx, sy, sz, b0name, b0ang, tostring(d.model)))
                end
            end
        end
    end
end)

concommand.Add("zdf_icons_audit", function()
    local bad, okCnt = {}, 0
    local keys = {}
    for k in pairs(E.Items or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local def = E.Items[k]
        local mdl = def and def.model or ""
        if def and (not def.icon or def.icon == "") then
            local exists = (mdl ~= "" and file.Exists(mdl, "GAME"))
            local hasMesh, msStr = false, "-"
            if exists and util.GetModelMeshes then
                local ok, meshes = pcall(util.GetModelMeshes, mdl, 0, 0)
                if ok and istable(meshes) and #meshes > 0 then
                    local tag = (def.slot == "headset" or def.slot == "nvg" or def.slot == "facecover") and "head"
                        or (string.find(string.lower(mdl), "models/eft_modular/gear/", 1, true) and "eft" or "std")
                    local mmin, mmax = getGearTightBounds(mdl, nil, Vector(-1,-1,-1), Vector(1,1,1), 0.1, tag)
                    if mmin and mmax and (mmax - mmin):LengthSqr() > 0.25 then
                        local sz = mmax - mmin
                        hasMesh = true
                        msStr = string.format("%.1f×%.1f×%.1f", sz.x, sz.y, sz.z)
                        if math.max(sz.x, sz.y, sz.z) > 65 then
                            bad[#bad + 1] = string.format("BIG %s (%s) %s", k, msStr, mdl)
                        end
                    end
                end
            end
            if not exists then
                bad[#bad + 1] = string.format("MISSING %s %s", k, mdl)
            elseif not hasMesh then
                bad[#bad + 1] = string.format("NOMESH %s %s", k, mdl)
            else
                okCnt = okCnt + 1
            end
        end
    end
    print(string.format("[ZDF_AUDIT] OK=%d PROBLEMATIC=%d", okCnt, #bad))
    for _, line in ipairs(bad) do print("  " .. line) end
end)

-- Edge-detected input.IsKeyDown в Think вместо клиентского PlayerButtonDown:
-- в Garry's Mod Singleplayer хук PlayerButtonDown на клиенте не вызывается!
local invKeyDownI, invKeyDownF2, invKeyDownX = false, false, false
hook.Remove("PlayerButtonDown", "ZDF_Ext_OpenInvKey")
hook.Add("Think", "ZDF_Ext_OpenInvKeyThink", function()
    local downI = input.IsKeyDown(KEY_I)
    local downF2 = input.IsKeyDown(KEY_F2)
    local downX = input.IsKeyDown(KEY_X)
    local pressI = downI and not invKeyDownI
    local pressF2 = downF2 and not invKeyDownF2
    local pressX = downX and not invKeyDownX
    invKeyDownI, invKeyDownF2, invKeyDownX = downI, downF2, downX

    if not (pressI or pressF2 or pressX) then return end
    local ply = LocalPlayer()
    if not IsValid(ply)
       or gui.IsGameUIVisible()
       or vgui.CursorVisible()
       or ply:IsTyping()
       or IsValid(vgui.GetKeyboardFocus()) then
        return
    end
    if pressI or pressF2 then
        E._lastInvKeyToggle = RealTime()
        E.OpenInventory()
    elseif pressX and E.MagPackState and E.MagPackState.active then
        net.Start("ZDF_Ext_MagPackCancel"); net.SendToServer()
    end
end)
