-- Динамическая система обвесов ARC9 EFT + MW Base (mg_base)
-- Превращает реальные установленные обвесы в полноценные предметы инвентаря, лута и торговли.
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.Atts = E.Atts or {}
local A = E.Atts

-- Тактические UI-звуки (приоритет: реальные звуки из ARC9/MW из dump_atts.txt → автофоллбэк на HL2)
E.SOUNDS = {
    att_install     = { "tarkov_inventory/ui/menu_install_mod_gear.ogg", "zdf_eft/att_install.wav",       "arc9/newui/ui_part_install.ogg",            "buttons/button14.wav" },
    att_remove      = { "zdf_eft/att_remove.wav",        "arc9/newui/ui_part_uninstall.ogg",          "buttons/button15.wav" },
    ui_click        = { "tarkov_inventory/ui/button_click.ogg",          "zdf_eft/ui_click.wav",          "arc9/newui/uimouse_click.ogg",              "ui/buttonclick.wav" },
    ui_hover        = { "tarkov_inventory/ui/button_over.ogg",           "zdf_eft/ui_hover.wav",          "arc9/newui/uimouse_hover.ogg",              nil },
    ui_open         = { "tarkov_inventory/ui/backpack_open.ogg",         "zdf_eft/ui_open.wav",           "zdf_eft/pouch_open.wav",                    "arc9/newui/ui_open.ogg" },
    ui_close        = { "tarkov_inventory/ui/backpack_close.ogg",        "zdf_eft/ui_close.wav",          "arc9/newui/ui_close.ogg",                   nil },
    ui_tab          = { "tarkov_inventory/ui/button_bottombar_click.ogg","zdf_eft/ui_tab.wav",            "arc9/newui/uimouse_click_tab.ogg",          "ui/buttonclick.wav" },
    ui_forward      = { "tarkov_inventory/ui/button_click.ogg",          "zdf_eft/ui_forward.wav",        "arc9/newui/uimouse_click_forward.ogg",      "ui/buttonclick.wav" },
    ui_back         = { "tarkov_inventory/ui/menu_escape.ogg",           "zdf_eft/ui_back.wav",           "arc9/newui/uimouse_click_return.ogg",       "ui/buttonclick.wav" },
    ui_popup        = { "tarkov_inventory/ui/menu_context_menu.ogg",     "zdf_eft/ui_popup.wav",          "arc9/newui/uimouse_click_popup.ogg",        "ui/buttonclick.wav" },
    ui_sort         = { "zdf_eft/ui_sort.wav",           "arc9/newui/presets/shuffle_sound2.ogg",     "buttons/button14.wav" },
    ui_error        = { "tarkov_inventory/ui/error_message.ogg",         "zdf_eft/ui_error.wav",          "buttons/button10.wav" },
    case_open       = { "tarkov_inventory/ui/menu_open_container.ogg",   "zdf_eft/pouch_open.wav",        "items/ammocrate_open.wav" },
    case_close      = { "tarkov_inventory/ui/menu_inspector_window_close.ogg", "zdf_eft/ui_close.wav",    "ui/buttonclick.wav" },
    preset_apply    = { "zdf_eft/preset_apply.wav",      "arc9/newui/presets/preset_sound2-apply.ogg","buttons/button14.wav" },
    equip_gear      = { "tarkov_inventory/item/gear_generic_pickup.ogg", "zdf_eft/equip_gear.wav",        "zdf_eft/gear_pickup.wav",                   "arc9/cloth_4.ogg" },
    helmet_equip    = { "tarkov_inventory/ui/menu_install_mod_gear.ogg", "zdf_eft/helmet_equip.wav",      "zdf_eft/equip_gear.wav",                    "items/itempickup.wav" },
    armor_equip     = { "tarkov_inventory/item/gear_generic_drop.ogg",   "zdf_eft/armor_equip.wav",       "zdf_eft/equip_gear.wav",                    "items/itempickup.wav" },
    facecover_equip = { "tarkov_inventory/item/gear_generic_pickup.ogg", "zdf_eft/facecover_equip.wav",   "zdf_eft/equip_gear.wav",                    "items/itempickup.wav" },
    item_pickup     = { "tarkov_inventory/item/generic_pickup.ogg",      "zdf_eft/gear_pickup.wav",       "viper/shared/weapmvmt/medium/gear_rattle_weap_medium_01.ogg", "items/itempickup.wav" },
    trader_buy      = { "zdf_eft/trader_buy.wav",        "zdf_eft/money_pickup.wav",                  "buttons/button14.wav" },
    trader_sell     = { "zdf_eft/money_pickup.wav",      "arc9/newui/presets/preset_sound3-save.ogg", "buttons/button15.wav" },
    trader_reroll   = { "zdf_eft/trader_reroll.wav",     "arc9/newui/presets/shuffle_sound3.ogg",     "buttons/button15.wav" },
    raid_start      = { "zdf_eft/raid_start.wav",        "arc9/newui/uisweep_bass.ogg",               "buttons/blip1.wav" },
    raid_survived   = { "zdf_eft/raid_survived.wav",     "arc9/newui/presets/preset_sound2-apply.ogg","items/suitchargeok1.wav" },
    raid_run_through= { "zdf_eft/raid_run_through.wav",  "zdf_eft/raid_survived.wav",                 "items/suitchargeok1.wav" },
    raid_kia        = { "zdf_eft/raid_kia.wav",          "arc9/newui/uisweep_bass.ogg",               "ambient/alarms/klaxon1.wav" },
    raid_mia        = { "zdf_eft/raid_mia.wav",          "arc9/newui/uisweep_bass.ogg",               "buttons/button17.wav" },
    extract_tick    = { "zdf_eft/extract_tick.wav",      "arc9/newui/ui_light_on.ogg",                "buttons/blip1.wav" },
    nvg_on          = { "tarkov_inventory/gear/thermal_on.ogg",          "zdf_eft/thermal_activate.wav",  "arc9/newui/ui_light_on.ogg",                "items/nvg_on.wav" },
    nvg_off         = { "tarkov_inventory/gear/thermal_off.ogg",         "zdf_eft/thermal_deactivate.wav","arc9/newui/ui_light_off.ogg",               "items/nvg_off.wav" },
    mag_drop        = { "tarkov_inventory/item/magazine_metal_drop.ogg", "viper/shared/magazine_drops/iw8_phys_mag_drop_ak_metal_concrete_01.ogg", nil },
    mag_install     = { "tarkov_inventory/item/magazine_metal_pickup.ogg","zdf_eft/mag_install.wav",      "zdf_eft/ammo_load.wav",                     "items/ammo_pickup.wav" },
    ammo_load       = { "tarkov_inventory/ammo/load1.ogg",               "zdf_eft/ammo_load.wav",         "items/ammo_pickup.wav" },
    ammo_pickup     = { "tarkov_inventory/item/ammo_pack_generic_pickup.ogg","zdf_eft/ammo_pickup.wav",   "items/ammo_pickup.wav" },
    mag_pickup      = { "tarkov_inventory/item/magazine_metal_pickup.ogg","zdf_eft/mag_pickup.wav",       "items/ammo_pickup.wav" },
    backpack_use    = { "tarkov_inventory/item/gear_backpack_pickup.ogg","zdf_eft/backpack_use.wav",      "items/itempickup.wav" },
    chest_open      = { "tarkov_inventory/loot/woodbox_open.ogg",        "zdf_eft/chest_open.wav",        "items/ammocrate_open.wav" },
    med_use         = { "tarkov_inventory/item/med_medkit_pickup.ogg",   "zdf_eft/med_use.wav",           "items/smallmedkit1.wav" },
    food_use        = { "zdf_eft/food_use.wav",          "npc/barnacle/barnacle_crunch2.wav" },
    drink_use       = { "tarkov_inventory/item/food_bottle_pickup.ogg",  "zdf_eft/drink_use.wav",         "npc/barnacle/barnacle_crunch2.wav" },
    bone_break      = { "zdf_eft/bone_break.wav",        nil },
    -- Звуки заданий (оригинальные EFT Quest SFX в sound/zdf_eft/)
    quest_accept    = { "zdf_eft/quest_accept.wav",      "zdf_eft/quest_accept.ogg",    "zdf_eft/quest_accept.mp3",    "zdf_eft/ui_tab.wav" },
    quest_subtask   = { "zdf_eft/quest_subtask.wav",     "zdf_eft/quest_subtask.ogg",   "zdf_eft/quest_subtask.mp3",   "zdf_eft/ui_click.wav" },
    quest_complete  = { "zdf_eft/quest_complete.wav",    "zdf_eft/quest_complete.ogg",  "zdf_eft/quest_complete.mp3",  "buttons/bell1.wav" },
    quest_finished  = { "zdf_eft/quest_finished.wav",    "zdf_eft/quest_finished.ogg",  "zdf_eft/quest_finished.mp3",  "zdf_eft/quest_complete.wav", "buttons/bell1.wav" },
    quest_turnin    = { "zdf_eft/quest_finished.wav",    "zdf_eft/quest_turnin.wav",    "zdf_eft/quest_turnin.ogg",    "zdf_eft/ui_click.wav" },
    quest_fail      = { "zdf_eft/quest_fail.wav",        "zdf_eft/quest_fail.ogg",      "zdf_eft/quest_fail.mp3",      "zdf_eft/ui_error.wav" },
}

if SERVER and resource and resource.AddFile then
    local addedFiles = {}
    for _, list in pairs(E.SOUNDS) do
        for _, sp in ipairs(list) do
            if isstring(sp) and string.StartWith(sp, "zdf_eft/") and not addedFiles[sp] then
                if not (file and file.Exists) or file.Exists("sound/" .. sp, "GAME") then
                    addedFiles[sp] = true
                    resource.AddFile("sound/" .. sp)
                end
            end
        end
    end
end

local soundResolved = {}
function E.ResolveSound(key)
    if soundResolved[key] ~= nil then return soundResolved[key] or nil end
    local list = E.SOUNDS[key]
    if not list then return nil end
    for _, sp in ipairs(list) do
        if isstring(sp) and sp ~= "" then
            if (not file or not file.Exists) or file.Exists("sound/" .. sp, "GAME") then
                soundResolved[key] = sp
                return sp
            end
        end
    end
    soundResolved[key] = false
    return nil
end

function E.PlayUISound(key, plyOrVol)
    local sp = E.ResolveSound(key)
    if not sp then return end
    if CLIENT then
        surface.PlaySound(sp)
    elseif SERVER and IsValid(plyOrVol) then
        plyOrVol:EmitSound(sp, 65, 100, 0.85)
    end
end

-- Проверка поддерживаемых оружейных баз (ARC9 EFT + MW Base mg_base)
function A.GetWeaponBaseType(cls)
    if not isstring(cls) or cls == "" then return nil end
    local cl = string.lower(cls)
    if string.StartWith(cl, "arc9_eft_") then
        local sw = weapons and weapons.GetStored and weapons.GetStored(cls)
        if sw and (sw.Base == "arc9_eft_melee_base" or sw.Base == "arc9_eft_grenade_base") then return nil end
        if string.find(cl, "_melee_", 1, true) then return nil end
        if sw and istable(sw.Attachments) and #sw.Attachments > 0 then return "arc9" end
        -- Дочерние классы наследуют Attachments через weapons.Get
        local gw = weapons and weapons.Get and weapons.Get(cls)
        if gw and gw.Base ~= "arc9_eft_melee_base" and gw.Base ~= "arc9_eft_grenade_base" and istable(gw.Attachments) and #gw.Attachments > 0 then
            return "arc9"
        end
    end
    if string.StartWith(cl, "mg_") and cl ~= "mg_base" then
        local gw = weapons and weapons.Get and weapons.Get(cls)
        if gw and istable(gw.Customization) and #gw.Customization > 0 then return "mw" end
    end
    return nil
end

function A.IsModdableWeapon(itemIdOrCls)
    if not isstring(itemIdOrCls) then return false end
    local cls = (E.IsWeaponItem and E.IsWeaponItem(itemIdOrCls)) and E.WeaponClassOf(itemIdOrCls) or itemIdOrCls
    return A.GetWeaponBaseType(cls) ~= nil
end

function A.MakeItemId(baseType, attId)
    return "att_" .. tostring(baseType) .. ":" .. tostring(attId)
end

function A.ParseItemId(itemId)
    if not isstring(itemId) then return nil, nil end
    if string.StartWith(itemId, "att_arc9:") then
        return "arc9", string.sub(itemId, 10)
    elseif string.StartWith(itemId, "att_mw:") then
        return "mw", string.sub(itemId, 8)
    end
    return nil, nil
end

function A.IsAttItem(itemId)
    return isstring(itemId) and (string.StartWith(itemId, "att_arc9:") or string.StartWith(itemId, "att_mw:"))
end

-- === Безопасные ключи для JSON (GMod util.JSONToTable превращает "1","4","1.1" в числа!) ===
-- Всегда храним пути слотов с префиксом "s_" ("s_1", "s_1_1", "s_4") — JSON их никогда не исказит.
function A.PathKey(path)
    local s = tostring(path or "")
    if string.StartWith(s, "s_") then return s end
    return "s_" .. string.gsub(s, "%.", "_")
end

function A.GetAtt(itemAtts, path)
    if not istable(itemAtts) or path == nil then return nil end
    local pk = A.PathKey(path)
    local v = itemAtts[pk]
    if v ~= nil then return v end
    local sp = tostring(path)
    v = itemAtts[sp]
    if v ~= nil then return v end
    local np = tonumber(sp)
    if np ~= nil then
        v = itemAtts[np]
        if v ~= nil then return v end
    end
    return nil
end

function A.SetAtt(itemAtts, path, val)
    if not istable(itemAtts) or path == nil then return end
    local sp = tostring(path)
    local pk = A.PathKey(sp)
    itemAtts[pk] = val
    -- Подчищаем старые не-префиксные ключи
    if pk ~= sp then itemAtts[sp] = nil end
    local np = tonumber(sp)
    if np ~= nil then itemAtts[np] = nil end
end

function A.NormalizeAttMap(src)
    if not istable(src) then return nil end
    local out, any = {}, false
    for k, v in pairs(src) do
        if (isstring(k) and k ~= "") or isnumber(k) then
            local pk = A.PathKey(k)
            if v == false then
                out[pk] = false; any = true
            elseif isstring(v) and v ~= "" then
                out[pk] = v; any = true
            end
        end
    end
    return any and out or nil
end

-- Фильтр мусора/косметики/заглушек/перков (не становятся лутом и товаром)
local MW_SKIP_IDS = {
    att_base = true, att_accessory = true, att_ammo = true, att_arm = true, att_arrow = true,
    att_barrel = true, att_bipod = true, att_bolt = true, att_cable = true, att_forend = true,
    att_grip = true, att_hybrid = true, att_laser = true, att_magazine = true, att_muzzle = true,
    att_optic = true, att_perk = true, att_pistolgrip = true, att_pump = true, att_receiver = true,
    att_sight = true, att_stock = true, att_suppressor = true, att_underbarrel = true, att_warhead = true,
}

function A.IsIgnoredAtt(baseType, attId, raw)
    if not isstring(attId) or attId == "" then return true end
    local idl = string.lower(attId)
    if baseType == "arc9" then
        if string.StartWith(idl, "camo_") or string.StartWith(idl, "eft_camo_") then return true end
        if string.StartWith(idl, "eft_ammo_") or string.StartWith(idl, "eft_mag_") then return true end
        if string.find(idl, "charm", 1, true) then return true end
        if string.find(idl, "sticker", 1, true) then return true end
        if string.find(idl, "cosmetic", 1, true) then return true end
        if string.find(idl, "_eyecap", 1, true) then return true end
        -- EFT "extras" (доп. слоты/аксессуары) ломают сборку оружия и модели — вырезаем полностью
        if string.find(idl, "eft_extra", 1, true) or string.find(idl, "_extras", 1, true) or string.find(idl, "extras_", 1, true) then return true end
        if raw then
            local cat = raw.Category
            local cs = istable(cat) and string.lower(table.concat(cat, ",")) or string.lower(tostring(cat or ""))
            if string.find(cs, "universal_camo", 1, true) or string.find(cs, "charm", 1, true) then return true end
            if string.find(cs, "extra", 1, true) and not string.find(cs, "extract", 1, true) then return true end
            if string.find(cs, "eft_ammo", 1, true) or string.find(cs, "eft_mag", 1, true) then return true end
            if string.find(cs, "_mag_", 1, true) or string.find(idl, "_mag_", 1, true) or string.find(idl, "mag_", 1, true) and string.find(cs, "mag", 1, true) then
                return true
            end
        end
        return false
    elseif baseType == "mw" then
        if MW_SKIP_IDS[idl] then return true end
        if string.find(idl, "_perk", 1, true) or string.StartWith(idl, "att_perk") then return true end
        if raw then
            local catl = string.lower(tostring(raw.Category or ""))
            local nm = string.lower(tostring(raw.Name or raw.PrintName or ""))
            if catl == "perks" or catl == "magazines" or catl == "ammo" or catl == "arrows" or catl == "warheads" then return true end
            if nm == "default" or string.StartWith(nm, "default ") or nm == "none" then return true end
        end
        return false
    end
    return true
end

-- Умная классификация подтип / размер сетки / вес / цена / тир (ориентир — экономика EFT)
-- Подписи/габариты/цены по видам модулей (в т.ч. пистолетная специфика: затвор, УСМ, курок,
-- затворная задержка, мушкa, целик — раньше ВСЁ это падало в «Модуль» и шло в раздел «Прочее»)
local KIND_STATS = {
    optic     = { label = "Прицел",            w = 1, h = 1, weight = 0.24, price = 340,  tier = 2 },
    muzzle    = { label = "Дульник",           w = 1, h = 1, weight = 0.16, price = 190,  tier = 1 },
    foregrip  = { label = "Рукоять",           w = 1, h = 1, weight = 0.18, price = 240,  tier = 2 },
    tactical  = { label = "Такт. блок",        w = 1, h = 1, weight = 0.16, price = 280,  tier = 2 },
    stock     = { label = "Приклад",           w = 2, h = 1, weight = 0.42, price = 320,  tier = 2 },
    barrel    = { label = "Ствол",             w = 2, h = 1, weight = 0.58, price = 420,  tier = 3 },
    handguard = { label = "Цевьё",             w = 2, h = 1, weight = 0.36, price = 310,  tier = 2 },
    mount     = { label = "Крепление",         w = 1, h = 1, weight = 0.14, price = 180,  tier = 1 },
    pgrip     = { label = "Пист. рукоять",     w = 1, h = 1, weight = 0.14, price = 170,  tier = 1 },
    receiver  = { label = "Ресивер",           w = 2, h = 1, weight = 0.34, price = 270,  tier = 2 },
    slide     = { label = "Затвор",            w = 2, h = 1, weight = 0.40, price = 430,  tier = 3 },
    trigger   = { label = "УСМ",               w = 1, h = 1, weight = 0.09, price = 140,  tier = 1 },
    hammer    = { label = "Курок",             w = 1, h = 1, weight = 0.09, price = 140,  tier = 1 },
    slock     = { label = "Затворная задержка",w = 1, h = 1, weight = 0.07, price = 120,  tier = 1 },
    fsight    = { label = "Мушка",             w = 1, h = 1, weight = 0.06, price = 110,  tier = 1 },
    rsight    = { label = "Целик",             w = 1, h = 1, weight = 0.06, price = 110,  tier = 1 },
    other     = { label = "Модуль",            w = 1, h = 1, weight = 0.20, price = 200,  tier = 2 },
}
A.KIND_STATS = KIND_STATS

-- Вид модуля по КАТЕГОРИИ слота (точнее, чем угадывание по имени файла/печатному имени)
local function kindFromCatStr(cs)
    local l = string.lower(tostring(cs or ""))
    if l == "" then return nil end
    if string.find(l, "_slide", 1, true) or string.find(l, "slide", 1, true) or string.find(l, "_bolt", 1, true) then return "slide" end
    if string.find(l, "trigger", 1, true) then return "trigger" end
    if string.find(l, "hammer", 1, true) then return "hammer" end
    if string.find(l, "slock", 1, true) or string.find(l, "boltcatch", 1, true) or string.find(l, "safety", 1, true) then return "slock" end
    if string.find(l, "_fs", 1, true) or string.find(l, "fsight", 1, true) or string.find(l, "front_sight", 1, true) or string.find(l, "frontsight", 1, true) then return "fsight" end
    if string.find(l, "_rs", 1, true) or string.find(l, "rsight", 1, true) or string.find(l, "rear_sight", 1, true) or string.find(l, "rearsight", 1, true) then return "rsight" end
    if string.find(l, "supp", 1, true) or string.find(l, "silenc", 1, true) or string.find(l, "muzzle", 1, true) or string.find(l, "дульн", 1, true) then return "muzzle" end
    if string.find(l, "barrel", 1, true) or string.find(l, "ствол", 1, true) then return "barrel" end
    if string.find(l, "handguard", 1, true) or string.find(l, "forend", 1, true) or string.find(l, "_hg", 1, true) then return "handguard" end
    if string.find(l, "stock", 1, true) or string.find(l, "приклад", 1, true) then return "stock" end
    if string.find(l, "pistol_grip", 1, true) or string.find(l, "pgrip", 1, true) then return "pgrip" end
    if string.find(l, "foregrip", 1, true) or string.find(l, "bipod", 1, true) then return "foregrip" end
    if string.find(l, "mount", 1, true) or string.find(l, "rail", 1, true) or string.find(l, "_tac", 1, true) or string.find(l, "tac_", 1, true) then return "mount" end
    if string.find(l, "laser", 1, true) or string.find(l, "light", 1, true) or string.find(l, "tactical", 1, true) then return "tactical" end
    if string.find(l, "scope", 1, true) or string.find(l, "optic", 1, true) or string.find(l, "sight", 1, true) then return "optic" end
    if string.find(l, "rec", 1, true) or string.find(l, "dustcover", 1, true) or string.find(l, "upper", 1, true) then return "receiver" end
    return nil
end
A.KindFromCatStr = kindFromCatStr

local function classifyAtt(baseType, attId, name, catStr)
    local idl = string.lower(attId or "")
    local nml = string.lower(name or "")
    local csl = string.lower(catStr or "")
    local blob = idl .. " " .. nml .. " " .. csl

    -- 0. Категория слота — самый надёжный признак (EFT-имена русские и нерегулярные)
    local catKind = kindFromCatStr(csl)
    if catKind and KIND_STATS[catKind] then
        local st = KIND_STATS[catKind]
        local res = { kind = catKind, label = st.label, w = st.w, h = st.h, weight = st.weight, price = st.price, tier = st.tier }
        -- Уточнения по имени: глушитель дороже дульника, переменник/тепловизор — отдельные тиры
        if catKind == "muzzle" then
            if string.find(blob, "глушит", 1, true) or string.find(blob, "suppressor", 1, true) or string.find(blob, "silencer", 1, true) or string.find(blob, "пбс", 1, true) then
                res.label = "Глушитель"; res.price = 680; res.tier = 3; res.weight = 0.42; res.w = 2
            end
        elseif catKind == "optic" then
            if string.find(blob, "thermal", 1, true) or string.find(blob, "reap-ir", 1, true) or string.find(blob, "flir", 1, true) then
                res.label = "Тепловизор"; res.price = 2400; res.tier = 4; res.w = 2; res.weight = 0.55
            elseif string.find(blob, "scope", 1, true) or string.find(blob, "vudu", 1, true) or string.find(blob, "razor", 1, true) or string.find(blob, "acog", 1, true) then
                res.price = 780; res.tier = 3; res.w = 2; res.weight = 0.48
            end
        end
        return res
    end

    -- Тепловизор
    if string.find(blob, "thermal", 1, true) or string.find(blob, "reap-ir", 1, true) or string.find(blob, "flir", 1, true) or string.find(blob, "t-7", 1, true) then
        return { kind = "optic", label = "Тепловизор", w = 2, h = 1, weight = 0.55, price = 2400, tier = 4 }
    end
    -- Крупная оптика / прицелы переменной кратности
    if string.find(blob, "vudu", 1, true) or string.find(blob, "razor", 1, true) or string.find(blob, "nightforce", 1, true)
       or string.find(blob, "acog", 1, true) or string.find(blob, "elcan", 1, true) or string.find(blob, "valday", 1, true)
       or string.find(blob, "hamr", 1, true) or string.find(blob, "bravo", 1, true) or string.find(blob, "march", 1, true)
       or string.find(blob, "pmii", 1, true) or string.find(blob, "optic_large", 1, true) or string.find(blob, "sniper", 1, true)
       or string.find(blob, "scope_30mm", 1, true) or string.find(blob, "pso", 1, true) or string.find(blob, "4x", 1, true)
       or string.find(blob, "6x", 1, true) or string.find(blob, "8x", 1, true) or string.find(blob, "variable", 1, true) then
        return { kind = "optic", label = "Оптика", w = 2, h = 1, weight = 0.48, price = 780, tier = 3 }
    end
    -- Глушители / ПБС
    if string.find(blob, "silencer", 1, true) or string.find(blob, "suppressor", 1, true) or string.find(blob, "pbs-", 1, true)
       or string.find(blob, "pbs1", 1, true) or string.find(blob, "pbs4", 1, true) or string.find(blob, "osprey", 1, true)
       or string.find(blob, "saker", 1, true) or string.find(blob, "omega", 1, true) or string.find(blob, "dtk-4", 1, true)
       or string.find(blob, "dtk4", 1, true) or string.find(blob, "barsil", 1, true) or string.find(blob, "monolithic", 1, true)
       or string.find(blob, "глушител", 1, true) or string.find(blob, "пбс", 1, true) or string.find(blob, "sound suppressor", 1, true) then
        return { kind = "muzzle", label = "Глушитель", w = 2, h = 1, weight = 0.42, price = 680, tier = 3 }
    end
    -- Коллиматоры / голографы / прицелы 1×
    if string.find(csl, "optic", 1, true) or string.find(csl, "sight", 1, true)
       or string.find(idl, "optic_", 1, true) or string.find(idl, "scope_", 1, true)
       or string.find(blob, "eotech", 1, true) or string.find(blob, "aimpoint", 1, true) or string.find(blob, "holo", 1, true)
       or string.find(blob, "red dot", 1, true) or string.find(blob, "rmr", 1, true) or string.find(blob, "deltapoint", 1, true)
       or string.find(blob, "pk-06", 1, true) or string.find(blob, "okp-", 1, true) or string.find(blob, "kobra", 1, true) then
        return { kind = "optic", label = "Прицел", w = 1, h = 1, weight = 0.22, price = 340, tier = 2 }
    end
    -- Тактические блоки (фонари / ЛЦУ)
    if string.find(csl, "tactical", 1, true) or string.find(csl, "laser", 1, true) or string.find(idl, "tactical_", 1, true)
       or string.find(blob, "фонар", 1, true) or string.find(blob, "лцу", 1, true) or string.find(blob, "лазер", 1, true)
       or string.find(blob, "flashlight", 1, true) or string.find(blob, "peq", 1, true) or string.find(blob, "dbal", 1, true)
       or string.find(blob, "perst", 1, true) or string.find(blob, "klesch", 1, true) or string.find(blob, "x400", 1, true)
       or string.find(blob, "baldr", 1, true) or string.find(blob, "laser", 1, true) then
        return { kind = "tactical", label = "Такт. блок", w = 1, h = 1, weight = 0.16, price = 280, tier = 2 }
    end
    -- Передние рукояти / сошки
    if string.find(blob, "foregrip", 1, true) or string.find(blob, "bipod", 1, true)
       or (string.find(csl, "grip", 1, true) and not string.find(csl, "pistol", 1, true) and not string.find(idl, "pgrip", 1, true)) then
        return { kind = "foregrip", label = "Рукоять", w = 1, h = 1, weight = 0.18, price = 240, tier = 2 }
    end
    -- Дульные тормозы / компенсаторы / пламегасители
    if string.find(csl, "muzzle", 1, true) or string.find(idl, "muzzle_", 1, true)
       or string.find(blob, "brake", 1, true) or string.find(blob, "comp", 1, true) or string.find(blob, "flashhider", 1, true)
       or string.find(blob, "flash hider", 1, true) or string.find(blob, "dtk", 1, true)
       or string.find(blob, "дульн", 1, true) or string.find(blob, "пламегас", 1, true) or string.find(blob, "компенсатор", 1, true) then
        return { kind = "muzzle", label = "Дульник", w = 1, h = 1, weight = 0.14, price = 190, tier = 1 }
    end
    -- Пистолетные рукояти
    if string.find(csl, "pistol", 1, true) or string.find(idl, "pgrip", 1, true) or string.find(idl, "_pg", 1, true) then
        return { kind = "pgrip", label = "Пист. рукоять", w = 1, h = 1, weight = 0.14, price = 170, tier = 1 }
    end
    -- Приклады
    if string.find(csl, "stock", 1, true) or string.find(idl, "stock_", 1, true) or string.find(idl, "_stock", 1, true)
       or string.find(blob, "приклад", 1, true) then
        return { kind = "stock", label = "Приклад", w = 2, h = 1, weight = 0.42, price = 320, tier = 2 }
    end
    -- Стволы
    if string.find(csl, "barrel", 1, true) or string.find(idl, "barrel", 1, true) or string.find(idl, "_brl", 1, true)
       or string.find(blob, "ствол", 1, true) or string.find(blob, "дуло", 1, true) or string.find(blob, "резьб", 1, true) then
        return { kind = "barrel", label = "Ствол", w = 2, h = 1, weight = 0.58, price = 420, tier = 3 }
    end
    -- Цевья
    if string.find(csl, "handguard", 1, true) or string.find(csl, "hg", 1, true) or string.find(csl, "forend", 1, true)
       or string.find(idl, "_hg_", 1, true) or string.find(idl, "handguard", 1, true)
       or string.find(blob, "цевь", 1, true) or string.find(blob, "цево", 1, true) then
        return { kind = "handguard", label = "Цевьё", w = 2, h = 1, weight = 0.36, price = 310, tier = 2 }
    end
    -- Крышки / ресиверы
    if string.find(csl, "rec", 1, true) or string.find(csl, "dustcover", 1, true) or string.find(idl, "rec_", 1, true) then
        return { kind = "receiver", label = "Крышка / Ресивер", w = 2, h = 1, weight = 0.34, price = 270, tier = 2 }
    end
    -- Крепления / планки / кронштейны
    if string.find(csl, "mount", 1, true) or string.find(idl, "mount_", 1, true) or string.find(blob, "rail", 1, true) or string.find(blob, "dovetail", 1, true)
       or string.find(blob, "креплен", 1, true) or string.find(blob, "кронштейн", 1, true) or string.find(blob, "планка", 1, true) then
        return { kind = "mount", label = "Крепление", w = 1, h = 1, weight = 0.14, price = 180, tier = 1 }
    end
    return { kind = "misc", label = "Модуль", w = 1, h = 1, weight = 0.20, price = 200, tier = 2 }
end

local attDefCache = {}
function A.GetDef(itemId)
    if attDefCache[itemId] ~= nil then return attDefCache[itemId] or nil end
    local baseType, attId = A.ParseItemId(itemId)
    if not baseType or not attId then attDefCache[itemId] = false; return nil end

    local raw, name, catStr, mdl
    if baseType == "arc9" then
        raw = ARC9 and ARC9.Attachments and ARC9.Attachments[attId] or nil
        if not raw then attDefCache[itemId] = false; return nil end
        name = raw.ShortName or raw.PrintName or attId
        if raw.PrintName and #raw.PrintName <= 36 then name = raw.PrintName end
        catStr = istable(raw.Category) and table.concat(raw.Category, ",") or tostring(raw.Category or "")
        mdl = raw.Model or "models/items/battery.mdl"
    else
        raw = MW_ATTS and MW_ATTS[attId] or nil
        if not raw then attDefCache[itemId] = false; return nil end
        name = raw.Name or raw.PrintName or attId
        catStr = tostring(raw.Category or "")
        mdl = (isstring(raw.Model) and raw.Model ~= "") and raw.Model or "models/items/battery.mdl"
    end

    local cls = classifyAtt(baseType, attId, name, catStr)
    local spt = (baseType == "arc9" and E.SPT_ATTS) and E.SPT_ATTS[attId] or nil
    local finalName = (spt and isstring(spt[1]) and spt[1] ~= "") and spt[1] or tostring(name)
    local finalPrice = (spt and spt[2] and spt[2] > 0) and spt[2] or cls.price
    local finalW = (spt and spt[3] and spt[3] >= 1) and spt[3] or cls.w
    local finalH = (spt and spt[4] and spt[4] >= 1) and spt[4] or cls.h
    local finalWeight = (spt and spt[5] and spt[5] > 0) and spt[5] or cls.weight
    local finalTier = (spt and spt[6] and spt[6] >= 1) and spt[6] or cls.tier
    local finalErgo = (spt and spt[7]) or 0
    local descStr = string.format("%s • %s", (baseType == "arc9") and "EFT" or "MW", cls.label)
    if finalErgo ~= 0 then
        descStr = descStr .. string.format(" • Эрго: %+d", finalErgo)
    end
    local def = {
        id          = itemId,
        name        = finalName,
        cat         = "attachment",
        traderCat   = "attachment",
        baseType    = baseType,
        attId       = attId,
        attKind     = cls.kind,
        attKindLbl  = cls.label,
        attCats     = catStr,
        w           = finalW,
        h           = finalH,
        maxStack    = 1,
        weight      = finalWeight,
        price       = finalPrice,
        tier        = finalTier,
        ergo        = finalErgo,
        pack        = (baseType == "arc9") and "EFT" or "MW",
        model       = mdl,
        desc        = descStr,
    }
    attDefCache[itemId] = def
    return def
end

local mwIconCache = {}
function A.GetIconMaterial(def)
    if not CLIENT or not def or def.cat ~= "attachment" then return nil end
    if def.baseType == "arc9" then
        local raw = ARC9 and ARC9.Attachments and ARC9.Attachments[def.attId]
        if raw and raw.Icon and (not raw.Icon.IsError or not raw.Icon:IsError()) then
            return raw.Icon
        end
    elseif def.baseType == "mw" then
        local raw = MW_ATTS and MW_ATTS[def.attId]
        if raw and raw.Icon then
            if isstring(raw.Icon) and raw.Icon ~= "" then
                local c = mwIconCache[raw.Icon]
                if c ~= nil then return c ~= false and c or nil end
                local mat = Material(raw.Icon, "smooth")
                if mat and not mat:IsError() then
                    mwIconCache[raw.Icon] = mat
                    return mat
                end
                mwIconCache[raw.Icon] = false
                return nil
            elseif raw.Icon.IsError and not raw.Icon:IsError() then
                return raw.Icon
            end
        end
    end
    return nil
end

-- Нормализация списка категорий слота (ARC9)
local function catSet(catField)
    local set = {}
    if istable(catField) then
        for _, c in ipairs(catField) do set[tostring(c)] = true end
    elseif isstring(catField) and catField ~= "" then
        for c in string.gmatch(catField, "[^,%s]+") do set[c] = true end
    end
    return set
end

-- Человеческое название слота по категориям ARC9 / MW
function A.FriendlySlotName(catStr, idx)
    local c = string.lower(tostring(catStr or ""))
    if string.find(c, "optic", 1, true) or string.find(c, "sight", 1, true) or string.find(c, "dovetail", 1, true) then return "Прицел" end
    if string.find(c, "muzzle", 1, true) or string.find(c, "silencer", 1, true) or string.find(c, "suppressor", 1, true) then return "Дуло / Глушитель" end
    if string.find(c, "foregrip", 1, true) then return "Передняя рукоять" end
    if string.find(c, "tactical", 1, true) or string.find(c, "laser", 1, true) then return "Тактический блок" end
    if string.find(c, "pistol_grip", 1, true) or string.find(c, "pgrip", 1, true) then return "Пистолетная рукоять" end
    if string.find(c, "handguard", 1, true) or string.find(c, "forend", 1, true) or string.find(c, "_hg", 1, true) then return "Цевьё" end
    if string.find(c, "barrel", 1, true) then return "Ствол" end
    if string.find(c, "stock", 1, true) then return "Приклад" end
    if string.find(c, "dustcover", 1, true) or string.find(c, "rec", 1, true) or string.find(c, "upper", 1, true) then return "Ресивер / Крышка" end
    if string.find(c, "mount", 1, true) or string.find(c, "rail", 1, true) then return "Крепление" end
    if string.find(c, "gas", 1, true) then return "Газоотвод" end
    if string.find(c, "bipod", 1, true) then return "Сошки" end
    if string.find(c, "grip", 1, true) then return "Рукоять" end
    return "Слот #" .. tostring(idx or 1)
end

-- ═══ Индекс «категория -> обвесы» (строится один раз; нужен для глубокого скана слотов) ═══
local catIndexCache, catIndexSig = nil, ""
function A.GetCatIndex()
    local sig = tostring(ARC9 and istable(ARC9.Attachments) and table.Count(ARC9.Attachments) or 0)
    if catIndexCache and sig == catIndexSig then return catIndexCache end
    local idx = {}
    if ARC9 and istable(ARC9.Attachments) then
        for aid, raw in pairs(ARC9.Attachments) do
            for c in pairs(catSet(raw.Category)) do
                local t = idx[c]
                if not t then t = {}; idx[c] = t end
                t[#t + 1] = aid
            end
        end
    end
    catIndexCache, catIndexSig = idx, sig
    return idx
end

-- ВСЕ категории, которые в принципе достижимы на оружии, включая вложенные слоты обвесов.
-- Пример: у USP глушитель ставится в слот, который появляется ТОЛЬКО после установки ствола
-- с резьбой. A.GetWeaponSlots рекурсирует лишь по уже установленным деталям, поэтому такие
-- категории для торговца/барахолки были невидимы и «личные» модули под пистолет не предлагались.
function A.GetWeaponAllCats(cls)
    local cats = {}
    if A.GetWeaponBaseType(cls) ~= "arc9" then return cats end
    local sw = weapons and weapons.Get and weapons.Get(cls)
    if not sw or not istable(sw.Attachments) then return cats end
    local idx = A.GetCatIndex()
    local visited, budget = {}, 1200
    local function scanSlots(slotList, depth)
        if depth > 3 or not istable(slotList) then return end
        for _, sl in ipairs(slotList) do
            if istable(sl) then
                for c in pairs(catSet(sl.Category)) do
                    if string.find(string.lower(c), "extra", 1, true) and not string.find(string.lower(c), "extract", 1, true) then continue end
                    cats[c] = true
                    local cands = idx[c]
                    if cands and budget > 0 then
                        for i = 1, #cands do
                            local aid = cands[i]
                            if budget <= 0 then break end
                            if not visited[aid] then
                                visited[aid] = true
                                budget = budget - 1
                                local raw = ARC9.Attachments[aid]
                                if raw and istable(raw.Attachments) and not A.IsIgnoredAtt("arc9", aid, raw) then
                                    for _, sub in ipairs(raw.Attachments) do
                                        if istable(sub) then
                                            for c2 in pairs(catSet(sub.Category)) do cats[c2] = true end
                                        end
                                    end
                                    scanSlots(raw.Attachments, depth + 1)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    scanSlots(sw.Attachments, 0)
    return cats
end

-- Построение полного списка слотов оружия (включая вложенные саб-слоты ARC9!)
-- Каждый элемент: { path="3" | "3.1", idx=3, parentPath=nil|"3", label=..., cats=set, catStr=..., installed=attId|nil, defaultId=attId|nil, required=bool, allowedList={...} (для MW), depth=0|1|2 }
function A.GetWeaponSlots(cls, itemAtts)
    local btype = A.GetWeaponBaseType(cls)
    if not btype then return {}, nil end
    itemAtts = istable(itemAtts) and itemAtts or {}
    local sw = weapons and weapons.Get and weapons.Get(cls)
    if not sw then return {}, btype end
    local out = {}

    if btype == "arc9" and ARC9 and istable(ARC9.Attachments) then
        local function catOverlap(a, b)
            local sa = catSet(a)
            local sb = catSet(b)
            for k in pairs(sa) do
                if sb[k] then return true end
            end
            return false
        end
        local function findDefSub(defList, idx, sl)
            if not istable(defList) then return nil end
            local direct = defList[idx]
            if istable(direct) then
                if not sl or not sl.Category or not direct.Category or catOverlap(sl.Category, direct.Category) then
                    return direct
                end
            end
            if sl and sl.Category then
                for _, cand in ipairs(defList) do
                    if istable(cand) and cand.Category and catOverlap(sl.Category, cand.Category) then
                        return cand
                    end
                end
            end
            return istable(direct) and direct or nil
        end
        local function walkSlots(slotList, defList, prefix, depth)
            if depth > 4 or not istable(slotList) then return end
            for i, sl in ipairs(slotList) do
                if istable(sl) and not sl.Hidden then
                    local cats = catSet(sl.Category)
                    local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
                    local cl = string.lower(catStr)
                    -- Пропускаем косметику, чармы и магазины (магазины идут через отдельную систему!)
                    local skip = string.find(cl, "universal_camo", 1, true)
                        or string.find(cl, "charm", 1, true)
                        or string.find(cl, "sticker", 1, true)
                        or string.find(cl, "cosmetic", 1, true)
                        or string.find(cl, "_mag", 1, true)
                        or string.find(cl, "mag_", 1, true)
                        or string.find(cl, "ammo", 1, true)
                        or (string.find(cl, "extra", 1, true) and not string.find(cl, "extract", 1, true))
                    if not skip then
                        local path = prefix and (prefix .. "." .. i) or tostring(i)
                        local defNode = findDefSub(defList, i, sl)
                        local defId = (defNode and isstring(defNode.Installed) and defNode.Installed ~= "") and defNode.Installed
                            or ((isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil)
                        local inst = A.GetAtt(itemAtts, path)
                        if inst == false then
                            inst = nil
                        elseif not isstring(inst) or inst == "" then
                            inst = defId
                        end
                        -- Обязателен только если у слота есть штатная деталь и он помечен Integral/важный узел
                        local isReq = sl.Integral == true
                        local label = sl.PrintName or A.FriendlySlotName(catStr, i)
                        out[#out + 1] = {
                            path       = path,
                            idx        = i,
                            parentPath = prefix,
                            depth      = depth,
                            label      = tostring(label),
                            cats       = cats,
                            catStr     = catStr,
                            installed  = inst,
                            defaultId  = defId,
                            required   = isReq,
                            baseType   = "arc9",
                        }
                        if inst and ARC9.Attachments[inst] and istable(ARC9.Attachments[inst].Attachments) then
                            local subDef = (defNode and istable(defNode.SubAttachments) and #defNode.SubAttachments > 0) and defNode.SubAttachments
                                or (istable(sl.SubAttachments) and sl.SubAttachments or nil)
                            walkSlots(ARC9.Attachments[inst].Attachments, subDef, path, depth + 1)
                        end
                    end
                end
            end
        end
        walkSlots(sw.Attachments, sw.Attachments, nil, 0)
    elseif btype == "mw" and istable(MW_ATTS) then
        for i, grp in ipairs(sw.Customization or {}) do
            if istable(grp) and #grp >= 2 then
                local allowed = {}
                local sampleCat = ""
                for k = 2, #grp do
                    local aid = grp[k]
                    local raw = isstring(aid) and MW_ATTS[aid] or nil
                    if raw and not A.IsIgnoredAtt("mw", aid, raw) then
                        allowed[#allowed + 1] = aid
                        if sampleCat == "" and raw.Category then sampleCat = tostring(raw.Category) end
                    end
                end
                if #allowed > 0 then
                    local path = tostring(i)
                    local defId = isstring(grp[1]) and grp[1] or nil
                    local inst = A.GetAtt(itemAtts, path)
                    if inst == false then
                        inst = nil
                    elseif not isstring(inst) or inst == "" then
                        inst = nil -- В MW базовый индекс [1] обычно "Default"/пусто
                    end
                    out[#out + 1] = {
                        path        = path,
                        idx         = i,
                        parentPath  = nil,
                        depth       = 0,
                        label       = A.FriendlySlotName(sampleCat, i),
                        catStr      = sampleCat,
                        allowedList = allowed,
                        installed   = inst,
                        defaultId   = defId,
                        required    = false,
                        baseType    = "mw",
                    }
                end
            end
        end
    end
    return out, btype
end

-- Проверка совместимости конкретного предмета-обвеса со слотом оружия
function A.IsAttCompatibleWithSlot(slot, attItemId)
    if not slot or not A.IsAttItem(attItemId) then return false end
    local bt, aid = A.ParseItemId(attItemId)
    if bt ~= slot.baseType or not aid then return false end
    if bt == "arc9" then
        local raw = ARC9 and ARC9.Attachments and ARC9.Attachments[aid]
        if not raw or A.IsIgnoredAtt("arc9", aid, raw) then return false end
        local acats = catSet(raw.Category)
        for sc in pairs(slot.cats or {}) do
            if acats[sc] then return true end
        end
        return false
    elseif bt == "mw" then
        for _, okId in ipairs(slot.allowedList or {}) do
            if okId == aid then return true end
        end
        return false
    end
    return false
end

-- Дополнительная ценность всех НЕ-штатных установленных обвесов (для цены/продажи ствола)
function A.CalcModsValue(cls, itemAtts)
    if not istable(itemAtts) or table.IsEmpty(itemAtts) then return 0, 0 end
    local btype = A.GetWeaponBaseType(cls)
    if not btype then return 0, 0 end
    local slots = A.GetWeaponSlots(cls, itemAtts)
    local total, count = 0, 0
    for _, sl in ipairs(slots) do
        if sl.installed and sl.installed ~= sl.defaultId then
            local d = A.GetDef(A.MakeItemId(btype, sl.installed))
            if d then
                total = total + math.floor((d.price or 0) * 0.5)
                count = count + 1
            end
        end
    end
    return total, count
end

-- Собрать пул популярных обвесов (для торговца и сундуков; опционально учитывает оружие игрока)
local lootPoolCache = {}
local lootPoolCacheSig = ""
function A.BuildLootPool(maxTier, preferKind, ownedWeaponClasses)
    local tierMax = maxTier or 4
    local cacheKey = (not preferKind and not ownedWeaponClasses) and tierMax or nil
    if cacheKey then
        local sig = tostring(ARC9 and istable(ARC9.Attachments) and table.Count(ARC9.Attachments) or 0) .. ":" .. tostring(istable(MW_ATTS) and table.Count(MW_ATTS) or 0)
        if sig ~= lootPoolCacheSig then
            lootPoolCache = {}
            lootPoolCacheSig = sig
        elseif lootPoolCache[cacheKey] and #lootPoolCache[cacheKey] > 0 then
            return lootPoolCache[cacheKey]
        end
    end
    local pool = {}
    local seen = {}

    local function tryAdd(bt, aid)
        local itemId = A.MakeItemId(bt, aid)
        if seen[itemId] then return end
        local def = A.GetDef(itemId)
        if not def then return end
        if (def.tier or 1) > tierMax then return end
        if preferKind and def.attKind ~= preferKind then return end
        -- РАНЬШЕ здесь стоял `if def.attKind == "misc" then return end`: любой обвес, который
        -- авто-классификатор не узнал (напр. пистолетный глушитель с русским PrintName и
        -- нестандартной Category), исчезал из торговца, барахолки и лута НАВСЕГДА.
        -- Теперь он идёт в категорию «other» и всё равно доступен игроку.
        seen[itemId] = true
        pool[#pool + 1] = itemId
    end

    -- 1. Приоритетно добавляем совместимые с личным оружием игрока
    if istable(ownedWeaponClasses) then
        local wantedArcCats = {}
        for _, cls in ipairs(ownedWeaponClasses) do
            local slots, bt = A.GetWeaponSlots(cls, {})
            if bt == "arc9" then
                -- глубокий скан: слоты, открывающиеся после установки других деталей
                if A.GetWeaponAllCats then
                    for sc in pairs(A.GetWeaponAllCats(cls)) do wantedArcCats[sc] = true end
                end
                for _, sl in ipairs(slots) do
                    for sc in pairs(sl.cats or {}) do wantedArcCats[sc] = true end
                end
            elseif bt == "mw" then
                for _, sl in ipairs(slots) do
                    for _, aid in ipairs(sl.allowedList or {}) do tryAdd("mw", aid) end
                end
            end
        end
        if not table.IsEmpty(wantedArcCats) and ARC9 and istable(ARC9.Attachments) then
            for aid, raw in pairs(ARC9.Attachments) do
                if not A.IsIgnoredAtt("arc9", aid, raw) then
                    local ac = catSet(raw.Category)
                    for sc in pairs(ac) do
                        if wantedArcCats[sc] then tryAdd("arc9", aid); break end
                    end
                end
            end
        end
    end

    -- 2. Полный общий пул обвесов ARC9 EFT + MW Base (автофильтр через IsIgnoredAtt + def.attKind ~= "misc")
    -- Раньше здесь было всего 6 префиксов EFT (вырезалось ~86% арсенала: eft_scope_, eft_hg_, eft_mount_, eft_barrel_, eft_rec_, eft_grip_ и др.)
    if ARC9 and istable(ARC9.Attachments) then
        for aid, raw in pairs(ARC9.Attachments) do
            if not A.IsIgnoredAtt("arc9", aid, raw) then
                tryAdd("arc9", aid)
            end
        end
    end
    if istable(MW_ATTS) then
        for aid, raw in pairs(MW_ATTS) do
            if not A.IsIgnoredAtt("mw", aid, raw) then
                local c = string.lower(tostring(raw.Category or ""))
                if c ~= "perks" and c ~= "ammo" and c ~= "arrows" and c ~= "warheads" and c ~= "bolts" and c ~= "cables" and c ~= "arms" then
                    tryAdd("mw", aid)
                end
            end
        end
    end
    if cacheKey and #pool > 0 then
        lootPoolCache[cacheKey] = pool
    end
    return pool
end

-- === Двусторонний быстрый матчер совместимости (для подсветки в инвентаре / схроне / у торговца) ===
-- Возвращает таблицу { mode="weapon"|"att", srcUid=..., matches(otherItem) -> bool } либо nil.
-- Все проверки слотов вычисляются один раз при наведении, а результаты кэшируются (O(1) в Paint/PaintOver).
local function buildAttBaseInfo(attItemId)
    local bt, aid = A.ParseItemId(attItemId)
    if not bt or not aid then return nil end
    if bt == "arc9" then
        local raw = ARC9 and ARC9.Attachments and ARC9.Attachments[aid]
        if not raw or A.IsIgnoredAtt("arc9", aid, raw) then return nil end
        return { baseType = "arc9", attId = aid, cats = catSet(raw.Category) }
    elseif bt == "mw" then
        local raw = MW_ATTS and MW_ATTS[aid]
        if not raw or A.IsIgnoredAtt("mw", aid, raw) then return nil end
        return { baseType = "mw", attId = aid }
    end
    return nil
end

function A.BuildCompatMatcher(item)
    if not istable(item) or not isstring(item.id) then return nil end

    -- 1. Навели на ОРУЖИЕ -> ищем все совместимые обвесы (включая вложенные саб-слоты от текущих item.atts)
    if E.IsWeaponItem and E.IsWeaponItem(item.id) then
        local cls = E.WeaponClassOf(item.id)
        local btype = A.GetWeaponBaseType(cls)
        if not btype then return nil end
        local slots = A.GetWeaponSlots(cls, item.atts)
        if not slots or #slots == 0 then return nil end

        local arcCats = (btype == "arc9") and {} or nil
        local mwAllowed = (btype == "mw") and {} or nil
        for _, sl in ipairs(slots) do
            if btype == "arc9" then
                for sc in pairs(sl.cats or {}) do arcCats[sc] = true end
            else
                for _, aid in ipairs(sl.allowedList or {}) do mwAllowed[aid] = true end
            end
        end
        -- ВАЖНО: слоты, открывающиеся только после установки другой детали (USP: ствол с резьбой ->
        -- дуло -> глушитель), в GetWeaponSlots не видны. Из-за этого торговец и барахолка НИКОГДА
        -- не считали глушители/стволы «модулями под твоё оружие» и не выставляли их на продажу.
        if btype == "arc9" and A.GetWeaponAllCats then
            for sc in pairs(A.GetWeaponAllCats(cls)) do arcCats[sc] = true end
        end

        local memo = {}
        return {
            mode = "weapon",
            srcUid = item.uid,
            srcId = item.id,
            matches = function(other)
                if not istable(other) or not isstring(other.id) then return false end
                if not A.IsAttItem(other.id) then return false end
                local oid = other.id
                local cached = memo[oid]
                if cached ~= nil then return cached end
                local info = buildAttBaseInfo(oid)
                local ok = false
                if info and info.baseType == btype then
                    if btype == "arc9" then
                        for ac in pairs(info.cats or {}) do
                            if arcCats[ac] then ok = true; break end
                        end
                    else
                        ok = mwAllowed[info.attId] == true
                    end
                end
                memo[oid] = ok
                return ok
            end,
        }
    end

    -- 2. Навели на ОБВЕС/КРЕПЛЕНИЕ -> ищем всё совместимое оружие + дочерние/родительские крепления ARC9!
    if A.IsAttItem(item.id) then
        local info = buildAttBaseInfo(item.id)
        if not info then return nil end
        local selfSubCats = (info.baseType == "arc9") and A.GetAttSubSlotInfo(item.id) or nil
        local memo = {}
        return {
            mode = "att",
            srcUid = item.uid,
            srcId = item.id,
            matches = function(other)
                if not istable(other) or not isstring(other.id) then return false end
                if other.uid and item.uid and other.uid == item.uid then return false end

                -- 2a) Совместимое оружие (с учётом его текущих item.atts!)
                if E.IsWeaponItem and E.IsWeaponItem(other.id) then
                    local key = "W|" .. (other.uid or other.id)
                    if istable(other.atts) and not table.IsEmpty(other.atts) then
                        local parts = {}
                        for k, v in pairs(other.atts) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) end
                        table.sort(parts)
                        key = key .. "|" .. table.concat(parts, ";")
                    end
                    local cached = memo[key]
                    if cached ~= nil then return cached end
                    local cls = E.WeaponClassOf(other.id)
                    local btype = A.GetWeaponBaseType(cls)
                    local ok = false
                    if btype == info.baseType then
                        local slots = A.GetWeaponSlots(cls, other.atts)
                        -- оружие подсвечивается, даже если деталь ставится в слот, который
                        -- открывается после установки другой детали (ствол с резьбой и т.п.)
                        if info.baseType == "arc9" and not ok and A.GetWeaponAllCats then
                            local reach = A.GetWeaponAllCats(cls)
                            for ic in pairs(info.cats or {}) do
                                if reach[ic] then ok = true; break end
                            end
                        end
                        for _, sl in ipairs(slots) do
                            if info.baseType == "arc9" then
                                for sc in pairs(sl.cats or {}) do
                                    if info.cats[sc] then ok = true; break end
                                end
                            else
                                for _, aid in ipairs(sl.allowedList or {}) do
                                    if aid == info.attId then ok = true; break end
                                end
                            end
                            if ok then break end
                        end
                    end
                    memo[key] = ok
                    return ok
                end

                -- 2b) Крепление ↔ навес (ARC9):
                --  • Если навели на КРЕПЛЕНИЕ -> подсвечиваем обвесы, влезающие в его подслоты!
                --  • Если навели на ОБВЕС -> подсвечиваем крепления, чьи подслоты принимают этот обвес!
                if info.baseType == "arc9" and A.IsAttItem(other.id) and other.id ~= item.id then
                    local key = "A|" .. other.id
                    local cached = memo[key]
                    if cached ~= nil then return cached end
                    local ok = false
                    local oinfo = buildAttBaseInfo(other.id)
                    if oinfo and oinfo.baseType == "arc9" then
                        if selfSubCats then
                            for oc in pairs(oinfo.cats or {}) do
                                if selfSubCats[oc] then ok = true; break end
                            end
                        end
                        if not ok then
                            local otherSubCats = A.GetAttSubSlotInfo(other.id)
                            if otherSubCats then
                                for ic in pairs(info.cats or {}) do
                                    if otherSubCats[ic] then ok = true; break end
                                end
                            end
                        end
                    end
                    memo[key] = ok
                    return ok
                end

                return false
            end,
        }
    end

    return nil
end

-- Возвращает (subCatsSet, labelsList) — какие категории и слоты открывает крепление/цевьё/кронштейн ARC9
function A.GetAttSubSlotInfo(itemId)
    if not A.IsAttItem or not A.IsAttItem(itemId) then return nil, nil end
    local btype, aid = A.ParseItemId(itemId)
    if btype ~= "arc9" or not (ARC9 and istable(ARC9.Attachments)) then return nil, nil end
    local raw = ARC9.Attachments[aid]
    if not raw or not istable(raw.Attachments) or #raw.Attachments == 0 then return nil, nil end
    local subCats, labels, seenLbl = {}, {}, {}
    local foundAny = false
    for i, sl in ipairs(raw.Attachments) do
        if istable(sl) and not sl.Hidden then
            local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
            local cl = string.lower(catStr)
            local skip = string.find(cl, "universal_camo", 1, true)
                or string.find(cl, "charm", 1, true)
                or string.find(cl, "sticker", 1, true)
                or string.find(cl, "cosmetic", 1, true)
                or string.find(cl, "_mag", 1, true)
                or string.find(cl, "mag_", 1, true)
                or string.find(cl, "ammo", 1, true)
                or (string.find(cl, "extra", 1, true) and not string.find(cl, "extract", 1, true))
            if not skip then
                local cs = catSet(sl.Category)
                for k in pairs(cs) do subCats[k] = true; foundAny = true end
                local lbl = tostring(sl.PrintName or A.FriendlySlotName(catStr, i) or "Слот")
                if lbl ~= "" and not seenLbl[lbl] then
                    seenLbl[lbl] = true
                    labels[#labels + 1] = lbl
                end
            end
        end
    end
    if not foundAny then return nil, nil end
    return subCats, labels
end
