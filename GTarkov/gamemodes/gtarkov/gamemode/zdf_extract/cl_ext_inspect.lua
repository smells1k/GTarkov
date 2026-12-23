-- ============================================================================
-- ZDF Extract — Окно «Сведения» (Inspect Window) в стиле Escape from Tarkov
-- Использует смонтированные спрайты materials/tarkov_inventory/inspect/*.png
-- и pat_stripes.png / pat_stripes_bar.png (Workshop 3857451387) с аккуратным
-- процедурным fallback, если аддон отключён.
-- ============================================================================
if SERVER then return end

ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid
local A = E.Atts

-- Шрифты окна «Сведения» (Bender из Tarkov Inventory, fallback Roboto)
local function inspFont()
    if E.TI and E.TI.FontName then return E.TI.FontName() end
    return "Roboto"
end

local fontsReady = false
local function ensureFonts()
    if fontsReady then return end
    fontsReady = true
    local fn = inspFont()
    surface.CreateFont("ZDF_Insp_Title", { font = fn, size = 16, weight = 700, extended = true })
    surface.CreateFont("ZDF_Insp_Sub",   { font = fn, size = 12, weight = 500, extended = true })
    surface.CreateFont("ZDF_Insp_Btn",   { font = fn, size = 11, weight = 700, extended = true })
    surface.CreateFont("ZDF_Insp_Stat",  { font = fn, size = 12, weight = 600, extended = true })
    surface.CreateFont("ZDF_Insp_Val",   { font = fn, size = 12, weight = 700, extended = true })
    surface.CreateFont("ZDF_Insp_Tiny",  { font = fn, size = 10, weight = 600, extended = true })
    surface.CreateFont("ZDF_Insp_Desc",  { font = fn, size = 12, weight = 400, extended = true })
    surface.CreateFont("ZDF_Insp_Mast",  { font = fn, size = 14, weight = 800, extended = true })
end

-- Кэш материалов EFT inspect
local matCache = {}
local function getMat(relPath, flags)
    local key = relPath .. "|" .. tostring(flags or "")
    if matCache[key] ~= nil then
        return matCache[key] ~= false and matCache[key] or nil
    end
    local full = "materials/" .. relPath
    if file and file.Exists and file.Exists(full, "GAME") then
        local m = Material(relPath, flags or "smooth")
        if m and not m:IsError() then
            matCache[key] = m
            return m
        end
    end
    matCache[key] = false
    return nil
end

local function inspIcon(name)
    return getMat("tarkov_inventory/inspect/" .. name .. ".png", "smooth")
end

-- Избранное (сохраняется локально в DATA)
local FAV_FILE = "zdf_extract_favorites.txt"
local favorites = nil
local function loadFavorites()
    if favorites then return favorites end
    favorites = {}
    if file and file.Exists and file.Exists(FAV_FILE, "DATA") then
        local raw = file.Read(FAV_FILE, "DATA")
        local tbl = raw and util.JSONToTable(raw)
        if istable(tbl) then favorites = tbl end
    end
    return favorites
end
local function toggleFavorite(id)
    local fav = loadFavorites()
    if fav[id] then fav[id] = nil else fav[id] = true end
    if file and file.Write then
        file.Write(FAV_FILE, util.TableToJSON(fav, false) or "{}")
    end
    return fav[id] == true
end
local function isFavorite(id)
    return loadFavorites()[id] == true
end

-- Палитра 1-в-1 под скриншоты Tarkov
local COL = {
    bg          = Color(12, 14, 13, 250),
    titleBg     = Color(18, 20, 19, 255),
    subBg       = Color(11, 13, 12, 255),
    previewBg   = Color(10, 11, 10, 255),
    btnBarBg    = Color(22, 24, 22, 255),
    btn         = Color(34, 37, 35, 255),
    btnHover    = Color(50, 54, 51, 255),
    btnBorder   = Color(66, 70, 67, 255),
    btnFavOn    = Color(30, 62, 82, 255),
    btnFavOnHov = Color(40, 82, 108, 255),
    btnFavBrd   = Color(68, 132, 174, 255),
    rowBg       = Color(17, 19, 18, 255),
    rowBorder   = Color(36, 39, 37, 255),
    barTrack    = Color(11, 12, 12, 255),
    barFill     = Color(78, 108, 124, 255),
    barWhite    = Color(188, 192, 190, 255),
    barGold     = Color(176, 136, 48, 255),
    barRed      = Color(156, 48, 44, 220),
    barGreen    = Color(66, 148, 86, 220),
    slotBg      = Color(22, 25, 23, 255),
    slotHov     = Color(36, 41, 37, 255),
    slotBrd     = Color(58, 62, 59, 255),
    slotLabelBg = Color(12, 13, 12, 210),
    border      = Color(58, 61, 59, 255),
    closeBg     = Color(122, 28, 28, 255),
    closeHov    = Color(168, 38, 36, 255),
    text        = Color(224, 226, 220, 255),
    textMuted   = Color(138, 142, 136, 255),
    textDim     = Color(102, 106, 100, 255),
    textDesc    = Color(186, 190, 184, 255),
    gold        = Color(214, 168, 52, 255),
    red         = Color(224, 78, 72, 255),
    green       = Color(118, 214, 142, 255),
}

local function fitText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local lo, hi = 1, #txt
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        if surface.GetTextSize(string.sub(txt, 1, mid) .. "…") <= maxW then lo = mid else hi = mid - 1 end
    end
    return string.sub(txt, 1, math.max(1, lo)) .. "…"
end

-- Диагональная штриховка фона превью (как в EFT)
local function drawDiagonalStripes(x, y, w, h, colBg, colLine, spacing, matRel)
    surface.SetDrawColor(colBg)
    surface.DrawRect(x, y, w, h)
    local m = matRel and getMat(matRel, "noclamp smooth") or nil
    if m then
        surface.SetMaterial(m)
        surface.SetDrawColor(255, 255, 255, 225)
        local tw = math.max(8, m:Width() or 32)
        local th = math.max(8, m:Height() or 32)
        surface.DrawTexturedRectUV(x, y, w, h, 0, 0, w / tw, h / th)
        return
    end
    surface.SetDrawColor(colLine)
    local step = spacing or 12
    local ox = -h
    while ox < w do
        surface.DrawLine(x + ox, y + h, x + ox + h, y)
        ox = ox + step
    end
end

-- Иконка слева в строке стата
local function drawStatIcon(name, x, y, sz, col)
    local m = inspIcon(name)
    if m then
        surface.SetMaterial(m)
        surface.SetDrawColor(col or Color(220, 224, 218, 255))
        surface.DrawTexturedRect(x, y, sz, sz)
        return
    end
    surface.SetDrawColor(col or Color(150, 156, 150, 220))
    surface.DrawOutlinedRect(x + 2, y + 2, sz - 4, sz - 4, 1)
    surface.DrawRect(x + 5, y + 5, sz - 10, sz - 10)
end

-- Хлебные крошки категории (Оружие > Штурмовые винтовки, Снаряжение > Рюкзаки и т.д.)
local function getBreadcrumb(def)
    if not def then return "Предмет" end
    local cat = def.cat or ""
    if cat == "weapon" then
        if def.isGrenade then return "Оружие > Гранаты" end
        if def.isLauncher then return "Оружие > Гранатомёты" end
        local tk = def.tierKey or ""
        local sub = ({
            pistol  = "Пистолеты",
            smg     = "Пистолеты-пулемёты",
            shotgun = "Дробовики",
            rifle   = "Штурмовые винтовки",
            sniper  = "Снайперские винтовки",
            mg      = "Пулемёты",
            melee   = "Холодное оружие",
            nade    = "Взрывчатка",
            utility = "Спецсредства",
        })[tk] or "Стрелковое оружие"
        return "Оружие > " .. sub
    elseif cat == "backpack" then return "Снаряжение > Рюкзаки"
    elseif cat == "rig" then return "Снаряжение > Разгрузки"
    elseif cat == "pouch" then return "Снаряжение > Защищённые контейнеры"
    elseif cat == "case" then return "Снаряжение > Контейнеры и кейсы"
    elseif cat == "armor" then
        if def.slot == "helmet" then return "Снаряжение > Шлемы" end
        if def.slot == "facecover" then return "Снаряжение > Маски и забрала" end
        return "Снаряжение > Бронежилеты"
    elseif cat == "gear" then
        if def.slot == "headset" then return "Снаряжение > Наушники" end
        if def.slot == "nvg" then return "Снаряжение > ПНВ / Тепловизоры" end
        if def.slot == "eyewear" then return "Снаряжение > Очки" end
        return "Снаряжение > Экипировка"
    elseif cat == "med" then return "Медицина > Медикаменты"
    elseif cat == "food" then return def.isDrink and "Провизия > Напитки" or "Провизия > Еда"
    elseif cat == "ammo" then return def.isSpeedloader and "Инструменты > Спидлоадеры" or "Боеприпасы > Патроны"
    elseif cat == "mag" then return "Оружейные модули > Магазины"
    elseif cat == "attachment" then return "Оружейные модули > " .. (def.attKindLbl or "Модули")
    elseif cat == "loot" then return "Бартерные предметы > Ценности"
    end
    return "Предмет"
end

-- Короткий лейбл слота оружия (как в EFT: РУКЗАТВ., КРЕПЛ., ПРИКЛАД, ПАТРОННИК)
local function shortSlotLabel(s)
    local raw = string.upper(tostring(s.label or s.cat or "МОД"))
    local map = {
        { "пистолет", "РУКЗАТВ." },
        { "рукоят",   "РУК." },
        { "приклад",  "ПРИКЛАД" },
        { "цевь",     "ЦЕВЬЁ" },
        { "ствол",    "СТВОЛ" },
        { "глуш",     "ГЛУШ." },
        { "дульн",    "ДУЛЬН." },
        { "прицел",   "ПРИЦЕЛ" },
        { "оптик",    "ОПТИКА" },
        { "крепл",    "КРЕПЛ." },
        { "ласточк",  "КРЕПЛ." },
        { "тактич",   "ТАКТ." },
        { "фонар",    "ТАКТ." },
        { "газов",    "ГАЗ.БЛОК" },
        { "затвор",   "ЗАТВОР" },
        { "ресивер",  "КОРОБКА" },
        { "крышк",    "КРЫШКА" },
        { "мушк",     "МУШКА" },
        { "целик",    "ЦЕЛИК" },
        { "подствол", "ПОДСТВОЛ" },
        { "магазин",  "МАГАЗИН" },
        { "заряд",    "РУКЗАТВ." },
    }
    local low = string.lower(raw)
    for _, kv in ipairs(map) do
        if string.find(low, kv[1], 1, true) then return kv[2] end
    end
    return fitText(raw, "ZDF_Insp_Tiny", 52)
end

-- Извлечение реалистичных характеристик оружия из SWEP (ARC9 EFT / MW Base / CS:S / HL2) + моды
local function computeWeaponStats(def, item)
    local cls = def.cls or E.WeaponClassOf(def.id) or ""
    local sw = (weapons and weapons.Get and cls ~= "") and (weapons.Get(cls) or weapons.GetStored(cls)) or nil
    local tk = def.tierKey or "rifle"

    -- Базовые правдоподобные значения по классу, если SWEP не объявляет поле напрямую
    local baseDefaults = {
        pistol  = { ergo = 72, moa = 8.5, sight = 200, rv = 260, rh = 240, vel = 335, rpm = 420, eff = 50,  modes = "Одиночный" },
        smg     = { ergo = 64, moa = 4.8, sight = 300, rv = 110, rh = 240, vel = 410, rpm = 800, eff = 120, modes = "Одиночный, Автомат." },
        shotgun = { ergo = 46, moa = 14.0, sight = 100, rv = 290, rh = 380, vel = 415, rpm = 140, eff = 50,  modes = "Одиночный" },
        rifle   = { ergo = 48, moa = 2.2, sight = 500, rv = 95,  rh = 265, vel = 830, rpm = 650, eff = 450, modes = "Одиночный, Автомат." },
        sniper  = { ergo = 36, moa = 0.85, sight = 1000, rv = 170, rh = 320, vel = 885, rpm = 60, eff = 800, modes = "Одиночный" },
        mg      = { ergo = 28, moa = 3.2, sight = 800, rv = 145, rh = 340, vel = 820, rpm = 700, eff = 600, modes = "Автомат." },
        nade    = { ergo = 32, moa = 12.0, sight = 200, rv = 220, rh = 280, vel = 120, rpm = 30, eff = 150, modes = "Одиночный" },
    }
    local bd = baseDefaults[tk] or baseDefaults.rifle

    local ergo = (sw and tonumber(sw.Ergonomics)) or bd.ergo
    local rpm = bd.rpm
    if sw then
        if tonumber(sw.RPM) and tonumber(sw.RPM) > 0 then
            rpm = math.Round(tonumber(sw.RPM))
        elseif sw.Primary and tonumber(sw.Primary.RPM) and tonumber(sw.Primary.RPM) > 0 then
            rpm = math.Round(tonumber(sw.Primary.RPM))
        elseif sw.Primary and tonumber(sw.Primary.Delay) and tonumber(sw.Primary.Delay) > 0 then
            rpm = math.Round(60 / tonumber(sw.Primary.Delay))
        end
    end

    local moa = bd.moa
    if sw and tonumber(sw.Spread) then
        local sp = tonumber(sw.Spread)
        if sp > 0 then moa = math.Clamp(sp * 3437.7, 0.45, 25.0) end
    elseif sw and sw.Primary and tonumber(sw.Primary.Spread) then
        local sp = tonumber(sw.Primary.Spread)
        if sp > 0 then moa = math.Clamp(sp * 600, 0.45, 25.0) end
    end

    local rv = bd.rv
    local rh = bd.rh
    if sw then
        local rBase = tonumber(sw.Recoil)
        local rUp = tonumber(sw.RecoilUp)
        local rSide = tonumber(sw.RecoilSide)
        if rBase and rBase > 0 then
            rv = math.Clamp(math.Round((rUp or rBase) * (tk == "pistol" and 115 or 72)), 35, 520)
            rh = math.Clamp(math.Round((rSide or rBase * 1.45) * 165), 80, 620)
        elseif sw.Primary and tonumber(sw.Primary.Recoil) and tonumber(sw.Primary.Recoil) > 0 then
            local pr = tonumber(sw.Primary.Recoil)
            rv = math.Clamp(math.Round(pr * 75), 35, 520)
            rh = math.Clamp(math.Round(pr * 185), 80, 620)
        end
    end

    local vel = bd.vel
    if sw and tonumber(sw.PhysBulletMuzzleVelocity) and tonumber(sw.PhysBulletMuzzleVelocity) > 0 then
        -- ARC9 хранит в HU/s (1m ≈ 39.37 HU) или уже в м/с в части портов
        local rawV = tonumber(sw.PhysBulletMuzzleVelocity)
        vel = (rawV > 2000) and math.Round(rawV * 0.0254) or math.Round(rawV)
        vel = math.Clamp(vel, 90, 1250)
    end

    local sight = bd.sight
    if sw and tonumber(sw.RangeMax) and tonumber(sw.RangeMax) > 0 then
        local rMax = tonumber(sw.RangeMax)
        sight = (rMax > 1500) and math.Round(rMax * 0.0254 / 50) * 50 or math.Round(rMax / 50) * 50
        sight = math.Clamp(sight, 50, 1500)
    end

    local modes = bd.modes
    if sw and istable(sw.Firemodes) and #sw.Firemodes > 0 then
        local mSet = {}
        local mOut = {}
        for _, fm in ipairs(sw.Firemodes) do
            local m = istable(fm) and fm.Mode or nil
            local lbl = (m == 1 and "Одиночный") or (m == -1 and "Автомат.") or (m and m > 1 and ("Очередь (" .. m .. ")")) or nil
            if lbl and not mSet[lbl] then mSet[lbl] = true; mOut[#mOut + 1] = lbl end
        end
        if #mOut > 0 then modes = table.concat(mOut, ", ") end
    elseif string.find(string.lower(cls), "aps", 1, true) or string.find(string.lower(cls), "apb", 1, true) or string.find(string.lower(cls), "glock18", 1, true) then
        modes = "Одиночный, Автомат."
    end

    -- Учитываем установленные моды (эргономика из E.SPT_ATTS + лёгкий учёт веса/модификаторов)
    local ergoDelta = 0
    local recoilDelta = 0
    local modCount = 0
    if istable(item and item.atts) then
        for _, attId in pairs(item.atts) do
            if isstring(attId) and attId ~= "" then
                modCount = modCount + 1
                local al = string.gsub(string.lower(attId), "^att_[a-z0-9]+:", "")
                local sptA = E.SPT_ATTS and E.SPT_ATTS[al]
                if istable(sptA) and tonumber(sptA[7]) then
                    ergoDelta = ergoDelta + tonumber(sptA[7])
                end
                if string.find(al, "silenc", 1, true) or string.find(al, "pbs", 1, true) or string.find(al, "supp", 1, true) then
                    recoilDelta = recoilDelta - 10
                elseif string.find(al, "dtk", 1, true) or string.find(al, "brake", 1, true) or string.find(al, "comp", 1, true) then
                    recoilDelta = recoilDelta - 8
                elseif string.find(al, "fg_", 1, true) or string.find(al, "foregrip", 1, true) or string.find(al, "grip", 1, true) then
                    recoilDelta = recoilDelta - 4
                end
            end
        end
    end

    ergo = math.Clamp(math.Round(ergo + ergoDelta), 1, 100)
    rv = math.Clamp(math.Round(rv + recoilDelta), 25, 600)
    rh = math.Clamp(math.Round(rh + recoilDelta * 1.6), 60, 750)
    local eff = math.Clamp(math.Round(sight * 0.65 / 50) * 50, 50, 1000)
    if tk == "pistol" then eff = 50 elseif tk == "shotgun" then eff = 50 end

    return {
        durability = math.Clamp(math.Round(tonumber(item and item.durability) or 100), 0, 100),
        ergo = ergo, ergoDelta = ergoDelta,
        moa = moa,
        sight = sight,
        rv = rv, rh = rh, recoilDelta = recoilDelta,
        vel = vel,
        rpm = rpm,
        modes = modes,
        caliber = def.realCal or def.caliberName or (def.ammoName ~= "" and def.ammoName) or "—",
        eff = eff,
        modCount = modCount,
    }
end

-- Управление множественными окнами «Сведения» (как в EFT)
E.InspectWindows = E.InspectWindows or {}
local openCount = 0

local function drawStatRow(parent, y, w, h, iconName, label, valueText, frac, barColor, deltaFrac, deltaColor)
    local row = vgui.Create("DPanel", parent)
    row:SetPos(0, y); row:SetSize(w, h)
    row.Paint = function(_, rw, rh)
        surface.SetDrawColor(COL.rowBg)
        surface.DrawRect(0, 0, rw, rh)
        surface.SetDrawColor(COL.rowBorder)
        surface.DrawOutlinedRect(0, 0, rw, rh, 1)

        -- Левая ячейка с иконкой
        drawStatIcon(iconName, 6, math.floor((rh - 16) / 2), 16, Color(210, 214, 206, 240))

        local barX = 28
        local barW = rw - barX - 2
        if frac ~= nil then
            -- Полоса прогресса с паттерном pat_stripes_bar.png
            drawDiagonalStripes(barX, 2, barW, rh - 4, COL.barTrack, Color(28, 32, 30, 255), 8, "tarkov_inventory/pat_stripes_bar.png")
            local f = math.Clamp(frac, 0, 1)
            local fw = math.floor(barW * f)
            if fw > 0 then
                surface.SetDrawColor(barColor or COL.barFill)
                surface.DrawRect(barX, 2, fw, rh - 4)
                -- Светлый правый кантик на конце шкалы (фирменная деталь Tarkov!)
                surface.SetDrawColor(210, 232, 240, 120)
                surface.DrawRect(barX + fw - 1, 2, 1, rh - 4)
            end
            if deltaFrac and math.abs(deltaFrac) > 0.005 then
                local dfw = math.max(3, math.floor(barW * math.abs(deltaFrac)))
                local dx = deltaFrac > 0 and math.min(barX + barW - dfw, barX + fw) or math.max(barX, barX + fw - dfw)
                surface.SetDrawColor(deltaColor or (deltaFrac > 0 and COL.barGreen or COL.barRed))
                surface.DrawRect(dx, 2, dfw, rh - 4)
            end
        end

        draw.SimpleText(label, "ZDF_Insp_Stat", 32, rh / 2, COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(valueText, "ZDF_Insp_Val", rw - 8, rh / 2, COL.text, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end
    return row
end

local function drawMiniStatCell(parent, x, y, w, h, iconName, label, valueText, valCol)
    local cell = vgui.Create("DPanel", parent)
    cell:SetPos(x, y); cell:SetSize(w, h)
    cell.Paint = function(_, cw, ch)
        surface.SetDrawColor(COL.rowBg)
        surface.DrawRect(0, 0, cw, ch)
        surface.SetDrawColor(COL.rowBorder)
        surface.DrawOutlinedRect(0, 0, cw, ch, 1)
        drawStatIcon(iconName, 6, math.floor((ch - 14) / 2), 14, Color(200, 204, 198, 240))
        draw.SimpleText(label, "ZDF_Insp_Tiny", 24, ch / 2, COL.textMuted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(fitText(valueText, "ZDF_Insp_Stat", math.max(40, cw - 118)), "ZDF_Insp_Stat", cw - 8, ch / 2, valCol or COL.text, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end
    return cell
end

local function makeEftActionButton(parent, x, y, w, h, label, iconName, opts, onClick)
    opts = opts or {}
    local btn = vgui.Create("DButton", parent)
    btn:SetPos(x, y); btn:SetSize(w, h); btn:SetText("")
    btn.Paint = function(s, bw, bh)
        local bg = opts.active and (s:IsHovered() and COL.btnFavOnHov or COL.btnFavOn)
            or (s:IsHovered() and COL.btnHover or COL.btn)
        surface.SetDrawColor(bg)
        surface.DrawRect(0, 0, bw, bh)
        surface.SetDrawColor(opts.active and COL.btnFavBrd or COL.btnBorder)
        surface.DrawOutlinedRect(0, 0, bw, bh, 1)
        surface.SetFont("ZDF_Insp_Btn")
        local tw = surface.GetTextSize(label)
        local totalW = (iconName and 18 or 0) + tw
        local sx = math.floor((bw - totalW) / 2)
        if iconName then
            drawStatIcon(iconName, sx, math.floor((bh - 13) / 2), 13, opts.active and Color(225, 245, 255) or COL.text)
            sx = sx + 18
        end
        draw.SimpleText(label, "ZDF_Insp_Btn", sx, bh / 2, opts.active and Color(235, 248, 255) or COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    btn.DoClick = function()
        if E.PlayUISound then E.PlayUISound("ui_click") end
        if onClick then onClick() end
    end
    return btn
end

local LOC_RU = {
    pockets = "карманы", rig = "разгрузка", backpack = "рюкзак",
    pouch = "подсумок", stash = "схрон",
}

local function getInspectHost()
    if IsValid(E.EFTScreen) then return E.EFTScreen end
    if IsValid(E.InvFrame) then return E.InvFrame end
    return nil
end

local function findItemInProf(prof, fromName, uid, isSlot, slotId)
    if not prof then return nil end
    if isSlot and slotId and prof.equip then
        return prof.equip[slotId]
    end
    local g = prof[fromName]
    if g and g.items then
        for _, it in ipairs(g.items) do
            if it.uid == uid then return it end
        end
    end
    return nil
end

function E.CloseAllInspectWindows()
    for k, win in pairs(E.InspectWindows or {}) do
        if IsValid(win) then win:Remove() end
        E.InspectWindows[k] = nil
    end
    if IsValid(E._UseAmountModal) then
        E._UseAmountModal:Remove()
        E._UseAmountModal = nil
    end
end

-- EFT-окно выбора порции использования провизии (как «ИСПОЛЬЗОВАТЬ» в Escape from Tarkov)
function E.OpenUseAmountModal(fromName, item, def, onConfirm)
    ensureFonts()
    if not item or not def then return nil end
    local mx = math.max(1, math.floor(tonumber(def.medMax) or 1))
    local curMax = math.Clamp(math.ceil(tonumber(item.medRes) or mx), 1, mx)
    if curMax <= 1 then
        if onConfirm then onConfirm(curMax)
        else
            net.Start("ZDF_Ext_Action")
                net.WriteString("use")
                net.WriteString(fromName or "")
                net.WriteString(item.uid or "")
                net.WriteString("")
                net.WriteUInt(curMax, 16)
            net.SendToServer()
        end
        return nil
    end

    if IsValid(E._UseAmountModal) then
        E._UseAmountModal:Remove()
        E._UseAmountModal = nil
    end

    local fw, fh = math.min(440, ScrW() - 24), 182
    local host = getInspectHost()
    local f
    if IsValid(host) then
        f = vgui.Create("DFrame", host)
        f:SetPos(math.floor((host:GetWide() - fw) * 0.5), math.floor((host:GetTall() - fh) * 0.5))
        f:SetZPos(280)
    else
        f = vgui.Create("DFrame")
        f:Center()
        f:MakePopup()
    end
    E._UseAmountModal = f
    f:SetSize(fw, fh)
    f:SetTitle("")
    f:ShowCloseButton(false)
    f:SetDraggable(true)
    f:SetDeleteOnClose(true)
    f:MoveToFront()
    f.OnRemove = function(s)
        if E._UseAmountModal == s then E._UseAmountModal = nil end
    end

    local val = curMax
    local dragging = false
    local entryRef = nil
    local bandX, bandY, bandW, bandH = 18, 56, fw - 36, 42
    local trackX, trackW = bandX + 18, bandW - 108
    local trackY = bandY + 19

    local function setVal(n, skipText)
        val = math.Clamp(math.Round(tonumber(n) or curMax), 1, curMax)
        if not skipText and IsValid(entryRef) and not entryRef:HasFocus() then
            entryRef:SetText(tostring(val))
        elseif not skipText and IsValid(entryRef) then
            entryRef:SetText(tostring(val))
            entryRef:SetCaretPos(#tostring(val))
        end
    end

    local function confirmUse()
        local chosen = math.Clamp(math.Round(tonumber(IsValid(entryRef) and entryRef:GetValue() or val) or val), 1, curMax)
        if E.PlayUISound then E.PlayUISound("ui_click") end
        if IsValid(f) then f:Close() end
        if onConfirm then
            onConfirm(chosen)
        else
            net.Start("ZDF_Ext_Action")
                net.WriteString("use")
                net.WriteString(fromName or "")
                net.WriteString(item.uid or "")
                net.WriteString("")
                net.WriteUInt(chosen, 16)
            net.SendToServer()
        end
    end

    f.Paint = function(_, w, h)
        -- Основной фон и рамка в стиле окна «ИСПОЛЬЗОВАТЬ» EFT
        surface.SetDrawColor(5, 6, 7, 252)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(72, 76, 78, 255)
        surface.DrawOutlinedRect(0, 0, w, h, 1)

        -- Шапка
        surface.SetDrawColor(22, 24, 25, 255)
        surface.DrawRect(1, 1, w - 2, 26)
        surface.SetDrawColor(48, 52, 52, 255)
        surface.DrawRect(1, 27, w - 2, 1)
        local hdr = def.isDrink and "ИСПОЛЬЗОВАТЬ  •  ВЫПИТЬ" or "ИСПОЛЬЗОВАТЬ"
        draw.SimpleText(hdr, "ZDF_Insp_Title", 12, 14, Color(224, 226, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- Тёмная полоса под слайдер и поле числа
        surface.SetDrawColor(19, 20, 20, 255)
        surface.DrawRect(bandX, bandY, bandW, bandH)
        surface.SetDrawColor(36, 38, 38, 255)
        surface.DrawOutlinedRect(bandX, bandY, bandW, bandH, 1)

        -- Точечная дорожка как в EFT
        local frac = (curMax > 1) and ((val - 1) / (curMax - 1)) or 1
        local dotStep = 5
        local dotCount = math.max(10, math.floor(trackW / dotStep))
        local activeX = trackX + math.floor(trackW * frac)
        for i = 0, dotCount do
            local dx = trackX + math.floor((i / dotCount) * trackW)
            local on = (dx <= activeX + 1)
            surface.SetDrawColor(on and Color(242, 242, 238) or Color(86, 90, 90))
            surface.DrawRect(dx, trackY, 2, 2)
        end

        -- Бегунок-шеврон «^» прямо под точкой
        local tx = math.Clamp(activeX - 9, trackX - 6, trackX + trackW - 12)
        local ty = trackY + 6
        surface.SetDrawColor(48, 50, 50, 255)
        surface.DrawRect(tx, ty, 18, 16)
        surface.SetDrawColor(78, 82, 82, 255)
        surface.DrawOutlinedRect(tx, ty, 18, 16, 1)
        draw.SimpleText("^", "ZDF_Insp_Title", tx + 9, ty + 9, Color(235, 236, 232), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        -- Компактная строка предпросмотра пропорций
        local ratio = val / mx
        local parts = { tostring(def.name or "") .. string.format(" (%d/%d)", val, mx) }
        local dh = math.Round((def.hunger or 0) * ratio)
        local dw = math.Round((def.water or 0) * ratio)
        if dh ~= 0 then parts[#parts + 1] = string.format("Еда %+d", dh) end
        if dw ~= 0 then parts[#parts + 1] = string.format("Вода %+d", dw) end
        local left = math.max(0, curMax - val)
        parts[#parts + 1] = string.format("Останется %d/%d", left, mx)
        draw.SimpleText(table.concat(parts, "  •  "), "ZDF_Insp_Tiny", w * 0.5, bandY + bandH + 18, Color(148, 152, 148), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local function updateFromMouse()
        local cx = f:CursorPos()
        local frac = math.Clamp((cx - trackX) / math.max(1, trackW), 0, 1)
        setVal(1 + frac * (curMax - 1))
    end

    local origDown = f.OnMousePressed
    f.OnMousePressed = function(s, mc)
        if mc == MOUSE_LEFT then
            local cx, cy = s:CursorPos()
            if cx >= bandX and cx <= trackX + trackW + 10 and cy >= bandY and cy <= bandY + bandH then
                dragging = true
                s:MouseCapture(true)
                updateFromMouse()
                return
            end
        end
        if origDown then origDown(s, mc) end
    end
    f.OnCursorMoved = function(s)
        if dragging then updateFromMouse() end
    end
    f.OnMouseReleased = function(s)
        if dragging then
            dragging = false
            s:MouseCapture(false)
        end
    end
    f.OnMouseWheeled = function(_, delta)
        local step = input.IsKeyDown(KEY_LSHIFT) and 10 or 1
        setVal(val + (delta > 0 and step or -step))
        return true
    end
    f.OnKeyCodePressed = function(_, code)
        if code == KEY_ESCAPE then
            f:Close()
        elseif code == KEY_ENTER or code == KEY_PAD_ENTER then
            confirmUse()
        end
    end

    -- Кнопка закрытия «×» (тёмно-красная как в EFT)
    local bClose = vgui.Create("DButton", f)
    bClose:SetPos(fw - 26, 2); bClose:SetSize(24, 23); bClose:SetText("")
    bClose.Paint = function(s, w, h)
        surface.SetDrawColor(s:IsHovered() and Color(138, 36, 36) or Color(86, 24, 24))
        surface.DrawRect(0, 0, w, h)
        draw.SimpleText("×", "ZDF_Insp_Title", w * 0.5, h * 0.5 - 1, Color(240, 232, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    bClose.DoClick = function()
        if E.PlayUISound then E.PlayUISound("ui_close") end
        f:Close()
    end

    -- Правое поле ввода точного числа
    local numBg = vgui.Create("DPanel", f)
    numBg:SetPos(bandX + bandW - 76, bandY + 8); numBg:SetSize(66, 26)
    numBg.Paint = function(_, w, h)
        surface.SetDrawColor(4, 5, 5, 255)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(IsValid(entryRef) and entryRef:HasFocus() and Color(180, 154, 100) or Color(44, 46, 46))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    local entry = vgui.Create("DTextEntry", numBg)
    entryRef = entry
    entry:SetPos(2, 2); entry:SetSize(62, 22)
    entry:SetFont("ZDF_Insp_Title")
    entry:SetTextColor(Color(226, 228, 222))
    entry:SetCursorColor(Color(226, 228, 222))
    entry:SetDrawBackground(false)
    entry:SetNumeric(true)
    entry:SetUpdateOnType(true)
    entry:SetText(tostring(curMax))
    entry.OnValueChange = function(_, txt)
        local n = tonumber(txt)
        if n then
            val = math.Clamp(math.Round(n), 1, curMax)
        end
    end
    entry.OnEnter = function() confirmUse() end
    entry.OnKeyCodeTyped = function(s, code)
        if code == KEY_ESCAPE then
            f:Close()
            return true
        elseif code == KEY_ENTER or code == KEY_PAD_ENTER then
            confirmUse()
            return true
        end
        return false
    end

    -- Кнопка «ПРИНЯТЬ»
    local bOk = vgui.Create("DButton", f)
    bOk:SetPos(fw - 166, fh - 40); bOk:SetSize(148, 26); bOk:SetText("")
    bOk.Paint = function(s, w, h)
        surface.SetDrawColor(s:IsHovered() and Color(56, 62, 60) or Color(30, 32, 33))
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(s:IsHovered() and Color(128, 134, 130) or Color(76, 80, 80))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("ПРИНЯТЬ", "ZDF_Insp_Btn", w * 0.5, h * 0.5, Color(230, 232, 226), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    bOk.DoClick = confirmUse

    if E.PlayUISound then E.PlayUISound("ui_open") end
    return f
end

-- Главная функция открытия окна «Сведения» (строго внутри окна инвентаря!)
-- offer опционален (передаётся при просмотре товара у торговца / на барахолке)
function E.OpenInspectWindow(fromName, item, isSlot, slotId, offer, _optPos)
    ensureFonts()
    if not item or not item.id then return end
    local def = E.GetDef(item.id)
    if not def then return end

    local host = getInspectHost()
    if not IsValid(host) then return nil end
    local hostW, hostH = host:GetWide(), host:GetTall()
    if hostW < 200 or hostH < 200 then return nil end

    local key = tostring(item.uid or item.id)
    if IsValid(E.InspectWindows[key]) then
        if not _optPos then
            E.InspectWindows[key]:SetZPos(120)
            E.InspectWindows[key]:MoveToFront()
            return E.InspectWindows[key]
        end
        E.InspectWindows[key]:Remove()
        E.InspectWindows[key] = nil
    end

    local isWep = (def.cat == "weapon" and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility")
    local isCont = (def.cat == "backpack" or def.cat == "rig" or def.cat == "case" or def.cat == "pouch")
    local isArmor = (def.cat == "armor")
    local isFood = (def.cat == "food")
    local isMed = (def.cat == "med")
    local isAmmo = (def.cat == "ammo")
    local isMag = (def.cat == "mag")
    local isAtt = (def.cat == "attachment")

    local fw = math.min(hostW - 16, isWep and 590 or 540)
    local previewH = math.min(math.floor(hostH * 0.28), isWep and 215 or 185)
    local maxH = math.min(hostH - 20, isWep and 780 or 560)

    -- Создаём EFT-окно ДОЧЕРНИМ к окну инвентаря (не вылезает наружу и закрывается вместе с ним!)
    local f = vgui.Create("DFrame", host)
    f:SetTitle("")
    f:ShowCloseButton(false)
    f:SetDraggable(true)
    f:SetSizable(false)
    f:SetDeleteOnClose(true)
    f:SetSize(fw, maxH)
    local px, py
    if istable(_optPos) then
        px, py = _optPos[1], _optPos[2]
    else
        openCount = (openCount + 1) % 6
        px = math.floor((hostW - fw) * 0.5) + (openCount - 2) * 28
        py = math.floor((hostH - maxH) * 0.5) + (openCount - 2) * 20
    end
    f:SetPos(
        math.Clamp(px, 6, math.max(6, hostW - fw - 6)),
        math.Clamp(py, 6, math.max(6, hostH - maxH - 6))
    )
    f:SetZPos(120)
    f:MoveToFront()
    E.InspectWindows[key] = f

    local origMouse = f.OnMousePressed
    f.OnMousePressed = function(self, mc)
        self:SetZPos(120)
        self:MoveToFront()
        if origMouse then return origMouse(self, mc) end
    end

    -- Жёсткое удержание внутри границ инвентаря при перетаскивании
    local origThink = f.Think
    f.Think = function(self)
        if origThink then origThink(self) end
        local p = self:GetParent()
        if not IsValid(p) then self:Remove(); return end
        local pw, ph = p:GetWide(), p:GetTall()
        local cx, cy = self:GetPos()
        local cw, ch = self:GetWide(), self:GetTall()
        local nx = math.Clamp(cx, 6, math.max(6, pw - cw - 6))
        local ny = math.Clamp(cy, 6, math.max(6, ph - ch - 6))
        if nx ~= cx or ny ~= cy then self:SetPos(nx, ny) end
    end

    local function scheduleRefresh()
        if not IsValid(f) then return end
        local ox, oy = f:GetPos()
        timer.Simple(0.18, function()
            if not IsValid(getInspectHost()) then return end
            local prof = E.ClientState and E.ClientState.prof
            local updated = findItemInProf(prof, fromName, item.uid, isSlot, slotId)
            if updated then
                if IsValid(f) then f:Remove() end
                E.OpenInspectWindow(fromName, updated, isSlot, slotId, offer, { ox, oy })
            end
        end)
    end

    f.OnRemove = function()
        if E.InspectWindows[key] == f then E.InspectWindows[key] = nil end
    end
    f.Paint = function(_, w, h)
        draw.RoundedBox(0, 0, 0, w, h, COL.bg)
        -- Верхний бар заголовка
        surface.SetDrawColor(COL.titleBg)
        surface.DrawRect(0, 0, w, 28)
        drawStatIcon("search", 8, 7, 14, Color(205, 208, 200))
        draw.SimpleText(fitText(def.name, "ZDF_Insp_Title", w - 62), "ZDF_Insp_Title", 28, 14, COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        -- Подзаголовок: хлебные крошки + вес
        surface.SetDrawColor(COL.subBg)
        surface.DrawRect(0, 28, w, 22)
        draw.SimpleText(getBreadcrumb(def), "ZDF_Insp_Sub", 10, 39, COL.textMuted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local wt = E.GetUnitWeight and E.GetUnitWeight(item) or (def.weight or 0)
        local wtStr = string.format("%.3f кг", wt)
        surface.SetFont("ZDF_Insp_Val")
        local wtw = surface.GetTextSize(wtStr)
        drawStatIcon("weight", w - wtw - 26, 32, 13, Color(210, 214, 206))
        draw.SimpleText(wtStr, "ZDF_Insp_Val", w - 8, 39, COL.text, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        -- Внешняя рамка окна
        surface.SetDrawColor(COL.border)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(38, 41, 39, 255)
        surface.DrawLine(0, 28, w, 28)
    end

    -- Красная кнопка закрытия [X] в углу (как в EFT)
    local btnClose = vgui.Create("DButton", f)
    btnClose:SetPos(fw - 28, 1); btnClose:SetSize(27, 26); btnClose:SetText("")
    btnClose.Paint = function(s, bw, bh)
        surface.SetDrawColor(s:IsHovered() and COL.closeHov or COL.closeBg)
        surface.DrawRect(0, 0, bw, bh)
        local cm = inspIcon("close")
        if cm then
            surface.SetMaterial(cm)
            surface.SetDrawColor(255, 240, 240)
            surface.DrawTexturedRect(math.floor((bw - 12) / 2), math.floor((bh - 12) / 2), 12, 12)
        else
            draw.SimpleText("×", "ZDF_Insp_Title", bw / 2, bh / 2 - 1, Color(255, 240, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
    btnClose.DoClick = function()
        if E.PlayUISound then E.PlayUISound("ui_close") end
        f:Close()
    end

    -- Область превью с диагональной штриховкой
    local prevPnl = vgui.Create("DPanel", f)
    prevPnl:SetPos(1, 50); prevPnl:SetSize(fw - 2, previewH)
    local iconMat = E.GetIconMaterial and E.GetIconMaterial(def) or nil
    prevPnl.Paint = function(_, w, h)
        drawDiagonalStripes(0, 0, w, h, COL.previewBg, Color(22, 24, 23, 255), 14, "tarkov_inventory/pat_stripes.png")
        -- Тонкая виньетка снизу-слева для оружия (как оранжево-золотое свечение под 01 в EFT)
        if isWep then
            for i = 0, 50 do
                local a = math.floor((1 - i / 50) * 34)
                surface.SetDrawColor(196, 134, 34, a)
                surface.DrawLine(0, h - 1 - i, 120 - i * 1.4, h - 1)
            end
        end
        if iconMat then
            local mw = math.max(1, iconMat:Width() or 256)
            local mh = math.max(1, iconMat:Height() or 128)
            local maxDW = w * (isWep and 0.90 or 0.72)
            local maxDH = h * (isWep and 0.80 or 0.82)
            local scale = math.min(maxDW / mw, maxDH / mh)
            local dw, dh = math.floor(mw * scale), math.floor(mh * scale)
            surface.SetMaterial(iconMat)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(math.floor((w - dw) / 2), math.floor((h - dh) / 2), dw, dh)
        end
        if isWep then
            -- Значок владения 01 слева снизу (как в EFT)
            drawStatIcon("skill", 8, h - 24, 16, COL.gold)
            draw.SimpleText("01", "ZDF_Insp_Mast", 26, h - 16, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        surface.SetDrawColor(42, 45, 43, 255)
        surface.DrawLine(0, h - 1, w, h - 1)
    end

    -- Если нет 2D PNG — показываем интерактивный 3D-рендер модели
    if not iconMat and def.model and def.model ~= "" and (not file or not file.Exists or file.Exists(def.model, "GAME")) then
        local mp = vgui.Create("DModelPanel", prevPnl)
        mp:SetPos(8, 6); mp:SetSize(fw - 18, previewH - 12)
        mp:SetModel(def.model)
        mp.LayoutEntity = function(_, ent)
            if IsValid(ent) then ent:SetAngles(Angle(0, (RealTime() * 14) % 360, 0)) end
        end
        local ent = mp:GetEntity()
        if IsValid(ent) then
            local lo, hi = ent:GetModelBounds()
            local sz = hi - lo
            local ctr = (lo + hi) * 0.5
            local d = math.max(sz.x, sz.y, sz.z, 8) * 1.95
            mp:SetLookAt(ctr)
            mp:SetCamPos(ctr + Vector(d * 0.72, d * 0.68, d * 0.20))
            mp:SetFOV(36)
        end
    end

    -- Полоса кнопок действий (2 ряда, как в скриншотах EFT)
    local acts = {}
    local isTrader = (fromName == "trader" or offer ~= nil)
    if isWep and not isTrader and fromName ~= "container" and A and A.IsModdableWeapon and A.IsModdableWeapon(item.id) and E.OpenModMenu then
        acts[#acts + 1] = { label = "СБОРКА", icon = "durability", fn = function() E.OpenModMenu(fromName, item, isSlot, slotId) end }
    end
    if not isTrader and isCont and not isSlot and E.IsOpenableContainer and E.IsOpenableContainer(item.id) and E.OpenCaseWindow and fromName ~= "container" then
        acts[#acts + 1] = { label = "ОТКРЫТЬ", icon = "container", fn = function() f:Close(); E.OpenCaseWindow(item.uid) end }
    end
    if not isTrader and (isFood or isMed) and not isSlot and fromName ~= "container" then
        acts[#acts + 1] = { label = "ИСПОЛЬЗОВАТЬ", icon = "usetime", fn = function()
            local foodPoolMax = (isFood and def.medMax and def.medMax > 1) and math.ceil(tonumber(item.medRes) or def.medMax) or 0
            if foodPoolMax > 1 and E.OpenUseAmountModal then
                E.OpenUseAmountModal(fromName, item, def)
            else
                net.Start("ZDF_Ext_Action")
                    net.WriteString("use")
                    net.WriteString(fromName or "")
                    net.WriteString(item.uid or "")
                    net.WriteString("")
                    net.WriteUInt(0, 16)
                net.SendToServer()
            end
        end }
    end
    acts[#acts + 1] = { label = "ПОИСК ПО ПРЕДМЕТУ", icon = "search", fn = function()
        if E.OpenTraderSearch then
            E.OpenTraderSearch(def.name)
        elseif E.Notify then
            E.Notify(LocalPlayer(), "Поиск доступен в бункере у торговца", "info")
        end
    end }
    if isWep or isAmmo or isMag then
        local q = def.realCal or def.caliberName or def.name
        acts[#acts + 1] = { label = "ФИЛЬТР ПО СВЯЗ.", icon = "caliber", fn = function()
            if E.OpenTraderSearch then E.OpenTraderSearch(q) end
        end }
    end
    if E.CustomMeshes and E.CustomMeshes.Has and E.CustomMeshes.Has(item.id) then
        acts[#acts + 1] = { label = "ОСМОТРЕТЬ 3D", icon = "info", fn = function() E.CustomMeshes.OpenInspect(item.id, def.name) end }
    end
    acts[#acts + 1] = { label = "В ИЗБРАННОЕ", isFav = true }

    local perRow = 3
    local rowsCnt = math.ceil(#acts / perRow)
    local btnBarY = 50 + previewH
    local btnBarH = rowsCnt * 26 + (rowsCnt - 1) * 4 + 12

    local btnBar = vgui.Create("DPanel", f)
    btnBar:SetPos(1, btnBarY); btnBar:SetSize(fw - 2, btnBarH)
    btnBar.Paint = function(_, w, h)
        surface.SetDrawColor(COL.btnBarBg)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(46, 49, 47, 255)
        surface.DrawLine(0, h - 1, w, h - 1)
    end
    local btnGap = 6
    local btnW = math.floor((fw - 2 - 20 - btnGap * (perRow - 1)) / perRow)
    for i, act in ipairs(acts) do
        local r = math.floor((i - 1) / perRow)
        local c = (i - 1) % perRow
        local bx = 10 + c * (btnW + btnGap)
        local by = 6 + r * 30
        if act.isFav then
            local favBtn
            favBtn = makeEftActionButton(btnBar, bx, by, btnW, 24, isFavorite(item.id) and "В ИЗБРАННОМ" or "В ИЗБРАННОЕ", nil, { active = isFavorite(item.id) }, function()
                local nowFav = toggleFavorite(item.id)
                favBtn:Remove()
                -- Перерисовываем кнопку проще через переоткрытие/обновление флага
                f:Close()
                E.OpenInspectWindow(fromName, item, isSlot, slotId, offer)
                if nowFav then surface.PlaySound("buttons/button14.wav") end
            end)
        else
            makeEftActionButton(btnBar, bx, by, btnW, 24, act.label, act.icon, nil, act.fn)
        end
    end

    -- Прокручиваемая область характеристик + слотов + описания
    local bodyY = btnBarY + btnBarH + 4
    local scroll = vgui.Create("DScrollPanel", f)
    scroll:SetPos(8, bodyY)
    scroll:SetSize(fw - 16, maxH - bodyY - 8)
    local vbar = scroll:GetVBar()
    if IsValid(vbar) then
        vbar:SetWide(6)
        vbar.Paint = function(_, w, h) draw.RoundedBox(0, 0, 0, w, h, Color(20, 22, 21)) end
        vbar.btnGrip.Paint = function(_, w, h) draw.RoundedBox(0, 0, 0, w, h, Color(78, 82, 78)) end
        vbar.btnUp.Paint = function() end
        vbar.btnDown.Paint = function() end
    end

    local contentW = fw - 26
    local curY = 2
    local rowH = 22
    local rowGap = 2

    if isWep then
        local st = computeWeaponStats(def, item)
        drawStatRow(scroll, curY, contentW, rowH, "durability", "ТЕХНИЧЕСКОЕ СОСТОЯНИЕ", string.format("%d/100 (100)", st.durability), st.durability / 100, COL.barWhite)
        curY = curY + rowH + rowGap
        drawStatRow(scroll, curY, contentW, rowH, "skill", "ВЛАДЕНИЕ ОРУЖИЕМ (01)", "0/100", 0, COL.barGold)
        curY = curY + rowH + rowGap
        local eDeltaF = st.ergoDelta ~= 0 and (st.ergoDelta / 100) or nil
        drawStatRow(scroll, curY, contentW, rowH, "ergonomics", "ЭРГОНОМИКА", tostring(st.ergo), st.ergo / 100, COL.barFill, eDeltaF)
        curY = curY + rowH + rowGap
        local moaFrac = math.Clamp(1 - (st.moa / 16), 0.08, 0.96)
        drawStatRow(scroll, curY, contentW, rowH, "accuracy", "ТОЧНОСТЬ", string.format("%.2f MOA", st.moa), moaFrac, COL.barFill)
        curY = curY + rowH + rowGap
        drawStatRow(scroll, curY, contentW, rowH, "distance", "ПРИЦЕЛЬНАЯ ДАЛЬНОСТЬ", tostring(st.sight), math.Clamp(st.sight / 1200, 0.1, 1.0), Color(52, 66, 74, 180))
        curY = curY + rowH + rowGap
        local rDeltaF = st.recoilDelta ~= 0 and (st.recoilDelta / 500) or nil
        drawStatRow(scroll, curY, contentW, rowH, "recoilup", "ВЕРТИКАЛЬНАЯ ОТДАЧА", tostring(st.rv), math.Clamp(st.rv / 500, 0.06, 1.0), Color(102, 114, 120, 220), rDeltaF, COL.barGreen)
        curY = curY + rowH + rowGap
        drawStatRow(scroll, curY, contentW, rowH, "recoilback", "ГОРИЗОНТАЛЬНАЯ ОТДАЧА", tostring(st.rh), math.Clamp(st.rh / 700, 0.06, 1.0), Color(102, 114, 120, 220), rDeltaF and (rDeltaF * 1.4) or nil, COL.barGreen)
        curY = curY + rowH + rowGap
        drawStatRow(scroll, curY, contentW, rowH, "velocity", "НАЧАЛЬНАЯ СКОРОСТЬ", string.format("%d м/с", st.vel), math.Clamp(st.vel / 1050, 0.1, 1.0), COL.barFill)
        curY = curY + rowH + 6

        -- Сетка 2×2: режимы / скорострельность / калибр / эффективная дальность
        local hw = math.floor((contentW - 4) / 2)
        drawMiniStatCell(scroll, 0, curY, hw, 24, "firetype", "РЕЖИМ(Ы) ОГНЯ", st.modes)
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "firerate", "СКОРОСТРЕЛЬНОСТЬ", string.format("%d выс/мин", st.rpm))
        curY = curY + 26
        drawMiniStatCell(scroll, 0, curY, hw, 24, "caliber", "КАЛИБР", st.caliber)
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "distance", "ЭФФЕКТИВНАЯ ДАЛЬНОСТЬ", string.format("%d метров", st.eff))
        curY = curY + 32

        -- Полоса слотов модулей (как в скриншотах АК-74 / АКС-74УБ / АПС!)
        local cls = def.cls or E.WeaponClassOf(def.id) or ""
        local slots = (A and A.GetWeaponSlots) and A.GetWeaponSlots(cls, item.atts) or {}
        local slotCards = {}
        for _, sl in ipairs(slots) do
            slotCards[#slotCards + 1] = {
                label = shortSlotLabel(sl),
                attId = sl.installed or nil,
                defaultId = sl.defaultId or nil,
                slotPath = sl.path or "",
                slotObj = sl,
                baseType = sl.baseType or "arc9",
                isMag = false,
                isChamber = false,
            }
        end
        -- Добавляем магазин и патронник (честное разделение EFT: 7/7 в магазине + 1 в патроннике, а не 8/7!)
        local totalAmmoCur = math.floor(tonumber(item.clipAmmo) or 0)
        local chamberAmmo = (totalAmmoCur > 0) and 1 or 0
        local magCapReal = math.max(1, tonumber(item.magCap) or tonumber(def.clipSize) or 30)
        local magOnlyCur = (def.isTube and totalAmmoCur) or (item.magRemoved and 0) or math.max(0, totalAmmoCur - chamberAmmo)
        if not def.isTube then
            local magIconDef = nil
            if not item.magRemoved then
                if item.magItemId and E.GetDef then magIconDef = E.GetDef(item.magItemId) end
                if not magIconDef and E.GetMagDef then magIconDef = E.GetMagDef(cls) end
            end
            slotCards[#slotCards + 1] = {
                label = "МАГАЗИН",
                isMag = true,
                magRemoved = item.magRemoved and true or false,
                ammoCur = magOnlyCur,
                ammoMax = magCapReal,
                iconDef = magIconDef,
            }
        end
        local boxIdCh = (E.CALIBER_TO_BOX and st.caliber) and E.CALIBER_TO_BOX[st.caliber] or nil
        local chamberIconDef = nil
        if chamberAmmo > 0 and boxIdCh and E.GetDef then
            local bDef = E.GetDef(boxIdCh)
            if bDef and bDef.roundIcon then
                chamberIconDef = { icon = bDef.roundIcon }
            else
                chamberIconDef = bDef
            end
        end
        slotCards[#slotCards + 1] = {
            label = "ПАТРОННИК",
            isChamber = true,
            chamberLoaded = (chamberAmmo > 0),
            caliber = st.caliber,
            iconDef = chamberIconDef,
        }

        local cardSz = 56
        local cardGap = 4
        local colsPerRow = math.max(1, math.floor((contentW + cardGap) / (cardSz + cardGap)))
        local maxSlotShow = math.min(#slotCards, 24)
        for i = 1, maxSlotShow do
            local sc = slotCards[i]
            local rr = math.floor((i - 1) / colsPerRow)
            local cc = (i - 1) % colsPerRow
            local sx = cc * (cardSz + cardGap)
            local sy = curY + rr * (cardSz + cardGap)

            local cBtn = vgui.Create("DButton", scroll)
            cBtn:SetPos(sx, sy); cBtn:SetSize(cardSz, cardSz); cBtn:SetText("")
            local attItemId = sc.attId and ("att_" .. (sc.baseType or "arc9") .. ":" .. sc.attId) or nil
            local attDef = (attItemId and E.GetDef) and E.GetDef(attItemId) or nil
            local attMat = (attDef and E.GetIconMaterial and E.GetIconMaterial(attDef))
                or (sc.iconDef and E.GetIconMaterial and E.GetIconMaterial(sc.iconDef))
                or nil
            if attDef then
                cBtn:SetTooltip(attDef.name or sc.attId)
            elseif sc.isMag then
                if sc.magRemoved then
                    cBtn:SetTooltip("Магазин снят — клик, чтобы вставить")
                else
                    cBtn:SetTooltip(string.format("Магазин: %d/%d", sc.ammoCur or 0, sc.ammoMax or 30))
                end
            elseif sc.isChamber then
                if sc.chamberLoaded then
                    cBtn:SetTooltip("Патронник: 1 патр. (" .. st.caliber .. ") — клик: разрядить")
                else
                    cBtn:SetTooltip("Патронник (" .. st.caliber .. "): пусто — клик: дослать 1 патр.")
                end
            else
                cBtn:SetTooltip(sc.label .. " (пусто — клик для сборки)")
            end
            cBtn.Paint = function(s, bw, bh)
                surface.SetDrawColor(s:IsHovered() and COL.slotHov or COL.slotBg)
                surface.DrawRect(0, 0, bw, bh)
                if attMat then
                    local mw = math.max(1, attMat:Width() or 64)
                    local mh = math.max(1, attMat:Height() or 64)
                    local scf = math.min((bw - 8) / mw, (bh - 18) / mh)
                    local dw, dh = math.floor(mw * scf), math.floor(mh * scf)
                    surface.SetMaterial(attMat)
                    surface.SetDrawColor(255, 255, 255, 245)
                    surface.DrawTexturedRect(math.floor((bw - dw) / 2), 14 + math.floor((bh - 18 - dh) / 2), dw, dh)
                elseif sc.isChamber then
                    drawStatIcon("caliber", math.floor((bw - 24) / 2), 20, 24, sc.chamberLoaded and Color(235, 198, 108, 245) or Color(128, 134, 128, 140))
                elseif sc.isMag then
                    drawStatIcon("magsize", math.floor((bw - 24) / 2), 20, 24, sc.magRemoved and Color(110, 96, 92, 120) or Color(148, 154, 148, 180))
                else
                    drawStatIcon("durability", math.floor((bw - 20) / 2), 22, 20, Color(96, 102, 98, 120))
                end
                -- Верхняя плашка подписи слота
                surface.SetDrawColor(COL.slotLabelBg)
                surface.DrawRect(1, 1, bw - 2, 13)
                draw.SimpleText(sc.label, "ZDF_Insp_Tiny", bw / 2, 7, Color(196, 200, 194, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                -- Счётчик патронов для магазина и патронника
                if sc.isMag then
                    if sc.magRemoved then
                        draw.SimpleText("НЕТ", "ZDF_Insp_Tiny", bw - 3, bh - 6, Color(230, 102, 92), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    else
                        draw.SimpleText(string.format("%d/%d", sc.ammoCur or 0, sc.ammoMax or 30), "ZDF_Insp_Tiny", bw - 3, bh - 6, COL.text, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    end
                elseif sc.isChamber and sc.chamberLoaded then
                    draw.SimpleText("1/1", "ZDF_Insp_Tiny", bw - 3, bh - 6, Color(238, 206, 118), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                end
                local brdCol = COL.slotBrd
                if s:IsHovered() then
                    brdCol = COL.gold
                elseif sc.isChamber and sc.chamberLoaded then
                    brdCol = Color(206, 174, 96, 220)
                elseif sc.isMag and sc.magRemoved then
                    brdCol = Color(192, 84, 78, 190)
                elseif sc.attId and sc.attId ~= "" and sc.attId ~= sc.defaultId then
                    brdCol = Color(118, 152, 104, 210)
                end
                surface.SetDrawColor(brdCol)
                surface.DrawOutlinedRect(0, 0, bw, bh, 1)
            end
            cBtn.DoClick = function()
                if isTrader or fromName == "container" then return end
                local prof = E.ClientState and E.ClientState.prof
                local inB = E.ClientState and E.ClientState.inBunker
                local searchOrder = inB and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }

                -- Магазин: быстрая замена прямо из «Сведения»
                if sc.isMag then
                    local dm = DermaMenu()
                    if isSlot and slotId then
                        local foundMag = false
                        for _, gn in ipairs(searchOrder) do
                            local g = prof and prof[gn]
                            if g and g.items then
                                for _, cand in ipairs(g.items) do
                                    local cd = E.GetDef and E.GetDef(cand.id)
                                    if cd and cd.cat == "mag" then
                                        local okM = (E.AreMagsCompatible and E.AreMagsCompatible(cand.id, cls))
                                            or (E.MakeMagItemId and E.MakeMagItemId(cls) == cand.id)
                                        if okM then
                                            foundMag = true
                                            local curA = math.floor(tonumber(cand.magAmmo) or 0)
                                            local capA = math.max(1, tonumber(cand.magCap) or tonumber(cd.magCap) or 15)
                                            dm:AddOption(string.format("Вставить: %s (%d/%d) [%s]", cd.name or cand.id, curA, capA, LOC_RU[gn] or gn), function()
                                                net.Start("ZDF_Ext_MagInsertReq")
                                                    net.WriteString(gn); net.WriteString(cand.uid); net.WriteString(slotId)
                                                net.SendToServer()
                                                scheduleRefresh()
                                            end):SetIcon("icon16/add.png")
                                        end
                                    end
                                end
                            end
                        end
                        if not foundMag then
                            dm:AddOption("(нет подходящих магазинов в наличии)", function() end)
                        end
                    else
                        dm:AddOption("(экипируйте оружие для замены магазина)", function() end)
                    end
                    dm:Open()
                    return
                end

                if sc.isChamber then
                    local dm = DermaMenu()
                    local function sendCh(act)
                        net.Start("ZDF_Ext_ChamberReq")
                            net.WriteString(isSlot and "equip" or fromName)
                            net.WriteString(isSlot and tostring(slotId or "") or tostring(item.uid or ""))
                            net.WriteBool(isSlot and true or false)
                            net.WriteString(tostring(slotId or ""))
                            net.WriteString(act)
                        net.SendToServer()
                        scheduleRefresh()
                    end
                    if sc.chamberLoaded then
                        dm:AddOption("Разрядить патронник (+1 " .. tostring(sc.caliber or "") .. ")", function() sendCh("unload") end):SetIcon("icon16/arrow_out.png")
                    else
                        dm:AddOption("Дослать 1 патрон (" .. tostring(sc.caliber or "") .. ")", function() sendCh("load") end):SetIcon("icon16/add.png")
                    end
                    dm:Open()
                    return
                end
                if not (A and A.IsModdableWeapon and A.IsModdableWeapon(item.id) and sc.slotObj) then return end

                -- Модификация слота оружия прямо из окна «Сведения»!
                local dm = DermaMenu()
                local wepLoc = isSlot and "equip" or fromName
                local wepUid = isSlot and "" or tostring(item.uid or "")
                local sPath = tostring(sc.slotPath or "")

                if sc.attId and sc.attId ~= "" and sc.attId ~= sc.defaultId then
                    local curName = (attDef and attDef.name) or sc.attId
                    dm:AddOption("Снять: " .. curName, function()
                        net.Start("ZDF_Ext_AttRemove")
                            net.WriteString(wepLoc)
                            net.WriteString(wepUid)
                            net.WriteBool(isSlot and true or false)
                            net.WriteString(tostring(slotId or ""))
                            net.WriteString(sPath)
                        net.SendToServer()
                        scheduleRefresh()
                    end):SetIcon("icon16/delete.png")
                    dm:AddSpacer()
                end

                local foundAtt = false
                for _, gn in ipairs(searchOrder) do
                    local g = prof and prof[gn]
                    if g and g.items then
                        for _, cand in ipairs(g.items) do
                            if A.IsAttCompatibleWithSlot and A.IsAttCompatibleWithSlot(sc.slotObj, cand.id) then
                                local _, rawCid = A.ParseItemId(cand.id)
                                if rawCid ~= sc.attId then
                                    foundAtt = true
                                    local cd = E.GetDef and E.GetDef(cand.id)
                                    dm:AddOption(string.format("Установить: %s [%s]", cd and cd.name or cand.id, LOC_RU[gn] or gn), function()
                                        net.Start("ZDF_Ext_AttInstall")
                                            net.WriteString(wepLoc)
                                            net.WriteString(wepUid)
                                            net.WriteBool(isSlot and true or false)
                                            net.WriteString(tostring(slotId or ""))
                                            net.WriteString(sPath)
                                            net.WriteString(gn)
                                            net.WriteString(tostring(cand.uid or ""))
                                        net.SendToServer()
                                        scheduleRefresh()
                                    end):SetIcon("icon16/wrench_orange.png")
                                end
                            end
                        end
                    end
                end
                if not foundAtt then
                    dm:AddOption("(нет подходящих обвесов в наличии)", function() end)
                end
                if E.OpenModMenu then
                    dm:AddSpacer()
                    dm:AddOption("Открыть полный конструктор...", function()
                        E.OpenModMenu(fromName, item, isSlot, slotId)
                    end):SetIcon("icon16/cog.png")
                end
                dm:Open()
            end
        end
        local slotRows = math.ceil(maxSlotShow / colsPerRow)
        curY = curY + slotRows * (cardSz + cardGap) + 8

    elseif isCont then
        local cap = (def.gridW or 0) * (def.gridH or 0)
        local hw = math.floor((contentW - 4) / 2)
        local ergoPen = math.min(0, -math.floor((def.weight or 0.5) * 2.2))
        drawMiniStatCell(scroll, 0, curY, hw, 26, "container", "РАЗМЕР КОНТЕЙНЕРА", tostring(cap))
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "ergonomics", "ЭРГОНОМИКА", (ergoPen == 0 and "0%") or (ergoPen .. "%"), ergoPen < 0 and COL.red or COL.text)
        curY = curY + 28
        drawMiniStatCell(scroll, 0, curY, hw, 24, "magsize", "СЕТКА ЯЧЕЕК", string.format("%d×%d", def.gridW or 1, def.gridH or 1))
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "info", "ТИП", def.cat == "pouch" and "ЗАЩИЩЁН" or (def.cat == "rig" and "РАЗГРУЗКА" or (def.cat == "case" and "КЕЙС" or "РЮКЗАК")))
        curY = curY + 32

    elseif isArmor then
        local hw = math.floor((contentW - 4) / 2)
        local pts, clsNum, headProt = def.armor or 0, math.Clamp(math.Round((def.armor or 0) / 8), 1, 6), def.headProtect or 0
        if E.GetEffectiveArmorStats then
            pts, clsNum, headProt = E.GetEffectiveArmorStats(item)
        end
        local ergoPen = -math.min(18, math.floor((def.weight or 1) * 1.4))
        drawMiniStatCell(scroll, 0, curY, hw, 26, "armorclass", "КЛАСС БРОНИ", clsNum .. " кл.")
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "armorpoints", "ОЧКИ БРОНИ", tostring(pts))
        curY = curY + 28
        if (headProt or 0) > 0 then
            drawMiniStatCell(scroll, 0, curY, hw, 24, "ricochet", "ЗАЩИТА ГОЛОВЫ", string.format("-%d%%", math.Round(headProt * 100)), COL.green)
        else
            drawMiniStatCell(scroll, 0, curY, hw, 24, "armorzone", "ЗОНА ЗАЩИТЫ", def.slot == "helmet" and "Голова" or "Грудь / спина")
        end
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "ergonomics", "ЭРГОНОМИКА", ergoPen .. "%", ergoPen < 0 and COL.red or COL.text)
        curY = curY + 32

        -- Интерактивные слоты бронеплит / обвесов шлема (клик = установить / снять!)
        if E.IsGearModdable and E.IsGearModdable(item.id) then
            local gSlots = E.GetGearSlots(item.id) or {}
            local cardSz, cardGap = 62, 4
            local colsPerRow = math.max(1, math.floor((contentW + cardGap) / (cardSz + cardGap)))
            for i, sl in ipairs(gSlots) do
                local rr = math.floor((i - 1) / colsPerRow)
                local cc = (i - 1) % colsPerRow
                local sx = cc * (cardSz + cardGap)
                local sy = curY + rr * (cardSz + cardGap)
                local curModId = istable(item.gearMods) and item.gearMods[sl.key] or nil
                local curModDef = (curModId and E.GetDef) and E.GetDef(curModId) or nil
                local curMat = (curModDef and E.GetIconMaterial) and E.GetIconMaterial(curModDef) or nil

                local gBtn = vgui.Create("DButton", scroll)
                gBtn:SetPos(sx, sy); gBtn:SetSize(cardSz, cardSz); gBtn:SetText("")
                gBtn:SetTooltip(curModDef and (sl.label .. ": " .. curModDef.name .. " (клик)") or (sl.label .. ": пусто (клик для установки)"))
                gBtn.Paint = function(s, bw, bh)
                    surface.SetDrawColor(s:IsHovered() and COL.slotHov or COL.slotBg)
                    surface.DrawRect(0, 0, bw, bh)
                    if curMat then
                        local mw, mh = math.max(1, curMat:Width() or 64), math.max(1, curMat:Height() or 64)
                        local scf = math.min((bw - 8) / mw, (bh - 18) / mh)
                        local dw, dh = math.floor(mw * scf), math.floor(mh * scf)
                        surface.SetMaterial(curMat)
                        surface.SetDrawColor(255, 255, 255, 245)
                        surface.DrawTexturedRect(math.floor((bw - dw) / 2), 15 + math.floor((bh - 18 - dh) / 2), dw, dh)
                    else
                        drawStatIcon((sl.accepts == "plate_main" or sl.accepts == "plate_side") and "armorpoints" or "armorzone", math.floor((bw - 22) / 2), 23, 22, Color(102, 110, 104, 130))
                    end
                    surface.SetDrawColor(COL.slotLabelBg)
                    surface.DrawRect(1, 1, bw - 2, 13)
                    draw.SimpleText(sl.label, "ZDF_Insp_Tiny", bw / 2, 7, Color(204, 208, 202, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    if curModDef and curModDef.armorClass then
                        draw.SimpleText(curModDef.armorClass .. " кл.", "ZDF_Insp_Tiny", bw - 3, bh - 6, COL.green, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    elseif curModDef and curModDef.headProtect and curModDef.headProtect > 0 then
                        draw.SimpleText("-" .. math.Round(curModDef.headProtect * 100) .. "%", "ZDF_Insp_Tiny", bw - 3, bh - 6, COL.green, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    end
                    surface.SetDrawColor(s:IsHovered() and COL.gold or (curModDef and Color(118, 152, 104, 210) or COL.slotBrd))
                    surface.DrawOutlinedRect(0, 0, bw, bh, 1)
                end
                gBtn.DoClick = function()
                    if isTrader or fromName == "container" then return end
                    local dm = DermaMenu()
                    local targetFrom = isSlot and "equip" or fromName
                    local targetUid = isSlot and slotId or item.uid
                    if curModDef then
                        dm:AddOption("Снять: " .. curModDef.name, function()
                            net.Start("ZDF_Ext_Action")
                                net.WriteString("gear_mod")
                                net.WriteString(targetFrom); net.WriteString(targetUid)
                                net.WriteString(sl.key); net.WriteString(""); net.WriteString("")
                            net.SendToServer()
                            scheduleRefresh()
                        end):SetIcon("icon16/delete.png")
                        dm:AddSpacer()
                    end
                    local prof = E.ClientState and E.ClientState.prof
                    local order = (E.ClientState and E.ClientState.inBunker) and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }
                    local foundAny = false
                    for _, gn in ipairs(order) do
                        local g = prof and prof[gn]
                        if g and g.items then
                            for _, cand in ipairs(g.items) do
                                if E.GearSlotAllows(item.id, sl.key, cand.id) then
                                    foundAny = true
                                    local cd = E.GetDef(cand.id)
                                    dm:AddOption(string.format("Установить: %s [%s]", cd and cd.name or cand.id, LOC_RU[gn] or gn), function()
                                        net.Start("ZDF_Ext_Action")
                                            net.WriteString("gear_mod")
                                            net.WriteString(targetFrom); net.WriteString(targetUid)
                                            net.WriteString(sl.key); net.WriteString(gn); net.WriteString(cand.uid)
                                        net.SendToServer()
                                        scheduleRefresh()
                                    end):SetIcon("icon16/shield_add.png")
                                end
                            end
                        end
                    end
                    if not foundAny then dm:AddOption("(нет подходящих плит / обвесов)", function() end) end
                    dm:Open()
                end
            end
            curY = curY + math.ceil(#gSlots / colsPerRow) * (cardSz + cardGap) + 8
        end

    elseif def.cat == "plate" or def.cat == "helm_att" then
        local hw = math.floor((contentW - 4) / 2)
        if def.armorClass then
            drawMiniStatCell(scroll, 0, curY, hw, 26, "armorclass", "КЛАСС ПЛИТЫ", def.armorClass .. " кл.")
            drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "armorpoints", "БОНУС БРОНИ", "+" .. (def.armor or 0), COL.green)
            curY = curY + 28
        end
        if (def.headProtect or 0) > 0 then
            drawMiniStatCell(scroll, 0, curY, hw, 24, "ricochet", "ЗАЩИТА ГОЛОВЫ", string.format("+%d%%", math.Round(def.headProtect * 100)), COL.green)
            drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "armorzone", "СЛОТ", tostring(def.hattType or "обвес"))
            curY = curY + 28
        elseif def.hattType then
            drawMiniStatCell(scroll, 0, curY, contentW, 24, "armorzone", "СЛОТ ШЛЕМА", tostring(def.hattType))
            curY = curY + 28
        elseif def.cat == "plate" then
            drawMiniStatCell(scroll, 0, curY, contentW, 24, "armorzone", "ТИП ПЛИТЫ", def.sidePlate and "Боковая (1×1)" or "Передняя / задняя (2×2)")
            curY = curY + 28
        end

    elseif isFood then
        local hw = math.floor((contentW - 4) / 2)
        local hg = tonumber(def.hunger) or 0
        local wt2 = tonumber(def.water) or 0
        drawMiniStatCell(scroll, 0, curY, hw, 26, "energy", "ЭНЕРГИЯ", (hg > 0 and "+" or "") .. hg, hg > 0 and COL.green or (hg < 0 and COL.red or COL.text))
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "hydration", "ГИДРАТАЦИЯ", (wt2 > 0 and "+" or "") .. wt2, wt2 > 0 and COL.green or (wt2 < 0 and COL.red or COL.text))
        curY = curY + 28
        drawMiniStatCell(scroll, 0, curY, hw, 24, "usetime", "ВРЕМЯ ИСП.", string.format("%.1f с", tonumber(def.useTime) or 3.5))
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 24, "info", "ТИП", def.isDrink and "Напиток" or "Еда")
        curY = curY + 32

    elseif isMed then
        local hw = math.floor((contentW - 4) / 2)
        local hp = tonumber(def.heal) or tonumber(def.hpResource) or 0
        drawMiniStatCell(scroll, 0, curY, hw, 26, "hpresource", "ЗАПАС HP", hp > 0 and (tostring(hp) .. " HP") or "—", hp > 0 and COL.green or COL.text)
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "usetime", "ВРЕМЯ ИСП.", string.format("%.1f с", tonumber(def.useTime) or 3.0))
        curY = curY + 28
        local effList = {}
        if def.stopsBleed then effList[#effList + 1] = "Кровотеч." end
        if def.stopsHeavyBleed then effList[#effList + 1] = "Тяж. кровотеч." end
        if def.fixesFracture then effList[#effList + 1] = "Перелом" end
        if def.painkiller then effList[#effList + 1] = "Боль" end
        drawMiniStatCell(scroll, 0, curY, contentW, 24, "bleeding", "ЭФФЕКТЫ", #effList > 0 and table.concat(effList, ", ") or "Восстановление HP")
        curY = curY + 32

    elseif isAmmo or isMag then
        local hw = math.floor((contentW - 4) / 2)
        drawMiniStatCell(scroll, 0, curY, hw, 26, "caliber", "КАЛИБР", def.realCal or def.caliber or def.ammoType or "—")
        if isMag then
            local maxA = math.max(1, tonumber(item.magCap) or def.magCap or 15)
            local capStr = (item.isPreview or item.magAmmo == nil)
                and (tostring(maxA) .. " патр.")
                or string.format("%d/%d", math.floor(tonumber(item.magAmmo) or 0), maxA)
            drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "magsize", "ЕМКОСТЬ", capStr)
        else
            drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "magsize", "МАКС. СТАК", "×" .. (def.maxStack or 1))
        end
        curY = curY + 32

    elseif isAtt then
        local hw = math.floor((contentW - 4) / 2)
        drawMiniStatCell(scroll, 0, curY, hw, 26, "info", "ТИП МОДУЛЯ", def.attKindLbl or "Модуль")
        local rawAttId = string.lower(string.gsub(def.id or "", "^att_[a-z0-9]+:", ""))
        local sptA = E.SPT_ATTS and E.SPT_ATTS[rawAttId]
        local ed = (istable(sptA) and tonumber(sptA[7])) or 0
        drawMiniStatCell(scroll, hw + 4, curY, contentW - hw - 4, 26, "ergonomics", "ЭРГОНОМИКА", (ed > 0 and "+" or "") .. ed, ed > 0 and COL.green or (ed < 0 and COL.red or COL.text))
        curY = curY + 32
    end

    -- Блок цены / размера
    local infoRow = vgui.Create("DPanel", scroll)
    infoRow:SetPos(0, curY); infoRow:SetSize(contentW, 20)
    infoRow.Paint = function(_, rw, rh)
        local pr = offer and (offer.barter and "БАРТЕР" or E.FormatMoney(offer.price or 0)) or E.FormatMoney(E.GetItemValue and E.GetItemValue(item) or (def.price or 0))
        local extra = ""
        if offer and offer.isFlea then
            local pct = math.Round(((tonumber(offer.markup) or 1) - 1) * 100)
            extra = string.format("  •  Барахолка (%s, +%d%%)", tostring(offer.seller or "Игрок"), pct)
        end
        draw.SimpleText(string.format("Размер: %d×%d  •  Стоимость: %s%s", def.w or 1, def.h or 1, pr, extra), "ZDF_Insp_Tiny", 2, rh / 2, COL.textMuted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    curY = curY + 24

    -- Линия разделитель + текстовое описание (как в EFT внизу окна!)
    local descText = tostring(def.desc or "")
    if descText == "" then descText = def.name or "" end
    local descLbl = vgui.Create("DLabel", scroll)
    descLbl:SetPos(2, curY)
    descLbl:SetWide(contentW - 6)
    descLbl:SetFont("ZDF_Insp_Desc")
    descLbl:SetTextColor(COL.textDesc)
    descLbl:SetWrap(true)
    descLbl:SetAutoStretchVertical(true)
    descLbl:SetText(descText)

    -- Автоподгон высоты окна под реальный контент (с потолком maxH)
    timer.Simple(0.02, function()
        if not IsValid(f) or not IsValid(descLbl) then return end
        local dh = math.max(24, descLbl:GetTall())
        local idealH = math.Clamp(bodyY + curY + dh + 18, 360, maxH)
        f:SetTall(idealH)
        if IsValid(scroll) then scroll:SetTall(idealH - bodyY - 8) end
    end)

    if E.PlayUISound then E.PlayUISound("ui_open") end
    return f
end
