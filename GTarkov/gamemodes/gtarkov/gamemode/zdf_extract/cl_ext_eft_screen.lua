-- ============================================================================
-- ZDF Extract — Настоящий полноэкранный интерфейс Escape from Tarkov
-- Портированный рендер TarkovInventoryScreen (Workshop 3857451387) в логических
-- координатах 1920×1080 с реальными спрайтами materials/tarkov_inventory/*.png,
-- подключённый напрямую к серверной логике gtarkov (ZDF_Ext_*).
-- Торговец / Продажа / Здоровье / Сведения открываются бесшовно прямо из вкладок.
-- ============================================================================
if SERVER then return end

ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid
local A = E.Atts

-- Сохраняем ссылки на старые VGUI-экраны (для Торговца и Продажи!)
E._LegacyOpenInventory    = E._LegacyOpenInventory or E.OpenInventory
E._LegacyRebuildInventory = E._LegacyRebuildInventory or E.RebuildInventory
E._LegacyIsAnyUIOpen      = E._LegacyIsAnyUIOpen or E.IsAnyUIOpen

-- Палитра 1-в-1 из tarkov_inventory/cl_inventory.lua
local COL = {
    dim       = Color(6, 8, 9, 225),
    headBg    = Color(34, 38, 40, 235),
    headText  = Color(205, 205, 198),
    boxBg     = Color(12, 14, 15, 165),
    boxLine   = Color(58, 62, 64),
    cellBg    = Color(14, 16, 17, 215),
    cellLine  = Color(46, 50, 52),
    itemBg    = Color(62, 66, 68, 105),
    itemLine  = Color(104, 108, 110, 175),
    itemText  = Color(216, 216, 210),
    ok        = Color(70, 150, 60, 125),
    bad       = Color(160, 45, 40, 125),
    stack     = Color(200, 160, 50, 125),
    tabOn     = Color(190, 191, 186),
    tabOnEdge = Color(225, 226, 222),
    tabOnText = Color(18, 20, 21),
    tabText   = Color(222, 224, 220),
    tabOff    = Color(20, 22, 23, 235),
    hp        = Color(150, 200, 45),
    water     = Color(82, 168, 224),
    energy    = Color(224, 178, 86),
    gold      = Color(200, 174, 120),
    ctxBg     = Color(20, 22, 23, 248),
    ctxLine   = Color(78, 82, 82, 255),
    ctxHov    = Color(52, 58, 56, 255),
    ctxDim    = Color(96, 98, 94, 255),
}

-- Кэш материалов materials/tarkov_inventory/*.png
local matCache = {}
local function TM(name, params)
    local key = name .. "|" .. (params or "smooth")
    local cached = matCache[key]
    if cached ~= nil then return cached ~= false and cached or nil end
    local full = "materials/tarkov_inventory/" .. name .. ".png"
    if file and file.Exists and file.Exists(full, "GAME") then
        local m = Material("tarkov_inventory/" .. name .. ".png", params or "smooth")
        if m and not m:IsError() then
            matCache[key] = m
            return m
        end
    end
    matCache[key] = false
    return nil
end

local MAT = {
    Blur    = Material("pp/blurscreen"),
    Fill    = TM("slot_fill", "noclamp smooth"),
    Cell    = TM("grid_cell"),
    Head    = TM("header_slot"),
    Key     = TM("bind_label"),
    TabOn   = TM("tab_on"),
    TabOff  = TM("tab_off"),
    GearSil = TM("gear_silhouette"),
    Stripes = TM("pat_stripes", "noclamp"),
    Bar     = TM("pat_stripes_bar", "noclamp"),
    Check   = TM("pat_check", "noclamp"),
    Weight  = TM("icon_weight"),
    Health  = TM("icon_health"),
    Hydr    = TM("icon_hydration"),
    Energy  = TM("icon_energy"),
    TabGear = TM("tab_gear"),     TabGearOn   = TM("tab_gear_on"),
    TabHp   = TM("tab_health"),   TabHpOn     = TM("tab_health_on"),
    TabOv   = TM("tab_overall"),  TabOvOn     = TM("tab_overall_on"),
    TabSk   = TM("tab_tasks"),    TabSkOn     = TM("tab_tasks_on"),
    TabMap  = TM("tab_map"),      TabMapOn    = TM("tab_map_on"),
    HealthSkel = Material("zdf_extract/icons/eft_health_skeleton.png", "smooth"),
    LimbHead    = Material("zdf_extract/icons/eft_limb_head.png", "smooth"),
    LimbThorax  = Material("zdf_extract/icons/eft_limb_thorax.png", "smooth"),
    LimbStomach = Material("zdf_extract/icons/eft_limb_stomach.png", "smooth"),
    LimbRarm    = Material("zdf_extract/icons/eft_limb_rarm.png", "smooth"),
    LimbLarm    = Material("zdf_extract/icons/eft_limb_larm.png", "smooth"),
    LimbRleg    = Material("zdf_extract/icons/eft_limb_rleg.png", "smooth"),
    LimbLleg    = Material("zdf_extract/icons/eft_limb_lleg.png", "smooth"),
    StatBleed   = Material("zdf_extract/icons/eft_stat_bleed.png", "smooth"),
    StatHBleed  = Material("zdf_extract/icons/eft_stat_hbleed.png", "smooth"),
    StatFrac    = Material("zdf_extract/icons/eft_stat_fracture.png", "smooth"),
    StatPain    = Material("zdf_extract/icons/eft_stat_pain.png", "smooth"),
    THIcons     = {},
}

local SIL = {}
for _, n in ipairs({ "earpiece", "headwear", "facecover", "armband", "bodyarmor", "eyewear", "holster", "scabbard", "rig", "backpack", "pouch", "rifle" }) do
    SIL[n] = TM("sil_" .. n)
end

-- Масштаб 1920×1080 1-в-1 как в tarkov_inventory (учитывает высоту нижнего бара GTarkov в хабе!)
local s, ox, oy = 1, 0, 0
local function X(v) return ox + v * s end
local function Y(v) return oy + v * s end
local function S(v) return v * s end
local function CellSize() return S(63) end

local fitCache, fitCacheN = {}, 0
local fontScale
local lastBarH = -1
local function EnsureFonts()
    local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0
    local availH = math.max(360, ScrH() - barH)
    s = math.min(availH / 1080, ScrW() / 1920)
    ox = math.max(0, (ScrW() - 1920 * s) / 2)
    oy = math.max(0, (availH - 1080 * s) / 2)
    if fontScale == s and lastBarH == barH then return end
    fontScale = s
    lastBarH = barH
    fitCache = {}; fitCacheN = 0
    local fn = (E.TI and E.TI.FontName and E.TI.FontName()) or "Bender"
    local function F(name, size, weight)
        surface.CreateFont(name, {
            font = fn,
            size = math.max(9, math.Round(size * s)),
            weight = weight or 500,
            antialias = true,
            extended = true,
        })
    end
    F("ZDFTI.Tab",   19, 600)
    F("ZDFTI.Back",  28, 600)
    F("ZDFTI.Head",  15, 700)
    F("ZDFTI.Item",  13, 600)
    F("ZDFTI.Small", 14, 500)
    F("ZDFTI.Mid",   17, 600)
    F("ZDFTI.Big",   30, 700)
    F("ZDFTI.Ctx",   15, 500)
    F("ZDFTI.Tip",   14, 500)
    F("ZDFTI.TipT",  16, 700)
    F("ZDFTI.HpBig", 48, 700)
    F("ZDFTI.HpMid", 28, 700)
    F("ZDFTI.HpLimb",13, 700)
    F("ZDFTI.HpNum", 14, 700)
end

-- Хелперы отрисовки 1-в-1 из tarkov_inventory
local function Icon(m, x, y, w, h, col)
    if not m then return end
    surface.SetMaterial(m)
    surface.SetDrawColor(col or color_white)
    surface.DrawTexturedRect(x, y, w, h)
end

local function Box(x, y, w, h, bg, line)
    if bg then
        surface.SetDrawColor(bg)
        surface.DrawRect(x, y, w, h)
    end
    if line then
        surface.SetDrawColor(line)
        surface.DrawOutlinedRect(x, y, w, h)
    end
end

local function FilledBox(x, y, w, h)
    surface.SetDrawColor(9, 10, 10, 220)
    surface.DrawRect(x + 1, y + 1, w - 2, h - 2)
    surface.SetDrawColor(88, 90, 90, 255)
    surface.DrawOutlinedRect(x, y, w, h)
end

local function Hatch(x, y, w, h)
    surface.SetDrawColor(6, 7, 8, 205)
    surface.DrawRect(x, y, w, h)
    if MAT.Fill then
        local t = math.max(8, S(64))
        surface.SetMaterial(MAT.Fill)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(x, y, w, h, 0, 0, w / t, h / t)
    end
end

-- Штриховка «НЕ ОБЫСКАНО»: паттерн аддона tarkov_inventory (если есть) + ГАРАНТИРОВАННЫЕ
-- диагональные полосы кодом. Линии обрезаются по прямоугольнику, поэтому видны всегда.
local function StripeHatch(x, y, w, h, step, lineCol)
    if w <= 0 or h <= 0 then return end
    surface.SetDrawColor(13, 15, 16, 245)
    surface.DrawRect(x, y, w, h)
    if MAT.Fill then
        local t = math.max(8, S(56))
        surface.SetMaterial(MAT.Fill)
        surface.SetDrawColor(255, 255, 255, 190)
        surface.DrawTexturedRectUV(x, y, w, h, 0, 0, w / t, h / t)
    end
    local st = math.max(5, step or S(11))
    surface.SetDrawColor(lineCol or Color(72, 76, 77, 255))
    local d = -h
    while d < w do
        local t0 = math.max(0, -d)
        local t1 = math.min(h, w - d)
        if t1 > t0 then
            surface.DrawLine(x + d + t0, y + t0, x + d + t1, y + t1)
        end
        d = d + st
    end
    surface.SetDrawColor(92, 96, 96, 235)
    surface.DrawOutlinedRect(x, y, w, h, 1)
end

local function DrawPattern(mat, x, y, w, h, tile, a)
    if not mat then return end
    tile = math.max(2, math.Round(tile))
    surface.SetMaterial(mat)
    surface.SetDrawColor(255, 255, 255, a or 255)
    surface.DrawTexturedRectUV(x, y, w, h, x / tile, y / tile, (x + w) / tile, (y + h) / tile)
end

local HEAD_END = 22 / 128
local function Header(text, x, y, w)
    local h = S(19)
    surface.SetDrawColor(20, 22, 22, 255)
    surface.DrawRect(x, y, w, h)
    if MAT.Head then
        surface.SetMaterial(MAT.Head)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(x, y, w, h, 0, 0, (1 - HEAD_END) * 0.9, 1)
    else
        surface.SetDrawColor(COL.headBg)
        surface.DrawRect(x, y, w, h)
        surface.SetDrawColor(COL.boxLine)
        surface.DrawOutlinedRect(x, y, w, h)
    end
    draw.SimpleText(text, "ZDFTI.Head", x + S(5), y + h / 2, COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    return h
end

local function EmptySlot(x, y, w, h, sil)
    Box(x, y, w, h, COL.boxBg)
    Hatch(x + 1, y + 1, w - 2, h - 2)
    local m = sil and SIL[sil]
    if m then
        local tw, th = math.max(1, m:Width()), math.max(1, m:Height())
        local k = math.min(S(1), (w * 0.9) / tw, (h * 0.9) / th)
        surface.SetMaterial(m)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRect(x + (w - tw * k) / 2, y + (h - th * k) / 2, tw * k, th * k)
    end
    surface.SetDrawColor(COL.boxLine)
    surface.DrawOutlinedRect(x, y, w, h)
end

-- Чистый Lua 5.1 UTF-8 сплиттер (гарантированно НЕ рвёт кириллицу на всех ветках GMod!)
local function UTF8Chars(str)
    str = tostring(str or "")
    local out, i, n = {}, 1, #str
    while i <= n do
        local b = string.byte(str, i)
        local len = 1
        if b >= 240 then len = 4
        elseif b >= 224 then len = 3
        elseif b >= 192 then len = 2 end
        out[#out + 1] = string.sub(str, i, math.min(n, i + len - 1))
        i = i + len
    end
    return out
end

local function FitText(txt, font, maxW)
    txt = tostring(txt or "")
    if maxW <= 6 then return "" end
    local ck = font .. "|" .. math.Round(maxW) .. "|" .. txt
    local c = fitCache[ck]
    if c ~= nil then return c end
    surface.SetFont(font)
    local res
    if surface.GetTextSize(txt) <= maxW then
        res = txt
    else
        local chars = UTF8Chars(txt)
        local ell = ".."
        local count = #chars
        res = chars[1] or ""
        while count > 1 do
            count = count - 1
            local cut = table.concat(chars, "", 1, count) .. ell
            if surface.GetTextSize(cut) <= maxW then res = cut; break end
        end
    end
    if fitCacheN > 512 then fitCache = {}; fitCacheN = 0 end
    fitCache[ck] = res
    fitCacheN = fitCacheN + 1
    return res
end

local function WrapText(txt, font, maxW)
    txt = tostring(txt or "")
    if txt == "" then return {} end
    surface.SetFont(font)
    local lines = {}
    for para in string.gmatch(txt .. "\n", "([^\n]*)\n") do
        if para == "" then
            lines[#lines + 1] = ""
        else
            local cur = ""
            for word in string.gmatch(para, "%S+") do
                local cand = (cur == "") and word or (cur .. " " .. word)
                if surface.GetTextSize(cand) <= maxW then
                    cur = cand
                else
                    if cur ~= "" then lines[#lines + 1] = cur end
                    cur = word
                end
            end
            if cur ~= "" then lines[#lines + 1] = cur end
        end
    end
    return lines
end

local function ShortItemName(def)
    if not def then return "?" end
    local n = def.short or def.name or "?"
    n = string.gsub(n, "Бронежилет ", "")
    n = string.gsub(n, "Бронеплита ", "Плита ")
    n = string.gsub(n, "Магазин ", "Маг. ")
    n = string.gsub(n, "Разгрузка ", "")
    n = string.gsub(n, "Рюкзак ", "")
    n = string.gsub(n, "Защищённый подсумок ", "")
    n = string.gsub(n, "Энергетик ", "Энерг. ")
    n = string.gsub(n, "Оптический прицел ", "Оптика ")
    n = string.gsub(n, "Коллиматорный прицел ", "Коллим. ")
    n = string.gsub(n, "Меднабор ", "Мед. ")
    return n
end

-- Чёткие векторные стрелки сортировки (не зависят от Unicode-глифов в шрифте Bender!)
local function DrawSortIcon(cx, cy, sz, col)
    surface.SetDrawColor(col or COL.headText)
    local dx = math.max(2, math.Round(sz * 0.28))
    local h = math.max(4, math.Round(sz * 0.42))
    local ah = math.max(2, math.Round(sz * 0.20))
    -- Левая стрелка вверх
    local lx = math.Round(cx - dx)
    surface.DrawLine(lx, cy - h, lx, cy + h)
    surface.DrawLine(lx, cy - h, lx - ah, cy - h + ah)
    surface.DrawLine(lx, cy - h, lx + ah, cy - h + ah)
    -- Правая стрелка вниз
    local rx = math.Round(cx + dx)
    surface.DrawLine(rx, cy - h, rx, cy + h)
    surface.DrawLine(rx, cy + h, rx - ah, cy + h - ah)
    surface.DrawLine(rx, cy + h, rx + ah, cy + h - ah)
end

local function ItemBgColor(def)
    if E.TI and E.TI.ItemBgColor then
        local c = E.TI.ItemBgColor(def)
        if c then return c end
    end
    if not def then return COL.itemBg end
    local cat = def.cat
    if cat == "weapon" then return Color(34, 38, 42, 195) end
    if cat == "armor" or cat == "helmet" then return Color(42, 54, 42, 195) end
    if cat == "plate" then return Color(46, 56, 62, 195) end
    if cat == "helm_att" then return Color(52, 50, 62, 195) end
    if cat == "rig" or cat == "backpack" then return Color(48, 56, 40, 195) end
    if cat == "pouch" then return Color(58, 42, 72, 210) end
    if cat == "med" then return Color(72, 34, 34, 200) end
    if cat == "food" then return Color(54, 62, 40, 195) end
    if cat == "ammo" then return Color(58, 50, 34, 195) end
    if cat == "mag" then return Color(40, 48, 42, 195) end
    if cat == "case" then return Color(38, 52, 68, 210) end
    return COL.itemBg
end

local function DrawItemIcon(mat, x, y, w, h, rot, alpha, def)
    if not mat then return end
    local tw, th = math.max(1, mat:Width()), math.max(1, mat:Height())
    local rawAsp = tw / th
    local isMwWide = def and def.cat == "weapon" and not rot
        and (def.pack == "MW" or string.StartWith(tostring(def.cls or ""), "mg_"))
        and rawAsp < 1.35 and (def.w or 1) > (def.h or 1)

    if isMwWide then
        local u0, u1 = 0.06, 0.94
        local v0, v1 = ((def.w or 1) >= (def.h or 1) * 1.8) and 0.25 or 0.22, ((def.w or 1) >= (def.h or 1) * 1.8) and 0.75 or 0.78
        local cAsp = ((u1 - u0) * tw) / math.max(1, (v1 - v0) * th)
        local iw, ih = w, w / cAsp
        if ih > h then ih, iw = h, h * cAsp end
        surface.SetMaterial(mat)
        surface.SetDrawColor(255, 255, 255, alpha or 255)
        surface.DrawTexturedRectUV(x + (w - iw) / 2, y + (h - ih) / 2, iw, ih, u0, v0, u1, v1)
        return
    end

    local aspect = rawAsp
    local dw, dh = w, h
    if rot then dw, dh = h, w end
    local iw, ih = dw, dw / aspect
    if ih > dh then ih, iw = dh, dh * aspect end
    surface.SetMaterial(mat)
    surface.SetDrawColor(255, 255, 255, alpha or 255)
    if rot then
        surface.DrawTexturedRectRotated(x + w / 2, y + h / 2, iw, ih, -90)
    else
        surface.DrawTexturedRect(x + (w - iw) / 2, y + (h - ih) / 2, iw, ih)
    end
end

-- ── Ультра-быстрый оффскрин RenderTarget кэш 3D-иконок (магазины, барабаны, всё без 2D PNG) ──
-- Рендерит каждую уникальную (itemId, rot) модель ОДИН РАЗ в GPU-текстуру (до 3 моделей/кадр),
-- после чего отрисовка стоит 0 мс (обычный surface.DrawTexturedRect без DModelPanel и Scissor-багов!).
local rtMatCache = {}      -- key -> IMaterial | false
local rtPendingMap = {}    -- key -> true
local rtBakeQueue = {}     -- { { key, itemId, def, isRot }, ... }
local rtBakeStats = {}     -- key -> string (для zdf_ti_perf)
local modelValidCache = {} -- mdl -> bool
local meshSampleCache = {} -- mdl -> { pts = {Vector...}, bmin, bmax } | false
local bakeEnt = nil
local lastPaintMs = 0
local paintMsAvg = 0

-- Кэш фонового блюра (по умолчанию живой фон — мир не застывает за инвентарём!)
local cvLiveBlur = CreateClientConVar("zdf_ti_live_blur", "0", true, false, "Живой размытый фон за инвентарём (1=живой, 0=статичный снимок — быстрее!)")
local blurRT = nil
local blurMat = nil
local blurDirty = true
local blurW, blurH = 0, 0

local function EnsureBlurRT()
    if blurRT and blurMat then return blurRT, blurMat end
    local flags = bit and bit.bor and bit.bor(4, 8) or 0
    blurRT = GetRenderTargetEx("zdf_ti_blur_rt_v1", 512, 288,
        RT_SIZE_NO_CHANGE, MATERIAL_RT_DEPTH_NONE, flags, 0, IMAGE_FORMAT_RGBA8888)
    blurMat = CreateMaterial("zdf_ti_blur_mat_v1", "UnlitGeneric", {
        ["$basetexture"] = blurRT:GetName(),
        ["$vertexcolor"] = 1,
        ["$vertexalpha"] = 1,
        ["$nolod"] = 1,
    })
    return blurRT, blurMat
end

local function DrawLiveBlurBG(w, h)
    if MAT.Blur and not MAT.Blur:IsError() then
        local sw, sh = math.max(1, ScrW()), math.max(1, ScrH())
        local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0
        local vMax = (barH > 0) and math.Clamp((sh - barH - 6) / sh, 0.5, 1.0) or 1.0
        render.UpdateScreenEffectTexture()
        MAT.Blur:SetFloat("$blur", 4)
        MAT.Blur:Recompute()
        surface.SetMaterial(MAT.Blur)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(0, 0, w, h, 0, 0, 1, vMax)
    else
        surface.SetDrawColor(8, 10, 11, 210)
        surface.DrawRect(0, 0, w, h)
    end
end

local function CaptureBlurBG()
    if not MAT.Blur or MAT.Blur:IsError() then return end
    local rt = EnsureBlurRT()
    if not rt then return end
    local sh = math.max(1, ScrH())
    local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0
    -- Обрезаем нижний бар GTarkov, чтобы в статичном блюре не появлялся «двойной» призрачный бар!
    local vMax = (barH > 0) and math.Clamp((sh - barH - 8) / sh, 0.5, 1.0) or 1.0
    render.UpdateScreenEffectTexture()
    local pushed = false
    local ok = pcall(function()
        render.PushRenderTarget(rt)
        pushed = true
        render.Clear(10, 12, 13, 255, false, false)
        MAT.Blur:SetFloat("$blur", 6)
        MAT.Blur:Recompute()
        surface.SetMaterial(MAT.Blur)
        surface.SetDrawColor(255, 255, 255, 255)
        cam.Start2D()
            surface.DrawTexturedRectUV(0, 0, 512, 288, 0, 0, 1, vMax)
            surface.DrawTexturedRectUV(0, 0, 512, 288, 0, 0, 1, vMax)
        cam.End2D()
    end)
    if pushed then pcall(render.PopRenderTarget) end
    blurDirty = not ok
    blurW, blurH = ScrW(), ScrH()
end

local function RemoveBakeEnt()
    if IsValid(bakeEnt) then bakeEnt:Remove() end
    bakeEnt = nil
    if E.LiveIcons and E.LiveIcons.Cleanup then E.LiveIcons.Cleanup() end
end

local function ClearModelCache()
    RemoveBakeEnt()
    rtPendingMap = {}
    rtBakeQueue = {}
end

local function WipeBakedIcons()
    RemoveBakeEnt()
    rtMatCache = {}
    rtPendingMap = {}
    rtBakeQueue = {}
    rtBakeStats = {}
    modelValidCache = {}
    meshSampleCache = {}
    fitCache = {}
    fitCacheN = 0
end

concommand.Add("zdf_rebuild_icons", function()
    WipeBakedIcons()
    print("[ZDF] Кэш 3D-иконок инвентаря сброшен — перерисуются при открытии.")
end)

concommand.Add("zdf_ti_perf", function()
    local nOk, nFail = 0, 0
    for _, v in pairs(rtMatCache) do
        if v == false then nFail = nFail + 1 else nOk = nOk + 1 end
    end
    print(string.format("[ZDF_TI] Paint avg=%.2f ms (last=%.2f ms) | RT baked=%d fail=%d queue=%d",
        paintMsAvg, lastPaintMs, nOk, nFail, #rtBakeQueue))
    local i = 0
    for k, st in pairs(rtBakeStats) do
        i = i + 1
        if i <= 25 then print("  " .. k .. " -> " .. st) end
    end
end)

local function PctVal(sorted, frac)
    local n = #sorted
    if n == 0 then return 0 end
    return sorted[math.Clamp(math.floor(n * frac + 0.5), 1, n)]
end

-- Читает реальные вершины меша (БЕЗ раздутых GetModelBounds / bindpose-нулей!)
local function GetMeshSamples(mdl, tag)
    local ck = tostring(mdl or "") .. "#" .. (tag or "std")
    local cached = meshSampleCache[ck]
    if cached ~= nil then return cached ~= false and cached or nil end
    if not (util and util.GetModelMeshes and mdl and mdl ~= "") then
        meshSampleCache[ck] = false
        return nil
    end
    local isHead = (tag == "head")
    local isMag = (tag == "mag")
    local isEft = (tag == "eft" or isHead)
    local maxSamples = isMag and 2400 or (isHead and 2200 or 1600)
    local ok, meshes = pcall(util.GetModelMeshes, mdl, 0, 0)
    if not ok or not istable(meshes) or #meshes == 0 then
        meshSampleCache[ck] = false
        return nil
    end
    local total = 0
    for _, m in ipairs(meshes) do
        if istable(m and m.triangles) then total = total + #m.triangles end
    end
    if total <= 0 then
        meshSampleCache[ck] = false
        return nil
    end
    local step = math.max(1, math.floor(total / maxSamples))
    local pts, xs, ys, zs = {}, {}, {}, {}
    for _, m in ipairs(meshes) do
        local tris = m and m.triangles
        if istable(tris) and #tris > 0 then
            for i = 1, #tris, step do
                local p = tris[i] and tris[i].pos
                if p and not ((isEft or isMag) and math.abs(p.x) < 0.05 and math.abs(p.y) < 0.05 and math.abs(p.z) < 0.05) then
                    local k = #pts + 1
                    pts[k] = Vector(p.x, p.y, p.z)
                    xs[k], ys[k], zs[k] = p.x, p.y, p.z
                end
            end
        end
    end
    if #pts < 6 then
        meshSampleCache[ck] = false
        return nil
    end
    table.sort(xs); table.sort(ys); table.sort(zs)
    -- Отсекаем крайние выбросы (1% с каждой стороны для магазинов, 2% для остальных)
    local loF = (#pts >= 40) and (isMag and 0.01 or 0.02) or 0
    local hiF = (#pts >= 40) and (isMag and 0.99 or 0.98) or 1
    local bmin = Vector(PctVal(xs, loF), PctVal(ys, loF), PctVal(zs, loF))
    local bmax = Vector(PctVal(xs, hiF), PctVal(ys, hiF), PctVal(zs, hiF))
    -- Фильтруем точки строго внутри [bmin..bmax], чтобы ни один выброс не отдалял камеру!
    local clean = {}
    for i = 1, #pts do
        local p = pts[i]
        if p.x >= bmin.x - 0.1 and p.x <= bmax.x + 0.1
           and p.y >= bmin.y - 0.1 and p.y <= bmax.y + 0.1
           and p.z >= bmin.z - 0.1 and p.z <= bmax.z + 0.1 then
            clean[#clean + 1] = p
        end
    end
    if #clean < 6 then clean = pts end
    local ms = bmax - bmin
    if ms:LengthSqr() <= 0.15 then
        meshSampleCache[ck] = false
        return nil
    end
    local out = { pts = clean, bmin = bmin, bmax = bmax }
    meshSampleCache[ck] = out
    return out
end

local function BakeSingleModel(entry)
    local key, def, isRot = entry.key, entry.def, entry.isRot
    if rtMatCache[key] ~= nil then return end
    if not def or (not entry.liveArc9 and (not def.model or def.model == "")) then rtMatCache[key] = false; return end
    if not entry.liveArc9 then
        if modelValidCache[def.model] == nil then
            modelValidCache[def.model] = (not file or not file.Exists or file.Exists(def.model, "GAME")) and true or false
        end
        if modelValidCache[def.model] == false then rtMatCache[key] = false; return end
    end

    local startMdl = (def.model and def.model ~= "") and def.model or "models/error.mdl"
    if not IsValid(bakeEnt) then
        bakeEnt = ClientsideModel(startMdl, RENDERGROUP_OTHER)
        if not IsValid(bakeEnt) then rtMatCache[key] = false; return end
        bakeEnt:SetNoDraw(true)
    elseif not entry.liveArc9 then
        bakeEnt:SetModel(startMdl)
    end
    local em = bakeEnt.GetModel and string.lower(bakeEnt:GetModel() or "") or ""
    if not entry.liveArc9 and (em == "models/error.mdl" or em == "") then
        modelValidCache[def.model] = false
        rtMatCache[key] = false
        return
    end

    -- Живая 3D-сборка ARC9 EFT или MW Base (mg_*) со всеми установленными обвесами и состоянием магазина!
    local liveAsm = nil
    if entry.liveArc9 and E.LiveIcons then
        local cls = E.WeaponClassOf and E.WeaponClassOf(entry.itemId) or def.cls
        local baseAng = isRot and Angle(90, 0, 0) or Angle(0, 0, 0)
        if entry.liveBase == "mw" and E.LiveIcons.PrepareMwAssembly then
            liveAsm = E.LiveIcons.PrepareMwAssembly(cls, entry.item, bakeEnt, Vector(0, 0, 0), baseAng, def.model)
        elseif E.LiveIcons.PrepareArc9Assembly then
            liveAsm = E.LiveIcons.PrepareArc9Assembly(cls, entry.item, bakeEnt, Vector(0, 0, 0), baseAng, def.model)
        end
        if not liveAsm then
            -- Откат на обычную одиночную модель, если сборка не удалась
            if not def.model or def.model == "" then rtMatCache[key] = false; return end
            bakeEnt:SetModel(def.model)
        end
    end

    local mdlLower = string.lower(def.model)
    local isEftGear = string.find(mdlLower, "models/eft_modular/gear/", 1, true) ~= nil
    local isMwAttachMdl = string.find(mdlLower, "models/viper/mw/attachments/", 1, true) ~= nil
    local isSmallHead = (def.slot == "headset" or def.slot == "nvg" or def.slot == "facecover"
        or string.find(mdlLower, "/headsets/", 1, true) ~= nil
        or string.find(mdlLower, "/nvg/", 1, true) ~= nil
        or string.find(mdlLower, "/facecover/", 1, true) ~= nil)
    local isGear = (def.cat == "armor" or def.cat == "rig" or def.cat == "backpack" or def.cat == "gear"
        or def.slot == "helmet" or isSmallHead or isEftGear)
    local tag = isSmallHead and "head" or (isEftGear and "eft" or (def.cat == "mag" and "mag" or "std"))

    local isWeapon3D = (def.cat == "weapon" and not def.isGrenade)
    -- Для оружия НЕ берём util.GetModelMeshes: у w_*.mdl (CS:S / ValveBiped) вершины в bind-pose повёрнуты на 90° относительно DrawModel()!
    -- Для магазинов/снаряжения/прочих предметов оставляем плотные вершины меша.
    local samp = (not isWeapon3D and not liveAsm) and GetMeshSamples(def.model, tag) or nil
    local baseMins, baseMaxs, samplePts
    if liveAsm then
        baseMins, baseMaxs = liveAsm.bmin, liveAsm.bmax
        samplePts = {
            Vector(baseMins.x, baseMins.y, baseMins.z), Vector(baseMaxs.x, baseMins.y, baseMins.z),
            Vector(baseMins.x, baseMaxs.y, baseMins.z), Vector(baseMaxs.x, baseMaxs.y, baseMins.z),
            Vector(baseMins.x, baseMins.y, baseMaxs.z), Vector(baseMaxs.x, baseMins.y, baseMaxs.z),
            Vector(baseMins.x, baseMaxs.y, baseMaxs.z), Vector(baseMaxs.x, baseMaxs.y, baseMaxs.z),
        }
    elseif samp then
        baseMins, baseMaxs, samplePts = samp.bmin, samp.bmax, samp.pts
    else
        baseMins, baseMaxs = bakeEnt:GetModelBounds()
        if (not baseMins or not baseMaxs) or ((baseMaxs - baseMins):LengthSqr() < 0.25) then
            baseMins, baseMaxs = bakeEnt:GetRenderBounds()
        end
        baseMins, baseMaxs = baseMins or Vector(-4, -4, -4), baseMaxs or Vector(4, 4, 4)
        samplePts = {
            Vector(baseMins.x, baseMins.y, baseMins.z), Vector(baseMaxs.x, baseMins.y, baseMins.z),
            Vector(baseMins.x, baseMaxs.y, baseMins.z), Vector(baseMaxs.x, baseMaxs.y, baseMins.z),
            Vector(baseMins.x, baseMins.y, baseMaxs.z), Vector(baseMaxs.x, baseMins.y, baseMaxs.z),
            Vector(baseMins.x, baseMaxs.y, baseMaxs.z), Vector(baseMaxs.x, baseMaxs.y, baseMaxs.z),
        }
    end

    local size = baseMaxs - baseMins
    local sx, sy, sz = math.max(size.x, 0.2), math.max(size.y, 0.2), math.max(size.z, 0.2)
    local chosenAng = Angle(0, 0, 0)
    local magIsDrum = false

    if def.cat == "mag" then
        local axes = {
            { idx = 1, len = sx },
            { idx = 2, len = sy },
            { idx = 3, len = sz },
        }
        table.sort(axes, function(a, b) return a.len < b.len end)
        local thinIdx, wideIdx, longIdx = axes[1].idx, axes[2].idx, axes[3].idx
        magIsDrum = (axes[2].len <= axes[1].len * 1.15)
        local wantLong = isRot and Vector(1, 0, 0) or Vector(0, 0, 1)
        local wantWide = isRot and Vector(0, 0, 1) or Vector(1, 0, 0)
        local eList = { Vector(1, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1) }
        local eLong, eWide, eThin = eList[longIdx], eList[wideIdx], eList[thinIdx]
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
                        chosenAng = a; found = true; break
                    end
                end
                if found then break end
            end
            if found then break end
        end
        if not found then chosenAng = isRot and Angle(90, 0, 0) or Angle(0, 0, 0) end
    elseif isRot then
        local gearFaceX = (sx <= sy * 1.12)
        if isGear then chosenAng = gearFaceX and Angle(0, 0, 90) or Angle(90, 0, 0)
        elseif sx >= sy then chosenAng = Angle(90, 0, 0)
        else chosenAng = Angle(0, 0, 90) end
    end

    -- Поворачиваем РЕАЛЬНЫЕ вершины меша и считаем точный габарит в плоскости камеры!
    -- (Для liveAsm габарит уже в мировых координатах с учётом baseAng!)
    local rotPts = {}
    local rmin, rmax
    for i = 1, #samplePts do
        local p = samplePts[i]
        local v = Vector(p.x, p.y, p.z)
        if not liveAsm then v:Rotate(chosenAng) end
        rotPts[i] = v
        if not rmin then
            rmin = Vector(v.x, v.y, v.z); rmax = Vector(v.x, v.y, v.z)
        else
            if v.x < rmin.x then rmin.x = v.x end; if v.y < rmin.y then rmin.y = v.y end; if v.z < rmin.z then rmin.z = v.z end
            if v.x > rmax.x then rmax.x = v.x end; if v.y > rmax.y then rmax.y = v.y end; if v.z > rmax.z then rmax.z = v.z end
        end
    end
    local rSize = rmax - rmin
    sx, sy, sz = math.max(rSize.x, 0.2), math.max(rSize.y, 0.2), math.max(rSize.z, 0.2)
    local gearFaceX = (sx <= sy * 1.12)
    local isWide = (sx > sy * 1.35 and sx > sz * 1.35) or (sy > sx * 1.35 and sy > sz * 1.35) or (def.cat == "weapon" and not def.isGrenade)

    local dir
    if def.cat == "mag" then
        dir = magIsDrum and Vector(0.68, 0.85, 0.22) or Vector(0.14, 1.0, 0.06)
    elseif isSmallHead then
        dir = gearFaceX and Vector(0.92, 0.36, 0.16) or Vector(0.36, 0.92, 0.16)
    elseif isGear then
        local back = (def.cat == "backpack") and -1 or 1
        dir = gearFaceX and Vector(back * 0.98, 0.18, 0.06) or Vector(0.18, back * 0.98, 0.06)
    elseif def.isSpeedloader then
        dir = Vector(0.24, 0.24, 1.40)
    elseif isWide then
        dir = (sy > sx * 1.2) and Vector(1, 0, 0.08) or Vector(0, 1, 0.08)
    else
        dir = Vector(1, 0.85, 0.42)
    end
    local function computeViewForDir(testDir)
        local d = Vector(testDir.x, testDir.y, testDir.z)
        d:Normalize()
        local r = Vector(0, 0, 1):Cross(d)
        if r:LengthSqr() < 0.01 then r = Vector(1, 0, 0) else r:Normalize() end
        local u = d:Cross(r); u:Normalize()
        local mnR, mxR, mnU, mxU, mnD, mxD
        for i = 1, #rotPts do
            local v = rotPts[i]
            local dr = v:Dot(r)
            local du = v:Dot(u)
            local dd = v:Dot(d)
            if not mnR then
                mnR, mxR, mnU, mxU, mnD, mxD = dr, dr, du, du, dd, dd
            else
                if dr < mnR then mnR = dr end; if dr > mxR then mxR = dr end
                if du < mnU then mnU = du end; if du > mxU then mxU = du end
                if dd < mnD then mnD = dd end; if dd > mxD then mxD = dd end
            end
        end
        local ctr = r * ((mnR + mxR) * 0.5) + u * ((mnU + mxU) * 0.5) + d * ((mnD + mxD) * 0.5)
        local pW = math.max(mxR - mnR, 0.2)
        local pH = math.max(mxU - mnU, 0.2)
        local fD = math.max(0, mxD - ((mnD + mxD) * 0.5))
        return d, r, u, ctr, pW, pH, fD
    end

    local dir, right, up, center, projW, projH, frontDepth = computeViewForDir(dir)

    -- Размер RT строго под соотношение сторон ячейки предмета (dw × dh)
    local dw = math.max(1, isRot and (def.h or 1) or (def.w or 1))
    local dh = math.max(1, isRot and (def.w or 1) or (def.h or 1))
    local rtW, rtH = 192, 192
    if dw > dh then
        rtW = 256; rtH = math.Clamp(math.Round(256 * dh / dw), 96, 256)
    elseif dh > dw then
        rtH = 256; rtW = math.Clamp(math.Round(256 * dw / dh), 96, 256)
    end

    -- Точный FOV Source Engine (Hor+ от базы 4:3)
    local fov = 24
    local tv = math.tan(math.rad(fov * 0.5)) * (3 / 4)
    local th = tv * (rtW / rtH)
    local fill = (def.cat == "mag" or isMwAttachMdl) and 0.90 or 0.88
    local dist = math.max((projH * 0.5) / (tv * fill), (projW * 0.5) / (th * fill)) + frontDepth + 0.35
    local camPos = center + dir * math.max(dist, 1.5)
    local camAng = (center - camPos):Angle()

    -- Цвет фона идентичен смешанному фону ячейки (0 проблем с DX9-альфой!)
    local bg = ItemBgColor(def)
    local ba = (bg.a or 255) / 255
    local br = math.Round(9 * (1 - ba) + bg.r * ba)
    local bgc = math.Round(10 * (1 - ba) + bg.g * ba)
    local bb = math.Round(10 * (1 - ba) + bg.b * ba)

    local crc = util.CRC and util.CRC(key) or tostring(math.random(1, 999999))
    local rtName = "zdf_ti_ic7_" .. crc
    local flags = bit and bit.bor and bit.bor(4, 8) or 0
    local rt = GetRenderTargetEx(rtName, rtW, rtH,
        RT_SIZE_NO_CHANGE, MATERIAL_RT_DEPTH_SEPARATE, flags, 0, IMAGE_FORMAT_RGBA8888)
    if not rt then rtMatCache[key] = false; return end

    if not liveAsm then
        bakeEnt:SetPos(Vector(0, 0, 0))
        bakeEnt:SetAngles(chosenAng)
        bakeEnt:SetColor(color_white)
        if bakeEnt.SetupBones then pcall(bakeEnt.SetupBones, bakeEnt) end
    end

    local isMagMdl = (def.cat == "mag")
    local function drawPass(cr, cg, cb, cPos, cAng, cCtr)
        render.Clear(cr, cg, cb, 255, true, true)
        render.ClearDepth()
        cam.Start3D(cPos, cAng, fov, 0, 0, rtW, rtH, 0.5, 1024)
            render.SuppressEngineLighting(true)
            render.SetLightingOrigin(cCtr)
            if isMagMdl or liveAsm then
                -- Усиленная студийная подсветка, чтобы тёмный воронёный металл магазинов и ARC9 EFT стволов чётко читался
                render.ResetModelLighting(1.05, 1.07, 1.09)
                render.SetModelLighting(BOX_TOP,    1.35, 1.35, 1.32)
                render.SetModelLighting(BOX_BOTTOM, 0.90, 0.92, 0.95)
                render.SetModelLighting(BOX_FRONT,  1.32, 1.32, 1.32)
                render.SetModelLighting(BOX_BACK,   1.12, 1.15, 1.18)
                render.SetModelLighting(BOX_LEFT,   1.12, 1.15, 1.18)
                render.SetModelLighting(BOX_RIGHT,  1.12, 1.15, 1.18)
            else
                render.ResetModelLighting(0.88, 0.90, 0.89)
                render.SetModelLighting(BOX_TOP,    1.00, 1.00, 0.98)
                render.SetModelLighting(BOX_BOTTOM, 0.72, 0.74, 0.76)
                render.SetModelLighting(BOX_FRONT,  1.00, 1.00, 1.00)
                render.SetModelLighting(BOX_BACK,   0.88, 0.90, 0.92)
                render.SetModelLighting(BOX_LEFT,   0.84, 0.86, 0.88)
                render.SetModelLighting(BOX_RIGHT,  0.84, 0.86, 0.88)
            end
            render.SetColorModulation(1, 1, 1)
            render.SetBlend(1)
            -- Запрещаем DX9-шейдерам ($phong/$envmapmask) перезаписывать альфа-канал RT нулём!
            if render.OverrideAlphaWriteEnable then render.OverrideAlphaWriteEnable(true, false) end
            if liveAsm and liveAsm.draw then
                liveAsm.draw()
            else
                bakeEnt:DrawModel()
            end
            if render.OverrideAlphaWriteEnable then render.OverrideAlphaWriteEnable(false) end
            render.SuppressEngineLighting(false)
        cam.End3D()
    end

    -- 2D пиксельный авто-зум с фильтрацией одиночных выбросов/шума (строки и колонки с < 2 пикселями при fine игнорируются!)
    local function scanChromaBBox(fine)
        render.CapturePixels()
        local stepX = fine and 2 or math.max(2, math.floor(rtW / 44))
        local stepY = fine and 2 or math.max(2, math.floor(rtH / 44))
        local diffMin = (liveAsm and fine) and 56 or 36
        local rowHits, colHits = {}, {}
        local totalHits = 0
        local minX, maxX, minY, maxY
        for py = 0, rtH - 1, stepY do
            for px = 0, rtW - 1, stepX do
                local pr, pg, pb = render.ReadPixel(px, py)
                if pr and pg and pb then
                    local diff = math.abs(pr - 255) + pg + math.abs(pb - 255)
                    if diff > diffMin then
                        totalHits = totalHits + 1
                        rowHits[py] = (rowHits[py] or 0) + 1
                        colHits[px] = (colHits[px] or 0) + 1
                        if not minX or px < minX then minX = px end
                        if not maxX or px > maxX then maxX = px end
                        if not minY or py < minY then minY = py end
                        if not maxY or py > maxY then maxY = py end
                    end
                end
            end
        end
        if not minX or totalHits < 2 then return nil, nil, nil, nil end
        -- Отсекаем одиночные шумовые пиксели/шейдерный мусор на краях (частая причина отдаления Glock без магазина!)
        if fine and totalHits >= 16 then
            local minRow = (totalHits >= 60) and 2 or 1
            local minCol = (totalHits >= 60) and 2 or 1
            local fMinX, fMaxX, fMinY, fMaxY
            for py, cnt in pairs(rowHits) do
                if cnt >= minRow then
                    if not fMinY or py < fMinY then fMinY = py end
                    if not fMaxY or py > fMaxY then fMaxY = py end
                end
            end
            for px, cnt in pairs(colHits) do
                if cnt >= minCol then
                    if not fMinX or px < fMinX then fMinX = px end
                    if not fMaxX or px > fMaxX then fMaxX = px end
                end
            end
            if fMinX and fMaxX and fMinY and fMaxY and fMaxX > fMinX and fMaxY > fMinY then
                return fMinX, fMaxX, fMinY, fMaxY
            end
        end
        return minX, maxX, minY, maxY
    end

    local finalPos, finalAng, finalCtr = camPos, camAng, center
    local statStr = "base"
    local pushed = false
    local ok = pcall(function()
        render.PushRenderTarget(rt)
        pushed = true
        if liveAsm then
            -- Чистый левый профиль Vector(0, 1, 0.02): дуло всегда смотрит влево, как у всех MW/EFT иконок!
            -- Проверенный авто-зум HUB-V5.7.2 (6 итераций) + фильтр шумовых пикселей в scanChromaBBox.
            local bestDir = Vector(0, 1, 0.02)
            local rad = math.max(rSize:Length() * 0.5, 14.0)
            local pDist = math.Clamp(rad * 2.2, 20.0, 220.0)   -- было 85.0: пистолет без магазина из-за этого уезжал в даль
            local targetW = (E.LiveIcons and E.LiveIcons.GetFill and E.LiveIcons.GetFill()) or 0.92
            local targetH = math.Clamp(targetW - 0.04, 0.66, 0.92)
            if isRot then
                targetW, targetH = targetH, targetW
            end
            dir, right, up, center, projW, projH, frontDepth = computeViewForDir(bestDir)
            -- Если сборщик дал реальное направление дула (MW Base), гарантируем что дуло смотрит ВЛЕВО!
            if liveAsm.muzzleDir and liveAsm.muzzleDir:Dot(right) > 0.1 then
                bestDir = Vector(-bestDir.x, -bestDir.y, bestDir.z)
                dir, right, up, center, projW, projH, frontDepth = computeViewForDir(bestDir)
            end
            local curCtr = center
            local curDist = pDist
            local curPos = curCtr + dir * curDist
            local curAng = (curCtr - curPos):Angle()
            for iter = 1, 6 do
                drawPass(255, 0, 255, curPos, curAng, curCtr)
                local x0, x1, y0, y1 = scanChromaBBox(iter >= 2)
                if not x0 then
                    curDist = math.min(curDist * 1.75, 650.0)
                    curPos = curCtr + dir * curDist
                    curAng = (curCtr - curPos):Angle()
                    statStr = string.format("live-miss%d d=%.0f", iter, curDist)
                else
                    local touchesEdge = (x0 <= 1 or x1 >= rtW - 2 or y0 <= 1 or y1 >= rtH - 2)
                    local occW = math.max(0.02, (x1 - x0 + 1) / rtW)
                    local occH = math.max(0.02, (y1 - y0 + 1) / rtH)
                    local cxF = ((x0 + x1) * 0.5) / rtW
                    local cyF = ((y0 + y1) * 0.5) / rtH
                    local shiftR = (cxF - 0.5) * 2 * curDist * th
                    local shiftU = (0.5 - cyF) * 2 * curDist * tv
                    curCtr = curCtr + right * shiftR + up * shiftU
                    if touchesEdge then
                        curDist = math.min(curDist * 1.35, 650.0)
                    else
                        local zoom = math.Clamp(math.min(targetW / occW, targetH / occH), 0.25, 8.0)
                        curDist = math.Clamp(curDist / zoom, 6.0, 650.0)
                    end
                    curPos = curCtr + dir * curDist
                    curAng = (curCtr - curPos):Angle()
                    statStr = string.format("live%d occ=%.2fx%.2f d=%.0f%s", iter, occW, occH, curDist, touchesEdge and " EDGE" or "")
                    if not touchesEdge and math.abs(math.max(occW / targetW, occH / targetH) - 1.0) < 0.035
                        and math.abs(cxF - 0.5) < 0.02 and math.abs(cyF - 0.5) < 0.02 then
                        break
                    end
                end
            end
            finalPos, finalAng, finalCtr = curPos, curAng, curCtr
        else
            -- Для 3D-оружия (CS:S и любые w_*.mdl) автоматически сравниваем два боковых ракурса по реальным пикселям,
            -- чтобы ни один ствол или нож гарантированно не оказался повёрнутым дулом/лезвием прямо в камеру!
            if isWeapon3D then
                local rad = math.max(rSize:Length() * 0.5, 1.0)
                local probeDist = rad / (math.min(tv, th) * 0.80) + rad + 1.0
                local bestDir, bestArea = dir, -1
                for _, cand in ipairs({ Vector(0, 1, 0.08), Vector(1, 0, 0.08) }) do
                    local dT = Vector(cand.x, cand.y, cand.z); dT:Normalize()
                    local pPos = center + dT * probeDist
                    drawPass(255, 0, 255, pPos, (center - pPos):Angle(), center)
                    local ax0, ax1, ay0, ay1 = scanChromaBBox(false)
                    local area = (ax0 and ax1 and ay0 and ay1) and ((ax1 - ax0 + 1) * (ay1 - ay0 + 1)) or 0
                    if area > bestArea then
                        bestArea = area
                        bestDir = cand
                    end
                end
                dir, right, up, center, projW, projH, frontDepth = computeViewForDir(bestDir)
                dist = math.max((projH * 0.5) / (tv * fill), (projW * 0.5) / (th * fill)) + frontDepth + 0.35
                camPos = center + dir * math.max(dist, 1.5)
                camAng = (center - camPos):Angle()
                finalPos, finalAng, finalCtr = camPos, camAng, center
            end
            -- Проход 1: замер по реальным пикселям на хром-ключе
            drawPass(255, 0, 255, camPos, camAng, center)
            local x0, x1, y0, y1 = scanChromaBBox(false)
            if not x0 then
                local farDist = math.max(dist * 3.0, 24)
                local farPos = center + dir * farDist
                drawPass(255, 0, 255, farPos, (center - farPos):Angle(), center)
                x0, x1, y0, y1 = scanChromaBBox(false)
                if x0 then dist = farDist; camPos = farPos end
            end
            if x0 and x1 and y0 and y1 then
                local occW = math.max(0.02, (x1 - x0) / rtW)
                local occH = math.max(0.02, (y1 - y0) / rtH)
                if occW < 0.95 or occH < 0.95 then
                    local cxF = ((x0 + x1) * 0.5) / rtW
                    local cyF = ((y0 + y1) * 0.5) / rtH
                    local curOcc = math.max(occW, occH)
                    local effD = math.max(1.0, dist - frontDepth)
                    local shiftR = (cxF - 0.5) * 2 * effD * th
                    local shiftU = (0.5 - cyF) * 2 * effD * tv
                    finalCtr = center + right * shiftR + up * shiftU
                    local targetOcc = (def.cat == "mag" or isMwAttachMdl) and 0.84 or 0.82
                    local zoom = math.Clamp(targetOcc / curOcc, 0.30, 8.5)
                    local newDist = math.max(1.2, effD / zoom + frontDepth)
                    finalPos = finalCtr + dir * newDist
                    finalAng = (finalCtr - finalPos):Angle()
                    statStr = string.format("occ=%.2fx%.2f zoom=%.2f rt=%dx%d", occW, occH, zoom, rtW, rtH)
                else
                    statStr = string.format("skip-bg occ=%.2fx%.2f rt=%dx%d", occW, occH, rtW, rtH)
                end
            else
                statStr = string.format("no-px rt=%dx%d", rtW, rtH)
            end
        end
        -- Проход 2 (финал): ровно в цвет фона ячейки!
        drawPass(br, bgc, bb, finalPos, finalAng, finalCtr)
    end)
    if render.OverrideAlphaWriteEnable then render.OverrideAlphaWriteEnable(false) end
    render.SuppressEngineLighting(false)
    if pushed then pcall(render.PopRenderTarget) end
    rtBakeStats[key] = statStr
    if not ok then rtMatCache[key] = false; return end

    local mat = CreateMaterial(rtName .. "_mat", "UnlitGeneric", {
        ["$basetexture"] = rt:GetName(),
        ["$vertexcolor"] = 1,
        ["$vertexalpha"] = 1,
        ["$nolod"] = 1,
    })
    rtMatCache[key] = (mat and not mat:IsError()) and mat or false
end

local function ProcessBakeQueue(maxPerFrame)
    local count = 0
    local lim = maxPerFrame or 3
    while #rtBakeQueue > 0 and count < lim do
        local entry = table.remove(rtBakeQueue, 1)
        rtPendingMap[entry.key] = nil
        pcall(BakeSingleModel, entry)
        count = count + 1
        if entry.liveArc9 then break end -- не более 1 полной 3D-сборки ARC9 за кадр (ноль фризов!)
    end
end

-- Фолбэк 2D-иконки: сначала по def, затем по классу оружия (E.WEAPON_ICONS).
-- Нужен, когда 3D-запекание для ствола недоступно/провалилось: ячейка не должна
-- оставаться пустой (жалоба «пустая ячейка у Glock 17»).
local function FallbackIconMat(def, itemId)
    local mat = E.GetIconMaterial and E.GetIconMaterial(def) or nil
    if mat then return mat end
    local cls = (E.WeaponClassOf and itemId and E.WeaponClassOf(itemId)) or (def and def.cls) or nil
    if cls and E.WEAPON_ICONS and E.WEAPON_ICONS[cls] then
        local path = string.gsub(E.WEAPON_ICONS[cls], "^materials/", "")
        local m = Material(path, "smooth")
        if m and not m:IsError() then return m end
    end
    return nil
end

local function DrawItemVisual(parent, itemId, def, x, y, w, h, rot, alpha, clip, item, isTraderCard)
    if not def then return end
    if clip and (y + h <= Y(clip[2]) or y >= Y(clip[4])) then return end
    local isRot = (rot and def.w ~= def.h) and true or false
    local liveBase = nil
    local li = E.LiveIcons
    if li and li.GetLiveBase then
        local lb = li.GetLiveBase(itemId, def)
        if lb and (not isTraderCard or (li.HasCustomState and li.HasCustomState(item)) or (li.GetMode and li.GetMode() >= 2)) then
            liveBase = lb
        end
    end
    -- Если модели ствола нет на клиенте (или она битая), реnder в RT даёт пустую
    -- текстуру: ячейка выглядит ПУСТОЙ, хотя запекание «успешно». Такие стволы
    -- (напр. Glock 17) рисуем 2D-PNG вместо 3D.
    local modelOk = true
    if def.model and def.model ~= "" and util and util.IsValidModel then
        modelOk = util.IsValidModel(def.model) and true or false
    end
    local useLive = (liveBase ~= nil) and modelOk
    -- MW-пистолеты: 3D-иконка отключена (zdf_ti_mw_pistols 0). Показываем 2D-иконку предмета,
    -- а если её в аддоне нет — аккуратную текстовую плашку, но НЕ запекаем 3D-модель
    -- (у mg_base пистолеты лежат в файле заваленными, иконка получается кривой).
    local mwPistol2D = false
    if not useLive and E.LiveIcons and (E.LiveIcons.IsMwNo3D or E.LiveIcons.IsMwPistol) then
        local pcls = (E.WeaponClassOf and E.WeaponClassOf(itemId)) or def.cls
        local psw = (weapons and weapons.GetStored and pcls) and weapons.GetStored(pcls) or nil
        local chk = E.LiveIcons.IsMwNo3D or E.LiveIcons.IsMwPistol
        mwPistol2D = chk(pcls, def, psw) and true or false
    end
    if not useLive then
        local mat = FallbackIconMat(def, itemId)
        if mat then
            DrawItemIcon(mat, x, y, w, h, rot, alpha, def)
            return
        end
        if mwPistol2D then
            local a = (alpha or 255) / 255
            draw.RoundedBox(4, x, y, w, h, Color(16, 17, 20, math.Round(150 * a)))
            surface.SetDrawColor(70, 72, 78, math.Round(200 * a))
            surface.DrawOutlinedRect(x, y, w, h, 1)
            local nm = fitText and fitText(def.name or def.cls or "?", "ZDF_Ext_Tiny", w - 8) or (def.name or "?")
            draw.SimpleText(nm, "ZDF_Ext_Tiny", x + w * 0.5, y + h * 0.5,
                Color(214, 218, 226, math.Round(235 * a)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            return
        end
        if not def.model or def.model == "" then return end
        if not modelOk then return end   -- модели нет: 3D не запекаем, остаёмся на PNG
    end
    local key = useLive and E.LiveIcons.BuildKey(itemId, item, isRot, def) or (tostring(itemId or def.id or def.attId or def.model) .. (isRot and ":R" or ":N"))
    local cached = rtMatCache[key]
    if cached == nil then
        if not rtPendingMap[key] then
            rtPendingMap[key] = true
            rtBakeQueue[#rtBakeQueue + 1] = { key = key, itemId = itemId, def = def, isRot = isRot, item = item, liveArc9 = useLive, liveBase = liveBase }
        end
        -- Пока живая 3D-иконка запекается в очереди (1 кадр), временно показываем штатную PNG, чтобы ячейка не мигала пустой!
        local mat = FallbackIconMat(def, itemId)
        if mat then DrawItemIcon(mat, x, y, w, h, rot, alpha, def) end
        return
    end
    if cached == false then
        -- запекание не удалось: показываем PNG по классу, а не пустую ячейку
        local mat = FallbackIconMat(def, itemId)
        if mat then DrawItemIcon(mat, x, y, w, h, rot, alpha, def) end
        return
    end
    -- Сохраняем реальное соотношение сторон запечённой текстуры (2×1 пистолет/автомат в квадратном HOLSTER/SELL_DECK больше НЕ сжимается!)
    local tw = math.max(1, cached:Width() or 1)
    local th = math.max(1, cached:Height() or 1)
    local asp = tw / th
    local iw, ih = w, w / asp
    if ih > h then ih, iw = h, h * asp end
    surface.SetMaterial(cached)
    surface.SetDrawColor(255, 255, 255, alpha or 255)
    surface.DrawTexturedRect(x + (w - iw) * 0.5, y + (h - ih) * 0.5, iw, ih)
end

E.DrawItemVisual = DrawItemVisual
E.ProcessIconBakeQueue = ProcessBakeQueue

-- ── Подсветка совместимости (оружие ↔ магазины ↔ патроны ↔ обвесы/плиты) ──
local COMPAT_PALETTE = {
    att    = { line = Color(108, 244, 152, 210), bg = Color(24, 78, 42, 72),   badge = Color(210, 255, 222), tag = "ОБВ" },
    mag    = { line = Color(245, 204, 92, 210),  bg = Color(86, 68, 20, 72),   badge = Color(255, 232, 155), tag = "МАГ" },
    weapon = { line = Color(245, 204, 92, 210),  bg = Color(86, 68, 20, 72),   badge = Color(255, 232, 155), tag = "ОРУЖ" },
    ammo   = { line = Color(98, 204, 248, 210),  bg = Color(22, 68, 92, 72),   badge = Color(195, 238, 255), tag = "ПАТР" },
}

local function BuildCompatMatcher(item)
    if not istable(item) or not isstring(item.id) then return nil end
    local def = E.GetDef and E.GetDef(item.id) or nil
    if not def then return nil end
    local attMc = (A and A.BuildCompatMatcher) and A.BuildCompatMatcher(item) or nil
    local isWep = def.cat == "weapon" and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility"
    local isMag = E.IsMagItem and E.IsMagItem(item.id)
    local isAmmo = def.cat == "ammo" and not def.isSpeedloader and def.ammoType ~= "Grenade" and def.ammoType ~= "__ACTIVE__" and def.caliber ~= nil
    local gSlots = E.GetGearSlots and E.GetGearSlots(item.id)
    local isCarrier = (def.cat == "armor" or def.slot == "helmet") and istable(gSlots) and #gSlots > 0
    local isMod = (def.cat == "plate" or def.cat == "helm_att")
    if not attMc and not isWep and not isMag and not isAmmo and not isCarrier and not isMod then return nil end

    local wepCls = isWep and (E.WeaponClassOf and E.WeaponClassOf(item.id) or def.cls) or nil
    local wepCal = isWep and def.realCal or nil
    local magCls = isMag and (E.MagWeaponOf and E.MagWeaponOf(item.id)) or nil
    local magCal = isMag and def.realCal or nil
    local feedFn = E.CanAmmoFeedCaliber
    local unpackFn = E.CanUnpackFeedCaliber
    local function ammoMatchesCal(aDef, cal)
        if not aDef or not cal then return false end
        if feedFn and feedFn(aDef, cal) then return true end
        if unpackFn and unpackFn(aDef, cal) then return true end
        return false
    end

    return function(other)
        if not istable(other) or not isstring(other.id) then return false end
        if attMc and attMc.matches and attMc.matches(other) then return "att" end
        local od = E.GetDef and E.GetDef(other.id) or nil
        if not od then return false end
        if isCarrier and E.GearSlotAllows then
            for _, sl in ipairs(E.GetGearSlots(item.id) or {}) do
                if E.GearSlotAllows(item.id, sl.key, other.id) then return "att" end
            end
        elseif isMod and E.GetGearSlots and E.GearSlotAllows and (od.cat == "armor" or od.slot == "helmet") then
            for _, sl in ipairs(E.GetGearSlots(other.id) or {}) do
                if E.GearSlotAllows(other.id, sl.key, item.id) then return "att" end
            end
        end
        if isWep then
            local mOk = E.IsMagItem and E.IsMagItem(other.id) and wepCls and ((E.AreMagsCompatible and E.AreMagsCompatible(other.id, wepCls)) or (E.MagWeaponOf(other.id) == wepCls))
            if mOk then return "mag" end
            if wepCal and od.cat == "ammo" and not od.isSpeedloader and od.ammoType ~= "__ACTIVE__" and od.ammoType ~= "Grenade" and ammoMatchesCal(od, wepCal) then return "ammo" end
        elseif isMag then
            if od.cat == "weapon" and not od.isGrenade and od.tierKey ~= "melee" and od.tierKey ~= "utility" then
                local oc = E.WeaponClassOf and E.WeaponClassOf(other.id) or od.cls
                local wOk = oc and ((E.AreMagsCompatible and E.AreMagsCompatible(item.id, oc)) or (magCls and oc == magCls))
                if wOk then return "weapon" end
            end
            if magCal and od.cat == "ammo" and not od.isSpeedloader and od.ammoType ~= "__ACTIVE__" and od.ammoType ~= "Grenade" and ammoMatchesCal(od, magCal) then return "ammo" end
        elseif isAmmo then
            if E.IsMagItem and E.IsMagItem(other.id) and od.realCal and ammoMatchesCal(def, od.realCal) then return "mag" end
            if od.cat == "weapon" and not od.isGrenade and od.tierKey ~= "melee" and od.tierKey ~= "utility" and od.realCal and ammoMatchesCal(def, od.realCal) then return "weapon" end
        end
        return false
    end
end

-- Координаты слотов экипировки 1-в-1 как в tarkov_inventory
local EQUIP_DEF = {
    { slot = "headset",   label = "EARPIECE",   x = 66,  y = 148, w = 127, h = 127, sil = "earpiece" },
    { slot = "helmet",    label = "HEADWEAR",   x = 250, y = 148, w = 127, h = 127, sil = "headwear" },
    { slot = "facecover", label = "FACE COVER", x = 434, y = 148, w = 127, h = 127, sil = "facecover" },
    { slot = "armband",   label = "ARMBAND",    x = 66,  y = 314, w = 127, h = 47,  sil = "armband" },
    { slot = "armor",     label = "BODY ARMOR", x = 250, y = 314, w = 127, h = 127, sil = "bodyarmor" },
    { slot = "eyewear",   label = "EYEWEAR",    x = 434, y = 314, w = 127, h = 127, sil = "eyewear" },
    { slot = "nvg",       label = "NVG",        x = 66,  y = 386, w = 127, h = 55,  sil = "eyewear" },
    { slot = "primary1",  label = "ON SLING",   x = 66,  y = 482, w = 311, h = 127, sil = "rifle" },
    { slot = "pistol",    label = "HOLSTER",    x = 434, y = 482, w = 127, h = 127, sil = "holster" },
    { slot = "primary2",  label = "ON BACK",    x = 66,  y = 652, w = 311, h = 127, sil = "rifle" },
    { slot = "melee",     label = "SHEATH",     x = 434, y = 652, w = 127, h = 127, sil = "scabbard" },
}

-- ── Состояние экрана ──
local screen = nil
local activeTab = "gear" -- "gear" | "trader" | "sell"
local midScroll, midScrollMax = 0, 0
local rightScroll, rightScrollMax = 0, 0
local leftScroll, leftScrollMax = 0, 0
local drag = nil         -- { from, uid, item, isSlot, slotId, rot, offer }
local ctxMenu = nil      -- { x, y, w, h, items = {...}, sub = nil, parent = ... }
local caseWins = {}      -- { { uid, x, y, openT, drag = nil }, ... }
local clickTrack = { uid = nil, t = 0 }
local lastHoverHit = nil
local activeCompat = nil
local activeCompatUid = nil
local activeCompatSrc = nil

-- Состояние торговли и продажи (100% EFT surface.* внутри ZDF_TarkovScreen)
local traderCat = "all"
local traderSearch = ""
local traderSearchEntry = nil
local sellSelected = {}  -- [uid] = { from = gridName, item = it, val = price }
local sellClickCand = nil

local TRADER_CATS = {
    { "all", "Всё" },        { "weapon", "Оружие" },   { "melee", "Ножи" },       { "grenade", "Гранаты" },
    { "mag", "Магазины" },   { "attachment", "Обвесы" }, { "armor", "Броня" },    { "rig", "Разгрузки" },
    { "backpack", "Рюкзаки" }, { "med", "Медицина" },  { "food", "Еда" },         { "ammo", "Патроны" },
}
local TRADER_CAT_ORDER = {
    weapon = 1, melee = 2, grenade = 3, armor = 4, rig = 5, backpack = 6,
    mag = 7, attachment = 8, ammo = 9, med = 10, food = 11, loot = 12,
}
local ALLOWED_BUY_TARGETS = { stash = true, backpack = true, rig = true, pockets = true, pouch = true }

-- Состояние вкладки «БАРАХОЛКА» (в таблице E.FleaState, чтобы не раздувать locals!)
E.FleaState = E.FleaState or { cat = "all", sortMode = "price_asc", data = nil, cats = {
    { "all", "Всё" },       { "weapon", "Оружие" },    { "melee", "Ножи" },     { "grenade", "Гранаты" },
    { "mag", "Магазины" },  { "attachment", "Обвесы" }, { "armor", "Броня" },   { "rig", "Разгрузки" },
    { "backpack", "Рюкзаки" }, { "case", "Кейсы" },    { "med", "Медицина" },   { "food", "Еда" },
    { "ammo", "Патроны" },  { "loot", "Хлам" },
} }
if not E._FleaNetHooked then
    E._FleaNetHooked = true
    net.Receive("ZDF_Ext_FleaList", function()
        local len = net.ReadUInt(32)
        local raw = (len > 0) and net.ReadData(len) or ""
        local js = (raw ~= "") and util.Decompress(raw) or "{}"
        local tbl = util.JSONToTable(js or "{}") or {}
        E.FleaState.data = {
            stockNum   = tonumber(tbl.stockNum) or 1,
            rerollCost = tonumber(tbl.rerollCost) or 850,
            items      = istable(tbl.items) and tbl.items or {},
        }
    end)
end

-- Hit-области текущего кадра
local hitTabRects = {}
local hitBackRect = nil
local hitTakeAllRect = nil
local hitSortBtns = {}
local hitZones = {}       -- { gridName, grid, pIdx, x, y, cols, rows, cell, clip }
local hitItemRects = {}   -- { from, item, isSlot, slotId, x, y, w, h, clip, inWin, isTrader, offer }
local hitSlotRects = {}   -- { slotId, x, y, w, h, clip }
local hitCaseRects = {}   -- { idx, win, x, y, w, h, closeRect, titleRect, sortRect }
local hitTraderCatBtns = {}
local hitTraderRerollBtn = nil
local hitSellDeckRect = nil
local hitSellDeckItems = {}
local hitHealthLimbRects = {}
local hitSellBtn = nil
local hitSellClearBtn = nil
local hitSellJunkBtn = nil

local LEFT_CLIP      = { 12, 48, 615, 948 }
local MID_CLIP       = { 622, 48, 1222, 948 }
local RIGHT_CLIP     = { 1232, 48, 1908, 1044 }
local TRADER_CLIP    = { 1232, 166, 1908, 1044 }
local SELL_DECK_CLIP = { 20, 104, 606, 836 }

local function GetSellRatio()
    return math.Clamp((E.CV and E.CV.buySellRatio and E.CV.buySellRatio:GetFloat()) or 0.42, 0.2, 0.95)
end

local function GetTraderData()
    return E.TraderData or { items = {}, stockNum = 1, rerollCost = 450 }
end

local function GetBarterStatus(prof, barter)
    local grids = { "stash", "backpack", "rig", "pockets", "pouch" }
    local okAll = true
    local rows = {}
    for _, req in ipairs(barter or {}) do
        local have = 0
        for _, gn in ipairs(grids) do
            local g = prof and G.GetContainer and G.GetContainer(prof, gn) or nil
            if g and g.items then
                for _, it in ipairs(g.items) do
                    if it.id == req.id then have = have + (tonumber(it.amt) or 1) end
                end
            end
        end
        local need = math.max(1, tonumber(req.amt) or 1)
        if have < need then okAll = false end
        local rd = E.GetDef and E.GetDef(req.id) or nil
        rows[#rows + 1] = {
            name = (rd and rd.name) or req.id,
            have = have,
            need = need,
            ok = have >= need,
        }
    end
    return okAll, rows
end

local function BuildOfferItem(off)
    local d = E.GetDef and E.GetDef(off.id) or nil
    if not d then return nil, nil end
    local it = {
        id = off.id,
        uid = "tr_" .. tostring(off.id),
        amt = off.amt or 1,
        rot = false,
        magAmmo = nil,
        isPreview = (d.cat == "mag") and true or nil,
        clipAmmo = (d.cat == "weapon") and (d.clipSize or 0) or nil,
        dur = (d.cat == "armor" or d.slot == "helmet") and 100 or nil,
        medRes = d.medMax or nil,
    }
    return it, d
end

local function SendTraderBuy(offId, targetName, gx, gy, rot, pIdx, isFlea)
    net.Start(isFlea and "ZDF_Ext_FleaBuy" or "ZDF_Ext_TraderBuy")
        net.WriteString(tostring(offId or ""))
        net.WriteString(tostring(targetName or ""))
        net.WriteUInt(math.Clamp(tonumber(gx) or 0, 0, 63), 6)
        net.WriteUInt(math.Clamp(tonumber(gy) or 0, 0, 63), 6)
        net.WriteBool(rot and true or false)
        net.WriteUInt(math.Clamp(tonumber(pIdx) or 1, 1, 63), 6)
    net.SendToServer()
end

local function PruneSellSelected(prof)
    if not prof then sellSelected = {}; return 0, 0 end
    local ratio = GetSellRatio()
    local valid = {}
    local cnt, total = 0, 0
    local sources = { "stash", "backpack", "rig", "pockets", "pouch" }
    for _, gn in ipairs(sources) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                if sellSelected[it.uid] then
                    local val = math.max(5, math.floor((E.GetItemValue and E.GetItemValue(it) or 10) * ratio))
                    valid[it.uid] = { from = gn, item = it, val = val }
                    cnt = cnt + 1
                    total = total + val
                end
            end
        end
    end
    sellSelected = valid
    return cnt, total
end

local function ToggleSellItem(fromName, it)
    if not it or not it.uid or fromName == "container" or fromName == "equip" or fromName == "trader" then return end
    if string.StartWith(tostring(fromName), "case:") then return end
    if sellSelected[it.uid] then
        sellSelected[it.uid] = nil
    else
        local ratio = GetSellRatio()
        local val = math.max(5, math.floor((E.GetItemValue and E.GetItemValue(it) or 10) * ratio))
        sellSelected[it.uid] = { from = fromName, item = it, val = val }
        if E.PlayUISound then E.PlayUISound("ui_click") end
    end
end

local function AddAllJunkToSell(prof)
    if not prof then return end
    local ratio = GetSellRatio()
    local added = 0
    for _, gn in ipairs({ "stash", "backpack", "rig", "pockets" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef and E.GetDef(it.id) or nil
                if d and d.cat == "loot" and not sellSelected[it.uid] then
                    sellSelected[it.uid] = {
                        from = gn,
                        item = it,
                        val = math.max(5, math.floor((E.GetItemValue and E.GetItemValue(it) or 10) * ratio)),
                    }
                    added = added + 1
                end
            end
        end
    end
    if added > 0 and E.PlayUISound then E.PlayUISound("ui_sort") end
end

local function SyncSearchVisibility()
    if IsValid(traderSearchEntry) then
        local show = (activeTab == "trader" or activeTab == "flea")
        traderSearchEntry:SetVisible(show)
        if not show and traderSearchEntry:HasFocus() then
            traderSearchEntry:KillFocus()
        end
    end
end

local function SwitchTab(newTab)
    if IsValid(E._HealthMedPicker) then E._HealthMedPicker:Remove(); E._HealthMedPicker = nil end
    local st = E.ClientState
    if (newTab == "trader" or newTab == "flea" or newTab == "sell") and not (st and st.inBunker) then
        newTab = "gear"
    end
    if newTab ~= "gear" and newTab ~= "health" and newTab ~= "tasks" and newTab ~= "trader" and newTab ~= "flea" and newTab ~= "sell" then
        newTab = "gear"
    end
    ctxMenu = nil
    drag = nil
    sellClickCand = nil
    if activeTab ~= newTab then
        activeTab = newTab
        leftScroll, midScroll, rightScroll = 0, 0, 0
        if newTab ~= "sell" then sellSelected = {} end
    end
    if newTab == "trader" then
        if E.TraderSearchQuery ~= nil then
            traderSearch = tostring(E.TraderSearchQuery)
            E.TraderSearchQuery = nil
            if IsValid(traderSearchEntry) then traderSearchEntry:SetValue(traderSearch) end
        end
        net.Start("ZDF_Ext_TraderReq"); net.SendToServer()
    elseif newTab == "flea" then
        if E.TraderSearchQuery ~= nil then
            traderSearch = tostring(E.TraderSearchQuery)
            E.TraderSearchQuery = nil
            if IsValid(traderSearchEntry) then traderSearchEntry:SetValue(traderSearch) end
        end
        net.Start("ZDF_Ext_FleaReq"); net.SendToServer()
    end
    SyncSearchVisibility()
end

local function SendAct(act, fn)
    -- Чужой сет: смотрим, но НИЧЕГО не отправляем (иначе действия ушли бы в свой профиль)
    if E.ViewProf and E.ViewProf._viewOnly then return end
    net.Start("ZDF_Ext_Action")
        net.WriteString(act)
        if fn then fn() end
    net.SendToServer()
end

local function InRect(r, mx, my)
    return r and mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h
end

local function InClip(clip, mx, my)
    if not clip then return true end
    return mx >= X(clip[1]) and mx <= X(clip[3]) and my >= Y(clip[2]) and my <= Y(clip[4])
end

local function GetProf()
    if E.ViewProf then return E.ViewProf end          -- режим «чужой сет» (только чтение)
    return E.ClientState and E.ClientState.prof or nil
end

local function GetGridData(gridName)
    local prof = GetProf()
    if not prof or not gridName then return nil end
    if gridName == "container" then
        return E.ClientState and E.ClientState.container and E.ClientState.container.grid or nil
    end
    if string.StartWith(gridName, "case:") then
        local c = G.FindCaseInProfile and G.FindCaseInProfile(prof, string.sub(gridName, 6)) or nil
        return c and c.inner or nil
    end
    return prof[gridName]
end

-- Построение карманов для любой сетки (включая многокарманные разгрузки!)
local function BuildPocketLayout(grid, cell, gap)
    local lay = (E.GetGridLayout and grid) and E.GetGridLayout(grid) or nil
    local pGap = (lay and not lay.single) and (gap or S(7)) or 0
    local rects, maxW, maxH = {}, 0, 0
    if lay and lay.pockets then
        for pIdx, pk in ipairs(lay.pockets) do
            local gw, gh, gx, gy = pk[1], pk[2], pk[3] or 0, pk[4] or 0
            local rx = gx * (cell + pGap)
            local ry = gy * (cell + pGap)
            local rw = gw * cell
            local rh = gh * cell
            rects[pIdx] = { idx = pIdx, rx = rx, ry = ry, gw = gw, gh = gh, rw = rw, rh = rh }
            maxW = math.max(maxW, rx + rw)
            maxH = math.max(maxH, ry + rh)
        end
    else
        local gw = math.max(1, grid and grid.w or 1)
        local gh = math.max(1, grid and grid.h or 1)
        rects[1] = { idx = 1, rx = 0, ry = 0, gw = gw, gh = gh, rw = gw * cell, rh = gh * cell }
        maxW, maxH = gw * cell, gh * cell
    end
    return rects, maxW, maxH, lay
end

-- Проверка вместимости drag над конкретной ячейкой
local function CanDropAt(z, gx, gy, rot)
    if not drag or drag.isSlot then
        -- Перетаскивание из слота экипировки тоже разрешаем в сетку (act == "unequip"!)
        if drag and drag.isSlot then
            if z.gridName == drag.slotId then return false, false end
            return true, false
        end
        return false, false
    end
    local it = drag.item
    local g = z.grid
    if not it or not g then return false, false end
    -- Для товара от торговца допускаются только личные контейнеры
    if drag.from == "trader" and not ALLOWED_BUY_TARGETS[z.gridName] then
        return false, false
    end
    -- Проверка правил контейнеров (подсумок / кейс / разгрузка / рекурсия)
    if drag.from ~= z.gridName then
        if G.GridAllowsItem and not G.GridAllowsItem(g, it.id) then return false, false end
        if string.StartWith(z.gridName, "case:") then
            local tUid = string.sub(z.gridName, 6)
            if it.uid == tUid or (it.inner and G.HasUidInside and G.HasUidInside(it.inner, tUid)) then
                return false, false
            end
        end
    end
    local d = E.GetDef and E.GetDef(it.id) or nil
    if not d then return false, false end
    local iw, ih = G.GetDims(it, rot)
    if z.lay and z.lay.pockets and z.lay.pockets[z.pIdx] then
        local pk = z.lay.pockets[z.pIdx]
        if gx < 1 or gy < 1 or gx + iw - 1 > pk[1] or gy + ih - 1 > pk[2] then return false, false end
    else
        if gx < 1 or gy < 1 or gx + iw - 1 > (g.w or 0) or gy + ih - 1 > (g.h or 0) then return false, false end
    end
    -- Проверка стака или пересечения
    for _, o in ipairs(g.items or {}) do
        if o.uid ~= it.uid and (not z.lay or (o.p or 1) == z.pIdx) then
            local ow, oh = G.GetDims(o)
            local overlap = not (gx + iw - 1 < o.x or gx > o.x + ow - 1 or gy + ih - 1 < o.y or gy > o.y + oh - 1)
            if overlap then
                if o.id == it.id and (d.maxStack or 1) > 1 and (o.amt or 1) < (d.maxStack or 1) then
                    return true, true -- стак!
                end
                return false, false
            end
        end
    end
    return true, false
end

-- ── Контекстное меню EFT ──
local function CloseCtx()
    ctxMenu = nil
end

local function OpenCtxForTrader(off, offItem, prof, isFlea)
    if not off or not offItem then return end
    if E.PlayUISound then E.PlayUISound("ui_popup") end
    local d = E.GetDef and E.GetDef(off.id) or nil
    local isBarter = (not isFlea) and istable(off.barter) and #off.barter > 0
    local actVerb = isBarter and "Бартер" or "Купить"
    local priceTxt = isBarter and "обмен" or (E.FormatMoney and E.FormatMoney(off.price or 0) or ("$" .. (off.price or 0)))
    local srcTag = isFlea and "flea" or "trader"
    local opts = {}
    if E.OpenInspectWindow then
        opts[#opts + 1] = { label = "Сведения", icon = TM("ctx_inspect"), fn = function() E.OpenInspectWindow(srcTag, offItem, false, nil, off) end }
    end
    if E.CustomMeshes and E.CustomMeshes.Has and E.CustomMeshes.Has(off.id) then
        opts[#opts + 1] = {
            label = "Осмотреть 3D",
            icon = TM("ctx_inspect"),
            fn = function() E.CustomMeshes.OpenInspect(off.id, d and d.name or off.name or off.id) end,
        }
    end
    if #opts > 0 then opts[#opts + 1] = { sep = true } end
    opts[#opts + 1] = { label = actVerb .. " в схрон (" .. priceTxt .. ")", fn = function() SendTraderBuy(off.id, "stash", 0, 0, false, 1, isFlea) end }
    if prof and prof.backpack and (prof.backpack.w or 0) > 0 then
        opts[#opts + 1] = { label = actVerb .. " в рюкзак (" .. priceTxt .. ")", fn = function() SendTraderBuy(off.id, "backpack", 0, 0, false, 1, isFlea) end }
    end
    if prof and prof.rig and (prof.rig.w or 0) > 0 then
        opts[#opts + 1] = { label = actVerb .. " в разгрузку (" .. priceTxt .. ")", fn = function() SendTraderBuy(off.id, "rig", 0, 0, false, 1, isFlea) end }
    end
    opts[#opts + 1] = { label = actVerb .. " в карманы (" .. priceTxt .. ")", fn = function() SendTraderBuy(off.id, "pockets", 0, 0, false, 1, isFlea) end }
    if prof and prof.pouch and (prof.pouch.w or 0) > 0 and (not G.GridAllowsItem or G.GridAllowsItem(prof.pouch, off.id)) then
        opts[#opts + 1] = { label = actVerb .. " в подсумок (" .. priceTxt .. ")", fn = function() SendTraderBuy(off.id, "pouch", 0, 0, false, 1, isFlea) end }
    end
    local mx, my = gui.MousePos()
    ctxMenu = { x = mx, y = my, opts = opts, hoverIdx = nil, subIdx = nil, sub2Idx = nil }
end

local function OpenCtxForItem(fromName, item, isSlot, slotId)
    local d = item and E.GetDef and E.GetDef(item.id) or nil
    if not d then return end
    if E.PlayUISound then E.PlayUISound("ui_popup") end
    local prof = GetProf()
    local opts = {}
    local function addSep()
        if #opts > 0 and not opts[#opts].sep then opts[#opts + 1] = { sep = true } end
    end

    if E.OpenInspectWindow then
        opts[#opts + 1] = {
            label = "Сведения",
            icon = TM("ctx_inspect"),
            fn = function() E.OpenInspectWindow(fromName, item, isSlot, slotId) end,
        }
    end

    if E.CustomMeshes and E.CustomMeshes.Has and E.CustomMeshes.Has(item.id) then
        opts[#opts + 1] = {
            label = "Осмотреть 3D",
            icon = TM("ctx_inspect"),
            fn = function() E.CustomMeshes.OpenInspect(item.id, d.name) end,
        }
    end

    if E.IsOpenableContainer and E.IsOpenableContainer(item.id) and fromName ~= "container" then
        addSep()
        local sp = E.GetContainerSpec(item.id)
        local lbl = (sp and sp.kind == "backpack") and "Открыть рюкзак"
            or ((sp and sp.kind == "rig") and "Открыть разгрузку"
            or ((sp and sp.kind == "pouch") and "Открыть подсумок" or "Открыть кейс"))
        opts[#opts + 1] = {
            label = lbl,
            icon = TM("ctx_open"),
            fn = function()
                if isSlot then
                    if E.Notify then E.Notify(LocalPlayer(), "Этот контейнер уже открыт справа!", "info") end
                else
                    E.OpenCaseWindow(item.uid)
                end
            end,
        }
    end

    if fromName ~= "container" and E.IsGearModdable and E.IsGearModdable(item.id) then
        addSep()
        local targetFrom = isSlot and "equip" or fromName
        local targetUid = isSlot and slotId or item.uid
        local gSlots = E.GetGearSlots(item.id) or {}
        local slotSub = {}
        for _, sl in ipairs(gSlots) do
            local curId = istable(item.gearMods) and item.gearMods[sl.key] or nil
            local curDef = (curId and E.GetDef) and E.GetDef(curId) or nil
            local itemSub = {}
            if curDef then
                itemSub[#itemSub + 1] = {
                    label = "Снять: " .. curDef.name,
                    fn = function()
                        SendAct("gear_mod", function()
                            net.WriteString(targetFrom); net.WriteString(targetUid)
                            net.WriteString(sl.key); net.WriteString(""); net.WriteString("")
                        end)
                    end,
                }
                itemSub[#itemSub + 1] = { sep = true }
            end
            local order = (E.ClientState and E.ClientState.inBunker) and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }
            local any = false
            for _, gn in ipairs(order) do
                local g = prof and prof[gn]
                if g and g.items then
                    for _, cand in ipairs(g.items) do
                        if E.GearSlotAllows(item.id, sl.key, cand.id) then
                            any = true
                            local cd = E.GetDef(cand.id)
                            local cFrom, cUid = gn, cand.uid
                            itemSub[#itemSub + 1] = {
                                label = "Надеть: " .. (cd and cd.name or cand.id),
                                fn = function()
                                    SendAct("gear_mod", function()
                                        net.WriteString(targetFrom); net.WriteString(targetUid)
                                        net.WriteString(sl.key); net.WriteString(cFrom); net.WriteString(cUid)
                                    end)
                                end,
                            }
                        end
                    end
                end
            end
            if not any and not curDef then
                itemSub[#itemSub + 1] = { label = "(нет подходящих)", disabled = true }
            end
            slotSub[#slotSub + 1] = {
                label = sl.label .. ": " .. (curDef and curDef.name or "пусто"),
                sub = itemSub,
            }
        end
        opts[#opts + 1] = {
            label = (d.slot == "helmet") and "Обвесы шлема" or "Бронеплиты",
            icon = TM("ctx_disassemble"),
            sub = slotSub,
        }
    end

    if d.cat == "weapon" and fromName ~= "container" and E.OpenModMenu and A and A.IsModdableWeapon and A.IsModdableWeapon(item.id) then
        addSep()
        local mFrom = isSlot and "equip" or fromName
        local mSlot = isSlot and slotId or nil
        opts[#opts + 1] = {
            label = "Модифицировать (сборка)",
            icon = TM("ctx_disassemble"),
            fn = function() E.OpenModMenu(mFrom, item, isSlot, mSlot) end,
        }
    end

    -- Магазины: установка прямо в надетое оружие (выручает для барабанов 2×2), зарядка и разрядка
    if not isSlot and d.cat == "mag" and fromName ~= "container" then
        addSep()
        if prof and prof.equip then
            for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                local wIt = prof.equip[sn]
                if wIt and E.IsWeaponItem and E.IsWeaponItem(wIt.id) then
                    local wCls = E.WeaponClassOf(wIt.id)
                    local isCompat = (E.AreMagsCompatible and E.AreMagsCompatible(item.id, wCls)) or (E.MakeMagItemId and E.MakeMagItemId(wCls) == item.id)
                    if isCompat then
                        local wDef = E.GetDef and E.GetDef(wIt.id)
                        local wName = (wDef and wDef.name) or wCls
                        opts[#opts + 1] = {
                            label = "Вставить в " .. wName,
                            icon = TM("ctx_reload"),
                            fn = function()
                                net.Start("ZDF_Ext_MagInsertReq")
                                    net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(sn)
                                net.SendToServer()
                            end,
                        }
                    end
                end
            end
        end
        local inB = (E.ClientState and E.ClientState.inBunker) or false
        local hasSL = E.HasSpeedloader and E.HasSpeedloader(prof, inB)
        local curA = math.floor(tonumber(item.magAmmo) or 0)
        local maxA = math.max(1, tonumber(item.magCap) or tonumber(d.magCap or d.capacity) or 15)
        if curA < maxA then
            opts[#opts + 1] = {
                label = hasSL and "Зарядить магазин (Спидлоадер)" or "Зарядить магазин (по патрону)",
                icon = TM("ctx_reload"),
                fn = function()
                    net.Start("ZDF_Ext_MagPackReq")
                        net.WriteString(fromName); net.WriteString(item.uid)
                        net.WriteString(""); net.WriteString("")
                    net.SendToServer()
                end,
            }
        end
        if curA > 0 then
            local function sendUnload(cnt)
                net.Start("ZDF_Ext_MagUnloadReq")
                    net.WriteString(fromName)
                    net.WriteString(item.uid)
                    net.WriteUInt(math.Clamp(math.floor(tonumber(cnt) or 0), 0, 1023), 10)
                net.SendToServer()
            end
            local uSub = {
                { label = "Вытащить 1 патрон", fn = function() sendUnload(1) end },
            }
            if curA >= 5 then uSub[#uSub + 1] = { label = "Вытащить 5 патронов", fn = function() sendUnload(5) end } end
            if curA >= 10 then uSub[#uSub + 1] = { label = "Вытащить 10 патронов", fn = function() sendUnload(10) end } end
            if curA >= 4 then
                local half = math.floor(curA / 2)
                uSub[#uSub + 1] = { label = string.format("Вытащить половину (%d)", half), fn = function() sendUnload(half) end }
            end
            uSub[#uSub + 1] = { label = string.format("Вытащить все (%d)", curA), fn = function() sendUnload(0) end }
            uSub[#uSub + 1] = { sep = true }
            uSub[#uSub + 1] = {
                label = "Другое число...",
                fn = function()
                    local mName = d.name or item.id
                    Derma_StringRequest(
                        "Частичная разрядка",
                        string.format("Сколько патронов вытащить из %s? (1–%d):", mName, curA),
                        tostring(math.max(1, math.floor(curA / 2))),
                        function(txt)
                            local v = math.floor(tonumber(txt) or 0)
                            if v >= 1 then sendUnload(math.min(v, curA)) end
                        end
                    )
                end,
            }
            opts[#opts + 1] = {
                label = string.format("Разрядить (%d/%d)", curA, maxA),
                icon = TM("ctx_unequip"),
                sub = uSub,
            }
        end
    -- Оружие: снять магазин / разрядить трубчатый магазин / статус «Магазин снят»
    elseif d.cat == "weapon" and not d.isGrenade and d.tierKey ~= "melee" and d.tierKey ~= "utility" and fromName ~= "container" then
        addSep()
        local wCls = E.WeaponClassOf and E.WeaponClassOf(item.id) or ""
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
                opts[#opts + 1] = {
                    label = string.format("Разрядить патроны (+%d)", wCur),
                    icon = TM("ctx_unequip"),
                    fn = sendWepUnload,
                }
            end
        elseif item.magRemoved then
            opts[#opts + 1] = {
                label = (wCur > 0) and "Магазин снят (+1 в патроннике)" or "Магазин снят",
                icon = TM("ctx_reload"),
                disabled = true,
            }
        else
            local magOnly = math.max(0, wCur - 1)
            local lblMag = (wCur > 0) and string.format("Снять магазин (%d/%d, +1)", magOnly, wCap) or string.format("Снять магазин (0/%d)", wCap)
            opts[#opts + 1] = {
                label = lblMag,
                icon = TM("ctx_unequip"),
                fn = sendWepUnload,
            }
        end
    -- Медицина / еда / гранаты / распаковка коробок патронов / специальные коробки + лечение конкретной части тела
    elseif not isSlot and fromName ~= "container" and (d.cat == "med" or d.cat == "food" or d.isGrenade or d.isAmmoBox or (d.cat == "ammo" and (d.ammoType == "__ACTIVE__" or d.ammoType == "Grenade"))) then
        addSep()
        local lbl = "Использовать"
        if d.isAmmoBox then
            lbl = string.format("Распаковать (%d патр.)", math.max(1, math.floor(tonumber(item.amt) or d.packAmt or 1)))
        elseif d.isGrenade then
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
            opts[#opts + 1] = {
                label = lbl,
                icon = TM("ctx_use"),
                fn = function()
                    E.OpenUseAmountModal(fromName, item, d, function(chosen)
                        SendAct("use", function()
                            net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(chosen, 16)
                        end)
                    end)
                end,
            }
            opts[#opts + 1] = {
                label = d.isDrink and "Выпить всё" or "Съесть всё",
                icon = TM("ctx_use"),
                fn = function()
                    SendAct("use", function()
                        net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(foodPoolMax, 16)
                    end)
                end,
            }
        else
            opts[#opts + 1] = {
                label = lbl,
                icon = TM("ctx_use"),
                fn = function()
                    SendAct("use", function()
                        net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(""); net.WriteUInt(0, 16)
                    end)
                end,
            }
        end
        if d.tsuId and E.TM and E.TM.GetTreatOptions then
            local tOpts = E.TM.GetTreatOptions(d.tsuId)
            if tOpts and #tOpts > 0 then
                local tSub = {}
                for _, o in ipairs(tOpts) do
                    local part = o.part
                    tSub[#tSub + 1] = {
                        label = o.label,
                        fn = function()
                            SendAct("use", function()
                                net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(part); net.WriteUInt(0, 16)
                            end)
                        end,
                    }
                end
                opts[#opts + 1] = {
                    label = "Лечить часть тела",
                    icon = TM("ctx_use"),
                    sub = tSub,
                }
            end
        end
    end

    -- Назначение / снятие ручных быстрых слотов [5–8] (только для карманов и разгрузки!)
    if not isSlot and (fromName == "pockets" or fromName == "rig") and (d.cat == "med" or d.cat == "food" or d.cat == "ammo" or d.isGrenade) then
        local hb = (prof and istable(prof.hotbar)) and prof.hotbar or {}
        local boundSlot = nil
        local hbSub = {}
        for hi = 1, 4 do
            local hu = hb[tostring(hi)] or hb[hi]
            if hu == item.uid then boundSlot = hi end
            local hLabel = string.format("[%d] ", hi + 4)
            if isstring(hu) and hu ~= "" and E._FindQuickBarItem then
                local _, hDef = E._FindQuickBarItem(prof, hu)
                hLabel = hLabel .. (hDef and hDef.name or "занято")
            else
                hLabel = hLabel .. "пусто"
            end
            local slotIdx = hi
            hbSub[#hbSub + 1] = {
                label = hLabel,
                fn = function()
                    SendAct("hotbar_set", function()
                        net.WriteUInt(slotIdx, 4)
                        net.WriteString(item.uid)
                        net.WriteString(fromName)
                    end)
                end,
            }
        end
        if boundSlot then
            local remIdx = boundSlot
            hbSub[#hbSub + 1] = {
                label = string.format("Убрать со слота [%d]", remIdx + 4),
                fn = function()
                    SendAct("hotbar_clear", function()
                        net.WriteUInt(remIdx, 4)
                    end)
                end,
            }
        end
        addSep()
        opts[#opts + 1] = {
            label = boundSlot and string.format("Быстрый слот (сейчас [%d])", boundSlot + 4) or "На быстрый слот [5–8]",
            icon = TM("ctx_use"),
            sub = hbSub,
        }
    end

    addSep()
    if not isSlot and d.slot and d.slot ~= "none" and fromName ~= "container" then
        local eq = prof and prof.equip or {}
        local tSlot = (d.slot == "primary") and ((not eq.primary1) and "primary1" or ((not eq.primary2) and "primary2" or "primary1")) or d.slot
        opts[#opts + 1] = {
            label = "Надеть / Экипировать",
            icon = TM("ctx_equip"),
            fn = function()
                SendAct("equip", function()
                    net.WriteString(fromName); net.WriteString(item.uid); net.WriteString(tSlot)
                end)
            end,
        }
    end

    if isSlot then
        local dest = (E.ClientState and E.ClientState.inBunker) and "stash" or "backpack"
        opts[#opts + 1] = {
            label = (E.ClientState and E.ClientState.inBunker) and "Снять в схрон" or "Снять в рюкзак",
            icon = TM("ctx_unequip"),
            fn = function()
                SendAct("unequip", function() net.WriteString(slotId); net.WriteString(dest) end)
            end,
        }
    elseif d.w ~= d.h then
        opts[#opts + 1] = {
            label = "Повернуть",
            fn = function()
                SendAct("move", function()
                    net.WriteString(fromName); net.WriteString(item.uid)
                    net.WriteString(fromName); net.WriteUInt(item.x or 1, 6); net.WriteUInt(item.y or 1, 6)
                    net.WriteBool(not item.rot); net.WriteUInt(item.p or 1, 6)
                end)
            end,
        }
    end

    local amt = math.floor(tonumber(item.amt) or 1)
    if not isSlot and amt >= 2 then
        local half = math.floor(amt / 2)
        opts[#opts + 1] = {
            label = string.format("Разделить пополам (%d / %d)", amt - half, half),
            fn = function()
                SendAct("split", function()
                    net.WriteString(fromName); net.WriteString(item.uid); net.WriteUInt(half, 10)
                end)
            end,
        }
        if amt >= 3 then
            opts[#opts + 1] = {
                label = "Отделить 1 шт.",
                fn = function()
                    SendAct("split", function()
                        net.WriteString(fromName); net.WriteString(item.uid); net.WriteUInt(1, 10)
                    end)
                end,
            }
        end
    end

    if E.ClientState and E.ClientState.inBunker and not isSlot and fromName ~= "container" then
        local ratio = GetSellRatio()
        local price = math.max(5, math.floor(E.GetItemValue(item) * ratio))
        opts[#opts + 1] = {
            label = "Продать торговцу (+" .. E.FormatMoney(price) .. ")",
            fn = function()
                net.Start("ZDF_Ext_TraderSell")
                    net.WriteString(fromName); net.WriteString(item.uid)
                net.SendToServer()
            end,
        }
    end

    local isPouch = (isSlot and slotId == "pouch") or (d.cat == "pouch")
    if not isPouch then
        addSep()
        opts[#opts + 1] = {
            label = "Выбросить на землю",
            icon = TM("ctx_discard"),
            col = Color(232, 118, 112),
            fn = function()
                SendAct("drop", function()
                    net.WriteString(isSlot and "equip" or fromName)
                    net.WriteString(isSlot and slotId or item.uid)
                end)
            end,
        }
    end

    -- Убираем висячий разделитель в конце
    while #opts > 0 and opts[#opts].sep do table.remove(opts) end
    if #opts == 0 then return end
    local mx, my = gui.MousePos()
    ctxMenu = { x = mx, y = my, opts = opts, hoverIdx = nil, subIdx = nil, sub2Idx = nil }
end

local function MeasureCtx(opts)
    surface.SetFont("ZDFTI.Ctx")
    local maxW = S(186)
    local totalH = S(6)
    local rowH = S(27)
    local sepH = math.max(6, math.Round(S(7)))
    for _, o in ipairs(opts) do
        if o.sep then
            totalH = totalH + sepH
        else
            local tw = surface.GetTextSize(o.label or "")
            local padR = o.sub and S(32) or S(18)
            maxW = math.max(maxW, tw + S(32) + padR)
            totalH = totalH + rowH
        end
    end
    return maxW, totalH, rowH, sepH
end

local function DrawSingleCtx(opts, x, y, hoverIdx)
    local w, h, rowH, sepH = MeasureCtx(opts)
    x = math.Clamp(x, 4, ScrW() - w - 4)
    y = math.Clamp(y, 4, ScrH() - h - 4)
    Box(x, y, w, h, COL.ctxBg, COL.ctxLine)
    local rects = {}
    local curY = y + S(3)
    for i, o in ipairs(opts) do
        if o.sep then
            local ly = math.Round(curY + sepH / 2)
            surface.SetDrawColor(62, 66, 66, 220)
            surface.DrawRect(x + S(8), ly, w - S(16), 1)
            curY = curY + sepH
        else
            local r = { x = x + 1, y = curY, w = w - 2, h = rowH }
            rects[i] = r
            if hoverIdx == i and not o.disabled then
                surface.SetDrawColor(COL.ctxHov)
                surface.DrawRect(r.x, r.y, r.w, r.h)
            end
            if o.icon then
                Icon(o.icon, r.x + S(7), curY + (rowH - S(16)) / 2, S(16), S(16), o.disabled and Color(110, 110, 110) or color_white)
            end
            local col = o.disabled and COL.ctxDim or (o.col or COL.itemText)
            draw.SimpleText(o.label or "", "ZDFTI.Ctx", r.x + S(28), curY + rowH / 2, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if o.sub then
                -- Векторная стрелка подменю (не зависит от Unicode-глифов шрифта Bender)
                local ax = r.x + r.w - S(11)
                local ay = curY + rowH / 2
                local as = math.max(3, math.Round(S(4)))
                draw.NoTexture()
                surface.SetDrawColor(hoverIdx == i and color_white or Color(176, 180, 176))
                surface.DrawPoly({
                    { x = ax - as * 0.6, y = ay - as },
                    { x = ax + as * 0.8, y = ay },
                    { x = ax - as * 0.6, y = ay + as },
                })
            end
            curY = curY + rowH
        end
    end
    return x, y, w, h, rects
end

-- Отрисовка предмета в сетке 1-в-1 как в tarkov_inventory
local IC = {
    shadow   = Color(0, 0, 0, 225),
    title    = Color(220, 220, 214, 255),
    dim      = Color(220, 220, 214, 75),
    magPrev  = Color(196, 206, 198),
    magBad   = Color(235, 85, 85),
    magOk    = Color(138, 226, 152),
    magMid   = Color(242, 202, 102),
    magBg    = Color(14, 16, 15, 220),
    ammoDef  = Color(226, 226, 210),
    ammoOne  = Color(242, 188, 92),
    ammoNone = Color(235, 100, 92),
    caseCnt  = Color(152, 214, 248),
    medOk    = Color(148, 224, 156),
    medMid   = Color(242, 198, 92),
    medBad   = Color(235, 92, 86),
    stackAmt = Color(245, 226, 138),
    armOk    = Color(195, 218, 232),
    armBad   = Color(232, 96, 86),
    sellTxt  = Color(255, 232, 132),
    gradU    = Material("vgui/gradient-u"),
}

local function FastText(txt, font, x, y, col, ax, ay)
    draw.SimpleText(txt, font, x + 1, y + 1, IC.shadow, ax, ay)
    draw.SimpleText(txt, font, x, y, col, ax, ay)
end

local modsCountCache = setmetatable({}, { __mode = "k" })
local compatResultCache = setmetatable({}, { __mode = "k" })
local compatCacheTime = 0

local function GetCachedModsCount(it)
    if not istable(it.atts) or not A or not A.CalcModsValue then return 0 end
    local now = RealTime()
    local c = modsCountCache[it]
    if c and c.attsRef == it.atts and (now - c.t) < 0.5 then return c.n end
    local _, mc = A.CalcModsValue(E.WeaponClassOf(it.id), it.atts)
    local n = mc or 0
    modsCountCache[it] = { attsRef = it.atts, n = n, t = now }
    return n
end

local function DrawItemCell(it, fromName, ix, iy, iw, ih, cell, clip, inWin)
    -- Засекреченный предмет (идёт обыск): габариты видны, содержимое — нет
    if it.hidden then
        local hbw, hbh = iw * cell, ih * cell
        if clip and (iy + hbh <= Y(clip[2]) or iy >= Y(clip[4])) then return end
        StripeHatch(ix, iy, hbw, hbh, math.max(7, math.floor(cell * 0.34)),
            it.searching and Color(150, 128, 74, 255) or nil)
        if hbw >= S(18) and hbh >= S(18) then
            draw.SimpleText("?", "ZDFTI.Big", ix + hbw / 2, iy + hbh / 2,
                it.searching and Color(240, 214, 150, 240) or Color(168, 172, 168, 225),
                TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        return
    end
    local d = E.GetDef and E.GetDef(it.id) or nil
    if not d then return end
    local bw, bh = iw * cell, ih * cell
    local draggingThis = drag and not drag.isSlot and drag.uid == it.uid
    local alpha = draggingThis and 75 or 255

    -- Пропускаем предметы полностью за пределами окна прокрутки (но регистрируем hit? Нет — вне clip не кликаются!)
    if clip and (iy + bh <= Y(clip[2]) or iy >= Y(clip[4])) then return end

    FilledBox(ix, iy, bw, bh)
    local bg = ItemBgColor(d)
    surface.SetDrawColor(bg.r, bg.g, bg.b, draggingThis and 65 or bg.a)
    surface.DrawRect(ix + 1, iy + 1, bw - 2, bh - 2)

    local mat = nil
    DrawItemVisual(screen, it.id, d, ix + S(3), iy + S(4), bw - S(6), bh - S(8), it.rot and true or false, alpha, clip, it, false)

    -- Подсветка совместимости (O(1) кэш на текущий наведённый/перетаскиваемый предмет!)
    if activeCompat and not draggingThis and it.uid ~= activeCompatSrc then
        local cKind = compatResultCache[it]
        if cKind == nil then
            cKind = activeCompat(it) or false
            compatResultCache[it] = cKind
        end
        if cKind and COMPAT_PALETTE[cKind] then
            local cp = COMPAT_PALETTE[cKind]
            surface.SetDrawColor(cp.bg)
            surface.DrawRect(ix + 1, iy + 1, bw - 2, bh - 2)
            surface.SetDrawColor(cp.line)
            surface.DrawOutlinedRect(ix + 1, iy + 1, bw - 2, bh - 2)
            if bw >= S(36) and bh >= S(28) then
                FastText(cp.tag, "ZDFTI.Item", ix + S(4), iy + S(2), cp.badge, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            end
        end
    end

    -- Название предмета справа сверху (быстрый 2-проходный рендер с тенью)
    local topTxt = FitText(ShortItemName(d), "ZDFTI.Item", bw - S(8))
    FastText(topTxt, "ZDFTI.Item", ix + bw - S(4), iy + S(2), draggingThis and IC.dim or IC.title,
        TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

    -- Правый нижний угол: стаки / заряд / патроны / кол-во вещей внутри
    local amt = math.floor(tonumber(it.amt) or 1)
    if d.cat == "mag" then
        local maxA = math.max(1, tonumber(it.magCap) or tonumber(d.magCap or d.capacity) or 15)
        if it.isPreview or it.magAmmo == nil then
            FastText("×" .. maxA, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(4), IC.magPrev, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        else
            local curA = math.floor(tonumber(it.magAmmo) or 0)
            local frac = math.Clamp(curA / maxA, 0, 1)
            local mc = curA <= 0 and IC.magBad or (frac >= 0.8 and IC.magOk or IC.magMid)
            surface.SetDrawColor(IC.magBg)
            surface.DrawRect(ix + S(3), iy + bh - S(5), bw - S(6), S(3))
            surface.SetDrawColor(mc)
            surface.DrawRect(ix + S(3), iy + bh - S(5), math.floor((bw - S(6)) * frac), S(3))
            FastText(curA .. "/" .. maxA, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(7), mc, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        end
    elseif d.cat == "weapon" and not d.isGrenade and d.tierKey ~= "melee" and d.tierKey ~= "utility" then
        local ammoCur = math.floor(tonumber(it.clipAmmo) or 0)
        if it.magRemoved then
            local t = (ammoCur > 0) and "+1" or "Б/М"
            FastText(t, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), (ammoCur > 0) and IC.ammoOne or IC.ammoNone,
                TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        elseif ammoCur > 0 then
            local t = d.isTube and tostring(ammoCur) or ((ammoCur - 1) .. "+1")
            FastText(t, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), IC.ammoDef, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        end
        local mc = GetCachedModsCount(it)
        if mc > 0 then
            FastText("MOD×" .. mc, "ZDFTI.Item", ix + S(4), iy + bh - S(3), COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
        end
    elseif d.cat == "case" and it.inner then
        local used = G.CountUsedCells and G.CountUsedCells(it.inner) or (it.inner.items and #it.inner.items or 0)
        local cap = (it.inner.w or 3) * (it.inner.h or 3)
        FastText(used .. "/" .. cap, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), (used >= cap) and Color(240, 178, 96) or IC.caseCnt, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
    elseif (d.cat == "backpack" or d.cat == "rig" or d.cat == "pouch") and it.inner and istable(it.inner.items) and #it.inner.items > 0 then
        FastText(#it.inner.items .. " шт.", "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), IC.caseCnt, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
    elseif d.medMax and d.medMax > 1 then
        local curR = math.ceil(tonumber(it.medRes) or d.medMax)
        local rc = curR >= d.medMax * 0.5 and IC.medOk or (curR >= d.medMax * 0.25 and IC.medMid or IC.medBad)
        FastText(curR .. "/" .. d.medMax, "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), rc, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
    elseif amt > 1 then
        FastText(tostring(amt), "ZDFTI.Item", ix + bw - S(4), iy + bh - S(3), IC.stackAmt, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
    end

    -- Левый нижний угол: прочность / класс брони
    if d.cat == "armor" or d.slot == "helmet" then
        local maxA = d.armor or 0
        if E.GetEffectiveArmorStats then maxA = E.GetEffectiveArmorStats(it) end
        local curA = math.Round(maxA * ((it.dur or 100) / 100))
        FastText(curA .. "/" .. maxA, "ZDFTI.Item", ix + S(4), iy + bh - S(3), (it.dur or 100) < 35 and IC.armBad or IC.armOk,
            TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
    end

    -- Подсветка выбранного на продажу предмета на вкладке «ПРОДАЖА»
    if activeTab == "sell" and fromName ~= "container" and not inWin and sellSelected[it.uid] then
        surface.SetDrawColor(235, 192, 82, 56)
        surface.DrawRect(ix + 1, iy + 1, bw - 2, bh - 2)
        surface.SetDrawColor(248, 206, 98, 240)
        surface.DrawOutlinedRect(ix + 1, iy + 1, bw - 2, bh - 2)
        if bw >= S(38) and bh >= S(26) then
            FastText("+$" .. (sellSelected[it.uid].val or 0), "ZDFTI.Item", ix + S(4), iy + S(2), IC.sellTxt,
                TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end
    end

    hitItemRects[#hitItemRects + 1] = {
        from = fromName, item = it, isSlot = false, slotId = nil,
        x = ix, y = iy, w = bw, h = bh, clip = clip, inWin = inWin,
    }
end

-- Отрисовка одной сетки (и регистрация всех карманов в hitZones)
local function DrawGridBlock(gridName, grid, x0, y0, cell, clip, inWin)
    if not grid or (grid.w or 0) <= 0 or (grid.h or 0) <= 0 then return y0, x0 end
    local rects, maxW, maxH, lay = BuildPocketLayout(grid, cell, S(7))
    local mx, my = gui.MousePos()
    for _, pr in ipairs(rects) do
        local gx0, gy0 = x0 + pr.rx, y0 + pr.ry
        surface.SetDrawColor(9, 10, 11, 205)
        surface.DrawRect(gx0 - 2, gy0 - 2, pr.rw + 4, pr.rh + 4)
        local cTop = clip and Y(clip[2]) or -1e9
        local cBot = clip and Y(clip[4]) or 1e9
        for j = 0, pr.gh - 1 do
            local cy = gy0 + j * cell
            if cy + cell > cTop and cy < cBot then
                for i = 0, pr.gw - 1 do
                    local cx = gx0 + i * cell
                    if MAT.Cell then
                        surface.SetMaterial(MAT.Cell)
                        surface.SetDrawColor(255, 255, 255, 218)
                        surface.DrawTexturedRect(cx, cy, cell, cell)
                    else
                        Box(cx, cy, cell, cell, COL.cellBg, COL.cellLine)
                    end
                end
            end
        end
        surface.SetDrawColor(88, 90, 90, 255)
        surface.DrawOutlinedRect(gx0 - 1, gy0 - 1, pr.rw + 2, pr.rh + 2)
        hitZones[#hitZones + 1] = {
            gridName = gridName, grid = grid, lay = lay, pIdx = pr.idx,
            x = gx0, y = gy0, cols = pr.gw, rows = pr.gh, w = pr.rw, h = pr.rh, cell = cell, clip = clip, inWin = inWin,
        }
    end

    -- Подсветка места под drag
    if drag then
        for _, z in ipairs(hitZones) do
            if z.gridName == gridName and z.inWin == inWin and mx >= z.x and mx < z.x + z.w and my >= z.y and my < z.y + z.h and InClip(clip, mx, my) then
                local iw, ih = G.GetDims(drag.item, drag.rot)
                local cx = math.Clamp(math.floor((mx - z.x) / cell) + 1, 1, math.max(1, z.cols - iw + 1))
                local cy = math.Clamp(math.floor((my - z.y) / cell) + 1, 1, math.max(1, z.rows - ih + 1))
                local ok, isStack = CanDropAt(z, cx, cy, drag.rot)
                surface.SetDrawColor(isStack and COL.stack or (ok and COL.ok or COL.bad))
                surface.DrawRect(z.x + (cx - 1) * cell, z.y + (cy - 1) * cell, iw * cell, ih * cell)
                break
            end
        end
    end

    -- Предметы внутри
    for _, it in ipairs(grid.items or {}) do
        local pIdx = (lay and lay.pockets) and math.Clamp(it.p or 1, 1, #rects) or 1
        local pr = rects[pIdx]
        if pr then
            local iw, ih = G.GetDims(it)
            local ix = x0 + pr.rx + ((it.x or 1) - 1) * cell
            local iy = y0 + pr.ry + ((it.y or 1) - 1) * cell
            DrawItemCell(it, gridName, ix, iy, iw, ih, cell, clip, inWin)
        end
    end
    return y0 + maxH, x0 + maxW
end

local function DrawSortButton(gridName, x, y)
    if not gridName then return end
    local w, h = S(22), S(17)
    local mx, my = gui.MousePos()
    local over = mx >= x and mx < x + w and my >= y and my < y + h
    Box(x, y, w, h, over and Color(58, 78, 62, 240) or Color(28, 32, 30, 235), over and Color(128, 224, 152) or COL.boxLine)
    DrawSortIcon(x + w / 2, y + h / 2, math.min(w, h) * 0.82, over and color_white or COL.headText)
    hitSortBtns[#hitSortBtns + 1] = { gridName = gridName, x = x, y = y, w = w, h = h }
end

-- ── Вкладки верхнего бара 1-в-1 как в tarkov_inventory ──
local TAB_PITCH, TAB_Y, TAB_H = 178, 11, 29
local function GetTabsDef()
    local st = E.ClientState
    -- Чужой сет: единственная вкладка со именем владельца, остальные недоступны
    if E.ViewProf then
        local nm = tostring(E.ViewProf.nick or "?")
        surface.SetFont("ZDFTI.Tab")
        local maxw = S(150)
        while #nm > 3 and surface.GetTextSize(nm) > maxw do
            nm = string.sub(nm, 1, #nm - 2)
        end
        return { { id = "gear", name = "СЕТ: " .. string.upper(nm), icon = MAT.TabGear, iconOn = MAT.TabGearOn } }
    end
    local list = {
        { id = "gear", name = "СНАРЯЖЕНИЕ", icon = MAT.TabGear, iconOn = MAT.TabGearOn },
    }
    list[#list + 1] = { id = "health", name = "ЗДОРОВЬЕ", icon = MAT.TabHp, iconOn = MAT.TabHpOn }
    list[#list + 1] = { id = "tasks",  name = "ЗАДАЧИ",   icon = MAT.TabSk, iconOn = MAT.TabSkOn }
    if st and st.inBunker then
        list[#list + 1] = { id = "trader", name = "ТОРГОВЕЦ",   icon = MAT.TabSk, iconOn = MAT.TabSkOn }
        list[#list + 1] = { id = "flea",   name = "БАРАХОЛКА", icon = MAT.TabSk, iconOn = MAT.TabSkOn }
        list[#list + 1] = { id = "sell",   name = "ПРОДАЖА",   icon = MAT.TabOv, iconOn = MAT.TabOvOn }
    end
    return list
end

local function DrawTabs(active, mx, my)
    hitTabRects = {}
    local tabs = GetTabsDef()
    local pitch = (#tabs >= 6) and 144 or ((#tabs >= 5) and 152 or TAB_PITCH)
    for i, t in ipairs(tabs) do
        local tx = X(12 + (i - 1) * pitch)
        local ty = Y(TAB_Y)
        local tw, th = S(pitch - 4), S(TAB_H)
        local r = { id = t.id, x = tx, y = ty, w = tw, h = th }
        hitTabRects[#hitTabRects + 1] = r
        local on = (t.id == active)
        local over = InRect(r, mx, my)
        local bgMat = on and MAT.TabOn or MAT.TabOff
        if bgMat then
            surface.SetMaterial(bgMat)
            surface.SetDrawColor(255, 255, 255, (on or over) and 255 or 210)
            surface.DrawTexturedRect(tx, ty, tw, th)
        else
            Box(tx, ty, tw, th, on and COL.tabOn or (over and Color(40, 44, 42, 240) or COL.tabOff), on and COL.tabOnEdge or COL.boxLine)
        end
        local ic = on and t.iconOn or t.icon
        if ic then Icon(ic, tx + S(10), ty + (th - S(18)) / 2, S(18), S(18), on and color_white or Color(220, 222, 218)) end
        draw.SimpleText(t.name, "ZDFTI.Tab", tx + (ic and S(34) or tw / 2), ty + th / 2, on and COL.tabOnText or COL.tabText,
            ic and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        if t.id == "tasks" and E.QuestsUI and E.QuestsUI.GetBadgeInfo then
            local av, rd = E.QuestsUI.GetBadgeInfo()
            if rd > 0 or av > 0 then
                local bCol = rd > 0 and Color(238, 194, 88) or Color(122, 206, 132)
                local cntTxt = tostring(rd > 0 and rd or av)
                local bW = S((#cntTxt >= 2) and 20 or 14)
                surface.SetDrawColor(bCol)
                surface.DrawRect(tx + tw - bW - S(4), ty + S(4), bW, S(14))
                draw.SimpleText(cntTxt, "ZDFTI.Small", tx + tw - bW * 0.5 - S(4), ty + S(11), Color(12, 14, 12), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
    end
end

-- ── Левая колонка: силуэт персонажа + экипировка + статы ──
local function DrawEquipment(prof)
    if MAT.GearSil then Icon(MAT.GearSil, X(8), Y(98), S(502), S(753)) end
    local eq = prof and prof.equip or {}
    local mx, my = gui.MousePos()
    for _, sl in ipairs(EQUIP_DEF) do
        local hx, hy, hw = X(sl.x), Y(sl.y), S(sl.w)
        Header(sl.label, hx, hy, hw)
        local bx, by, bw, bh = hx, Y(sl.y + 19), hw, S(sl.h)
        local it = eq[sl.slot]
        local slotInfo = E.SLOT_BY_ID and E.SLOT_BY_ID[sl.slot]
        local overDrag = drag and not drag.isSlot and InRect({ x = bx, y = by, w = bw, h = bh }, mx, my)
        if it then
            local d = E.GetDef and E.GetDef(it.id) or nil
            FilledBox(bx, by, bw, bh)
            local bg = ItemBgColor(d)
            surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
            surface.DrawRect(bx + 1, by + 1, bw - 2, bh - 2)
            if not (drag and drag.isSlot and drag.slotId == sl.slot) then
                DrawItemVisual(screen, it.id, d, bx + S(6), by + S(16), bw - S(12), bh - S(22), false, 255, nil, it, false)
            end
            if activeCompat and it.uid ~= activeCompatSrc then
                local cKind = activeCompat(it)
                if cKind and COMPAT_PALETTE[cKind] then
                    local cp = COMPAT_PALETTE[cKind]
                    surface.SetDrawColor(cp.bg)
                    surface.DrawRect(bx + 1, by + 1, bw - 2, bh - 2)
                    surface.SetDrawColor(cp.line)
                    surface.DrawOutlinedRect(bx + 1, by + 1, bw - 2, bh - 2)
                end
            end
            if d then
                draw.SimpleTextOutlined(FitText(ShortItemName(d), "ZDFTI.Item", bw - S(10)), "ZDFTI.Item",
                    bx + bw - S(5), by + S(3), COL.itemText, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 210))
                if d.cat == "armor" or d.slot == "helmet" then
                    local maxA, cls = d.armor or 0, 2
                    if E.GetEffectiveArmorStats then maxA, cls = E.GetEffectiveArmorStats(it) end
                    local curA = math.Round(maxA * ((it.dur or 100) / 100))
                    draw.SimpleTextOutlined(string.format("%d кл. • %d/%d", cls, curA, maxA), "ZDFTI.Item",
                        bx + bw - S(5), by + bh - S(3), Color(195, 224, 240), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 225))
                elseif d.cat == "weapon" and not d.isGrenade and d.tierKey ~= "melee" and d.tierKey ~= "utility" then
                    local cur = math.floor(tonumber(it.clipAmmo) or 0)
                    local max = math.max(1, tonumber(d.clipSize) or 30)
                    draw.SimpleTextOutlined(cur .. "/" .. max, "ZDFTI.Item",
                        bx + bw - S(5), by + bh - S(3), COL.itemText, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 225))
                end
            end
            hitItemRects[#hitItemRects + 1] = {
                from = "equip", item = it, isSlot = true, slotId = sl.slot,
                x = bx, y = by, w = bw, h = bh, clip = nil,
            }
        else
            EmptySlot(bx, by, bw, bh, sl.sil)
        end
        if overDrag and slotInfo then
            local dd = E.GetDef and E.GetDef(drag.item.id) or nil
            local autoM = (it and E.FindAutoModSlot and not drag.isSlot and drag.from ~= "trader" and drag.from ~= "flea" and drag.from ~= "container")
                and E.FindAutoModSlot(it, drag.item.id, true) or nil
            local ok = (dd and dd.slot == slotInfo.accepts) or (autoM ~= nil and not autoM.needsEquip)
            if not autoM then
                surface.SetDrawColor(ok and COL.ok or COL.bad)
                surface.DrawRect(bx + 1, by + 1, bw - 2, bh - 2)
            end
        end
        hitSlotRects[#hitSlotRects + 1] = { slotId = sl.slot, x = bx, y = by, w = bw, h = bh }
    end
end

local function DrawStats(prof)
    local st = E.ClientState or {}
    local top, bands = Y(816), 10
    local bh = (Y(946) - top) / bands
    for i = 0, bands - 1 do
        local k = ((i + 0.5) / bands) ^ 2.4
        local by0, by1 = math.Round(top + i * bh), math.Round(top + (i + 1) * bh)
        DrawPattern(MAT.Bar, X(12), by0, S(603), by1 - by0, S(16), 170 * k)
    end
    surface.SetDrawColor(58, 58, 55, 210)
    surface.DrawRect(X(12), Y(946), S(603), math.max(1, math.Round(S(1))))

    local ply = LocalPlayer()
    local y = Y(906)
    local wt = st.weight or 0
    local wm = st.wMax or 45
    local wCol = (st.wZone == "over") and Color(224, 72, 64) or (st.wZone == "heavy" and Color(232, 168, 68) or Color(206, 232, 212))
    Icon(MAT.Weight, X(28), y - S(15), S(28), S(30), wCol)
    local tw = draw.SimpleText(string.format("%.1f", wt), "ZDFTI.Big", X(64), y, wCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("KG", "ZDFTI.Small", X(64) + tw + S(3), y - S(8), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("/" .. math.Round(wm), "ZDFTI.Small", X(64) + tw + S(3), y + S(7), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local hp = IsValid(ply) and math.max(0, ply:Health()) or 100
    local mhp = IsValid(ply) and math.max(1, ply:GetMaxHealth()) or 100
    Icon(MAT.Health, X(180), y - S(15), S(28), S(28))
    local htw = draw.SimpleText(tostring(hp), "ZDFTI.Big", X(214), y, COL.hp, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("/" .. mhp, "ZDFTI.Small", X(214) + htw + S(3), y + S(7), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local hyd = math.Round((prof and prof.water) or (IsValid(ply) and ply:GetNWFloat("ZDF_Water", 100)) or 100)
    local eng = math.Round((prof and prof.hunger) or (IsValid(ply) and ply:GetNWFloat("ZDF_Hunger", 100)) or 100)
    Icon(MAT.Hydr, X(322), y - S(15), S(20), S(29), hyd < 25 and Color(224, 72, 64) or COL.water)
    draw.SimpleText(tostring(hyd), "ZDFTI.Big", X(348), y, hyd < 25 and Color(224, 72, 64) or COL.water, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    Icon(MAT.Energy, X(426), y - S(15), S(21), S(30), eng < 25 and Color(224, 72, 64) or COL.energy)
    draw.SimpleText(tostring(eng), "ZDFTI.Big", X(454), y, eng < 25 and Color(224, 72, 64) or COL.energy, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    -- Уровень ЧВК и баланс справа
    if E.Quests and prof then
        local lvlNow = E.Quests.GetLevelFromXP(prof.xp or 0)
        draw.SimpleText("УР. " .. lvlNow .. " ЧВК", "ZDFTI.Small", X(28), Y(858), COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    draw.SimpleText(E.FormatMoney((prof and prof.cash) or 0), "ZDFTI.Mid", X(606), Y(858), COL.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

-- ── Центральная колонка: Карманы + Разгрузка + Рюкзак + Подсумок ──
-- ── Универсальная отрисовка носимых контейнеров (Карманы / Разгрузка / Рюкзак / Подсумок) ──
local function DrawCarrierSectionIn(prof, slotId, label, silName, xBase, xRight, yLogic, dimmed, clip)
    local eqIt = prof.equip and prof.equip[slotId]
    local g = prof[slotId]
    Header(label, X(xBase), Y(yLogic), S(127))
    local bx, by, bw, bh = X(xBase), Y(yLogic + 19), S(127), S(127)
    local mx, my = gui.MousePos()

    if eqIt then
        local d = E.GetDef and E.GetDef(eqIt.id) or nil
        FilledBox(bx, by, bw, bh)
        if dimmed then surface.SetAlphaMultiplier(0.55) end
        local bg = ItemBgColor(d)
        surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
        surface.DrawRect(bx + 1, by + 1, bw - 2, bh - 2)
        DrawItemVisual(screen, eqIt.id, d, bx + S(6), by + S(16), bw - S(12), bh - S(22), false, 255, clip, eqIt, false)
        if d then
            draw.SimpleTextOutlined(FitText(ShortItemName(d), "ZDFTI.Item", bw - S(8)), "ZDFTI.Item",
                bx + bw - S(4), by + S(3), COL.itemText, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 210))
        end
        surface.SetAlphaMultiplier(1)
        hitItemRects[#hitItemRects + 1] = {
            from = "equip", item = eqIt, isSlot = true, slotId = slotId,
            x = bx, y = by, w = bw, h = bh, clip = clip,
        }
    else
        EmptySlot(bx, by, bw, bh, silName)
    end
    hitSlotRects[#hitSlotRects + 1] = { slotId = slotId, x = bx, y = by, w = bw, h = bh, clip = clip }

    if drag and not drag.isSlot and drag.from ~= "trader" and InRect({ x = bx, y = by, w = bw, h = bh }, mx, my) and InClip(clip, mx, my) then
        local dd = E.GetDef and E.GetDef(drag.item.id) or nil
        local ok = dd and dd.slot == slotId
        surface.SetDrawColor(ok and COL.ok or COL.bad)
        surface.DrawRect(bx + 1, by + 1, bw - 2, bh - 2)
    end

    local nextY = yLogic + 19 + 127 + 22
    if g and (g.w or 0) > 0 and (g.h or 0) > 0 then
        local gxBase = xBase + 138
        local availW = S(xRight - gxBase)
        local lay = E.GetGridLayout and E.GetGridLayout(g) or nil
        local cols = math.max(1, (lay and lay.cols) or g.w or 1)
        local gapNeed = (lay and not lay.single) and S(7) * (cols - 1) or 0
        local cSz = math.min(CellSize(), math.floor((availW - gapNeed) / cols))
        DrawSortButton(slotId, X(gxBase), Y(yLogic))
        if dimmed then surface.SetAlphaMultiplier(0.85) end
        local botY = DrawGridBlock(slotId, g, X(gxBase), Y(yLogic + 19), cSz, clip, nil)
        surface.SetAlphaMultiplier(1)
        nextY = math.max(nextY, (botY - oy) / s + 22)
    end
    return nextY
end

local function DrawCarriersInCol(prof, xBase, xRight, clip, scrollVal)
    render.SetScissorRect(X(clip[1]), Y(clip[2]), X(clip[3]), Y(clip[4]), true)
    local y = 64 - scrollVal / s
    local yStart = y

    Header("POCKETS", X(xBase), Y(y), S(127))
    if prof.pockets and (prof.pockets.w or 0) > 0 then
        DrawSortButton("pockets", X(xBase + 132), Y(y))
        local bot = DrawGridBlock("pockets", prof.pockets, X(xBase), Y(y + 19), CellSize(), clip, nil)
        y = (bot - oy) / s + 24
    else
        y = y + 90
    end

    y = DrawCarrierSectionIn(prof, "rig",      "TACTICAL RIG", "rig",      xBase, xRight, y, false, clip)
    y = DrawCarrierSectionIn(prof, "backpack", "BACKPACK",     "backpack", xBase, xRight, y, false, clip)
    y = DrawCarrierSectionIn(prof, "pouch",    "POUCH",        "pouch",    xBase, xRight, y, true,  clip)

    render.SetScissorRect(0, 0, 0, 0, false)
    local contentH = S(y - yStart + 20)
    local viewH = S(clip[4] - clip[2])
    local smax = math.max(0, contentH - viewH)
    return math.Clamp(scrollVal, 0, smax), smax
end

local function DrawCarriers(prof)
    midScroll, midScrollMax = DrawCarriersInCol(prof, 644, 1210, MID_CLIP, midScroll)
end

-- ── Поле поиска торговца (единый DTextEntry в EFT-стиле, скрыт на других вкладках) ──
local lastSearchLayout = ""
local function EnsureTraderSearchBox(panel)
    if not IsValid(panel) then return end
    if not IsValid(traderSearchEntry) then
        local te = vgui.Create("DTextEntry", panel)
        te:SetPlaceholderText("Поиск по завозу (AK, M4, броня, патроны, магазины...)")
        te:SetDrawLanguageID(false)
        te:SetUpdateOnType(true)
        te.OnValueChange = function(_, val)
            traderSearch = val or ""
            rightScroll = 0
        end
        te.Paint = function(self, w, h)
            local focused = self:HasFocus()
            Box(0, 0, w, h, Color(14, 16, 17, 240), focused and COL.gold or COL.boxLine)
            self:DrawTextEntryText(COL.itemText, Color(72, 118, 92, 180), COL.gold)
            if (self:GetValue() or "") == "" and not focused then
                draw.SimpleText("Поиск по завозу (AK, M4, броня, патроны, магазины...)", "ZDFTI.Item", S(8), h / 2, Color(128, 132, 128), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        end
        te:SetValue(traderSearch)
        traderSearchEntry = te
        lastSearchLayout = ""
    end
    local key = string.format("%.3f:%.1f:%.1f", s, ox, oy)
    if key ~= lastSearchLayout then
        lastSearchLayout = key
        traderSearchEntry:SetPos(math.Round(X(1248)), math.Round(Y(130)))
        traderSearchEntry:SetSize(math.Round(S(646)), math.Round(S(28)))
        traderSearchEntry:SetFont("ZDFTI.Small")
    end
    SyncSearchVisibility()
end

-- ── Центральный Схрон для вкладки «ТОРГОВЕЦ» ──
local function DrawTraderStashCol(prof)
    if not prof.stash then
        midScroll, midScrollMax = 0, 0
        return
    end
    local g = prof.stash
    Header(string.format("STASH  (%d×%d)", g.w, g.h), X(638), Y(56), S(536))
    DrawSortButton("stash", X(1182), Y(56))
    local sClip = { MID_CLIP[1], MID_CLIP[2] + 32, MID_CLIP[3], MID_CLIP[4] }
    render.SetScissorRect(X(sClip[1]), Y(sClip[2]), X(sClip[3]), Y(sClip[4]), true)
    local cSz = math.min(CellSize(), math.floor(S(564) / math.max(1, g.w)))
    local bot = DrawGridBlock("stash", g, X(638), Y(82 - midScroll / s), cSz, sClip, nil)
    render.SetScissorRect(0, 0, 0, 0, false)
    midScrollMax = math.max(0, (bot - Y(82 - midScroll / s)) - S(MID_CLIP[4] - MID_CLIP[2] - 38))
    midScroll = math.Clamp(midScroll, 0, midScrollMax)
end

-- ── Правая колонка вкладки «ТОРГОВЕЦ» / «БАРАХОЛКА» (единый движок с категориями + поиском + наценкой!) ──
local function DrawTraderRightCol(prof, mx, my, isFlea)
    hitTraderCatBtns = {}
    hitTraderRerollBtn = nil
    local fs = E.FleaState
    local tData = isFlea and (fs.data or { items = {}, stockNum = 1, rerollCost = 850 }) or GetTraderData()
    local stockNum = tonumber(tData.stockNum) or 1
    local rerollCost = tonumber(tData.rerollCost) or (isFlea and 850 or 450)
    local isAdm = E.IsAdmin and E.IsAdmin(LocalPlayer()) or false
    local cash = (prof and prof.cash) or 0
    local curCat = isFlea and fs.cat or traderCat

    -- Фильтруем и сортируем предложения
    local q = string.lower(string.Trim(traderSearch or ""))
    local filtered = {}
    for _, off in ipairs(tData.items or {}) do
        local catOk = (curCat == "all")
            or (isFlea and curCat == "case" and off.tier == "case")
            or (isFlea and curCat == "loot" and off.cat == "loot")
            or (off.cat == curCat and not (isFlea and curCat == "backpack" and off.tier == "case"))
        if catOk then
            if q == "" or string.find(string.lower(tostring(off.name or "")), q, 1, true)
                or string.find(string.lower(tostring(off.cal or "")), q, 1, true)
                or string.find(string.lower(tostring(off.pack or "")), q, 1, true)
                or (isFlea and string.find(string.lower(tostring(off.seller or "")), q, 1, true)) then
                filtered[#filtered + 1] = off
            end
        end
    end
    local sMode = isFlea and fs.sortMode or "price_asc"
    table.sort(filtered, function(a, b)
        if not isFlea and curCat == "all" then
            local oa = TRADER_CAT_ORDER[a.cat] or 99
            local ob = TRADER_CAT_ORDER[b.cat] or 99
            if oa ~= ob then return oa < ob end
        end
        if sMode == "price_desc" then
            return (a.price or 0) > (b.price or 0)
        elseif sMode == "name" then
            return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
        end
        if a.cat == "mag" and (a.forOwned ~= b.forOwned) then return a.forOwned == true end
        return (a.price or 0) < (b.price or 0)
    end)

    -- Заголовок + кнопка «Обновить» (+ кнопка сортировки для БАРАХОЛКИ)
    if isFlea then
        Header(string.format("БАРАХОЛКА  •  ЛОТЫ #%d  (%d)", stockNum, #filtered), X(1248), Y(56), S(350))
        local sb = { x = X(1604), y = Y(54), w = S(108), h = S(22) }
        fs.sortRect = sb
        local sOver = InRect(sb, mx, my)
        local sLbl = (sMode == "price_desc") and "ЦЕНА ↓" or ((sMode == "name") and "НАЗВ. A-Z" or "ЦЕНА ↑")
        Box(sb.x, sb.y, sb.w, sb.h, sOver and Color(48, 56, 52, 245) or Color(26, 30, 30, 235), sOver and COL.gold or COL.boxLine)
        draw.SimpleText(sLbl, "ZDFTI.Item", sb.x + sb.w / 2, sb.y + sb.h / 2, sOver and color_white or COL.headText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        fs.sortRect = nil
        Header(string.format("ТОРГОВЕЦ  •  ЗАВОЗ #%d  (%d)", stockNum, #filtered), X(1248), Y(56), S(464))
    end
    local rb = { x = X(1720), y = Y(54), w = S(174), h = S(22) }
    hitTraderRerollBtn = rb
    local rOver = InRect(rb, mx, my)
    local rLbl = isAdm and (isFlea and "ОБНОВИТЬ ЛОТЫ" or "ОБНОВИТЬ ЗАВОЗ") or string.format("ОБНОВИТЬ ($%d)", rerollCost)
    Box(rb.x, rb.y, rb.w, rb.h, rOver and Color(74, 62, 34, 245) or Color(42, 38, 28, 235), rOver and COL.gold or Color(142, 118, 68))
    draw.SimpleText(rLbl, "ZDFTI.Item", rb.x + rb.w / 2, rb.y + rb.h / 2, rOver and color_white or COL.gold, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    -- Категории (6×2 для торговца, 7×2 для барахолки с «Кейсы» и «Хлам»)
    local catsTbl = isFlea and fs.cats or TRADER_CATS
    local colsPerRow = isFlea and 7 or 6
    local gap = 4
    local cw = (646 - gap * (colsPerRow - 1)) / colsPerRow
    for idx, c in ipairs(catsTbl) do
        local rr = math.floor((idx - 1) / colsPerRow)
        local cc = (idx - 1) % colsPerRow
        local bx = X(1248 + cc * (cw + gap))
        local by = Y(82 + rr * 22)
        local bw, bh = S(cw), S(19)
        local act = (curCat == c[1])
        local over = InRect({ x = bx, y = by, w = bw, h = bh }, mx, my)
        Box(bx, by, bw, bh, act and Color(74, 60, 32, 245) or (over and Color(42, 46, 44, 235) or Color(18, 20, 21, 225)),
            act and COL.gold or COL.boxLine)
        draw.SimpleText(c[2], "ZDFTI.Item", bx + bw / 2, by + bh / 2, act and Color(255, 228, 152) or COL.headText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        hitTraderCatBtns[#hitTraderCatBtns + 1] = { id = c[1], x = bx, y = by, w = bw, h = bh }
    end

    -- Сетка-витрина товаров (с реальными пропорциями w×h, запечёнными 3D-иконками!)
    render.SetScissorRect(X(TRADER_CLIP[1]), Y(TRADER_CLIP[2]), X(TRADER_CLIP[3]), Y(TRADER_CLIP[4]), true)
    local trCell = math.floor(S(60))
    local trCols = math.max(8, math.floor(S(640) / trCell))
    local startX = X(1248)
    local startY = Y(TRADER_CLIP[2] + 6 - rightScroll / s)
    local cTop, cBot = Y(TRADER_CLIP[2]), Y(TRADER_CLIP[4])

    -- Упаковка рядов (shelf packing) с учётом реального размера предмета (оружие/броня/патроны)
    local occ = {}
    local maxRow = 0
    local function canFit(cx, cy, w, h)
        for dy = 0, h - 1 do
            local row = occ[cy + dy]
            if row then
                for dx = 0, w - 1 do
                    if row[cx + dx] then return false end
                end
            end
        end
        return true
    end
    local function mark(cx, cy, w, h)
        for dy = 0, h - 1 do
            local row = occ[cy + dy]
            if not row then row = {}; occ[cy + dy] = row end
            for dx = 0, w - 1 do row[cx + dx] = true end
        end
        if cy + h > maxRow then maxRow = cy + h end
    end

    local curY = 0
    if #filtered == 0 then
        local msg = (#(tData.items or {}) == 0)
            and (isFlea and "Загрузка лотов барахолки..." or "Загрузка ассортимента торговца...")
            or "По фильтру ничего не найдено"
        draw.SimpleText(msg, "ZDFTI.Mid", startX + S(320), startY + S(60), COL.ctxDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    for _, off in ipairs(filtered) do
        local offItem, d = BuildOfferItem(off)
        if offItem and d then
            local dw = math.Clamp(tonumber(d.w) or 1, 1, math.min(6, trCols))
            local dh = math.Clamp(tonumber(d.h) or 1, 1, 4)
            local px, py
            local yTry = curY
            while true do
                local found = false
                for xTry = 0, trCols - dw do
                    if canFit(xTry, yTry, dw, dh) then
                        px, py = xTry, yTry
                        found = true
                        break
                    end
                end
                if found then break end
                yTry = yTry + 1
            end
            mark(px, py, dw, dh)
            local ix = startX + px * trCell
            local iy = startY + py * trCell
            local bw, bh = dw * trCell - 2, dh * trCell - 2

            if iy + bh > cTop and iy < cBot then
                FilledBox(ix, iy, bw, bh)
                local bg = ItemBgColor(d)
                surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
                surface.DrawRect(ix + 1, iy + 1, bw - 2, bh - 2)
                DrawItemVisual(screen, off.id, d, ix + S(3), iy + S(4), bw - S(6), bh - S(14), false, 255, TRADER_CLIP, off, true)

                -- Подсветка совместимости в витрине торговца (обвесы/плиты/магазины/оружие/патроны)
                if activeCompat and offItem.uid ~= activeCompatSrc then
                    local cKind = activeCompat(offItem)
                    if cKind and COMPAT_PALETTE[cKind] then
                        local cp = COMPAT_PALETTE[cKind]
                        surface.SetDrawColor(cp.bg)
                        surface.DrawRect(ix + 1, iy + 1, bw - 2, bh - 2)
                        surface.SetDrawColor(cp.line)
                        surface.DrawOutlinedRect(ix + 1, iy + 1, bw - 2, bh - 2)
                        if bw >= S(36) and bh >= S(28) then
                            draw.SimpleTextOutlined(cp.tag, "ZDFTI.Item", ix + S(4), iy + S(2), cp.badge,
                                TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 235))
                        end
                    end
                elseif off.forOwned then
                    surface.SetDrawColor(235, 198, 92, 190)
                    surface.DrawOutlinedRect(ix + 1, iy + 1, bw - 2, bh - 2)
                end

                local topTxt = FitText(ShortItemName(d), "ZDFTI.Item", bw - S(6))
                draw.SimpleTextOutlined(topTxt, "ZDFTI.Item", ix + bw - S(3), iy + S(2), Color(224, 224, 218),
                    TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 220))

                local isBarter = (not isFlea) and istable(off.barter) and #off.barter > 0
                if isBarter then
                    local okB = GetBarterStatus(prof, off.barter)
                    draw.SimpleTextOutlined("БАРТЕР", "ZDFTI.Item", ix + bw - S(3), iy + bh - S(2),
                        okB and Color(142, 232, 152) or Color(235, 168, 92), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 235))
                else
                    local pVal = tonumber(off.price) or 0
                    local pCol = (cash < pVal) and Color(232, 112, 102)
                        or (isFlea and off.fleaHot and Color(246, 128, 96))
                        or (isFlea and off.fleaDeal and Color(138, 232, 148))
                        or (isFlea and Color(246, 198, 98))
                        or Color(242, 212, 128)
                    draw.SimpleTextOutlined("$" .. pVal, "ZDFTI.Item", ix + bw - S(3), iy + bh - S(2),
                        pCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 235))
                end
                if isFlea and off.markup and bh >= S(42) then
                    local pct = math.Round((tonumber(off.markup) - 1) * 100)
                    local mCol = off.fleaDeal and Color(138, 232, 148) or (off.fleaHot and Color(246, 118, 92) or Color(224, 186, 104))
                    draw.SimpleTextOutlined("+" .. pct .. "%", "ZDFTI.Item", ix + S(3), iy + S(2),
                        mCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 235))
                end
                if (off.amt or 1) > 1 then
                    draw.SimpleTextOutlined("×" .. off.amt, "ZDFTI.Item", ix + S(3), iy + bh - S(2),
                        Color(245, 226, 138), TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 235))
                end

                hitItemRects[#hitItemRects + 1] = {
                    from = isFlea and "flea" or "trader", item = offItem, isSlot = false, isTrader = true, isFlea = isFlea and true or false, offer = off,
                    x = ix, y = iy, w = bw, h = bh, clip = TRADER_CLIP,
                }
            end
        end
    end

    render.SetScissorRect(0, 0, 0, 0, false)
    local contentH = maxRow * trCell + S(24)
    local viewH = S(TRADER_CLIP[4] - TRADER_CLIP[2] - 8)
    rightScrollMax = math.max(0, contentH - viewH)
    rightScroll = math.Clamp(rightScroll, 0, rightScrollMax)
end

-- ── Левая колонка вкладки «ПРОДАЖА» (Стол продажи + Итого + большая кнопка ПРОДАТЬ) ──
local function DrawSellLeftCol(prof, mx, my)
    hitSellDeckItems = {}
    hitSellBtn = nil
    hitSellClearBtn = nil
    hitSellJunkBtn = nil

    local ratio = GetSellRatio()
    local cnt, totalVal = PruneSellSelected(prof)

    Header(string.format("СТОЛ ПРОДАЖИ  (%d%% ЦЕНЫ)", math.Round(ratio * 100)), X(24), Y(56), S(366))

    local jb = { x = X(398), y = Y(54), w = S(114), h = S(22) }
    local cb = { x = X(518), y = Y(54), w = S(86), h = S(22) }
    hitSellJunkBtn = jb
    hitSellClearBtn = cb
    local jOver, cOver = InRect(jb, mx, my), InRect(cb, mx, my)
    Box(jb.x, jb.y, jb.w, jb.h, jOver and Color(62, 86, 52, 240) or Color(34, 46, 30, 235), jOver and Color(152, 224, 138) or COL.boxLine)
    draw.SimpleText("+ ВЕСЬ ХЛАМ", "ZDFTI.Item", jb.x + jb.w / 2, jb.y + jb.h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    Box(cb.x, cb.y, cb.w, cb.h, cOver and Color(88, 42, 40, 240) or Color(44, 28, 28, 235), cOver and Color(228, 128, 118) or COL.boxLine)
    draw.SimpleText("ОЧИСТИТЬ", "ZDFTI.Item", cb.x + cb.w / 2, cb.y + cb.h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    -- Зона сброса (перетаскивания) предметов на стол продажи
    local deckRect = { x = X(20), y = Y(86), w = S(586), h = S(750) }
    hitSellDeckRect = deckRect
    local dragOverDeck = drag and not drag.isSlot and drag.from ~= "trader" and drag.from ~= "container" and InRect(deckRect, mx, my)
    Box(deckRect.x, deckRect.y, deckRect.w, deckRect.h, Color(10, 12, 13, 225),
        dragOverDeck and COL.gold or COL.boxLine)
    if dragOverDeck then
        surface.SetDrawColor(235, 196, 86, 38)
        surface.DrawRect(deckRect.x + 1, deckRect.y + 1, deckRect.w - 2, deckRect.h - 2)
    end

    local entries = {}
    for uid, info in pairs(sellSelected) do
        entries[#entries + 1] = { uid = uid, info = info }
    end
    table.sort(entries, function(a, b) return (a.info.val or 0) > (b.info.val or 0) end)

    render.SetScissorRect(X(SELL_DECK_CLIP[1]), Y(SELL_DECK_CLIP[2]), X(SELL_DECK_CLIP[3]), Y(SELL_DECK_CLIP[4]), true)
    local cTop, cBot = Y(SELL_DECK_CLIP[2]), Y(SELL_DECK_CLIP[4])
    local cellW = S(184)
    local cellH = S(72)
    local gap = S(8)
    local perRow = 3
    local rows = math.ceil(#entries / perRow)

    if #entries == 0 then
        draw.SimpleText("Кликай или перетаскивай предметы", "ZDFTI.Mid", deckRect.x + deckRect.w / 2, deckRect.y + S(120), COL.ctxDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("из инвентаря или схрона справа", "ZDFTI.Small", deckRect.x + deckRect.w / 2, deckRect.y + S(148), COL.ctxDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    for i, e in ipairs(entries) do
        local col = (i - 1) % perRow
        local row = math.floor((i - 1) / perRow)
        local ix = X(28) + col * (cellW + gap)
        local iy = Y(SELL_DECK_CLIP[2] - leftScroll / s) + row * (cellH + gap)
        if iy + cellH > cTop and iy < cBot then
            local it = e.info.item
            local d = E.GetDef and E.GetDef(it.id) or nil
            local hov = InRect({ x = ix, y = iy, w = cellW, h = cellH }, mx, my)
            FilledBox(ix, iy, cellW, cellH)
            if d then
                local bg = ItemBgColor(d)
                surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
                surface.DrawRect(ix + 1, iy + 1, cellW - 2, cellH - 2)
                DrawItemVisual(screen, it.id, d, ix + S(4), iy + S(6), S(62), cellH - S(12), false, 255, SELL_DECK_CLIP, it, false)
                draw.SimpleTextOutlined(FitText(ShortItemName(d), "ZDFTI.Item", cellW - S(76)), "ZDFTI.Item",
                    ix + S(70), iy + S(8), COL.itemText, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 220))
                if (it.amt or 1) > 1 then
                    draw.SimpleTextOutlined("×" .. it.amt, "ZDFTI.Item",
                        ix + S(70), iy + S(27), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 220))
                end
            end
            draw.SimpleTextOutlined("+$" .. tostring(e.info.val or 0), "ZDFTI.Mid",
                ix + cellW - S(8), iy + cellH - S(8), Color(255, 226, 128), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 235))
            if hov then
                surface.SetDrawColor(235, 92, 86, 48)
                surface.DrawRect(ix + 1, iy + 1, cellW - 2, cellH - 2)
                surface.SetDrawColor(235, 118, 108, 220)
                surface.DrawOutlinedRect(ix, iy, cellW, cellH)
                draw.SimpleText("УБРАТЬ", "ZDFTI.Item", ix + cellW - S(8), iy + S(8), Color(255, 178, 168), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
            end
            hitSellDeckItems[#hitSellDeckItems + 1] = { uid = e.uid, x = ix, y = iy, w = cellW, h = cellH }
        end
    end
    render.SetScissorRect(0, 0, 0, 0, false)

    local contentH = rows * (cellH + gap) + S(12)
    local viewH = S(SELL_DECK_CLIP[4] - SELL_DECK_CLIP[2])
    leftScrollMax = math.max(0, contentH - viewH)
    leftScroll = math.Clamp(leftScroll, 0, leftScrollMax)

    -- Нижняя панель: ИТОГО + большая кнопка «ПРОДАТЬ»
    local fy, fh = Y(846), S(90)
    Box(X(20), fy, S(586), fh, Color(16, 18, 17, 245), COL.boxLine)
    draw.SimpleText(string.format("ПРЕДМЕТОВ: %d", cnt), "ZDFTI.Small", X(36), fy + S(26), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("ИТОГО: +" .. (E.FormatMoney and E.FormatMoney(totalVal) or ("$" .. totalVal)), "ZDFTI.Big", X(36), fy + S(58),
        cnt > 0 and Color(255, 226, 128) or COL.ctxDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local sb = { x = X(388), y = fy + S(16), w = S(202), h = S(58) }
    hitSellBtn = sb
    local sOver = cnt > 0 and InRect(sb, mx, my)
    Box(sb.x, sb.y, sb.w, sb.h,
        cnt > 0 and (sOver and Color(122, 162, 74, 250) or Color(86, 118, 52, 245)) or Color(32, 34, 34, 220),
        cnt > 0 and Color(188, 232, 126) or COL.boxLine)
    draw.SimpleText("ПРОДАТЬ", "ZDFTI.Big", sb.x + sb.w / 2, sb.y + sb.h / 2,
        cnt > 0 and color_white or COL.ctxDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

-- ── Правая колонка: 10-колоночный Схрон ИЛИ Лут-контейнер ИЛИ инфо вылазки ──
local function DrawRightColumn(prof, mx, my)
    hitTakeAllRect = nil
    local st = E.ClientState or {}
    local cont = st.container

    if cont and cont.grid then
        local sInfo = cont.search
        local scanning = (sInfo and sInfo.scanning and not sInfo.done) and true or false
        local searched = (sInfo and sInfo.done) and true or false
        local foundN = sInfo and (sInfo.found or 0) or 0

        Header(string.upper(cont.title or "LOOT"), X(1248), Y(56), S(510))
        if scanning then
            -- Фаза 1: кнопки нет, справа спиннер поиска
            hitTakeAllRect = nil
            local spin = ({ "-", "\\", "|", "/" })[(math.floor(RealTime() * 8) % 4) + 1]
            FastText("ИДЁТ ПОИСК " .. spin, "ZDFTI.Item", X(1894), Y(66),
                Color(232, 212, 160), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        else
            local ta = { x = X(1766), y = Y(54), w = S(128), h = S(24) }
            hitTakeAllRect = ta
            local over = InRect(ta, mx, my)
            local canTake = searched or foundN > 0
            Box(ta.x, ta.y, ta.w, ta.h,
                canTake and (over and Color(62, 128, 78, 240) or Color(42, 86, 54, 235)) or Color(30, 32, 32, 220),
                canTake and Color(118, 206, 134) or COL.boxLine)
            local taTxt = searched and "ВЗЯТЬ ВСЁ" or ((foundN > 0) and string.format("ВЗЯТЬ (%d)", foundN) or "ОБЫСК…")
            draw.SimpleText(taTxt, "ZDFTI.Item", ta.x + ta.w / 2, ta.y + ta.h / 2,
                canTake and color_white or COL.ctxDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local cClip = { RIGHT_CLIP[1], RIGHT_CLIP[2] + 34, RIGHT_CLIP[3], RIGHT_CLIP[4] }
        render.SetScissorRect(X(cClip[1]), Y(cClip[2]), X(cClip[3]), Y(cClip[4]), true)
        local g = cont.grid
        local cols = math.max(1, g.w or 6)
        local cSz = math.min(CellSize(), math.floor(S(640) / cols))
        if scanning then
            -- Слоты ещё не раскрыты: вся площадь контейнера в штриховку, предметов нет
            local rows = math.max(1, g.h or 6)
            local gx, gy = X(1248), Y(86 - rightScroll / s)
            local gW, gH = cols * cSz, rows * cSz
            StripeHatch(gx - 2, gy - 2, gW + 4, gH + 4, math.max(8, math.floor(cSz * 0.40)))
            surface.SetDrawColor(0, 0, 0, 140)
            for i = 1, cols - 1 do
                surface.DrawLine(gx + i * cSz, gy, gx + i * cSz, gy + gH)
            end
            for j = 1, rows - 1 do
                surface.DrawLine(gx, gy + j * cSz, gx + gW, gy + j * cSz)
            end
            FastText("НЕ ОБЫСКАНО", "ZDFTI.Big", gx + gW / 2, gy + gH / 2,
                Color(200, 196, 184, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            rightScrollMax = 0
            rightScroll = 0
        else
            local bot = DrawGridBlock("container", g, X(1248), Y(86 - rightScroll / s), cSz, cClip, nil)
            rightScrollMax = math.max(0, (bot - Y(86 - rightScroll / s)) - S(RIGHT_CLIP[4] - RIGHT_CLIP[2] - 40))
            rightScroll = math.Clamp(rightScroll, 0, rightScrollMax)
        end
        render.SetScissorRect(0, 0, 0, 0, false)
        return
    end

    if st.inBunker and prof.stash then
        local g = prof.stash
        Header(string.format("STASH  (%d×%d)", g.w, g.h), X(1248), Y(56), S(606))
        DrawSortButton("stash", X(1862), Y(56))
        local sClip = { RIGHT_CLIP[1], RIGHT_CLIP[2] + 32, RIGHT_CLIP[3], RIGHT_CLIP[4] }
        render.SetScissorRect(X(sClip[1]), Y(sClip[2]), X(sClip[3]), Y(sClip[4]), true)
        local cSz = math.min(CellSize(), math.floor(S(640) / math.max(1, g.w)))
        local bot = DrawGridBlock("stash", g, X(1248), Y(82 - rightScroll / s), cSz, sClip, nil)
        render.SetScissorRect(0, 0, 0, 0, false)
        rightScrollMax = math.max(0, (bot - Y(82 - rightScroll / s)) - S(RIGHT_CLIP[4] - RIGHT_CLIP[2] - 38))
        rightScroll = math.Clamp(rightScroll, 0, rightScrollMax)
        return
    end

    -- Полевой режим без открытого контейнера: лаконичная сводка EFT
    Header("ВЫЛАЗКА", X(1248), Y(56), S(646))
    Box(X(1248), Y(76), S(646), S(210), Color(12, 14, 15, 195), COL.boxLine)
    local endT = GetGlobalFloat("ZDF_RaidEnd", 0)
    local rem = endT > 0 and math.max(0, endT - CurTime()) or -1
    local tStr = rem >= 0 and string.format("%02d:%02d", math.floor(rem / 60), math.floor(rem % 60)) or "∞"
    draw.SimpleText("ОСТАЛОСЬ ВРЕМЕНИ: " .. tStr, "ZDFTI.Big", X(1268), Y(112), rem >= 0 and rem <= 120 and Color(235, 92, 82) or COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local armIt = prof.equip and prof.equip.armor
    if armIt then
        local ad = E.GetDef and E.GetDef(armIt.id)
        local maxA, cls = (ad and ad.armor) or 0, 2
        if E.GetEffectiveArmorStats then
            maxA, cls = E.GetEffectiveArmorStats(armIt)
        end
        draw.SimpleText(string.format("БРОНЯ: %d кл.  •  %d/%d", cls, math.Round(maxA * ((armIt.dur or 100) / 100)), maxA),
            "ZDFTI.Mid", X(1268), Y(156), COL.itemText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    else
        draw.SimpleText("БРОНЯ: не надета", "ZDFTI.Mid", X(1268), Y(156), COL.ctxDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    draw.SimpleText("ЛКМ — перетащить  •  R — повернуть  •  ПКМ — меню / плиты", "ZDFTI.Small", X(1268), Y(205), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("Двойной клик — открыть разгрузку / рюкзак / кейс / подсумок", "ZDFTI.Small", X(1268), Y(232), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("Shift+ЛКМ — быстрый перенос  •  TAB / ESC — закрыть", "ZDFTI.Small", X(1268), Y(259), COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

-- ── Нижняя полоса быстрых слотов [5–8] (строго ручные бинды prof.hotbar, без автозаполнения!) ──
E._quickBarRects = {}
function E._CanQuickInsertContainer(targetItem, srcItem)
    if not targetItem or not srcItem or not targetItem.id or not srcItem.id then return false end
    if targetItem.uid == srcItem.uid then return false end
    if not (E.IsOpenableContainer and E.IsOpenableContainer(targetItem.id)) then return false end
    if srcItem.inner and G.HasUidInside and G.HasUidInside(srcItem.inner, targetItem.uid) then return false end
    local sp = E.GetContainerSpec and E.GetContainerSpec(targetItem.id) or nil
    if not sp then return false end
    if sp.caseId and E.IsCaseItem and E.IsCaseItem(srcItem.id) then return false end
    if G.GridAllowsItem then
        local pseudo = { caseId = sp.caseId, isPouch = sp.isPouch, allowAll = sp.allowAll, kind = sp.kind }
        if not G.GridAllowsItem(pseudo, srcItem.id) then return false end
    end
    return true
end
function E._FindQuickBarItem(prof, uid)
    if not prof or not isstring(uid) or uid == "" then return nil, nil, nil end
    for _, gn in ipairs({ "pockets", "rig" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.uid == uid then
                    local d = E.GetDef and E.GetDef(it.id)
                    if d and (d.cat == "med" or d.cat == "food" or d.cat == "ammo" or d.isGrenade) then
                        return it, d, gn
                    end
                    return nil, nil, nil
                end
            end
        end
    end
    return nil, nil, nil
end

local function DrawQuickBar(prof)
    E._quickBarRects = {}
    surface.SetDrawColor(0, 0, 0, 185)
    surface.DrawRect(X(622), Y(956), S(600), S(88))
    surface.SetDrawColor(255, 255, 255, 55)
    surface.DrawRect(X(622), Y(952), S(600), S(4))
    draw.SimpleText("БЫСТРЫЙ", "ZDFTI.Item", X(640), Y(990), Color(156, 162, 152, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("ДОСТУП",  "ZDFTI.Item", X(640), Y(1008), Color(156, 162, 152, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    local hb = (prof and istable(prof.hotbar)) and prof.hotbar or {}
    local canDragBind = false
    if drag and not drag.isSlot and (drag.from == "pockets" or drag.from == "rig") and drag.item then
        local dd = E.GetDef and E.GetDef(drag.item.id)
        if dd and (dd.cat == "med" or dd.cat == "food" or dd.cat == "ammo" or dd.isGrenade) then
            canDragBind = true
        end
    end
    local mx, my = gui.MousePos()
    for i = 1, 4 do
        local qx, qy, qs = X(770 + (i - 1) * 76), Y(966), S(66)
        local uid = hb[tostring(i)] or hb[i]
        local qIt, qDef, qGn = E._FindQuickBarItem(prof, uid)
        E._quickBarRects[i] = { idx = i, x = qx, y = qy, w = qs, h = qs, item = qIt, def = qDef, gn = qGn }
        if qIt and qDef then
            FilledBox(qx, qy, qs, qs)
            DrawItemVisual(screen, qIt.id, qDef, qx + S(4), qy + S(8), qs - S(8), qs - S(12), false, 255, nil, qIt, false)
            local badge = ""
            if qDef.medMax and qDef.medMax > 1 then
                badge = tostring(math.ceil(tonumber(qIt.medRes) or qDef.medMax))
            elseif (qIt.amt or 1) > 1 then
                badge = "x" .. tostring(qIt.amt)
            end
            if badge ~= "" then
                draw.SimpleText(badge, "ZDFTI.Item", qx + qs - S(4), qy + qs - S(4), Color(235, 224, 178), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
            end
        else
            EmptySlot(qx, qy, qs, qs)
        end
        if canDragBind then
            local hov = InRect(E._quickBarRects[i], mx, my)
            surface.SetDrawColor(hov and Color(236, 206, 118, 255) or Color(196, 174, 108, 150))
            surface.DrawOutlinedRect(qx, qy, qs, qs, hov and 2 or 1)
        end
        if MAT.Key then Icon(MAT.Key, qx + S(2), qy + S(2), S(16), S(15)) end
        draw.SimpleText(tostring(4 + i), "ZDFTI.Item", qx + S(10), qy + S(9), Color(32, 32, 32), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

-- ── Плавающие перетаскиваемые EFT-окна открытых контейнеров (кейсы, разгрузки, рюкзаки, подсумки!) ──
local function DrawCaseWindows(prof, mx, my)
    hitCaseRects = {}
    for i = #caseWins, 1, -1 do
        local w = caseWins[i]
        local cIt = G.FindCaseInProfile and G.FindCaseInProfile(prof, w.uid) or nil
        if not cIt or not cIt.inner then
            table.remove(caseWins, i)
        end
    end
    for idx, w in ipairs(caseWins) do
        local cIt = G.FindCaseInProfile(prof, w.uid)
        local sp = E.GetContainerSpec and E.GetContainerSpec(cIt.id) or nil
        local title = string.upper((sp and sp.name) or "КОНТЕЙНЕР")
        local g = cIt.inner
        local cols = math.max(1, g.w or 3)
        local rows = math.max(1, g.h or 3)
        local baseCell = CellSize()
        local _, rawW, rawH = BuildPocketLayout(g, baseCell, S(7))
        local maxWinW, maxWinH = ScrW() - S(80), ScrH() - S(120)
        local fitK = 1
        if rawW > maxWinW then fitK = math.min(fitK, maxWinW / rawW) end
        if rawH > maxWinH then fitK = math.min(fitK, maxWinH / rawH) end
        local cSz = math.max(32, math.floor(baseCell * fitK))
        local _, gridW, gridH = BuildPocketLayout(g, cSz, S(7))
        local pad, titleH = S(10), S(24)
        local W = math.max(S(210), gridW + pad * 2)
        local H = titleH + gridH + pad * 2

        if w.dragOff then
            if input.IsMouseDown(MOUSE_LEFT) then
                w.x = mx - w.dragOff[1]
                w.y = my - w.dragOff[2]
            else
                w.dragOff = nil
            end
        end
        w.x = math.Clamp(w.x or (ScrW() - W) / 2, 4, ScrW() - W - 4)
        w.y = math.Clamp(w.y or (ScrH() - H) / 2, 4, ScrH() - H - 4)
        local wx, wy = math.Round(w.x), math.Round(w.y)

        local isTopWin = (idx == #caseWins)
        local usedCells = G.CountUsedCells and G.CountUsedCells(g) or (g.items and #g.items or 0)
        local capCells = (g.w or 0) * (g.h or 0)
        local hdrTitle = string.format("%s  [%d/%d]", title, usedCells, capCells)
        Box(wx, wy, W, H, Color(12, 14, 15, 248), isTopWin and Color(196, 162, 92) or Color(96, 102, 102))
        Box(wx + 1, wy + 1, W - 2, titleH, isTopWin and Color(42, 42, 34, 255) or Color(33, 36, 36, 255))
        if isTopWin then
            Box(wx + 1, wy + 1, W - 2, 2, COL.gold)
        end
        draw.SimpleText(FitText(hdrTitle, "ZDFTI.Head", W - S(62)), "ZDFTI.Head", wx + S(8), wy + 1 + titleH / 2, isTopWin and Color(246, 232, 192) or COL.headText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local sortR = { x = wx + W - S(52), y = wy + S(3), w = S(22), h = titleH - S(5) }
        local overS = InRect(sortR, mx, my)
        Box(sortR.x, sortR.y, sortR.w, sortR.h, overS and Color(58, 78, 62) or Color(24, 28, 26), COL.boxLine)
        DrawSortIcon(sortR.x + sortR.w / 2, sortR.y + sortR.h / 2, math.min(sortR.w, sortR.h) * 0.80, overS and color_white or COL.headText)

        local closeR = { x = wx + W - S(26), y = wy + S(2), w = S(22), h = titleH - S(4) }
        local overX = InRect(closeR, mx, my)
        draw.SimpleText("X", "ZDFTI.Head", closeR.x + closeR.w / 2, closeR.y + closeR.h / 2, overX and Color(240, 92, 82) or Color(195, 68, 60), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        local winClip = { (wx - ox) / s, (wy - oy) / s, (wx + W - ox) / s, (wy + H - oy) / s }
        DrawGridBlock("case:" .. w.uid, g, wx + pad, wy + titleH + pad, cSz, winClip, w.uid)
        render.SetScissorRect(0, 0, 0, 0, false)

        hitCaseRects[#hitCaseRects + 1] = {
            idx = idx, win = w, x = wx, y = wy, w = W, h = H,
            bodyRect = { x = wx, y = wy, w = W, h = H },
            titleRect = { x = wx, y = wy, w = W - S(56), h = titleH },
            sortRect = sortR, closeRect = closeR,
        }
    end
end

-- ── Скроллбары и полноценная EFT-подсказка при наведении (Tooltip) ──
local function DrawScrollbar(x, yTop, viewH, scroll, scrollMax)
    if scrollMax <= 1 then return end
    local bw = math.max(3, math.Round(S(5)))
    Box(x, yTop, bw, viewH, Color(14, 16, 17, 170))
    local total = viewH + scrollMax
    local thumbH = math.max(S(28), math.Round(viewH * (viewH / total)))
    local frac = math.Clamp(scroll / scrollMax, 0, 1)
    local ty = yTop + math.Round((viewH - thumbH) * frac)
    Box(x, ty, bw, thumbH, Color(138, 144, 142, 220))
end

local CAT_LABELS = {
    weapon = "ОРУЖИЕ", armor = "БРОНЕЖИЛЕТ", helmet = "ШЛЕМ",
    plate = "БРОНЕПЛИТА", helm_att = "ОБВЕС ШЛЕМА", rig = "РАЗГРУЗКА",
    backpack = "РЮКЗАК", pouch = "ПОДСУМОК", mag = "МАГАЗИН",
    ammo = "ПАТРОНЫ", med = "МЕДИЦИНА", food = "ЕДА / ВОДА",
    case = "КОНТЕЙНЕР", loot = "ТРОФЕЙ", attachment = "ОБВЕС",
    gear = "СНАРЯЖЕНИЕ",
}

local function DrawTooltip(hit, mx, my)
    if not hit or not hit.item then return end
    local it = hit.item
    local d = E.GetDef and E.GetDef(it.id) or nil
    if not d then return end

    local pad = S(10)
    local maxW = S(340)
    local innerW = maxW - pad * 2
    local accent = (E.Categories and E.Categories[d.cat] and E.Categories[d.cat].col) or Color(165, 178, 170)

    local rows = {}
    local function addRow(txt, col, font)
        if not txt or txt == "" then return end
        rows[#rows + 1] = { txt = txt, col = col or COL.itemText, font = font or "ZDFTI.Tip" }
    end

    local wt = E.GetUnitWeight and E.GetUnitWeight(it) or (d.weight or 0.2)
    local val = E.GetItemValue and E.GetItemValue(it) or 0
    local catName = CAT_LABELS[d.cat] or string.upper(tostring(d.cat or ""))
    local szTxt = string.format("%d×%d", d.w or 1, d.h or 1)
    if hit.isTrader and hit.offer then
        local off = hit.offer
        if istable(off.barter) and #off.barter > 0 then
            addRow(string.format("%s  •  %s  •  %.2f кг  •  БАРТЕР", catName, szTxt, wt), Color(168, 224, 152), "ZDFTI.Item")
            local _, brows = GetBarterStatus(GetProf(), off.barter)
            for _, br in ipairs(brows) do
                addRow(string.format("  • %s: %d/%d", br.name, br.have, br.need),
                    br.ok and Color(142, 232, 152) or Color(235, 118, 108), "ZDFTI.Item")
            end
        else
            local pVal = tonumber(off.price) or 0
            local pOk = ((GetProf() and GetProf().cash) or 0) >= pVal
            addRow(string.format("%s  •  %s  •  %.2f кг  •  ЦЕНА: $%d", catName, szTxt, wt, pVal),
                pOk and COL.gold or Color(235, 118, 108), "ZDFTI.Item")
            if off.isFlea then
                local pct = math.Round(((tonumber(off.markup) or 1) - 1) * 100)
                local mkCol = off.fleaDeal and Color(138, 232, 148) or (off.fleaHot and Color(246, 118, 92) or Color(246, 198, 98))
                local tag = off.fleaDeal and "ВЫГОДНО" or (off.fleaHot and "ДЕФИЦИТ" or "БАРАХОЛКА")
                addRow(string.format("%s  •  База: $%d  •  Наценка: +%d%%", tag, tonumber(off.basePrice) or pVal, pct), mkCol, "ZDFTI.Item")
                addRow("Продавец: " .. tostring(off.seller or "Неизвестный"), Color(185, 196, 192), "ZDFTI.Item")
            end
        end
    else
        addRow(string.format("%s  •  %s  •  %.2f кг  •  %s", catName, szTxt, wt, E.FormatMoney and E.FormatMoney(val) or ("$" .. val)), COL.gold, "ZDFTI.Item")
        if activeTab == "sell" and not hit.isSlot and hit.from ~= "container" then
            local sv = math.max(5, math.floor(val * GetSellRatio()))
            addRow(string.format("Цена продажи (%d%%): +$%d", math.Round(GetSellRatio() * 100), sv), Color(255, 228, 132), "ZDFTI.Item")
        end
    end

    local stackAmt = math.floor(tonumber(it.amt) or 1)
    local barInfo = nil

    if d.cat == "weapon" and not d.isGrenade and d.tierKey ~= "melee" and d.tierKey ~= "utility" then
        local cal = d.realCal or ""
        local clip = math.floor(tonumber(it.clipAmmo) or 0)
        local cMax = math.max(1, tonumber(d.clipSize) or 30)
        if cal ~= "" then addRow("Калибр: " .. cal .. string.format("   •   В оружии: %d/%d", clip, cMax), Color(195, 224, 242))
        else addRow(string.format("В оружии: %d/%d", clip, cMax), Color(195, 224, 242)) end
        if istable(it.atts) and A and A.CalcModsValue then
            local mv, mc = A.CalcModsValue(E.WeaponClassOf and E.WeaponClassOf(it.id) or d.cls, it.atts)
            if mc and mc > 0 then
                addRow(string.format("Модификации: ×%d (+%s)", mc, E.FormatMoney and E.FormatMoney(mv or 0) or tostring(mv or 0)), Color(148, 224, 156))
            end
        end
    elseif d.cat == "mag" then
        local maxA = math.max(1, tonumber(it.magCap) or tonumber(d.magCap or d.capacity) or 15)
        if it.isPreview or it.magAmmo == nil then
            addRow(string.format("Ёмкость: %d патр.%s", maxA, (d.realCal and d.realCal ~= "") and ("  (" .. d.realCal .. ")") or ""), Color(204, 212, 206))
            addRow("Подходит к оружию того же семейства/калибра", Color(152, 206, 232), "ZDFTI.Item")
        else
            local curA = math.floor(tonumber(it.magAmmo) or 0)
            local mc = curA <= 0 and Color(235, 92, 86) or (curA >= maxA * 0.8 and Color(138, 226, 152) or Color(242, 202, 102))
            addRow(string.format("Патроны: %d / %d%s", curA, maxA, (d.realCal and d.realCal ~= "") and ("  (" .. d.realCal .. ")") or ""), mc)
            barInfo = { frac = math.Clamp(curA / maxA, 0, 1), col = mc }
            addRow("2×ЛКМ — зарядить • перетащи коробку патронов сюда", Color(152, 206, 232), "ZDFTI.Item")
        end
    elseif d.cat == "armor" or d.slot == "helmet" then
        local maxA, cls = d.armor or 0, 2
        if E.GetEffectiveArmorStats then maxA, cls = E.GetEffectiveArmorStats(it) end
        local curA = math.Round(maxA * ((it.dur or 100) / 100))
        local ac = (it.dur or 100) < 35 and Color(235, 92, 86) or Color(142, 214, 246)
        addRow(string.format("Класс защиты: %d  •  Прочность: %d / %d", cls, curA, maxA), ac)
        barInfo = { frac = math.Clamp((it.dur or 100) / 100, 0, 1), col = ac }
        local gSlots = E.GetGearSlots and E.GetGearSlots(it.id)
        if istable(gSlots) and #gSlots > 0 then
            local installed = 0
            local mods = istable(it.gearMods) and it.gearMods or {}
            for _, sl in ipairs(gSlots) do
                local mv = mods[sl.key]
                local mid = istable(mv) and mv.id or mv
                if mid then
                    installed = installed + 1
                    local md = E.GetDef and E.GetDef(mid)
                    addRow("  + " .. sl.label .. ": " .. (md and md.name or tostring(mid)), Color(165, 224, 172), "ZDFTI.Item")
                end
            end
            if installed == 0 then
                addRow("Слотов для плит/обвесов: " .. #gSlots .. " (пусто — ПКМ)", Color(145, 152, 148), "ZDFTI.Item")
            end
        end
    elseif d.cat == "plate" or d.cat == "helm_att" then
        if d.armorClass or d.armor then
            addRow(string.format("Класс: %d  •  Броня: +%d", d.armorClass or 2, d.armor or 0), Color(142, 214, 246))
        end
        if d.hattType then
            addRow("Тип обвеса: " .. tostring(d.hattType), Color(195, 185, 232))
        end
    elseif d.cat == "case" or ((d.cat == "backpack" or d.cat == "rig" or d.cat == "pouch") and it.inner) then
        local inner = it.inner
        if inner then
            local ic = inner.items and #inner.items or 0
            local used = G.CountUsedCells and G.CountUsedCells(inner) or ic
            local cap = (inner.w or 0) * (inner.h or 0)
            addRow(string.format("Вместимость: %d×%d  •  Занято: %d/%d кл. (%d предм.)", inner.w or 0, inner.h or 0, used, cap, ic), Color(152, 214, 248))
        end
        if not hit.isSlot and hit.from ~= "container" then
            addRow("2×ЛКМ или ПКМ — открыть отдельное окно", Color(152, 206, 232), "ZDFTI.Item")
        end
    elseif d.medMax and d.medMax > 1 then
        local curR = math.ceil(tonumber(it.medRes) or d.medMax)
        local frac = math.Clamp(curR / d.medMax, 0, 1)
        local rc = frac >= 0.5 and Color(148, 224, 156) or (frac >= 0.25 and Color(242, 198, 92) or Color(235, 92, 86))
        if stackAmt > 1 then
            addRow(string.format("В стаке: ×%d  •  Верхний: %d/%d", stackAmt, curR, d.medMax), rc)
        else
            addRow(string.format("Осталось: %d / %d", curR, d.medMax), rc)
        end
        barInfo = { frac = frac, col = rc }
    elseif d.cat == "ammo" then
        if d.isSpeedloader then
            addRow("Мгновенно заряжает ЛЮБОЙ магазин", Color(148, 224, 156))
        else
            addRow(string.format("Калибр: %s  •  Количество: %d шт.", d.caliber or d.realCal or "—", stackAmt), Color(245, 226, 138))
            addRow("Перетащи на магазин этого калибра для зарядки", Color(152, 206, 232), "ZDFTI.Item")
        end
    elseif stackAmt > 1 then
        addRow("Количество в стаке: ×" .. stackAmt, Color(245, 226, 138))
    end

    -- Подсказка для креплений/планок ARC9: какие дочерние слоты открываются после установки
    if A and A.GetAttSubSlotInfo and A.IsAttItem and A.IsAttItem(it.id) then
        local _, subLbls = A.GetAttSubSlotInfo(it.id)
        if subLbls and #subLbls > 0 then
            local slotTxt = "Открывает слоты: " .. table.concat(subLbls, ", ")
            for _, ln in ipairs(WrapText(slotTxt, "ZDFTI.Item", innerW)) do
                addRow(ln, Color(128, 224, 245), "ZDFTI.Item")
            end
        end
    end

    -- Описание предмета (UTF-8 безопасный перенос строк)
    if d.desc and d.desc ~= "" then
        for _, ln in ipairs(WrapText(d.desc, "ZDFTI.Item", innerW)) do
            addRow(ln, Color(184, 188, 184), "ZDFTI.Item")
        end
    end

    -- Высота и ширина
    local titleLines = WrapText(d.name or it.id, "ZDFTI.TipT", innerW)
    local titleH = #titleLines * S(18) + S(8)
    local lineH = S(16)
    local bodyH = #rows * lineH + (barInfo and S(10) or 0)
    local hintH = S(18)
    local tw = maxW
    local th = titleH + pad + bodyH + S(4) + hintH + S(4)

    local tx = mx + S(18)
    local ty = my + S(18)
    if tx + tw > ScrW() - 6 then tx = mx - tw - S(14) end
    if ty + th > ScrH() - 6 then ty = my - th - S(14) end
    tx = math.max(6, tx)
    ty = math.max(6, ty)

    Box(tx, ty, tw, th, Color(12, 14, 15, 250), Color(92, 98, 96, 255))
    Box(tx + 1, ty + 1, tw - 2, titleH, Color(28, 32, 33, 255))
    surface.SetDrawColor(accent.r, accent.g, accent.b, 255)
    surface.DrawRect(tx + 1, ty + 1, tw - 2, math.max(2, math.Round(S(2))))

    for i, tl in ipairs(titleLines) do
        draw.SimpleText(tl, "ZDFTI.TipT", tx + pad, ty + S(6) + (i - 1) * S(18), Color(238, 240, 234), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end

    local cy = ty + titleH + S(6)
    for i, r in ipairs(rows) do
        draw.SimpleText(r.txt, r.font, tx + pad, cy, r.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        cy = cy + lineH
        if barInfo and i == 2 then
            local bx, bw = tx + pad, innerW
            Box(bx, cy + S(1), bw, S(5), Color(24, 28, 28, 255))
            surface.SetDrawColor(barInfo.col)
            surface.DrawRect(bx, cy + S(1), math.floor(bw * barInfo.frac), S(5))
            cy = cy + S(9)
        end
    end

    local hy = ty + th - hintH - S(2)
    surface.SetDrawColor(56, 60, 58, 220)
    surface.DrawRect(tx + pad, hy - S(2), innerW, 1)
    local hintTxt = hit.isTrader and "Перетащи в схрон/рюкзак • 2×ЛКМ купить • ПКМ меню"
        or (activeTab == "sell" and "ЛКМ добавить/убрать • перетащи на стол продажи"
        or "ЛКМ перетащить • R поворот • ПКМ меню • Shift+ЛКМ быстро")
    draw.SimpleText(hintTxt, "ZDFTI.Item", tx + pad, hy + S(2), Color(128, 134, 130), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

-- ── Панель TarkovInventoryScreen (настоящий VGUI EditablePanel на весь экран) ──
local function HitTopItem(mx, my)
    -- Сначала верхние плавающие окна (приоритет z-order!)
    for i = #caseWins, 1, -1 do
        local win = caseWins[i]
        for j = #hitItemRects, 1, -1 do
            local r = hitItemRects[j]
            if r.inWin == win.uid and InRect(r, mx, my) then return r end
        end
        for _, cr in ipairs(hitCaseRects) do
            if cr.win == win and InRect(cr, mx, my) then return nil, cr end
        end
    end
    for j = #hitItemRects, 1, -1 do
        local r = hitItemRects[j]
        if not r.inWin and InRect(r, mx, my) and InClip(r.clip, mx, my) then return r end
    end
    return nil
end

local PANEL = {}

function PANEL:Init()
    EnsureFonts()
    local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0
    self._barH = barH
    self:SetSize(ScrW(), math.max(360, ScrH() - barH))
    self:SetPos(0, 0)
    self:SetZPos(0)
    self:MakePopup()
    if self.SetPopupStayAtBack then self:SetPopupStayAtBack(true) end
    self:SetKeyboardInputEnabled(not E._ChatIsOpen)
    self:SetMouseInputEnabled(true)
    self.openT = SysTime()
    blurDirty = true
    if E.RaiseHubBottomBar then E.RaiseHubBottomBar() end
end

function PANEL:OnRemove()
    if E._TarkovScreen == self then E._TarkovScreen = nil end
    if IsValid(E._HealthMedPicker) then E._HealthMedPicker:Remove(); E._HealthMedPicker = nil end
    ClearModelCache()
    traderSearchEntry = nil
    lastHoverHit = nil
    activeCompat = nil
    activeCompatUid = nil
    activeCompatSrc = nil
    sellClickCand = nil
end

-- ── Вкладка «ЗДОРОВЬЕ» 1-в-1 из оригинала Escape from Tarkov (без темп./давл./рад./кислоты) ──
local function GetHealthSnapshot()
    local ply = LocalPlayer()
    local order = { "head", "thorax", "stomach", "rarm", "larm", "rleg", "lleg" }
    local defMax = { head = 35, thorax = 85, stomach = 70, rarm = 60, larm = 60, rleg = 65, lleg = 65 }
    local labels = {
        head    = "ГОЛОВА",
        thorax  = "ГРУДНАЯ КЛЕТКА",
        stomach = "ЖИВОТ",
        rarm    = "ПРАВАЯ РУКА",
        larm    = "ЛЕВАЯ РУКА",
        rleg    = "ПРАВАЯ НОГА",
        lleg    = "ЛЕВАЯ НОГА",
    }
    local out = {
        parts = {}, totalCur = 0, totalMax = 0, pkLeft = 0, hasTH = false,
        effects = {}, hpRate = 0, hydRate = 0, engRate = 0,
    }
    local TH = (E.TM and E.TM.HasHealth and E.TM.HasHealth()) and TarkovHealth or nil
    local st = (TH and TH.GetLocalState) and TH.GetLocalState() or nil
    local now = CurTime()
    local bleedCnt, hBleedCnt, fracCnt, freshCnt = 0, 0, 0, 0
    if TH and st and st.hp then
        out.hasTH = true
        out.pkLeft = math.max(0, (tonumber(st.pkEnd) or 0) - now)
        for _, p in ipairs(order) do
            local mxBase = tonumber(st.max and st.max[p]) or defMax[p] or 60
            local capMul = tonumber(st.cap and st.cap[p]) or 1
            local mx = math.max(1, mxBase * capMul)
            local cur = math.Clamp(tonumber(st.hp[p]) or 0, 0, mx)
            local cond = tonumber(st.cond and st.cond[p]) or 0
            local hBleed = (TH.C_HEAVYBLEED and bit.band(cond, TH.C_HEAVYBLEED) ~= 0) or false
            local lBleed = (TH.C_BLEED and bit.band(cond, TH.C_BLEED) ~= 0) or false
            local frac   = (TH.C_FRACTURE and bit.band(cond, TH.C_FRACTURE) ~= 0) or false
            local fresh  = (TH.C_FRESHWOUND and bit.band(cond, TH.C_FRESHWOUND) ~= 0) or false
            local limbPain = (st.pain == true) and (frac or (st.hitPain and st.hitPain[p] == true) or false) or false
            if hBleed then hBleedCnt = hBleedCnt + 1 end
            if lBleed then bleedCnt = bleedCnt + 1 end
            if frac   then fracCnt = fracCnt + 1 end
            if fresh  then freshCnt = freshCnt + 1 end
            out.parts[p] = {
                id = p, label = labels[p], cur = cur, max = mx, maxBase = mxBase,
                blacked = (cur <= 0), heavyBleed = hBleed, lightBleed = lBleed,
                fracture = frac, freshWound = fresh, pain = limbPain,
            }
            out.totalCur = out.totalCur + math.ceil(cur)
            out.totalMax = out.totalMax + math.ceil(mxBase)
        end

        -- Все системные эффекты из TarkovHealth (обезболивающие/вазелин, баффы/дебаффы стимов и еды,
        -- контузия, отравление, тремор, боль, обезвоживание, истощение, перевес)
        local bodyList
        if TH.GetBodyStatuses then
            local ok, res = pcall(TH.GetBodyStatuses, false)
            if ok and istable(res) then bodyList = res end
        end
        if bodyList then
            for _, ic in ipairs(bodyList) do
                if istable(ic) and ic[1] then
                    out.effects[#out.effects + 1] = {
                        icon = ic[1], count = tonumber(ic[2]) or 1,
                        left = tonumber(ic[3]), lines = istable(ic[4]) and ic[4] or nil,
                    }
                end
            end
        else
            -- Резервный сбор напрямую из состояния st, если версия TH без GetBodyStatuses
            if out.pkLeft > 0.1 then
                out.effects[#out.effects + 1] = { icon = "icon_painkiller", count = 1, left = out.pkLeft }
            end
            local concL = math.max(0, (tonumber(st.concEnd) or 0) - now)
            if concL > 0.1 then
                out.effects[#out.effects + 1] = { icon = "icon_concussion", count = 1, left = concL }
            end
            if st.toxin then
                out.effects[#out.effects + 1] = { icon = "icon_poison", count = 1 }
            else
                local poisL = math.max(0, (tonumber(st.poisonEnd) or 0) - now)
                if poisL > 0.1 then
                    out.effects[#out.effects + 1] = { icon = "icon_poison", count = 1, left = poisL }
                end
            end
            if st.pain and fracCnt > 0 then
                out.effects[#out.effects + 1] = { icon = "icon_pain", count = fracCnt }
            end
            if IsValid(ply) and ply:GetNW2Bool("th_dehydrated", false) then
                out.effects[#out.effects + 1] = { icon = "icon_dehydration", count = 1 }
            end
            if IsValid(ply) and ply:GetNW2Bool("th_exhausted", false) then
                out.effects[#out.effects + 1] = { icon = "icon_exhaustion", count = 1 }
            end
            if TH.GetStimEffects then
                local okB, buffs, bl = pcall(TH.GetStimEffects, "buffs")
                if okB and istable(buffs) and #buffs > 0 then
                    out.effects[#out.effects + 1] = { icon = "icon_buff", count = 1, left = tonumber(bl), lines = buffs }
                end
                local okD, debuffs, dl = pcall(TH.GetStimEffects, "debuffs")
                if okD and istable(debuffs) and #debuffs > 0 then
                    out.effects[#out.effects + 1] = { icon = "icon_debuff", count = 1, left = tonumber(dl), lines = debuffs }
                end
            end
        end

        -- Активное лечение аптечкой / регенерация и скорости расхода воды/энергии
        local stimHp, stimEng, stimHyd = 0, 0, 0
        if TH.GetStimRates then
            local okR, rh, re, rw = pcall(TH.GetStimRates)
            if okR then
                stimHp = tonumber(rh) or 0
                stimEng = tonumber(re) or 0
                stimHyd = tonumber(rw) or 0
            end
        end
        local medRate = IsValid(ply) and (tonumber(ply:GetNW2Float("tsu_heal_rate", 0)) or 0) or 0
        local regRate = IsValid(ply) and (tonumber(ply:GetNW2Float("th_regen_rate", 0)) or 0) or 0
        out.hpRate = stimHp + regRate + (medRate > 0 and (medRate / 60) or 0)
        out.engRate = stimEng
        out.hydRate = stimHyd
        if medRate > 0.05 then
            out.effects[#out.effects + 1] = {
                icon = "icon_healing", count = 1,
                lines = { { string.format("Аптечка +%.1f HP/с", medRate / 60) } },
            }
        end

        -- Сводка активных ран на конечностях (как в HUD тела TarkovHealth)
        if hBleedCnt > 0 then out.effects[#out.effects + 1] = { icon = "icon_heavybleed", count = hBleedCnt } end
        if bleedCnt > 0  then out.effects[#out.effects + 1] = { icon = "icon_bleed", count = bleedCnt } end
        if fracCnt > 0   then out.effects[#out.effects + 1] = { icon = "icon_fracture", count = fracCnt } end
        if freshCnt > 0  then out.effects[#out.effects + 1] = { icon = "icon_freshwound", count = freshCnt } end
    else
        local pHp = IsValid(ply) and math.max(0, ply:Health()) or 100
        local pMax = IsValid(ply) and math.max(1, ply:GetMaxHealth()) or 100
        local frac = math.Clamp(pHp / pMax, 0, 1)
        for _, p in ipairs(order) do
            local mx = defMax[p]
            local cur = (pHp <= 0) and 0 or math.Clamp(mx * frac, 0, mx)
            out.parts[p] = {
                id = p, label = labels[p], cur = cur, max = mx, maxBase = mx,
                blacked = (cur <= 0), heavyBleed = false, lightBleed = false,
                fracture = false, freshWound = false, pain = false,
            }
            out.totalCur = out.totalCur + math.ceil(cur)
            out.totalMax = out.totalMax + mx
        end
    end
    local prof = GetProf()
    local hyd = (TH and TH.GetHydration and IsValid(ply) and TH.GetHydration(ply))
        or (prof and prof.water) or (IsValid(ply) and ply:GetNWFloat("ZDF_Water", 100)) or 100
    local eng = (TH and TH.GetEnergy and IsValid(ply) and TH.GetEnergy(ply))
        or (prof and prof.hunger) or (IsValid(ply) and ply:GetNWFloat("ZDF_Hunger", 100)) or 100
    out.hydMax = (TH and TH.GetMaxHydration and IsValid(ply) and math.max(100, math.Round(tonumber(TH.GetMaxHydration(ply)) or 100))) or 100
    out.engMax = (TH and TH.GetMaxEnergy and IsValid(ply) and math.max(100, math.Round(tonumber(TH.GetMaxEnergy(ply)) or 100))) or 100
    out.hyd = math.Clamp(math.Round(tonumber(hyd) or 100), 0, out.hydMax)
    out.eng = math.Clamp(math.Round(tonumber(eng) or 100), 0, out.engMax)
    local inSafeUI = (E.IsInMenuHub and E.IsInMenuHub()) or (E.IsSafeHub and IsValid(ply) and E.IsSafeHub(ply)) or (E.IsBunkerMap and E.IsBunkerMap())
    if inSafeUI then
        local stimH = math.max(0, tonumber(out.hydRate) or 0)
        local stimE = math.max(0, tonumber(out.engRate) or 0)
        out.hydRate = (out.hyd < out.hydMax) and (0.15 + stimH) or stimH
        out.engRate = (out.eng < out.engMax) and (0.12 + stimE) or stimE
    end
    return out
end

local function LimbColor(pt)
    if pt.blacked then return Color(112, 24, 24, 235), Color(235, 68, 62) end
    local r = math.Clamp(pt.cur / math.max(1, pt.max), 0, 1)
    if r >= 0.72 then return Color(46, 178, 52, 238), Color(132, 224, 72)
    elseif r >= 0.45 then return Color(196, 186, 46, 238), Color(236, 218, 84)
    elseif r >= 0.22 then return Color(214, 118, 38, 238), Color(242, 152, 68)
    else return Color(198, 42, 38, 238), Color(244, 84, 76) end
end

local function CollectMedsForLimb(prof, part)
    local out = {}
    if not prof then return out end
    local seen = {}
    local inSafe = (E.IsInMenuHub and E.IsInMenuHub()) or (E.IsSafeHub and E.IsSafeHub(LocalPlayer())) or (E.IsBunkerMap and E.IsBunkerMap()) or false
    -- Схрон доступен только вне рейда: в рейде медикаменты берём ТОЛЬКО из карманов,
    -- разгрузки, рюкзака и подсумка (иначе список показывал вещи, которых с собой нет)
    local sources = { "pockets", "rig", "backpack", "pouch" }
    if inSafe then sources[#sources + 1] = "stash" end
    local TH = (E.TM and E.TM.HasHealth and E.TM.HasHealth()) and TarkovHealth or nil
    local TSU = (E.TM and E.TM.HasSupplies and E.TM.HasSupplies()) and TarkovSupplies or nil
    for _, gn in ipairs(sources) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef and E.GetDef(it.id)
                if d and (d.cat == "med" or d.tsuId) and d.cat ~= "food" then
                    local ok = true
                    local m = (TSU and TSU.Meds and d.tsuId) and TSU.Meds[d.tsuId] or nil
                    if TH and m and TH.GetLocalState then
                        local st = TH.GetLocalState()
                        if st and st.hp then
                            local hp = st.hp[part] or 0
                            local mx = (st.max and st.max[part] or 100) * ((st.cap and st.cap[part]) or 1)
                            local c = (st.cond and st.cond[part]) or 0
                            if m.kind == "bandage" then ok = (TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0)
                            elseif m.kind == "tourniquet" then ok = (TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0)
                            elseif m.kind == "splint" then ok = (TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
                            elseif m.kind == "surgery" then
                                ok = (hp <= 0 and (inSafe or not TH.CanOperate or TH.CanOperate(part))) or (m.fixFracture and hp > 0 and TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
                            elseif m.kind == "medkit" then
                                ok = (hp > 0 and hp < mx - 0.5)
                                    or (m.light and TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0)
                                    or (m.heavy and TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0)
                                    or (m.fracture and TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0)
                            elseif m.kind == "drug" then ok = true
                            else ok = false end
                        end
                    end
                    if ok and not seen[it.id] then
                        seen[it.id] = true
                        local kind = (m and m.kind) or "med"
                        local isStim = (kind == "drug")
                        local tag = "[МЕД]"
                        local tagCol = Color(142, 206, 94)
                        if kind == "medkit" then tag, tagCol = "[АПТ]", Color(128, 214, 92)
                        elseif kind == "bandage" then tag, tagCol = "[БИНТ]", Color(118, 192, 232)
                        elseif kind == "tourniquet" then tag, tagCol = "[ЖГТ]", Color(238, 92, 86)
                        elseif kind == "splint" then tag, tagCol = "[ШИН]", Color(236, 186, 78)
                        elseif kind == "surgery" then tag, tagCol = "[ХИР]", Color(214, 152, 238)
                        elseif kind == "drug" then tag, tagCol = "[СТИМ]", Color(224, 188, 96) end
                        local amtTxt = ((it.amt or 1) > 1) and (" (" .. tostring(it.amt) .. ")") or ""
                        out[#out + 1] = {
                            from = gn,
                            item = it,
                            name = d.name or it.id,
                            label = (d.name or it.id) .. amtTxt,
                            kind = kind,
                            isStim = isStim,
                            tag = tag,
                            tagCol = tagCol,
                            amt = it.amt or 1,
                        }
                    end
                end
            end
        end
    end
    local prio = { medkit = 1, tourniquet = 2, bandage = 3, splint = 4, surgery = 5, med = 6, drug = 7 }
    table.sort(out, function(a, b)
        local pa, pb = prio[a.kind] or 9, prio[b.kind] or 9
        if pa ~= pb then return pa < pb end
        return string.lower(a.name or "") < string.lower(b.name or "")
    end)
    return out
end

local function OpenCtxForHealthLimb(prof, part, mx, my)
    ctxMenu = nil
    if IsValid(E._HealthMedPicker) then E._HealthMedPicker:Remove(); E._HealthMedPicker = nil end
    local meds = CollectMedsForLimb(prof, part)
    local partNames = {
        head = "ГОЛОВА", thorax = "ГРУДЬ", stomach = "ЖИВОТ",
        rarm = "ПРАВАЯ РУКА", larm = "ЛЕВАЯ РУКА", rleg = "ПРАВАЯ НОГА", lleg = "ЛЕВАЯ НОГА",
    }
    local srcRu = { pockets = "карманы", rig = "разгрузка", backpack = "рюкзак", pouch = "подсумок", stash = "схрон" }

    local pw, ph = S(366), S(384)
    local px = math.Clamp(mx + S(8), S(12), math.max(S(12), ScrW() - pw - S(12)))
    local py = math.Clamp(my + S(4), S(12), math.max(S(12), ScrH() - ph - S(12)))

    -- Полноэкранный прозрачный перехватчик кликов снаружи, чтобы закрывать попап одним кликом
    local catcher = vgui.Create("EditablePanel")
    catcher:SetSize(ScrW(), ScrH())
    catcher:SetPos(0, 0)
    catcher:MakePopup()
    catcher:SetZPos(19000)
    catcher.OnMousePressed = function(s)
        if IsValid(s) then s:Remove() end
        if E._HealthMedPicker == s then E._HealthMedPicker = nil end
    end
    catcher.OnKeyCodePressed = function(s, key)
        if key == KEY_ESCAPE then
            s:Remove()
            if E._HealthMedPicker == s then E._HealthMedPicker = nil end
        end
    end
    E._HealthMedPicker = catcher

    local panel = vgui.Create("DPanel", catcher)
    panel:SetPos(px, py)
    panel:SetSize(pw, ph)
    panel.Paint = function(s, w, h)
        surface.SetDrawColor(12, 16, 14, 255)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(92, 102, 92, 220)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(208, 154, 48, 235)
        surface.DrawRect(0, 0, w, S(2))
        -- Заголовок части тела
        draw.SimpleText(partNames[part] or string.upper(part or ""), "ZDFTI.HpLimb", S(10), S(16), Color(238, 234, 218), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(tostring(#meds) .. " шт.", "ZDFTI.Small", w - S(34), S(16), Color(156, 166, 152), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    local closeBtn = vgui.Create("DButton", panel)
    closeBtn:SetPos(pw - S(28), S(3))
    closeBtn:SetSize(S(24), S(24))
    closeBtn:SetText("×")
    closeBtn:SetFont("ZDFTI.HpLimb")
    closeBtn:SetTextColor(Color(210, 214, 206))
    closeBtn.Paint = function() end
    closeBtn.DoClick = function()
        if IsValid(catcher) then catcher:Remove() end
        if E._HealthMedPicker == catcher then E._HealthMedPicker = nil end
    end

    -- Поле живого поиска с автофокусом!
    local searchBox = vgui.Create("DTextEntry", panel)
    searchBox:SetPos(S(8), S(32))
    searchBox:SetSize(pw - S(16), S(26))
    searchBox:SetFont("ZDFTI.Small")
    searchBox:SetText("")
    searchBox:SetUpdateOnType(true)
    searchBox:SetPlaceholderText("Поиск медикамента...")
    searchBox:SetTextColor(Color(238, 242, 234))
    searchBox:SetCursorColor(Color(238, 198, 92))
    searchBox:SetDrawLanguageID(false)
    searchBox.Paint = function(s, w, h)
        surface.SetDrawColor(24, 28, 25, 250)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(s:HasFocus() and Color(214, 158, 52, 235) or Color(76, 84, 76, 210))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        s:DrawTextEntryText(Color(238, 242, 234), Color(204, 152, 48, 160), Color(238, 198, 92))
        if (s:GetText() or "") == "" and not s:HasFocus() then
            draw.SimpleText("Поиск медикамента...", "ZDFTI.Small", S(6), h * 0.5, Color(132, 140, 128), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    -- Пилюли фильтров: ВСЁ | ЛЕЧЕНИЕ | СТИМЫ
    local filterMode = "all"
    local pillDefs = {
        { id = "all",  lbl = "ВСЁ" },
        { id = "heal", lbl = "ЛЕЧЕНИЕ" },
        { id = "stim", lbl = "СТИМЫ" },
    }
    local pillW = math.floor((pw - S(16) - S(8)) / 3)
    local rebuildList
    for i, pd in ipairs(pillDefs) do
        local pb = vgui.Create("DButton", panel)
        pb:SetPos(S(8) + (i - 1) * (pillW + S(4)), S(63))
        pb:SetSize(pillW, S(22))
        pb:SetText("")
        pb.Paint = function(s, w, h)
            local act = (filterMode == pd.id)
            local hov = s:IsHovered()
            surface.SetDrawColor(act and Color(188, 134, 38, 238) or (hov and Color(46, 54, 48, 235) or Color(26, 30, 27, 235)))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and Color(242, 198, 98) or Color(78, 86, 78, 195))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(pd.lbl, "ZDFTI.Small", w * 0.5, h * 0.5, act and Color(18, 16, 12) or Color(216, 222, 214), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        pb.DoClick = function()
            filterMode = pd.id
            if rebuildList then rebuildList() end
        end
    end

    -- Прокручиваемый список медикаментов
    local scroll = vgui.Create("DScrollPanel", panel)
    scroll:SetPos(S(6), S(90))
    scroll:SetSize(pw - S(12), ph - S(96))
    local vbar = scroll:GetVBar()
    if IsValid(vbar) then
        vbar:SetWide(S(6))
        vbar.Paint = function(_, w, h) surface.SetDrawColor(18, 22, 20, 200); surface.DrawRect(0, 0, w, h) end
        vbar.btnGrip.Paint = function(_, w, h) surface.SetDrawColor(112, 122, 108, 220); surface.DrawRect(0, 0, w, h) end
        vbar.btnUp.Paint = function() end
        vbar.btnDown.Paint = function() end
    end

    rebuildList = function()
        scroll:Clear()
        local q = string.Trim(string.lower(searchBox:GetText() or ""))
        local shown = 0
        for _, m in ipairs(meds) do
            local passCat = (filterMode == "all")
                or (filterMode == "heal" and not m.isStim)
                or (filterMode == "stim" and m.isStim)
            local hay = string.lower((m.name or "") .. " " .. (m.tag or "") .. " " .. (srcRu[m.from] or ""))
            local passQ = (q == "") or (string.find(hay, q, 1, true) ~= nil)
            if passCat and passQ then
                shown = shown + 1
                local fromN, uid = m.from, m.item.uid
                local row = scroll:Add("DButton")
                row:Dock(TOP)
                row:DockMargin(0, 0, 0, S(2))
                row:SetTall(S(30))
                row:SetText("")
                row.Paint = function(s, w, h)
                    local hov = s:IsHovered()
                    surface.SetDrawColor(hov and Color(52, 62, 52, 240) or Color(24, 28, 26, 225))
                    surface.DrawRect(0, 0, w, h)
                    if hov then
                        surface.SetDrawColor(214, 158, 52, 235)
                        surface.DrawRect(0, 0, S(2), h)
                    end
                    draw.SimpleText(m.tag or "[МЕД]", "ZDFTI.Small", S(6), h * 0.5, m.tagCol or Color(156, 214, 96), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    local lbl = m.label or m.name
                    if utf8 and utf8.len and (utf8.len(lbl) or 0) > 27 then
                        lbl = utf8.sub(lbl, 1, 26) .. "…"
                    end
                    draw.SimpleText(lbl, "ZDFTI.Small", S(54), h * 0.5, hov and Color(250, 250, 244) or Color(224, 228, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    draw.SimpleText(srcRu[m.from] or "", "ZDFTI.Item", w - S(6), h * 0.5, Color(142, 150, 138), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                end
                row.DoClick = function()
                    if E.PlayUISound then E.PlayUISound("ui_click") end
                    SendAct("use", function()
                        net.WriteString(fromN); net.WriteString(uid); net.WriteString(part); net.WriteUInt(0, 16)
                    end)
                    if IsValid(catcher) then catcher:Remove() end
                    if E._HealthMedPicker == catcher then E._HealthMedPicker = nil end
                end
            end
        end
        if shown == 0 then
            local empty = scroll:Add("DPanel")
            empty:Dock(TOP)
            empty:SetTall(S(46))
            empty.Paint = function(_, w, h)
                draw.SimpleText(#meds == 0 and "Нет подходящих медикаментов" or "Ничего не найдено", "ZDFTI.Small", w * 0.5, h * 0.5, Color(148, 154, 144), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
    end

    searchBox.OnValueChange = function() rebuildList() end
    searchBox.OnChange = function() rebuildList() end
    searchBox.OnEnter = function()
        -- Enter сразу закрывает? Оставляем фокус удобным.
    end
    rebuildList()
    timer.Simple(0.02, function()
        if IsValid(searchBox) then searchBox:RequestFocus() end
    end)
end

local function DrawLimbCard(pt, lx, ly, mx, my, isDragMed)
    local x, y, w = X(lx), Y(ly), S(200)
    local tabH, tabW = S(22), S(148)
    local barH = S(22)
    local totalH = tabH + barH
    local hov = (mx >= x and mx <= x + w and my >= y and my <= y + totalH)
    hitHealthLimbRects[#hitHealthLimbRects + 1] = { part = pt.id, x = x, y = y, w = w, h = totalH }

    local fillCol, edgeCol = LimbColor(pt)
    -- Скошенный заголовок вкладки EFT (как на image-76.png)
    draw.NoTexture()
    surface.SetDrawColor(hov and (isDragMed and Color(62, 118, 66, 240) or Color(44, 52, 46, 240)) or Color(20, 24, 22, 232))
    surface.DrawPoly({
        { x = x, y = y + tabH },
        { x = x, y = y },
        { x = x + tabW, y = y },
        { x = x + tabW + S(18), y = y + tabH },
    })
    surface.SetDrawColor(pt.blacked and Color(214, 56, 52, 235) or (hov and edgeCol or Color(92, 98, 92, 195)))
    surface.DrawLine(x, y, x + tabW, y)
    surface.DrawLine(x + tabW, y, x + tabW + S(18), y + tabH)
    surface.DrawLine(x, y, x, y + tabH)
    draw.SimpleText(pt.label, "ZDFTI.HpLimb", x + S(8), y + tabH / 2, pt.blacked and Color(255, 118, 112) or Color(230, 234, 228), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    -- Полоса HP
    local by = y + tabH - 1
    surface.SetDrawColor(10, 12, 11, 242)
    surface.DrawRect(x, by, w, barH)
    local frac = math.Clamp(pt.cur / math.max(1, pt.maxBase), 0, 1)
    if pt.blacked then
        surface.SetDrawColor(82, 20, 20, 230)
        surface.DrawRect(x + 2, by + 2, w - 4, barH - 4)
        if MAT.Stripes then
            surface.SetMaterial(MAT.Stripes)
            surface.SetDrawColor(210, 56, 50, 90)
            surface.DrawTexturedRectUV(x + 2, by + 2, w - 4, barH - 4, 0, 0, 6, 1)
        end
    else
        local fw = math.floor((w - 4) * frac)
        if fw > 0 then
            surface.SetDrawColor(fillCol)
            surface.DrawRect(x + 2, by + 2, fw, barH - 4)
            -- Верхний блик полосы EFT
            surface.SetDrawColor(255, 255, 255, 42)
            surface.DrawRect(x + 2, by + 2, fw, math.max(2, math.floor(barH * 0.28)))
        end
    end
    surface.SetDrawColor(pt.blacked and Color(224, 62, 56, 245) or (hov and (isDragMed and Color(156, 244, 152) or color_white) or Color(118, 124, 116, 220)))
    surface.DrawOutlinedRect(x, by, w, barH, (hov and isDragMed) and 2 or 1)

    local numTxt = string.format("%d/%d", math.ceil(pt.cur), math.ceil(pt.maxBase))
    draw.SimpleText(numTxt, "ZDFTI.HpNum", x + w / 2 + 1, by + barH / 2 + 1, Color(0, 0, 0, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(numTxt, "ZDFTI.HpNum", x + w / 2, by + barH / 2, pt.blacked and Color(255, 96, 92) or Color(248, 250, 244), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    -- Бейджи активных эффектов (кровь / тяж. кровь / перелом / свежая рана / боль / выбито) с переносом строк
    local badges = {}
    if pt.blacked    then badges[#badges + 1] = { "ВЫБИТО", Color(172, 28, 28, 242), nil } end
    if pt.heavyBleed then badges[#badges + 1] = { "ТЯЖ. КРОВЬ", Color(148, 22, 22, 245), MAT.StatHBleed } end
    if pt.lightBleed then badges[#badges + 1] = { "КРОВЬ", Color(180, 44, 34, 238), MAT.StatBleed } end
    if pt.fracture   then badges[#badges + 1] = { "ПЕРЕЛОМ", Color(176, 108, 26, 238), MAT.StatFrac } end
    if pt.freshWound then
        local fwMat = MAT.THIcons["icon_freshwound"]
        if fwMat == nil then
            fwMat = Material("tarkov_health/eft/icon_freshwound.png", "smooth mips")
            MAT.THIcons["icon_freshwound"] = (fwMat and not fwMat:IsError()) and fwMat or false
        end
        badges[#badges + 1] = { "СВ. РАНА", Color(148, 96, 28, 232), fwMat or nil }
    end
    if pt.pain       then badges[#badges + 1] = { "БОЛЬ", Color(156, 48, 42, 232), MAT.StatPain } end
    local bxOff, byOff = x, by + barH + S(3)
    local bh = S(18)
    for _, b in ipairs(badges) do
        local ic = b[3]
        local hasIc = (ic and ic ~= false and not ic:IsError())
        surface.SetFont("ZDFTI.HpLimb")
        local bw = surface.GetTextSize(b[1]) + S(hasIc and 28 or 12)
        if bxOff > x and (bxOff + bw > x + w + S(8)) then
            bxOff = x
            byOff = byOff + bh + S(3)
        end
        surface.SetDrawColor(b[2])
        surface.DrawRect(bxOff, byOff, bw, bh)
        surface.SetDrawColor(0, 0, 0, 180)
        surface.DrawOutlinedRect(bxOff, byOff, bw, bh)
        if hasIc then
            Icon(ic, bxOff + S(3), byOff + S(1), S(16), S(16))
            draw.SimpleText(b[1], "ZDFTI.HpLimb", bxOff + S(22), byOff + bh / 2, Color(252, 250, 246), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        else
            draw.SimpleText(b[1], "ZDFTI.HpLimb", bxOff + bw / 2, byOff + bh / 2, Color(252, 250, 246), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        bxOff = bxOff + bw + S(4)
    end
end

local function DrawHealthTab(prof, mx, my)
    hitHealthLimbRects = {}
    local snap = GetHealthSnapshot()
    local isDragMed = false
    if drag and not drag.isSlot and drag.item then
        local dd = E.GetDef and E.GetDef(drag.item.id)
        if dd and (dd.cat == "med" or dd.tsuId) then isDragMed = true end
    end

    -- Мягкое затемнение левой+центральной зоны (как оригинальный экран Здоровья)
    Box(X(18), Y(54), S(1196), S(988), Color(10, 14, 12, 138), Color(74, 82, 74, 120))

    -- Оригинальный рентген-скелет EFT с АК-74М (смещён влево, чтобы корпус стоял ровно по центру X=616!)
    local skW, skH = S(512), S(760)
    local skX, skY = X(548) - skW / 2, Y(92)
    if MAT.HealthSkel and not MAT.HealthSkel:IsError() then
        Icon(MAT.HealthSkel, skX, skY, skW, skH, Color(255, 255, 255, 245))
        -- Настоящие анатомические красные/жёлтые/оранжевые подсветки костей из EFT Wiki!
        local limbMats = {
            head    = MAT.LimbHead,
            thorax  = MAT.LimbThorax,
            stomach = MAT.LimbStomach,
            rarm    = MAT.LimbRarm,
            larm    = MAT.LimbLarm,
            rleg    = MAT.LimbRleg,
            lleg    = MAT.LimbLleg,
        }
        for p, lmat in pairs(limbMats) do
            local pt = snap.parts[p]
            if lmat and not lmat:IsError() and pt and (pt.blacked or pt.cur < pt.maxBase - 0.5 or pt.heavyBleed or pt.lightBleed or pt.fracture) then
                local r = pt.cur / math.max(1, pt.maxBase)
                local pulse = pt.blacked and (0.72 + 0.28 * math.sin(RealTime() * 5.2)) or 1.0
                local cr, cg, cb, al = 235, 38, 34, 220
                if pt.blacked then
                    cr, cg, cb, al = 225, 24, 24, math.floor(245 * pulse)
                elseif r >= 0.72 then
                    cr, cg, cb, al = 232, 206, 52, 130
                elseif r >= 0.45 then
                    cr, cg, cb, al = 242, 148, 38, 175
                elseif r >= 0.22 then
                    cr, cg, cb, al = 238, 72, 34, 205
                end
                Icon(lmat, skX, skY, skW, skH, Color(cr, cg, cb, al))
            end
        end
    end

    -- 7 карточек частей тела EFT (выровнены ровно по скелету, 1-в-1 с image-76.png)
    DrawLimbCard(snap.parts.head,    668, 128, mx, my, isDragMed)
    DrawLimbCard(snap.parts.thorax,  516, 256, mx, my, isDragMed)
    DrawLimbCard(snap.parts.rarm,    286, 366, mx, my, isDragMed)
    DrawLimbCard(snap.parts.stomach, 516, 376, mx, my, isDragMed)
    DrawLimbCard(snap.parts.larm,    756, 366, mx, my, isDragMed)
    DrawLimbCard(snap.parts.rleg,    362, 566, mx, my, isDragMed)
    DrawLimbCard(snap.parts.lleg,    676, 566, mx, my, isDragMed)

    -- Подсказка сверху слева
    draw.SimpleText(isDragMed and "Отпустите медикамент на нужную часть тела" or "ЛКМ по части тела — выбрать медикамент • перетащи аптечку из сетки справа",
        "ZDFTI.Small", X(36), Y(76), isDragMed and Color(164, 242, 146) or Color(156, 166, 156), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    -- ── Панель активных эффектов (справа, X=968..1200) — обезболивающие/вазелин, баффы/дебаффы стимов и еды, раны ──
    local fxX, fxY, fxW, fxMaxY = X(968), Y(108), S(232), Y(988)
    local fxList = snap.effects or {}
    local fxHeaderH = S(28)
    Box(fxX, fxY, fxW, fxHeaderH, Color(20, 25, 22, 232), Color(74, 84, 72, 180))
    draw.SimpleText("ЭФФЕКТЫ", "ZDFTI.HpLimb", fxX + S(10), fxY + fxHeaderH / 2, Color(214, 218, 204), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    if #fxList > 0 then
        local cntTxt = tostring(#fxList)
        surface.SetFont("ZDFTI.HpLimb")
        local cw = math.max(S(20), surface.GetTextSize(cntTxt) + S(10))
        Box(fxX + fxW - cw - S(6), fxY + S(5), cw, S(18), Color(46, 76, 40, 230), Color(132, 206, 86, 210))
        draw.SimpleText(cntTxt, "ZDFTI.HpLimb", fxX + fxW - cw / 2 - S(6), fxY + fxHeaderH / 2, Color(228, 248, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local cy = fxY + fxHeaderH + S(6)
    if #fxList == 0 then
        Box(fxX, cy, fxW, S(42), Color(14, 18, 16, 178), Color(62, 70, 62, 125))
        draw.SimpleText("Нет активных эффектов", "ZDFTI.Item", fxX + fxW / 2, cy + S(21), Color(128, 138, 128), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        local FX_META = {
            icon_painkiller     = { "ОБЕЗБОЛИВАЮЩЕЕ", Color(128, 216, 86),  Color(28, 46, 26, 228), nil },
            icon_buff           = { "ПОЛОЖ. ЭФФЕКТЫ", Color(138, 220, 90),  Color(26, 44, 26, 228), nil },
            icon_healing        = { "ЛЕЧЕНИЕ",        Color(124, 220, 118), Color(24, 46, 28, 228), MAT.Health },
            icon_debuff         = { "НЕГАТ. ЭФФЕКТЫ", Color(232, 84, 72),   Color(48, 22, 22, 228), nil },
            icon_concussion     = { "КОНТУЗИЯ",       Color(232, 108, 72),  Color(48, 26, 20, 228), nil },
            icon_poison         = { "ОТРАВЛЕНИЕ",     Color(196, 128, 232), Color(38, 24, 44, 228), nil },
            icon_pain           = { "БОЛЬ",           Color(232, 76, 68),   Color(48, 22, 22, 228), MAT.StatPain },
            icon_tremor         = { "ТРЕМОР РУК",     Color(232, 118, 62),  Color(46, 28, 20, 228), nil },
            icon_dehydration    = { "ОБЕЗВОЖИВАНИЕ",  Color(232, 166, 62),  Color(44, 34, 18, 228), MAT.Hydr },
            icon_exhaustion     = { "ИСТОЩЕНИЕ",      Color(232, 166, 62),  Color(44, 34, 18, 228), MAT.Energy },
            icon_overweight     = { "ПЕРЕВЕС",        Color(228, 178, 68),  Color(42, 36, 20, 228), nil },
            icon_critoverweight = { "КРИТ. ПЕРЕВЕС",  Color(232, 82, 68),   Color(48, 22, 22, 228), nil },
            icon_heavybleed     = { "ТЯЖ. КРОВЬ",     Color(224, 48, 44),   Color(48, 18, 18, 232), MAT.StatHBleed },
            icon_bleed          = { "КРОВЬ",          Color(226, 76, 58),   Color(46, 22, 20, 228), MAT.StatBleed },
            icon_fracture       = { "ПЕРЕЛОМ",        Color(232, 148, 48),  Color(46, 32, 18, 228), MAT.StatFrac },
            icon_freshwound     = { "СВЕЖАЯ РАНА",    Color(220, 166, 74),  Color(42, 34, 20, 228), nil },
        }
        local function fmtTime(sec)
            if not sec or sec <= 0 then return nil end
            local t = math.ceil(sec)
            if t >= 60 then
                return string.format("%d:%02d", math.floor(t / 60), t % 60)
            end
            return string.format("%d с", t)
        end
        local function trSub(str)
            local o = tostring(str or "")
            o = string.gsub(o, "Energy recovery", "Энергия")
            o = string.gsub(o, "Hydration recovery", "Гидратация")
            o = string.gsub(o, "Health recovery", "Реген HP")
            o = string.gsub(o, "Health regen", "Реген HP")
            o = string.gsub(o, "Stress Resistance", "Стрессоуст.")
            o = string.gsub(o, "Mag Drills", "Зарядка маг.")
            o = string.gsub(o, "Hand tremor", "Тремор рук")
            o = string.gsub(o, "Tunnel vision", "Туннельн. зрение")
            o = string.gsub(o, "Max weight", "Макс. вес")
            o = string.gsub(o, "Endurance", "Вынослив.")
            o = string.gsub(o, "Strength", "Сила")
            o = string.gsub(o, "Attention", "Внимание")
            o = string.gsub(o, "Intellect", "Интеллект")
            o = string.gsub(o, "Immunity", "Иммунитет")
            o = string.gsub(o, "Metabolism", "Метаболизм")
            o = string.gsub(o, "Charisma", "Харизма")
            o = string.gsub(o, "Health", "Здоровье")
            o = string.gsub(o, "Pain", "Боль")
            return o
        end
        local function getTHIcon(iconName, fallback)
            local c = MAT.THIcons[iconName]
            if c == nil then
                local m = Material("tarkov_health/eft/" .. iconName .. ".png", "smooth mips")
                c = (m and not m:IsError()) and m or false
                MAT.THIcons[iconName] = c
            end
            if c and c ~= false then return c end
            return fallback
        end

        for _, ef in ipairs(fxList) do
            local meta = FX_META[ef.icon] or { string.upper(string.gsub(ef.icon or "EFFECT", "^icon_", "")), Color(188, 194, 182), Color(24, 28, 26, 224), nil }
            local lines = ef.lines
            local nLines = lines and math.min(#lines, 8) or 0
            local cardH = S(30) + (nLines > 0 and (nLines * S(16) + S(6)) or 0)
            if cy + cardH > fxMaxY then break end

            local accent, bg = meta[2], meta[3]
            Box(fxX, cy, fxW, cardH, bg, Color(accent.r, accent.g, accent.b, 120))
            surface.SetDrawColor(accent.r, accent.g, accent.b, 235)
            surface.DrawRect(fxX, cy, S(3), cardH)

            local ic = getTHIcon(ef.icon, meta[4])
            local tx = fxX + S(10)
            if ic and not ic:IsError() then
                Icon(ic, fxX + S(8), cy + S(5), S(20), S(20))
                tx = fxX + S(33)
            end

            local rightTxt = fmtTime(ef.left) or ((ef.count and ef.count > 1) and ("×" .. tostring(ef.count)) or nil)
            if rightTxt then
                draw.SimpleText(rightTxt, "ZDFTI.HpLimb", fxX + fxW - S(8), cy + S(15), accent, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
            draw.SimpleText(meta[1], "ZDFTI.HpLimb", tx, cy + S(15), Color(244, 246, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            if nLines > 0 then
                local ly = cy + S(30)
                local subCol = (ef.icon == "icon_buff" or ef.icon == "icon_healing" or ef.icon == "icon_painkiller") and Color(162, 224, 106)
                    or ((ef.icon == "icon_debuff" or ef.icon == "icon_critoverweight") and Color(238, 118, 102) or Color(196, 200, 186))
                for i = 1, nLines do
                    local ln = lines[i]
                    local lbl = trSub(isstring(ln) and ln or (istable(ln) and ln[1] or ""))
                    local lTime = (istable(ln) and tonumber(ln[2])) and fmtTime(ln[2]) or nil
                    if lTime then
                        draw.SimpleText(lTime, "ZDFTI.Item", fxX + fxW - S(8), ly + S(7), subCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                    end
                    -- UTF-8-безопасная обрезка по реальной ширине, чтобы не рвать кириллицу и не задевать таймер
                    surface.SetFont("ZDFTI.Item")
                    local maxLblW = fxW - S(20) - (lTime and (surface.GetTextSize(lTime) + S(10)) or 0)
                    if surface.GetTextSize(lbl) > maxLblW then
                        while #lbl > 0 and surface.GetTextSize(lbl .. "…") > maxLblW do
                            local pos = #lbl
                            while pos > 1 and string.byte(lbl, pos) >= 128 and string.byte(lbl, pos) < 192 do
                                pos = pos - 1
                            end
                            lbl = string.sub(lbl, 1, pos - 1)
                        end
                        lbl = lbl .. "…"
                    end
                    draw.SimpleText(lbl, "ZDFTI.Item", fxX + S(10), ly + S(7), subCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                    ly = ly + S(16)
                end
            end

            cy = cy + cardH + S(5)
        end
    end

    -- Итоговая нижняя панель (ТОЛЬКО здоровье + гидратация + энергия + живые стрелки скорости из TarkovHealth!)
    local hpFrac = snap.totalCur / math.max(1, snap.totalMax)
    local hpCol = (hpFrac >= 0.72) and Color(158, 224, 52) or (hpFrac >= 0.45 and Color(236, 212, 74) or (hpFrac >= 0.22 and Color(242, 144, 54) or Color(238, 66, 62)))
    local sumY = Y(846)
    local curStr = tostring(snap.totalCur)
    local maxStr = "/" .. tostring(snap.totalMax)
    surface.SetFont("ZDFTI.HpBig"); local wCur = surface.GetTextSize(curStr)
    surface.SetFont("ZDFTI.HpMid"); local wMax = surface.GetTextSize(maxStr)
    local totW = S(46) + wCur + S(6) + wMax
    local sx0 = X(560) - totW / 2
    Icon(MAT.Health, sx0, sumY - S(20), S(38), S(38), hpCol)
    draw.SimpleText(curStr, "ZDFTI.HpBig", sx0 + S(46), sumY, hpCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText(maxStr, "ZDFTI.HpMid", sx0 + S(46) + wCur + S(6), sumY + S(8), Color(168, 174, 168), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    if math.abs(snap.hpRate or 0) >= 0.01 then
        local up = snap.hpRate > 0
        draw.SimpleText(string.format("%s %.2f/с", up and "▲" or "▼", math.abs(snap.hpRate)),
            "ZDFTI.HpLimb", sx0 + S(46) + wCur + S(8), sumY - S(12),
            up and Color(132, 224, 108) or Color(238, 86, 78), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    -- Гидратация и Энергия (подняты выше линии быстрого доступа Y=952, без конфликта/перекрытия!)
    local vy = Y(906)
    local hCol = snap.hyd < 25 and Color(232, 74, 68) or Color(86, 182, 236)
    local eCol = snap.eng < 25 and Color(232, 74, 68) or Color(236, 198, 92)
    -- Гидратация (слева)
    local hx = X(404)
    Icon(MAT.Hydr, hx, vy - S(16), S(24), S(32), hCol)
    local hw = draw.SimpleText(tostring(snap.hyd), "ZDFTI.Big", hx + S(32), vy, hCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("/" .. snap.hydMax, "ZDFTI.Small", hx + S(32) + hw + S(4), vy + S(6), Color(164, 172, 168), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    if math.abs(snap.hydRate or 0) >= 0.01 then
        local up = snap.hydRate > 0
        draw.SimpleText(string.format("%s %.2f", up and "▲" or "▼", math.abs(snap.hydRate)),
            "ZDFTI.HpLimb", hx + S(32) + hw + S(4), vy - S(9),
            up and Color(118, 206, 246) or Color(238, 96, 86), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    -- Энергия (справа)
    local ex = X(612)
    Icon(MAT.Energy, ex, vy - S(16), S(24), S(32), eCol)
    local ew = draw.SimpleText(tostring(snap.eng), "ZDFTI.Big", ex + S(32), vy, eCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("/" .. snap.engMax, "ZDFTI.Small", ex + S(32) + ew + S(4), vy + S(6), Color(164, 172, 168), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    if math.abs(snap.engRate or 0) >= 0.01 then
        local up = snap.engRate > 0
        draw.SimpleText(string.format("%s %.2f", up and "▲" or "▼", math.abs(snap.engRate)),
            "ZDFTI.HpLimb", ex + S(32) + ew + S(4), vy - S(9),
            up and Color(168, 224, 98) or Color(238, 96, 86), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
end

-- Общая таблица функций рендера для PANEL:Paint (защита от лимита LuaJIT 60 upvalues!)
local DR = {
    EnsureFonts = EnsureFonts,
    CaptureBlurBG = CaptureBlurBG,
    DrawLiveBlurBG = DrawLiveBlurBG,
    ProcessBakeQueue = ProcessBakeQueue,
    BuildCompatMatcher = BuildCompatMatcher,
    DrawTabs = DrawTabs,
    EnsureTraderSearchBox = EnsureTraderSearchBox,
    DrawCarriersInCol = DrawCarriersInCol,
    DrawCarriers = DrawCarriers,
    DrawScrollbar = DrawScrollbar,
    DrawTraderStashCol = DrawTraderStashCol,
    DrawTraderRightCol = DrawTraderRightCol,
    DrawSellLeftCol = DrawSellLeftCol,
    DrawRightColumn = DrawRightColumn,
    DrawQuickBar = DrawQuickBar,
    DrawEquipment = DrawEquipment,
    DrawStats = DrawStats,
    DrawHealthTab = DrawHealthTab,
    DrawCaseWindows = DrawCaseWindows,
    HitTopItem = HitTopItem,
    Box = Box,
    InRect = InRect,
    CellSize = CellSize,
    ItemBgColor = ItemBgColor,
    DrawItemVisual = DrawItemVisual,
    DrawTooltip = DrawTooltip,
    DrawSingleCtx = DrawSingleCtx,
    MeasureCtx = MeasureCtx,
    LEFT_CLIP = LEFT_CLIP,
    MID_CLIP = MID_CLIP,
    RIGHT_CLIP = RIGHT_CLIP,
    SELL_DECK_CLIP = SELL_DECK_CLIP,
    TRADER_CLIP = TRADER_CLIP,
    COL = COL,
}

local function ResetPaintHits()
    hitItemRects, hitSlotRects, hitZones, hitSortBtns = {}, {}, {}, {}
    hitTraderCatBtns, hitTraderRerollBtn = {}, nil
    hitSellDeckRect, hitSellDeckItems, hitSellBtn, hitSellClearBtn, hitSellJunkBtn = nil, {}, nil, nil, nil
    hitHealthLimbRects = {}
end

local function SetActiveCompat(srcItem)
    local srcKey = srcItem and (srcItem.uid or srcItem.id) or nil
    local now = RealTime()
    if srcKey ~= activeCompatUid or (srcKey and (now - compatCacheTime) > 0.8) then
        activeCompatUid = srcKey
        activeCompatSrc = srcKey
        activeCompat = srcItem and BuildCompatMatcher(srcItem) or nil
        compatResultCache = setmetatable({}, { __mode = "k" })
        compatCacheTime = now
    end
end

local function PaintCtxOverlay(mx, my)
    if not ctxMenu then return end
    local c = ctxMenu
    c.hoverIdx = nil
    local mx0, my0, mw, mh, rects = DrawSingleCtx(c.opts, c.x, c.y, nil)
    c.x, c.y, c.w, c.h, c.rects = mx0, my0, mw, mh, rects
    for i, r in pairs(rects) do
        if r and InRect(r, mx, my) then
            c.hoverIdx = i
            if c.opts[i] and c.opts[i].sub then
                if c.subIdx ~= i then c.subIdx = i; c.sub2Idx = nil end
            else
                c.subIdx = nil; c.sub2Idx = nil
            end
            break
        end
    end
    if c.hoverIdx then DrawSingleCtx(c.opts, c.x, c.y, c.hoverIdx) end

    if c.subIdx and c.opts[c.subIdx] and c.opts[c.subIdx].sub then
        local sOpts = c.opts[c.subIdx].sub
        local sr = c.rects[c.subIdx]
        if sr then
            local swEst = MeasureCtx(sOpts)
            local sxReq = (c.x + c.w - 2 + swEst > ScrW() - 4) and (c.x - swEst + 2) or (c.x + c.w - 2)
            local sx, sy, sw, sh, sRects = DrawSingleCtx(sOpts, sxReq, sr.y, nil)
            c.subRect = { x = sx, y = sy, w = sw, h = sh, rects = sRects, opts = sOpts }
            local sHov = nil
            for i, r in pairs(sRects) do
                if r and InRect(r, mx, my) then
                    sHov = i
                    if sOpts[i] and sOpts[i].sub then c.sub2Idx = i else c.sub2Idx = nil end
                    break
                end
            end
            if sHov then DrawSingleCtx(sOpts, sx, sy, sHov) end

            if c.sub2Idx and sOpts[c.sub2Idx] and sOpts[c.sub2Idx].sub then
                local s2Opts = sOpts[c.sub2Idx].sub
                local s2r = sRects[c.sub2Idx]
                if s2r then
                    local s2wEst = MeasureCtx(s2Opts)
                    local s2xReq = (sx + sw - 2 + s2wEst > ScrW() - 4) and (sx - s2wEst + 2) or (sx + sw - 2)
                    local s2x, s2y, s2w, s2h, s2Rects = DrawSingleCtx(s2Opts, s2xReq, s2r.y, nil)
                    c.sub2Rect = { x = s2x, y = s2y, w = s2w, h = s2h, rects = s2Rects, opts = s2Opts }
                    local s2Hov = nil
                    for i, r in pairs(s2Rects) do if r and InRect(r, mx, my) then s2Hov = i; break end end
                    if s2Hov then DrawSingleCtx(s2Opts, s2x, s2y, s2Hov) end
                else
                    c.sub2Rect = nil
                end
            else
                c.sub2Rect = nil
            end
        else
            c.subRect, c.sub2Rect = nil, nil
        end
    else
        c.subRect, c.sub2Rect = nil, nil
    end
end

local function PreparePaintBlur(w, h)
    local liveBlur = cvLiveBlur:GetBool()
    if not liveBlur and (blurDirty or blurW ~= w or blurH ~= h) then
        render.SetScissorRect(0, 0, 0, 0, false)
        CaptureBlurBG()
    end
    if #rtBakeQueue > 0 then
        render.SetScissorRect(0, 0, 0, 0, false)
        ProcessBakeQueue(3)
    end
    if liveBlur then
        DrawLiveBlurBG(w, h)
    elseif blurMat and not blurMat:IsError() then
        surface.SetDrawColor(255, 255, 255, 255)
        surface.SetMaterial(blurMat)
        surface.DrawTexturedRect(0, 0, w, h)
    end
end

function PANEL:Paint(w, h)
    local _t0 = SysTime()
    local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0
    if self._barH ~= barH then
        self._barH = barH
        local nh = math.max(360, ScrH() - barH)
        self:SetSize(ScrW(), nh)
        h = nh
        blurDirty = true
    end
    DR.EnsureFonts()
    local prof = GetProf()
    local mx, my = gui.MousePos()
    ResetPaintHits()

    -- 1. Размытый фон Escape from Tarkov + очередь запекания 3D-иконок
    PreparePaintBlur(w, h)

    -- 2. Активный фильтр совместимости (приоритет у drag, иначе наведение!)
    local srcItem = (drag and drag.item) or (not ctxMenu and lastHoverHit and lastHoverHit.item) or nil
    SetActiveCompat(srcItem)

    surface.SetDrawColor(0, 0, 0, 178)
    surface.DrawRect(X(12),   Y(45), S(603), S(903))
    surface.DrawRect(X(622),  Y(45), S(600), S(903))
    surface.DrawRect(X(1232), Y(45), S(676), S(999))

    -- Верхний градиентный бар + вкладки + БАЛАНС + BACK
    local by0, by1 = math.Round(Y(0)), math.Round(Y(42))
    surface.SetDrawColor(0, 0, 0, 120)
    surface.DrawRect(0, by0, w, by1 - by0 + 1)
    if IC.gradU and not IC.gradU:IsError() then
        surface.SetMaterial(IC.gradU)
        surface.SetDrawColor(0, 0, 0, 95)
        surface.DrawTexturedRect(0, by0, w, by1 - by0 + 1)
    end
    if (activeTab == "trader" or activeTab == "flea" or activeTab == "sell") and not (E.ClientState and E.ClientState.inBunker) then
        activeTab = "gear"
    end
    DR.DrawTabs(activeTab, mx, my)

    surface.SetFont("ZDFTI.Back")
    local bw, bh = surface.GetTextSize("BACK")
    hitBackRect = { x = X(1892) - bw, y = Y(22) - bh / 2, w = bw, h = bh }
    draw.SimpleText("BACK", "ZDFTI.Back", X(1892), Y(22), DR.InRect(hitBackRect, mx, my) and color_white or Color(230, 232, 228), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    if prof then
        local cashTxt = E.FormatMoney and E.FormatMoney(prof.cash or 0) or ("$" .. tostring(prof.cash or 0))
        draw.SimpleText(cashTxt, "ZDFTI.Mid", hitBackRect.x - S(26), Y(22), DR.COL.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    DR.EnsureTraderSearchBox(self)

    if not prof then
        draw.SimpleText("Загрузка профиля...", "ZDFTI.Big", w / 2, h / 2, DR.COL.headText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        return
    end

    if activeTab == "trader" or activeTab == "flea" then
        leftScroll, leftScrollMax = DR.DrawCarriersInCol(prof, 32, 602, DR.LEFT_CLIP, leftScroll)
        DR.DrawScrollbar(X(606), Y(DR.LEFT_CLIP[2] + 6), S(DR.LEFT_CLIP[4] - DR.LEFT_CLIP[2] - 12), leftScroll, leftScrollMax)
        DR.DrawTraderStashCol(prof)
        DR.DrawScrollbar(X(1214), Y(DR.MID_CLIP[2] + 34), S(DR.MID_CLIP[4] - DR.MID_CLIP[2] - 40), midScroll, midScrollMax)
        DR.DrawTraderRightCol(prof, mx, my, activeTab == "flea")
        DR.DrawScrollbar(X(1899), Y(DR.TRADER_CLIP[2] + 6), S(DR.TRADER_CLIP[4] - DR.TRADER_CLIP[2] - 12), rightScroll, rightScrollMax)
        DR.DrawQuickBar(prof)
    elseif activeTab == "sell" then
        DR.DrawSellLeftCol(prof, mx, my)
        DR.DrawScrollbar(X(608), Y(DR.SELL_DECK_CLIP[2]), S(DR.SELL_DECK_CLIP[4] - DR.SELL_DECK_CLIP[2]), leftScroll, leftScrollMax)
        DR.DrawCarriers(prof)
        DR.DrawScrollbar(X(1214), Y(DR.MID_CLIP[2] + 6), S(DR.MID_CLIP[4] - DR.MID_CLIP[2] - 12), midScroll, midScrollMax)
        DR.DrawRightColumn(prof, mx, my)
        DR.DrawScrollbar(X(1899), Y(DR.RIGHT_CLIP[2] + 34), S(DR.RIGHT_CLIP[4] - DR.RIGHT_CLIP[2] - 40), rightScroll, rightScrollMax)
        DR.DrawQuickBar(prof)
    elseif activeTab == "tasks" then
        if E.QuestsUI and E.QuestsUI.DrawTab then E.QuestsUI.DrawTab(prof, mx, my, X, Y, S) end
        return
    elseif activeTab == "health" then
        DR.DrawHealthTab(prof, mx, my)
        DR.DrawRightColumn(prof, mx, my)
        DR.DrawScrollbar(X(1899), Y(DR.RIGHT_CLIP[2] + 34), S(DR.RIGHT_CLIP[4] - DR.RIGHT_CLIP[2] - 40), rightScroll, rightScrollMax)
        DR.DrawQuickBar(prof)
    else
        DR.DrawEquipment(prof)
        DR.DrawStats(prof)
        DR.DrawCarriers(prof)
        DR.DrawScrollbar(X(1214), Y(DR.MID_CLIP[2] + 6), S(DR.MID_CLIP[4] - DR.MID_CLIP[2] - 12), midScroll, midScrollMax)
        DR.DrawRightColumn(prof, mx, my)
        DR.DrawScrollbar(X(1899), Y(DR.RIGHT_CLIP[2] + 34), S(DR.RIGHT_CLIP[4] - DR.RIGHT_CLIP[2] - 40), rightScroll, rightScrollMax)
        DR.DrawQuickBar(prof)
    end
    DR.DrawCaseWindows(prof, mx, my)

    -- Определение предмета под курсором (рамка наведения + тултип!)
    local curHover = (not drag and not ctxMenu) and DR.HitTopItem(mx, my) or nil
    lastHoverHit = curHover
    if curHover then
        if curHover.clip then
            render.SetScissorRect(X(curHover.clip[1]), Y(curHover.clip[2]), X(curHover.clip[3]), Y(curHover.clip[4]), true)
        end
        surface.SetDrawColor(255, 255, 255, 22)
        surface.DrawRect(curHover.x + 1, curHover.y + 1, curHover.w - 2, curHover.h - 2)
        surface.SetDrawColor(228, 232, 220, 200)
        surface.DrawOutlinedRect(curHover.x, curHover.y, curHover.w, curHover.h)
        if curHover.clip then
            render.SetScissorRect(0, 0, 0, 0, false)
        end
    end

    -- Подсказка-статус зарядки магазина
    if E.MagPackState and E.MagPackState.active then
        local pk = E.MagPackState
        local pw, ph = S(420), S(40)
        local px, py = (w - pw) / 2, Y(990)
        DR.Box(px, py, pw, ph, Color(14, 16, 13, 248), Color(235, 175, 85))
        local frac = math.Clamp((pk.cur or 0) / math.max(1, pk.max or 1), 0, 1)
        DR.Box(px + S(10), py + S(24), pw - S(20), S(9), Color(26, 29, 24))
        DR.Box(px + S(10), py + S(24), math.floor((pw - S(20)) * frac), S(9), Color(235, 175, 85))
        draw.SimpleText(string.format("ЗАРЯДКА: %s  %d/%d  •  [X] стоп", pk.magName or "Маг.", pk.cur or 0, pk.max or 1),
            "ZDFTI.Item", px + pw / 2, py + S(12), Color(245, 225, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- Призрак перетаскиваемого предмета (2D PNG или 3D-модель!) + живой автоподбор слота!
    if drag then
        if not input.IsMouseDown(MOUSE_LEFT) then
            drag = nil
        else
            -- Подсветка цели при наведении обвеса / плиты / навесного / магазина на оружие или броню!
            local modBadge = nil
            if not drag.isSlot and drag.from ~= "trader" and drag.from ~= "flea" and drag.from ~= "container" and E.FindAutoModSlot then
                local hovT = DR.HitTopItem(mx, my)
                if hovT and hovT.item and not hovT.isTrader and hovT.from ~= "container" and hovT.item.uid ~= drag.uid then
                    local match, isModCat = E.FindAutoModSlot(hovT.item, drag.item.id, hovT.isSlot)
                    if isModCat then
                        local hc = hovT.clip
                        if hc then render.SetScissorRect(X(hc[1]), Y(hc[2]), X(hc[3]), Y(hc[4]), true) end
                        if match and not match.needsEquip then
                            surface.SetDrawColor(56, 178, 92, 68)
                            surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                            surface.SetDrawColor(118, 245, 148, 235)
                            surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                            modBadge = {
                                txt = (match.isSwap and "⇄ " or "+ ") .. string.upper(tostring(match.slotLabel or "СЛОТ")),
                                col = Color(142, 245, 162),
                                brd = Color(98, 212, 126),
                            }
                        elseif match and match.needsEquip then
                            surface.SetDrawColor(218, 168, 52, 58)
                            surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                            surface.SetDrawColor(246, 206, 98, 225)
                            surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                            modBadge = {
                                txt = "ЭКИПИРУЙТЕ СТВОЛ",
                                col = Color(252, 224, 132),
                                brd = Color(218, 178, 72),
                            }
                        else
                            surface.SetDrawColor(196, 56, 56, 58)
                            surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                            surface.SetDrawColor(238, 102, 96, 220)
                            surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                            modBadge = {
                                txt = "НЕСОВМЕСТИМО",
                                col = Color(248, 132, 124),
                                brd = Color(214, 82, 76),
                            }
                        end
                        if hc then render.SetScissorRect(0, 0, 0, 0, false) end
                    end
                end
                if not modBadge and hovT and hovT.item and not hovT.isTrader and hovT.from ~= "container" and hovT.item.uid ~= drag.uid and not hovT.isSlot then
                    local sd = E.GetDef and E.GetDef(drag.item.id)
                    local td = E.GetDef and E.GetDef(hovT.item.id)
                    if sd and td and td.cat == "mag" and sd.cat == "ammo" and not sd.isSpeedloader and td.realCal then
                        local hc = hovT.clip
                        if hc then render.SetScissorRect(X(hc[1]), Y(hc[2]), X(hc[3]), Y(hc[4]), true) end
                        if E.CanAmmoFeedCaliber and E.CanAmmoFeedCaliber(sd, td.realCal) then
                            surface.SetDrawColor(56, 178, 92, 68)
                            surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                            surface.SetDrawColor(118, 245, 148, 235)
                            surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                            modBadge = { txt = "+ ЗАРЯДИТЬ МАГАЗИН", col = Color(142, 245, 162), brd = Color(98, 212, 126) }
                        elseif sd.isAmmoBox and E.CanUnpackFeedCaliber and E.CanUnpackFeedCaliber(sd, td.realCal) then
                            surface.SetDrawColor(218, 152, 42, 68)
                            surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                            surface.SetDrawColor(246, 198, 86, 235)
                            surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                            modBadge = { txt = "СНАЧАЛА РАСПАКУЙТЕ", col = Color(252, 224, 132), brd = Color(218, 178, 72) }
                        end
                        if hc then render.SetScissorRect(0, 0, 0, 0, false) end
                    end
                end
                if not modBadge and hovT and hovT.item and not hovT.isTrader and hovT.from ~= "container" and hovT.item.uid ~= drag.uid and E._CanQuickInsertContainer and E._CanQuickInsertContainer(hovT.item, drag.item) then
                    local hc = hovT.clip
                    if hc then render.SetScissorRect(X(hc[1]), Y(hc[2]), X(hc[3]), Y(hc[4]), true) end
                    surface.SetDrawColor(56, 178, 92, 68)
                    surface.DrawRect(hovT.x + 1, hovT.y + 1, hovT.w - 2, hovT.h - 2)
                    surface.SetDrawColor(118, 245, 148, 235)
                    surface.DrawOutlinedRect(hovT.x, hovT.y, hovT.w, hovT.h, 2)
                    if hc then render.SetScissorRect(0, 0, 0, 0, false) end
                    local td = E.GetDef and E.GetDef(hovT.item.id)
                    modBadge = {
                        txt = "+ В " .. string.upper((td and td.cat == "case") and "КЕЙС" or "КОНТЕЙНЕР"),
                        col = Color(142, 245, 162),
                        brd = Color(98, 212, 126),
                    }
                end
            end

            local d = E.GetDef and E.GetDef(drag.item.id) or nil
            if d then
                local c = DR.CellSize()
                local iw, ih = G.GetDims(drag.item, drag.rot)
                local dw, dh = iw * c, ih * c
                local dx, dy = mx - dw / 2, my - dh / 2
                local bg = DR.ItemBgColor(d)
                surface.SetDrawColor(bg.r, bg.g, bg.b, 205)
                surface.DrawRect(dx, dy, dw, dh)
                DR.DrawItemVisual(self, drag.item.id, d, dx + S(3), dy + S(3), dw - S(6), dh - S(6), drag.rot and true or false, 235, nil, drag.item, drag.from == "trader" or drag.from == "flea")
                surface.SetDrawColor(215, 220, 210, 220)
                surface.DrawOutlinedRect(dx, dy, dw, dh)
                if modBadge then
                    surface.SetFont("ZDFTI.Item")
                    local tw, th = surface.GetTextSize(modBadge.txt)
                    local bx = math.Clamp(mx - tw / 2 - S(8), 6, w - tw - S(22))
                    local by = math.max(6, dy - th - S(10))
                    surface.SetDrawColor(14, 18, 16, 240)
                    surface.DrawRect(bx, by, tw + S(16), th + S(6))
                    surface.SetDrawColor(modBadge.brd)
                    surface.DrawOutlinedRect(bx, by, tw + S(16), th + S(6))
                    draw.SimpleText(modBadge.txt, "ZDFTI.Item", bx + S(8), by + S(3), modBadge.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                end
            end
        end
    end

    -- Всплывающая подсказка (Tooltip) при наведении!
    if curHover and not drag and not ctxMenu then
        DR.DrawTooltip(curHover, mx, my)
    end

    -- Контекстное меню (разделители, подменю 1 и 2 уровней, авто-разворот влево у правого края экрана!)
    PaintCtxOverlay(mx, my)

    lastPaintMs = (SysTime() - _t0) * 1000
    paintMsAvg = (paintMsAvg <= 0) and lastPaintMs or (paintMsAvg * 0.90 + lastPaintMs * 0.10)
end

function PANEL:OnMouseWheeled(delta)
    local mx, my = gui.MousePos()
    if activeTab == "tasks" and E.QuestsUI and E.QuestsUI.OnMouseWheeled then
        return E.QuestsUI.OnMouseWheeled(delta, mx, my)
    end
    if activeTab == "trader" or activeTab == "flea" then
        if InClip(LEFT_CLIP, mx, my) then
            leftScroll = math.Clamp(leftScroll - delta * S(84), 0, leftScrollMax)
            return true
        elseif InClip(MID_CLIP, mx, my) then
            midScroll = math.Clamp(midScroll - delta * S(84), 0, midScrollMax)
            return true
        elseif InClip(TRADER_CLIP, mx, my) or InClip(RIGHT_CLIP, mx, my) then
            rightScroll = math.Clamp(rightScroll - delta * S(84), 0, rightScrollMax)
            return true
        end
    elseif activeTab == "sell" then
        if InClip(LEFT_CLIP, mx, my) then
            leftScroll = math.Clamp(leftScroll - delta * S(84), 0, leftScrollMax)
            return true
        elseif InClip(MID_CLIP, mx, my) then
            midScroll = math.Clamp(midScroll - delta * S(84), 0, midScrollMax)
            return true
        elseif InClip(RIGHT_CLIP, mx, my) then
            rightScroll = math.Clamp(rightScroll - delta * S(84), 0, rightScrollMax)
            return true
        end
    end
    if InClip(MID_CLIP, mx, my) then
        midScroll = math.Clamp(midScroll - delta * S(84), 0, midScrollMax)
        return true
    elseif InClip(RIGHT_CLIP, mx, my) then
        rightScroll = math.Clamp(rightScroll - delta * S(84), 0, rightScrollMax)
        return true
    end
end

function PANEL:OnMousePressed(mc)
    local mx, my = gui.MousePos()
    sellClickCand = nil

    -- Обработка кликов по контекстному меню
    if ctxMenu then
        local c = ctxMenu
        local function tryExec(tbl)
            if not tbl or not tbl.rects then return false end
            for i, r in pairs(tbl.rects) do
                if r and InRect(r, mx, my) then
                    local o = tbl.opts[i]
                    if o and not o.disabled and o.fn then
                        CloseCtx()
                        o.fn()
                    elseif o and o.sub then
                        return true
                    end
                    return true
                end
            end
            return false
        end
        if tryExec(c.sub2Rect) or tryExec(c.subRect) or tryExec(c) then return end
        CloseCtx()
        if mc == MOUSE_LEFT then return end
    end

    -- Верхний бар: BACK / Вкладки
    if mc == MOUSE_LEFT then
        if hitBackRect and InRect(hitBackRect, mx, my) then
            self:CloseScreen(); return
        end
        for _, t in ipairs(hitTabRects) do
            if InRect(t, mx, my) then
                if E.PlayUISound then E.PlayUISound("ui_tab") end
                if t.id == "gear" or t.id == "health" or t.id == "tasks" or t.id == "trader" or t.id == "flea" or t.id == "sell" then
                    SwitchTab(t.id)
                end
                return
            end
        end
        if activeTab == "tasks" then
            if E.QuestsUI and E.QuestsUI.OnMousePressed then E.QuestsUI.OnMousePressed(mx, my) end
            return
        end
        -- Кнопки вкладки «ТОРГОВЕЦ» / «БАРАХОЛКА»
        if activeTab == "trader" or activeTab == "flea" then
            local onFlea = (activeTab == "flea")
            local fs = E.FleaState
            if onFlea and fs.sortRect and InRect(fs.sortRect, mx, my) then
                if E.PlayUISound then E.PlayUISound("ui_tab") end
                fs.sortMode = (fs.sortMode == "price_asc") and "price_desc" or ((fs.sortMode == "price_desc") and "name" or "price_asc")
                rightScroll = 0
                return
            end
            if hitTraderRerollBtn and InRect(hitTraderRerollBtn, mx, my) then
                net.Start(onFlea and "ZDF_Ext_FleaRotate" or "ZDF_Ext_TraderRotate"); net.SendToServer()
                return
            end
            for _, cb in ipairs(hitTraderCatBtns) do
                if InRect(cb, mx, my) then
                    if E.PlayUISound then E.PlayUISound("ui_tab") end
                    if onFlea then fs.cat = cb.id else traderCat = cb.id end
                    rightScroll = 0
                    return
                end
            end
        end
        -- Кнопки и стол вкладки «ПРОДАЖА»
        if activeTab == "sell" then
            if hitSellClearBtn and InRect(hitSellClearBtn, mx, my) then
                sellSelected = {}
                return
            elseif hitSellJunkBtn and InRect(hitSellJunkBtn, mx, my) then
                AddAllJunkToSell(GetProf())
                return
            elseif hitSellBtn and InRect(hitSellBtn, mx, my) then
                local list = {}
                for uid, info in pairs(sellSelected) do
                    list[#list + 1] = { from = info.from, uid = uid }
                end
                if #list > 0 then
                    local n = math.min(#list, 120)
                    sellSelected = {}
                    net.Start("ZDF_Ext_TraderSellBatch")
                        net.WriteUInt(n, 8)
                        for i = 1, n do
                            net.WriteString(list[i].from)
                            net.WriteString(list[i].uid)
                        end
                    net.SendToServer()
                end
                return
            end
            for _, di in ipairs(hitSellDeckItems) do
                if InRect(di, mx, my) then
                    sellSelected[di.uid] = nil
                    if E.PlayUISound then E.PlayUISound("ui_click") end
                    return
                end
            end
        end
        if activeTab == "health" then
            for _, lr in ipairs(hitHealthLimbRects) do
                if InRect(lr, mx, my) then
                    if E.PlayUISound then E.PlayUISound("ui_click") end
                    OpenCtxForHealthLimb(GetProf(), lr.part, mx, my)
                    return
                end
            end
        end
    end
    -- ПКМ по быстрому слоту [5–8] -> использовать или очистить
    if mc == MOUSE_RIGHT and E._quickBarRects then
        for _, qr in ipairs(E._quickBarRects) do
            if InRect(qr, mx, my) and qr.item then
                local qIdx, qItem, qGn = qr.idx, qr.item, qr.gn
                ctxMenu = {
                    x = mx, y = my,
                    hoverIdx = nil, subIdx = nil, sub2Idx = nil,
                    opts = {
                        {
                            label = "Использовать",
                            icon = TM("ctx_use"),
                            fn = function()
                                SendAct("use", function()
                                    net.WriteString(qGn or "pockets"); net.WriteString(qItem.uid); net.WriteString(""); net.WriteUInt(0, 16)
                                end)
                            end,
                        },
                        {
                            label = string.format("Убрать со слота [%d]", qIdx + 4),
                            icon = TM("ctx_unequip"),
                            fn = function()
                                SendAct("hotbar_clear", function()
                                    net.WriteUInt(qIdx, 4)
                                end)
                            end,
                        },
                    },
                }
                return
            end
        end
    end
    if mc == MOUSE_LEFT then
        if hitTakeAllRect and InRect(hitTakeAllRect, mx, my) then
            SendAct("takeall"); return
        end
        for _, sb in ipairs(hitSortBtns) do
            if InRect(sb, mx, my) then
                if E.PlayUISound then E.PlayUISound("ui_sort") end
                SendAct("sort", function() net.WriteString(sb.gridName) end)
                return
            end
        end
    end

    -- Заголовки / закрытие / сортировка плавающих окон контейнеров
    for i = #hitCaseRects, 1, -1 do
        local cr = hitCaseRects[i]
        if InRect(cr.closeRect, mx, my) and mc == MOUSE_LEFT then
            if E.PlayUISound then E.PlayUISound("case_close") end
            table.remove(caseWins, cr.idx)
            return
        elseif InRect(cr.sortRect, mx, my) and mc == MOUSE_LEFT then
            if E.PlayUISound then E.PlayUISound("ui_sort") end
            SendAct("sort", function() net.WriteString("case:" .. cr.win.uid) end)
            return
        elseif InRect(cr.titleRect, mx, my) and mc == MOUSE_LEFT then
            cr.win.dragOff = { mx - cr.x, my - cr.y }
            table.insert(caseWins, table.remove(caseWins, cr.idx))
            return
        elseif cr.bodyRect and InRect(cr.bodyRect, mx, my) and mc == MOUSE_LEFT then
            -- Любой клик внутри открытого окна делает его активным для Shift+ЛКМ (не блокируя сам клик по предмету)
            if cr.idx ~= #caseWins then
                table.insert(caseWins, table.remove(caseWins, cr.idx))
            end
            break
        end
    end

    -- Предметы (витрина торговца / стол продажи / инвентарь / схрон)
    local hit = HitTopItem(mx, my)
    if hit then
        if hit.isTrader and hit.offer then
            local onFlea = hit.isFlea and true or false
            if mc == MOUSE_RIGHT then
                OpenCtxForTrader(hit.offer, hit.item, GetProf(), onFlea)
                return
            elseif mc == MOUSE_LEFT then
                if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
                    SendTraderBuy(hit.offer.id, "", 0, 0, false, 1, onFlea)
                    return
                end
                local now = RealTime()
                if clickTrack.uid == hit.item.uid and (now - clickTrack.t) < 0.34 then
                    clickTrack.uid = nil
                    SendTraderBuy(hit.offer.id, "stash", 0, 0, false, 1, onFlea)
                    return
                else
                    clickTrack.uid = hit.item.uid
                    clickTrack.t = now
                end
                if E.TI and E.TI.PlayItemSound then
                    E.TI.PlayItemSound(E.GetDef(hit.item.id), "pickup")
                end
                drag = { from = onFlea and "flea" or "trader", isFlea = onFlea, uid = hit.item.uid, item = hit.item, isSlot = false, rot = false, offer = hit.offer }
                return
            end
        end
        if mc == MOUSE_RIGHT then
            OpenCtxForItem(hit.from, hit.item, hit.isSlot, hit.slotId)
            return
        elseif mc == MOUSE_LEFT then
            if activeTab == "sell" and not hit.isSlot and hit.from ~= "container" and not hit.inWin then
                sellClickCand = { from = hit.from, uid = hit.item.uid, item = hit.item, mx = mx, my = my }
            end
            if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
                if activeTab == "sell" and not hit.isSlot and hit.from ~= "container" and not hit.inWin then
                    ToggleSellItem(hit.from, hit.item)
                    sellClickCand = nil
                    return
                end
                local targetHint = ""
                if #caseWins > 0 then
                    local topWin = caseWins[#caseWins]
                    local srcName = hit.isSlot and "equip" or hit.from
                    local topGridName = "case:" .. tostring(topWin.uid)
                    if srcName ~= topGridName and hit.item.uid ~= topWin.uid then
                        targetHint = topGridName
                    end
                end
                SendAct("quickmove", function()
                    net.WriteString(hit.isSlot and "equip" or hit.from)
                    net.WriteString(hit.isSlot and hit.slotId or hit.item.uid)
                    net.WriteString(targetHint)
                end)
                return
            end
            -- Двойной клик по контейнеру / магазину / медицине
            local now = RealTime()
            if activeTab ~= "sell" and clickTrack.uid == hit.item.uid and (now - clickTrack.t) < 0.32 then
                clickTrack.uid = nil
                local d = E.GetDef and E.GetDef(hit.item.id)
                if d and E.IsOpenableContainer and E.IsOpenableContainer(hit.item.id) and not hit.isSlot and hit.from ~= "container" then
                    E.OpenCaseWindow(hit.item.uid); return
                elseif d and d.cat == "mag" and hit.from ~= "container" then
                    net.Start("ZDF_Ext_MagPackReq")
                        net.WriteString(hit.from); net.WriteString(hit.item.uid)
                        net.WriteString(""); net.WriteString("")
                    net.SendToServer()
                    return
                elseif d and (d.cat == "med" or d.cat == "food" or d.isAmmoBox) and not hit.isSlot and hit.from ~= "container" then
                    SendAct("use", function()
                        net.WriteString(hit.from); net.WriteString(hit.item.uid); net.WriteString(""); net.WriteUInt(0, 16)
                    end)
                    return
                end
            else
                clickTrack.uid = hit.item.uid
                clickTrack.t = now
            end
            if E.TI and E.TI.PlayItemSound then
                E.TI.PlayItemSound(E.GetDef(hit.item.id), "pickup")
            end
            drag = { from = hit.from, uid = hit.item.uid, item = hit.item, isSlot = hit.isSlot, slotId = hit.slotId, rot = hit.item.rot and true or false }
        end
    end
end

function PANEL:OnMouseReleased(mc)
    if mc ~= MOUSE_LEFT or not drag then return end
    local ds = drag
    local sCand = sellClickCand
    drag = nil
    sellClickCand = nil
    local mx, my = gui.MousePos()

    -- Режим «ПРОДАЖА»: сброс на стол ИЛИ короткий клик для добавления/снятия со стола
    if activeTab == "sell" and not ds.isSlot and ds.from ~= "trader" and ds.from ~= "flea" and ds.from ~= "container" then
        if hitSellDeckRect and InRect(hitSellDeckRect, mx, my) then
            if not sellSelected[ds.uid] then
                ToggleSellItem(ds.from, ds.item)
            end
            return
        end
        if sCand and sCand.uid == ds.uid and math.abs(mx - sCand.mx) < S(8) and math.abs(my - sCand.my) < S(8) then
            ToggleSellItem(sCand.from, sCand.item)
            return
        end
    end

    -- -1.5. Перетаскивание предмета на панель быстрого доступа [5–8]
    if not ds.isSlot and ds.from ~= "container" and ds.from ~= "trader" and ds.from ~= "flea" and E._quickBarRects then
        for _, qr in ipairs(E._quickBarRects) do
            if InRect(qr, mx, my) then
                if ds.from ~= "pockets" and ds.from ~= "rig" then
                    if E.NotifyClient then E.NotifyClient("Сначала переложите предмет в карманы или разгрузку!", "err") end
                    notification.AddLegacy("Сначала переложите предмет в карманы или разгрузку!", NOTIFY_ERROR, 3)
                    return
                end
                local dd = E.GetDef and E.GetDef(ds.item.id)
                if dd and (dd.cat == "med" or dd.cat == "food" or dd.cat == "ammo" or dd.isGrenade) then
                    local slotIdx = qr.idx
                    SendAct("hotbar_set", function()
                        net.WriteUInt(slotIdx, 4)
                        net.WriteString(ds.uid)
                        net.WriteString(ds.from)
                    end)
                else
                    notification.AddLegacy("На быстрый доступ можно ставить медицину, еду, гранаты или спец. патроны.", NOTIFY_ERROR, 3)
                end
                return
            end
        end
    end

    -- -1. Вкладка «ЗДОРОВЬЕ»: перетащили медикамент прямо на часть тела -> лечим её!
    if activeTab == "health" and not ds.isSlot and ds.from ~= "container" and ds.from ~= "trader" and ds.from ~= "flea" then
        local dd = E.GetDef and E.GetDef(ds.item.id)
        if dd and (dd.cat == "med" or dd.tsuId) then
            for _, lr in ipairs(hitHealthLimbRects) do
                if InRect(lr, mx, my) then
                    local targetPart = lr.part
                    SendAct("use", function()
                        net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(targetPart); net.WriteUInt(0, 16)
                    end)
                    return
                end
            end
        end
    end

    -- 0. Перетаскивание коробки патронов прямо на магазин -> зарядка!
    --    И автоподбор слота при перетаскивании обвеса / плиты / навесного / магазина на оружие или броню!
    if not ds.isSlot and ds.from ~= "container" and ds.from ~= "trader" and ds.from ~= "flea" then
        local srcDef = E.GetDef and E.GetDef(ds.item.id)
        local target = HitTopItem(mx, my)
        if target and target.item and not target.isTrader and target.from ~= "container" and target.item.uid ~= ds.uid then
            if srcDef and srcDef.cat == "ammo" and not srcDef.isSpeedloader and srcDef.ammoType ~= "Grenade" and srcDef.ammoType ~= "__ACTIVE__" and not target.isSlot then
                local td = E.GetDef and E.GetDef(target.item.id)
                if td and td.cat == "mag" and td.realCal then
                    if E.CanAmmoFeedCaliber and E.CanAmmoFeedCaliber(srcDef, td.realCal) then
                        net.Start("ZDF_Ext_MagPackReq")
                            net.WriteString(target.from); net.WriteString(target.item.uid)
                            net.WriteString(ds.from); net.WriteString(ds.uid)
                        net.SendToServer()
                        return
                    elseif srcDef.isAmmoBox and E.CanUnpackFeedCaliber and E.CanUnpackFeedCaliber(srcDef, td.realCal) then
                        notification.AddLegacy("Сначала распакуйте коробку с патронами (ПКМ → Распаковать или двойной клик)!", NOTIFY_ERROR, 4)
                        return
                    end
                end
            end

            if E.FindAutoModSlot then
                local match, isModCat = E.FindAutoModSlot(target.item, ds.item.id, target.isSlot)
                if isModCat then
                    if match and match.kind == "gear" then
                        local tFrom = target.isSlot and "equip" or target.from
                        local tUid  = target.isSlot and target.slotId or target.item.uid
                        SendAct("gear_mod", function()
                            net.WriteString(tFrom)
                            net.WriteString(tostring(tUid or ""))
                            net.WriteString(match.slotKey)
                            net.WriteString(ds.from)
                            net.WriteString(ds.uid)
                        end)
                        return
                    elseif match and match.kind == "wep" then
                        local wLoc = target.isSlot and "equip" or target.from
                        local wUid = target.isSlot and "" or tostring(target.item.uid or "")
                        net.Start("ZDF_Ext_AttInstall")
                            net.WriteString(wLoc)
                            net.WriteString(wUid)
                            net.WriteBool(target.isSlot and true or false)
                            net.WriteString(tostring(target.slotId or ""))
                            net.WriteString(tostring(match.slotPath or ""))
                            net.WriteString(ds.from)
                            net.WriteString(tostring(ds.uid or ""))
                        net.SendToServer()
                        return
                    elseif match and match.kind == "mag" and target.isSlot and target.slotId and not match.needsEquip then
                        net.Start("ZDF_Ext_MagInsertReq")
                            net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(target.slotId)
                        net.SendToServer()
                        return
                    end
                end
            end

            -- Прямое перетаскивание в закрытый кейс / контейнер (шприц -> кейс инъекторов, предмет -> рюкзак/разгрузка!)
            if E._CanQuickInsertContainer and E._CanQuickInsertContainer(target.item, ds.item) then
                local destName = nil
                if target.isSlot and (target.slotId == "rig" or target.slotId == "backpack" or target.slotId == "pouch") then
                    destName = target.slotId
                elseif not target.isSlot then
                    destName = "case:" .. target.item.uid
                end
                if destName and destName ~= ds.from then
                    SendAct("move", function()
                        net.WriteString(ds.from); net.WriteString(ds.uid)
                        net.WriteString(destName)
                        net.WriteUInt(0, 6); net.WriteUInt(0, 6)
                        net.WriteBool(false)
                        net.WriteUInt(1, 6)
                    end)
                    return
                end
            end
        end
    end

    -- 1. Проверка сброса в слот экипировки (или вставка магазина прямо в надетое оружие!)
    if not ds.isSlot and ds.from ~= "trader" and ds.from ~= "flea" then
        for _, sl in ipairs(hitSlotRects) do
            if InRect(sl, mx, my) and InClip(sl.clip, mx, my) then
                local info = E.SLOT_BY_ID and E.SLOT_BY_ID[sl.slotId]
                local dd = E.GetDef and E.GetDef(ds.item.id)
                local curProf = GetProf()
                if dd and dd.cat == "mag" and ds.from ~= "container" and curProf and curProf.equip then
                    local eqIt = curProf.equip[sl.slotId]
                    local isCompat = eqIt and E.IsWeaponItem and E.IsWeaponItem(eqIt.id) and (
                        (E.AreMagsCompatible and E.AreMagsCompatible(ds.item.id, E.WeaponClassOf(eqIt.id)))
                        or (E.MakeMagItemId and E.MakeMagItemId(E.WeaponClassOf(eqIt.id)) == ds.item.id)
                    )
                    if isCompat then
                        net.Start("ZDF_Ext_MagInsertReq")
                            net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(sl.slotId)
                        net.SendToServer()
                        return
                    end
                end
                if info and dd and dd.slot == info.accepts then
                    SendAct("equip", function()
                        net.WriteString(ds.from); net.WriteString(ds.uid); net.WriteString(sl.slotId)
                    end)
                    return
                end
            end
        end
    end

    -- 2. Проверка сброса в сетку (приоритет плавающим окнам!)
    local bestZone = nil
    for i = #caseWins, 1, -1 do
        local win = caseWins[i]
        for _, z in ipairs(hitZones) do
            if z.inWin == win.uid and mx >= z.x and mx < z.x + z.w and my >= z.y and my < z.y + z.h then
                bestZone = z; break
            end
        end
        if bestZone then break end
    end
    if not bestZone then
        for _, z in ipairs(hitZones) do
            if not z.inWin and mx >= z.x and mx < z.x + z.w and my >= z.y and my < z.y + z.h and InClip(z.clip, mx, my) then
                bestZone = z; break
            end
        end
    end
    if bestZone then
        if (ds.from == "trader" or ds.from == "flea") and ds.offer then
            if ALLOWED_BUY_TARGETS[bestZone.gridName] then
                local iw, ih = G.GetDims(ds.item, ds.rot)
                local cx = math.Clamp(math.floor((mx - bestZone.x) / bestZone.cell) + 1, 1, math.max(1, bestZone.cols - iw + 1))
                local cy = math.Clamp(math.floor((my - bestZone.y) / bestZone.cell) + 1, 1, math.max(1, bestZone.rows - ih + 1))
                SendTraderBuy(ds.offer.id, bestZone.gridName, cx, cy, ds.rot, bestZone.pIdx or 1, ds.from == "flea")
            end
        elseif ds.isSlot then
            if bestZone.gridName ~= ds.slotId then
                SendAct("unequip", function()
                    net.WriteString(ds.slotId); net.WriteString(bestZone.gridName)
                end)
            end
        else
            local iw, ih = G.GetDims(ds.item, ds.rot)
            local cx = math.Clamp(math.floor((mx - bestZone.x) / bestZone.cell) + 1, 1, math.max(1, bestZone.cols - iw + 1))
            local cy = math.Clamp(math.floor((my - bestZone.y) / bestZone.cell) + 1, 1, math.max(1, bestZone.rows - ih + 1))
            SendAct("move", function()
                net.WriteString(ds.from); net.WriteString(ds.uid)
                net.WriteString(bestZone.gridName)
                net.WriteUInt(cx, 6); net.WriteUInt(cy, 6)
                net.WriteBool(ds.rot and true or false)
                net.WriteUInt(bestZone.pIdx or 1, 6)
            end)
        end
    end
end

function PANEL:OnKeyCodePressed(key)
    if E._ChatIsOpen then return end
    if IsValid(traderSearchEntry) and traderSearchEntry:HasFocus() then
        if key == KEY_ESCAPE then traderSearchEntry:KillFocus() end
        return
    end
    if key == KEY_Y or key == KEY_U then
        if chat and chat.Open then chat.Open(key == KEY_U and 2 or 1) end
        return
    end
    if key == KEY_R and drag and not drag.isSlot then
        local d = E.GetDef and E.GetDef(drag.item.id)
        if d and d.w ~= d.h then drag.rot = not drag.rot end
    elseif (key == KEY_5 or key == KEY_6 or key == KEY_7 or key == KEY_8) and lastHoverHit and not lastHoverHit.isSlot and not lastHoverHit.isTrader and (lastHoverHit.from == "pockets" or lastHoverHit.from == "rig") then
        local dd = E.GetDef and E.GetDef(lastHoverHit.item.id)
        if dd and (dd.cat == "med" or dd.cat == "food" or dd.cat == "ammo" or dd.isGrenade) then
            local slotIdx = (key == KEY_5 and 1) or (key == KEY_6 and 2) or (key == KEY_7 and 3) or 4
            local uidBind, fromBind = lastHoverHit.item.uid, lastHoverHit.from
            SendAct("hotbar_set", function()
                net.WriteUInt(slotIdx, 4)
                net.WriteString(uidBind)
                net.WriteString(fromBind)
            end)
        end
    elseif key == KEY_H then
        if activeTab == "health" then self:CloseScreen()
        else if E.PlayUISound then E.PlayUISound("ui_tab") end; SwitchTab("health") end
    elseif key == KEY_X and E.MagPackState and E.MagPackState.active then
        net.Start("ZDF_Ext_MagPackCancel"); net.SendToServer()
    elseif key == KEY_ESCAPE then
        if ctxMenu then CloseCtx(); return end
        if #caseWins > 0 then
            if E.PlayUISound then E.PlayUISound("case_close") end
            table.remove(caseWins, #caseWins)
            return
        end
        self:CloseScreen()
    elseif key == KEY_I or key == KEY_F2 or key == KEY_TAB then
        if key == KEY_F2 then E._lastInvKeyToggle = RealTime() end
        self:CloseScreen()
    end
end

function PANEL:CloseScreen()
    -- закрыли экран — выходим из режима «чужой сет», иначе свой инвентарь
    -- откроется снова в read-only и в нём нельзя ничего двигать
    E.ViewProf = nil
    E.ViewProfNick = nil
    CloseCtx()
    if E.CloseAllInspectWindows then E.CloseAllInspectWindows() end
    drag = nil
    sellClickCand = nil
    sellSelected = {}
    caseWins = {}
    lastHoverHit = nil
    activeCompat = nil
    activeCompatUid = nil
    activeCompatSrc = nil
    ClearModelCache()
    if IsValid(traderSearchEntry) then
        traderSearchEntry:Remove()
    end
    traderSearchEntry = nil
    if E.PlayUISound then E.PlayUISound("ui_close") end
    E._UIBlockAttackUntil = CurTime() + 0.35
    if IsValid(self) then self:Remove() end
    screen = nil
    E.EFTScreen = nil
    SendAct("close")
end

vgui.Register("ZDF_TarkovScreen", PANEL, "EditablePanel")

-- ── Публичный API (подменяет стандартный экран инвентаря!) ──
function E.OpenCaseWindow(uid)
    if not IsValid(screen) then
        E.OpenInventory()
    end
    for i, w in ipairs(caseWins) do
        if w.uid == uid then
            w.openT = RealTime()
            table.insert(caseWins, table.remove(caseWins, i))
            return
        end
    end
    local prof = GetProf()
    if not prof or not G.FindCaseInProfile or not G.FindCaseInProfile(prof, uid) then return end
    local mx, my = gui.MousePos()
    caseWins[#caseWins + 1] = { uid = uid, x = mx + S(24), y = my - S(20), openT = RealTime() }
    if E.PlayUISound then E.PlayUISound("case_open") end
end

function E.RefreshCaseWindow()
    -- Авто-обновляется каждый кадр через Paint!
end

function E.GetActiveInvTab()
    if IsValid(screen) then return activeTab end
    return nil
end

function E.CloseInventoryIfOpen()
    if IsValid(screen) then
        screen:CloseScreen()
        return true
    end
    return false
end

function E.OpenOrSwitchInventory(mode)
    if E.ViewProf then E.ViewProf = nil; E.ViewProfNick = nil end   -- обычный инвентарь = свой
    if IsValid(E.InvFrame) then E.InvFrame:Close() end
    local targetTab = (mode == "trader" or mode == "flea" or mode == "sell" or mode == "health" or mode == "tasks") and mode or "gear"
    if IsValid(screen) then
        if activeTab ~= targetTab then
            if E.PlayUISound then E.PlayUISound("ui_tab") end
            SwitchTab(targetTab)
        end
        if E.RaiseHubBottomBar then E.RaiseHubBottomBar() end
        return
    end
    E.OpenInventory(targetTab)
end

function E.OpenInventory(mode, keepView)
    if not keepView and E.ViewProf then E.ViewProf = nil; E.ViewProfNick = nil end
    if IsValid(E.InvFrame) then E.InvFrame:Close() end
    local targetTab = (mode == "trader" or mode == "flea" or mode == "sell" or mode == "health" or mode == "tasks") and mode or "gear"
    if IsValid(screen) then
        if (mode == "trader" or mode == "flea" or mode == "sell" or mode == "health" or mode == "tasks") and activeTab ~= targetTab then
            SwitchTab(targetTab)
            if E.RaiseHubBottomBar then E.RaiseHubBottomBar() end
            return
        end
        screen:CloseScreen()
        return
    end
    if E.PlayUISound then E.PlayUISound("ui_open") end
    leftScroll, midScroll, rightScroll = 0, 0, 0
    sellSelected = {}
    screen = vgui.Create("ZDF_TarkovScreen")
    E._TarkovScreen = screen
    E.EFTScreen = screen
    SwitchTab(targetTab)
    SendAct("ui_open")
    SendAct("sync")
    if E.RaiseHubBottomBar then E.RaiseHubBottomBar() end
end

function E.RebuildInventoryUI()
    if IsValid(E.InvFrame) and E._LegacyRebuildInventory then
        E._LegacyRebuildInventory()
    end
end

function E.IsAnyUIOpen()
    if IsValid(screen) then return true end
    if E._LegacyIsAnyUIOpen and E._LegacyIsAnyUIOpen() then return true end
    return false
end

-- Когда сервер открывает лут-контейнер — открываем НАСТОЯЩИЙ EFT-экран!
net.Receive("ZDF_Ext_OpenInv", function()
    local isCont = net.ReadBool()
    if isCont then
        if not IsValid(screen) then E.OpenInventory("container") end
    else
        if (RealTime() - (E._lastInvKeyToggle or -10)) < 0.25 then return end
        E.OpenInventory()
    end
end)
