-- ============================================================================
-- ZDF — ЦЕНООБРАЗОВАНИЕ МАГАЗИНА [B] (shared). Требование игрока:
-- НИКАКИХ трёх фиксированных цен — у КАЖДОГО оружия своя цена, стабильный
-- «рандом» в диапазоне категории (хэш по классу => цена одинакова у всех
-- и в каждой сессии). Общий диапазон 200–1600; до верха доходят ВЗРЫВЧАТКА
-- и самые мощные снайперки. Припасы — самые дешёвые.
-- ============================================================================
ZDF = ZDF or {}

-- Диапазоны цен по категориям (мин..макс) — перебалансированы под реалистичную экономику EFT!
-- Оружие стоит серьёзно (никакой Сайги за 1к и АК за цену одного радио); скрап/лут — значительно дешевле оружия.
ZDF.BuyRanges = {
    utility = { 280,   850   }, -- припасы/аптечки/инструменты
    melee   = { 750,   2200  }, -- ближний бой
    pistol  = { 1400,  3800  }, -- пистолеты и револьверы
    nade    = { 12000, 32000 }, -- гранатомёты/взрывчатка (ручные гранаты считаются отдельно)
    smg     = { 3600,  7400  }, -- ПП
    shotgun = { 4400,  9800  }, -- помповые..полуавтоматические дробовики
    rifle   = { 7800,  16500 }, -- автоматы / штурмовые винтовки
    mg      = { 15000, 28000 }, -- ручные / единые пулемёты
    sniper  = { 12000, 30000 }, -- DMR / болтовки / крупнокалиберные снайперки
}

-- Точечные цены знаковых стволов (бюджетные ПМ/ТОЗ/Мосинка дешевле, а Сайга/HK416/SPEAR/AXMC/АК-50 — реально дорогие!)
ZDF.WeaponPriceOverrides = {
    arc9_eft_pm         = 1150,
    arc9_eft_pmm        = 1350,
    arc9_eft_pb         = 1450,
    arc9_eft_tt33       = 1450,
    arc9_eft_aps        = 2100,
    arc9_eft_apb        = 2600,
    arc9_eft_mp443      = 1650,
    arc9_eft_p226       = 2250,
    arc9_eft_m9a3       = 2350,
    arc9_eft_usp        = 2450,
    arc9_eft_fiveseven  = 3450,
    arc9_eft_sr1mp      = 3200,
    arc9_eft_deagle_l5  = 3600,
    arc9_eft_deagle_l6  = 3950,
    arc9_eft_deagle_xix = 4200,
    arc9_eft_rsh12      = 4400,
    arc9_eft_toz106     = 2200,
    arc9_eft_mr43       = 2600,
    arc9_eft_mp18       = 2800,
    arc9_eft_mr133      = 4400,
    arc9_eft_mp133      = 4400,
    arc9_eft_m590a1     = 5400,
    arc9_eft_m870       = 5100,
    arc9_eft_mr153      = 5800,
    arc9_eft_mr155      = 6200,
    arc9_eft_mts255     = 5200,
    arc9_eft_saiga12k   = 8400,
    arc9_eft_saiga12fa  = 12800,
    arc9_eft_aa12       = 14500,
    arc9_eft_ks23       = 9200,
    arc9_eft_kedr       = 3400,
    arc9_eft_ppsh41     = 3800,
    arc9_eft_saiga9     = 4200,
    arc9_eft_pp1901     = 4600,
    arc9_eft_mp5        = 4900,
    arc9_eft_mp7a1      = 6400,
    arc9_eft_mp7a2      = 6900,
    arc9_eft_p90        = 7200,
    arc9_eft_vector9    = 6800,
    arc9_eft_vector45   = 7400,
    arc9_eft_vpo215     = 3400,
    arc9_eft_mosin      = 4200,
    arc9_eft_sks        = 4800,
    arc9_eft_vpo209     = 4900,
    arc9_eft_vpo136     = 6200,
    arc9_eft_adar       = 6800,
    arc9_eft_aks74u     = 7400,
    arc9_eft_akm        = 8800,
    arc9_eft_ak74m      = 9200,
    arc9_eft_ak12       = 11800,
    arc9_eft_m4a1       = 11400,
    arc9_eft_hk416      = 14900,
    arc9_eft_mk47       = 14600,
    arc9_eft_rd704      = 13800,
    arc9_eft_scarl      = 12600,
    arc9_eft_scarh      = 15400,
    arc9_eft_ash12      = 14200,
    arc9_eft_asval      = 14200,
    arc9_eft_vss        = 13800,
    arc9_eft_spear      = 17800,
    arc9_eft_rpd        = 16800,
    arc9_eft_rpk16      = 15600,
    arc9_eft_pkm        = 24500,
    arc9_eft_pkp        = 26500,
    arc9_eft_m60        = 23500,
    arc9_eft_m60e4      = 23500,
    arc9_eft_m60e6      = 25000,
    arc9_eft_scarx17    = 16800,
    arc9_eft_svds       = 14800,
    arc9_eft_m1a        = 13200,
    arc9_eft_sr25       = 16500,
    arc9_eft_rsass      = 18200,
    arc9_eft_g28        = 17600,
    arc9_eft_dvl        = 18500,
    arc9_eft_dvl10      = 18500,
    arc9_eft_t5000      = 17400,
    arc9_eft_sv98       = 13400,
    arc9_eft_m700       = 12800,
    arc9_eft_axmc       = 27500,
    arc9_eft_ai_axmc    = 27500,
    arc9_eft_sako_trg   = 28500,
    arc9_eft_mjolnir    = 29500,
    arc9_eft_mk18_mjolnir = 29500,
    arc9_eft_rshg2      = 24000,
    arc9_eft_ak50       = 34000,
}

function ZDF.HasExplicitWeaponPrice(cls)
    return isstring(cls) and ZDF.WeaponPriceOverrides[string.lower(cls)] ~= nil
end

ZDF.BuyTierNames = {
    utility = "Припасы/снаряжение",
    melee   = "Ближний бой",
    nade    = "Гранаты/взрывчатка",
    pistol  = "Пистолеты",
    smg     = "Пистолеты-пулемёты",
    shotgun = "Дробовики",
    rifle   = "Винтовки/штурмовые",
    mg      = "Пулемёты",
    sniper  = "Снайперские",
}

local function L(s) return string.lower(tostring(s or "")) end

-- Явный распознаватель миниганов из сторонних SWEP; проверяем до общей
-- категории аддона (встречаются и assault/special). Не затрагивает M249.
function ZDF.IsMinigun(sw, cls)
    local tag = L(cls) .. " " .. L(sw and sw.PrintName)
    local compact = string.gsub(tag, "[%s_%-]", "")
    return string.find(compact, "minigun", 1, true) ~= nil
        or string.find(compact, "m134", 1, true) ~= nil
        or string.find(tag, "миниган", 1, true) ~= nil
end

local function NameTier(tag)
    -- 1) Пулемёты (проверяем ДО винтовок/снайперок, включая кириллицу ARC9 EFT!)
    if string.find(tag, "lmg", 1, true) or string.find(tag, "minigun", 1, true) or string.find(tag, "dblmg", 1, true)
       or string.find(tag, "m249", 1, true) or string.find(tag, "m240", 1, true) or string.find(tag, "m60", 1, true)
       or string.find(tag, "rpd", 1, true) or string.find(tag, "rpk", 1, true) or string.find(tag, "pkm", 1, true)
       or string.find(tag, "pkp", 1, true) or string.find(tag, "pkilo", 1, true) or string.find(tag, "mg34", 1, true)
       or string.find(tag, "mg36", 1, true) or string.find(tag, "mg42", 1, true) or string.find(tag, "mgolf", 1, true)
       or string.find(tag, "mkilo3", 1, true) or string.find(tag, "kilo121", 1, true) or string.find(tag, "sierrax", 1, true)
       or string.find(tag, "slima", 1, true) or string.find(tag, "lima86", 1, true) or string.find(tag, "bruen", 1, true)
       or string.find(tag, "finn", 1, true) or string.find(tag, "raal", 1, true) or string.find(tag, "holger", 1, true)
       or string.find(tag, "browning", 1, true) or string.find(tag, "negev", 1, true) or string.find(tag, "lewis", 1, true)
       or string.find(tag, "lamg", 1, true) or string.find(tag, "stoner", 1, true) or string.find(tag, "ameli", 1, true)
       or string.find(tag, "qjb95", 1, true) or string.find(tag, "sa87", 1, true)
       or string.find(tag, "рпд", 1, true) or string.find(tag, "рпк", 1, true) or string.find(tag, "пкм", 1, true)
       or string.find(tag, "пкп", 1, true) or string.find(tag, "печенег", 1, true) or string.find(tag, "пулем", 1, true) then
        return "mg"
    end
    -- 2) Гранатомёты и взрывчатка (до пистолетов, чтобы rshg2 не спутать с револьвером)
    if string.find(tag, "grenade", 1, true) or string.find(tag, "гранат", 1, true) or string.find(tag, "flash", 1, true)
       or string.find(tag, "smoke", 1, true) or string.find(tag, "_c4", 1, true) or string.find(tag, " c4", 1, true)
       or string.find(tag, "c4 ", 1, true) or tag == "c4" or string.find(tag, "sticky", 1, true)
       or string.find(tag, "m79", 1, true) or string.find(tag, "thumper", 1, true) or string.find(tag, "rpg", 1, true)
       or string.find(tag, "rocket", 1, true) or string.find(tag, "bazooka", 1, true) or string.find(tag, "nade", 1, true)
       or string.find(tag, "frag", 1, true) or string.find(tag, "molotov", 1, true) or string.find(tag, "incendiary", 1, true)
       or string.find(tag, "semtex", 1, true) or string.find(tag, "claymore", 1, true) or string.find(tag, "satchel", 1, true)
       or string.find(tag, " launcher", 1, true) or string.find(tag, "m32a1", 1, true) or string.find(tag, "milkor", 1, true)
       or string.find(tag, "fn40gl", 1, true) or string.find(tag, "rshg", 1, true) or string.find(tag, "ршг", 1, true)
       or string.find(tag, "vog17", 1, true) or string.find(tag, "vog25", 1, true) or string.find(tag, "вог-", 1, true)
       or string.find(tag, "rgd5", 1, true) or string.find(tag, "ргд-5", 1, true) or string.find(tag, "ргн", 1, true)
       or string.find(tag, "рго", 1, true) or string.find(tag, "rdg2", 1, true) or string.find(tag, "рдг-", 1, true)
       or string.find(tag, "zarya", 1, true) or string.find(tag, "заря", 1, true) or string.find(tag, "ф-1", 1, true)
       or string.find(tag, "v40", 1, true) or string.find(tag, "m67", 1, true) or string.find(tag, "m7290", 1, true)
       or string.find(tag, "m18 ", 1, true) or string.find(tag, "m18_", 1, true) then
        return "nade"
    end
    -- 3) Снайперские / DMR / болтовки
    if string.find(tag, "sniper", 1, true) or string.find(tag, "awp", 1, true) or string.find(tag, "awm", 1, true)
       or string.find(tag, "scout", 1, true) or string.find(tag, "ssg", 1, true) or string.find(tag, "barrett", 1, true)
       or string.find(tag, "intervention", 1, true) or string.find(tag, "svd", 1, true) or string.find(tag, "svt", 1, true)
       or string.find(tag, "avt", 1, true) or string.find(tag, "sv98", 1, true) or string.find(tag, "sv-98", 1, true)
       or string.find(tag, "t5000", 1, true) or string.find(tag, "t-5000", 1, true) or string.find(tag, "dvl", 1, true)
       or string.find(tag, "vss", 1, true) or string.find(tag, "vsk94", 1, true) or string.find(tag, "rsass", 1, true)
       or string.find(tag, "sr25", 1, true) or string.find(tag, "sr-25", 1, true) or string.find(tag, "g28", 1, true)
       or string.find(tag, "m110", 1, true) or string.find(tag, "m1a", 1, true) or string.find(tag, "m700", 1, true)
       or string.find(tag, "m40a", 1, true) or string.find(tag, "m24a", 1, true) or string.find(tag, "m82", 1, true)
       or string.find(tag, "m95", 1, true) or string.find(tag, "m98b", 1, true) or string.find(tag, "m107", 1, true)
       or string.find(tag, "m200", 1, true) or string.find(tag, "cheytac", 1, true) or string.find(tag, "axmc", 1, true)
       or string.find(tag, "ax-50", 1, true) or string.find(tag, "alpha50", 1, true) or string.find(tag, "hdromeo", 1, true)
       or string.find(tag, "xmike109", 1, true) or string.find(tag, "rytec", 1, true) or string.find(tag, "romeo700", 1, true)
       or string.find(tag, "sbeta", 1, true) or string.find(tag, "mk2 carbine", 1, true) or string.find(tag, "kar98", 1, true)
       or string.find(tag, "kilo98", 1, true) or string.find(tag, "mike14", 1, true) or string.find(tag, "ebr-14", 1, true)
       or string.find(tag, "sksierra", 1, true) or string.find(tag, "sks", 1, true) or string.find(tag, "mosin", 1, true)
       or string.find(tag, "trg", 1, true) or string.find(tag, "ak50", 1, true) or string.find(tag, "ak-50", 1, true)
       or string.find(tag, "mjolnir", 1, true) or string.find(tag, "mxlr", 1, true) or string.find(tag, "vpo215", 1, true)
       or string.find(tag, "vpo101", 1, true) or string.find(tag, "g3sg1", 1, true) or string.find(tag, "sg550", 1, true)
       or string.find(tag, "mg_delta", 1, true) or string.find(tag, "dragunov", 1, true) or string.find(tag, "wa2000", 1, true)
       or string.find(tag, "tac338", 1, true) or string.find(tag, "remington 700", 1, true) or string.find(tag, "crossbow", 1, true)
       or string.find(tag, "hdr", 1, true) or string.find(tag, "свд", 1, true) or string.find(tag, "свт", 1, true)
       or string.find(tag, "авт", 1, true) or string.find(tag, "св-98", 1, true) or string.find(tag, "двл", 1, true)
       or string.find(tag, "всс", 1, true) or string.find(tag, "вск-94", 1, true) or string.find(tag, "мосин", 1, true)
       or string.find(tag, "горностай", 1, true) or string.find(tag, "вепрь-хантер", 1, true)
       or string.find(tag, "скс", 1, true) or string.find(tag, "винторез", 1, true) or string.find(tag, "снайпер", 1, true) then
        return "sniper"
    end
    -- 4) ПП (до дробовиков, чтобы saiga9 не попала в saiga12)
    if string.find(tag, "smg", 1, true) or string.find(tag, "mp5", 1, true) or string.find(tag, "mp7", 1, true) or string.find(tag, "mp9", 1, true)
       or string.find(tag, "mpx", 1, true) or string.find(tag, "uzi", 1, true) or string.find(tag, "mac10", 1, true) or string.find(tag, "mac-10", 1, true)
       or string.find(tag, "p90", 1, true) or string.find(tag, "papa90", 1, true) or string.find(tag, "ump", 1, true)
       or string.find(tag, "vector", 1, true) or string.find(tag, "bizon", 1, true) or string.find(tag, "mg_beta", 1, true)
       or string.find(tag, "kriss", 1, true) or string.find(tag, "tec9", 1, true) or string.find(tag, "tec-9", 1, true)
       or string.find(tag, "tmp", 1, true) or string.find(tag, "stirling", 1, true) or string.find(tag, "kedr", 1, true)
       or string.find(tag, "pp1901", 1, true) or string.find(tag, "pp19", 1, true) or string.find(tag, "ppsh", 1, true)
       or string.find(tag, "saiga9", 1, true) or string.find(tag, "sr2m", 1, true) or string.find(tag, "sr3", 1, true)
       or string.find(tag, "9a91", 1, true) or string.find(tag, "stm9", 1, true) or string.find(tag, "mpapa5", 1, true)
       or string.find(tag, "mpapa7", 1, true) or string.find(tag, "uzulu", 1, true) or string.find(tag, "charlie9", 1, true)
       or string.find(tag, "secho", 1, true) or string.find(tag, "cx-9", 1, true) or string.find(tag, "smgolf45", 1, true)
       or string.find(tag, "striker 45", 1, true) or string.find(tag, "mg_victor", 1, true) or string.find(tag, "fennec", 1, true)
       or string.find(tag, "кедр", 1, true) or string.find(tag, "пп-19", 1, true) or string.find(tag, "ппш", 1, true)
       or string.find(tag, "сайга-9", 1, true) or string.find(tag, "ср-2м", 1, true) or string.find(tag, "ср-3м", 1, true)
       or string.find(tag, "9а-91", 1, true) then
        return "smg"
    end
    -- 5) Дробовики
    if string.find(tag, "shotgun", 1, true) or string.find(tag, "дробов", 1, true) or string.find(tag, "sawed", 1, true)
       or string.find(tag, "xm1014", 1, true) or string.find(tag, "super90", 1, true) or string.find(tag, "aa12", 1, true)
       or string.find(tag, "uts-15", 1, true) or string.find(tag, "uts15", 1, true) or string.find(tag, "serbu", 1, true)
       or string.find(tag, "1887", 1, true) or string.find(tag, "trench", 1, true) or string.find(tag, "nova", 1, true)
       or string.find(tag, "pump", 1, true) or string.find(tag, "double barrel", 1, true)
       or string.find(tag, "double-barrel", 1, true) or string.find(tag, "saiga12", 1, true) or string.find(tag, "сайга-12", 1, true)
       or string.find(tag, "сайга fa", 1, true) or string.find(tag, "m590", 1, true) or string.find(tag, "590a1", 1, true)
       or string.find(tag, "m870", 1, true) or string.find(tag, "mr133", 1, true) or string.find(tag, "mr153", 1, true)
       or string.find(tag, "mr155", 1, true) or string.find(tag, "mr43", 1, true) or string.find(tag, "mp-43", 1, true)
       or string.find(tag, "mp133", 1, true) or string.find(tag, "mp153", 1, true) or string.find(tag, "mp155", 1, true)
       or string.find(tag, "mp18", 1, true) or string.find(tag, "mp-18", 1, true) or string.find(tag, "mts255", 1, true)
       or string.find(tag, "мц-255", 1, true) or string.find(tag, "toz106", 1, true) or string.find(tag, "тоз-106", 1, true)
       or string.find(tag, "ks23", 1, true) or string.find(tag, "кс-23", 1, true) or string.find(tag, "m3super", 1, true)
       or string.find(tag, "aalpha12", 1, true) or string.find(tag, "jak-12", 1, true) or string.find(tag, "charlie725", 1, true)
       or string.find(tag, "dpapa12", 1, true) or string.find(tag, "r9-0", 1, true) or string.find(tag, "mike26", 1, true)
       or string.find(tag, "vlk", 1, true) or string.find(tag, "oscar12", 1, true) or string.find(tag, "origin-12", 1, true)
       or string.find(tag, "romeo870", 1, true) or string.find(tag, "model 680", 1, true) or string.find(tag, "обрез", 1, true) then
        return "shotgun"
    end
    -- 6) Пистолеты и револьверы
    if string.find(tag, "pistol", 1, true) or string.find(tag, "deagle", 1, true) or string.find(tag, "glock", 1, true)
       or string.find(tag, "usp", 1, true) or string.find(tag, "1911", 1, true) or string.find(tag, "king cobra", 1, true)
       or string.find(tag, "official police", 1, true) or string.find(tag, "woodsman", 1, true)
       or string.find(tag, "beretta", 1, true) or string.find(tag, "p228", 1, true) or string.find(tag, "p250", 1, true)
       or string.find(tag, "p226", 1, true) or string.find(tag, "fn57", 1, true) or string.find(tag, "five seven", 1, true)
       or string.find(tag, "five-seven", 1, true) or string.find(tag, "fiveseven", 1, true) or string.find(tag, "fnp", 1, true)
       or string.find(tag, "fns ", 1, true) or string.find(tag, "falcon", 1, true) or string.find(tag, "mp412", 1, true)
       or string.find(tag, "python", 1, true) or string.find(tag, "revolver", 1, true) or string.find(tag, "m9a3", 1, true)
       or string.find(tag, "m45", 1, true) or string.find(tag, "pl15", 1, true) or string.find(tag, "пл-15", 1, true)
       or string.find(tag, "eft_pm", 1, true) or string.find(tag, "eft_pb", 1, true) or string.find(tag, "eft_aps", 1, true)
       or string.find(tag, "eft_apb", 1, true) or string.find(tag, "tt33", 1, true) or string.find(tag, "sr1mp", 1, true)
       or string.find(tag, "mp443", 1, true) or string.find(tag, "rsh12", 1, true) or string.find(tag, "cr200", 1, true)
       or string.find(tag, "cr50", 1, true) or string.find(tag, "sp81", 1, true) or string.find(tag, "pd20", 1, true)
       or string.find(tag, "makarov", 1, true) or string.find(tag, "sykov", 1, true) or string.find(tag, "p320", 1, true)
       or string.find(tag, "mg_m9", 1, true) or string.find(tag, "renetti", 1, true) or string.find(tag, "x16", 1, true)
       or string.find(tag, ".50 gs", 1, true) or string.find(tag, "грач", 1, true) or string.find(tag, "ср-1мп", 1, true)
       or string.find(tag, "рш-12", 1, true) or string.find(tag, "сп-81", 1, true) or string.find(tag, "пестик", 1, true)
       or string.find(tag, "пистол", 1, true) or string.find(tag, "револьв", 1, true) then
        return "pistol"
    end
    -- 7) Ближний бой
    if string.find(tag, "knife", 1, true) or string.find(tag, "нож", 1, true) or string.find(tag, "machete", 1, true)
       or string.find(tag, "katana", 1, true) or string.find(tag, "sword", 1, true) or string.find(tag, "меч", 1, true)
       or string.find(tag, "axe", 1, true) or string.find(tag, "топор", 1, true) or string.find(tag, "hammer", 1, true)
       or string.find(tag, "молот", 1, true) or string.find(tag, "crowbar", 1, true) or string.find(tag, "melee", 1, true)
       or string.find(tag, "fist", 1, true) or string.find(tag, "кулак", 1, true) then
        return "melee"
    end
    -- 8) Штурмовые и боевые винтовки
    if string.find(tag, "rifle", 1, true) or string.find(tag, "ak47", 1, true) or string.find(tag, "ak-47", 1, true)
       or string.find(tag, "ak74", 1, true) or string.find(tag, "ak10", 1, true) or string.find(tag, "ak12", 1, true)
       or string.find(tag, "ak308", 1, true) or string.find(tag, "ak545", 1, true) or string.find(tag, "akm", 1, true)
       or string.find(tag, "aks", 1, true) or string.find(tag, "akilo", 1, true) or string.find(tag, "m4a1", 1, true)
       or string.find(tag, "mike4", 1, true) or string.find(tag, "m16", 1, true) or string.find(tag, "m733", 1, true)
       or string.find(tag, "sa58", 1, true) or string.find(tag, "izzyfal", 1, true) or string.find(tag, "ar15", 1, true)
       or string.find(tag, "ar-15", 1, true) or string.find(tag, "adar", 1, true) or string.find(tag, "famas", 1, true)
       or string.find(tag, "falpha", 1, true) or string.find(tag, "aug", 1, true) or string.find(tag, "g36", 1, true)
       or string.find(tag, "g3a3", 1, true) or string.find(tag, "gamma3", 1, true) or string.find(tag, "scar", 1, true)
       or string.find(tag, "scharlie", 1, true) or string.find(tag, "galil", 1, true) or string.find(tag, "galima", 1, true)
       or string.find(tag, "hk416", 1, true) or string.find(tag, "ash12", 1, true) or string.find(tag, "asval", 1, true)
       or string.find(tag, "valpha", 1, true) or string.find(tag, "falima", 1, true) or string.find(tag, "kilo433", 1, true)
       or string.find(tag, "mcharlie", 1, true) or string.find(tag, "sierra552", 1, true) or string.find(tag, "tango21", 1, true)
       or string.find(tag, "anovember94", 1, true) or string.find(tag, "an-94", 1, true) or string.find(tag, "asierra12", 1, true)
       or string.find(tag, "oden", 1, true) or string.find(tag, "mk47", 1, true) or string.find(tag, "mdr", 1, true)
       or string.find(tag, "mcx", 1, true) or string.find(tag, "spear", 1, true) or string.find(tag, "radian", 1, true)
       or string.find(tag, "rd704", 1, true) or string.find(tag, "rfb", 1, true) or string.find(tag, "qbz", 1, true)
       or string.find(tag, "nl545", 1, true) or string.find(tag, "tkpd", 1, true) or string.find(tag, "velociraptor", 1, true)
       or string.find(tag, "vpo136", 1, true) or string.find(tag, "vpo209", 1, true) or string.find(tag, "tx15", 1, true)
       or string.find(tag, "tx-15", 1, true) or string.find(tag, "ак-", 1, true) or string.find(tag, "акм", 1, true)
       or string.find(tag, "акс", 1, true) or string.find(tag, "аш-12", 1, true) or string.find(tag, "ас \"вал\"", 1, true)
       or string.find(tag, "автомат", 1, true) or string.find(tag, "карабин", 1, true) or string.find(tag, "винтов", 1, true) then
        return "rifle"
    end
    return nil
end

function ZDF.BuyTierOf(sw, cls)
    local tag = L(cls) .. " " .. L(sw and sw.PrintName)
    if ZDF.IsMinigun(sw,cls) then return "mg" end

    -- 0) УТИЛИТАРНЫЕ ПРИПАСЫ — до всего остального
    if string.find(tag, "medkit", 1, true) or string.find(tag, "medic", 1, true) or string.find(tag, "medical", 1, true)
       or string.find(tag, "stim", 1, true) or string.find(tag, "ammo", 1, true) or string.find(tag, "supply", 1, true)
       or string.find(tag, "припас", 1, true) or string.find(tag, "аптеч", 1, true) or string.find(tag, "бандаж", 1, true)
       or string.find(tag, "armor", 1, true) or string.find(tag, "plate", 1, true) or string.find(tag, "bandage", 1, true)
       or string.find(tag, "health", 1, true) or string.find(tag, "tool", 1, true) or string.find(tag, "lantern", 1, true)
       or string.find(tag, "flashlight", 1, true) or string.find(tag, "flare", 1, true) or string.find(tag, "mask", 1, true)
       or string.find(tag, "hands", 1, true) or string.find(tag, "комплект", 1, true) or string.find(tag, "radio", 1, true)
       or string.find(tag, "walkie", 1, true) or string.find(tag, "detector", 1, true) or string.find(tag, "shield", 1, true) then
        return "utility"
    end

    -- 0.5) Револьверы и знаковые пистолеты (приоритет над любой кривой категорией аддона)
    if string.find(tag,"cr200", 1, true) or string.find(tag,"cr50", 1, true)
       or string.find(tag,"chiappa", 1, true) or string.find(tag,"rhino", 1, true)
       or string.find(tag,"rsh12", 1, true) or string.find(tag,"рш-12", 1, true)
       or string.find(tag,"deagle", 1, true) or string.find(tag,"desert eagle", 1, true)
       or string.find(tag,"revolver", 1, true) or string.find(tag,"револьв", 1, true) then
        return "pistol"
    end

    -- 1) Категория аддона
    local cat = L(sw and sw.Category)
    if cat ~= "" then
        if string.find(cat, "sniper", 1, true) then return "sniper" end
        if string.find(cat, "shotgun", 1, true) then return "shotgun" end
        if string.find(cat, "pistol", 1, true) then return "pistol" end
        if string.find(cat, "submachine", 1, true) or string.find(cat, "smg", 1, true) then return "smg" end
        if string.find(cat, "assault", 1, true) or string.find(cat, "rifle", 1, true) then return "rifle" end
        if string.find(cat, "heavy", 1, true) or string.find(cat, "machine", 1, true) then return "mg" end
        if string.find(cat, "melee", 1, true) or string.find(cat, "knife", 1, true) then return "melee" end
        if string.find(cat, "grenade", 1, true) or string.find(cat, "explosive", 1, true) then return "nade" end
        if string.find(cat, "special", 1, true) then return "rifle" end
    end

    -- 2) Имя/класс
    local t = NameTier(tag)
    if t then return t end

    -- 3) Характеристики: ДРОБОВИКИ по дроби (Pellets/NumShots/Num > 1); читаем и ARC9/MW поля (DamageMax/ClipSize)
    local prim = sw and sw.Primary or nil
    local pellets = tonumber((prim and (prim.Pellets or prim.NumShots)) or (sw and (sw.Num or sw.NumShots))) or 1
    if pellets > 1 then return "shotgun" end
    local dmg  = tonumber((prim and prim.Damage) or (sw and (sw.DamageMax or sw.Damage))) or 0
    local clip = tonumber((prim and prim.ClipSize) or (sw and sw.ClipSize)) or 0
    if dmg <= 0 then return "rifle" end
    if dmg >= 65 and clip <= 12 then return "sniper" end
    if clip >= 80 then return "mg" end
    if clip >= 45 then return "smg" end
    if dmg >= 40 then return "rifle" end
    if clip <= 20 then return "pistol" end
    return "smg"
end

-- Стабильная цена: хэш класса -> позиция внутри диапазона категории.
-- Одинаково у всех игроков и во всех сессиях («рандом», но честный).
local priceCache = {}

function ZDF.BuyPrice(sw, cls)
    cls = cls or (sw and sw.ClassName) or ""
    local clLow = L(cls)
    if ZDF.IsMinigun(sw, cls) then return 36000, "mg" end
    if ZDF.WeaponPriceOverrides and ZDF.WeaponPriceOverrides[clLow] then
        return ZDF.WeaponPriceOverrides[clLow], ZDF.BuyTierOf(sw, cls)
    end
    if priceCache[cls] then return priceCache[cls][1], priceCache[cls][2] end

    local tier = ZDF.BuyTierOf(sw, cls)
    local r = ZDF.BuyRanges[tier] or { 3600, 7400 }
    local mn, mx = r[1], r[2]

    -- сильные снайперки и взрывчатка жмутся к верху диапазона
    if tier == "sniper" then
        local dmg = tonumber(sw and sw.Primary and sw.Primary.Damage) or 0
        if dmg >= 100 then mn = 21000 end
    elseif tier == "nade" then
        local tag = L(cls) .. " " .. L(sw and sw.PrintName)
        if string.find(tag, "rocket", 1, true) or string.find(tag, "rpg", 1, true) or string.find(tag, "рпг", 1, true)
           or string.find(tag, "rshg", 1, true) or string.find(tag, "ршг", 1, true) or string.find(tag, "m32", 1, true)
           or string.find(tag, "fn40", 1, true) or string.find(tag, "m79", 1, true) or string.find(tag, "m202", 1, true)
           or string.find(tag, "m203", 1, true) or string.find(tag, "xm25", 1, true) or string.find(tag, "chinalake", 1, true)
           or string.find(tag, "milkor", 1, true) or string.find(tag, "mgl", 1, true) or string.find(tag, "at4", 1, true)
           or string.find(tag, "rg6", 1, true) or string.find(tag, "rg-6", 1, true) or string.find(tag, "gm94", 1, true)
           or string.find(tag, "гранатом", 1, true) or string.find(tag, " launcher", 1, true) or string.find(tag, "c4", 1, true)
           or string.find(tag, "claymore", 1, true) or string.find(tag, "bazooka", 1, true) or string.find(tag, "thumper", 1, true) then
            mn = 18000
        end
    end

    local h = 0
    if cls ~= "" then
        local crc = util.CRC(string.lower(cls))
        h = tonumber(crc) or 0
        h = h % 1000
    end
    local price = math.floor((mn + (mx - mn) * (h / 999)) / 5 + 0.5) * 5

    priceCache[cls] = { price, tier }
    return price, tier
end

-- Совместимость со старым именем
ZDF.BuyTiers = ZDF.BuyRanges
