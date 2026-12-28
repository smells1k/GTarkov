ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.Categories = {
    weapon   = { label = "Оружие",     col = Color(210, 175, 110) },
    armor    = { label = "Броня",      col = Color(110, 175, 225) },
    gear     = { label = "Снаряжение", col = Color(115, 210, 195) },
    rig      = { label = "Разгрузки",  col = Color(145, 200, 130) },
    backpack = { label = "Рюкзаки",    col = Color(175, 165, 115) },
    pouch    = { label = "Подсумки",   col = Color(185, 130, 215) },
    case     = { label = "Кейсы",      col = Color(98, 178, 224)  },
    med      = { label = "Медицина",   col = Color(235, 110, 115) },
    food     = { label = "Еда и вода", col = Color(150, 215, 145) },
    ammo     = { label = "Патроны",    col = Color(235, 195, 105) },
    mag        = { label = "Магазины",   col = Color(235, 160, 85)  },
    attachment = { label = "Обвесы",     col = Color(200, 174, 120) },
    loot       = { label = "Хабар",      col = Color(170, 155, 230) },
}

-- Выбор реальной модели из установленных аддонов с безопасным откатом (без красных ERROR)
local function mdl(primary, fallback)
    if primary and primary ~= "" and file and file.Exists and file.Exists(primary, "GAME") then
        return primary
    end
    return fallback
end

-- Каталог всех статичных предметов (EFT Gear & Medicine + Russian Rations + FAHI + Custom Low-Poly Assets)
E.Items = {
    -- Экипировка Escape From Tarkov (реальные 3D-модели из models/eft_modular/gear/)
    bp_sling = { name = "Тактическая сумка",    cat = "backpack", slot = "backpack", w = 2, h = 2, gridW = 2, gridH = 2, weight = 0.35, price = 320,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_backpack_molle.png", model = mdl("models/eft_modular/gear/backpacks/sling_tactical.mdl", "models/props_junk/garbage_bag001a.mdl"), desc = "EFT • Вместимость: 2×2 ячеек" },
    bp_duffle = { name = "Спортивная сумка",     cat = "backpack", slot = "backpack", w = 2, h = 2, gridW = 3, gridH = 2, weight = 0.50, price = 420,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_backpack_sportbag.png", model = mdl("models/eft_modular/gear/backpacks/dufflebag.mdl", "models/props_junk/garbage_bag001a.mdl"), desc = "EFT • Вместимость: 3×2 ячеек" },
    bp_school = { name = "Рюкзак MBSS",         cat = "backpack", slot = "backpack", w = 2, h = 2, gridW = 3, gridH = 3, weight = 0.60, price = 560,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_backpack_tactical.png", model = mdl("models/eft_modular/gear/backpacks/mbss.mdl", "models/props_junk/garbage_bag001a.mdl"), desc = "EFT • Вместимость: 3×3 ячеек" },
    bp_vkbo = { name = "Армейская сумка ВКБО", cat = "backpack", slot = "backpack", w = 2, h = 2, gridW = 2, gridH = 4, weight = 0.55, price = 510,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_backpack_vkbo.png", model = mdl("models/eft_modular/gear/backpacks/vkbo.mdl", "models/props_junk/garbage_bag001a.mdl"), desc = "EFT • Вместимость: 2×4 ячеек" },
    bp_daypack = { name = "Рюкзак Day Pack",     cat = "backpack", slot = "backpack", w = 2, h = 2, gridW = 4, gridH = 3, weight = 0.80, price = 1000,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_backpack_daypack.png", model = mdl("models/eft_modular/gear/backpacks/daypack.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • Вместимость: 4×3 ячеек" },
    bp_assault = { name = "Рюкзак дикого",       cat = "backpack", slot = "backpack", w = 2, h = 3, gridW = 4, gridH = 4, weight = 1.05, price = 1600,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_backpack_baselardwild.png", model = mdl("models/eft_modular/gear/backpacks/scav_backpack.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • Вместимость: 4×4 ячеек" },
    bp_pillbox = { name = "Рюкзак Pillbox",      cat = "backpack", slot = "backpack", w = 2, h = 3, gridW = 4, gridH = 4, weight = 1.15, price = 1750,  tier = 2, model = mdl("models/eft_modular/gear/backpacks/pillbox.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • Вместимость: 4×4 ячеек", icon = "materials/zdf_extract/icons/eft/spt416_bp_pillbox.png" },
    bp_berkut = { name = "Рюкзак Berkut",       cat = "backpack", slot = "backpack", w = 3, h = 3, gridW = 4, gridH = 5, weight = 1.25, price = 2250, tier = 2, icon = "zdf_extract/icons/eft/item_equipment_backpack_wartech.png", model = mdl("models/eft_modular/gear/backpacks/wartech.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • Вместимость: 4×5 ячеек" },
    bp_trizip = { name = "Рюкзак Tri-Zip",      cat = "backpack", slot = "backpack", w = 3, h = 3, gridW = 5, gridH = 5, weight = 1.60, price = 3850, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_backpack_trizip.png", model = mdl("models/eft_modular/gear/backpacks/trizip.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • Вместимость: 5×5 ячеек" },
    bp_raid = { name = "Рейдовый Attack 2",   cat = "backpack", slot = "backpack", w = 3, h = 3, gridW = 5, gridH = 5, weight = 1.85, price = 4300, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_backpack_sso.png", model = mdl("models/eft_modular/gear/backpacks/attack2.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • Вместимость: 5×5 ячеек" },
    bp_beta2 = { name = "Рюкзак Beta 2",       cat = "backpack", slot = "backpack", w = 3, h = 3, gridW = 5, gridH = 5, weight = 1.50, price = 4500, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_backpack_betav2.png", model = mdl("models/eft_modular/gear/backpacks/anatactical_beta.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • Вместимость: 5×5 ячеек (лёгкий)" },
    bp_pilgrim = { name = "Рюкзак Pilgrim",      cat = "backpack", slot = "backpack", w = 3, h = 4, gridW = 5, gridH = 6, weight = 2.00, price = 5600, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_backpack_pilgrim.png", model = mdl("models/eft_modular/gear/backpacks/pilgrim.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • Вместимость: 5×6 ячеек" },
    bp_mechanism = { name = "Рюкзак Mechanism",    cat = "backpack", slot = "backpack", w = 3, h = 4, gridW = 4, gridH = 8, weight = 2.15, price = 5800, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_backpack_mech.png", model = mdl("models/eft_modular/gear/backpacks/mechanism.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • 32 яч. (5 отд.: 4×4 + 4× 2×2)" },
    bp_titan = { name = "Рейдовый 6Ш118",      cat = "backpack", slot = "backpack", w = 3, h = 4, gridW = 6, gridH = 6, weight = 2.65, price = 8600, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_backpack_6sh118.png", model = mdl("models/eft_modular/gear/backpacks/6sh118.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • Вместимость: 6×6 ячеек" },
    bp_blackjack = { name = "Blackjack 50",        cat = "backpack", slot = "backpack", w = 3, h = 4, gridW = 6, gridH = 6, weight = 2.80, price = 9400, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_backpack_blackjack.png", model = mdl("models/eft_modular/gear/backpacks/blackjack.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • Вместимость: 6×6 ячеек" },
    bp_rush100 = { name = "5.11 RUSH 100",       cat = "backpack", slot = "backpack", w = 3, h = 4, gridW = 6, gridH = 6, weight = 2.55, price = 9800, tier = 4, model = mdl("models/eft_modular/gear/backpacks/tactical_511_rush100.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • Вместимость: 6×6 ячеек", icon = "materials/zdf_extract/icons/eft/spt416_bp_rush100.png" },
    bp_terminator = { name = "F4 Terminator",       cat = "backpack", slot = "backpack", w = 4, h = 4, gridW = 5, gridH = 8, weight = 3.20, price = 12200, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_backpack_f4terminator.png", model = mdl("models/eft_modular/gear/backpacks/f4terminator.mdl", "models/props_c17/Lockers001a.mdl"), desc = "EFT • 40 яч. (3 отд.: 5×4 + 5×2 + 5×2)" },
    rig_scout = { name = "Жилет Дикого",        cat = "rig", slot = "rig", w = 2, h = 2, gridW = 4, gridH = 2, weight = 0.50, price = 490,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_rig_vestwild.png", model = mdl("models/eft_modular/gear/rigs/scav_vest.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 6 яч. (1×1, 1×2, 1×2, 1×1)" },
    rig_bankrobber = { name = "Bank Robber",         cat = "rig", slot = "rig", w = 2, h = 2, gridW = 4, gridH = 2, weight = 0.55, price = 540,  tier = 1, icon = "zdf_extract/icons/eft/cr_bankrobber.png", model = mdl("models/eft_modular/gear/rigs/bank_robber.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 8 яч. (4× 1×2)" },
    rig_ikea = { name = "Разгрузка «Идея»",    cat = "rig", slot = "rig", w = 2, h = 2, gridW = 4, gridH = 2, weight = 0.45, price = 460,  tier = 1, model = mdl("models/eft_modular/gear/rigs/ikea.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 8 яч. (4× 1×2)", icon = "materials/zdf_extract/icons/eft/spt416_rig_ikea.png" },
    rig_chicom = { name = "Лифчик Type 56",      cat = "rig", slot = "rig", w = 2, h = 2, gridW = 5, gridH = 2, weight = 0.65, price = 840,  tier = 1, model = mdl("models/eft_modular/gear/rigs/chicom.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 10 яч. (7 карманов)" },
    rig_tac = { name = "Разгрузка Triton",    cat = "rig", slot = "rig", w = 2, h = 2, gridW = 4, gridH = 4, weight = 0.85, price = 1350,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_rig_triton.png", model = mdl("models/eft_modular/gear/rigs/triton.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 16 яч. (8× 1×2)" },
    rig_tarzan = { name = "Тарзан М22",          cat = "rig", slot = "rig", w = 2, h = 2, gridW = 4, gridH = 4, weight = 0.90, price = 1400,  tier = 2, icon = "zdf_extract/icons/eft/cr_tarzan.png", model = mdl("models/eft_modular/gear/rigs/tarzan.mdl", "models/props_c17/BriefCase001a.mdl"), desc = "EFT • 14 яч. (10 карманов)" },
    rig_azimut = { name = "Азимут СС «Жук»",     cat = "rig", slot = "rig", w = 3, h = 2, gridW = 5, gridH = 4, weight = 1.25, price = 2500, tier = 2, model = mdl("models/eft_modular/gear/rigs/azimut.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • 20 яч. (10× 1×2)" },
    rig_commando = { name = "Разгрузка Commando",  cat = "rig", slot = "rig", w = 3, h = 2, gridW = 4, gridH = 4, weight = 1.30, price = 2950, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_commando.png", model = mdl("models/eft_modular/gear/rigs/commando.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • 16 яч. (8× 1×2)" },
    rig_assault = { name = "Разгрузка BlackRock", cat = "rig", slot = "rig", w = 3, h = 2, gridW = 4, gridH = 5, weight = 1.40, price = 3250, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_blackrock.png", model = mdl("models/eft_modular/gear/rigs/blackrock.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • 20 яч. (11 карм., есть 2×2)" },
    rig_d3crx = { name = "Haley D3CRX",         cat = "rig", slot = "rig", w = 3, h = 2, gridW = 4, gridH = 4, weight = 1.10, price = 3650, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_d3crx.png", model = mdl("models/eft_modular/gear/rigs/d3crx.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT • 16 яч. (10 карм., лёгкая)" },
    rig_mk3 = { name = "Velocity MK3",        cat = "rig", slot = "rig", w = 3, h = 3, gridW = 4, gridH = 5, weight = 1.85, price = 4950, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_mk3.png", model = mdl("models/eft_modular/gear/rigs/mk3.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • 20 яч. (11 карм., есть 2×1)" },
    rig_lbt1961 = { name = "LBT-1961A",           cat = "rig", slot = "rig", w = 3, h = 3, gridW = 4, gridH = 5, weight = 1.55, price = 5900, tier = 4, model = mdl("models/eft_modular/gear/rigs/lbt_1961.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • 18 яч. (8 карм., два 2×2)", icon = "materials/zdf_extract/icons/eft/spt416_rig_lbt1961.png" },
    rig_jugg = { name = "Разгрузка Alpha",     cat = "rig", slot = "rig", w = 3, h = 3, gridW = 4, gridH = 5, weight = 2.10, price = 6500, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_rig_alpha.png", model = mdl("models/eft_modular/gear/rigs/alpha.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • 20 яч. (4× 1×3 + 2×2)" },
    rig_beltab = { name = "РПС Belt-A + B",      cat = "rig", slot = "rig", w = 3, h = 3, gridW = 5, gridH = 5, weight = 2.40, price = 8200, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_rig_beltab.png", model = mdl("models/eft_modular/gear/rigs/belt_ab.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT • 25 яч. (19 карманов, макс.)" },
    arm_paca = { name = "PACA Soft Armor 2 кл.",  cat = "armor", slot = "armor", w = 2, h = 2, armor = 35,  weight = 2.6,  price = 990,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_armor_paca.png", model = mdl("models/eft_modular/gear/armor/paca.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 2 кл. • Защита: +35 брони" },
    arm_3m = { name = "Модуль-3М 2 кл.",        cat = "armor", slot = "armor", w = 2, h = 2, armor = 32,  weight = 2.4,  price = 870,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_armor_module_3m.png", model = mdl("models/eft_modular/gear/armor/module_3m.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 2 кл. • Защита: +32 брони" },
    arm_6b2 = { name = "Бронежилет 6Б2 2 кл.",   cat = "armor", slot = "armor", w = 2, h = 2, armor = 42,  weight = 3.5,  price = 1200,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_armor_6b2.png", model = mdl("models/eft_modular/gear/armor/6b2.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 2 кл. • Защита: +42 брони" },
    arm_untar = { name = "Броня UNTAR 3 кл.",      cat = "armor", slot = "armor", w = 3, h = 3, armor = 55,  weight = 4.6,  price = 2200, tier = 2, icon = "zdf_extract/icons/eft/item_equipment_armor_un.png", model = mdl("models/eft_modular/gear/armor/untar.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 3 кл. • Защита: +55 брони" },
    arm_kirasa = { name = "Кираса-Н 3 кл.",         cat = "armor", slot = "armor", w = 3, h = 3, armor = 62,  weight = 5.1,  price = 2550, tier = 2, icon = "zdf_extract/icons/eft/item_equipment_armor_kirasa.png", model = mdl("models/eft_modular/gear/armor/kirasa_n.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 3 кл. • Защита: +62 брони" },
    arm_6b23 = { name = "Бронежилет 6Б23-1 3 кл.",cat = "armor", slot = "armor", w = 3, h = 3, armor = 68,  weight = 6.2,  price = 2850, tier = 2, icon = "zdf_extract/icons/eft/item_equipment_armor_6b23_digital.png", model = mdl("models/eft_modular/gear/armor/6b23.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 3 кл. • Защита: +68 брони" },
    arm_vest = { name = "Бронежилет 6Б13 4 кл.",  cat = "armor", slot = "armor", w = 3, h = 3, armor = 78,  weight = 6.8,  price = 3450, tier = 2, icon = "zdf_extract/icons/eft/item_equipment_armor_6b13_digital.png", model = mdl("models/eft_modular/gear/armor/6b13.mdl", "models/props_c17/SuitCase_Passenger_Physics.mdl"), desc = "EFT 4 кл. • Защита: +78 брони" },
    arm_trooper = { name = "Trooper TFO 4 кл.",      cat = "armor", slot = "armor", w = 3, h = 3, armor = 85,  weight = 5.8,  price = 4600, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_armor_trooper.png", model = mdl("models/eft_modular/gear/armor/trooper_tfo.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 4 кл. • Защита: +85 брони (лёгкий)" },
    arm_tv110 = { name = "Плитник TV-110 4 кл.",   cat = "armor", slot = "armor", w = 3, h = 3, armor = 88,  weight = 6.9,  price = 5100, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_tv110.png", model = mdl("models/eft_modular/gear/armor/cr/tv110.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 4 кл. • Защита: +88 брони" },
    arm_avs = { name = "Плитник Crye AVS 4 кл.", cat = "armor", slot = "armor", w = 3, h = 3, armor = 90,  weight = 6.4,  price = 5400, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_rig_cryeavs.png", model = mdl("models/eft_modular/gear/armor/cr/crye_avs.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 4 кл. • Защита: +90 брони" },
    arm_assault = { name = "Корунд-ВМ 5 кл.",        cat = "armor", slot = "armor", w = 3, h = 3, armor = 100, weight = 8.4,  price = 6700, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_armor_korundvm.png", model = mdl("models/eft_modular/gear/armor/korund_vm.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +100 брони" },
    arm_gjel = { name = "Гжель-К 5 кл.",          cat = "armor", slot = "armor", w = 3, h = 3, armor = 104, weight = 7.6,  price = 7200, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_armor_gjel.png", model = mdl("models/eft_modular/gear/armor/gjel.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +104 брони" },
    arm_defender2 = { name = "Defender-2 5 кл.",       cat = "armor", slot = "armor", w = 3, h = 3, armor = 112, weight = 8.9,  price = 8700, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_armor_def2.png", model = mdl("models/eft_modular/gear/armor/defender2.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +112 брони" },
    arm_redut_m = { name = "Редут-М 5 кл.",          cat = "armor", slot = "armor", w = 3, h = 3, armor = 110, weight = 9.2,  price = 8400, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_armor_redut_m.png", model = mdl("models/eft_modular/gear/armor/redut_m.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +110 брони" },
    arm_tactec = { name = "Плитник TacTec 5 кл.",   cat = "armor", slot = "armor", w = 3, h = 3, armor = 106, weight = 7.2,  price = 8300, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_rig_carriertactec.png", model = mdl("models/eft_modular/gear/armor/cr/carrier_tactec.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +106 брони (лёгкий)" },
    arm_bagarii = { name = "Багарий 5 кл.",          cat = "armor", slot = "armor", w = 3, h = 3, armor = 116, weight = 9.8,  price = 9300, tier = 4, model = mdl("models/eft_modular/gear/armor/cr/bagarii.mdl", "models/props_c17/SuitCase001a.mdl"), desc = "EFT 5 кл. • Защита: +116 брони", icon = "materials/zdf_extract/icons/eft/spt416_arm_bagarii.png" },
    arm_iotv = { name = "IOTV Gen4 5 кл.",        cat = "armor", slot = "armor", w = 3, h = 4, armor = 122, weight = 10.6, price = 10100, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_armor_iotv_1.png", model = mdl("models/eft_modular/gear/armor/iotv_gen4.mdl", "models/items/item_item_crate.mdl"), desc = "EFT 5 кл. • Защита: +122 брони" },
    arm_slick = { name = "LBT-6094A Slick 6 кл.",  cat = "armor", slot = "armor", w = 3, h = 3, armor = 132, weight = 7.8,  price = 11600, tier = 4, icon = "zdf_extract/icons/eft/ar_slick.png", model = mdl("models/eft_modular/gear/armor/slick.mdl", "models/items/item_item_crate.mdl"), desc = "EFT 6 кл. • Защита: +132 брони (компактный)" },
    arm_hexgrid = { name = "5.11 Hexgrid 6 кл.",     cat = "armor", slot = "armor", w = 3, h = 3, armor = 136, weight = 8.4,  price = 12400, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_armor_custom_hexgrid.png", model = mdl("models/eft_modular/gear/armor/custom_hexgrid.mdl", "models/items/item_item_crate.mdl"), desc = "EFT 6 кл. • Защита: +136 брони" },
    arm_heavy = { name = "6Б43 Забрало-Ш 6 кл.",   cat = "armor", slot = "armor", w = 3, h = 4, armor = 148, weight = 12.2, price = 13300, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_armor_6b34.png", model = mdl("models/eft_modular/gear/armor/6b43.mdl", "models/items/item_item_crate.mdl"), desc = "EFT 6 кл. • Защита: +148 брони (тяжёлый)" },
    arm_thor = { name = "THOR Integrated 6 кл.",  cat = "armor", slot = "armor", w = 3, h = 4, armor = 152, weight = 11.4, price = 14300, tier = 4, model = mdl("models/eft_modular/gear/armor/thor_intcar.mdl", "models/items/item_item_crate.mdl"), desc = "EFT 6 кл. • Защита: +152 брони (топ)", icon = "materials/zdf_extract/icons/eft/spt416_arm_thor.png" },
    helm_ssh68 = { name = "Каска СШ-68 3 кл.",      cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 14, headProtect = 0.25, weight = 1.3, price = 550,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_helmet_ssh-68.png", model = mdl("models/eft_modular/gear/helmets/s_sh_68.mdl", "models/items/battery.mdl"), desc = "EFT 3 кл. • +14 брони • -25% урон в голову" },
    helm_untar = { name = "Каска UNTAR 3 кл.",      cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 16, headProtect = 0.27, weight = 1.3, price = 680,  tier = 1, icon = "zdf_extract/icons/eft/item_equipment_helmet_un.png", model = mdl("models/eft_modular/gear/helmets/untar.mdl", "models/items/battery.mdl"), desc = "EFT 3 кл. • +16 брони • -27% урон в голову" },
    helm_6b47 = { name = "Шлем 6Б47 Ратник 3 кл.", cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 20, headProtect = 0.32, weight = 1.2, price = 1000,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_helmet_6b47.png", model = mdl("models/eft_modular/gear/helmets/6b47_cover.mdl", "models/items/battery.mdl"), desc = "EFT 3 кл. • +20 брони • -32% урон в голову" },
    helm_kiver = { name = "Шлем Кивер-М 3 кл.",     cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 22, headProtect = 0.34, weight = 1.4, price = 1150,  tier = 2, model = mdl("models/eft_modular/gear/helmets/kiverm.mdl", "models/items/battery.mdl"), desc = "EFT 3 кл. • +22 брони • -34% урон в голову", icon = "materials/zdf_extract/icons/eft/spt416_helm_kiver.png" },
    helm_lshz = { name = "Шлем ЛШЗ 3 кл.",         cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 21, headProtect = 0.33, weight = 1.1, price = 1250,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_helmet_lshz.png", model = mdl("models/eft_modular/gear/helmets/lshz.mdl", "models/items/battery.mdl"), desc = "EFT 3 кл. • +21 брони • -33% урон в голову" },
    helm_achhc = { name = "Striker ACHHC 4 кл.",    cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 26, headProtect = 0.38, weight = 1.3, price = 1700,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_helmet_achhc_black.png", model = mdl("models/eft_modular/gear/helmets/achhc.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +26 брони • -38% урон в голову" },
    helm_ulach = { name = "Striker ULACH 4 кл.",    cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 30, headProtect = 0.42, weight = 1.4, price = 2450, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_ulach_black.png", model = mdl("models/eft_modular/gear/helmets/ulach.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +30 брони • -42% урон в голову" },
    helm_fast = { name = "Ops-Core FAST MT 4 кл.", cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 30, headProtect = 0.42, weight = 1.3, price = 2700, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_opscore_fast_black.png", model = mdl("models/eft_modular/gear/helmets/ops_core_fast_black.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +30 брони • -42% урон в голову" },
    helm_exfil = { name = "Team Wendy EXFIL 4 кл.", cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 32, headProtect = 0.44, weight = 1.3, price = 3000, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_team_wendy_exfil_black.png", model = mdl("models/eft_modular/gear/helmets/team_wendy_exfil_coyote.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +32 брони • -44% урон в голову" },
    helm_bastion = { name = "Bastion 4 кл.",          cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 34, headProtect = 0.46, weight = 1.5, price = 3250, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_diamond_age_bastion.png", model = mdl("models/eft_modular/gear/helmets/diamond_age_bastion.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +34 брони • -46% урон в голову" },
    helm_airframe = { name = "Crye AirFrame 4 кл.",    cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 32, headProtect = 0.44, weight = 1.3, price = 3100, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_crye_airframe_tan.png", model = mdl("models/eft_modular/gear/helmets/crye_airframe.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +32 брони • -44% урон в голову" },
    helm_maska = { name = "Маска-1Щ 4 кл.",         cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 38, headProtect = 0.50, weight = 3.1, price = 3700, tier = 3, icon = "zdf_extract/icons/eft/item_equipment_helmet_maska_1sh.png", model = mdl("models/eft_modular/gear/helmets/maska_1sh.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +38 брони • -50% урон в голову" },
    helm_killa = { name = "Маска-1Щ Killa 5 кл.",   cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 44, headProtect = 0.54, weight = 3.4, price = 5700, tier = 4, model = mdl("models/eft_modular/gear/helmets/maska_1sh_killa.mdl", "models/items/battery.mdl"), desc = "EFT 5 кл. • +44 брони • -54% урон в голову", icon = "materials/zdf_extract/icons/eft/spt416_helm_killa.png" },
    helm_altyn = { name = "Шлем Алтын 5 кл.",       cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 46, headProtect = 0.56, weight = 3.8, price = 6200, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_helmet_altyn.png", model = mdl("models/eft_modular/gear/helmets/altyn.mdl", "models/items/battery.mdl"), desc = "EFT 5 кл. • +46 брони • -56% урон в голову" },
    helm_ryst = { name = "Шлем Рысь-Т 5 кл.",      cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 48, headProtect = 0.58, weight = 3.9, price = 6800, tier = 4, model = mdl("models/eft_modular/gear/helmets/rys_t.mdl", "models/items/battery.mdl"), desc = "EFT 5 кл. • +48 брони • -58% урон в голову", icon = "materials/zdf_extract/icons/eft/spt416_helm_ryst.png" },
    helm_vulkan = { name = "Шлем Вулкан-5 6 кл.",    cat = "armor", traderCat = "armor", slot = "helmet", w = 2, h = 2, armor = 56, headProtect = 0.64, weight = 4.5, price = 8800, tier = 4, icon = "zdf_extract/icons/eft/item_equipment_helmet_vulkan_5.png", model = mdl("models/eft_modular/gear/helmets/vulkan_5.mdl", "models/items/battery.mdl"), desc = "EFT 6 кл. • +56 брони • -64% урон в голову" },

    -- Медицина: полный мост с Tarkov Health System (3821461534) + Tarkov Consumables (3857452012)
    -- Все старые ID сохранены для совместимости сейвов; tsuId запускает 1P/3P анимации и реальные эффекты!
    med_bandage = { name = "Бинт асептический",   cat = "med", tsuId = "med_aseptic",   w = 1, h = 1, maxStack = 4, weight = 0.04, heal = 18, price = 220,  tier = 1, icon = "materials/tarkov_inventory/items/med_aseptic.png", iconFallback = "zdf_extract/icons/eft/item_bandage_med_loot.png", model = mdl("models/tarkov_inventory/meds/aseptic.mdl", "models/healthvial.mdl"), desc = "Останавливает лёгкое кровотечение (2с)" },
    med_bandage_army = { name = "Армейский бинт",      cat = "med", tsuId = "med_army",      medMax = 2, w = 1, h = 1, maxStack = 2, weight = 0.043, heal = 28, price = 340, tier = 1, icon = "materials/tarkov_inventory/items/med_army.png", iconFallback = "zdf_extract/icons/eft/item_bandage_army_loot.png", model = mdl("models/tarkov_inventory/meds/army.mdl", "models/healthvial.mdl"), desc = "Лёгкое кровотечение • 2 исп." },
    med_esmarch = { name = "Жгут Эсмарха",        cat = "med", tsuId = "med_esmarch",   w = 1, h = 1, maxStack = 3, weight = 0.132, heal = 10, price = 320,  tier = 1, icon = "materials/tarkov_inventory/items/med_esmarch.png", model = mdl("models/tarkov_inventory/meds/esmarch.mdl", "models/healthvial.mdl"), desc = "Останавливает тяжёлое кровотечение (5с)" },
    med_cat = { name = "Жгут CAT",            cat = "med", tsuId = "med_cat",       w = 1, h = 1, maxStack = 2, weight = 0.08,  heal = 12, price = 520, tier = 2, icon = "materials/tarkov_inventory/items/med_cat.png", model = mdl("models/tarkov_inventory/meds/cat.mdl", "models/healthvial.mdl"), desc = "Быстро останавливает тяж. кровотечение (3с)" },
    med_calok = { name = "Гемостатик CALOK-B",  cat = "med", tsuId = "med_calok",     medMax = 3, w = 1, h = 1, maxStack = 1, weight = 0.043, heal = 15, price = 950, tier = 2, icon = "materials/tarkov_inventory/items/med_calok.png", model = mdl("models/tarkov_inventory/meds/calok.mdl", "models/healthvial.mdl"), desc = "Тяжёлое кровотечение • 3 исп." },
    med_immob = { name = "Шина иммобилиз.",     cat = "med", tsuId = "med_immob",     w = 1, h = 1, maxStack = 3, weight = 0.17,  heal = 5,  price = 290,  tier = 1, icon = "materials/tarkov_inventory/items/med_immob.png", model = mdl("models/tarkov_inventory/meds/immob.mdl", "models/healthvial.mdl"), desc = "Лечит перелом конечности (5с)" },
    med_alu = { name = "Шина алюминиевая",    cat = "med", tsuId = "med_alu",       medMax = 3, w = 1, h = 1, maxStack = 1, weight = 0.22,  heal = 5,  price = 750, tier = 2, icon = "materials/tarkov_inventory/items/med_alu.png", model = mdl("models/tarkov_inventory/meds/alu.mdl", "models/healthvial.mdl"), desc = "Лечит перелом • 3 исп. (3с)" },
    med_tigzresq = { name = "Шина Tigzresq",       cat = "med", tsuId = "med_tigzresq",  medMax = 7, w = 1, h = 1, maxStack = 1, weight = 0.22,  heal = 5,  price = 1450, tier = 3, icon = "materials/tarkov_inventory/items/med_tigzresq.png", model = mdl("models/tarkov_inventory/meds/tigzresq.mdl", "models/healthvial.mdl"), desc = "Лечит перелом • 7 исп. (3с)" },
    med_orange = { name = "Аптечка Car Kit",     cat = "med", tsuId = "med_carkit",    medMax = 220, w = 2, h = 1, maxStack = 1, weight = 1.00, heal = 30, price = 580, tier = 1, icon = "materials/tarkov_inventory/items/med_carkit.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_med_orange.png", model = mdl("models/tarkov_inventory/meds/carkit.mdl", "models/healthvial.mdl"), desc = "220 HP • лёгкое кровотечение (50)" },
    med_ai2 = { name = "Аптечка АИ-2",        cat = "med", tsuId = "med_ai2",       medMax = 100, w = 1, h = 1, maxStack = 1, weight = 0.135, heal = 40, price = 460, tier = 1, icon = "materials/tarkov_inventory/items/med_ai2.png", iconFallback = "zdf_extract/icons/eft/item_medkit_loot.png", model = mdl("models/tarkov_inventory/meds/ai2.mdl", "models/healthvial.mdl"), desc = "100 HP • быстрый хил части тела (2с)" },
    med_automed = { name = "Auto Medkit",         cat = "med", tsuId = "med_carkit",    medMax = 220, w = 2, h = 1, maxStack = 1, weight = 0.85, heal = 50, price = 760, tier = 2, icon = "materials/tarkov_inventory/items/med_carkit.png", iconFallback = "zdf_extract/icons/eft/item_automedkit_loot.png", model = mdl("models/tarkov_inventory/meds/carkit.mdl", "models/items/healthkit.mdl"), desc = "220 HP • лёгкое кровотечение (50)" },
    med_ifak = { name = "Армейская IFAK",      cat = "med", tsuId = "med_ifak",      medMax = 300, w = 1, h = 1, maxStack = 1, weight = 0.50, heal = 70, price = 1250, tier = 2, icon = "materials/tarkov_inventory/items/med_ifak.png", iconFallback = "zdf_extract/icons/eft/item_ifak_loot.png", model = mdl("models/tarkov_inventory/meds/ifak.mdl", "models/items/healthkit.mdl"), desc = "300 HP • лёгкая (30) и тяж. кровь (210)" },
    med_afak = { name = "Такт. аптечка AFAK",  cat = "med", tsuId = "med_afak",      medMax = 400, w = 1, h = 1, maxStack = 1, weight = 0.80, heal = 75, price = 1550, tier = 3, icon = "materials/tarkov_inventory/items/med_afak.png", model = mdl("models/tarkov_inventory/meds/afak.mdl", "models/items/healthkit.mdl"), desc = "400 HP • лёгкая (30) и тяж. кровь (170)" },
    med_salewa = { name = "Аптечка Salewa",      cat = "med", tsuId = "med_salewa",    medMax = 400, w = 1, h = 2, maxStack = 1, weight = 0.60, heal = 85, price = 1750, tier = 3, icon = "materials/tarkov_inventory/items/med_salewa.png", iconFallback = "zdf_extract/icons/eft/item_meds_salewa_loot.png", model = mdl("models/tarkov_inventory/meds/salewa.mdl", "models/items/healthkit.mdl"), desc = "400 HP • лёгкая (45) и тяж. кровь (175)" },
    med_grizzly = { name = "Меднабор Grizzly",    cat = "med", tsuId = "med_grizzly",   medMax = 1800, w = 2, h = 2, maxStack = 1, weight = 1.60, heal = 100, price = 3400, tier = 3, icon = "materials/tarkov_inventory/items/med_grizzly.png", iconFallback = "zdf_extract/icons/eft/item_grizzly_loot.png", model = mdl("models/tarkov_inventory/meds/grizzly.mdl", "models/items/healthkit.mdl"), desc = "1800 HP • лечит кровь, переломы и контузию" },
    med_army = { name = "Хир. набор CMS",      cat = "med", tsuId = "med_cms",       medMax = 3, w = 2, h = 1, maxStack = 1, weight = 0.40, heal = 55, price = 1850, tier = 2, icon = "materials/tarkov_inventory/items/med_cms.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_med_army.png", model = mdl("models/tarkov_inventory/meds/cms.mdl", "models/items/healthkit.mdl"), desc = "Хирургия (16с) • 3 исп. • восстанавливает выбитую часть" },
    med_surv12 = { name = "Хир. набор Surv12",   cat = "med", tsuId = "med_surv12",    medMax = 9, w = 3, h = 1, maxStack = 1, weight = 1.20, heal = 70, price = 4200, tier = 4, icon = "materials/tarkov_inventory/items/med_surv12.png", model = mdl("models/tarkov_inventory/meds/surv12.mdl", "models/items/healthkit.mdl"), desc = "Хирургия (20с) • 9 исп. • лечит выбитые части + перелом" },
    med_analgin = { name = "Анальгин",            cat = "med", tsuId = "med_analgin",   medMax = 4, w = 1, h = 1, maxStack = 1, weight = 0.01, heal = 18, stam = 25, water = -10, price = 320, tier = 1, icon = "materials/tarkov_inventory/items/med_analgin.png", iconFallback = "zdf_extract/icons/eft/item_analgin_loot.png", model = mdl("models/tarkov_inventory/meds/analgin.mdl", "models/healthvial.mdl"), desc = "Обезбол 95с • 4 исп. (3с)" },
    med_augmentin = { name = "Антибиотик Augmentin",cat = "med", tsuId = "med_augmentin", w = 1, h = 1, maxStack = 2, weight = 0.07, heal = 20, stam = 30, water = -8, price = 580, tier = 2, icon = "materials/tarkov_inventory/items/med_augmentin.png", model = mdl("models/tarkov_inventory/meds/augmentin.mdl", "models/healthvial.mdl"), desc = "Обезбол 155с • антибиотик (5с)" },
    med_ibuprofen = { name = "Ибупрофен",           cat = "med", tsuId = "med_ibuprofen", medMax = 8, w = 1, h = 1, maxStack = 1, weight = 0.07, heal = 30, stam = 35, water = -15, price = 1800, tier = 2, icon = "materials/tarkov_inventory/items/med_ibuprofen.png", iconFallback = "zdf_extract/icons/eft/item_ibuprofen_loot.png", model = mdl("models/tarkov_inventory/meds/ibuprofen.mdl", "models/healthvial.mdl"), desc = "Обезбол 290с • 8 исп. (5с)" },
    med_vaseline = { name = "Вазелин",             cat = "med", tsuId = "med_vaseline",  medMax = 3, w = 1, h = 1, maxStack = 1, weight = 0.016, heal = 18, stam = 35, price = 1150, tier = 2, icon = "materials/tarkov_inventory/items/med_vaseline.png", model = mdl("models/tarkov_inventory/meds/vaseline.mdl", "models/healthvial.mdl"), desc = "Бальзам-обезбол 350с • 3 исп. (6с)" },
    med_goldenstar = { name = "Бальзам «Звёздочка»", cat = "med", tsuId = "med_goldstar",  medMax = 5, w = 1, h = 1, maxStack = 1, weight = 0.016, heal = 22, stam = 50, water = -8, hunger = -4, price = 2100, tier = 2, icon = "materials/tarkov_inventory/items/med_goldstar.png", iconFallback = "zdf_extract/icons/eft/item_golden_star_balm_loot.png", model = mdl("models/tarkov_inventory/meds/goldstar.mdl", "models/healthvial.mdl"), desc = "Обезбол 370с • 5 исп. • снимает контузию" },

    -- Все 22 шприца/инъектора EFT (реальные баффы + одновременные дебаффы через TarkovHealth!)
    med_morphine = { name = "Шприц Морфин",        cat = "med", isInjector = true, tsuId = "med_morphine",  w = 1, h = 1, maxStack = 2, weight = 0.05, heal = 35, stam = 75, water = -10, hunger = -6, price = 1350, tier = 2, icon = "materials/tarkov_inventory/items/med_morphine.png", iconFallback = "zdf_extract/icons/eft/item_morphine_loot.png", model = mdl("models/tarkov_inventory/meds/morphine.mdl", "models/healthvial.mdl"), desc = "Обезбол 305с • мгновенный укол (2с)" },
    med_propital = { name = "Шприц Propital",      cat = "med", isInjector = true, tsuId = "med_propital",  w = 1, h = 1, maxStack = 2, weight = 0.05, heal = 45, stam = 60, water = -8, hunger = -6, buff = 35, price = 2200, tier = 3, icon = "materials/tarkov_inventory/items/med_propital.png", iconFallback = "zdf_extract/icons/eft/item_stimulator_propital_loot.png", model = mdl("models/tarkov_inventory/meds/propital.mdl", "models/healthvial.mdl"), desc = "Обезбол 245с • +1 HP/с 5 мин • тремор/туннель в конце" },
    med_adrenaline = { name = "Шприц Адреналин",     cat = "med", isInjector = true, tsuId = "med_adrenaline",w = 1, h = 1, maxStack = 2, weight = 0.05, heal = 20, stam = 100, water = -12, hunger = -10, buff = 40, price = 1100, tier = 3, icon = "materials/tarkov_inventory/items/med_adrenaline.png", iconFallback = "zdf_extract/icons/eft/item_stimulator_adrenaline_loot.png", model = mdl("models/tarkov_inventory/meds/adrenaline.mdl", "models/healthvial.mdl"), desc = "Обезбол 65с • +4 HP/с 15с • дебафф вода/еда через 50с" },
    med_stim = { name = "Стимулятор SJ6",      cat = "med", isInjector = true, tsuId = "med_sj6",       w = 1, h = 1, maxStack = 2, weight = 0.05, heal = 25, stam = 100, water = -14, hunger = -10, buff = 60, price = 3600, tier = 3, icon = "materials/tarkov_inventory/items/med_sj6.png", iconFallback = "zdf_extract/icons/eft/item_stimulator_sj6_loot.png", model = mdl("models/tarkov_inventory/meds/sj6.mdl", "models/healthvial.mdl"), desc = "+30 стамина, +2 реген 4 мин • тремор/туннель в конце" },
    med_hercules = { name = "Шприц M.U.L.E.",      cat = "med", isInjector = true, tsuId = "med_mule",      w = 1, h = 1, maxStack = 2, weight = 0.05, heal = 10, stam = 50, water = -15, hunger = -12, dmgTaken = 1.15, hercules = 180, price = 3400, tier = 3, icon = "materials/tarkov_inventory/items/med_mule.png", model = mdl("models/tarkov_inventory/meds/mule.mdl", "models/healthvial.mdl"), desc = "+50% лимит веса на 15 мин • -0.1 HP/с" },
    med_etg = { name = "Шприц eTG-c",         cat = "med", isInjector = true, tsuId = "med_etg",       w = 1, h = 1, maxStack = 2, weight = 0.05, price = 3900, tier = 4, icon = "materials/tarkov_inventory/items/med_etg.png", model = mdl("models/tarkov_inventory/meds/etg.mdl", "models/healthvial.mdl"), desc = "+6.5 HP/с 60с • снимает контузию • -3 еда/с после 65с" },
    med_l1 = { name = "Шприц L1",            cat = "med", isInjector = true, tsuId = "med_l1",        w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1250, tier = 3, icon = "materials/tarkov_inventory/items/med_l1.png", model = mdl("models/tarkov_inventory/meds/l1.mdl", "models/healthvial.mdl"), desc = "Обезбол 120с • +30 стамина • -0.45 еда/вода/с" },
    med_tg12 = { name = "Антидот xTG-12",      cat = "med", isInjector = true, tsuId = "med_tg12",      w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1850, tier = 3, icon = "materials/tarkov_inventory/items/med_tg12.png", model = mdl("models/tarkov_inventory/meds/tg12.mdl", "models/healthvial.mdl"), desc = "Антидот на 60с (через 6с) • -5 Здоровье" },
    med_sj1 = { name = "Шприц SJ1",           cat = "med", isInjector = true, tsuId = "med_sj1",       w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1800, tier = 3, icon = "materials/tarkov_inventory/items/med_sj1.png", model = mdl("models/tarkov_inventory/meds/sj1.mdl", "models/healthvial.mdl"), desc = "Сила/Выносл./Стресс +20 3 мин • -еда/вода после 100с" },
    med_sj9 = { name = "Шприц SJ9",           cat = "med", isInjector = true, tsuId = "med_sj9",       w = 1, h = 1, maxStack = 2, weight = 0.05, price = 2100, tier = 4, icon = "materials/tarkov_inventory/items/med_sj9.png", model = mdl("models/tarkov_inventory/meds/sj9.mdl", "models/healthvial.mdl"), desc = "Охлаждение -7°C 5 мин • тремор, боль, -0.1 HP/с" },
    med_sj12 = { name = "Шприц SJ12",          cat = "med", isInjector = true, tsuId = "med_sj12",      w = 1, h = 1, maxStack = 2, weight = 0.05, price = 2000, tier = 4, icon = "materials/tarkov_inventory/items/med_sj12.png", model = mdl("models/tarkov_inventory/meds/sj12.mdl", "models/healthvial.mdl"), desc = "Восст. еды/воды +0.05/с • Восприятие +30 10 мин" },
    med_zagustin = { name = "Шприц Zagustin",      cat = "med", isInjector = true, tsuId = "med_zagustin",  w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1550, tier = 3, icon = "materials/tarkov_inventory/items/med_zagustin.png", model = mdl("models/tarkov_inventory/meds/zagustin.mdl", "models/healthvial.mdl"), desc = "Стоп всех кровотечений 3 мин • тремор, -1.4 вода/с" },
    med_meldonin = { name = "Шприц Meldonin",      cat = "med", isInjector = true, tsuId = "med_meldonin",  w = 1, h = 1, maxStack = 2, weight = 0.05, price = 2400, tier = 4, icon = "materials/tarkov_inventory/items/med_meldonin.png", model = mdl("models/tarkov_inventory/meds/meldonin.mdl", "models/healthvial.mdl"), desc = "Сила +10, Выносл. +20 15 мин • -0.1 еда/вода/с" },
    med_obdolbos = { name = "Коктейль Obdolbos",   cat = "med", isInjector = true, tsuId = "med_obdolbos",  w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1650, tier = 4, icon = "materials/tarkov_inventory/items/med_obdolbos.png", model = mdl("models/tarkov_inventory/meds/obdolbos.mdl", "models/healthvial.mdl"), desc = "Рулетка: шанс 25% на баффы и 33% на смерть!" },
    med_obdolbos2 = { name = "Коктейль Obdolbos 2", cat = "med", isInjector = true, tsuId = "med_obdolbos2", w = 1, h = 1, maxStack = 2, weight = 0.05, price = 2600, tier = 4, icon = "materials/tarkov_inventory/items/med_obdolbos2.png", model = mdl("models/tarkov_inventory/meds/obdolbos2.mdl", "models/healthvial.mdl"), desc = "Скиллы +20, +45% вес 30 мин • -1 HP/с, -20 стамина" },
    med_p22 = { name = "Шприц P22",           cat = "med", isInjector = true, tsuId = "med_p22",       w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1200, tier = 3, icon = "materials/tarkov_inventory/items/med_p22.png", model = mdl("models/tarkov_inventory/meds/p22.mdl", "models/healthvial.mdl"), desc = "Стресс/Здор./Жизнест. +30 60с • -стамина после 65с" },
    med_pnb = { name = "Шприц PNB",           cat = "med", isInjector = true, tsuId = "med_pnb",       w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1600, tier = 4, icon = "materials/tarkov_inventory/items/med_pnb.png", model = mdl("models/tarkov_inventory/meds/pnb.mdl", "models/healthvial.mdl"), desc = "+3 HP/с и Сила +20 40с • -20 Здор./Жизн., тремор" },
    med_perfotoran = { name = "Перфторан (Гол. кровь)",cat = "med", isInjector = true, tsuId = "med_perfotoran",w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1950, tier = 4, icon = "materials/tarkov_inventory/items/med_perfotoran.png", model = mdl("models/tarkov_inventory/meds/perfotoran.mdl", "models/healthvial.mdl"), desc = "Антидот + стоп кровь +1.5 HP/с 60с • -1.1 еда/с" },
    med_trimadol = { name = "Шприц Trimadol",      cat = "med", isInjector = true, tsuId = "med_trimadol",  w = 1, h = 1, maxStack = 2, weight = 0.05, price = 4200, tier = 3, icon = "materials/tarkov_inventory/items/med_trimadol.png", model = mdl("models/tarkov_inventory/meds/trimadol.mdl", "models/healthvial.mdl"), desc = "Скиллы +10, стамина +10/+3/с 3 мин • -0.5 еда/вода/с" },
    med_tg2a2 = { name = "Шприц 2A2-(b-TG)",    cat = "med", isInjector = true, tsuId = "med_tg2a2",     w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1850, tier = 3, icon = "materials/tarkov_inventory/items/med_tg2a2.png", model = mdl("models/tarkov_inventory/meds/tg2a2.mdl", "models/healthvial.mdl"), desc = "Вниман./Воспр. +10, +15% вес 15 мин • -0.1 вода/с" },
    med_tg3b = { name = "Шприц 3-(b-TG)",      cat = "med", isInjector = true, tsuId = "med_tg3b",      w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1750, tier = 4, icon = "materials/tarkov_inventory/items/med_tg3b.png", model = mdl("models/tarkov_inventory/meds/tg3b.mdl", "models/healthvial.mdl"), desc = "Вниман./Воспр. +30, Сила +10 4 мин • тремор в конце" },
    med_ahf1m = { name = "Шприц AHF1-M",        cat = "med", isInjector = true, tsuId = "med_ahf1m",     w = 1, h = 1, maxStack = 2, weight = 0.05, price = 1300, tier = 3, icon = "materials/tarkov_inventory/items/med_ahf1m.png", model = mdl("models/tarkov_inventory/meds/ahf1m.mdl", "models/healthvial.mdl"), desc = "Стоп кровотечений 60с • -0.3 вода/с" },

    -- Еда и вода раздельно (существующие ID сохранены + tsuId/анимации/HD-иконки из 3857452012!)
    food_water = { name = "Вода (0.6л)",           cat = "food", isDrink = true, tsuId = "food_water",     medMax = 60, w = 1, h = 2, maxStack = 1, weight = 0.65, hunger = 0,  water = 60,  stam = 45, price = 160,  tier = 1, icon = "materials/tarkov_inventory/items/food_water.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_water.png", model = mdl("models/tarkov_inventory/food/water_bottle.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+60 вода • 1P/3P анимация" },
    food_energy = { name = "Энергетик Hot Rod",     cat = "food", isDrink = true, tsuId = "food_hotrod",    w = 1, h = 1, maxStack = 3, weight = 0.54, hunger = 10, water = 20,  stam = 100, buff = 25, price = 310, tier = 1, icon = "materials/tarkov_inventory/items/food_hotrod.png", model = mdl("models/tarkov_inventory/food/hotrod.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+20 вода • +10 еда • буст стамины" },
    food_bread = { name = "Багет",                 cat = "food", tsuId = "food_baguette",  w = 2, h = 1, maxStack = 2, weight = 0.25, hunger = 40, water = -18, heal = 6, price = 140, tier = 1, icon = "materials/tarkov_inventory/items/food_baguette.png", model = mdl("models/tarkov_inventory/food/food_baguette_loot.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+40 еда • -18 вода" },
    food_cracker = { name = "Галеты армейские",      cat = "food", tsuId = "food_crackers",  w = 1, h = 1, maxStack = 3, weight = 0.20, hunger = 10, water = -5,  heal = 8, price = 175, tier = 1, icon = "materials/tarkov_inventory/items/food_crackers.png", model = mdl("models/tarkov_inventory/food/galettte_pack.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+10 еда • -5 вода" },
    food_sausage = { name = "Колбаса Salty Dog",     cat = "food", tsuId = "food_sausage",   w = 2, h = 1, maxStack = 2, weight = 0.60, hunger = 50, water = -5,  heal = 10, price = 270, tier = 1, icon = "materials/tarkov_inventory/items/food_sausage.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_sausage.png", model = mdl("models/tarkov_inventory/food/food_sausage_loot.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+50 еда • -5 вода" },
    food_can = { name = "Консервы (сайра)",      cat = "food", tsuId = "food_saury",     w = 1, h = 1, maxStack = 2, weight = 0.28, hunger = 48, water = -2,  heal = 12, price = 300, tier = 1, icon = "materials/tarkov_inventory/items/food_saury.png", model = mdl("models/tarkov_inventory/food/canned_saira.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+48 еда • -2 вода" },
    food_tushonka = { name = "Тушёнка (мал.)",        cat = "food", tsuId = "food_beefstew",  w = 1, h = 1, maxStack = 2, weight = 0.34, hunger = 45, water = -5,  heal = 15, price = 340, tier = 1, icon = "materials/tarkov_inventory/items/food_beefstew.png", iconFallback = "zdf_extract/icons/eft/item_food_beefstew_loot.png", model = mdl("models/tarkov_inventory/food/canned_beefstew_2.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+45 еда • -5 вода" },
    food_sngr_can = { name = "Тушёнка (бол.)",        cat = "food", tsuId = "food_beefstew2", w = 1, h = 1, maxStack = 2, weight = 0.38, hunger = 50, water = -5,  heal = 14, price = 400, tier = 1, icon = "materials/tarkov_inventory/items/food_beefstew2.png", model = mdl("models/tarkov_inventory/food/canned_beefstew.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+50 еда • -5 вода • 1P/3P анимация" },
    food_choco = { name = "Шоколад «Алёнка»",      cat = "food", tsuId = "food_alyonka",   w = 1, h = 1, maxStack = 4, weight = 0.10, hunger = 35, water = -15, stam = 55, price = 420, tier = 1, icon = "materials/tarkov_inventory/items/food_alyonka.png", model = mdl("models/tarkov_inventory/food/alyonka.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+35 еда • -15 вода • бафф Внимания/Стресса" },
    food_povidlo = { name = "Яблочное повидло",      cat = "food", w = 1, h = 1, maxStack = 3, weight = 0.18, hunger = 22, water = 5,   stam = 40, price = 160, tier = 1, model = mdl("models/sngration/sngr_povidlo.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+22 еда • +5 вода • +40% стамина" },
    food_tea = { name = "Чай Ice Green",         cat = "food", isDrink = true, tsuId = "food_icegreen",  w = 1, h = 1, maxStack = 3, weight = 0.30, hunger = 0,  water = 15,  stam = 65, price = 130, tier = 1, icon = "materials/tarkov_inventory/items/food_icegreen.png", model = mdl("models/tarkov_inventory/food/drink_can.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+15 вода • освежающий чай" },
    food_coffee = { name = "Кофе Nescafe",          cat = "food", isDrink = true, w = 1, h = 1, maxStack = 2, weight = 0.25, hunger = 5,  water = 35,  stam = 100, price = 300, tier = 2, model = mdl("models/foodnhouseholditems/coffee_nescafe.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+35 вода • +100% стамина" },
    food_vodka = { name = "Водка «Тарковская»",    cat = "food", isDrink = true, tsuId = "food_vodka",     w = 1, h = 2, maxStack = 2, weight = 1.00, hunger = 0,  water = -50, heal = 18, price = 380, tier = 1, icon = "materials/tarkov_inventory/items/food_vodka.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_vodka.png", model = mdl("models/tarkov_inventory/food/alcohol_vodka.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "-50 вода • Стресс +5 • тремор после" },
    food_mre = { name = "Сухпаёк MRE",           cat = "food", tsuId = "food_mre",       w = 1, h = 2, maxStack = 1, weight = 0.74, hunger = 70, water = 0,   heal = 22, price = 580, tier = 2, icon = "materials/tarkov_inventory/items/food_mre.png", iconFallback = "zdf_extract/icons/eft/item_mre_loot.png", model = mdl("models/tarkov_inventory/food/mre.mdl", "models/props_junk/garbage_metalcan001a.mdl"), desc = "+70 еда • +0.1 еда/с 5 мин" },
    food_irp = { name = "Сухпаёк «Искра»",       cat = "food", tsuId = "food_iskra",     w = 1, h = 2, maxStack = 1, weight = 1.75, hunger = 80, water = 0,   heal = 30, stam = 50, price = 720, tier = 2, icon = "materials/zdf_extract/icons/eft/spt416_food_iskra.png", model = mdl("models/tarkov_inventory/food/food_iskra.mdl", "models/props_junk/garbage_metalcan001a.mdl"), desc = "+80 еда • армейский рацион" },
    food_irpb = { name = "ИРП Боевой",            cat = "food", w = 2, h = 2, maxStack = 1, weight = 1.65, hunger = 100, water = 30, heal = 40, stam = 100, price = 950, tier = 3, model = mdl("models/sngration/sngr_irpb.mdl", "models/props_junk/garbage_metalcan001a.mdl"), desc = "+100 еда • +30 вода • +40 HP" },
    food_cola = { name = "Кола TarCola",          cat = "food", isDrink = true, tsuId = "food_tarcola",   w = 1, h = 1, maxStack = 3, weight = 0.36, hunger = 5,  water = 15,  stam = 65, price = 140, tier = 1, icon = "materials/tarkov_inventory/items/food_tarcola.png", model = mdl("models/tarkov_inventory/food/drink_can_tarcola.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+15 вода • +5 еда • +0.1 еда/с" },
    food_juice = { name = "Яблочный сок",          cat = "food", isDrink = true, tsuId = "food_applejuice",medMax = 40, w = 1, h = 2, maxStack = 1, weight = 1.00, hunger = 5,  water = 25,  stam = 80, price = 260, tier = 1, icon = "materials/tarkov_inventory/items/food_applejuice.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_juice.png", model = mdl("models/tarkov_inventory/food/juice.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+25 вода • +5 еда • 40/40 порций" },
    food_milk = { name = "Молоко",                cat = "food", isDrink = true, tsuId = "food_milk",      w = 1, h = 2, maxStack = 2, weight = 1.00, hunger = 20, water = 30,  heal = 10, price = 260, tier = 1, icon = "materials/tarkov_inventory/items/food_milk.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_milk.png", model = mdl("models/tarkov_inventory/food/tetrapak_milk.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+30 вода • +20 еда • Иммунитет +1" },
    food_chips = { name = "Чипсы Lays",            cat = "food", w = 1, h = 1, maxStack = 3, weight = 0.16, hunger = 24, water = -18, price = 130, tier = 1, model = mdl("models/foodnhouseholditems/chipslays.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+24 еда • -18 вода" },
    food_doritos = { name = "Чипсы Doritos",         cat = "food", w = 1, h = 1, maxStack = 3, weight = 0.18, hunger = 28, water = -20, price = 160, tier = 1, model = mdl("models/foodnhouseholditems/chipsdoritos.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+28 еда • -20 вода" },
    food_cookies = { name = "Печенье",               cat = "food", w = 1, h = 1, maxStack = 3, weight = 0.22, hunger = 32, water = -12, price = 175, tier = 1, model = mdl("models/foodnhouseholditems/cookies.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+32 еда • -12 вода" },
    food_sandwich = { name = "Сэндвич",               cat = "food", w = 1, h = 1, maxStack = 2, weight = 0.25, hunger = 38, water = -6,  heal = 8, price = 210, tier = 1, model = mdl("models/foodnhouseholditems/sandwich.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+38 еда • -6 вода • +8 HP" },
    food_steak = { name = "Жареный стейк",         cat = "food", w = 2, h = 1, maxStack = 2, weight = 0.45, hunger = 65, water = -10, heal = 20, price = 420, tier = 2, model = mdl("models/foodnhouseholditems/steak2.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+65 еда • -10 вода • +20 HP" },
    food_peanut = { name = "Арахисовая паста",      cat = "food", w = 1, h = 1, maxStack = 2, weight = 0.40, hunger = 50, water = -18, price = 310, tier = 2, model = mdl("models/foodnhouseholditems/peanut_butter.mdl", "models/props_junk/garbage_metalcan001a.mdl"), desc = "+50 еда • -18 вода" },
    food_honey = { name = "Банка мёда",            cat = "food", w = 1, h = 1, maxStack = 2, weight = 0.45, hunger = 45, water = -6,  heal = 18, price = 400, tier = 2, model = mdl("models/foodnhouseholditems/honey_jar.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "+45 еда • -6 вода • +18 HP" },
    food_pickles = { name = "Солёные огурцы",        cat = "food", w = 1, h = 2, maxStack = 2, weight = 0.65, hunger = 40, water = 12,  stam = 30, price = 260, tier = 1, model = mdl("models/foodnhouseholditems/picklejar.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "+40 еда • +12 вода (рассол)" , icon = "materials/zdf_extract/icons/eft/spt416_food_pickles.png" },
    food_beer = { name = "Пиво Pevko Light",      cat = "food", isDrink = true, tsuId = "food_beer",      w = 1, h = 2, maxStack = 2, weight = 0.85, hunger = 10, water = 40,  heal = 10, price = 220, tier = 1, icon = "materials/tarkov_inventory/items/food_beer.png", iconFallback = "materials/zdf_extract/icons/eft/spt416_food_beer.png", model = mdl("models/tarkov_inventory/food/drink_beer.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "+40 вода • +10 еда • Стресс +1" },

    -- Полный набор остальных EFT продуктов и напитков (Tarkov Consumables 3857452012)
    eft_food_gigabeef = { name = "Банка GigaBeef",       cat = "food", traderCat = "food", tsuId = "food_gigabeef",   w = 2, h = 2, maxStack = 1, weight = 1.45, hunger = 100, water = -50, price = 680, tier = 3, icon = "materials/tarkov_inventory/items/food_gigabeef.png",   model = mdl("models/tarkov_inventory/food/food_gigabeef_loot.mdl", "models/props_junk/garbage_metalcan001a.mdl"), desc = "+100 еда • -50 вода" },
    eft_food_emelya = { name = "Сухарики «Емеля»",     cat = "food", traderCat = "food", tsuId = "food_emelya",     w = 1, h = 1, maxStack = 3, weight = 0.04, hunger = 10,  water = -10, price = 95,  tier = 1, icon = "materials/tarkov_inventory/items/food_emelya.png",     model = mdl("models/tarkov_inventory/food/snacks_emelya.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+10 еда • -10 вода • сушит" },
    eft_food_croutons = { name = "Ржаные сухарики",      cat = "food", traderCat = "food", tsuId = "food_croutons",   w = 1, h = 1, maxStack = 3, weight = 0.04, hunger = 20,  water = -10, price = 120,  tier = 1, icon = "materials/tarkov_inventory/items/food_croutons.png",   model = mdl("models/tarkov_inventory/food/snacks_borodynsky.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+20 еда • -10 вода • сушит" },
    eft_food_slickers = { name = "Батончик Slickers",    cat = "food", traderCat = "food", tsuId = "food_slickers",   w = 1, h = 1, maxStack = 4, weight = 0.048,hunger = 30,  water = -15, price = 210,  tier = 1, icon = "materials/tarkov_inventory/items/food_slickers.png",   model = mdl("models/tarkov_inventory/food/slickers.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+30 еда • -15 вода • +1 баффы" },
    eft_food_oatflakes = { name = "Овсяные хлопья",       cat = "food", traderCat = "food", tsuId = "food_oatflakes",  medMax = 40, w = 1, h = 2, maxStack = 1, weight = 0.40, hunger = 40, water = -13, price = 185, tier = 1, icon = "materials/tarkov_inventory/items/food_oatflakes.png", model = mdl("models/tarkov_inventory/food/oatmeal.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+40 еда • -13 вода • 40/40" },
    eft_food_sugar = { name = "Пачка сахара",         cat = "food", traderCat = "food", tsuId = "food_sugar",      medMax = 70, w = 1, h = 1, maxStack = 1, weight = 0.50, hunger = 70, water = -45, price = 950, tier = 2, icon = "materials/tarkov_inventory/items/food_sugar.png", model = mdl("models/tarkov_inventory/food/sugar.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+70 еда • -45 вода • 70/70" },
    eft_food_condmilk = { name = "Сгущёнка",             cat = "food", traderCat = "food", tsuId = "food_condmilk",   w = 1, h = 1, maxStack = 2, weight = 0.44, hunger = 75,  water = -65, price = 460, tier = 2, icon = "materials/tarkov_inventory/items/food_condmilk.png",   model = mdl("models/tarkov_inventory/food/canned_condensed_milk.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+75 еда • -65 вода • +3 скиллы" },
    eft_food_mayo = { name = "Майонез DevilDog",     cat = "food", traderCat = "food", tsuId = "food_mayo",       medMax = 100, w = 1, h = 1, maxStack = 1, weight = 0.85, hunger = 100, water = -99, price = 380, tier = 2, icon = "materials/tarkov_inventory/items/food_mayo.png", model = mdl("models/tarkov_inventory/food/food_mayo.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "+100 еда • -99 вода • 100/100" },
    eft_food_herring = { name = "Сельдь консерв.",      cat = "food", traderCat = "food", tsuId = "food_herring",    w = 1, h = 1, maxStack = 2, weight = 0.28, hunger = 47,  water = -3,  price = 280, tier = 1, icon = "materials/tarkov_inventory/items/food_herring.png",    model = mdl("models/tarkov_inventory/food/canned_herring.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+47 еда • -3 вода" },
    eft_food_humpback = { name = "Горбуша консерв.",     cat = "food", traderCat = "food", tsuId = "food_humpback",   w = 1, h = 1, maxStack = 2, weight = 0.28, hunger = 50,  water = -5,  price = 310, tier = 1, icon = "materials/tarkov_inventory/items/food_humpback.png",   model = mdl("models/tarkov_inventory/food/canned_humpback.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+50 еда • -5 вода" },
    eft_food_sprats = { name = "Шпроты",               cat = "food", traderCat = "food", tsuId = "food_sprats",     w = 1, h = 1, maxStack = 2, weight = 0.28, hunger = 55,  water = -5,  price = 320, tier = 1, icon = "materials/tarkov_inventory/items/food_sprats.png",     model = mdl("models/tarkov_inventory/food/food_sprats.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+55 еда • -5 вода" },
    eft_food_peas = { name = "Зелёный горошек",      cat = "food", traderCat = "food", tsuId = "food_peas",       w = 1, h = 1, maxStack = 2, weight = 0.46, hunger = 35,  water = 5,   price = 230,  tier = 1, icon = "materials/tarkov_inventory/items/food_peas.png",       model = mdl("models/tarkov_inventory/food/canned_peas.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+35 еда • +5 вода" },
    eft_food_tarker = { name = "Вяленое мясо Tarker",  cat = "food", traderCat = "food", tsuId = "food_tarker",     w = 1, h = 1, maxStack = 2, weight = 0.28, hunger = 55,  water = -5,  price = 340, tier = 1, icon = "materials/tarkov_inventory/items/food_tarker.png",     model = mdl("models/tarkov_inventory/food/food_snacker_beef.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+55 еда • -5 вода" },
    eft_food_noodles = { name = "Лапша быстрого приг.", cat = "food", traderCat = "food", tsuId = "food_noodles",    w = 1, h = 1, maxStack = 3, weight = 0.09, hunger = 25,  water = -10, price = 130,  tier = 1, icon = "materials/tarkov_inventory/items/food_noodles.png",    model = mdl("models/tarkov_inventory/food/food_ranton_loot.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+25 еда • -10 вода" },
    eft_food_squash = { name = "Кабачковая икра",      cat = "food", traderCat = "food", tsuId = "food_squash",     w = 1, h = 1, maxStack = 2, weight = 0.43, hunger = 40,  water = 0,   price = 220,  tier = 1, icon = "materials/tarkov_inventory/items/food_squash.png",     model = mdl("models/tarkov_inventory/food/canned_marrow_puree.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+40 еда" },
    eft_food_duckpate = { name = "Утиный паштет",        cat = "food", traderCat = "food", tsuId = "food_duckpate",   w = 1, h = 1, maxStack = 2, weight = 0.34, hunger = 50,  water = 5,   price = 360, tier = 2, icon = "materials/tarkov_inventory/items/food_duckpate.png",   model = mdl("models/tarkov_inventory/food/food_pate_duck.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+50 еда • +5 вода" },
    eft_food_olivier = { name = "Салат Оливье",         cat = "food", traderCat = "food", tsuId = "food_olivier",    w = 1, h = 1, maxStack = 1, weight = 0.30, hunger = 100, water = -10, price = 540, tier = 2, icon = "materials/tarkov_inventory/items/food_olivier.png",    model = mdl("models/tarkov_inventory/food/barter_other_salad_box_1st_person_olivier.mdl", "models/props_junk/garbage_takeoutcarton001a.mdl"), desc = "+100 еда • -10 вода" },
    eft_food_ratcola = { name = "Газировка RatCola",    cat = "food", traderCat = "food", isDrink = true, tsuId = "food_ratcola",    w = 1, h = 1, maxStack = 3, weight = 0.36, hunger = 20,  water = 20,  price = 175,  tier = 1, icon = "materials/tarkov_inventory/items/food_ratcola.png",    model = mdl("models/tarkov_inventory/food/drink_can_ratcola.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+20 вода • +20 еда • +0.1 еда/с" },
    eft_food_maxenergy = { name = "Энергетик Max Energy", cat = "food", traderCat = "food", isDrink = true, tsuId = "food_maxenergy",  w = 1, h = 1, maxStack = 3, weight = 0.36, hunger = 12,  water = 20,  price = 280, tier = 2, icon = "materials/tarkov_inventory/items/food_maxenergy.png",  model = mdl("models/tarkov_inventory/food/drink_can_maxenergy.mdl", "models/props_junk/PopCan01a.mdl"), desc = "+20 вода • +12 еда • Выносл. +1" },
    eft_food_vita = { name = "Сок Vita",             cat = "food", traderCat = "food", isDrink = true, tsuId = "food_vita",       medMax = 40, w = 1, h = 2, maxStack = 1, weight = 1.00, hunger = 8,   water = 28,  price = 240,  tier = 1, icon = "materials/tarkov_inventory/items/food_vita.png",       model = mdl("models/tarkov_inventory/food/juice_vita.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+28 вода • +8 еда • 40/40" },
    eft_food_grand = { name = "Сок Grand",            cat = "food", traderCat = "food", isDrink = true, tsuId = "food_grand",      medMax = 40, w = 1, h = 2, maxStack = 1, weight = 1.00, hunger = 6,   water = 30,  price = 260,  tier = 1, icon = "materials/tarkov_inventory/items/food_grand.png",      model = mdl("models/tarkov_inventory/food/juice_grand.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+30 вода • +6 еда • 40/40" },
    eft_food_pineapple = { name = "Ананасовый сок",       cat = "food", traderCat = "food", isDrink = true, tsuId = "food_pineapple",  w = 1, h = 2, maxStack = 2, weight = 1.00, hunger = 8,   water = 30,  price = 280, tier = 2, icon = "materials/tarkov_inventory/items/food_pineapple.png",  model = mdl("models/tarkov_inventory/food/tetrapak.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+30 вода • +8 еда • +0.2 еда/с" },
    eft_food_waterration = { name = "Рацион воды (EWR)",    cat = "food", traderCat = "food", isDrink = true, tsuId = "food_waterration",w = 1, h = 1, maxStack = 3, weight = 0.13, hunger = 5,   water = 50,  price = 340,  tier = 1, icon = "materials/tarkov_inventory/items/food_waterration.png",model = mdl("models/tarkov_inventory/food/drink_waterration.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+50 вода • компактный пакет" },
    eft_food_kvass = { name = "Квас «Ядрёный»",       cat = "food", traderCat = "food", isDrink = true, tsuId = "food_kvass",      medMax = 60, w = 1, h = 2, maxStack = 1, weight = 0.62, hunger = 15,  water = 65,  price = 280, tier = 1, icon = "materials/tarkov_inventory/items/food_kvass.png",      model = mdl("models/tarkov_inventory/food/drink_kvas.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+65 вода • +15 еда • 60/60" },
    eft_food_aquamari = { name = "Бутылка Aquamari",     cat = "food", traderCat = "food", isDrink = true, tsuId = "food_aquamari",   medMax = 60, w = 1, h = 2, maxStack = 1, weight = 0.60, hunger = 20,  water = 100, price = 750, tier = 2, icon = "materials/tarkov_inventory/items/food_aquamari.png",   model = mdl("models/tarkov_inventory/food/filterbottle.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+100 вода • +20 еда • 60/60" },
    eft_food_ymxc = { name = "Бутылка YMXC",         cat = "food", traderCat = "food", isDrink = true, tsuId = "food_ymxc",       medMax = 60, w = 1, h = 2, maxStack = 1, weight = 0.75, hunger = 100, water = 30,  price = 580, tier = 3, icon = "materials/tarkov_inventory/items/food_ymxc.png",       model = mdl("models/tarkov_inventory/food/filterbottle_ymxc.mdl", "models/props_junk/garbage_plasticbottle003a.mdl"), desc = "+100 еда • +30 вода • 60/60" },
    eft_food_purewater = { name = "Канистра чистой воды", cat = "food", traderCat = "food", isDrink = true, tsuId = "food_purewater",  w = 2, h = 2, maxStack = 1, weight = 3.30, hunger = 25,  water = 100, price = 1650, tier = 4, icon = "materials/entities/ti_med_food_purewater.png", model = mdl("models/tarkov_inventory/food/food_purewater.mdl", "models/props_junk/metalgascan.mdl"), desc = "+100 вода • все скиллы +1 на 10 мин" },
    eft_food_whiskey = { name = "Виски Dan Jackiel",    cat = "food", traderCat = "food", isDrink = true, tsuId = "food_whiskey",    w = 1, h = 2, maxStack = 1, weight = 1.40, hunger = 10,  water = -35, price = 720, tier = 3, icon = "materials/tarkov_inventory/items/food_whiskey.png",    model = mdl("models/tarkov_inventory/food/alcohol_whiskey.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "-35 вода • Стресс +2 • тремор" },
    eft_food_moonshine = { name = "Самогон (Moonshine)",  cat = "food", traderCat = "food", isDrink = true, tsuId = "food_moonshine",  w = 1, h = 2, maxStack = 1, weight = 1.20, hunger = 20,  water = -10, price = 2200, tier = 4, icon = "materials/tarkov_inventory/items/food_moonshine.png",  model = mdl("models/tarkov_inventory/food/alcohol_moonshine.mdl", "models/props_junk/GlassBottle01a.mdl"), desc = "-10 вода • +20 еда • Стресс +3 • тремор" },

    -- Реальные калибры (чистые HL2 модели + 7 оригинальных 3D-коробок с текстурами VTF и PNG-иконками)
    ammo_9x19     = { name = "Патроны 9×19 мм",       cat = "ammo", caliber = "9×19",     w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.012, ammoType = "Pistol",   price = 2.6, tier = 1, roundIcon = "zdf_extract/icons/round_9x19.png", roundMesh = "round_9x19", icon = "zdf_extract/icons/ammo_9x19.png", model = mdl("models/zdf_extract/loot/ammo_9x19.mdl", "models/items/boxsrounds.mdl"), desc = "Калибр 9×19 • Glock, MP5, P226, M9, UZI, MP9" },
    ammo_9x18     = { name = "Патроны 9×18 ПМ",       cat = "ammo", caliber = "9×18",     w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.010, ammoType = "SMG1",     price = 2.2, tier = 1, roundIcon = "zdf_extract/icons/round_9x18.png", roundMesh = "round_9x18", icon = "zdf_extract/icons/ammo_9x18.png", model = mdl("models/zdf_extract/loot/ammo_9x18.mdl", "models/items/boxmrounds.mdl"), desc = "Калибр 9×18 • ПМ, Кедр, Бизон, Sykov" },
    ammo_45acp    = { name = "Патроны .45 ACP",       cat = "ammo", caliber = ".45 ACP",  w = 1, h = 1, maxStack = 100, packAmt = 30, weight = 0.016, ammoType = "Pistol",   price = 3.4, tier = 1, roundIcon = "zdf_extract/icons/round_45acp.png", roundMesh = "round_45acp", icon = "zdf_extract/icons/ammo_45acp.png", model = mdl("models/zdf_extract/loot/ammo_45acp.mdl", "models/items/boxsrounds.mdl"), desc = "Калибр .45 ACP • USP, M1911, UMP45, MAC-10, Vector" },
    ammo_57x28    = { name = "Патроны 5.7×28 мм",     cat = "ammo", caliber = "5.7×28",   w = 1, h = 1, maxStack = 120, packAmt = 50, weight = 0.009, ammoType = "SMG1",     price = 3.8, tier = 2, roundIcon = "zdf_extract/icons/round_57x28.png", roundMesh = "round_57x28", icon = "zdf_extract/icons/ammo_57x28.png", model = mdl("models/zdf_extract/loot/ammo_57x28.mdl", "models/items/boxmrounds.mdl"), desc = "Калибр 5.7×28 • P90, Five-SeveN" },
    ammo_46x30    = { name = "Патроны 4.6×30 мм",     cat = "ammo", caliber = "4.6×30",   w = 1, h = 1, maxStack = 120, packAmt = 40, weight = 0.009, ammoType = "SMG1",     price = 4.0, tier = 2, roundIcon = "zdf_extract/icons/round_46x30.png", roundMesh = "round_46x30", icon = "zdf_extract/icons/ammo_46x30.png", model = mdl("models/zdf_extract/loot/ammo_46x30.mdl", "models/items/boxmrounds.mdl"), desc = "Калибр 4.6×30 • HK MP7" },
    ammo_545x39   = { name = "Патроны 5.45×39 мм",    cat = "ammo", caliber = "5.45×39",  w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.016, ammoType = "AR2",      price = 4.8, tier = 2, roundIcon = "zdf_extract/icons/round_545x39.png", roundMesh = "round_545x39", icon = "zdf_extract/icons/ammo_545x39.png", model = mdl("models/zdf_extract/loot/ammo_545x39.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр 5.45×39 • АК-74, АКС-74У, АК-12, РПК-16" },
    ammo_556x45   = { name = "Патроны 5.56×45 NATO",  cat = "ammo", caliber = "5.56×45",  w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.018, ammoType = "AR2",      price = 5.4, tier = 2, roundIcon = "zdf_extract/icons/round_556x45.png", roundMesh = "round_556x45", icon = "zdf_extract/icons/ammo_556x45.png", model = mdl("models/zdf_extract/loot/ammo_556x45.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр 5.56×45 • M4A1, M16, HK416, AUG, SCAR-L, G36" },
    ammo_300blk   = { name = "Патроны .300 BLK",      cat = "ammo", caliber = ".300 BLK", w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.019, ammoType = "AR2",      price = 6.6, tier = 3, roundIcon = "zdf_extract/icons/round_300blk.png", roundMesh = "round_300blk", icon = "zdf_extract/icons/ammo_300blk.png", model = mdl("models/zdf_extract/loot/ammo_300blk.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр .300 Blackout • MCX .300 BLK, Velociraptor" },
    ammo_366tkm   = { name = "Патроны .366 TKM",      cat = "ammo", caliber = ".366 TKM", w = 1, h = 1, maxStack = 80,  packAmt = 20, weight = 0.025, ammoType = "AR2",      price = 5.8, tier = 2, roundIcon = "zdf_extract/icons/round_366tkm.png", roundMesh = "round_366tkm", icon = "zdf_extract/icons/ammo_366tkm.png", model = mdl("models/zdf_extract/loot/ammo_366tkm.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр .366 TKM • ВПО-209, ВПО-215 «Горностай»" },
    ammo_762x39   = { name = "Патроны 7.62×39 мм",    cat = "ammo", caliber = "7.62×39",  w = 1, h = 1, maxStack = 90,  packAmt = 30, weight = 0.022, ammoType = "AR2",      price = 6.2, tier = 2, roundIcon = "zdf_extract/icons/round_762x39.png", roundMesh = "round_762x39", icon = "zdf_extract/icons/ammo_762x39.png", model = mdl("models/zdf_extract/loot/ammo_762x39.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр 7.62×39 • АКМ, АК-103, СКС, РПД, Mutant" },
    ammo_68x51    = { name = "Патроны 6.8×51 мм",     cat = "ammo", caliber = "6.8×51",   w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.030, ammoType = "AR2",      price = 12.5, tier = 4, roundIcon = "zdf_extract/icons/round_68x51.png", roundMesh = "round_68x51", icon = "zdf_extract/icons/ammo_68x51.png",  model = mdl("models/zdf_extract/loot/ammo_68x51.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр 6.8×51 Hybrid • SIG MCX-SPEAR 6.8" },
    ammo_762x51   = { name = "Патроны 7.62×51 NATO",  cat = "ammo", caliber = "7.62×51",  w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.032, ammoType = "AR2",      price = 9.5, tier = 3, roundIcon = "zdf_extract/icons/round_762x51.png", roundMesh = "round_762x51", icon = "zdf_extract/icons/ammo_762x51.png", model = mdl("models/zdf_extract/loot/ammo_762x51.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр 7.62×51 (.308) • FAL, M1A, SR-25, SCAR-H, M700" },
    ammo_762x54r  = { name = "Патроны 7.62×54R",      cat = "ammo", caliber = "7.62×54R", w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.034, ammoType = "XBowBolt", price = 11,  tier = 3, roundIcon = "zdf_extract/icons/round_762x54r.png", roundMesh = "round_762x54r", icon = "zdf_extract/icons/ammo_762x54r.png", model = mdl("models/zdf_extract/loot/ammo_762x54r.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр 7.62×54R • Мосинка, СВД, СВ-98, ПКМ" },
    ammo_9x39     = { name = "Патроны 9×39 мм",       cat = "ammo", caliber = "9×39",     w = 1, h = 1, maxStack = 90,  packAmt = 30, weight = 0.026, ammoType = "AR2",      price = 8.5, tier = 3, roundIcon = "zdf_extract/icons/round_9x39.png", roundMesh = "round_9x39", icon = "zdf_extract/icons/ammo_9x39.png", model = mdl("models/zdf_extract/loot/ammo_9x39.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр 9×39 • ВСС, АС «Вал», СР-3М, 9А-91" },
    ammo_127x55   = { name = "Патроны 12.7×55 мм",    cat = "ammo", caliber = "12.7×55",  w = 1, h = 1, maxStack = 45,  packAmt = 15, weight = 0.048, ammoType = "AR2",      price = 14.5, tier = 4, roundIcon = "zdf_extract/icons/round_127x55.png", roundMesh = "round_127x55", icon = "zdf_extract/icons/ammo_127x55.png", model = mdl("models/zdf_extract/loot/ammo_127x55.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр 12.7×55 СЦ-130 • АШ-12, РШ-12" },
    ammo_12x70    = { name = "Картечь 12×70",         cat = "ammo", caliber = "12×70",    w = 1, h = 1, maxStack = 48,  packAmt = 16, weight = 0.036, ammoType = "Buckshot", price = 8.5, tier = 2, roundIcon = "zdf_extract/icons/round_12x70.png", roundMesh = "round_12x70", icon = "zdf_extract/icons/ammo_12x70.png", model = mdl("models/zdf_extract/loot/ammo_12x70.mdl", "models/items/boxbuckshot.mdl"), desc = "Калибр 12×70 • Все дробовики (трубчатые жми [R], магазинные набивай)" },
    ammo_50ae     = { name = "Патроны .50 AE",        cat = "ammo", caliber = ".50 AE",   w = 1, h = 1, maxStack = 49,  packAmt = 14, weight = 0.028, ammoType = "357",      price = 9.0, tier = 2, roundIcon = "zdf_extract/icons/round_50ae.png", roundMesh = "round_50ae", icon = "zdf_extract/icons/ammo_50ae.png", model = mdl("models/zdf_extract/loot/ammo_50ae.mdl", "models/items/357ammo.mdl"), desc = "Калибр .50 AE • Desert Eagle" },
    ammo_338lm    = { name = "Патроны .338 LM",       cat = "ammo", caliber = ".338 LM",  w = 1, h = 1, maxStack = 30,  packAmt = 10, weight = 0.055, ammoType = "XBowBolt", price = 24,  tier = 4, roundIcon = "zdf_extract/icons/round_338lm.png", roundMesh = "round_338lm", icon = "zdf_extract/icons/ammo_338lm.png", model = mdl("models/zdf_extract/loot/ammo_338lm.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр .338 Lapua Magnum • AWP, Mjölnir, AXMC, TRG M10" },
    ammo_50bmg    = { name = "Патроны .50 BMG",       cat = "ammo", caliber = ".50 BMG",  w = 1, h = 1, maxStack = 30,  packAmt = 10, weight = 0.110, ammoType = "XBowBolt", price = 32,  tier = 4, roundIcon = "zdf_extract/icons/round_50bmg.png", roundMesh = "round_50bmg", icon = "zdf_extract/icons/ammo_50bmg.png",  model = mdl("models/zdf_extract/loot/ammo_50bmg.mdl", "models/items/crossbowrounds.mdl"), desc = "Калибр .50 BMG (12.7×99) • AK-50, AX-50, Barrett" },
    ammo_357      = { name = "Патроны .357 Mag",      cat = "ammo", caliber = ".357",     w = 1, h = 1, maxStack = 54,  packAmt = 18, weight = 0.022, ammoType = "357",      price = 7,   tier = 2, roundIcon = "zdf_extract/icons/round_357.png", roundMesh = "round_357", icon = "zdf_extract/icons/ammo_357.png", model = mdl("models/zdf_extract/loot/ammo_357.mdl", "models/items/357ammo.mdl"), desc = "Калибр .357 • Револьверы" },
    ammo_762x25   = { name = "Патроны 7.62×25 мм ТТ", cat = "ammo", caliber = "7.62×25",  w = 1, h = 1, maxStack = 140, packAmt = 35, weight = 0.011, ammoType = "Pistol",   price = 2.8, tier = 1, roundIcon = "zdf_extract/icons/round_762x25.png", roundMesh = "round_762x25", icon = "zdf_extract/icons/ammo_762x25.png", model = mdl("models/zdf_extract/loot/ammo_762x25.mdl", "models/items/boxsrounds.mdl"), desc = "Калибр 7.62×25 ТТ • ТТ-33, ППШ-41" },
    ammo_9x21     = { name = "Патроны 9×21 мм Гюрза", cat = "ammo", caliber = "9×21",     w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.013, ammoType = "SMG1",     price = 5.2, tier = 2, roundIcon = "zdf_extract/icons/round_9x21.png", roundMesh = "round_9x21", icon = "zdf_extract/icons/ammo_9x21.png",   model = mdl("models/zdf_extract/loot/ammo_9x21.mdl",   "models/items/boxmrounds.mdl"), desc = "Калибр 9×21 Гюрза • СР-1МП, СР-2М «Вереск»" },
    ammo_58x42    = { name = "Патроны 5.8×42 мм",     cat = "ammo", caliber = "5.8×42",   w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.014, ammoType = "AR2",      price = 6.4, tier = 3, roundIcon = "zdf_extract/icons/round_58x42.png", roundMesh = "round_58x42", icon = "zdf_extract/icons/ammo_58x42.png",  model = mdl("models/zdf_extract/loot/ammo_58x42.mdl",  "models/items/combine_rifle_cartridge01.mdl"), desc = "Калибр 5.8×42 DBP10 • QBZ-191" },
    ammo_308me    = { name = "Патроны .308 ME",       cat = "ammo", caliber = ".308 ME",  w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.029, ammoType = "AR2",      price = 10.5, tier = 3, roundIcon = "zdf_extract/icons/round_308me.png", roundMesh = "round_308me", icon = "zdf_extract/icons/ammo_308me.png", model = mdl("models/zdf_extract/loot/ammo_308me.mdl",  "models/items/crossbowrounds.mdl"), desc = "Калибр .308 Marlin Express • Marlin MXLR" },
    ammo_93x64    = { name = "Патроны 9.3×64 мм",     cat = "ammo", caliber = "9.3×64",   w = 1, h = 1, maxStack = 40,  packAmt = 10, weight = 0.046, ammoType = "XBowBolt", price = 18.0, tier = 4, roundIcon = "zdf_extract/icons/round_93x64.png", roundMesh = "round_93x64", icon = "zdf_extract/icons/ammo_93x64.png", model = mdl("models/zdf_extract/loot/ammo_93x64.mdl",  "models/items/crossbowrounds.mdl"), desc = "Калибр 9.3×64 7Н33 • ТКПД (СВДК)" },
    ammo_20x70    = { name = "Патроны 20×70 мм",      cat = "ammo", caliber = "20×70",    w = 1, h = 1, maxStack = 48,  packAmt = 16, weight = 0.028, ammoType = "Buckshot", price = 6.0, tier = 1, roundIcon = "zdf_extract/icons/round_20x70.png", roundMesh = "round_20x70", icon = "zdf_extract/icons/ammo_20x70.png",  model = mdl("models/zdf_extract/loot/ammo_20x70.mdl",  "models/items/boxbuckshot.mdl"), desc = "Калибр 20×70 • ТОЗ-106 (жёлтые гильзы 20к)" },
    ammo_23x75    = { name = "Патроны 23×75 мм",      cat = "ammo", caliber = "23×75",    w = 1, h = 1, maxStack = 24,  packAmt = 8,  weight = 0.068, ammoType = "Buckshot", price = 22.0, tier = 4, roundIcon = "zdf_extract/icons/round_23x75.png", roundMesh = "round_23x75", icon = "zdf_extract/icons/ammo_23x75.png", model = mdl("models/zdf_extract/loot/ammo_23x75.mdl",  "models/items/boxbuckshot.mdl"), desc = "Калибр 23×75R Шрапнель-10 • КС-23М" },
    ammo_40x46    = { name = "Выстрелы 40×46 мм HE",  cat = "ammo", caliber = "40×46",    w = 1, h = 1, maxStack = 18,  packAmt = 6,  weight = 0.230, ammoType = "SMG1_Grenade", price = 95.0, tier = 4, roundIcon = "zdf_extract/icons/round_40x46.png", roundMesh = "round_40x46", icon = "zdf_extract/icons/ammo_40x46.png", model = mdl("models/zdf_extract/loot/ammo_40x46.mdl", "models/items/boxbuckshot.mdl"), desc = "Калибр 40×46 HE • M32A1, FN40GL" },

    -- Новые отдельные калибры (закрытые коробки)
    ammo_357sig   = { name = "Патроны .357 SIG",      cat = "ammo", caliber = ".357 SIG",  w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.015, ammoType = "Pistol",   price = 4.6,  tier = 2, roundIcon = "zdf_extract/icons/round_357sig.png", roundMesh = "round_357sig", icon = "zdf_extract/icons/ammo_357sig.png", model = mdl("models/zdf_extract/loot/ammo_357sig.mdl", "models/items/boxsrounds.mdl"), desc = "Калибр .357 SIG • P226/Glock .357 SIG" },
    ammo_10mm     = { name = "Патроны 10mm Auto",     cat = "ammo", caliber = "10mm Auto", w = 1, h = 1, maxStack = 120, packAmt = 30, weight = 0.018, ammoType = "Pistol",   price = 5.4,  tier = 2, roundIcon = "zdf_extract/icons/round_10mm.png", roundMesh = "round_10mm", icon = "zdf_extract/icons/ammo_10mm.png",   model = mdl("models/zdf_extract/loot/ammo_10mm.mdl",   "models/items/boxsrounds.mdl"), desc = "Калибр 10mm Auto • Glock 20, MP5/10" },
    ammo_22lr     = { name = "Патроны .22 LR",        cat = "ammo", caliber = ".22 LR",    w = 1, h = 1, maxStack = 150, packAmt = 50, weight = 0.004, ammoType = "Pistol",   price = 1.1,  tier = 1, roundIcon = "zdf_extract/icons/round_22lr.png", roundMesh = "round_22lr", icon = "zdf_extract/icons/ammo_22lr.png",   model = mdl("models/zdf_extract/loot/ammo_22lr.mdl",   "models/items/boxsrounds.mdl"), desc = "Калибр .22 LR • Мелкокалиберные винтовки/пистолеты" },
    ammo_3006     = { name = "Патроны .30-06 Sprg",   cat = "ammo", caliber = ".30-06",    w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.036, ammoType = "XBowBolt", price = 12.0, tier = 3, roundIcon = "zdf_extract/icons/round_3006.png", roundMesh = "round_3006", icon = "zdf_extract/icons/ammo_3006.png",   model = mdl("models/zdf_extract/loot/ammo_3006.mdl",   "models/items/crossbowrounds.mdl"), desc = "Калибр .30-06 Springfield • M1 Garand, BAR" },
    ammo_4570     = { name = "Патроны .45-70 Gov",    cat = "ammo", caliber = ".45-70",    w = 1, h = 1, maxStack = 60,  packAmt = 20, weight = 0.042, ammoType = "357",      price = 13.5, tier = 3, roundIcon = "zdf_extract/icons/round_4570.png", roundMesh = "round_4570", icon = "zdf_extract/icons/ammo_4570.png",   model = mdl("models/zdf_extract/loot/ammo_4570.mdl",   "models/items/357ammo.mdl"), desc = "Калибр .45-70 Government • Рычажные винтовки Marlin" },

    -- Закрытые увеличенные пачки 60 патр. (1×1, выгоднее на ~5%)
    ammo_9x19_60  = { name = "Пачка 9×19 мм (60 шт.)", cat = "ammo", caliber = "9×19", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.012, ammoType = "Pistol", price = 2.47, tier = 1, roundIcon = "zdf_extract/icons/round_9x19.png", roundMesh = "round_9x19", icon = "zdf_extract/icons/ammo_9x19_60.png", model = mdl("models/zdf_extract/loot/ammo_9x19_60.mdl", "models/items/boxsrounds.mdl"), desc = "Увеличенная закрытая пачка 9×19 • 60 патр. (1×1)" },
    ammo_9x18_60  = { name = "Пачка 9×18 ПМ (60 шт.)", cat = "ammo", caliber = "9×18", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.01, ammoType = "SMG1", price = 2.09, tier = 1, roundIcon = "zdf_extract/icons/round_9x18.png", roundMesh = "round_9x18", icon = "zdf_extract/icons/ammo_9x18_60.png", model = mdl("models/zdf_extract/loot/ammo_9x18_60.mdl", "models/items/boxmrounds.mdl"), desc = "Увеличенная закрытая пачка 9×18 • 60 патр. (1×1)" },
    ammo_9x21_60  = { name = "Пачка 9×21 Гюрза (60 шт.)", cat = "ammo", caliber = "9×21", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.013, ammoType = "SMG1", price = 4.94, tier = 2, roundIcon = "zdf_extract/icons/round_9x21.png", roundMesh = "round_9x21", icon = "zdf_extract/icons/ammo_9x21_60.png", model = mdl("models/zdf_extract/loot/ammo_9x21_60.mdl", "models/items/boxmrounds.mdl"), desc = "Увеличенная закрытая пачка 9×21 • 60 патр. (1×1)" },
    ammo_762x25_60  = { name = "Пачка 7.62×25 ТТ (60 шт.)", cat = "ammo", caliber = "7.62×25", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.011, ammoType = "Pistol", price = 2.66, tier = 1, roundIcon = "zdf_extract/icons/round_762x25.png", roundMesh = "round_762x25", icon = "zdf_extract/icons/ammo_762x25_60.png", model = mdl("models/zdf_extract/loot/ammo_762x25_60.mdl", "models/items/boxsrounds.mdl"), desc = "Увеличенная закрытая пачка 7.62×25 • 60 патр. (1×1)" },
    ammo_45acp_60  = { name = "Пачка .45 ACP (60 шт.)", cat = "ammo", caliber = ".45 ACP", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.016, ammoType = "Pistol", price = 3.23, tier = 1, roundIcon = "zdf_extract/icons/round_45acp.png", roundMesh = "round_45acp", icon = "zdf_extract/icons/ammo_45acp_60.png", model = mdl("models/zdf_extract/loot/ammo_45acp_60.mdl", "models/items/boxsrounds.mdl"), desc = "Увеличенная закрытая пачка .45 ACP • 60 патр. (1×1)" },
    ammo_57x28_60  = { name = "Пачка 5.7×28 мм (60 шт.)", cat = "ammo", caliber = "5.7×28", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.009, ammoType = "SMG1", price = 3.61, tier = 2, roundIcon = "zdf_extract/icons/round_57x28.png", roundMesh = "round_57x28", icon = "zdf_extract/icons/ammo_57x28_60.png", model = mdl("models/zdf_extract/loot/ammo_57x28_60.mdl", "models/items/boxmrounds.mdl"), desc = "Увеличенная закрытая пачка 5.7×28 • 60 патр. (1×1)" },
    ammo_46x30_60  = { name = "Пачка 4.6×30 мм (60 шт.)", cat = "ammo", caliber = "4.6×30", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.009, ammoType = "SMG1", price = 3.8, tier = 2, roundIcon = "zdf_extract/icons/round_46x30.png", roundMesh = "round_46x30", icon = "zdf_extract/icons/ammo_46x30_60.png", model = mdl("models/zdf_extract/loot/ammo_46x30_60.mdl", "models/items/boxmrounds.mdl"), desc = "Увеличенная закрытая пачка 4.6×30 • 60 патр. (1×1)" },
    ammo_545x39_60  = { name = "Пачка 5.45×39 мм (60 шт.)", cat = "ammo", caliber = "5.45×39", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.016, ammoType = "AR2", price = 4.56, tier = 2, roundIcon = "zdf_extract/icons/round_545x39.png", roundMesh = "round_545x39", icon = "zdf_extract/icons/ammo_545x39_60.png", model = mdl("models/zdf_extract/loot/ammo_545x39_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка 5.45×39 • 60 патр. (1×1)" },
    ammo_556x45_60  = { name = "Пачка 5.56×45 NATO (60 шт.)", cat = "ammo", caliber = "5.56×45", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.018, ammoType = "AR2", price = 5.13, tier = 2, roundIcon = "zdf_extract/icons/round_556x45.png", roundMesh = "round_556x45", icon = "zdf_extract/icons/ammo_556x45_60.png", model = mdl("models/zdf_extract/loot/ammo_556x45_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка 5.56×45 • 60 патр. (1×1)" },
    ammo_58x42_60  = { name = "Пачка 5.8×42 мм (60 шт.)", cat = "ammo", caliber = "5.8×42", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.014, ammoType = "AR2", price = 6.08, tier = 3, roundIcon = "zdf_extract/icons/round_58x42.png", roundMesh = "round_58x42", icon = "zdf_extract/icons/ammo_58x42_60.png", model = mdl("models/zdf_extract/loot/ammo_58x42_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка 5.8×42 • 60 патр. (1×1)" },
    ammo_300blk_60  = { name = "Пачка .300 BLK (60 шт.)", cat = "ammo", caliber = ".300 BLK", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.019, ammoType = "AR2", price = 6.27, tier = 3, roundIcon = "zdf_extract/icons/round_300blk.png", roundMesh = "round_300blk", icon = "zdf_extract/icons/ammo_300blk_60.png", model = mdl("models/zdf_extract/loot/ammo_300blk_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка .300 BLK • 60 патр. (1×1)" },
    ammo_366tkm_60  = { name = "Пачка .366 TKM (60 шт.)", cat = "ammo", caliber = ".366 TKM", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.025, ammoType = "AR2", price = 5.51, tier = 2, roundIcon = "zdf_extract/icons/round_366tkm.png", roundMesh = "round_366tkm", icon = "zdf_extract/icons/ammo_366tkm_60.png", model = mdl("models/zdf_extract/loot/ammo_366tkm_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка .366 TKM • 60 патр. (1×1)" },
    ammo_762x39_60  = { name = "Пачка 7.62×39 мм (60 шт.)", cat = "ammo", caliber = "7.62×39", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.022, ammoType = "AR2", price = 5.89, tier = 2, roundIcon = "zdf_extract/icons/round_762x39.png", roundMesh = "round_762x39", icon = "zdf_extract/icons/ammo_762x39_60.png", model = mdl("models/zdf_extract/loot/ammo_762x39_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка 7.62×39 • 60 патр. (1×1)" },
    ammo_9x39_60  = { name = "Пачка 9×39 мм (60 шт.)", cat = "ammo", caliber = "9×39", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.026, ammoType = "AR2", price = 8.07, tier = 3, roundIcon = "zdf_extract/icons/round_9x39.png", roundMesh = "round_9x39", icon = "zdf_extract/icons/ammo_9x39_60.png", model = mdl("models/zdf_extract/loot/ammo_9x39_60.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Увеличенная закрытая пачка 9×39 • 60 патр. (1×1)" },
    ammo_762x51_60  = { name = "Пачка 7.62×51 NATO (60 шт.)", cat = "ammo", caliber = "7.62×51", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.032, ammoType = "AR2", price = 9.03, tier = 3, roundIcon = "zdf_extract/icons/round_762x51.png", roundMesh = "round_762x51", icon = "zdf_extract/icons/ammo_762x51_60.png", model = mdl("models/zdf_extract/loot/ammo_762x51_60.mdl", "models/items/crossbowrounds.mdl"), desc = "Увеличенная закрытая пачка 7.62×51 • 60 патр. (1×1)" },
    ammo_762x54r_60  = { name = "Пачка 7.62×54R (60 шт.)", cat = "ammo", caliber = "7.62×54R", w = 1, h = 1, maxStack = 60, packAmt = 60, weight = 0.034, ammoType = "XBowBolt", price = 10.45, tier = 3, roundIcon = "zdf_extract/icons/round_762x54r.png", roundMesh = "round_762x54r", icon = "zdf_extract/icons/ammo_762x54r_60.png", model = mdl("models/zdf_extract/loot/ammo_762x54r_60.mdl", "models/items/crossbowrounds.mdl"), desc = "Увеличенная закрытая пачка 7.62×54R • 60 патр. (1×1)" },

    -- Закрытые военные ящики / цинки 100 патр. (2×1, выгоднее на ~12%)
    ammo_9x19_100 = { name = "Ящик 9×19 мм (100 шт.)", cat = "ammo", caliber = "9×19", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.012, ammoType = "Pistol", price = 2.29, tier = 2, roundIcon = "zdf_extract/icons/round_9x19.png", roundMesh = "round_9x19", icon = "zdf_extract/icons/ammo_9x19_100.png", model = mdl("models/zdf_extract/loot/ammo_9x19_100.mdl", "models/items/boxsrounds.mdl"), desc = "Военный закрытый цинк 9×19 • 100 патр. (2×1, выгодно!)" },
    ammo_9x18_100 = { name = "Ящик 9×18 ПМ (100 шт.)", cat = "ammo", caliber = "9×18", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.01, ammoType = "SMG1", price = 1.94, tier = 2, roundIcon = "zdf_extract/icons/round_9x18.png", roundMesh = "round_9x18", icon = "zdf_extract/icons/ammo_9x18_100.png", model = mdl("models/zdf_extract/loot/ammo_9x18_100.mdl", "models/items/boxmrounds.mdl"), desc = "Военный закрытый цинк 9×18 • 100 патр. (2×1, выгодно!)" },
    ammo_9x21_100 = { name = "Ящик 9×21 Гюрза (100 шт.)", cat = "ammo", caliber = "9×21", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.013, ammoType = "SMG1", price = 4.58, tier = 3, roundIcon = "zdf_extract/icons/round_9x21.png", roundMesh = "round_9x21", icon = "zdf_extract/icons/ammo_9x21_100.png", model = mdl("models/zdf_extract/loot/ammo_9x21_100.mdl", "models/items/boxmrounds.mdl"), desc = "Военный закрытый цинк 9×21 • 100 патр. (2×1, выгодно!)" },
    ammo_762x25_100 = { name = "Ящик 7.62×25 ТТ (100 шт.)", cat = "ammo", caliber = "7.62×25", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.011, ammoType = "Pistol", price = 2.46, tier = 2, roundIcon = "zdf_extract/icons/round_762x25.png", roundMesh = "round_762x25", icon = "zdf_extract/icons/ammo_762x25_100.png", model = mdl("models/zdf_extract/loot/ammo_762x25_100.mdl", "models/items/boxsrounds.mdl"), desc = "Военный закрытый цинк 7.62×25 • 100 патр. (2×1, выгодно!)" },
    ammo_45acp_100 = { name = "Ящик .45 ACP (100 шт.)", cat = "ammo", caliber = ".45 ACP", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.016, ammoType = "Pistol", price = 2.99, tier = 2, roundIcon = "zdf_extract/icons/round_45acp.png", roundMesh = "round_45acp", icon = "zdf_extract/icons/ammo_45acp_100.png", model = mdl("models/zdf_extract/loot/ammo_45acp_100.mdl", "models/items/boxsrounds.mdl"), desc = "Военный закрытый цинк .45 ACP • 100 патр. (2×1, выгодно!)" },
    ammo_57x28_100 = { name = "Ящик 5.7×28 мм (100 шт.)", cat = "ammo", caliber = "5.7×28", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.009, ammoType = "SMG1", price = 3.34, tier = 3, roundIcon = "zdf_extract/icons/round_57x28.png", roundMesh = "round_57x28", icon = "zdf_extract/icons/ammo_57x28_100.png", model = mdl("models/zdf_extract/loot/ammo_57x28_100.mdl", "models/items/boxmrounds.mdl"), desc = "Военный закрытый цинк 5.7×28 • 100 патр. (2×1, выгодно!)" },
    ammo_46x30_100 = { name = "Ящик 4.6×30 мм (100 шт.)", cat = "ammo", caliber = "4.6×30", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.009, ammoType = "SMG1", price = 3.52, tier = 3, roundIcon = "zdf_extract/icons/round_46x30.png", roundMesh = "round_46x30", icon = "zdf_extract/icons/ammo_46x30_100.png", model = mdl("models/zdf_extract/loot/ammo_46x30_100.mdl", "models/items/boxmrounds.mdl"), desc = "Военный закрытый цинк 4.6×30 • 100 патр. (2×1, выгодно!)" },
    ammo_545x39_100 = { name = "Ящик 5.45×39 мм (100 шт.)", cat = "ammo", caliber = "5.45×39", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.016, ammoType = "AR2", price = 4.22, tier = 3, roundIcon = "zdf_extract/icons/round_545x39.png", roundMesh = "round_545x39", icon = "zdf_extract/icons/ammo_545x39_100.png", model = mdl("models/zdf_extract/loot/ammo_545x39_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк 5.45×39 • 100 патр. (2×1, выгодно!)" },
    ammo_556x45_100 = { name = "Ящик 5.56×45 NATO (100 шт.)", cat = "ammo", caliber = "5.56×45", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.018, ammoType = "AR2", price = 4.75, tier = 3, roundIcon = "zdf_extract/icons/round_556x45.png", roundMesh = "round_556x45", icon = "zdf_extract/icons/ammo_556x45_100.png", model = mdl("models/zdf_extract/loot/ammo_556x45_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк 5.56×45 • 100 патр. (2×1, выгодно!)" },
    ammo_58x42_100 = { name = "Ящик 5.8×42 мм (100 шт.)", cat = "ammo", caliber = "5.8×42", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.014, ammoType = "AR2", price = 5.63, tier = 4, roundIcon = "zdf_extract/icons/round_58x42.png", roundMesh = "round_58x42", icon = "zdf_extract/icons/ammo_58x42_100.png", model = mdl("models/zdf_extract/loot/ammo_58x42_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк 5.8×42 • 100 патр. (2×1, выгодно!)" },
    ammo_300blk_100 = { name = "Ящик .300 BLK (100 шт.)", cat = "ammo", caliber = ".300 BLK", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.019, ammoType = "AR2", price = 5.81, tier = 4, roundIcon = "zdf_extract/icons/round_300blk.png", roundMesh = "round_300blk", icon = "zdf_extract/icons/ammo_300blk_100.png", model = mdl("models/zdf_extract/loot/ammo_300blk_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк .300 BLK • 100 патр. (2×1, выгодно!)" },
    ammo_366tkm_100 = { name = "Ящик .366 TKM (100 шт.)", cat = "ammo", caliber = ".366 TKM", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.025, ammoType = "AR2", price = 5.1, tier = 3, roundIcon = "zdf_extract/icons/round_366tkm.png", roundMesh = "round_366tkm", icon = "zdf_extract/icons/ammo_366tkm_100.png", model = mdl("models/zdf_extract/loot/ammo_366tkm_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк .366 TKM • 100 патр. (2×1, выгодно!)" },
    ammo_762x39_100 = { name = "Ящик 7.62×39 мм (100 шт.)", cat = "ammo", caliber = "7.62×39", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.022, ammoType = "AR2", price = 5.46, tier = 3, roundIcon = "zdf_extract/icons/round_762x39.png", roundMesh = "round_762x39", icon = "zdf_extract/icons/ammo_762x39_100.png", model = mdl("models/zdf_extract/loot/ammo_762x39_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк 7.62×39 • 100 патр. (2×1, выгодно!)" },
    ammo_9x39_100 = { name = "Ящик 9×39 мм (100 шт.)", cat = "ammo", caliber = "9×39", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.026, ammoType = "AR2", price = 7.48, tier = 4, roundIcon = "zdf_extract/icons/round_9x39.png", roundMesh = "round_9x39", icon = "zdf_extract/icons/ammo_9x39_100.png", model = mdl("models/zdf_extract/loot/ammo_9x39_100.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Военный закрытый цинк 9×39 • 100 патр. (2×1, выгодно!)" },
    ammo_762x51_100 = { name = "Ящик 7.62×51 NATO (100 шт.)", cat = "ammo", caliber = "7.62×51", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.032, ammoType = "AR2", price = 8.36, tier = 4, roundIcon = "zdf_extract/icons/round_762x51.png", roundMesh = "round_762x51", icon = "zdf_extract/icons/ammo_762x51_100.png", model = mdl("models/zdf_extract/loot/ammo_762x51_100.mdl", "models/items/crossbowrounds.mdl"), desc = "Военный закрытый цинк 7.62×51 • 100 патр. (2×1, выгодно!)" },
    ammo_762x54r_100 = { name = "Ящик 7.62×54R (100 шт.)", cat = "ammo", caliber = "7.62×54R", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.034, ammoType = "XBowBolt", price = 9.68, tier = 4, roundIcon = "zdf_extract/icons/round_762x54r.png", roundMesh = "round_762x54r", icon = "zdf_extract/icons/ammo_762x54r_100.png", model = mdl("models/zdf_extract/loot/ammo_762x54r_100.mdl", "models/items/crossbowrounds.mdl"), desc = "Военный закрытый цинк 7.62×54R • 100 патр. (2×1, выгодно!)" },
    ammo_12x70_100 = { name = "Ящик картечи 12×70 (100 шт.)", cat = "ammo", caliber = "12×70", w = 2, h = 1, maxStack = 100, packAmt = 100, weight = 0.036, ammoType = "Buckshot", price = 7.48, tier = 3, roundIcon = "zdf_extract/icons/round_12x70.png", roundMesh = "round_12x70", icon = "zdf_extract/icons/ammo_12x70_100.png", model = mdl("models/zdf_extract/loot/ammo_12x70_100.mdl", "models/items/boxbuckshot.mdl"), desc = "Тяжёлый военный ящик картечи 12×70 • 100 патр. (2×1)" },

    tool_speedloader = { name = "Спидлоадер",         cat = "ammo", isSpeedloader = true, w = 1, h = 1, maxStack = 1, packAmt = 1, weight = 0.22, price = 450, tier = 2, icon = "zdf_extract/icons/tool_speedloader.png", model = mdl("models/zdf_extract/loot/tool_speedloader.mdl", "models/props_c17/tools_wrench01a.mdl"), desc = "Держите в карманах/разгрузке/рюкзаке — набивает ЛЮБОЙ магазин мгновенно!" },

    -- Старые коробки оставлены для совместимости сохранений (скрыты у торговца)
    ammo_pistol   = { name = "Патроны 9×19 (пистолеты)", cat = "ammo", legacyAmmo = true, caliber = "9×19",    w = 1, h = 1, maxStack = 90,  packAmt = 30, weight = 0.012, ammoType = "Pistol",    price = 3,   tier = 1, roundIcon = "zdf_extract/icons/round_9x19.png", roundMesh = "round_9x19", icon = "zdf_extract/icons/ammo_9x19.png", model = mdl("models/zdf_extract/loot/ammo_9x19.mdl", "models/items/boxsrounds.mdl"), desc = "Пистолетные (подходят к 9×19 / .45 / 5.7 / 4.6)" },
    ammo_smg      = { name = "Патроны для ПП (SMG1)",    cat = "ammo", legacyAmmo = true, caliber = "9×19",    w = 1, h = 1, maxStack = 135, packAmt = 45, weight = 0.010, ammoType = "SMG1",      price = 2.6, tier = 1, roundIcon = "zdf_extract/icons/round_9x18.png", roundMesh = "round_9x18", icon = "zdf_extract/icons/ammo_9x18.png", model = mdl("models/zdf_extract/loot/ammo_9x18.mdl", "models/items/boxmrounds.mdl"), desc = "Патроны ПП (подходят к 9×19 / .45 / 5.7 / 4.6)" },
    ammo_buck     = { name = "Картечь 12×70",            cat = "ammo", legacyAmmo = true, caliber = "12×70",   w = 1, h = 1, maxStack = 48,  packAmt = 16, weight = 0.036, ammoType = "Buckshot",  price = 9,   tier = 2, roundIcon = "zdf_extract/icons/round_12x70.png", roundMesh = "round_12x70", icon = "zdf_extract/icons/ammo_12x70.png", model = mdl("models/zdf_extract/loot/ammo_12x70.mdl", "models/items/boxbuckshot.mdl"), desc = "Для всех дробовиков (12×70)" },
    ammo_rifle    = { name = "Патроны 5.45 / 5.56 (AR2)",cat = "ammo", legacyAmmo = true, caliber = "5.56×45", w = 1, h = 1, maxStack = 90,  packAmt = 30, weight = 0.018, ammoType = "AR2",       price = 5.5, tier = 2, roundIcon = "zdf_extract/icons/round_556x45.png", roundMesh = "round_556x45", icon = "zdf_extract/icons/ammo_556x45.png", model = mdl("models/zdf_extract/loot/ammo_556x45.mdl", "models/items/combine_rifle_cartridge01.mdl"), desc = "Автоматные (5.45 / 5.56 / .300 / .366 / 7.62 / 6.8 / 9×39 / 12.7)" },
    ammo_sniper   = { name = "Патроны 7.62×54 / .308",   cat = "ammo", legacyAmmo = true, caliber = "7.62×54R",w = 1, h = 1, maxStack = 30,  packAmt = 10, weight = 0.055, ammoType = "XBowBolt",  price = 21,  tier = 3, roundIcon = "zdf_extract/icons/round_762x54r.png", roundMesh = "round_762x54r", icon = "zdf_extract/icons/ammo_762x54r.png", model = mdl("models/zdf_extract/loot/ammo_762x54r.mdl", "models/items/crossbowrounds.mdl"), desc = "Снайперские (7.62×54R / 7.62×51 / .338 / .50 BMG)" },
    ammo_rpg      = { name = "РПГ-ракета",               cat = "ammo", caliber = "RPG", w = 2, h = 1, maxStack = 3,   packAmt = 1,  weight = 1.90,  ammoType = "RPG_Round", price = 480, tier = 4, model = "models/weapons/w_missile_closed.mdl", desc = "Для гранатомёта", icon = "materials/zdf_extract/icons/eft/spt416_ammo_rpg.png" },
    ammo_grenade  = { name = "Граната Ф-1 (HL2)",        cat = "ammo", traderCat = "grenade", w = 1, h = 1, maxStack = 4,   packAmt = 1,  weight = 0.35,  ammoType = "Grenade",   price = 210, tier = 2, icon = "zdf_extract/icons/eft/weapon_grenade_f1_container.png", model = "models/weapons/w_grenade.mdl", desc = "Выдаёт гранату в слот [9]" },
    ammo_univ     = { name = "Патроны (универс.)",       cat = "ammo", w = 1, h = 1, maxStack = 5,   packAmt = 1,  weight = 0.45,  ammoType = "__ACTIVE__", price = 180, tier = 2, icon = "zdf_extract/icons/ammo_univ.png", model = mdl("models/zdf_extract/loot/ammo_univ.mdl", "models/items/boxsrounds.mdl"), desc = "Заряжает любой магазин или +2 маг. в текущее оружие!" },

    -- Ценный хабар (чистые HL2 модели + 6 кастомных 3D-моделей!)
    loot_bolts = { name = "Болты и гайки",         cat = "loot", w = 1, h = 1, maxStack = 5, weight = 0.45, price = 50,  tier = 1, icon = "zdf_extract/icons/loot_bolts.png",   model = mdl("models/zdf_extract/loot/loot_bolts.mdl", "models/props_c17/tools_wrench01a.mdl"), desc = "Ходовой крепёж на продажу" },
    loot_tape = { name = "Армированный скотч",    cat = "loot", w = 1, h = 1, maxStack = 3, weight = 0.25, price = 65,  tier = 1, icon = "zdf_extract/icons/loot_tape.png",    model = mdl("models/zdf_extract/loot/loot_tape.mdl", "models/props_lab/box01a.mdl"), desc = "Редкая расходка" },
    loot_wire = { name = "Катушка кабеля",        cat = "loot", w = 1, h = 1, maxStack = 1, weight = 0.90, price = 95,  tier = 1, icon = "zdf_extract/icons/loot_wire.png",    model = mdl("models/zdf_extract/loot/loot_wire.mdl", "models/props_c17/pulleywheels_small01.mdl"), desc = "Медный кабель" },
    loot_battery = { name = "Аккумулятор",           cat = "loot", w = 2, h = 2, maxStack = 1, weight = 3.40, price = 290,  tier = 2, icon = "zdf_extract/icons/eft/item_car_battery.png", model = "models/items/car_battery01.mdl", desc = "Тяжёлый, но дорогой" },
    loot_radio = { name = "Военная рация",         cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.95, price = 360,  tier = 2, icon = "zdf_extract/icons/loot_radio.png", model = "models/props_lab/reciever01d.mdl", desc = "Зашифрованный передатчик" },
    loot_pda = { name = "Полевой КПК",          cat = "loot", isDoc = true, w = 1, h = 1, maxStack = 2, weight = 0.25, price = 400,  tier = 2, icon = "zdf_extract/icons/loot_pda.png", model = "models/props_lab/harddrive02.mdl", desc = "Записи и координаты тайников" },
    loot_reagent = { name = "Лаб. реагент",          cat = "loot", w = 1, h = 1, maxStack = 1, weight = 0.80, price = 440,  tier = 2, icon = "zdf_extract/icons/loot_reagent.png", model = mdl("models/zdf_extract/loot/loot_reagent.mdl", "models/props_lab/jar01a.mdl"), desc = "Химический реагент" },
    loot_cpu = { name = "Жёсткий диск",          cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.32, price = 560,  tier = 3, icon = "zdf_extract/icons/loot_cpu.png", model = "models/props_lab/harddrive02.mdl", desc = "Электроника и данные" },
    loot_fuel = { name = "Канистра топлива",      cat = "loot", w = 2, h = 3, maxStack = 1, weight = 6.50, price = 640, tier = 2, icon = "zdf_extract/icons/eft/item_barter_flam_gasoline.png", model = "models/props_junk/gascan001a.mdl", desc = "Очень тяжёлая, хорошо ценится" },
    loot_usb = { name = "Флешка / Мини-КПК",     cat = "loot", isDoc = true, w = 1, h = 1, maxStack = 2, weight = 0.05, price = 770, tier = 3, icon = "zdf_extract/icons/loot_usb.png", model = "models/props_lab/clipboard.mdl", desc = "Почти ничего не весит!" },
    loot_decoder = { name = "Декодер",               cat = "loot", isDoc = true, w = 1, h = 2, maxStack = 1, weight = 0.65, price = 910, tier = 3, icon = "zdf_extract/icons/loot_decoder.png", model = "models/props_lab/reciever01d.mdl", desc = "Редкий прибор спецслужб" },
    loot_dogtag = { name = "Жетон босса",           cat = "loot", isDogtag = true, w = 1, h = 1, maxStack = 3, weight = 0.05, price = 1100, tier = 4, icon = "zdf_extract/icons/loot_dogtag.png",  model = mdl("models/zdf_extract/loot/loot_dogtag.mdl", "models/items/battery.mdl"), desc = "Трофей с сильного заражённого" },
    loot_gpu = { name = "Видеокарта",            cat = "loot", w = 2, h = 1, maxStack = 1, weight = 0.85, price = 1250, tier = 4, icon = "zdf_extract/icons/loot_gpu.png", model = "models/props_lab/harddrive01.mdl", desc = "Топовая электроника!" },
    loot_intel = { name = "Папка разведданных",    cat = "loot", isDoc = true, w = 2, h = 2, maxStack = 1, weight = 0.45, price = 1650, tier = 4, icon = "zdf_extract/icons/eft/item_info_intelligence.png", model = "models/props_lab/binderblue.mdl", desc = "Секретные документы" },
    -- Расширенный скрап и ценный лут (проверенные HL2-модели, 0 ERROR!)
    loot_nuts = { name = "Мелкий крепёж",         cat = "loot", w = 1, h = 1, maxStack = 6, weight = 0.25, price = 35,   tier = 1, icon = "zdf_extract/icons/loot_nuts.png", model = "models/props_lab/box01b.mdl", desc = "Шайбы, винты и гайки" },
    loot_tin = { name = "Пустая банка",          cat = "loot", w = 1, h = 1, maxStack = 4, weight = 0.12, price = 25,   tier = 1, icon = "zdf_extract/icons/loot_tin.png", model = "models/props_junk/garbage_metalcan001a.mdl", desc = "Алюминиевый лом" },
    loot_mug = { name = "Эмалированная кружка",  cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.22, price = 45,   tier = 1, icon = "zdf_extract/icons/loot_mug.png", model = "models/props_junk/garbage_coffeemug001a.mdl", desc = "Бытовой хлам" },
    loot_soap = { name = "Кусок мыла",            cat = "loot", w = 1, h = 1, maxStack = 4, weight = 0.15, price = 40,   tier = 1, icon = "zdf_extract/icons/loot_soap.png", model = "models/props_lab/box01a.mdl", desc = "Хозяйственное мыло" },
    loot_bottle = { name = "Стеклотара",            cat = "loot", w = 1, h = 2, maxStack = 2, weight = 0.35, price = 40,   tier = 1, icon = "zdf_extract/icons/loot_bottle.png", model = "models/props_junk/glassbottle01a.mdl", desc = "Целая бутылка" },
    loot_wrench = { name = "Разводной ключ",        cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.85, price = 85,  tier = 1, icon = "zdf_extract/icons/loot_wrench.png", model = "models/props_c17/tools_wrench01a.mdl", desc = "Добротный ручной инструмент" },
    loot_paint = { name = "Банка краски",          cat = "loot", w = 1, h = 2, maxStack = 1, weight = 1.40, price = 100,  tier = 1, icon = "zdf_extract/icons/loot_paint.png", model = "models/props_junk/metal_paintcan001a.mdl", desc = "Техническая эмаль" },
    loot_bleach = { name = "Отбеливатель",          cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.90, price = 75,  tier = 1, icon = "zdf_extract/icons/loot_bleach.png", model = "models/props_junk/garbage_plasticbottle002a.mdl", desc = "Бытовая химия" },
    loot_spray = { name = "Техническая смазка",    cat = "loot", w = 1, h = 2, maxStack = 2, weight = 0.40, price = 110,  tier = 1, icon = "zdf_extract/icons/loot_spray.png", model = "models/props_junk/garbage_plasticbottle003a.mdl", desc = "Оружейная / WD-смазка" },
    loot_newspaper = { name = "Старые газеты",         cat = "loot", w = 2, h = 1, maxStack = 3, weight = 0.30, price = 30,   tier = 1, icon = "zdf_extract/icons/loot_newspaper.png", model = "models/props_junk/garbage_newspaper001a.mdl", desc = "Бумага на растопку" },
    loot_cardboard = { name = "Пачка картона",         cat = "loot", w = 2, h = 1, maxStack = 2, weight = 0.50, price = 35,   tier = 1, icon = "zdf_extract/icons/loot_cardboard.png", model = "models/props_junk/garbage_carboard002a.mdl", desc = "Упаковочный материал" },
    loot_metal_scrap = { name = "Листовой лом",          cat = "loot", w = 2, h = 1, maxStack = 2, weight = 1.25, price = 80,  tier = 1, icon = "zdf_extract/icons/loot_metal_scrap.png", model = "models/props_c17/metalpot002a.mdl", desc = "Куски стали и жести" },
    loot_wood = { name = "Строительный брусок",   cat = "loot", w = 2, h = 1, maxStack = 2, weight = 1.10, price = 45,  tier = 1, icon = "zdf_extract/icons/loot_wood.png", model = "models/props_junk/wood_pallet001a_chunka1.mdl", desc = "Сухая древесина" },
    loot_hose = { name = "Гофрированный шланг",   cat = "loot", w = 2, h = 1, maxStack = 1, weight = 0.70, price = 115,  tier = 1, icon = "zdf_extract/icons/loot_hose.png", model = "models/props_c17/pulleywheels_small01.mdl", desc = "Резиновый патрубок" },
    loot_shoe = { name = "Старый ботинок",        cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.65, price = 30,   tier = 1, icon = "zdf_extract/icons/loot_shoe.png", model = "models/props_junk/Shoe001a.mdl", desc = "Тряпьё и кожа" },
    loot_teapot = { name = "Старый чайник",         cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.90, price = 80,  tier = 1, icon = "zdf_extract/icons/loot_teapot.png", model = "models/props_interiors/pot02a.mdl", desc = "Медная посуда" },
    loot_lamp = { name = "Настольная лампа",      cat = "loot", w = 1, h = 2, maxStack = 1, weight = 1.05, price = 105,  tier = 1, icon = "zdf_extract/icons/loot_lamp.png", model = "models/props_lab/desklamp01.mdl", desc = "Рабочий светильник" },
    loot_clipboard = { name = "Планшет инженера",      cat = "loot", isDoc = true, w = 1, h = 2, maxStack = 1, weight = 0.30, price = 130, tier = 1, icon = "zdf_extract/icons/loot_clipboard.png", model = "models/props_lab/clipboard.mdl", desc = "Технические заметки" },
    loot_batteries = { name = "Блок батареек",         cat = "loot", w = 1, h = 1, maxStack = 4, weight = 0.20, price = 190,  tier = 2, icon = "zdf_extract/icons/loot_batteries.png", model = "models/items/battery.mdl", desc = "Питание для электроники" },
    loot_thermometer = { name = "Термометр / датчик",    cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.25, price = 240,  tier = 2, icon = "zdf_extract/icons/loot_thermometer.png", model = "models/props_lab/jar01b.mdl", desc = "Лабораторный измеритель" },
    loot_filter = { name = "Фильтр противогаза",    cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.45, price = 300,  tier = 2, icon = "zdf_extract/icons/loot_filter.png", model = "models/props_lab/jar01a.mdl", desc = "Угольный фильтр ГП-5" },
    loot_solvent = { name = "Растворитель Р-4",      cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.85, price = 210,  tier = 2, icon = "zdf_extract/icons/loot_solvent.png", model = "models/props_junk/garbage_plasticbottle001a.mdl", desc = "Очистка и химия" },
    loot_powerbank = { name = "Блок питания / ИБП",    cat = "loot", w = 1, h = 2, maxStack = 1, weight = 1.15, price = 340,  tier = 2, icon = "zdf_extract/icons/loot_powerbank.png", model = "models/props_lab/powerbox02d.mdl", desc = "Электронный стабилизатор" },
    loot_car_alt = { name = "Электрощиток",          cat = "loot", w = 2, h = 2, maxStack = 1, weight = 2.40, price = 390,  tier = 2, icon = "zdf_extract/icons/loot_car_alt.png", model = "models/props_lab/powerbox02b.mdl", desc = "Автоматика и реле" },
    loot_kettle = { name = "Армейский котелок",     cat = "loot", w = 2, h = 2, maxStack = 1, weight = 1.10, price = 180,  tier = 2, icon = "zdf_extract/icons/loot_kettle.png", model = "models/props_c17/metalpot001a.mdl", desc = "Снаряжение для схрона" },
    loot_radio_civ = { name = "Бытовой радиоприёмник", cat = "loot", w = 2, h = 1, maxStack = 1, weight = 1.30, price = 270,  tier = 2, icon = "zdf_extract/icons/loot_radio_civ.png", model = "models/props_lab/citizenradio.mdl", desc = "На запчасти и платы" },
    loot_clock = { name = "Настенные часы",        cat = "loot", w = 2, h = 2, maxStack = 1, weight = 1.20, price = 230,  tier = 2, icon = "zdf_extract/icons/loot_clock.png", model = "models/props_c17/clock01.mdl", desc = "Механика и шестерни" },
    loot_propane = { name = "Баллон пропана",        cat = "loot", w = 2, h = 3, maxStack = 1, weight = 5.20, price = 490,  tier = 2, icon = "zdf_extract/icons/loot_propane.png", model = "models/props_junk/propane_tank001a.mdl", desc = "Топливо для бункера" },
    loot_documents = { name = "Журнал учёта",          cat = "loot", isDoc = true, w = 1, h = 2, maxStack = 2, weight = 0.35, price = 310, tier = 2, icon = "zdf_extract/icons/loot_documents.png", model = "models/props_lab/bindergreen.mdl", desc = "Складские ведомости" },
    loot_binder_red = { name = "Архивная папка",        cat = "loot", isDoc = true, w = 1, h = 2, maxStack = 1, weight = 0.40, price = 480, tier = 2, icon = "zdf_extract/icons/loot_binder_red.png", model = "models/props_lab/binderredlabel.mdl", desc = "Служебные документы" },
    loot_receiver = { name = "Радиомодуль СВЧ",       cat = "loot", w = 2, h = 1, maxStack = 1, weight = 1.10, price = 670, tier = 3, icon = "zdf_extract/icons/loot_receiver.png", model = "models/props_lab/reciever01a.mdl", desc = "Военная телеметрия" },
    loot_server_blade = { name = "Плата контроллера",     cat = "loot", w = 2, h = 1, maxStack = 1, weight = 0.70, price = 800, tier = 3, icon = "zdf_extract/icons/loot_server_blade.png", model = "models/props_lab/harddrive01.mdl", desc = "Серверная электроника" },
    loot_bio_sample = { name = "Биопроба в колбе",      cat = "loot", w = 1, h = 2, maxStack = 1, weight = 0.65, price = 890, tier = 3, icon = "zdf_extract/icons/loot_bio_sample.png", model = "models/props_lab/jar01a.mdl", desc = "Образец для лаборатории" },
    loot_gold_watch = { name = "Золотые часы",          cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.12, price = 970, tier = 3, icon = "zdf_extract/icons/loot_gold_watch.png", model = "models/props_c17/clock01.mdl", desc = "Ювелирная редкость" },
    loot_combine_core = { name = "Энергоячейка",          cat = "loot", w = 1, h = 1, maxStack = 2, weight = 0.55, price = 1050, tier = 3, icon = "zdf_extract/icons/loot_combine_core.png", model = "models/items/combine_rifle_ammo01.mdl", desc = "Высоковольтный элемент" },
    loot_oscilloscope = { name = "Осциллограф",           cat = "loot", w = 2, h = 2, maxStack = 1, weight = 3.20, price = 1150, tier = 3, icon = "zdf_extract/icons/loot_oscilloscope.png", model = "models/props_lab/monitor01b.mdl", desc = "Точная измерительная техника" },
    loot_briefcase_in = { name = "Кейс курьера",          cat = "loot", isDoc = true, w = 2, h = 2, maxStack = 1, weight = 2.10, price = 1150, tier = 3, icon = "zdf_extract/icons/loot_briefcase_in.png", model = "models/props_c17/BriefCase001a.mdl", desc = "Ценный запечатанный груз" },
    loot_server_rack = { name = "Вычислительный блок",   cat = "loot", w = 2, h = 2, maxStack = 1, weight = 2.90, price = 1550, tier = 4, icon = "zdf_extract/icons/loot_server_rack.png", model = "models/props_lab/reciever01b.mdl", desc = "Топовое серверное железо" },
    loot_satphone = { name = "Спутниковый телефон",   cat = "loot", isDoc = true, w = 1, h = 2, maxStack = 1, weight = 0.50, price = 1800, tier = 4, icon = "zdf_extract/icons/loot_satphone.png", model = "models/props_lab/reciever01d.mdl", desc = "Зашифрованная спутниковая связь" },
    loot_blackbox = { name = "Чёрный ящик",           cat = "loot", isDoc = true, w = 2, h = 2, maxStack = 1, weight = 3.40, price = 2150, tier = 4, icon = "zdf_extract/icons/loot_blackbox.png", model = "models/props_c17/BriefCase001a.mdl", desc = "Бортовой самописец" },
    loot_classified = { name = "Досье «Террагруп»",     cat = "loot", isDoc = true, w = 2, h = 2, maxStack = 1, weight = 0.45, price = 2450, tier = 4, icon = "zdf_extract/icons/loot_classified.png", model = "models/props_lab/binderbluelabel.mdl", desc = "Сверхсекретные материалы" },
    loot_ledx_proxy = { name = "Мед. дефибриллятор",    cat = "loot", w = 2, h = 2, maxStack = 1, weight = 2.60, price = 2850, tier = 4, icon = "zdf_extract/icons/loot_ledx_proxy.png", model = "models/props_lab/monitor02.mdl", desc = "Редчайшее медоборудование!" },
    loot_comtac = { name = "Наушники ComTac VI",    cat = "gear",  traderCat = "armor", slot = "headset",   w = 2, h = 2, maxStack = 1, weight = 0.35, price = 1650,  tier = 2, model = mdl("models/eft_modular/gear/headsets/comtac_6.mdl", "models/props_lab/reciever01d.mdl"), desc = "EFT • Такт. слух • Маркеры угроз (600м) и дальность лута +50%", icon = "materials/zdf_extract/icons/eft/spt416_loot_comtac.png" },
    loot_pnv10t = { name = "ПНВ ПНВ-10Т",           cat = "gear",  traderCat = "armor", slot = "nvg",       nvgMode = "green",   w = 2, h = 1, maxStack = 1, weight = 0.55, price = 2950, tier = 3, icon = "zdf_extract/icons/eft/nvg_alfa_pnv-10t.png", model = mdl("models/eft_modular/gear/nvg/nvg_alfa_pnv_10t.mdl", "models/items/battery.mdl"), desc = "EFT • [N] Ночное видение (зелёный фосфор)" },
    loot_tagilla = { name = "Маска Tagilla",         cat = "armor", traderCat = "armor", slot = "facecover", armor = 22, headProtect = 0.28, w = 2, h = 2, maxStack = 1, weight = 2.20, price = 4600, tier = 3, model = mdl("models/eft_modular/gear/facecover/boss_welding.mdl", "models/items/battery.mdl"), desc = "EFT 4 кл. • +22 брони • -28% урон в голову", icon = "materials/zdf_extract/icons/eft/spt416_loot_tagilla.png" },
    loot_gpnvg = { name = "ПНВ GPNVG-18",          cat = "gear",  traderCat = "armor", slot = "nvg",       nvgMode = "white",   w = 2, h = 1, maxStack = 1, weight = 0.76, price = 7200, tier = 4, icon = "zdf_extract/icons/eft/nvg_l3_gpnvg-18_anvis.png", model = mdl("models/eft_modular/gear/nvg/gpnvg.mdl", "models/items/battery.mdl"), desc = "EFT • [N] 4-линзовый ПНВ (широкий, яркий)" },
    loot_t7 = { name = "Тепловизор T-7",        cat = "gear",  traderCat = "armor", slot = "nvg",       nvgMode = "thermal", w = 2, h = 2, maxStack = 1, weight = 0.90, price = 11000, tier = 4, icon = "zdf_extract/icons/eft/thermal_spi_t7.png", model = mdl("models/eft_modular/gear/nvg/thermal_spi_t7.mdl", "models/items/battery.mdl"), desc = "EFT • [N] Тепловизор FLIR (подсветка живых целей)" },

    -- Бронеплиты (вставляются в плитники и тяжёлые бронежилеты через «Сведения» или ПКМ)
    plate_kora_3 = { name = "Бронеплита Корунд 3 кл.", cat = "plate", traderCat = "armor", armorClass = 3, armor = 22, w = 2, h = 2, maxStack = 1, weight = 1.20, price = 580,  tier = 1, icon = "materials/zdf_extract/icons/plates/plate_kora_3.png", model = "models/props_lab/box01a.mdl", desc = "Передняя / задняя плита 3 кл. • +22 брони" },
    plate_granit_4 = { name = "Бронеплита Гранит 4 кл.", cat = "plate", traderCat = "armor", armorClass = 4, armor = 34, w = 2, h = 2, maxStack = 1, weight = 1.60, price = 1350,  tier = 2, icon = "materials/zdf_extract/icons/plates/plate_granit_4.png", model = "models/props_lab/box01a.mdl", desc = "Передняя / задняя плита 4 кл. • +34 брони" },
    plate_sapi_4 = { name = "Бронеплита SAPI 4 кл.",   cat = "plate", traderCat = "armor", armorClass = 4, armor = 36, w = 2, h = 2, maxStack = 1, weight = 1.40, price = 1550,  tier = 2, icon = "materials/zdf_extract/icons/plates/plate_sapi_4.png", model = "models/props_lab/box01a.mdl", desc = "Лёгкая керамика 4 кл. • +36 брони" },
    plate_esapi_5 = { name = "Бронеплита ESAPI 5 кл.",  cat = "plate", traderCat = "armor", armorClass = 5, armor = 48, w = 2, h = 2, maxStack = 1, weight = 1.80, price = 2900, tier = 3, icon = "materials/zdf_extract/icons/plates/plate_esapi_5.png", model = "models/props_lab/box01a.mdl", desc = "Керамическая плита 5 кл. • +48 брони" },
    plate_granit_br5 = { name = "Бронеплита Гранит Бр5",   cat = "plate", traderCat = "armor", armorClass = 5, armor = 52, w = 2, h = 2, maxStack = 1, weight = 2.20, price = 3200, tier = 3, icon = "materials/zdf_extract/icons/plates/plate_granit_br5.png", model = "models/props_lab/box01a.mdl", desc = "Тяжёлая плита 5 кл. • +52 брони" },
    plate_kult_6 = { name = "Бронеплита КЕРАМА 6 кл.", cat = "plate", traderCat = "armor", armorClass = 6, armor = 64, w = 2, h = 2, maxStack = 1, weight = 2.00, price = 5100, tier = 4, icon = "materials/zdf_extract/icons/plates/plate_kult_6.png", model = "models/props_lab/box01a.mdl", desc = "Топовая плита 6 кл. • +64 брони" },
    plate_side_4 = { name = "Боковая плита 4 кл.",     cat = "plate", traderCat = "armor", sidePlate = true, armorClass = 4, armor = 14, w = 1, h = 1, maxStack = 2, weight = 0.60, price = 720, tier = 2, icon = "materials/zdf_extract/icons/plates/plate_side_4.png", model = "models/props_lab/box01a.mdl", desc = "Боковой карман плитника 4 кл. • +14 брони" },
    plate_side_5 = { name = "Боковая плита 5 кл.",     cat = "plate", traderCat = "armor", sidePlate = true, armorClass = 5, armor = 20, w = 1, h = 1, maxStack = 2, weight = 0.80, price = 1400, tier = 3, icon = "materials/zdf_extract/icons/plates/plate_side_5.png", model = "models/props_lab/box01a.mdl", desc = "Боковой карман плитника 5 кл. • +20 брони" },

    -- Обвесы на шлем (забрало, накладка SLAAP, уши/челюсть, фонарь) + существующие ПНВ
    hatt_visor_3 = { name = "Забрало 3 кл.",           cat = "helm_att", traderCat = "armor", hattType = "visor", armorClass = 3, armor = 14, headProtect = 0.14, w = 2, h = 1, maxStack = 1, weight = 0.65, price = 960,  tier = 2, icon = "materials/zdf_extract/icons/hatt/hatt_visor_3.png", model = "models/props_lab/box01a.mdl", desc = "Забрало шлема 3 кл. • +14 брони • -14% урон в голову" },
    hatt_visor_4 = { name = "Забрало 4 кл. (усилен.)", cat = "helm_att", traderCat = "armor", hattType = "visor", armorClass = 4, armor = 24, headProtect = 0.22, w = 2, h = 1, maxStack = 1, weight = 0.95, price = 2050,  tier = 3, icon = "materials/zdf_extract/icons/hatt/hatt_visor_4.png", model = "models/props_lab/box01a.mdl", desc = "Бронезабрало 4 кл. • +24 брони • -22% урон в голову" },
    hatt_slaap_5 = { name = "Накладка SLAAP 5 кл.",    cat = "helm_att", traderCat = "armor", hattType = "top",   armorClass = 5, armor = 20, headProtect = 0.18, w = 2, h = 1, maxStack = 1, weight = 0.55, price = 2800, tier = 4, icon = "materials/zdf_extract/icons/hatt/hatt_slaap_5.png", model = "models/props_lab/box01a.mdl", desc = "Лобная накладка 5 кл. • +20 брони • -18% урон в голову" },
    hatt_chops_3 = { name = "Защита ушей/челюсти 3",   cat = "helm_att", traderCat = "armor", hattType = "ears",  armorClass = 3, armor = 12, headProtect = 0.10, w = 1, h = 1, maxStack = 1, weight = 0.45, price = 780,  tier = 2, icon = "zdf_extract/icons/eft/item_equipment_helmet_lshz.png", model = "models/props_lab/box01a.mdl", desc = "Нащёчники / защита ушей 3 кл. • +12 брони" },
    hatt_ears_4 = { name = "Боковая броня шлема 4",   cat = "helm_att", traderCat = "armor", hattType = "ears",  armorClass = 4, armor = 18, headProtect = 0.14, w = 1, h = 1, maxStack = 1, weight = 0.58, price = 1550,  tier = 3, icon = "materials/zdf_extract/icons/hatt/hatt_ears_4.png", model = "models/props_lab/box01a.mdl", desc = "Усиленная защита ушей 4 кл. • +18 брони" },
    hatt_rail_light = { name = "Такт. фонарь на шлем",    cat = "helm_att", traderCat = "armor", hattType = "rail",  w = 1, h = 1, maxStack = 1, weight = 0.18, price = 430, tier = 1, icon = "zdf_extract/icons/eft/item_equipment_helmet_ulach_black.png", model = "models/props_lab/box01a.mdl", desc = "Крепление на боковую планку шлема" },

    -- Защищённые подсумки (НЕ теряются при смерти, НЕ спавнятся в луте, НЕ выбрасываются в рейде!)
    pouch_alpha = { name = "Подсумок «Альфа»",      cat = "pouch", traderCat = "backpack", slot = "pouch", w = 2, h = 2, gridW = 2, gridH = 2, weight = 0.50, price = 4600,  tier = 2, icon = "materials/zdf_extract/icons/eft/zdf_pouch_alpha.png",   model = "models/props_lab/box01a.mdl", desc = "Защищённый подсумок 2×2 • сохраняется при смерти • доступен у торговца" },
    pouch_beta = { name = "Подсумок «Бета»",       cat = "pouch", traderCat = "backpack", slot = "pouch", w = 3, h = 2, gridW = 3, gridH = 2, weight = 0.65, price = 9200,  tier = 3, icon = "materials/zdf_extract/icons/eft/zdf_pouch_beta.png",    model = "models/props_lab/box01a.mdl", desc = "Защищённый подсумок 3×2 • только бартер • сохраняется при смерти", barter = { { id = "loot_battery", amt = 2 }, { id = "loot_wire", amt = 5 }, { id = "loot_radio", amt = 2 }, { id = "loot_cpu", amt = 2 } } },
    pouch_epsilon = { name = "Подсумок «Эпсилон»",    cat = "pouch", traderCat = "backpack", slot = "pouch", questOnly = true, w = 4, h = 2, gridW = 4, gridH = 2, weight = 0.85, price = 14800,  tier = 3, icon = "materials/zdf_extract/icons/eft/zdf_pouch_epsilon.png", model = "models/props_lab/box01a.mdl", desc = "Защищённый подсумок 4×2 • награда за квесты • не продаётся и не спавнится" },
    pouch_gamma = { name = "Подсумок «Гамма»",      cat = "pouch", traderCat = "backpack", slot = "pouch", questOnly = true, w = 3, h = 3, gridW = 3, gridH = 3, weight = 1.00, price = 21700,  tier = 4, icon = "materials/zdf_extract/icons/eft/zdf_pouch_gamma.png",   model = "models/props_lab/box01a.mdl", desc = "Защищённый подсумок 3×3 • особый контейнер • не продаётся и не спавнится" },
    pouch_kappa = { name = "Контейнер «Каппа»",     cat = "pouch", traderCat = "backpack", slot = "pouch", questOnly = true, w = 4, h = 3, gridW = 4, gridH = 3, weight = 1.25, price = 40800, tier = 4, icon = "materials/zdf_extract/icons/eft/zdf_pouch_kappa.png",   model = "models/props_c17/BriefCase001a.mdl", desc = "Элитный подсумок 4×3 • награда за квесты • не продаётся и не спавнится" },

    -- Кейсы EFT (строгая фильтрация категорий; S I C C полностью удалён)
    case_injector = { name = "Кейс для инъекторов",   cat = "case",  traderCat = "backpack", isCase = true, gridW = 3,  gridH = 3,  w = 1, h = 1, maxStack = 1, weight = 0.35, price = 24000,  tier = 3, icon = "materials/tarkov_inventory/items/case_injector.png", model = mdl("models/tarkov_inventory/cases/injectorcase.mdl", "models/props_lab/box01a.mdl"), desc = "Кейс 3×3 • ТОЛЬКО шприцы / инъекторы (2×клик — открыть)" },
    case_dogtag   = { name = "Кейс для жетонов",      cat = "case",  traderCat = "backpack", isCase = true, gridW = 10, gridH = 10, w = 1, h = 1, maxStack = 1, weight = 0.20, price = 12000,  tier = 3, icon = "materials/tarkov_inventory/items/case_dogtag.png",   model = mdl("models/tarkov_inventory/cases/dogtagcase.mdl", "models/props_lab/box01a.mdl"),   desc = "Кейс 10×10 • ТОЛЬКО жетоны" },
    case_docs     = { name = "Кейс для документов",   cat = "case",  traderCat = "backpack", isCase = true, gridW = 4,  gridH = 4,  w = 1, h = 2, maxStack = 1, weight = 0.82, price = 20000, tier = 3, icon = "materials/tarkov_inventory/items/case_docs.png",     model = mdl("models/tarkov_inventory/cases/docscase.mdl", "models/props_lab/binderblue.mdl"),   desc = "Кейс 4×4 • документы, флешки, КПК и жетоны" },
    case_ammo     = { name = "Патронный кейс",        cat = "case",  traderCat = "backpack", isCase = true, gridW = 7,  gridH = 7,  w = 2, h = 2, maxStack = 1, weight = 2.80, price = 18000, tier = 3, icon = "materials/zdf_extract/icons/cases/case_ammo.png",    model = "models/items/ammocrate_rockets.mdl",  desc = "Кейс 7×7 • ТОЛЬКО патроны (без гранат)" },
    case_mag      = { name = "Кейс для магазинов",    cat = "case",  traderCat = "backpack", isCase = true, gridW = 7,  gridH = 7,  w = 3, h = 2, maxStack = 1, weight = 1.90, price = 22000, tier = 3, icon = "materials/zdf_extract/icons/cases/case_mag.png",     model = "models/props_c17/BriefCase001a.mdl",  desc = "Кейс 7×7 • ТОЛЬКО магазины" },
    case_food     = { name = "Холодильник",           cat = "case",  traderCat = "backpack", isCase = true, gridW = 8,  gridH = 8,  w = 3, h = 3, maxStack = 1, weight = 2.60, price = 28000, tier = 3, icon = "materials/zdf_extract/icons/cases/case_food.png",    model = "models/props_c17/SuitCase001a.mdl",   desc = "Термосумка 8×8 • ТОЛЬКО еда и напитки" },
    case_meds     = { name = "Медицинский кейс",      cat = "case",  traderCat = "backpack", isCase = true, gridW = 7,  gridH = 7,  w = 3, h = 3, maxStack = 1, weight = 2.90, price = 38000, tier = 3, icon = "materials/zdf_extract/icons/cases/case_meds.png",    model = "models/items/healthkit.mdl",          desc = "Кейс 7×7 • ТОЛЬКО медицина и инъекторы" },
    case_junk     = { name = "Кейс для хлама",        cat = "case",  traderCat = "backpack", isCase = true, gridW = 10, gridH = 14, w = 4, h = 4, maxStack = 1, weight = 5.40, price = 65000, tier = 4, icon = "materials/zdf_extract/icons/cases/case_junk.png",    model = "models/items/item_item_crate.mdl",    desc = "Ящик 10×14 • ТОЛЬКО хабар / скрап / трофеи" },
    case_weapon   = { name = "Оружейный кейс",        cat = "case",  traderCat = "backpack", isCase = true, gridW = 10, gridH = 5,  w = 5, h = 2, maxStack = 1, weight = 4.20, price = 85000, tier = 4, icon = "materials/zdf_extract/icons/cases/case_weapon.png",  model = "models/props_c17/SuitCase001a.mdl",   desc = "Кейс 10×5 • ТОЛЬКО оружие, магазины и обвесы" },

    -- Очки и повязки (новые слоты EFT: EYEWEAR / ARMBAND)
    eye_glasses = { name = "Такт. очки Condor",     cat = "gear",  traderCat = "armor", slot = "eyewear", w = 1, h = 1, maxStack = 1, weight = 0.08, price = 350, tier = 1, icon = "materials/zdf_extract/icons/eft/zdf_eye_glasses.png",    model = "models/props_junk/PopCan01a.mdl", desc = "EFT • Слот «Очки»" },
    eye_goggles = { name = "Баллист. очки 6Б34",    cat = "gear",  traderCat = "armor", slot = "eyewear", w = 2, h = 1, maxStack = 1, weight = 0.14, price = 800, tier = 2, icon = "materials/zdf_extract/icons/eft/zdf_eye_goggles.png",    model = "models/props_junk/PopCan01a.mdl", desc = "EFT • Защитная маска-очки" },
    armband_bear = { name = "Повязка BEAR",          cat = "gear",  traderCat = "armor", slot = "armband", w = 1, h = 1, maxStack = 1, weight = 0.03, price = 190, tier = 1, icon = "materials/zdf_extract/icons/eft/zdf_armband_bear.png",   model = "models/props_junk/garbage_takeoutcarton001a.mdl", desc = "EFT • Опознавательная повязка" },
    armband_usec = { name = "Повязка USEC",          cat = "gear",  traderCat = "armor", slot = "armband", w = 1, h = 1, maxStack = 1, weight = 0.03, price = 190, tier = 1, icon = "materials/zdf_extract/icons/eft/zdf_armband_usec.png",   model = "models/props_junk/garbage_takeoutcarton001a.mdl", desc = "EFT • Опознавательная повязка" },
    armband_red = { name = "Повязка (Красная)",     cat = "gear",  traderCat = "armor", slot = "armband", w = 1, h = 1, maxStack = 1, weight = 0.03, price = 145,  tier = 1, icon = "materials/zdf_extract/icons/eft/zdf_armband_red.png",    model = "models/props_junk/garbage_takeoutcarton001a.mdl", desc = "EFT • Яркая повязка отряда" },
    armband_yellow = { name = "Повязка (Жёлтая)",      cat = "gear",  traderCat = "armor", slot = "armband", w = 1, h = 1, maxStack = 1, weight = 0.03, price = 145,  tier = 1, icon = "materials/zdf_extract/icons/eft/zdf_armband_yellow.png", model = "models/props_junk/garbage_takeoutcarton001a.mdl", desc = "EFT • Яркая повязка отряда" },
}

-- Цены CS:S оружия для торговца (повышенные, чтобы не ломали экономику вылазок)
E.CSSTraderPrices = {
    glock = 1450, usp = 1600, p228 = 1750, deagle = 3400, elite = 3200, fiveseven = 3100,
    m3 = 4600, xm1014 = 8200,
    mac10 = 3600, tmp = 3800, mp5 = 4800, ump45 = 5200, p90 = 6900,
    galil = 8200, famas = 8800, ak47 = 9600, m4a1 = 11400, sg552 = 12400, aug = 12800,
    scout = 10800, awp = 23500, g3sg1 = 21500, sg550 = 19800, m249 = 18500,
}

-- Фильтр технических, бесполезных, кулаков, бомб и чит-пушек
E.WeaponExclude = {
    gmod_tool = true, gmod_camera = true, weapon_physgun = true, weapon_physcannon = true,
    weapon_fists = true, m9kr_fists = true, weapon_medkit = true, tacrp_medkit = true,
    laserpointer = true, remotecontroller = true,
    weapon_css_c4 = true, tacrp_c4_detonator = true, tacrp_riot_shield = true, m9kr_riotshield = true,
    arc9_eft_rangefinder = true, arc9_eft_throwable_kolbas = true, arc9_eft_f1_rd = true,
    arc9_eft_rsp30_white = true, arc9_eft_rsp30_blue = true, arc9_eft_rsp30_red = true,
    arc9_eft_rsp30_green = true, arc9_eft_rsp30_yellow = true, arc9_eft_rsp30_firework = true,
    m9kr_briefcase_nuke = true, m9kr_briefcase_bomb = true, m9kr_airstrike_designator = true,
    m9kr_holy_hand_grenade = true, m9kr_m16_signal_smoke = true, m9kr_stim_pack = true,
    m9kr_ied = true, m9kr_c4 = true, m9kr_timed_c4 = true, m9kr_claymore = true, m9kr_proximity_bomb = true,
}

E.HandGrenades = {
    weapon_frag = true,
    weapon_css_hegrenade = true, weapon_css_flashbang = true, weapon_css_smokegrenade = true,
    arc9_eft_m67 = true, arc9_eft_f1 = true, arc9_eft_f1_rd = true, arc9_eft_rgd5 = true, arc9_eft_rgo = true, arc9_eft_rgn = true,
    arc9_eft_v40 = true, arc9_eft_vog17 = true, arc9_eft_vog25 = true,
    arc9_eft_zarya = true, arc9_eft_m7290 = true, arc9_eft_m18 = true, arc9_eft_m18y = true, arc9_eft_rdg2b = true,
}

E.Launchers = {
    weapon_rpg = true, arc9_eft_rshg2 = true, arc9_eft_m32a1 = true, arc9_eft_fn40gl = true,
    tacrp_pa_m202 = true, tacrp_rpg7 = true, tacrp_m320 = true, tacrp_civ_m320 = true,
    tacrp_pa_m79 = true, tacrp_io_chinalake = true, tacrp_h_xm25 = true,
    m9kr_rpg7 = true, m9kr_at4 = true, m9kr_milkor_mgl = true, m9kr_m79_gl = true, m9kr_m320_gl = true, m9kr_xm25 = true,
}

local HAND_GRENADE_PRICES = {
    weapon_css_smokegrenade = 260, arc9_eft_rdg2b = 270, arc9_eft_m18 = 290, arc9_eft_m18y = 290,
    weapon_css_flashbang = 340, arc9_eft_zarya = 370, arc9_eft_m7290 = 410,
    arc9_eft_v40 = 480, weapon_frag = 490, weapon_css_hegrenade = 520,
    arc9_eft_rgd5 = 560, arc9_eft_f1 = 620, arc9_eft_f1_rd = 690, arc9_eft_m67 = 680,
    arc9_eft_vog17 = 690, arc9_eft_vog25 = 720, arc9_eft_rgn = 790, arc9_eft_rgo = 840,
}

local EXCLUDE_BASES = {
    arc9_base = false, -- у arc9_eft_rangefinder он отдельный, остальные наследованы
}

function E.IsAllowedTraderPack(cls, sw)
    if not isstring(cls) or cls == "" then return false end
    local cl = string.lower(cls)
    if string.StartWith(cl, "weapon_css_") or string.StartWith(cl, "arc9_eft_") or string.StartWith(cl, "mg_") then
        return true
    end
    local cat = tostring(sw and sw.Category or "")
    if cat == "Counter-Strike: Source" or cat == "ARC9 - Escape From Tarkov" or cat == "Modern Warfare" then
        return true
    end
    return false
end

function E.GetPackLabel(cls, sw)
    local cl = string.lower(tostring(cls or ""))
    local cat = tostring(sw and sw.Category or "")
    if string.StartWith(cl, "weapon_css_") or cat == "Counter-Strike: Source" then return "CS:S" end
    if string.StartWith(cl, "arc9_eft_") or cat == "ARC9 - Escape From Tarkov" then return "EFT" end
    if string.StartWith(cl, "mg_") or cat == "Modern Warfare" then return "MW" end
    return "HL2"
end

function E.IsHandGrenade(cls, sw)
    if not isstring(cls) or cls == "" then return false end
    local cl = string.lower(cls)
    if E.Launchers[cl] then return false end
    if E.HandGrenades[cl] then return true end
    local baseLow = string.lower(tostring(sw and sw.Base or ""))
    if string.find(baseLow, "grenade_base", 1, true) or string.find(baseLow, "nade_base", 1, true) or string.find(baseLow, "base_nade", 1, true) then
        return true
    end
    return false
end

function E.IsExcludedWeapon(cls, sw)
    if not isstring(cls) or cls == "" then return true end
    local cl = string.lower(cls)
    if E.WeaponExclude[cl] then return true end
    if string.find(cl, "^gmod_") or string.find(cl, "_base$") or string.find(cl, "^arc9_eft_rsp30_") then return true end
    if string.find(cl, "fist", 1, true) or string.find(cl, "detonator", 1, true)
       or string.find(cl, "kolbas", 1, true) or string.find(cl, "rangefinder", 1, true) then
        return true
    end
    if cl == "mg_base" or cl == "arc9_base" or cl == "arc9_eft_base" or cl == "arc9_uplp_base"
       or cl == "tacrp_base" or cl == "tacrp_base_nade" or cl == "tacrp_base_knife"
       or cl == "m9kr_gun_base" or cl == "m9kr_scoped_base" or cl == "m9kr_shotty_base"
       or cl == "m9kr_nade_base" or cl == "m9kr_melee_base" or cl == "m9kr_bomb_base"
       or cl == "m9kr_remote_det_base" or cl == "weapon_css_base" then
        return true
    end
    if sw then
        if sw.AdminOnly then return true end
        local cat = tostring(sw.Category or "")
        if cat == "Wiremod" then return true end
        local nameLow = string.lower(tostring(sw.PrintName or ""))
        if string.find(nameLow, "кулак", 1, true) or string.find(nameLow, "#weapon_fists", 1, true) then return true end
        if sw.Base and EXCLUDE_BASES[sw.Base] then return true end
    end
    return false
end

local TIER_STATS = {
    melee   = { slot = "melee",   w = 1, h = 2, weight = 0.8 },
    pistol  = { slot = "pistol",  w = 2, h = 1, weight = 1.1 },
    smg     = { slot = "primary", w = 3, h = 2, weight = 2.6 },
    shotgun = { slot = "primary", w = 4, h = 2, weight = 3.4 },
    rifle   = { slot = "primary", w = 4, h = 2, weight = 3.6 },
    mg      = { slot = "primary", w = 5, h = 2, weight = 6.8 },
    sniper  = { slot = "primary", w = 5, h = 2, weight = 5.2 },
    nade    = { slot = "primary", w = 4, h = 2, weight = 6.5 },
    utility = { slot = "none",    w = 2, h = 2, weight = 1.0 },
}

local HL2_DEFAULTS = {
    weapon_crowbar    = { name = "Монтировка", tier = "melee",   price = 520,   model = "models/weapons/w_crowbar.mdl" },
    weapon_stunstick  = { name = "Дубинка",    tier = "melee",   price = 780,   model = "models/weapons/w_stunbaton.mdl" },
    weapon_zdf_medbag = { name = "Медсумка",   tier = "utility", price = 1650,  model = "models/weapons/w_medkit.mdl", slot = "melee", w = 2, h = 2, weight = 1.5 },
    weapon_pistol     = { name = "9mm Pistol", tier = "pistol",  price = 1400,  model = "models/weapons/w_pistol.mdl" },
    weapon_357        = { name = "Револьвер .357", tier = "pistol", price = 3400, model = "models/weapons/w_357.mdl" },
    weapon_smg1       = { name = "SMG1",       tier = "smg",     price = 4200,  model = "models/weapons/w_smg1.mdl" },
    weapon_shotgun    = { name = "Дробовик SPAS", tier = "shotgun", price = 6800, model = "models/weapons/w_shotgun.mdl" },
    weapon_ar2        = { name = "Pulse Rifle AR2", tier = "rifle", price = 12800, model = "models/weapons/w_irifle.mdl" },
    weapon_crossbow   = { name = "Арбалет",    tier = "sniper",  price = 11500, model = "models/weapons/w_crossbow.mdl" },
    weapon_rpg        = { name = "РПГ-7",      tier = "nade",    price = 22000, model = "models/weapons/w_rocket_launcher.mdl" },
    weapon_frag       = { name = "Граната",    tier = "nade",    price = 490,   slot = "none", w = 1, h = 1, weight = 0.45, model = "models/weapons/w_grenade.mdl" },
}

-- Точные габариты/слот/вес для компактных револьверов, пистолетов и обрезов (перебивают кривые sw.Category)
local WEP_OVERRIDES = {
    arc9_eft_aps        = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.02 },
    arc9_eft_apb        = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.15 },
    arc9_eft_cr200ds    = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 0.70 },
    arc9_eft_cr50ds     = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 0.90 },
    arc9_eft_rsh12      = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 2.20 },
    arc9_eft_deagle_l5  = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.75 },
    arc9_eft_deagle_l6  = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.90 },
    arc9_eft_deagle_xix = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 2.00 },
    arc9_eft_uzi_pro    = { tier = "smg",    slot = "pistol", w = 2, h = 2, weight = 1.65 },
    mg_deagle           = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.90 },
    mg_357              = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.15 },
    weapon_css_deagle   = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.90 },
    m9kr_markxix_deagle = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 2.00 },
    m9kr_mr96           = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.25 },
    tacrp_mr96          = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.25 },
    tacrp_pa_python     = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.20 },
    m9kr_model500       = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 2.05 },
    m9kr_model_3        = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.10 },
    m9kr_raging_bull    = { tier = "pistol", slot = "pistol", w = 2, h = 1, weight = 1.65 },
}

local wepDefCache = {}

local function cssLookup(cls)
    if not CSS_CFG or not CSS_CFG.Items then return nil end
    for k, it in pairs(CSS_CFG.Items) do
        if it.class == cls then return k, it end
    end
    return nil
end

function E.IsWeaponItem(id)
    return isstring(id) and string.sub(id, 1, 4) == "wep:"
end

function E.WeaponClassOf(id)
    return E.IsWeaponItem(id) and string.sub(id, 5) or nil
end

function E.MakeWeaponItemId(cls)
    return "wep:" .. tostring(cls or "")
end

local function guessTierFromBaseAndCat(cls, sw)
    if not sw then return nil end
    local base = string.lower(tostring(sw.Base or ""))
    local cat  = string.lower(tostring(sw.Category or ""))
    if string.find(base, "knife", 1, true) or string.find(base, "melee", 1, true) then return "melee" end
    if string.find(base, "nade", 1, true) or string.find(base, "grenade", 1, true) then return "nade" end
    if string.find(base, "shotty", 1, true) or string.find(cat, "shotgun", 1, true) then return "shotgun" end
    if string.find(cat, "handgun", 1, true) or string.find(cat, "pistol", 1, true) then return "pistol" end
    if string.find(cat, "submachine", 1, true) or string.find(cat, "smg", 1, true) then return "smg" end
    if string.find(cat, "sniper", 1, true) or string.find(base, "scoped", 1, true) then return "sniper" end
    if string.find(cat, "machine gun", 1, true) or string.find(cat, "lmg", 1, true) then return "mg" end
    return nil
end

function E.GetWeaponDef(cls)
    if not isstring(cls) or cls == "" then return nil end
    if wepDefCache[cls] then return wepDefCache[cls] end

    local sw = (weapons and weapons.Get and weapons.Get(cls)) or (weapons and weapons.GetStored and weapons.GetStored(cls)) or nil
    local hl = HL2_DEFAULTS[cls]
    local cssKey, cssIt = cssLookup(cls)

    local tier = (hl and hl.tier) or nil
    if not tier and cssIt then
        local c = cssIt.category
        tier = (c == "pistols" and "pistol") or (c == "smgs" and "smg") or (c == "shotguns" and "shotgun")
            or (c == "rifles" and "rifle") or (c == "mg" and "mg") or "rifle"
    end
    local price
    if hl then
        price = hl.price
    elseif cssKey and E.CSSTraderPrices[cssKey] then
        price = E.CSSTraderPrices[cssKey]
    elseif ZDF.BuyPrice then
        price, tier = ZDF.BuyPrice(sw or { ClassName = cls }, cls)
    else
        price, tier = 1200, "rifle"
    end
    tier = tier or guessTierFromBaseAndCat(cls, sw) or "rifle"
    local st = TIER_STATS[tier] or TIER_STATS.rifle

    -- Особый случай: ручные гранаты, гранатомёты и ближний бой (CS:S / ARC9 EFT / MW)
    local baseLow = string.lower(tostring(sw and sw.Base or ""))
    local clLow = string.lower(cls)
    local isHandNade = E.IsHandGrenade(cls, sw)
    local isLauncher = E.Launchers[clLow] or false
    local isMelee = (not isHandNade and not isLauncher) and (tier == "melee" or string.find(baseLow, "melee", 1, true) or string.find(baseLow, "knife", 1, true) or string.find(clLow, "melee", 1, true) or clLow == "weapon_css_knife")

    local slot = (hl and hl.slot) or st.slot
    local wCells, hCells, wt = (hl and hl.w) or st.w, (hl and hl.h) or st.h, (hl and hl.weight) or st.weight

    local ov = WEP_OVERRIDES[clLow]
    if ov and not isHandNade and not isLauncher and not isMelee then
        tier = ov.tier
        slot = ov.slot
        wCells = ov.w
        hCells = ov.h
        wt = ov.weight
        if ZDF.BuyRanges and ZDF.BuyRanges[tier] and price and (price > ZDF.BuyRanges[tier][2] or price < ZDF.BuyRanges[tier][1]) then
            local r = ZDF.BuyRanges[tier]
            local h = (tonumber(util.CRC(clLow)) or 0) % 1000
            price = math.floor((r[1] + (r[2] - r[1]) * (h / 999)) / 5 + 0.5) * 5
        end
    end

    local maxStk = 1
    if isHandNade then
        tier = "grenade"
        slot = "none"
        wCells, hCells, wt = 1, 1, 0.35
        maxStk = 4
        price = HAND_GRENADE_PRICES[clLow] or 560
    elseif isLauncher then
        tier = "nade"
        slot = "primary"
        wCells, hCells, wt = 4, 2, 5.5
        price = math.max(price or 19000, 16000)
    elseif isMelee then
        tier = "melee"
        slot = "melee"
        wCells, hCells, wt = 1, 2, 0.8
        if not hl then price = math.Clamp(math.floor(tonumber(price) or 1100), 650, 2200) end
    end

    local rawName = (hl and hl.name) or (cssIt and (cssIt.short or cssIt.name)) or (sw and sw.PrintName) or cls
    if CLIENT and language and language.GetPhrase then rawName = language.GetPhrase(rawName) end
    local mdlPath = (hl and hl.model) or (cssIt and cssIt.model) or (sw and sw.WorldModel) or (cssIt and cssIt.fallbackModel) or (isHandNade and "models/weapons/w_grenade.mdl" or "models/weapons/w_smg1.mdl")
    if not isstring(mdlPath) or mdlPath == "" then mdlPath = isHandNade and "models/weapons/w_grenade.mdl" or "models/weapons/w_smg1.mdl" end

    -- ARC9 и MW Base хранят калибр в sw.Ammo, а TacRP/M9K:R/HL2/CS:S — в sw.Primary.Ammo
    local ammoName = (cssIt and cssIt.ammo)
        or (sw and sw.Ammo)
        or (sw and sw.Primary and sw.Primary.Ammo)
        or ""
    if not isstring(ammoName) or ammoName == "none" then ammoName = "" end
    if isHandNade and ammoName == "" then
        if clLow == "weapon_css_hegrenade" then ammoName = "css_hegrenade"
        elseif clLow == "weapon_css_flashbang" then ammoName = "css_flashbang"
        elseif clLow == "weapon_css_smokegrenade" then ammoName = "css_smokegrenade"
        else ammoName = "Grenade" end
    end

    local clipSize = (cssIt and tonumber(cssIt.clip))
        or (sw and tonumber(sw.ClipSize))
        or (sw and sw.Primary and tonumber(sw.Primary.ClipSize))
        or 0

    local packLbl = E.GetPackLabel(cls, sw)
    local calInfo = (not isHandNade and not isMelee and E.ResolveWeaponCaliber) and E.ResolveWeaponCaliber(cls, sw, cssIt, tier, ammoName) or nil
    local descStr
    if isHandNade then
        descStr = packLbl .. " • Граната • [ПКМ / 2×клик]: взять в слот [9]"
    elseif isMelee then
        descStr = packLbl .. " • Ближний бой"
    elseif isLauncher then
        local lCal = (calInfo and calInfo.realCal) or "RPG"
        local lInfo = (clLow == "arc9_eft_rshg2" or clLow == "m9kr_at4") and "одноразовый" or ("зарядов: " .. tostring((calInfo and calInfo.clipSize) or clipSize))
        descStr = packLbl .. " • Гранатомёт • " .. lCal .. " (" .. lInfo .. ")"
    elseif calInfo then
        local isRevolver = (clLow == "arc9_eft_cr200ds" or clLow == "arc9_eft_cr50ds" or clLow == "arc9_eft_rsh12"
            or clLow == "arc9_eft_mts255" or clLow == "weapon_357" or clLow == "mg_357"
            or string.find(clLow, "python", 1, true) or string.find(clLow, "mr96", 1, true)
            or string.find(clLow, "model500", 1, true) or string.find(clLow, "model_3", 1, true)
            or string.find(clLow, "raging_bull", 1, true))
        local magHint = calInfo.isTube and (isRevolver and "барабан (россыпь [R])" or "трубчатый (россыпь [R])") or ("маг. " .. calInfo.clipSize .. " патр.")
        descStr = packLbl .. " • " .. calInfo.realCal .. " • " .. magHint
    else
        local ammoBoxId = ammoName ~= "" and E.AmmoItemForAmmoName(ammoName) or nil
        local ammoBoxDef = ammoBoxId and E.Items[ammoBoxId] or nil
        local ammoHint = ammoBoxDef and (" • Коробка: " .. ammoBoxDef.name) or (ammoName ~= "" and (" • " .. ammoName) or "")
        descStr = packLbl .. " • " .. (ZDF.BuyTierNames and ZDF.BuyTierNames[tier] or tier) .. ammoHint
    end

    local sptWep = (E.SPT_WEPS and E.SPT_WEPS[clLow]) or nil
    local finalPrice = math.max(50, math.floor(tonumber(price) or 4800))
    local hasExplicit = ZDF.HasExplicitWeaponPrice and ZDF.HasExplicitWeaponPrice(clLow)
    if sptWep and not hasExplicit and not isHandNade and not isMelee and not isLauncher and (sptWep[2] or 0) > 0 then
        local rRange = ZDF.BuyRanges and ZDF.BuyRanges[tier] or nil
        if rRange then
            local sptUsd = math.Clamp(sptWep[2] / 3.2, rRange[1], rRange[2])
            finalPrice = math.floor((finalPrice * 0.75 + sptUsd * 0.25) / 50 + 0.5) * 50
        end
    end

    local def = {
        id        = "wep:" .. cls,
        cls       = cls,
        name      = tostring(rawName),
        cat       = "weapon",
        traderCat = isHandNade and "grenade" or (isMelee and "melee" or "weapon"),
        pack      = packLbl,
        isGrenade = isHandNade,
        isLauncher = isLauncher,
        eftRarity = sptWep and sptWep[3] or 1,
        eftRub    = sptWep and sptWep[2] or 0,
        slot      = slot,
        tierKey   = tier,
        w         = wCells,
        h         = hCells,
        weight    = wt,
        price     = finalPrice,
        maxStack  = maxStk,
        model     = mdlPath,
        ammoName  = ammoName,
        clipSize  = (calInfo and calInfo.clipSize) or clipSize,
        realCal   = calInfo and calInfo.realCal or nil,
        boxId     = calInfo and calInfo.boxId or nil,
        isTube    = calInfo and calInfo.isTube or false,
        magW      = calInfo and calInfo.magW or 1,
        magH      = calInfo and calInfo.magH or 2,
        magWeight = calInfo and calInfo.magWeight or 0.28,
        magPrice  = calInfo and calInfo.magPrice or 75,
        desc      = descStr,
    }
    if sw or hl or cssIt then wepDefCache[cls] = def end
    return def
end

function E.GetDef(id)
    if not isstring(id) or id == "" then return nil end
    if E.Items[id] then return E.Items[id] end
    if E.IsWeaponItem(id) then return E.GetWeaponDef(E.WeaponClassOf(id)) end
    if E.IsMagItem and E.IsMagItem(id) then return E.GetMagDef(id) end
    if E.Atts and E.Atts.IsAttItem and E.Atts.IsAttItem(id) then return E.Atts.GetDef(id) end
    return nil
end

function E.GetUnitWeight(item)
    if not istable(item) then return 0 end
    local d = E.GetDef(item.id)
    if not d then return 0 end
    local w
    if d.cat == "ammo" then
        w = (d.weight or 0.02) * math.max(1, tonumber(item.amt) or 1)
    elseif d.cat == "mag" then
        w = (d.weight or 0.25) + math.max(0, tonumber(item.magAmmo) or 0) * 0.014
    else
        w = (d.weight or 0.2) * math.max(1, tonumber(item.amt) or 1)
    end
    if istable(item.gearMods) then
        for _, modId in pairs(item.gearMods) do
            local md = (isstring(modId) and modId ~= "") and E.GetDef(modId) or nil
            if md then w = w + (tonumber(md.weight) or 0) end
        end
    end
    return w
end

function E.GetItemValue(item)
    if not istable(item) then return 0 end
    local d = E.GetDef(item.id)
    if not d then return 0 end
    local base = math.floor((d.price or 0) * math.max(1, tonumber(item.amt) or 1))
    if E.IsWeaponItem(item.id) and istable(item.atts) and E.Atts and E.Atts.CalcModsValue then
        local mv = E.Atts.CalcModsValue(E.WeaponClassOf(item.id), item.atts)
        base = base + (mv or 0)
    end
    if istable(item.gearMods) then
        for _, modId in pairs(item.gearMods) do
            local md = (isstring(modId) and modId ~= "") and E.GetDef(modId) or nil
            if md then base = base + math.floor(tonumber(md.price) or 0) end
        end
    end
    if istable(item.inner) and istable(item.inner.items) then
        for _, sub in ipairs(item.inner.items) do
            base = base + E.GetItemValue(sub)
        end
    end
    return base
end

-- Таблица баллистической и ударной защиты по классам EFT (вместо ванильного HL2 HEV!)
-- Пули держатся строго по классам (30–84%); ближние удары зомби снижаются умеренно (12–52%),
-- т.к. когти/укусы рвут по краям пластин и незащищённым зонам, а не отражаются как пуля на 88%.
E.ARMOR_CLASS_STATS = {
    [1] = { bulletReduce = 0.30, meleeReduce = 0.12, meleeWear = 3.20, bulletWear = 0.42 },
    [2] = { bulletReduce = 0.42, meleeReduce = 0.20, meleeWear = 2.60, bulletWear = 0.32 },
    [3] = { bulletReduce = 0.54, meleeReduce = 0.28, meleeWear = 2.00, bulletWear = 0.24 },
    [4] = { bulletReduce = 0.66, meleeReduce = 0.36, meleeWear = 1.45, bulletWear = 0.17 },
    [5] = { bulletReduce = 0.76, meleeReduce = 0.44, meleeWear = 1.05, bulletWear = 0.12 },
    [6] = { bulletReduce = 0.84, meleeReduce = 0.52, meleeWear = 0.80, bulletWear = 0.08 },
}

function E.GetArmorClass(def)
    if not def then return 2 end
    if tonumber(def.armorClass) then return math.Clamp(math.floor(tonumber(def.armorClass)), 1, 6) end
    local s = tostring(def.name or "") .. " " .. tostring(def.desc or "")
    local c = string.match(s, "(%d)%s*кл%.")
    if c then return math.Clamp(tonumber(c) or 2, 1, 6) end
    local a = tonumber(def.armor) or 0
    if a >= 130 then return 6
    elseif a >= 100 then return 5
    elseif a >= 76 then return 4
    elseif a >= 54 then return 3
    end
    return 2
end

-- Кастомные PNG-иконки для лута и патронов + 54 текстуры 3D-моделей (загрузка клиентам в мультиплеере)
if SERVER then
    for _, fn in ipairs({
        "materials/zdf_extract/icons/loot_bolts.png",
        "materials/zdf_extract/icons/loot_tape.png",
        "materials/zdf_extract/icons/loot_wire.png",
        "materials/zdf_extract/icons/loot_reagent.png",
        "materials/zdf_extract/icons/loot_dogtag.png",
        "materials/zdf_extract/icons/loot_gpu.png",
        "materials/zdf_extract/icons/loot_cpu.png",
        "materials/zdf_extract/icons/loot_usb.png",
        "materials/zdf_extract/icons/loot_radio.png",
        "materials/zdf_extract/icons/loot_pda.png",
        "materials/zdf_extract/icons/loot_decoder.png",
        "materials/zdf_extract/icons/loot_satphone.png",
        "materials/zdf_extract/icons/loot_blackbox.png",
        "materials/zdf_extract/icons/loot_ledx_proxy.png",
        "materials/zdf_extract/icons/loot_gold_watch.png",
        "materials/zdf_extract/icons/loot_combine_core.png",
        "materials/zdf_extract/icons/loot_filter.png",
        "materials/zdf_extract/icons/loot_batteries.png",
        "materials/zdf_extract/icons/loot_spray.png",
        "materials/zdf_extract/icons/loot_wrench.png",
        "materials/zdf_extract/icons/tool_speedloader.png",
        "materials/zdf_extract/icons/ammo_545x39.png",
        "materials/zdf_extract/icons/ammo_556x45.png",
        "materials/zdf_extract/icons/ammo_300blk.png",
        "materials/zdf_extract/icons/ammo_366tkm.png",
        "materials/zdf_extract/icons/ammo_127x55.png",
        "materials/zdf_extract/icons/ammo_68x51.png",
        "materials/zdf_extract/icons/ammo_50bmg.png",
        "materials/zdf_extract/icons/ammo_12x70.png",
        "materials/zdf_extract/icons/ammo_338lm.png",
        "materials/zdf_extract/icons/ammo_357.png",
        "materials/zdf_extract/icons/ammo_45acp.png",
        "materials/zdf_extract/icons/ammo_46x30.png",
        "materials/zdf_extract/icons/ammo_50ae.png",
        "materials/zdf_extract/icons/ammo_57x28.png",
        "materials/zdf_extract/icons/ammo_762x39.png",
        "materials/zdf_extract/icons/ammo_762x51.png",
        "materials/zdf_extract/icons/ammo_762x54r.png",
        "materials/zdf_extract/icons/ammo_9x18.png",
        "materials/zdf_extract/icons/ammo_9x19.png",
        "materials/zdf_extract/icons/ammo_9x39.png",
        "materials/zdf_extract/icons/ammo_20x70.png",
        "materials/zdf_extract/icons/ammo_23x75.png",
        "materials/zdf_extract/icons/ammo_308me.png",
        "materials/zdf_extract/icons/ammo_40x46.png",
        "materials/zdf_extract/icons/ammo_58x42.png",
        "materials/zdf_extract/icons/ammo_762x25.png",
        "materials/zdf_extract/icons/ammo_93x64.png",
        "materials/zdf_extract/icons/ammo_9x21.png",
        "materials/zdf_extract/icons/eft/ar_slick.png",
        "materials/zdf_extract/icons/eft/cr_bankrobber.png",
        "materials/zdf_extract/icons/eft/cr_tarzan.png",
        "materials/zdf_extract/icons/eft/item_analgin_loot.png",
        "materials/zdf_extract/icons/eft/item_automedkit_loot.png",
        "materials/zdf_extract/icons/eft/item_bandage_army_loot.png",
        "materials/zdf_extract/icons/eft/item_bandage_med_loot.png",
        "materials/zdf_extract/icons/eft/item_barter_flam_gasoline.png",
        "materials/zdf_extract/icons/eft/item_car_battery.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_6b13_digital.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_6b2.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_6b23_digital.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_6b34.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_custom_hexgrid.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_def2.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_gjel.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_iotv_1.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_kirasa.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_korundvm.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_module_3m.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_paca.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_redut_m.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_trooper.png",
        "materials/zdf_extract/icons/eft/item_equipment_armor_un.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_6sh118.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_baselardwild.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_betav2.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_blackjack.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_daypack.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_f4terminator.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_mech.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_molle.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_pilgrim.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_sportbag.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_sso.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_tactical.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_trizip.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_vkbo.png",
        "materials/zdf_extract/icons/eft/item_equipment_backpack_wartech.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_6b47.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_achhc_black.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_altyn.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_crye_airframe_tan.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_diamond_age_bastion.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_lshz.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_maska_1sh.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_opscore_fast_black.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_ssh-68.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_team_wendy_exfil_black.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_ulach_black.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_un.png",
        "materials/zdf_extract/icons/eft/item_equipment_helmet_vulkan_5.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_alpha.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_beltab.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_blackrock.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_carriertactec.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_commando.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_cryeavs.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_d3crx.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_mk3.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_triton.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_tv110.png",
        "materials/zdf_extract/icons/eft/item_equipment_rig_vestwild.png",
        "materials/zdf_extract/icons/eft/item_food_beefstew_loot.png",
        "materials/zdf_extract/icons/eft/item_golden_star_balm_loot.png",
        "materials/zdf_extract/icons/eft/item_grizzly_loot.png",
        "materials/zdf_extract/icons/eft/item_ibuprofen_loot.png",
        "materials/zdf_extract/icons/eft/item_ifak_loot.png",
        "materials/zdf_extract/icons/eft/item_info_intelligence.png",
        "materials/zdf_extract/icons/eft/item_medkit_loot.png",
        "materials/zdf_extract/icons/eft/item_meds_salewa_loot.png",
        "materials/zdf_extract/icons/eft/item_morphine_loot.png",
        "materials/zdf_extract/icons/eft/item_mre_loot.png",
        "materials/zdf_extract/icons/eft/item_stimulator_adrenaline_loot.png",
        "materials/zdf_extract/icons/eft/item_stimulator_propital_loot.png",
        "materials/zdf_extract/icons/eft/item_stimulator_sj6_loot.png",
        "materials/zdf_extract/icons/eft/nvg_alfa_pnv-10t.png",
        "materials/zdf_extract/icons/eft/nvg_l3_gpnvg-18_anvis.png",
        "materials/zdf_extract/icons/eft/thermal_spi_t7.png",
        "materials/zdf_extract/icons/eft/weapon_grenade_f1_container.png",
    }) do
        resource.AddSingleFile(fn)
    end
    for _, mn in ipairs({
        "brass", "bullet_copper", "card_stripe", "cardboard", "chrome", "copper",
        "copper_dark", "glass_clear", "glass_teal", "hazard", "lab_cap", "lab_label",
        "polymer_dark", "polymer_olive", "safety_orange", "spool_dark", "spool_rim",
        "steel", "steel_dark", "steel_warm", "tag_metal", "tag_rubber", "tape_edge", "tape_silver",
        "ammo_127x55_body", "ammo_127x55_case", "ammo_127x55_label", "ammo_127x55_tip", "ammo_300blk_body",
        "ammo_300blk_case", "ammo_300blk_label", "ammo_300blk_tip", "ammo_366tkm_body", "ammo_366tkm_case",
        "ammo_366tkm_label", "ammo_366tkm_tip", "ammo_50bmg_body", "ammo_50bmg_case", "ammo_50bmg_label",
        "ammo_50bmg_tip", "ammo_545x39_body", "ammo_545x39_case", "ammo_545x39_label", "ammo_545x39_tip",
        "ammo_556x45_body", "ammo_556x45_case", "ammo_556x45_label", "ammo_556x45_tip", "ammo_68x51_body",
        "ammo_68x51_case", "ammo_68x51_label", "ammo_68x51_tip", "ammo_latch", "ammo_tray_dark",
        "ammo_12x70_body", "ammo_12x70_case", "ammo_12x70_label", "ammo_12x70_tip", "ammo_338lm_body",
        "ammo_338lm_case", "ammo_338lm_label", "ammo_338lm_tip", "ammo_357_body", "ammo_357_case",
        "ammo_357_label", "ammo_357_tip", "ammo_45acp_body", "ammo_45acp_case", "ammo_45acp_label",
        "ammo_45acp_tip", "ammo_46x30_body", "ammo_46x30_case", "ammo_46x30_label", "ammo_46x30_tip",
        "ammo_50ae_body", "ammo_50ae_case", "ammo_50ae_label", "ammo_50ae_tip", "ammo_57x28_body",
        "ammo_57x28_case", "ammo_57x28_label", "ammo_57x28_tip", "ammo_762x39_body", "ammo_762x39_case",
        "ammo_762x39_label", "ammo_762x39_tip", "ammo_762x51_body", "ammo_762x51_case", "ammo_762x51_label",
        "ammo_762x51_tip", "ammo_762x54r_body", "ammo_762x54r_case", "ammo_762x54r_label", "ammo_762x54r_tip",
        "ammo_9x18_body", "ammo_9x18_case", "ammo_9x18_label", "ammo_9x18_tip", "ammo_9x19_body",
        "ammo_9x19_case", "ammo_9x19_label", "ammo_9x19_tip", "ammo_9x39_body", "ammo_9x39_case",
        "ammo_9x39_label", "ammo_9x39_tip", "ammo_shell_brass",
        "ammo_20x70_body", "ammo_20x70_case", "ammo_20x70_label", "ammo_20x70_tip",
        "ammo_23x75_body", "ammo_23x75_case", "ammo_23x75_label", "ammo_23x75_tip",
        "ammo_308me_body", "ammo_308me_case", "ammo_308me_label", "ammo_308me_tip",
        "ammo_40x46_body", "ammo_40x46_case", "ammo_40x46_label", "ammo_40x46_tip",
        "ammo_58x42_body", "ammo_58x42_case", "ammo_58x42_label", "ammo_58x42_tip",
        "ammo_762x25_body", "ammo_762x25_case", "ammo_762x25_label", "ammo_762x25_tip",
        "ammo_93x64_body", "ammo_93x64_case", "ammo_93x64_label", "ammo_93x64_tip",
        "ammo_9x21_body", "ammo_9x21_case", "ammo_9x21_label", "ammo_9x21_tip",
    }) do
        resource.AddSingleFile("materials/models/zdf_extract/loot/" .. mn .. ".vmt")
        resource.AddSingleFile("materials/models/zdf_extract/loot/" .. mn .. ".vtf")
    end
end

if SERVER then
    -- Оригинальные прозрачные PNG из SPT 4.1.6 Icon Cache (23 предмета + 123 ствола)
    for _, fn in ipairs({
        "spt416_ammo_rpg.png",
        "spt416_arm_bagarii.png",
        "spt416_arm_thor.png",
        "spt416_bp_pillbox.png",
        "spt416_bp_rush100.png",
        "spt416_food_beer.png",
        "spt416_food_iskra.png",
        "spt416_food_juice.png",
        "spt416_food_milk.png",
        "spt416_food_pickles.png",
        "spt416_food_sausage.png",
        "spt416_food_vodka.png",
        "spt416_food_water.png",
        "spt416_helm_killa.png",
        "spt416_helm_kiver.png",
        "spt416_helm_ryst.png",
        "spt416_loot_comtac.png",
        "spt416_loot_gpu.png",
        "spt416_loot_tagilla.png",
        "spt416_med_army.png",
        "spt416_med_orange.png",
        "spt416_rig_ikea.png",
        "spt416_rig_lbt1961.png",
    }) do
        resource.AddSingleFile("materials/zdf_extract/icons/eft/" .. fn)
    end
    for _, wcls in ipairs({
        "arc9_eft_9a91",
        "arc9_eft_aa12",
        "arc9_eft_ai_axmc",
        "arc9_eft_adar15",
        "arc9_eft_ak101",
        "arc9_eft_ak102",
        "arc9_eft_ak103",
        "arc9_eft_ak104",
        "arc9_eft_ak105",
        "arc9_eft_ak12",
        "arc9_eft_ak50",
        "arc9_eft_ak74",
        "arc9_eft_ak74m",
        "arc9_eft_akm",
        "arc9_eft_akms",
        "arc9_eft_aks74",
        "arc9_eft_aks74u",
        "arc9_eft_apb",
        "arc9_eft_aps",
        "arc9_eft_ash12",
        "arc9_eft_aug",
        "arc9_eft_auga1",
        "arc9_eft_avt",
        "arc9_eft_cr50ds",
        "arc9_eft_deagle_l5",
        "arc9_eft_deagle_l6",
        "arc9_eft_deagle_xix",
        "arc9_eft_dvl10",
        "arc9_eft_fn57",
        "arc9_eft_fn_p90",
        "arc9_eft_g28",
        "arc9_eft_g36",
        "arc9_eft_glock17",
        "arc9_eft_glock18c",
        "arc9_eft_glock19x",
        "arc9_eft_hk416",
        "arc9_eft_kedr",
        "arc9_eft_ks23",
        "arc9_eft_m1911",
        "arc9_eft_m1a",
        "arc9_eft_m32a1",
        "arc9_eft_m3super90",
        "arc9_eft_m45",
        "arc9_eft_m4a1",
        "arc9_eft_m590",
        "arc9_eft_m60e4",
        "arc9_eft_m60e6",
        "arc9_eft_m700",
        "arc9_eft_m870",
        "arc9_eft_m9a3",
        "arc9_eft_mcx",
        "arc9_eft_mdr",
        "arc9_eft_mdr556",
        "arc9_eft_mk18_mjolnir",
        "arc9_eft_mk47_mutant",
        "arc9_eft_mosin_infantry",
        "arc9_eft_mosin_sniper",
        "arc9_eft_mp18",
        "arc9_eft_mp443",
        "arc9_eft_mp5",
        "arc9_eft_mp5k",
        "arc9_eft_mp7a1",
        "arc9_eft_mp7a2",
        "arc9_eft_mp9",
        "arc9_eft_mp9n",
        "arc9_eft_mpx",
        "arc9_eft_mr133",
        "arc9_eft_mr153",
        "arc9_eft_mr155",
        "arc9_eft_mr43",
        "arc9_eft_mr43_sawedoff",
        "arc9_eft_mts255",
        "arc9_eft_p226r",
        "arc9_eft_pb",
        "arc9_eft_pkm",
        "arc9_eft_pkp",
        "arc9_eft_pl15",
        "arc9_eft_pm",
        "arc9_eft_pp1901",
        "arc9_eft_ppsh41",
        "arc9_eft_rd704",
        "arc9_eft_rfb",
        "arc9_eft_rpd",
        "arc9_eft_rpk16",
        "arc9_eft_rsass",
        "arc9_eft_rsh12",
        "arc9_eft_rshg2",
        "arc9_eft_sa58",
        "arc9_eft_sag_ak545",
        "arc9_eft_saiga12fa",
        "arc9_eft_saiga12k",
        "arc9_eft_saiga9",
        "arc9_eft_sako_trg",
        "arc9_eft_scarh",
        "arc9_eft_scarl",
        "arc9_eft_scarx17",
        "arc9_eft_sks",
        "arc9_eft_sp81",
        "arc9_eft_spear",
        "arc9_eft_sr1mp",
        "arc9_eft_sr25",
        "arc9_eft_sr2m",
        "arc9_eft_stm9",
        "arc9_eft_sv98",
        "arc9_eft_svds",
        "arc9_eft_svt",
        "arc9_eft_t5000",
        "arc9_eft_toz106",
        "arc9_eft_tt33",
        "arc9_eft_tx15",
        "arc9_eft_ump",
        "arc9_eft_usp",
        "arc9_eft_uzi",
        "arc9_eft_uzi_pro",
        "arc9_eft_vector45",
        "arc9_eft_vector9",
        "arc9_eft_vpo101",
        "arc9_eft_vpo136",
        "arc9_eft_vpo209",
        "arc9_eft_vpo215",
    }) do
        resource.AddSingleFile("materials/zdf_extract/icons/eft_wep/" .. wcls .. ".png")
    end
end

-- Иконки для CS:S-стволов (стартовый Glock 17 и ходовые): у них не было записи
-- в таблице, живая 3D-иконка не запекалась, и ячейка оставалась пустой с одной
-- надписью. Только данные, рендер не меняется.
E.WEAPON_ICONS_CSS = {
    ["weapon_css_glock"]   = "materials/zdf_extract/icons/eft_wep/arc9_eft_glock17.png",
    ["weapon_css_usp"]     = "materials/zdf_extract/icons/eft_wep/arc9_eft_usp.png",
    ["weapon_css_p228"]    = "materials/zdf_extract/icons/eft_wep/arc9_eft_p226r.png",
    ["weapon_css_deagle"]  = "materials/zdf_extract/icons/eft_wep/arc9_eft_deagle_xix.png",
    ["weapon_css_m4a1"]    = "materials/zdf_extract/icons/eft_wep/arc9_eft_m4a1.png",
    ["weapon_css_ak47"]    = "materials/zdf_extract/icons/eft_wep/arc9_eft_akm.png",
    ["weapon_css_m3"]      = "materials/zdf_extract/icons/eft_wep/arc9_eft_m3super90.png",
    ["weapon_css_xm1014"]  = "materials/zdf_extract/icons/eft_wep/arc9_eft_m590.png",
    ["weapon_css_mac10"]   = "materials/zdf_extract/icons/eft_wep/arc9_eft_uzi.png",
    ["weapon_css_tmp"]     = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp9.png",
}

E.WEAPON_ICONS = {
    ["arc9_eft_9a91"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_9a91.png",
    ["arc9_eft_aa12"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_aa12.png",
    ["arc9_eft_adar15"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_adar15.png",
    ["arc9_eft_ai_axmc"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ai_axmc.png",
    ["arc9_eft_ak101"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak101.png",
    ["arc9_eft_ak102"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak102.png",
    ["arc9_eft_ak103"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak103.png",
    ["arc9_eft_ak104"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak104.png",
    ["arc9_eft_ak105"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak105.png",
    ["arc9_eft_ak12"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak12.png",
    ["arc9_eft_ak50"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak50.png",
    ["arc9_eft_ak74"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak74.png",
    ["arc9_eft_ak74m"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ak74m.png",
    ["arc9_eft_akm"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_akm.png",
    ["arc9_eft_akms"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_akms.png",
    ["arc9_eft_aks74"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_aks74.png",
    ["arc9_eft_aks74u"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_aks74u.png",
    ["arc9_eft_apb"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_apb.png",
    ["arc9_eft_aps"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_aps.png",
    ["arc9_eft_ash12"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ash12.png",
    ["arc9_eft_aug"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_aug.png",
    ["arc9_eft_auga1"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_auga1.png",
    ["arc9_eft_avt"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_avt.png",
    ["arc9_eft_cr50ds"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_cr50ds.png",
    ["arc9_eft_deagle_l5"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_deagle_l5.png",
    ["arc9_eft_deagle_l6"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_deagle_l6.png",
    ["arc9_eft_deagle_xix"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_deagle_xix.png",
    ["arc9_eft_dvl10"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_dvl10.png",
    ["arc9_eft_fn57"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_fn57.png",
    ["arc9_eft_fn_p90"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_fn_p90.png",
    ["arc9_eft_g28"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_g28.png",
    ["arc9_eft_g36"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_g36.png",
    ["arc9_eft_glock17"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_glock17.png",
    ["arc9_eft_glock18c"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_glock18c.png",
    ["arc9_eft_glock19x"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_glock19x.png",
    ["arc9_eft_hk416"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_hk416.png",
    ["arc9_eft_kedr"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_kedr.png",
    ["arc9_eft_ks23"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ks23.png",
    ["arc9_eft_m1911"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m1911.png",
    ["arc9_eft_m1a"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m1a.png",
    ["arc9_eft_m32a1"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m32a1.png",
    ["arc9_eft_m3super90"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m3super90.png",
    ["arc9_eft_m45"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m45.png",
    ["arc9_eft_m4a1"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m4a1.png",
    ["arc9_eft_m590"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m590.png",
    ["arc9_eft_m60e4"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m60e4.png",
    ["arc9_eft_m60e6"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m60e6.png",
    ["arc9_eft_m700"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m700.png",
    ["arc9_eft_m870"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m870.png",
    ["arc9_eft_m9a3"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_m9a3.png",
    ["arc9_eft_mcx"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mcx.png",
    ["arc9_eft_mdr"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mdr.png",
    ["arc9_eft_mdr556"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mdr556.png",
    ["arc9_eft_mk18_mjolnir"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mk18_mjolnir.png",
    ["arc9_eft_mk47_mutant"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mk47_mutant.png",
    ["arc9_eft_mosin_infantry"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mosin_infantry.png",
    ["arc9_eft_mosin_sniper"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mosin_sniper.png",
    ["arc9_eft_mp18"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp18.png",
    ["arc9_eft_mp443"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp443.png",
    ["arc9_eft_mp5"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp5.png",
    ["arc9_eft_mp5k"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp5k.png",
    ["arc9_eft_mp7a1"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp7a1.png",
    ["arc9_eft_mp7a2"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp7a2.png",
    ["arc9_eft_mp9"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp9.png",
    ["arc9_eft_mp9n"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mp9n.png",
    ["arc9_eft_mpx"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mpx.png",
    ["arc9_eft_mr133"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mr133.png",
    ["arc9_eft_mr153"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mr153.png",
    ["arc9_eft_mr155"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mr155.png",
    ["arc9_eft_mr43"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mr43.png",
    ["arc9_eft_mr43_sawedoff"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mr43_sawedoff.png",
    ["arc9_eft_mts255"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_mts255.png",
    ["arc9_eft_p226r"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_p226r.png",
    ["arc9_eft_pb"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pb.png",
    ["arc9_eft_pkm"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pkm.png",
    ["arc9_eft_pkp"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pkp.png",
    ["arc9_eft_pl15"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pl15.png",
    ["arc9_eft_pm"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pm.png",
    ["arc9_eft_pp1901"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_pp1901.png",
    ["arc9_eft_ppsh41"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ppsh41.png",
    ["arc9_eft_rd704"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rd704.png",
    ["arc9_eft_rfb"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rfb.png",
    ["arc9_eft_rpd"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rpd.png",
    ["arc9_eft_rpk16"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rpk16.png",
    ["arc9_eft_rsass"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rsass.png",
    ["arc9_eft_rsh12"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rsh12.png",
    ["arc9_eft_rshg2"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_rshg2.png",
    ["arc9_eft_sa58"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sa58.png",
    ["arc9_eft_sag_ak545"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sag_ak545.png",
    ["arc9_eft_saiga12fa"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_saiga12fa.png",
    ["arc9_eft_saiga12k"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_saiga12k.png",
    ["arc9_eft_saiga9"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_saiga9.png",
    ["arc9_eft_sako_trg"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sako_trg.png",
    ["arc9_eft_scarh"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_scarh.png",
    ["arc9_eft_scarl"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_scarl.png",
    ["arc9_eft_scarx17"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_scarx17.png",
    ["arc9_eft_sks"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sks.png",
    ["arc9_eft_sp81"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sp81.png",
    ["arc9_eft_spear"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_spear.png",
    ["arc9_eft_sr1mp"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sr1mp.png",
    ["arc9_eft_sr25"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sr25.png",
    ["arc9_eft_sr2m"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sr2m.png",
    ["arc9_eft_stm9"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_stm9.png",
    ["arc9_eft_sv98"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_sv98.png",
    ["arc9_eft_svds"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_svds.png",
    ["arc9_eft_svt"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_svt.png",
    ["arc9_eft_t5000"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_t5000.png",
    ["arc9_eft_toz106"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_toz106.png",
    ["arc9_eft_tt33"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_tt33.png",
    ["arc9_eft_tx15"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_tx15.png",
    ["arc9_eft_ump"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_ump.png",
    ["arc9_eft_usp"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_usp.png",
    ["arc9_eft_uzi"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_uzi.png",
    ["arc9_eft_uzi_pro"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_uzi_pro.png",
    ["arc9_eft_vector45"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vector45.png",
    ["arc9_eft_vector9"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vector9.png",
    ["arc9_eft_vpo101"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vpo101.png",
    ["arc9_eft_vpo136"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vpo136.png",
    ["arc9_eft_vpo209"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vpo209.png",
    ["arc9_eft_vpo215"] = "materials/zdf_extract/icons/eft_wep/arc9_eft_vpo215.png",
}

-- CS:S-иконки вливаем в основную таблицу: код иконок читает только E.WEAPON_ICONS
for _cls, _path in pairs(E.WEAPON_ICONS_CSS or {}) do
    E.WEAPON_ICONS[_cls] = _path
end

-- Определение 2D-иконки (если она УЖЕ есть у оружия/предмета — не трогаем!)
if CLIENT then
    local iconCache = {}
    function E.GetIconMaterial(def)
        if not def then return nil end
        if def.cat == "attachment" and E.Atts and E.Atts.GetIconMaterial then
            return E.Atts.GetIconMaterial(def)
        end
        if isstring(def.icon) and def.icon ~= "" then
            local ip = string.gsub(def.icon, "^materials/", "")
            if iconCache[ip] ~= nil then
                if iconCache[ip] then return iconCache[ip] end
            else
                local im = Material(ip, "smooth")
                if im and not im:IsError() then iconCache[ip] = im; return im end
                iconCache[ip] = false
            end
        end
        if isstring(def.iconFallback) and def.iconFallback ~= "" then
            local fb = string.gsub(def.iconFallback, "^materials/", "")
            if iconCache[fb] ~= nil then
                if iconCache[fb] then return iconCache[fb] end
            else
                local im = Material(fb, "smooth")
                if im and not im:IsError() then iconCache[fb] = im; return im end
                iconCache[fb] = false
            end
        end
        if not def.cls then return nil end
        local cls = def.cls
        if E.WEAPON_ICONS and E.WEAPON_ICONS[cls] then
            local wip = string.gsub(E.WEAPON_ICONS[cls], "^materials/", "")
            if iconCache[wip] ~= nil then return iconCache[wip] or nil end
            local wim = Material(wip, "smooth")
            if wim and not wim:IsError() then iconCache[wip] = wim; return wim end
            iconCache[wip] = false
        end
        local spawn = list and list.GetEntry and list.GetEntry("Weapon", cls) or nil
        local sw = (weapons and weapons.Get and weapons.Get(cls)) or {}
        local raw = (weapons and weapons.GetStored and weapons.GetStored(cls)) or {}
        local override = (spawn and spawn.IconOverride) or sw.IconOverride or raw.IconOverride
        local default = "entities/" .. cls .. ".png"
        local function try(path)
            if not isstring(path) or path == "" then return nil end
            path = string.gsub(path, "^materials/", "")
            if iconCache[path] ~= nil then return iconCache[path] or nil end
            local mat = Material(path)
            if mat and not mat:IsError() then iconCache[path] = mat; return mat end
            local leg = string.gsub(path, "entities/", "VGUI/entities/", 1)
            leg = string.gsub(leg, "%.png$", "")
            if leg ~= path then
                mat = Material(leg)
                if mat and not mat:IsError() then iconCache[path] = mat; return mat end
            end
            iconCache[path] = false
            return nil
        end
        return try(override) or try(default)
    end
    function E.ClearIconCache() iconCache = {} end
end

-- Подбор типа патронов для оружия (с учётом CS:S, M9K Reloaded, ARC9, MW Base)
function E.AmmoItemForAmmoName(ammoName)
    local a = string.lower(tostring(ammoName or ""))
    if a == "pistol" or a == "alyxgun" or a == "css_9mm" or a == "css_45acp" or a == "css_57mm" then return "ammo_pistol" end
    if a == "357" or a == "css_50ae" or a == "css_357sig" then return "ammo_357" end
    if a == "smg1" or a == "smg1_grenade" then return "ammo_smg" end
    if a == "buckshot" or a == "css_buckshot" then return "ammo_buck" end
    if a == "ar2" or a == "ar2altfire" or a == "css_556mm" or a == "css_762mm" or a == "css_556box" then return "ammo_rifle" end
    if a == "xbowbolt" or a == "sniperpenetratedround" or a == "css_338mag" then return "ammo_sniper" end
    if a == "rpg_round" or a == "m9kr_rocket" then return "ammo_rpg" end
    if a == "grenade" or a == "css_hegrenade" or a == "m9kr_fraggrenade" then return "ammo_grenade" end
    return "ammo_univ"
end

-- Автоматическая регистрация 33 одиночных патронов (round_*) и разметка всех закрытых коробок/пачек/цинков (isAmmoBox = true)!
-- В магазины, дробовики и патронник заряжаются ТОЛЬКО одиночные патроны (сначала распакуй коробку: ПКМ / 2×клик).
E.CALIBER_TO_ROUND = E.CALIBER_TO_ROUND or {}
do
    local boxIds = {}
    for id, d in pairs(E.Items) do
        if d and d.cat == "ammo" and d.roundMesh and d.roundIcon and not d.isLooseRound and not d.isSpeedloader and d.ammoType ~= "__ACTIVE__" and d.ammoType ~= "Grenade" and d.ammoType ~= "RPG_Round" then
            boxIds[#boxIds + 1] = id
        end
    end
    table.sort(boxIds)
    for _, id in ipairs(boxIds) do
        local d = E.Items[id]
        local rid = d.roundMesh
        d.isAmmoBox = true
        d.unpackTo = rid
        if d.desc and not string.find(d.desc, "Распакуйте", 1, true) then
            d.desc = d.desc .. " • Закрытая пачка (сначала распакуйте!)"
        end
        if not E.Items[rid] then
            local cal = d.caliber or ""
            local rName
            if cal == "12×70" then rName = "Картечь 12×70 (патр.)"
            elseif cal == "20×70" then rName = "Патрон 20×70 мм"
            elseif cal == "23×75" then rName = "Патрон 23×75R"
            elseif cal == "40×46" then rName = "Выстрел 40×46 мм HE"
            else rName = "Патрон " .. cal end
            E.Items[rid] = {
                name         = rName,
                cat          = "ammo",
                isLooseRound = true,
                hideTrader   = true,
                caliber      = cal,
                w            = 1,
                h            = 1,
                maxStack     = math.max(d.maxStack or 60, (cal == "40×46" and 18) or (cal == "23×75" and 24) or 60),
                packAmt      = 1,
                weight       = d.weight or 0.015,
                ammoType     = d.ammoType,
                price        = math.Round((d.price or 1) * 0.98, 2),
                tier         = d.tier or 1,
                icon         = d.roundIcon,
                roundIcon    = d.roundIcon,
                roundMesh    = rid,
                model        = d.model,
                desc         = "Одиночные патроны (" .. cal .. ") — готовы для зарядки магазинов, дробовиков и патронника.",
            }
        end
        if not d.legacyAmmo and not string.find(id, "_60$", 1, false) and not string.find(id, "_100$", 1, false) and d.caliber then
            E.CALIBER_TO_ROUND[d.caliber] = rid
        elseif d.caliber and not E.CALIBER_TO_ROUND[d.caliber] then
            E.CALIBER_TO_ROUND[d.caliber] = rid
        end
    end
end

function E.GetLootPoolByTier(maxTier)
    local out = {}
    for id, d in pairs(E.Items) do
        if (d.tier or 1) <= maxTier and not d.isLooseRound and not d.hideTrader then
            out[#out + 1] = id
        end
    end
    return out
end
