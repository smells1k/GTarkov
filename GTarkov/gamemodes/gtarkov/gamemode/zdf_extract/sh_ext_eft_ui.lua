-- Интеграция ассетов, раскладок карманов, кейсов, подсумков и визуала Tarkov Inventory (Workshop 3857451387)
-- Без перезалива чужих файлов: если аддон подписан в Steam, все PNG/OGG/MDL/Bender шрифт берутся напрямую из "GAME".
-- Если не подписан — автоматический аккуратный fallback на встроенную отрисовку GTarkov.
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

-- === КЕЙСЫ (строгая фильтрация как в Escape From Tarkov; S I C C удалён) ===
E.CASES = {
    case_injector = { name = "Кейс для инъекторов", gridW = 3,  gridH = 3,  acceptLabel = "ТОЛЬКО шприцы / инъекторы",          holds = { injector = true } },
    case_dogtag   = { name = "Кейс для жетонов",    gridW = 10, gridH = 10, acceptLabel = "ТОЛЬКО жетоны",                      holds = { dogtag = true } },
    case_docs     = { name = "Кейс для документов", gridW = 4,  gridH = 4,  acceptLabel = "документы, флешки, КПК и жетоны",    holds = { docs = true, dogtag = true } },
    case_ammo     = { name = "Патронный кейс",      gridW = 7,  gridH = 7,  acceptLabel = "ТОЛЬКО патроны",                     holds = { ammo = true } },
    case_mag      = { name = "Кейс для магазинов",  gridW = 7,  gridH = 7,  acceptLabel = "ТОЛЬКО магазины",                    holds = { mag = true } },
    case_food     = { name = "Холодильник",         gridW = 8,  gridH = 8,  acceptLabel = "ТОЛЬКО еда и напитки",               holds = { food = true } },
    case_meds     = { name = "Медицинский кейс",    gridW = 7,  gridH = 7,  acceptLabel = "ТОЛЬКО медицина и инъекторы",        holds = { med = true } },
    case_junk     = { name = "Кейс для хлама",      gridW = 10, gridH = 14, acceptLabel = "ТОЛЬКО хабар / скрап / трофеи",      holds = { junk = true } },
    case_weapon   = { name = "Оружейный кейс",      gridW = 10, gridH = 5,  acceptLabel = "ТОЛЬКО оружие, магазины и обвесы",   holds = { weapon = true, mag = true, att = true } },
}

-- Только плоские документы / носители данных (БЕЗ чёрных ящиков, кейсов курьера, спутниковых телефонов и декодеров!)
local DOC_ITEMS = {
    loot_pda = true,
    loot_usb = true,
    loot_intel = true,
    loot_classified = true,
    loot_documents = true,
    loot_binder_red = true,
    loot_clipboard = true,
    loot_dogtag = true,
}

function E.IsCaseItem(id)
    return isstring(id) and E.CASES[id] ~= nil
end

function E.GetCaseAcceptLabel(caseId)
    local c = caseId and E.CASES[caseId]
    return (c and c.acceptLabel) or "подходящие предметы"
end

function E.CaseAllows(caseId, itemId)
    local c = caseId and E.CASES[caseId]
    if not c or not itemId or E.CASES[itemId] then return false end
    local d = E.GetDef and E.GetDef(itemId) or nil
    if not d or d.cat == "pouch" or d.cat == "case" then return false end
    if c.holds.injector and d.cat == "med" and d.isInjector then return true end
    if c.holds.med and d.cat == "med" then return true end
    if c.holds.dogtag and (itemId == "loot_dogtag" or d.isDogtag) then return true end
    if c.holds.docs and (DOC_ITEMS[itemId] or d.isDogtag) then return true end
    if c.holds.ammo and d.cat == "ammo" and d.traderCat ~= "grenade" and not d.isSpeedloader then return true end
    if c.holds.mag and d.cat == "mag" then return true end
    if c.holds.food and d.cat == "food" then return true end
    if c.holds.junk and d.cat == "loot" then return true end
    if c.holds.weapon and d.cat == "weapon" and not d.isGrenade then return true end
    if c.holds.att and d.cat == "attachment" then return true end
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

-- === Универсальная модель вложенного инвентаря: кейсы, разгрузки, рюкзаки, подсумки (даже НЕ надетые!) ===
function E.GetContainerSpec(id)
    if not isstring(id) or id == "" then return nil end
    if E.CASES and E.CASES[id] then
        local c = E.CASES[id]
        return { kind = "case", name = c.name, gridW = c.gridW, gridH = c.gridH, caseId = id, isPouch = false, layoutId = nil }
    end
    local d = E.GetDef and E.GetDef(id) or nil
    if not d or not d.gridW or not d.gridH then return nil end
    if d.cat == "pouch" or d.slot == "pouch" then
        return { kind = "pouch", name = d.name, gridW = d.gridW, gridH = d.gridH, caseId = nil, isPouch = true, allowAll = d.allowAll and true or nil, layoutId = nil }
    elseif d.cat == "rig" or d.slot == "rig" then
        local lay = (E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[id]) and id or nil
        return { kind = "rig", name = d.name, gridW = d.gridW, gridH = d.gridH, caseId = nil, isPouch = false, layoutId = lay }
    elseif d.cat == "backpack" or d.slot == "backpack" then
        local lay = (E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[id]) and id or nil
        return { kind = "backpack", name = d.name, gridW = d.gridW, gridH = d.gridH, caseId = nil, isPouch = false, layoutId = lay }
    end
    return nil
end

function E.IsOpenableContainer(id)
    return E.GetContainerSpec(id) ~= nil
end

-- === Бронеплиты для бронежилетов/плитников и обвесы для шлемов ===
local ARMOR_NO_PLATES = {
    arm_paca = true, arm_3m = true, arm_6b2 = true,
}
local ARMOR_WITH_SIDE_PLATES = {
    arm_6b23 = true, arm_vest = true, arm_tv110 = true, arm_avs = true,
    arm_assault = true, arm_defender2 = true, arm_redut_m = true,
    arm_bagarii = true, arm_iotv = true, arm_heavy = true, arm_thor = true,
}
local HELM_SLOTS_MAP = {
    helm_6b47     = { { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" } },
    helm_kiver    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
    },
    helm_ulach    = {
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_lshz     = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "ears",  label = "УШИ / ЩЁКИ", accepts = "ears" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_achhc    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "ears",  label = "УШИ / ЩЁКИ", accepts = "ears" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_fast     = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "top",   label = "НАКЛАДКА",   accepts = "top" },
        { key = "ears",  label = "УШИ / ЩЁКИ", accepts = "ears" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_exfil    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "top",   label = "НАКЛАДКА",   accepts = "top" },
        { key = "ears",  label = "УШИ / ЩЁКИ", accepts = "ears" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_bastion  = {
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "top",   label = "НАКЛАДКА",   accepts = "top" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_airframe = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
        { key = "nvg",   label = "КРЕПЛ. ПНВ", accepts = "nvg" },
        { key = "ears",  label = "УШИ / ЩЁКИ", accepts = "ears" },
        { key = "rail",  label = "ПЛАНКА",     accepts = "rail" },
    },
    helm_altyn    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
    },
    helm_ryst     = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
    },
    helm_vulkan   = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
    },
    helm_maska    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
    },
    helm_killa    = {
        { key = "visor", label = "ЗАБРАЛО",    accepts = "visor" },
    },
}

function E.GetGearSlots(itemId)
    if not isstring(itemId) or itemId == "" then return nil end
    local d = E.GetDef and E.GetDef(itemId) or nil
    if not d then return nil end
    if d.slot == "armor" and not ARMOR_NO_PLATES[itemId] then
        local slots = {
            { key = "plate_front", label = "ПЕРЕДНЯЯ ПЛИТА", accepts = "plate_main" },
            { key = "plate_back",  label = "ЗАДНЯЯ ПЛИТА",   accepts = "plate_main" },
        }
        if ARMOR_WITH_SIDE_PLATES[itemId] then
            slots[#slots + 1] = { key = "plate_side_l", label = "БОК. ЛЕВ.",  accepts = "plate_side" }
            slots[#slots + 1] = { key = "plate_side_r", label = "БОК. ПРАВ.", accepts = "plate_side" }
        end
        return slots
    elseif d.slot == "helmet" then
        return HELM_SLOTS_MAP[itemId] or nil
    end
    return nil
end

function E.IsGearModdable(itemId)
    local sl = E.GetGearSlots(itemId)
    return istable(sl) and #sl > 0
end

function E.GearSlotAllows(gearId, slotKey, modItemId)
    local slots = E.GetGearSlots(gearId)
    if not slots or not isstring(modItemId) then return false end
    local md = E.GetDef and E.GetDef(modItemId) or nil
    if not md then return false end
    for _, sl in ipairs(slots) do
        if sl.key == slotKey then
            if sl.accepts == "plate_main" then return md.cat == "plate" and not md.sidePlate end
            if sl.accepts == "plate_side" then return md.cat == "plate" and md.sidePlate == true end
            if sl.accepts == "nvg"        then return md.slot == "nvg" end
            return md.cat == "helm_att" and md.hattType == sl.accepts
        end
    end
    return false
end

-- Автоподбор подходящего слота при перетаскивании обвеса / плиты / навесного / магазина на цель.
-- Возвращает:
--   match = { kind="gear"|"wep"|"mag", slotKey/slotPath, slotLabel, isSwap, needsEquip? } | nil
--   isModCategory = true, если перетаскиваемый предмет в принципе является модулем для этой категории цели
function E.FindAutoModSlot(targetItem, modItemId, isTargetEquipped)
    if not istable(targetItem) or not isstring(targetItem.id) or not isstring(modItemId) then return nil, false end
    local td = E.GetDef and E.GetDef(targetItem.id) or nil
    local md = E.GetDef and E.GetDef(modItemId) or nil
    if not td or not md then return nil, false end

    -- 1. Бронежилет / разгрузка с плитами / шлем
    if E.IsGearModdable and E.IsGearModdable(targetItem.id) then
        local isGearMod = (md.cat == "plate" or md.cat == "helm_att" or md.slot == "nvg")
        if not isGearMod then return nil, false end
        local slots = E.GetGearSlots(targetItem.id)
        local gMods = istable(targetItem.gearMods) and targetItem.gearMods or {}
        local firstCompat = nil
        for _, sl in ipairs(slots or {}) do
            if E.GearSlotAllows(targetItem.id, sl.key, modItemId) then
                local cur = gMods[sl.key]
                local isEmpty = (not isstring(cur) or cur == "")
                if isEmpty then
                    return {
                        kind = "gear",
                        slotKey = sl.key,
                        slotLabel = sl.label or sl.key,
                        isSwap = false,
                    }, true
                elseif not firstCompat and cur ~= modItemId then
                    firstCompat = {
                        kind = "gear",
                        slotKey = sl.key,
                        slotLabel = sl.label or sl.key,
                        isSwap = true,
                    }
                elseif not firstCompat then
                    firstCompat = {
                        kind = "gear",
                        slotKey = sl.key,
                        slotLabel = sl.label or sl.key,
                        isSwap = true,
                    }
                end
            end
        end
        return firstCompat, true
    end

    -- 2. Оружие (обвесы ARC9/MW + магазины)
    if E.IsWeaponItem and E.IsWeaponItem(targetItem.id) then
        local A = E.Atts
        if A and A.IsAttItem and A.IsAttItem(modItemId) then
            if not (A.IsModdableWeapon and A.IsModdableWeapon(targetItem.id)) then
                return nil, true
            end
            local cls = E.WeaponClassOf and E.WeaponClassOf(targetItem.id) or td.cls
            local slots = cls and A.GetWeaponSlots and A.GetWeaponSlots(cls, targetItem.atts) or {}
            local firstCompat = nil
            local _, modRawId = A.ParseItemId(modItemId)
            for _, sl in ipairs(slots) do
                if A.IsAttCompatibleWithSlot and A.IsAttCompatibleWithSlot(sl, modItemId) then
                    local isEmpty = (not sl.installed or sl.installed == "" or sl.installed == sl.defaultId)
                    local lbl = sl.label or sl.category or sl.path or "СЛОТ"
                    if isEmpty then
                        return {
                            kind = "wep",
                            slotPath = sl.path,
                            slotLabel = lbl,
                            isSwap = false,
                        }, true
                    elseif not firstCompat and sl.installed ~= modRawId then
                        firstCompat = {
                            kind = "wep",
                            slotPath = sl.path,
                            slotLabel = lbl,
                            isSwap = true,
                        }
                    elseif not firstCompat then
                        firstCompat = {
                            kind = "wep",
                            slotPath = sl.path,
                            slotLabel = lbl,
                            isSwap = true,
                        }
                    end
                end
            end
            return firstCompat, true
        end

        if md.cat == "mag" then
            local wCls = E.WeaponClassOf and E.WeaponClassOf(targetItem.id) or td.cls
            local isCompat = wCls and (
                (E.AreMagsCompatible and E.AreMagsCompatible(modItemId, wCls))
                or (E.MakeMagItemId and E.MakeMagItemId(wCls) == modItemId)
            )
            if isCompat then
                return {
                    kind = "mag",
                    slotLabel = "МАГАЗИН",
                    isSwap = true,
                    needsEquip = not isTargetEquipped,
                }, true
            end
            return nil, true
        end
    end

    return nil, false
end

function E.GetEffectiveArmorStats(item)
    if not istable(item) then return 0, 2, 0, 0 end
    local d = E.GetDef and E.GetDef(item.id) or nil
    if not d then return 0, 2, 0, 0 end
    local maxA = tonumber(d.armor) or 0
    local cls = E.GetArmorClass and E.GetArmorClass(d) or 2
    local headP = tonumber(d.headProtect) or 0
    local extraW = 0
    if istable(item.gearMods) then
        for _, modId in pairs(item.gearMods) do
            if isstring(modId) and modId ~= "" then
                local md = E.GetDef and E.GetDef(modId) or nil
                if md then
                    maxA = maxA + (tonumber(md.armor) or 0)
                    headP = math.min(0.82, headP + (tonumber(md.headProtect) or 0))
                    extraW = extraW + (tonumber(md.weight) or 0)
                    local mc = tonumber(md.armorClass) or (E.GetArmorClass and E.GetArmorClass(md)) or 0
                    if mc > cls then cls = mc end
                end
            end
        end
    end
    return maxA, cls, headP, extraW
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
        mag     = Color(48, 52, 48, 205),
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
        elseif cat == "ammo" then
            return BG_TINTS.yellow
        elseif cat == "mag" then
            return BG_TINTS.mag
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
