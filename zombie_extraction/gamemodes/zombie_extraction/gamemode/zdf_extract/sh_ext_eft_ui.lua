-- Интеграция ассетов, раскладок карманов, кейсов, подсумков и визуала Tarkov Inventory (Workshop 3857451387)
-- Без перезалива чужих файлов: если аддон подписан в Steam, все PNG/OGG/MDL/Bender шрифт берутся напрямую из "GAME".
-- Если не подписан — автоматический аккуратный fallback на встроенную отрисовку Zombie Extraction.
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.TI = E.TI or {}
local TI = E.TI

-- Автоотключение геймплейных хуков Tarkov Inventory (77 проверок TI.Enabled()),
-- чтобы не конфликтовал Tab / empty_spawn / подбор, но все материалы/звуки/шрифт Bender остались смонтированы!
function E.DisableConflictingTI()
    if ConVarExists and ConVarExists("tarkov_inventory_enabled") then
        local cv = GetConVar("tarkov_inventory_enabled")
        if cv and cv:GetBool() then
            if SERVER then
                RunConsoleCommand("tarkov_inventory_enabled", "0")
            end
        end
    end
end
if SERVER then
    hook.Add("InitPostEntity", "ZDF_Ext_DisableTI", E.DisableConflictingTI)
    timer.Simple(0.1, E.DisableConflictingTI)
end

-- Проверка наличия ассетов Tarkov Inventory в VFS
function TI.HasAssets()
    if TI._hasAssets ~= nil then return TI._hasAssets end
    TI._hasAssets = (file and file.Exists and file.Exists("materials/tarkov_inventory/slot_fill.png", "GAME")) and true or false
    return TI._hasAssets
end

function TI.FontName()
    if TI._fontName then return TI._fontName end
    if file and file.Exists and file.Exists("resource/fonts/bender.ttf", "GAME") then
        TI._fontName = "Bender"
    else
        TI._fontName = "Roboto"
    end
    return TI._fontName
end

-- Аутентичные многосекционные раскладки карманов из sh_eft_layouts.lua (целочисленные ячейки gx, gy!)
-- Каждый элемент: { w, h, gx, gy } (0-based координаты в логической сетке, визуальный зазор добавляет рендер)
E.POCKET_LAYOUTS = {
    -- Стандартные карманы Tarkov (4 раздельных слота 1×1)
    pockets = {
        cols = 4, rows = 1,
        pockets = { { 1, 1, 0, 0 }, { 1, 1, 1, 0 }, { 1, 1, 2, 0 }, { 1, 1, 3, 0 } },
    },

    -- Разгрузки (ALL 14)
    rig_scout = { -- Scav Vest (6 ячеек)
        cols = 4, rows = 2,
        pockets = { { 1, 1, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 1, 3, 0 } },
    },
    rig_bankrobber = { -- Bank Robber (8 ячеек)
        cols = 4, rows = 2,
        pockets = { { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 } },
    },
    rig_ikea = { -- DIY IDEA CR (8 ячеек)
        cols = 4, rows = 2,
        pockets = { { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 } },
    },
    rig_chicom = { -- Chicom (10 ячеек)
        cols = 5, rows = 2,
        pockets = {
            { 1, 1, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 }, { 1, 1, 4, 0 },
            { 1, 1, 0, 1 },                                                 { 1, 1, 4, 1 },
        },
    },
    rig_tac = { -- Triton (16 ячеек)
        cols = 4, rows = 4,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 2, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 },
        },
    },
    rig_tarzan = { -- Tarzan M22 (14 ячеек)
        cols = 4, rows = 4,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 1, 0, 2 }, { 1, 1, 1, 2 }, { 1, 1, 2, 2 }, { 1, 1, 3, 2 },
            { 1, 1, 0, 3 },                                 { 1, 1, 3, 3 },
        },
    },
    rig_azimut = { -- Azimut SS Zhuk (20 ячеек)
        cols = 5, rows = 4,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 }, { 1, 2, 4, 0 },
            { 1, 2, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 }, { 1, 2, 4, 2 },
        },
    },
    rig_commando = { -- Commando (16 ячеек)
        cols = 4, rows = 4,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 2, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 },
        },
    },
    rig_assault = { -- BlackRock (20 ячеек, есть карман 2×2!)
        cols = 4, rows = 5,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 1, 0, 2 }, { 1, 1, 1, 2 }, { 1, 1, 2, 2 }, { 1, 1, 3, 2 },
            { 2, 2, 0, 3 },                 { 1, 2, 2, 3 }, { 1, 2, 3, 3 },
        },
    },
    rig_d3crx = { -- Haley D3CRX (16 ячеек)
        cols = 4, rows = 4,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 2, 0, 2 }, { 1, 1, 1, 2 }, { 1, 1, 2, 2 }, { 1, 2, 3, 2 },
                            { 1, 1, 1, 3 }, { 1, 1, 2, 3 },
        },
    },
    rig_mk3 = { -- Velocity MK3 (20 ячеек)
        cols = 4, rows = 5,
        pockets = {
            { 1, 2, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 },
            { 1, 2, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 },
            { 1, 1, 0, 4 }, { 1, 1, 1, 4 }, { 2, 1, 2, 4 },
        },
    },
    rig_lbt1961 = { -- LBT-1961A (18 ячеек, два 2×2!)
        cols = 4, rows = 5,
        pockets = {
            { 2, 2, 0, 0 },                 { 2, 2, 2, 0 },
            { 1, 2, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 },
                            { 1, 1, 1, 4 }, { 1, 1, 2, 4 },
        },
    },
    rig_jugg = { -- Alpha CR (20 ячеек, 4 кармана 1×3 + 2×2!)
        cols = 4, rows = 5,
        pockets = {
            { 1, 3, 0, 0 }, { 1, 3, 1, 0 }, { 1, 3, 2, 0 }, { 1, 3, 3, 0 },
            { 1, 2, 0, 3 }, { 2, 2, 1, 3 },                 { 1, 2, 3, 3 },
        },
    },
    rig_beltab = { -- Belt-A + B (25 ячеек, 19 карманов!)
        cols = 5, rows = 5,
        pockets = {
            { 1, 1, 0, 0 }, { 1, 2, 1, 0 }, { 1, 2, 2, 0 }, { 1, 2, 3, 0 }, { 1, 1, 4, 0 },
            { 1, 1, 0, 1 },                                                 { 1, 1, 4, 1 },
            { 1, 1, 0, 2 }, { 1, 2, 1, 2 }, { 1, 2, 2, 2 }, { 1, 2, 3, 2 }, { 1, 1, 4, 2 },
            { 1, 1, 0, 3 },                                                 { 1, 1, 4, 3 },
            { 1, 1, 0, 4 }, { 1, 1, 1, 4 }, { 1, 1, 2, 4 }, { 1, 1, 3, 4 }, { 1, 1, 4, 4 },
        },
    },

    -- Многосекционные рюкзаки (остальные имеют единое отделение из gridW×gridH)
    bp_mechanism = { -- Mechanism (32 ячейки: 4×4 сверху + 4× 2×2)
        cols = 4, rows = 8,
        pockets = {
            { 4, 4, 0, 0 },
            { 2, 2, 0, 4 }, { 2, 2, 2, 4 },
            { 2, 2, 0, 6 }, { 2, 2, 2, 6 },
        },
    },
    bp_terminator = { -- F4 Terminator (40 ячеек: 5×4 + 5×2 + 5×2)
        cols = 5, rows = 8,
        pockets = {
            { 5, 4, 0, 0 },
            { 5, 2, 0, 4 },
            { 5, 2, 0, 6 },
        },
    },
}

-- Получить нормализованную раскладку для любой сетки (если многосекционная — вернуть таблицу карманов, иначе 1 отделение)
function E.GetGridLayout(grid)
    if not grid then return nil end
    if isstring(grid.layoutId) and E.POCKET_LAYOUTS[grid.layoutId] then
        return E.POCKET_LAYOUTS[grid.layoutId]
    end
    local gw, gh = math.floor(grid.w or 0), math.floor(grid.h or 0)
    if gw <= 0 or gh <= 0 then return nil end
    return { cols = gw, rows = gh, single = true, pockets = { { gw, gh, 0, 0 } } }
end

function E.PocketCountText(layoutId)
    local lay = layoutId and E.POCKET_LAYOUTS[layoutId]
    if not lay then return nil end
    local sum = 0
    for _, p in ipairs(lay.pockets) do sum = sum + p[1] * p[2] end
    return string.format("%d яч. (%d отд.)", sum, #lay.pockets)
end

-- === КЕЙСЫ (из Tarkov Inventory sh_cases.lua) ===
E.CASES = {
    case_injector = { name = "Кейс для инъекторов", gridW = 3, gridH = 3, holds = { med = true } },
    case_docs     = { name = "Кейс для документов", gridW = 4, gridH = 4, holds = { docs = true, dogtag = true } },
    case_dogtag   = { name = "Кейс для жетонов",    gridW = 10, gridH = 10, holds = { dogtag = true } },
    case_sicc     = { name = "Подсумок S I C C",    gridW = 5, gridH = 5, holds = { docs = true, dogtag = true } },
}

local DOC_ITEMS = {
    loot_pda = true, loot_usb = true, loot_intel = true, loot_decoder = true, loot_dogtag = true,
}

function E.IsCaseItem(id)
    return isstring(id) and E.CASES[id] ~= nil
end

function E.CaseAllows(caseId, itemId)
    local c = caseId and E.CASES[caseId]
    if not c or not itemId or E.CASES[itemId] then return false end
    local d = E.GetDef and E.GetDef(itemId) or nil
    if not d or d.cat == "pouch" then return false end
    if c.holds.med and d.cat == "med" then return true end
    if c.holds.dogtag and (itemId == "loot_dogtag" or d.isDogtag) then return true end
    if c.holds.docs and (DOC_ITEMS[itemId] or d.isDoc) then return true end
    return false
end

-- Защищённый подсумок (нельзя класть оружие, броню, разгрузки, рюкзаки и другие подсумки!)
E.NOT_IN_POUCH = {
    weapon = true, rig = true, backpack = true, armor = true, pouch = true,
}

function E.PouchAllows(itemId)
    if not isstring(itemId) then return false end
    local d = E.GetDef and E.GetDef(itemId) or nil
    if not d then return false end
    if E.NOT_IN_POUCH[d.cat or ""] then return false end
    if d.slot == "pouch" or d.slot == "rig" or d.slot == "backpack" or d.slot == "armor" or d.slot == "primary" or d.slot == "pistol" or d.slot == "melee" then
        return false
    end
    return true
end

-- === КЛИЕНТСКИЕ ХЕЛПЕРЫ ВИЗУАЛА TARKOV INVENTORY ===
if CLIENT then
    local matCache = {}
    function TI.Mat(rel, params)
        if not TI.HasAssets() then return nil end
        local key = rel .. "|" .. (params or "smooth")
        if matCache[key] == false then return nil end
        if matCache[key] then return matCache[key] end
        local full = "materials/tarkov_inventory/" .. rel
        if file and file.Exists and not file.Exists(full, "GAME") then
            matCache[key] = false
            return nil
        end
        local m = Material("tarkov_inventory/" .. rel, params or "smooth")
        if not m or m:IsError() then
            matCache[key] = false
            return nil
        end
        matCache[key] = m
        return m
    end

    -- Диагональная штриховка пустых слотов как в Tarkov
    function TI.DrawHatch(x, y, w, h, tileSz)
        surface.SetDrawColor(8, 10, 10, 225)
        surface.DrawRect(x, y, w, h)
        local m = TI.Mat("slot_fill.png", "noclamp smooth")
        if m then
            local t = math.max(16, tileSz or 64)
            surface.SetMaterial(m)
            surface.SetDrawColor(255, 255, 255, 210)
            surface.DrawTexturedRectUV(x, y, w, h, 0, 0, w / t, h / t)
        end
    end

    -- Косой заголовок слота в стиле Tarkov (header_slot.png)
    function TI.DrawHeader(text, x, y, w, h, textCol, font)
        h = h or 18
        local m = TI.Mat("header_slot.png", "smooth")
        if m then
            surface.SetDrawColor(18, 20, 20, 250)
            surface.DrawRect(x, y, w, h)
            surface.SetMaterial(m)
            surface.SetDrawColor(255, 255, 255, 235)
            surface.DrawTexturedRectUV(x, y, w, h, 0, 0, 0.74, 1)
        else
            surface.SetDrawColor(22, 25, 21, 245)
            surface.DrawRect(x, y, w, h)
            surface.SetDrawColor(66, 72, 60, 220)
            surface.DrawOutlinedRect(x, y, w, h, 1)
        end
        draw.SimpleText(text or "", font or "ZDF_Ext_Tiny", x + 5, y + h / 2, textCol or Color(198, 202, 192), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    -- Ячейка сетки (grid_cell.png)
    function TI.DrawCell(x, y, sz)
        local m = TI.Mat("grid_cell.png", "smooth")
        if m then
            surface.SetMaterial(m)
            surface.SetDrawColor(255, 255, 255, 220)
            surface.DrawTexturedRect(x, y, sz, sz)
        else
            surface.SetDrawColor(24, 27, 22, 255)
            surface.DrawRect(x + 1, y + 1, sz - 2, sz - 2)
            surface.SetDrawColor(50, 56, 48, 240)
            surface.DrawOutlinedRect(x, y, sz, sz, 1)
        end
    end

    -- Силуэт пустого слота экипировки (sil_*.png)
    function TI.DrawSlotSil(silName, x, y, w, h, alpha)
        local m = silName and TI.Mat("sil_" .. silName .. ".png", "smooth")
        if not m then return false end
        local tw, th = m:Width(), m:Height()
        if tw <= 0 or th <= 0 then return false end
        local k = math.min((w * 0.88) / tw, (h * 0.88) / th)
        surface.SetMaterial(m)
        surface.SetDrawColor(255, 255, 255, alpha or 220)
        surface.DrawTexturedRect(x + (w - tw * k) / 2, y + (h - th * k) / 2, tw * k, th * k)
        return true
    end

    -- Цветные EFT-подложки предметов (по палитре cl_itembg.lua из Tarkov Inventory)
    local BG_TINTS = {
        default = Color(78, 80, 76, 118),
        blue    = Color(28, 65, 86, 168),
        violet  = Color(76, 42, 85, 168),
        orange  = Color(88, 40, 12, 168),
        yellow  = Color(104, 102, 40, 160),
        green   = Color(26, 56, 14, 168),
        red     = Color(109, 36, 24, 175),
        black   = Color(26, 28, 26, 224),
        grey    = Color(44, 46, 44, 198),
    }

    function TI.ItemBgColor(def)
        if not def then return BG_TINTS.default end
        local cat = def.cat or ""
        if cat == "weapon" then
            if def.isGrenade then return BG_TINTS.grey end
            if def.tierKey == "melee" then return BG_TINTS.grey end
            return BG_TINTS.black
        elseif cat == "med" then
            return BG_TINTS.orange
        elseif cat == "ammo" or cat == "mag" then
            return BG_TINTS.yellow
        elseif cat == "case" or cat == "armor" or cat == "gear" then
            return BG_TINTS.blue
        elseif cat == "backpack" or cat == "pouch" then
            return BG_TINTS.violet
        elseif cat == "rig" then
            return BG_TINTS.green
        elseif cat == "food" then
            return (def.tier or 1) >= 3 and BG_TINTS.violet or BG_TINTS.default
        elseif cat == "loot" then
            local t = def.tier or 1
            if t >= 4 then return BG_TINTS.violet end
            if t == 3 then return BG_TINTS.green end
            if t == 2 then return BG_TINTS.blue end
            return BG_TINTS.default
        elseif cat == "attachment" then
            return BG_TINTS.grey
        end
        return BG_TINTS.default
    end

    -- Иконка для DermaMenu (приоритет ctx_*.png из Tarkov Inventory, откат на icon16)
    function TI.CtxIconPath(ctxName, fallback)
        if TI.HasAssets() and ctxName then
            local p = "materials/tarkov_inventory/ctx_" .. ctxName .. ".png"
            if file and file.Exists and file.Exists(p, "GAME") then
                return p
            end
        end
        return fallback
    end

    -- Безопасное проигрывание звука предмета (tarkov_inventory/item/*.ogg)
    function TI.PlayItemSound(def, kind)
        if not TI.HasAssets() then return end
        local base = "generic"
        if def then
            local cat = def.cat or ""
            if cat == "weapon" then
                base = (def.slot == "pistol") and "weap_pistol" or ((def.tierKey == "melee") and "bigknife" or (def.isGrenade and "grenade" or "weap_ar"))
            elseif cat == "mag" then base = "magazine_metal"
            elseif cat == "ammo" then base = "ammo_pack_generic"
            elseif cat == "med" then
                base = string.find(string.lower(def.name or ""), "бинт", 1, true) and "med_bandage"
                    or (string.find(string.lower(def.name or ""), "шприц", 1, true) and "med_stimulator" or "med_medkit")
            elseif cat == "food" then
                base = def.isDrink and "food_bottle" or "generic"
            elseif cat == "backpack" then base = "gear_backpack"
            elseif cat == "armor" or cat == "rig" or cat == "gear" then base = "gear_generic"
            elseif cat == "case" then base = "container_plastic"
            elseif cat == "pouch" then base = "container_pouch"
            elseif cat == "loot" then base = ((def.tier or 1) >= 3) and "jewelry" or "item_smallmetal"
            end
        end
        local sp = "sound/tarkov_inventory/item/" .. base .. "_" .. (kind or "pickup") .. ".ogg"
        if file and file.Exists and file.Exists(sp, "GAME") then
            surface.PlaySound("tarkov_inventory/item/" .. base .. "_" .. (kind or "pickup") .. ".ogg")
        end
    end
end
