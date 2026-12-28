ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

-- Реальные калибры -> коробка патронов (чистые HL2 модели + 7 кастомных 3D-коробок)
E.CALIBER_TO_BOX = {
    ["9×19"]     = "ammo_9x19",
    ["9×18"]     = "ammo_9x18",
    ["9×21"]     = "ammo_9x21",
    ["7.62×25"]  = "ammo_762x25",
    [".45 ACP"]  = "ammo_45acp",
    ["5.7×28"]   = "ammo_57x28",
    ["4.6×30"]   = "ammo_46x30",
    [".357 SIG"]  = "ammo_357sig",
    ["10mm Auto"] = "ammo_10mm",
    ["10mm"]      = "ammo_10mm",
    [".22 LR"]    = "ammo_22lr",
    [".30-06"]    = "ammo_3006",
    [".45-70"]    = "ammo_4570",
    ["5.45×39"]  = "ammo_545x39",
    ["5.56×45"]  = "ammo_556x45",
    ["5.8×42"]   = "ammo_58x42",
    [".300 BLK"] = "ammo_300blk",
    ["7.62×39"]  = "ammo_762x39",
    ["6.8×51"]   = "ammo_68x51",
    ["7.62×51"]  = "ammo_762x51",
    [".308 ME"]  = "ammo_308me",
    ["7.62×54R"] = "ammo_762x54r",
    ["9.3×64"]   = "ammo_93x64",
    ["9×39"]     = "ammo_9x39",
    [".366 TKM"] = "ammo_366tkm",
    ["12×70"]    = "ammo_12x70",
    ["20×70"]    = "ammo_20x70",
    ["23×75"]    = "ammo_23x75",
    [".357"]     = "ammo_357",
    [".50 AE"]   = "ammo_50ae",
    [".338 LM"]  = "ammo_338lm",
    [".50 BMG"]  = "ammo_50bmg",
    ["12.7×55"]  = "ammo_127x55",
    ["RPG"]      = "ammo_rpg",
    ["72.5 мм"]  = "ammo_rpg",
    ["40×46"]    = "ammo_40x46",
    ["40 мм"]    = "ammo_40x46",
    ["25 мм"]    = "ammo_rpg",
}

-- Совместимость старых (широких) и новых (точных) коробок патронов с реальным калибром
local BROAD_COMPAT = {
    ammo_pistol = { ["9×19"] = true, ["9×18"] = true, ["9×21"] = true, ["7.62×25"] = true, [".45 ACP"] = true, ["5.7×28"] = true, ["4.6×30"] = true, [".357 SIG"] = true, ["10mm Auto"] = true, ["10mm"] = true, [".22 LR"] = true },
    ammo_smg    = { ["9×19"] = true, ["9×18"] = true, ["9×21"] = true, ["7.62×25"] = true, [".45 ACP"] = true, ["5.7×28"] = true, ["4.6×30"] = true, [".357 SIG"] = true },
    ammo_rifle  = { ["5.45×39"] = true, ["5.56×45"] = true, ["5.8×42"] = true, [".300 BLK"] = true, ["7.62×39"] = true, ["6.8×51"] = true, ["7.62×51"] = true, [".308 ME"] = true, ["9×39"] = true, [".366 TKM"] = true, ["12.7×55"] = true },
    ammo_buck   = { ["12×70"] = true, ["20×70"] = true, ["23×75"] = true },
    ammo_sniper = { ["7.62×54R"] = true, ["9.3×64"] = true, ["7.62×51"] = true, [".308 ME"] = true, ["6.8×51"] = true, [".338 LM"] = true, [".50 BMG"] = true, [".30-06"] = true, [".45-70"] = true },
    ammo_357    = { [".357"] = true, [".50 AE"] = true, [".357 SIG"] = true },
}

-- Точные калибры CS:S ammo -> реальный калибр
local CSS_AMMO_CAL = {
    css_9mm      = "9×19",
    css_45acp    = ".45 ACP",
    css_57mm     = "5.7×28",
    css_50ae     = ".50 AE",
    css_357sig   = ".357 SIG",
    css_buckshot = "12×70",
    css_556mm    = "5.56×45",
    css_762mm    = "7.62×51",
    css_556box   = "5.56×45",
    css_338mag   = ".338 LM",
}

-- Явные калибры для MW Base (`mg_*`) и популярных EFT-стволов
local EXACT_WEAPON_CAL = {
    -- MW Base
    mg_glock = "9×19", mg_p320 = "9×19", mg_m9 = "9×19", mg_makarov = "9×18", mg_m1911 = ".45 ACP",
    mg_deagle = ".50 AE", mg_357 = ".357",
    mg_mpapa5 = "9×19", mg_uzulu = "9×19", mg_secho = "9×19", mg_charlie9 = "9×19", mg_beta = "9×18", mg_augolf = "9×19",
    mg_mpapa7 = "4.6×30", mg_papa90 = "5.7×28",
    mg_victor = ".45 ACP", mg_smgolf45 = ".45 ACP",
    mg_charlie725 = "12×70", mg_romeo870 = "12×70", mg_dpapa12 = "12×70", mg_mike26 = "12×70", mg_oscar12 = "12×70", mg_aalpha12 = "12×70",
    m9kr_dp12 = "12×70", tacrp_inc_dp12 = "12×70",
    mg_akilo47 = "7.62×39", mg_galima = "7.62×39", mg_anovember94 = "5.45×39",
    mg_mike4 = "5.56×45", mg_mcharlie = "5.56×45", mg_falpha = "5.56×45", mg_kilo141 = "5.56×45", mg_tango21 = "5.56×45",
    mg_sierra552 = "5.56×45", mg_golf36 = "5.56×45", mg_mgolf36 = "5.56×45", mg_kilo121 = "7.62×51",
    mg_valpha = "9×39", mg_asierra12 = "12.7×55",
    arc9_eft_mcx = ".300 BLK", arc9_eft_velociraptor = ".300 BLK",
    arc9_eft_spear = "6.8×51",
    arc9_eft_vpo209 = ".366 TKM", arc9_eft_vpo215 = ".366 TKM",
    arc9_eft_ash12 = "12.7×55", arc9_eft_rsh12 = "12.7×55",
    arc9_eft_ak50 = ".50 BMG",
    arc9_eft_tt33 = "7.62×25", arc9_eft_ppsh41 = "7.62×25",
    arc9_eft_sr1mp = "9×21", arc9_eft_sr2m = "9×21",
    arc9_eft_qbz = "5.8×42",
    arc9_eft_mxlr = ".308 ME",
    arc9_eft_tkpd = "9.3×64",
    arc9_eft_toz106 = "20×70",
    arc9_eft_ks23 = "23×75",
    mg_falima = "7.62×51", mg_mike14 = "7.62×51", mg_romeo700 = "7.62×51", mg_sbeta = ".357",
    mg_alpha50 = ".50 BMG", mg_hdromeo = ".338 LM", mg_xmike109 = ".50 BMG",
    mg_sksierra = "7.62×39", mg_delta = "7.62×54R", mg_kilo98 = "7.62×51", mg_pkilo = "7.62×54R", mg_dblmg = "7.62×51",
    -- CS:S explicit overrides
    weapon_css_ak47 = "7.62×39", weapon_css_scout = "7.62×51", weapon_css_g3sg1 = "7.62×51",
    weapon_css_awp = ".338 LM", weapon_css_m249 = "5.56×45", weapon_css_ump45 = ".45 ACP",
    weapon_css_mac10 = ".45 ACP", weapon_css_p90 = "5.7×28", weapon_css_fiveseven = "5.7×28",
    weapon_css_deagle = ".50 AE", weapon_css_usp = ".45 ACP", weapon_css_p228 = ".357 SIG",
    -- HL2
    weapon_pistol = "9×19", weapon_357 = ".357", weapon_smg1 = "9×19",
    weapon_shotgun = "12×70", weapon_ar2 = "5.56×45", weapon_crossbow = "7.62×54R", weapon_rpg = "RPG",
    -- Гранатомёты и реактивные трубы (EFT / TacRP / M9K)
    arc9_eft_rshg2 = "72.5 мм", arc9_eft_m32a1 = "40×46", arc9_eft_fn40gl = "40×46",
    tacrp_rpg7 = "RPG", m9kr_rpg7 = "RPG", m9kr_at4 = "RPG",
    tacrp_pa_m79 = "40 мм", m9kr_m79_gl = "40 мм", tacrp_m320 = "40 мм", tacrp_civ_m320 = "40 мм",
    m9kr_m320_gl = "40 мм", m9kr_milkor_mgl = "40 мм", tacrp_io_chinalake = "40 мм",
    tacrp_h_xm25 = "25 мм", m9kr_xm25 = "25 мм",
}

-- Дробовики с трубчатым магазином / переломки / револьверы / встроенные магазины / гранатомёты (БЕЗ съёмного магазина!)
E.TUBE_WEAPONS = {
    weapon_shotgun = true, weapon_357 = true, weapon_crossbow = true, weapon_rpg = true,
    weapon_css_m3 = true, weapon_css_xm1014 = true,
    mg_charlie725 = true, mg_romeo870 = true, mg_dpapa12 = true, mg_357 = true, mg_kilo98 = true, mg_sbeta = true,
    m9kr_dp12 = true, tacrp_inc_dp12 = true,
    -- Реальные имена классов из ARC9 - Escape From Tarkov (проверено по dump_all.txt и EFT Wiki!)
    arc9_eft_mr133 = true, arc9_eft_mp133 = true,
    arc9_eft_mr153 = true, arc9_eft_mp153 = true,
    arc9_eft_mr155 = true, arc9_eft_mp155 = true,
    arc9_eft_m590 = true, arc9_eft_m870 = true, arc9_eft_m3super90 = true, arc9_eft_ks23 = true,
    arc9_eft_mr43 = true, arc9_eft_mr43_sawedoff = true, arc9_eft_mp43 = true,
    arc9_eft_mp18 = true, arc9_eft_mr18 = true,
    arc9_eft_mts255 = true,
    arc9_eft_cr200ds = true, arc9_eft_cr50ds = true, arc9_eft_rsh12 = true,
    arc9_eft_mosin_infantry = true, arc9_eft_mosin_sniper = true,
    arc9_eft_mxlr = true, arc9_eft_sp81 = true,
    arc9_eft_rshg2 = true, arc9_eft_m32a1 = true, arc9_eft_fn40gl = true,
}

local function guessEFTCaliber(cl, nameLow, sw)
    -- Попробуем прочитать живые поля ARC9 (Trivia / Description / Ammo)
    if sw then
        local calStr = ""
        if istable(sw.Trivia) then
            for k, v in pairs(sw.Trivia) do
                local kl = string.lower(tostring(k))
                if string.find(kl, "calib", 1, true) or string.find(kl, "cartr", 1, true) then
                    calStr = calStr .. " " .. tostring(v)
                end
            end
        end
        if calStr ~= "" then
            local c = string.lower(calStr)
            if string.find(c, "5.45", 1, true) then return "5.45×39" end
            if string.find(c, "5.56", 1, true) then return "5.56×45" end
            if string.find(c, "5.8", 1, true) then return "5.8×42" end
            if string.find(c, "7.62x25", 1, true) or string.find(c, "7.62×25", 1, true) then return "7.62×25" end
            if string.find(c, "7.62x39", 1, true) or string.find(c, "7.62×39", 1, true) then return "7.62×39" end
            if string.find(c, "7.62x54", 1, true) or string.find(c, "7.62×54", 1, true) then return "7.62×54R" end
            if string.find(c, "9.3x64", 1, true) or string.find(c, "9.3×64", 1, true) or string.find(c, "9.3", 1, true) then return "9.3×64" end
            if string.find(c, "marlin", 1, true) or string.find(c, "308 me", 1, true) or string.find(c, "308mx", 1, true) then return ".308 ME" end
            if string.find(c, "7.62x51", 1, true) or string.find(c, "7.62×51", 1, true) or string.find(c, "308", 1, true) then return "7.62×51" end
            if string.find(c, "9x39", 1, true) or string.find(c, "9×39", 1, true) then return "9×39" end
            if string.find(c, "9x21", 1, true) or string.find(c, "9×21", 1, true) then return "9×21" end
            if string.find(c, "9x18", 1, true) or string.find(c, "9×18", 1, true) then return "9×18" end
            if string.find(c, "9x19", 1, true) or string.find(c, "9×19", 1, true) then return "9×19" end
            if string.find(c, ".45", 1, true) or string.find(c, "45 acp", 1, true) then return ".45 ACP" end
            if string.find(c, "5.7", 1, true) then return "5.7×28" end
            if string.find(c, "4.6", 1, true) then return "4.6×30" end
            if string.find(c, "300", 1, true) or string.find(c, "blackout", 1, true) then return ".300 BLK" end
            if string.find(c, "6.8", 1, true) or string.find(c, "277", 1, true) then return "6.8×51" end
            if string.find(c, "50 bmg", 1, true) or string.find(c, "12.7x99", 1, true) or string.find(c, "12.7×99", 1, true) then return ".50 BMG" end
            if string.find(c, "338", 1, true) then return ".338 LM" end
            if string.find(c, "366", 1, true) then return ".366 TKM" end
            if string.find(c, "12.7", 1, true) then return "12.7×55" end
            if string.find(c, "40x46", 1, true) or string.find(c, "40×46", 1, true) then return "40×46" end
            if string.find(c, "23x", 1, true) or string.find(c, "23×", 1, true) then return "23×75" end
            if string.find(c, "20/", 1, true) or string.find(c, "20x70", 1, true) or string.find(c, "20×70", 1, true) then return "20×70" end
            if string.find(c, "12/", 1, true) or string.find(c, "12x", 1, true) then return "12×70" end
            if string.find(c, "357", 1, true) then return ".357" end
            if string.find(c, "50 ae", 1, true) or string.find(c, ".50", 1, true) then return ".50 AE" end
        end
    end
    local tag = cl .. " " .. nameLow
    -- Точные приоритетные исключения (чтобы например saiga9 не матчил saiga=12×70, spear=6.8×51, mcx/velociraptor=.300 BLK, ak50=.50 BMG!)
    if string.find(tag, "saiga9", 1, true) then return "9×19" end
    if string.find(tag, "spear", 1, true) then return "6.8×51" end
    if string.find(tag, "mcx", 1, true) or string.find(tag, "velociraptor", 1, true) or string.find(tag, ".300", 1, true) then return ".300 BLK" end
    if string.find(tag, "ak50", 1, true) or string.find(tag, "50 bmg", 1, true) then return ".50 BMG" end
    if string.find(tag, "ak308", 1, true) or string.find(tag, "vpo101", 1, true) then return "7.62×51" end
    if string.find(tag, "sako_trg", 1, true) or string.find(tag, "trg m10", 1, true) then return ".338 LM" end
    if string.find(tag, "tkpd", 1, true) then return "9.3×64" end
    if string.find(tag, "qbz", 1, true) then return "5.8×42" end
    if string.find(tag, "mxlr", 1, true) then return ".308 ME" end
    if string.find(tag, "sr1mp", 1, true) or string.find(tag, "sr2m", 1, true) then return "9×21" end
    if string.find(tag, "tt33", 1, true) or string.find(tag, "ppsh", 1, true) then return "7.62×25" end
    if string.find(tag, "ks23", 1, true) then return "23×75" end
    if string.find(tag, "toz106", 1, true) then return "20×70" end
    if string.find(tag, "m32a1", 1, true) or string.find(tag, "fn40gl", 1, true) then return "40×46" end
    if string.find(tag, "545", 1, true) or string.find(tag, "ak74", 1, true) or string.find(tag, "aks74", 1, true) or string.find(tag, "rpk16", 1, true) or string.find(tag, "ak105", 1, true) or string.find(tag, "ak12", 1, true) then return "5.45×39" end
    if string.find(tag, "ak101", 1, true) or string.find(tag, "ak102", 1, true) or string.find(tag, "m4a1", 1, true) or string.find(tag, "m16", 1, true) or string.find(tag, "hk416", 1, true) or string.find(tag, "tx15", 1, true) or string.find(tag, "adar", 1, true) or string.find(tag, "aug", 1, true) or string.find(tag, "scarl", 1, true) or string.find(tag, "mk16", 1, true) or string.find(tag, "g36", 1, true) or string.find(tag, "mdr556", 1, true) or string.find(tag, "famas", 1, true) or string.find(tag, "radian", 1, true) then return "5.56×45" end
    if string.find(tag, "akm", 1, true) or string.find(tag, "ak103", 1, true) or string.find(tag, "ak104", 1, true) or string.find(tag, "sks", 1, true) or string.find(tag, "rd704", 1, true) or string.find(tag, "mutant", 1, true) or string.find(tag, "vpo136", 1, true) or string.find(tag, "rpk", 1, true) or string.find(tag, "rpd", 1, true) then return "7.62×39" end
    if string.find(tag, "vpo209", 1, true) or string.find(tag, "vpo215", 1, true) then return ".366 TKM" end
    if string.find(tag, "mosin", 1, true) or string.find(tag, "mp18", 1, true) or string.find(tag, "mr18", 1, true) or string.find(tag, "svd", 1, true) or string.find(tag, "svt", 1, true) or string.find(tag, "avt", 1, true) or string.find(tag, "sv98", 1, true) or string.find(tag, "pkp", 1, true) or string.find(tag, "pkm", 1, true) then return "7.62×54R" end
    if string.find(tag, "mjolnir", 1, true) or string.find(tag, "axmc", 1, true) or string.find(tag, "338", 1, true) then return ".338 LM" end
    if string.find(tag, "ash12", 1, true) or string.find(tag, "rsh12", 1, true) then return "12.7×55" end
    if string.find(tag, "vss", 1, true) or string.find(tag, "asval", 1, true) or string.find(tag, "sr3", 1, true) or string.find(tag, "9a91", 1, true) or string.find(tag, "vsk", 1, true) then return "9×39" end
    if string.find(tag, "m700", 1, true) or string.find(tag, "sr25", 1, true) or string.find(tag, "m1a", 1, true) or string.find(tag, "rfb", 1, true) or string.find(tag, "rsass", 1, true) or string.find(tag, "mk17", 1, true) or string.find(tag, "scarh", 1, true) or string.find(tag, "scarx17", 1, true) or string.find(tag, "fal", 1, true) or string.find(tag, "g28", 1, true) or string.find(tag, "dvl", 1, true) or string.find(tag, "t5000", 1, true) or string.find(tag, "mdr762", 1, true) or cl == "arc9_eft_mdr" or string.find(tag, "sa58", 1, true) or string.find(tag, "m60", 1, true) then return "7.62×51" end
    if string.find(tag, "mp7", 1, true) then return "4.6×30" end
    if string.find(tag, "p90", 1, true) or string.find(tag, "57", 1, true) or string.find(tag, "fiveseven", 1, true) then return "5.7×28" end
    if string.find(tag, "deagle", 1, true) then return ".50 AE" end
    if string.find(tag, "cr200", 1, true) or string.find(tag, "cr50", 1, true) or string.find(tag, "357", 1, true) then return ".357" end
    if string.find(tag, "ump", 1, true) or string.find(tag, "vector45", 1, true) or string.find(tag, "m1911", 1, true) or string.find(tag, "usp", 1, true) or string.find(tag, "45", 1, true) then return ".45 ACP" end
    if string.find(tag, "kedr", 1, true) or string.find(tag, "klin", 1, true) or string.find(tag, "aps", 1, true) or string.find(tag, "pm", 1, true) or string.find(tag, "pb", 1, true) or string.find(tag, "makarov", 1, true) then return "9×18" end
    if string.find(tag, "saiga", 1, true) or string.find(tag, "m870", 1, true) or string.find(tag, "m590", 1, true) or string.find(tag, "mr133", 1, true) or string.find(tag, "mp133", 1, true) or string.find(tag, "mr153", 1, true) or string.find(tag, "mp153", 1, true) or string.find(tag, "mr155", 1, true) or string.find(tag, "mp155", 1, true) or string.find(tag, "m3super", 1, true) or string.find(tag, "toz", 1, true) or string.find(tag, "benelli", 1, true) or string.find(tag, "aa12", 1, true) or string.find(tag, "shotgun", 1, true) or string.find(tag, "mr43", 1, true) or string.find(tag, "mp43", 1, true) or string.find(tag, "mts255", 1, true) then return "12×70" end
    if string.find(tag, "glock", 1, true) or string.find(tag, "mp5", 1, true) or string.find(tag, "mp9", 1, true) or string.find(tag, "mpx", 1, true) or string.find(tag, "pp19", 1, true) or string.find(tag, "vityaz", 1, true) or string.find(tag, "p226", 1, true) or string.find(tag, "m9", 1, true) or string.find(tag, "stm9", 1, true) or string.find(tag, "vector9", 1, true) or string.find(tag, "grach", 1, true) or string.find(tag, "mp443", 1, true) or string.find(tag, "pl15", 1, true) or string.find(tag, "uzi", 1, true) or string.find(tag, "pd20", 1, true) then return "9×19" end
    return nil
end

-- ═══ MW Base: ёмкость магазина из таблицы обвеса (HUB-V5.9.7) ═══
-- В MW Base поле Stats у обвеса обычно ФУНКЦИЯ (Stats = function(self) ... end), а не таблица,
-- поэтому раньше ёмкость магазинов MW вообще не читалась: оружие получало дефолт по классу (30).
-- Так Holger-26 с барабаном на 100 патронов показывал 30/30, а барабаны 60/80/100 не появлялись
-- в списке магазинов. Теперь: таблица -> функция (pcall) -> Primary.ClipSize -> число из имени.
local function mwCapFromText(txt)
    local s = string.lower(tostring(txt or ""))
    if s == "" then return nil end
    -- ВАЖНО: нельзя брать «просто первое число» — в именах MW сидят цифры модели
    -- (mgolf36 = 36, mike14, kilo141...). Берём число ТОЛЬКО рядом со словами mag/drum/round.
    local pats = {
        "(%d+)%s*mag",            -- 60mag
        "mag[%a_%-]*(%d+)",       -- mag_100, mag_ak_100
        "drum[%a_%-]*(%d+)",      -- drum_100
        "(%d+)%s*round",          -- 100round
        "(%d+)%s*rd",             -- 100rd
    }
    for _, pat in ipairs(pats) do
        for num in string.gmatch(s, pat) do
            local n = tonumber(num)
            if n and n >= 5 and n <= 250 then return n end
        end
    end
    return nil
end

local function mwAttMagCap(attTbl, attCls)
    local cap
    if istable(attTbl) then
        if istable(attTbl.Stats) then
            cap = tonumber(attTbl.Stats.ClipSize) or tonumber(attTbl.Stats.MagSize) or tonumber(attTbl.Stats.Clip)
        end
        if not cap and type(attTbl.Stats) == "function" then
            local ok, st = pcall(attTbl.Stats, attTbl)
            if ok and istable(st) then
                cap = tonumber(st.ClipSize) or tonumber(st.MagSize) or tonumber(st.Clip)
            end
        end
        if not cap and istable(attTbl.Primary) then cap = tonumber(attTbl.Primary.ClipSize) end
        if not cap then
            cap = tonumber(attTbl.ClipSize) or tonumber(attTbl.MagSize)
                or tonumber(attTbl.ClipSizeOverride) or tonumber(attTbl.Override_ClipSize)
        end
        if not cap then
            cap = mwCapFromText(attTbl.Name) or mwCapFromText(attTbl.PrintName) or mwCapFromText(attTbl.Model)
        end
    end
    if not cap then cap = mwCapFromText(attCls) end
    if cap and cap >= 5 and cap <= 250 then return math.floor(cap) end
    return nil
end

-- Ёмкость СТОКОВОГО магазина MW: grp[1] группы magazines (именно он стоит на оружии из пака)
local function mwDefaultMagCap(sw)
    if not istable(sw) or not istable(sw.Customization) then return nil end
    for _, grp in ipairs(sw.Customization) do
        if istable(grp) then
            local grpStr = string.lower(tostring(grp.Name or grp.Category or ""))
            local isMag = string.find(grpStr, "mag", 1, true) ~= nil
            if not isMag then
                for k = 1, #grp do
                    local ac = string.lower(tostring(grp[k] or ""))
                    if string.find(ac, "_mag", 1, true) or string.find(ac, "mag_", 1, true) or string.find(ac, "drum", 1, true) then
                        isMag = true; break
                    end
                end
            end
            if isMag then
                local first = grp[1]
                if isstring(first) and first ~= "" then
                    local cap = mwAttMagCap(istable(MW_ATTS) and MW_ATTS[first] or nil, first)
                    if cap then return cap, first end
                end
                for k = 1, #grp do
                    local ac = grp[k]
                    if isstring(ac) and ac ~= "" then
                        local cap = mwAttMagCap(istable(MW_ATTS) and MW_ATTS[ac] or nil, ac)
                        if cap then return cap, ac end
                    end
                end
            end
        end
    end
    return nil
end

-- доступ из других файлов (дамп в консоль)
E.MwAttMagCap = mwAttMagCap
E.MwDefaultMagCap = mwDefaultMagCap

function E.ResolveWeaponCaliber(cls, sw, cssIt, tier, rawAmmo)
    local cl = string.lower(tostring(cls or ""))
    local nameLow = string.lower(tostring(sw and sw.PrintName or ""))
    local realCal = EXACT_WEAPON_CAL[cl]
    if not realCal and cssIt and cssIt.ammo and CSS_AMMO_CAL[string.lower(cssIt.ammo)] then
        realCal = CSS_AMMO_CAL[string.lower(cssIt.ammo)]
    end
    if not realCal then
        realCal = guessEFTCaliber(cl, nameLow, sw)
    end
    if not realCal then
        local al = string.lower(tostring(rawAmmo or ""))
        if al == "pistol" or al == "alyxgun" or al == "smg1" then realCal = "9×19"
        elseif al == "buckshot" then realCal = "12×70"
        elseif al == "357" then realCal = ".357"
        elseif al == "xbowbolt" or al == "sniperpenetratedround" then realCal = "7.62×54R"
        elseif al == "rpg_round" then realCal = "RPG"
        elseif tier == "nade" or (E.Launchers and E.Launchers[cl]) then realCal = "RPG"
        elseif tier == "shotgun" then realCal = "12×70"
        elseif tier == "pistol" or tier == "smg" then realCal = "9×19"
        elseif tier == "sniper" then realCal = "7.62×54R"
        else realCal = "5.56×45" end
    end

    local boxId = E.CALIBER_TO_BOX[realCal] or "ammo_556x45"
    -- ARC9 EFT задаёт базовый sw.ClipSize = 1 (патронник!), поэтому приоритет у реальной ёмкости из dump_mags.txt
    local realCap = E.REAL_MAG_CAPS and tonumber(E.REAL_MAG_CAPS[cl]) or 0
    -- MW Base: ёмкость СТОКОВОГО магазина из пака важнее Primary.ClipSize.
    -- По дампу zdf_mw_mag_dump: mg_mgolf36 (Holger-26) — WEP.ClipSize=nil, Primary.ClipSize=30,
    -- а стоковый attachment_vm_lm_mgolf36_drummag = 100 патронов. Раньше выигрывал 30.
    local mwStockCap = nil
    if istable(sw) and istable(sw.Customization) then
        local isMwBase = (string.sub(cl, 1, 3) == "mg_")
        if not isMwBase and A and A.GetWeaponBaseType then
            local ok, bt = pcall(A.GetWeaponBaseType, cls)
            isMwBase = ok and bt == "mw"
        end
        if isMwBase then mwStockCap = mwDefaultMagCap(sw) end
    end

    local clip = 0
    if realCap and realCap > 1 then
        clip = realCap
    elseif mwStockCap and mwStockCap > 1 then
        clip = mwStockCap
    else
        clip = (cssIt and tonumber(cssIt.clip))
            or (sw and tonumber(sw.ClipSize))
            or (sw and sw.Primary and tonumber(sw.Primary.ClipSize))
            or 0
    end
    -- MW Base: если SWEP не задаёт ClipSize (частый случай), берём ёмкость стокового магазина
    -- из Customization. Без этого Holger-26 получал 30 вместо барабана на 100.
    if clip <= 1 and istable(sw) and istable(sw.Customization) then
        local mwCap = mwDefaultMagCap(sw)
        if mwCap and mwCap > 1 then clip = mwCap end
    end
    if clip <= 1 and string.sub(cl, 1, 9) == "arc9_eft_" and not E.TUBE_WEAPONS[cl] then
        local defClip = { pistol = 15, smg = 30, shotgun = 5, rifle = 30, sniper = 10, mg = 100, nade = 1 }
        clip = defClip[tier or "rifle"] or 30
    end
    if clip <= 0 then
        local defClip = { pistol = 15, smg = 30, shotgun = 6, rifle = 30, sniper = 10, mg = 100, nade = 1 }
        clip = defClip[tier or "rifle"] or 30
    end
    clip = math.Clamp(math.floor(clip), 1, 250)

    local isTube = E.TUBE_WEAPONS[cl] or false
    if not isTube and tier == "shotgun" and clip <= 8 and not string.find(cl, "saiga", 1, true) and not string.find(cl, "oscar", 1, true) and not string.find(cl, "aa12", 1, true) and not string.find(cl, "aalpha", 1, true) and not string.find(cl, "toz106", 1, true) then
        isTube = true
    end
    if not isTube and string.find(nameLow, "revolver", 1, true) then isTube = true end

    local magW, magH, magWeight, magPrice
    local isPistolTier = (tier == "pistol")
    if clip <= 10 then
        magW, magH, magWeight, magPrice = 1, 1, 0.16, 45
    elseif clip <= 20 and isPistolTier then
        magW, magH, magWeight, magPrice = 1, 1, 0.22, 60
    elseif clip <= 20 then
        -- Автоматные/винтовочные/ПП магазины на 11–20 патр. (AS Val 9×39, VSS, SCAR-H, FAL, ASh-12, M14 и т.д.) — 1×2!
        magW, magH, magWeight, magPrice = 1, 2, 0.30, 85
    elseif clip <= 40 then
        magW, magH, magWeight, magPrice = 1, 2, 0.36, 95
    elseif clip <= 75 then
        magW, magH, magWeight, magPrice = 2, 2, 0.72, 175
    else
        magW, magH, magWeight, magPrice = 2, 2, 1.55, 290
    end

    return {
        realCal   = realCal,
        boxId     = boxId,
        clipSize  = clip,
        isTube    = isTube,
        magW      = magW,
        magH      = magH,
        magWeight = magWeight,
        magPrice  = magPrice,
    }
end

function E.CanAmmoFeedCaliber(ammoDef, realCal)
    if not ammoDef or ammoDef.cat ~= "ammo" or ammoDef.isSpeedloader then return false end
    -- Закрытые коробки/пачки/цинки нельзя заряжать напрямую — сначала распаковать в одиночные патроны (round_*)!
    if ammoDef.isAmmoBox then return false end
    if ammoDef.ammoType == "__ACTIVE__" then return true end
    if ammoDef.ammoType == "Grenade" then return false end
    if ammoDef.caliber and realCal and ammoDef.caliber == realCal then return true end
    local broad = BROAD_COMPAT[ammoDef.id or ""]
    if broad and realCal and broad[realCal] then return true end
    return false
end

function E.CanUnpackFeedCaliber(ammoDef, realCal)
    if not ammoDef or not ammoDef.isAmmoBox or not ammoDef.unpackTo then return false end
    if ammoDef.caliber and realCal and ammoDef.caliber == realCal then return true end
    local broad = BROAD_COMPAT[ammoDef.id or ""]
    if broad and realCal and broad[realCal] then return true end
    return false
end

function E.ParseMagItemId(id)
    if not isstring(id) or string.sub(id, 1, 4) ~= "mag:" then return nil, nil end
    local rest = string.sub(id, 5)
    local sepPos = string.find(rest, "@", 1, true) or string.find(rest, "~", 1, true)
    if sepPos then
        return string.sub(rest, 1, sepPos - 1), string.sub(rest, sepPos)
    end
    return rest, nil
end

function E.IsMagItem(id)
    return isstring(id) and string.sub(id, 1, 4) == "mag:"
end

function E.MagWeaponOf(id)
    local cls = E.ParseMagItemId(id)
    return cls
end

function E.MagTagOf(id)
    local _, tag = E.ParseMagItemId(id)
    return tag
end

function E.MakeMagItemId(cls, tag)
    local base = "mag:" .. tostring(cls or "")
    if isstring(tag) and tag ~= "" then
        local first = string.sub(tag, 1, 1)
        if first ~= "@" and first ~= "~" then tag = "@" .. tag end
        return base .. tag
    end
    return base
end

local magDefCache = {}

local function magModelFor(cls, cap, realCal)
    local cl = string.lower(tostring(cls or ""))
    local function has(p)
        return p and (not file or not file.Exists or file.Exists(p, "GAME"))
    end
    local realMdl = E.REAL_MAG_MODELS and E.REAL_MAG_MODELS[cl] or nil
    if realMdl and has(realMdl) then
        return realMdl
    end
    -- Умный подбор реальной 3D-модели магазина для любых старых/прочих стволов (TacRP / M9K:R / UPLP)
    local FUZZY_MAGS = {
        { "p226", "models/weapons/arc9/darsu_eft/mods/mag_p226_15.mdl" },
        { "p228", "models/weapons/w_pist_p250_mag.mdl" },
        { "sig",  "models/weapons/arc9/darsu_eft/mods/mag_p226_15.mdl" },
        { "glock","models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl" },
        { "g17",  "models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl" },
        { "g18",  "models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl" },
        { "g19",  "models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl" },
        { "1911", "models/weapons/arc9/darsu_eft/mods/mag_1911_7_m45.mdl" },
        { "m9",   "models/weapons/arc9/darsu_eft/mods/mag_m9a3.mdl" },
        { "beret","models/weapons/arc9/darsu_eft/mods/mag_m9a3.mdl" },
        { "usp",  "models/weapons/arc9/darsu_eft/mods/mag_hk_usp.mdl" },
        { "deagl","models/weapons/arc9/darsu_eft/mods/mag_deagle_7.mdl" },
        { "57",   "models/weapons/arc9/darsu_eft/mods/57mag.mdl" },
        { "fives","models/weapons/arc9/darsu_eft/mods/57mag.mdl" },
        { "mp5",  "models/weapons/arc9/darsu_eft/mods/mag_mp5_hk_std_curved_9x19_30.mdl" },
        { "mp7",  "models/weapons/arc9/darsu_eft/mods/mag_mp7_hk_std_46x30_30.mdl" },
        { "mp9",  "models/weapons/arc9/darsu_eft/mods/mag_mp9_25.mdl" },
        { "mpx",  "models/weapons/arc9/darsu_eft/mods/mag_mpx_30.mdl" },
        { "p90",  "models/weapons/arc9/darsu_eft/mods/p90mag.mdl" },
        { "ump",  "models/weapons/arc9/darsu_eft/mods/mag_hk_ump.mdl" },
        { "uzi",  "models/weapons/arc9/darsu_eft/mods/mag_uzi_32.mdl" },
        { "mac10","models/weapons/w_smg_mac10_mag.mdl" },
        { "ppsh", "models/weapons/arc9/darsu_eft/mods/mag_ppsh_71.mdl" },
        { "ak74", "models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl" },
        { "ak105","models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl" },
        { "ak12", "models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl" },
        { "ak",   "models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l10_762x39_30.mdl" },
        { "m4",   "models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl" },
        { "m16",  "models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl" },
        { "hk416","models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl" },
        { "ar15", "models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl" },
        { "aug",  "models/weapons/arc9/darsu_eft/mods/mag_aug_30.mdl" },
        { "g36",  "models/weapons/arc9/darsu_eft/mods/mag_g36_30.mdl" },
        { "famas","models/weapons/w_rif_famas_mag.mdl" },
        { "galil","models/weapons/w_rif_galilar_mag.mdl" },
        { "scar", "models/weapons/arc9/darsu_eft/mods/mag_scar17_mag_dropped.mdl" },
        { "fal",  "models/weapons/arc9/darsu_eft/mods/mag_fal_ds_arms_fal_sa58_762x51_20.mdl" },
        { "svd",  "models/weapons/arc9/darsu_eft/mods/mag_svd_10_dropped.mdl" },
        { "val",  "models/weapons/arc9/darsu_eft/mods/mag_val2_20.mdl" },
        { "vss",  "models/weapons/arc9/darsu_eft/mods/mag_val2_10.mdl" },
        { "saiga","models/weapons/arc9/darsu_eft/mods/mag_saiga12_std.mdl" },
        { "pkm",  "models/weapons/arc9/darsu_eft/mods/mag_pkm_dropped.mdl" },
        { "m249", "models/weapons/w_mach_m249_mag.mdl" },
        { "awp",  "models/weapons/w_snip_awp_mag.mdl" },
    }
    for _, pair in ipairs(FUZZY_MAGS) do
        if string.find(cl, pair[1], 1, true) and has(pair[2]) then
            return pair[2]
        end
    end
    -- Последний fallback — всё равно настоящий 3D-магазин по калибру (НЕ коробка патронов!)
    if cap > 75 and has("models/weapons/arc9/darsu_eft/mods/mag_pkm_dropped.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_pkm_dropped.mdl" end
    if realCal == "12×70" and has("models/weapons/arc9/darsu_eft/mods/mag_saiga12_std.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_saiga12_std.mdl" end
    if realCal == "5.45×39" and has("models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl" end
    if realCal == "5.56×45" and has("models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl" end
    if realCal == "7.62×39" and has("models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l10_762x39_30.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l10_762x39_30.mdl" end
    if realCal == "7.62×51" and has("models/weapons/arc9/darsu_eft/mods/mag_ar10_magpul_pmag_sr_gen_3_762x51_20.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_ar10_magpul_pmag_sr_gen_3_762x51_20.mdl" end
    if realCal == "7.62×54R" and has("models/weapons/arc9/darsu_eft/mods/mag_svd_10_dropped.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_svd_10_dropped.mdl" end
    if realCal == "9×39" and has("models/weapons/arc9/darsu_eft/mods/mag_val2_20.mdl") then return "models/weapons/arc9/darsu_eft/mods/mag_val2_20.mdl" end
    if (realCal == "9×19" or realCal == "9×18" or realCal == ".45 ACP" or realCal == "5.7×28" or realCal == "4.6×30") and has("models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl") then
        return "models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl"
    end
    return "models/items/boxsrounds.mdl"
end

-- Официальные 2D PNG-иконки магазинов EFT (materials/zdf_extract/icons/mags/mag_<tpl>.png)
local MAG_ICON_DIR = "materials/zdf_extract/icons/mags/mag_"
local function magPng(tpl) return MAG_ICON_DIR .. tpl .. ".png" end

local function pickClosestTpl(list, cap)
    if not istable(list) or #list == 0 then return nil end
    local bestTpl, bestDist = list[1][2], math.abs((cap or 0) - list[1][1])
    for i = 2, #list do
        local d = math.abs((cap or 0) - list[i][1])
        if d < bestDist then
            bestDist = d
            bestTpl = list[i][2]
        end
    end
    return bestTpl
end

local FAMILY_MAG_ICONS = {
    ["АК 5.45"]   = { { 10, "55d4837c4bdc2d1d4e8b456c" }, { 20, "64b9e265c94d0d15c5027e35" }, { 30, "55d480c04bdc2d1d4e8b456a" }, { 45, "55d481904bdc2d8c2f8b456a" }, { 60, "55d482194bdc2d1d4e8b456b" }, { 95, "5bed625c0db834001c062946" } },
    ["АК 7.62"]   = { { 30, "5a01c29586f77474660c694c" }, { 40, "5b1fb3e15acfc4001637f068" }, { 50, "5cfe8010d7ad1a59283b14c6" }, { 75, "5cbdc23eae9215001136a407" } },
    ["АК 5.56"]   = { { 30, "5ac66c5d5acfc4001718d314" }, { 45, "6764139c44b3c96e7b0e2f7b" } },
    ["STANAG"]    = { { 10, "5aaa5e60e5b5b000140293d6" }, { 20, "5448c1d04bdc2dff2f8b4569" }, { 30, "5aaa5dfee5b5b000140293d3" }, { 40, "544a378f4bdc2d30388b4567" }, { 60, "59c1383d86f774290a37e0ca" }, { 100, "6761765f1f08ed5e8800b7a6" } },
    ["AR-10"]     = { { 10, "5df8f535bb49d91fb446d6b0" }, { 20, "5a3501acc4a282000d72293a" }, { 25, "65293c7a17e14363030ad308" }, { 50, "6761770e48fa5c377e06fc3c" } },
    ["Glock"]     = { { 17, "5a718b548dc32e000d46d262" }, { 21, "5a718da68dc32e000d46d264" }, { 33, "5a7ad2e851dfba0016153692" }, { 50, "5a718f958dc32e00094b97e7" } },
    ["MP5"]       = { { 20, "5d2f213448f0355009199284" }, { 30, "5926c3b286f774640d189b6b" }, { 50, "5a351711c4a282000b1521a4" } },
    ["MP7"]       = { { 20, "5ba264f6d4351e0034777d52" }, { 30, "5ba2657ed4351e0035628ff2" }, { 40, "5ba26586d4351e44f824b340" } },
    ["ВАЛ/СР-3М"] = { { 10, "57838f0b2459774a256959b2" }, { 20, "57838f9f2459774a150289a0" }, { 30, "5a9e81fba2750c00164f6b11" } },
    ["СВД"]       = { { 10, "5c471c442e221602b542a6f8" }, { 20, "5c88f24b2e22160bc12c69a6" } },
    ["ПКМ/ПКП"]   = { { 100, "646372518610c40fc20204e8" } },
    ["M60"]       = { { 100, "660ea4453786cc0af808a1be" } },
    ["Сайга-12"]  = { { 5, "57616a9e2459773c7a400234" }, { 10, "5a966f51a2750c00156aacf6" }, { 20, "5cf8f3b0d7f00c00217872ef" } },
    ["DEagle"]    = { { 7, "668fe5c5f35310705d02b696" }, { 9, "669fa435803b94fb5d0e3a76" } },
    ["M1911"]     = { { 7, "5e81c4ca763d9f754677befa" }, { 11, "5ef3448ab37dfd6af863525c" } },
    ["АПС"]       = { { 20, "5a17fb03fcdbcbcae668728f" } },
    ["ПМ/ПБ"]     = { { 8, "5448c12b4bdc2d02308b456f" }, { 84, "55d485be4bdc2d962f8b456f" } },
    ["ПП-19"]     = { { 10, "5998529a86f774647f44f421" }, { 20, "5c0673fb0db8340023300271" }, { 30, "599860ac86f77436b225ed1a" }, { 50, "6749c40822a2740bb408d066" } },
    ["FAL/RFB"]   = { { 10, "5b7bef1e5acfc43d82528402" }, { 20, "5b099ac65acfc400186331e1" }, { 30, "5b7bef5d5acfc43bca7067a3" }, { 50, "5b7bef9c5acfc43d102852ec" } },
}

local KEYWORD_MAG_ICONS = {
    { "p90",        { { 50, "5cc70093e4a949033c734312" } } },
    { "papa90",     { { 50, "5cc70093e4a949033c734312" } } },
    { "mp9",        { { 15, "5de8e8dafd6b4e6e2276dc32" }, { 20, "5de8ea8ffd6b4e6e2276dc35" }, { 25, "5de8eaadbbaf010b10528a6d" }, { 30, "5de8eac42a78646d96665d91" } } },
    { "mpx",        { { 20, "5c5db6552e2216001026119d" }, { 30, "5894a05586f774094708ef75" }, { 41, "5c5db6652e221600113fba51" }, { 50, "5c5db6742e2216000f1b2852" } } },
    { "ump",        { { 25, "5fc3e466187fea44d52eda90" } } },
    { "ppsh",       { { 35, "5ea034eb5aad6446a939737b" }, { 71, "5ea034f65aad6446a939737e" } } },
    { "uzi",        { { 20, "66992713ae08c5c29e0c4f97" }, { 25, "6699271b9950f5f4cd060299" }, { 40, "66992725ae08c5c29e0c4f9a" }, { 50, "6699272a3c4fda6471005cc1" }, { 100, "676176a162e0497044079f46" } } },
    { "uzulu",      { { 20, "66992713ae08c5c29e0c4f97" }, { 40, "66992725ae08c5c29e0c4f9a" }, { 50, "6699272a3c4fda6471005cc1" } } },
    { "kedr",       { { 20, "57d14e1724597714010c3f4b" }, { 30, "57d1519e24597714373db79d" } } },
    { "klin",       { { 20, "57d14e1724597714010c3f4b" }, { 30, "57d1519e24597714373db79d" } } },
    { "sr1mp",      { { 18, "59f99a7d86f7745b134aa97b" } } },
    { "sr2m",       { { 20, "633a98eab8b0506e48497c1a" }, { 30, "62e153bcdb1a5c41971c1b5b" } } },
    { "tt33",       { { 8,  "571a29dc2459771fb2755a6a" } } },
    { "m9a3",       { { 17, "5cadc2e0ae9215051e1c21e7" } } },
    { "mg_m9",      { { 17, "5cadc2e0ae9215051e1c21e7" } } },
    { "elite",      { { 17, "5cadc2e0ae9215051e1c21e7" } } },
    { "p226",       { { 15, "56d59948d2720bb7418b4582" }, { 20, "5c920e902e221644f31c3c99" } } },
    { "mp443",      { { 18, "576a5ed62459771e9c2096cb" } } },
    { "grach",      { { 18, "576a5ed62459771e9c2096cb" } } },
    { "usp",        { { 12, "6193d338de3cdf1d2614a6fc" } } },
    { "fiveseven",  { { 20, "5d3eb5eca4b9363b1f22f8e4" } } },
    { "five_seven", { { 20, "5d3eb5eca4b9363b1f22f8e4" } } },
    { "pl15",       { { 16, "602286df23506e50807090c6" } } },
    { "g36",        { { 30, "62307b7b10d2321fa8741921" } } },
    { "golf36",     { { 30, "62307b7b10d2321fa8741921" } } },
    { "aug",        { { 10, "630e1adbbd357927e4007c09" }, { 30, "62e7c98b550c8218d602cbb4" }, { 42, "630e295c984633f1fb0e7c30" } } },
    { "sv98",       { { 10, "559ba5b34bdc2d1f1a8b4582" } } },
    { "m700",       { { 5,  "5ce69cbad7f00c00b61c5098" }, { 10, "5bfeaa0f0db834001b734927" } } },
    { "dvl",        { { 10, "5888988e24597752fe43a6fa" } } },
    { "t5000",      { { 5,  "5df25b6c0b92095fd441e4cf" } } },
    { "axmc",       { { 10, "628120fd5631d45211793c9f" } } },
    { "ash12",      { { 10, "5caf1041ae92157c28402e3f" }, { 20, "5caf1109ae9215753c44119f" } } },
    { "asierra12",  { { 10, "5caf1041ae92157c28402e3f" }, { 20, "5caf1109ae9215753c44119f" } } },
    { "aa12",       { { 8,  "66ffaab91f7492c901027bb8" }, { 20, "6709133fa532466d5403fb7c" } } },
    { "aalpha12",   { { 8,  "66ffaab91f7492c901027bb8" }, { 20, "6709133fa532466d5403fb7c" } } },
    { "rpd",        { { 100, "6513f0a194c72326990a3868" } } },
    { "pkm",        { { 100, "646372518610c40fc20204e8" } } },
    { "pkp",        { { 100, "646372518610c40fc20204e8" } } },
    { "pkilo",      { { 100, "646372518610c40fc20204e8" } } },
    { "m60",        { { 100, "660ea4453786cc0af808a1be" } } },
    { "m249",       { { 100, "660ea4453786cc0af808a1be" } } },
    { "toz106",     { { 2,  "5a38ee51c4a282000c5a955c" }, { 4, "5a38ed75c4a28232996e40c6" }, { 5, "5c6161fb2e221600113fbde5" } } },
    { "sks",        { { 10, "587df3a12459772c28142567" }, { 20, "587df583245977373c4f1129" }, { 35, "5c5970672e221602b21d7855" }, { 75, "61695095d92c473c7702147a" } } },
    { "m1a",        { { 10, "64b9e2037fdfb81df81e3c25" }, { 20, "5aaf8a0be5b5b00015693243" }, { 30, "5addcce35acfc4001a5fc635" }, { 50, "5addccf45acfc400185c2989" } } },
    { "m14",        { { 20, "5aaf8a0be5b5b00015693243" }, { 30, "5addcce35acfc4001a5fc635" }, { 50, "5addccf45acfc400185c2989" } } },
    { "mike14",     { { 20, "5aaf8a0be5b5b00015693243" }, { 30, "5addcce35acfc4001a5fc635" }, { 50, "5addccf45acfc400185c2989" } } },
    { "scarh",      { { 20, "618168dc8004cc50514c34fc" } } },
    { "scar17",     { { 20, "618168dc8004cc50514c34fc" } } },
    { "scar",       { { 30, "61840bedd92c473c77021635" } } },
    { "9a91",       { { 20, "6450ec2e7da7133e5a09ca96" } } },
    { "vsk",        { { 20, "6450ec2e7da7133e5a09ca96" } } },
    { "saiga",      { { 5,  "57616a9e2459773c7a400234" }, { 10, "5a966f51a2750c00156aacf6" }, { 20, "5cf8f3b0d7f00c00217872ef" } } },
    { "vepr",       { { 5,  "57616a9e2459773c7a400234" }, { 10, "5a966f51a2750c00156aacf6" } } },
    { "rpk16",      { { 30, "55d480c04bdc2d1d4e8b456a" }, { 45, "55d481904bdc2d8c2f8b456a" }, { 95, "5bed625c0db834001c062946" } } },
    { "ak12",       { { 30, "5bed61680db834001d2c45ab" }, { 45, "55d481904bdc2d8c2f8b456a" }, { 60, "55d482194bdc2d1d4e8b456b" }, { 95, "5bed625c0db834001c062946" } } },
    { "ak_12",      { { 30, "5bed61680db834001d2c45ab" }, { 45, "55d481904bdc2d8c2f8b456a" }, { 60, "55d482194bdc2d1d4e8b456b" }, { 95, "5bed625c0db834001c062946" } } },
    { "rpk",        { { 40, "5b1fb3e15acfc4001637f068" }, { 75, "5cbdc23eae9215001136a407" } } },
}

local CALIBER_MAG_ICONS = {
    ["9×19"]     = { { 17, "5a718b548dc32e000d46d262" }, { 30, "5926c3b286f774640d189b6b" }, { 50, "5a718f958dc32e00094b97e7" } },
    ["9×18"]     = { { 8,  "5448c12b4bdc2d02308b456f" }, { 20, "5a17fb03fcdbcbcae668728f" }, { 30, "57d1519e24597714373db79d" }, { 84, "55d485be4bdc2d962f8b456f" } },
    ["9×21"]     = { { 18, "59f99a7d86f7745b134aa97b" }, { 30, "62e153bcdb1a5c41971c1b5b" } },
    ["7.62×25"]  = { { 8,  "571a29dc2459771fb2755a6a" }, { 35, "5ea034eb5aad6446a939737b" }, { 71, "5ea034f65aad6446a939737e" } },
    [".45 ACP"]  = { { 7,  "5e81c4ca763d9f754677befa" }, { 12, "6193d338de3cdf1d2614a6fc" }, { 25, "5fc3e466187fea44d52eda90" } },
    ["5.7×28"]   = { { 20, "5d3eb5eca4b9363b1f22f8e4" }, { 50, "5cc70093e4a949033c734312" } },
    ["4.6×30"]   = { { 20, "5ba264f6d4351e0034777d52" }, { 30, "5ba2657ed4351e0035628ff2" }, { 40, "5ba26586d4351e44f824b340" } },
    [".357"]     = { { 6,  "619f54a1d25cbd424731fb99" }, { 9,  "669fa435803b94fb5d0e3a76" } },
    [".50 AE"]   = { { 7,  "668fe5c5f35310705d02b696" } },
    ["5.45×39"]  = { { 30, "55d480c04bdc2d1d4e8b456a" }, { 45, "55d481904bdc2d8c2f8b456a" }, { 60, "55d482194bdc2d1d4e8b456b" }, { 95, "5bed625c0db834001c062946" } },
    ["5.56×45"]  = { { 20, "5448c1d04bdc2dff2f8b4569" }, { 30, "5aaa5dfee5b5b000140293d3" }, { 40, "544a378f4bdc2d30388b4567" }, { 60, "59c1383d86f774290a37e0ca" }, { 100, "6761765f1f08ed5e8800b7a6" } },
    [".300 BLK"] = { { 20, "5448c1d04bdc2dff2f8b4569" }, { 30, "5aaa5dfee5b5b000140293d3" }, { 60, "59c1383d86f774290a37e0ca" } },
    ["7.62×39"]  = { { 30, "5a01c29586f77474660c694c" }, { 40, "5b1fb3e15acfc4001637f068" }, { 50, "5cfe8010d7ad1a59283b14c6" }, { 75, "5cbdc23eae9215001136a407" } },
    ["6.8×51"]   = { { 20, "5a3501acc4a282000d72293a" }, { 25, "65293c7a17e14363030ad308" } },
    ["7.62×51"]  = { { 10, "5df8f535bb49d91fb446d6b0" }, { 20, "5a3501acc4a282000d72293a" }, { 50, "6761770e48fa5c377e06fc3c" }, { 100, "660ea4453786cc0af808a1be" } },
    ["7.62×54R"] = { { 10, "5c471c442e221602b542a6f8" }, { 20, "5c88f24b2e22160bc12c69a6" }, { 100, "646372518610c40fc20204e8" } },
    ["9×39"]     = { { 10, "57838f0b2459774a256959b2" }, { 20, "57838f9f2459774a150289a0" }, { 30, "5a9e81fba2750c00164f6b11" } },
    [".366 TKM"] = { { 30, "5a01c29586f77474660c694c" }, { 40, "5b1fb3e15acfc4001637f068" } },
    ["12×70"]    = { { 5,  "57616a9e2459773c7a400234" }, { 10, "5a966f51a2750c00156aacf6" }, { 20, "5cf8f3b0d7f00c00217872ef" } },
    ["20×70"]    = { { 2,  "5a38ee51c4a282000c5a955c" }, { 4,  "5a38ed75c4a28232996e40c6" }, { 5,  "5c6161fb2e221600113fbde5" } },
    [".338 LM"]  = { { 10, "628120fd5631d45211793c9f" } },
    ["12.7×55"]  = { { 10, "5caf1041ae92157c28402e3f" }, { 20, "5caf1109ae9215753c44119f" } },
}

function E.ResolveMagIcon(cls, famLabel, cap, realCal)
    local cl = string.lower(tostring(cls or ""))
    -- 1. Точное совпадение по подстроке класса оружия (специфичные стволы вроде P90/MP9/ASh-12/PKM/RPD/TOZ-106)
    for _, pair in ipairs(KEYWORD_MAG_ICONS) do
        if string.find(cl, pair[1], 1, true) then
            local tpl = pickClosestTpl(pair[2], cap)
            if tpl then return magPng(tpl) end
        end
    end
    -- 2. Семейство магазинов (АК 5.45 / АК 7.62 / STANAG / AR-10 / Glock / MP5 / MP7 / Сайга-12 / FAL и т.д.)
    if famLabel and FAMILY_MAG_ICONS[famLabel] then
        local tpl = pickClosestTpl(FAMILY_MAG_ICONS[famLabel], cap)
        if tpl then return magPng(tpl) end
    end
    -- 3. Fallback по реальному калибру и ближайшей ёмкости
    if realCal and CALIBER_MAG_ICONS[realCal] then
        local tpl = pickClosestTpl(CALIBER_MAG_ICONS[realCal], cap)
        if tpl then return magPng(tpl) end
    end
    return magPng("5aaa5dfee5b5b000140293d3")
end

-- Семейная совместимость магазинов: если у двух стволов одинаковая 3D-модель магазина И одинаковый калибр
-- (например, все АК 5.45×39, все АК 7.62×39, все STANAG 5.56×45, все Glock 9×19), магазины полностью взаимозаменяемы!
local MAG_FAMILY_LABELS = {
    ["models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl|5.45×39"]  = "АК 5.45",
    ["models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l10_762x39_30.mdl|7.62×39"]    = "АК 7.62",
    ["models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l29_556x45_30.mdl|5.56×45"]    = "АК 5.56",
    ["models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl|5.56×45"] = "STANAG",
    ["models/weapons/arc9/darsu_eft/mods/mag_ar10_magpul_pmag_sr_gen_3_762x51_20.mdl|7.62×51"] = "AR-10",
    ["models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl|9×19"]                    = "Glock",
    ["models/weapons/arc9/darsu_eft/mods/mag_mp5_hk_std_curved_9x19_30.mdl|9×19"]       = "MP5",
    ["models/weapons/arc9/darsu_eft/mods/mag_mp7_hk_std_46x30_30.mdl|4.6×30"]           = "MP7",
    ["models/weapons/arc9/darsu_eft/mods/mag_val2_20.mdl|9×39"]                         = "ВАЛ/СР-3М",
    ["models/weapons/arc9/darsu_eft/mods/mag_svd_10_dropped.mdl|7.62×54R"]              = "СВД",
    ["models/weapons/arc9/darsu_eft/mods/mag_pkm_dropped.mdl|7.62×54R"]                 = "ПКМ/ПКП",
    ["models/weapons/arc9/darsu_eft/mods/mag_pkm_dropped.mdl|7.62×51"]                  = "M60",
    ["models/weapons/arc9/darsu_eft/mods/mag_saiga12_std.mdl|12×70"]                    = "Сайга-12",
    ["models/weapons/arc9/darsu_eft/mods/mag_deagle_7.mdl|.50 AE"]                      = "DEagle",
    ["models/weapons/arc9/darsu_eft/mods/mag_1911_7_m45.mdl|.45 ACP"]                   = "M1911",
    ["models/weapons/arc9/darsu_eft/mods/mag_aps_20.mdl|9×18"]                          = "АПС",
    ["models/weapons/arc9/darsu_eft/mods/mag_pm_8.mdl|9×18"]                            = "ПМ/ПБ",
    ["models/weapons/arc9/darsu_eft/mods/mag_vityaz_30.mdl|9×19"]                       = "ПП-19",
    ["models/weapons/arc9/darsu_eft/mods/mag_fal_ds_arms_fal_sa58_762x51_20.mdl|7.62×51"] = "FAL/RFB",
}

-- Курированный набор культовых расширенных / 4-рядных / барабанных магазинов EFT & MW по семействам!
-- Если в ARC9 EFT или MW Base установлен настоящий обвес-магазин с подходящей ёмкостью — он подтянет его 3D-модель и прикрепится прямо на оружие.
E.SPECIAL_MAG_VARIANTS = {
    ["models/weapons/arc9/darsu_eft/mods/mag_ak74_izhmash_6l23_545x39_30.mdl|5.45×39"] = {
        { cap = 45, label = "6Л26",  w = 1, h = 2, weight = 0.44, price = 420,  keys = { "45", "6l26", "rpk74" } },
        { cap = 60, label = "6Л31",  w = 1, h = 2, weight = 0.62, price = 780,  keys = { "60", "6l31", "quad" } },
        { cap = 95, label = "Барабан", w = 2, h = 2, weight = 1.25, price = 1420, keys = { "95", "drum", "rpk16" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l10_762x39_30.mdl|7.62×39"] = {
        { cap = 40, label = "РПК",   w = 1, h = 2, weight = 0.48, price = 390,  keys = { "40", "bakelite", "pmag" } },
        { cap = 50, label = "X-47",  w = 2, h = 2, weight = 0.85, price = 820,  keys = { "50", "x47", "x-47" } },
        { cap = 75, label = "Барабан", w = 2, h = 2, weight = 1.35, price = 1280, keys = { "75", "drum", "molot" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_ak_izhmash_6l29_556x45_30.mdl|5.56×45"] = {
        { cap = 45, label = "Увел.", w = 1, h = 2, weight = 0.46, price = 440,  keys = { "45", "waffle" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_stanag_magpul_pmag_gen_m3_556x45_30.mdl|5.56×45"] = {
        { cap = 40, label = "PMAG",   w = 1, h = 2, weight = 0.40, price = 410,  keys = { "40", "pmag" } },
        { cap = 60, label = "D-60",   w = 2, h = 2, weight = 0.78, price = 980,  keys = { "60", "d60", "d-60", "surefire", "quad" } },
        { cap = 100, label = "Beta-C", w = 2, h = 2, weight = 1.48, price = 1650, keys = { "100", "mag5", "beta", "drum" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_ar10_magpul_pmag_sr_gen_3_762x51_20.mdl|7.62×51"] = {
        { cap = 25, label = "M118",   w = 1, h = 2, weight = 0.38, price = 420,  keys = { "25", "kac", "pmag" } },
        { cap = 50, label = "X-25",   w = 2, h = 2, weight = 1.05, price = 1240, keys = { "50", "x25", "x-25", "drum" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_glock_std_17.mdl|9×19"] = {
        { cap = 21, label = "PMAG",   w = 1, h = 1, weight = 0.24, price = 240,  keys = { "21", "pmag" } },
        { cap = 33, label = "BigStick", w = 1, h = 2, weight = 0.32, price = 450,  keys = { "33", "31", "bigstick", "ets" } },
        { cap = 50, label = "Барабан", w = 2, h = 2, weight = 0.76, price = 960,  keys = { "50", "drum", "sgmt" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_mp5_hk_std_curved_9x19_30.mdl|9×19"] = {
        { cap = 50, label = "X-5",    w = 2, h = 2, weight = 0.78, price = 880,  keys = { "50", "x5", "x-5", "drum" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_mp7_hk_std_46x30_30.mdl|4.6×30"] = {
        { cap = 40, label = "Увел.",  w = 1, h = 2, weight = 0.38, price = 490,  keys = { "40" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_val2_20.mdl|9×39"] = {
        { cap = 30, label = "СР-3М",  w = 1, h = 2, weight = 0.42, price = 610,  keys = { "30", "sr3" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_svd_10_dropped.mdl|7.62×54R"] = {
        { cap = 20, label = "Увел.",  w = 1, h = 2, weight = 0.42, price = 540,  keys = { "20" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_saiga12_std.mdl|12×70"] = {
        { cap = 10, label = "10р",    w = 1, h = 2, weight = 0.56, price = 520,  keys = { "10", "sb10" } },
        { cap = 20, label = "PowerMag", w = 2, h = 2, weight = 1.15, price = 1180, keys = { "20", "drum", "powermag" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_fal_ds_arms_fal_sa58_762x51_20.mdl|7.62×51"] = {
        { cap = 30, label = "Увел.",  w = 1, h = 2, weight = 0.48, price = 480,  keys = { "30" } },
        { cap = 50, label = "X-FAL",  w = 2, h = 2, weight = 1.08, price = 1220, keys = { "50", "drum", "xfal" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_1911_7_m45.mdl|.45 ACP"] = {
        { cap = 11, label = "Tac",    w = 1, h = 1, weight = 0.22, price = 210,  keys = { "11", "ext" } },
    },
    ["models/weapons/arc9/darsu_eft/mods/mag_vityaz_30.mdl|9×19"] = {
        { cap = 20, label = "Сайга-9", w = 1, h = 2, weight = 0.28, price = 270,  keys = { "20" } },
    },
}

local function catOverlap(slotCat, attCat)
    local sc, ac = {}, {}
    local function fill(dst, v)
        if istable(v) then
            for _, x in ipairs(v) do if isstring(x) then dst[string.lower(x)] = true end end
        elseif isstring(v) and v ~= "" then
            dst[string.lower(v)] = true
        end
    end
    fill(sc, slotCat)
    fill(ac, attCat)
    for k in pairs(sc) do
        if ac[k] then return true end
    end
    return false
end

local function isArcMagSlot(sl)
    if not istable(sl) or sl.Hidden then return false end
    local cs = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
    local cl = string.lower(cs)
    if string.find(cl, "magwell", 1, true) or string.find(cl, "magcatch", 1, true)
        or string.find(cl, "magrelease", 1, true) or string.find(cl, "magpouch", 1, true)
        or string.find(cl, "maglock", 1, true) or string.find(cl, "magbutton", 1, true) then
        return false
    end
    return string.find(cl, "_mag", 1, true) ~= nil
        or string.find(cl, "mag_", 1, true) ~= nil
        or cl == "mag"
        or string.find(cl, "stanag", 1, true) ~= nil
        or string.find(cl, "akmag", 1, true) ~= nil
        or string.find(cl, "pmag", 1, true) ~= nil
        or string.find(cl, "glockmag", 1, true) ~= nil
end

local function collectArcMagSlots(slotList, depth, out, seen)
    out = out or {}
    seen = seen or {}
    depth = depth or 0
    if not istable(slotList) or depth > 4 then return out end
    for _, sl in ipairs(slotList) do
        if istable(sl) and not sl.Hidden then
            if isArcMagSlot(sl) then
                out[#out + 1] = sl
            end
            if depth < 4 and ARC9 and istable(ARC9.Attachments) then
                local inst = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed
                    or ((isstring(sl.DefaultAttName) and sl.DefaultAttName ~= "") and sl.DefaultAttName or nil)
                local attTbl = inst and ARC9.Attachments[inst] or nil
                if attTbl and istable(attTbl.Attachments) and not seen[attTbl] then
                    seen[attTbl] = true
                    collectArcMagSlots(attTbl.Attachments, depth + 1, out, seen)
                end
            end
        end
    end
    return out
end

local function findDefaultArcMagAtt(cls)
    local sw = weapons and weapons.GetStored and weapons.GetStored(cls) or nil
    if not sw or not istable(sw.Attachments) or not (ARC9 and istable(ARC9.Attachments)) then return nil end
    local magSlots = collectArcMagSlots(sw.Attachments, 0)
    for _, sl in ipairs(magSlots) do
        local cand = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed
            or ((isstring(sl.DefaultAttName) and sl.DefaultAttName ~= "") and sl.DefaultAttName or nil)
        if cand and istable(ARC9.Attachments[cand]) then
            local attTbl = ARC9.Attachments[cand]
            local mdl = (isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
            if mdl and file and file.Exists and not file.Exists(mdl, "GAME") then mdl = nil end
            return { attId = cand, model = mdl, source = "arc9" }
        end
    end
    return nil
end

local function parseCapFromText(txt)
    if not isstring(txt) then return nil end
    local tl = string.lower(txt)
    local m = string.match(tl, "(%d+)%s*[-_]?%s*round") or string.match(tl, "(%d+)%s*rnd") or string.match(tl, "(%d+)%s*rd")
    if not m then m = string.match(tl, "_(%d+)$") or string.match(tl, "_(%d+)_") end
    local n = m and tonumber(m) or nil
    if n and n >= 5 and n <= 250 then return math.floor(n) end
    return nil
end

local function calcSpecialMagStats(cap, baseCap, tierKey)
    local isPistol = (tierKey == "pistol")
    local w, h, wt, pr
    if cap <= 12 and isPistol then
        w, h, wt, pr = 1, 1, 0.22, 210
    elseif cap <= 22 and isPistol then
        w, h, wt, pr = 1, 1, 0.26, 260
    elseif cap <= 25 then
        w, h, wt, pr = 1, 2, 0.38, 390
    elseif cap <= 45 then
        w, h, wt, pr = 1, 2, 0.46, 460
    elseif cap <= 65 then
        local bulky = (cap >= 50)
        w, h, wt, pr = bulky and 2 or 1, 2, bulky and 0.85 or 0.62, bulky and 890 or 760
    else
        w, h, wt, pr = 2, 2, math.Round(0.95 + cap * 0.005, 2), math.floor(950 + cap * 6.0)
    end
    if cap > (baseCap or 30) * 2.5 then pr = math.floor(pr * 1.15) end
    return w, h, wt, pr
end

-- Живой поиск реальных расширенных / барабанных магазинов в ARC9 EFT и MW Base (под конкретный ствол)
local function scanLiveSpecialMags(cls)
    local out = {}
    local sw = weapons and weapons.GetStored and weapons.GetStored(cls) or nil
    if not sw then return out end
    local wDef = E.GetWeaponDef and E.GetWeaponDef(cls) or nil
    local baseCap = (wDef and wDef.clipSize) or 30

    -- 1) ARC9 EFT: sw.Attachments (включая вложенные слоты depth 0..4!) -> слоты категорий магазинов
    if istable(sw.Attachments) and ARC9 and istable(ARC9.Attachments) then
        local byCap = {}
        local function scoreAtt(attId, attTbl, mdl)
            local sc = mdl and 100 or 0
            local bl = string.lower(tostring(attId or "") .. " " .. tostring(attTbl.PrintName or ""))
            if string.find(bl, "bigstick", 1, true) then sc = sc + 40 end
            if string.find(bl, "drum", 1, true) or string.find(bl, "d60", 1, true) or string.find(bl, "d-60", 1, true) then sc = sc + 35 end
            if string.find(bl, "6l31", 1, true) or string.find(bl, "6l26", 1, true) or string.find(bl, "rpk", 1, true) then sc = sc + 25 end
            if string.find(bl, "pmag", 1, true) or string.find(bl, "surefire", 1, true) or string.find(bl, "sgmt", 1, true) then sc = sc + 20 end
            if string.find(bl, "glock", 1, true) or string.find(bl, "std", 1, true) then sc = sc + 10 end
            if string.find(bl, "clear", 1, true) or string.find(bl, "ets", 1, true) then sc = sc - 5 end
            return sc
        end
        local magSlots = collectArcMagSlots(sw.Attachments, 0)
        for _, sl in ipairs(magSlots) do
            local defAtt = isstring(sl.DefaultAttName) and sl.DefaultAttName or nil
            for attId, attTbl in pairs(ARC9.Attachments) do
                if istable(attTbl) and catOverlap(sl.Category, attTbl.Category) and attId ~= sl.Installed and attId ~= defAtt then
                    local cap = tonumber(attTbl.ClipSize) or tonumber(attTbl.ClipSizeOverride) or tonumber(attTbl.Override_ClipSize) or parseCapFromText(attId) or parseCapFromText(attTbl.PrintName)
                    if cap and cap >= 5 and cap <= 250 and cap ~= baseCap then
                        cap = math.floor(cap)
                        local mdl = (isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
                        if mdl and file and file.Exists and not file.Exists(mdl, "GAME") then mdl = nil end
                        local sc = scoreAtt(attId, attTbl, mdl)
                        local prev = byCap[cap]
                        if not prev or sc > prev._sc then
                            local w, h, wt, pr = calcSpecialMagStats(cap, baseCap, wDef and wDef.tierKey)
                            local lbl = (cap >= 50) and "Барабан" or ((cap > baseCap) and "Увел." or "Комп.")
                            byCap[cap] = {
                                attId  = attId,
                                cap    = cap,
                                label  = lbl,
                                name   = tostring(attTbl.PrintName or lbl),
                                w = w, h = h, weight = wt, price = pr,
                                model  = mdl,
                                source = "arc9",
                                _sc    = sc,
                            }
                        end
                    end
                end
            end
        end
        for _, entry in pairs(byCap) do
            entry._sc = nil
            out[#out + 1] = entry
        end
    end

    -- 2) MW Base: sw.Customization -> группа "magazines"
    if istable(sw.Customization) then
        local seenCap = {}
        for _, grp in ipairs(sw.Customization) do
            if istable(grp) and #grp >= 2 then
                local grpStr = string.lower(tostring(grp.Name or grp.Category or ""))
                local isMagGrp = string.find(grpStr, "mag", 1, true) ~= nil
                if not isMagGrp then
                    for k = 2, #grp do
                        local ac = string.lower(tostring(grp[k] or ""))
                        if string.find(ac, "_mag", 1, true) or string.find(ac, "mag_", 1, true) or string.find(ac, "drum", 1, true) then
                            isMagGrp = true; break
                        end
                    end
                end
                if isMagGrp then
                    for k = 2, #grp do
                        local attCls = grp[k]
                        if isstring(attCls) and attCls ~= "" then
                            local attTbl = istable(MW_ATTS) and MW_ATTS[attCls] or nil
                            -- Stats в MW Base — функция, читаем и её (mwAttMagCap делает pcall)
                            local cap = mwAttMagCap(attTbl, attCls)
                            if cap and cap >= 5 and cap <= 250 and cap ~= baseCap and not seenCap[cap] then
                                seenCap[cap] = true
                                local w, h, wt, pr = calcSpecialMagStats(cap, baseCap, wDef and wDef.tierKey)
                                local mdl = (istable(attTbl) and isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
                                if mdl and file and file.Exists and not file.Exists(mdl, "GAME") then mdl = nil end
                                local lbl = (cap >= 50) and "Барабан" or ((cap > baseCap) and "Увел." or "Комп.")
                                out[#out + 1] = {
                                    attId  = attCls,
                                    cap    = math.floor(cap),
                                    label  = lbl,
                                    name   = tostring((istable(attTbl) and (attTbl.Name or attTbl.PrintName)) or lbl),
                                    w = w, h = h, weight = wt, price = pr,
                                    model  = mdl,
                                    source = "mw",
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b) return a.cap < b.cap end)
    return out
end

local function findBestAttForVariant(cls, cap, keys)
    local live = scanLiveSpecialMags(cls)
    local bestNoMdl = nil
    -- 1. Точное совпадение ёмкости (с приоритетом наличия реальной 3D-модели)
    for _, lv in ipairs(live) do
        if lv.cap == cap then
            if lv.model then return lv end
            bestNoMdl = bestNoMdl or lv
        end
    end
    -- 2. Близкая ёмкость (±2, например BigStick 31 <-> 33 в EFT) при совпадении ключевого слова
    if keys and #keys > 0 then
        local nearBest, nearNoMdl = nil, nil
        for _, lv in ipairs(live) do
            if math.abs((lv.cap or 0) - cap) <= 2 then
                local blob = string.lower(tostring(lv.attId or "") .. " " .. tostring(lv.name or ""))
                for _, kw in ipairs(keys) do
                    if string.find(blob, string.lower(kw), 1, true) then
                        if lv.model then nearBest = lv; break else nearNoMdl = nearNoMdl or lv end
                    end
                end
                if nearBest then break end
            end
        end
        if nearBest then return nearBest end
        if bestNoMdl then return bestNoMdl end
        if nearNoMdl then return nearNoMdl end
    elseif bestNoMdl then
        return bestNoMdl
    end

    -- 3. Прямой скан ARC9.Attachments по всем слотам магазинов ствола (включая вложенные)
    local sw = weapons and weapons.GetStored and weapons.GetStored(cls) or nil
    if sw and istable(sw.Attachments) and ARC9 and istable(ARC9.Attachments) then
        local magSlots = collectArcMagSlots(sw.Attachments, 0)
        local fallback = nil
        local bestScore = -1
        for _, sl in ipairs(magSlots) do
            for attId, attTbl in pairs(ARC9.Attachments) do
                if istable(attTbl) and catOverlap(sl.Category, attTbl.Category) then
                    local aCap = tonumber(attTbl.ClipSize) or tonumber(attTbl.ClipSizeOverride) or tonumber(attTbl.Override_ClipSize) or parseCapFromText(attId) or parseCapFromText(attTbl.PrintName)
                    local blob = string.lower(attId .. " " .. tostring(attTbl.PrintName or ""))
                    local hitExact = (aCap and math.floor(aCap) == cap) or (string.find(blob, tostring(cap), 1, true) ~= nil)
                    local hitKey = false
                    if keys and #keys > 0 then
                        for _, kw in ipairs(keys) do
                            if string.find(blob, string.lower(kw), 1, true) then hitKey = true; break end
                        end
                    end
                    if hitExact or (hitKey and aCap and math.abs(aCap - cap) <= 3) then
                        local mdl = (isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
                        if mdl and file and file.Exists and not file.Exists(mdl, "GAME") then mdl = nil end
                        local sc = (mdl and 100 or 0) + (hitExact and 40 or 0) + (hitKey and 20 or 0)
                        if string.find(blob, "bigstick", 1, true) or string.find(blob, "drum", 1, true) then sc = sc + 15 end
                        if sc > bestScore then
                            bestScore = sc
                            fallback = { attId = attId, model = mdl, source = "arc9" }
                        end
                    end
                end
            end
        end
        if fallback then return fallback end
    end
    return nil
end

-- Подбор подходящего магазина для КОНКРЕТНОГО слота ARC9 по ёмкости (спасает кросс-семейство g17 <-> g19x <-> stm9 <-> vector9!)
function E.FindMagAttForSlotAndCap(sl, wantCap, preferHint)
    if not istable(sl) or not (ARC9 and istable(ARC9.Attachments)) then return nil end
    local cap = tonumber(wantCap)
    if not cap or cap < 5 then return nil end
    cap = math.floor(cap)
    local hintL = isstring(preferHint) and string.lower(preferHint) or ""
    local bestId, bestScore = nil, -1
    for attId, attTbl in pairs(ARC9.Attachments) do
        if istable(attTbl) and catOverlap(sl.Category, attTbl.Category) then
            local aCap = tonumber(attTbl.ClipSize) or tonumber(attTbl.ClipSizeOverride) or tonumber(attTbl.Override_ClipSize) or parseCapFromText(attId) or parseCapFromText(attTbl.PrintName)
            local blob = string.lower(attId .. " " .. tostring(attTbl.PrintName or ""))
            local exact = (aCap and math.floor(aCap) == cap)
            local near = (aCap and math.abs(aCap - cap) <= 2)
            local txtCap = string.find(blob, tostring(cap), 1, true) ~= nil
            local hitHint = (hintL ~= "" and string.find(blob, hintL, 1, true) ~= nil)
            if exact or txtCap or (near and (hitHint or string.find(blob, "bigstick", 1, true) or string.find(blob, "drum", 1, true))) then
                local mdl = (isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
                local hasMdl = (mdl and (not file or not file.Exists or file.Exists(mdl, "GAME"))) and true or false
                local sc = (hasMdl and 100 or 0) + (exact and 50 or 0) + (txtCap and 25 or 0) + (hitHint and 20 or 0)
                if string.find(blob, "bigstick", 1, true) or string.find(blob, "drum", 1, true) then sc = sc + 10 end
                if sc > bestScore then
                    bestScore = sc
                    bestId = attId
                end
            end
        end
    end
    return bestId
end

function E.SlotAcceptsMagAtt(sl, attId)
    if not istable(sl) or not isstring(attId) or attId == "" then return false end
    if not (ARC9 and istable(ARC9.Attachments)) then return false end
    local attTbl = ARC9.Attachments[attId]
    if not istable(attTbl) then return false end
    return catOverlap(sl.Category, attTbl.Category)
end

function E.GetMagCompatKey(cls)
    local cl = string.lower(tostring(cls or ""))
    if cl == "" then return nil end
    local wDef = E.GetWeaponDef and E.GetWeaponDef(cl) or nil
    local realMdl = E.REAL_MAG_MODELS and E.REAL_MAG_MODELS[cl] or nil
    if realMdl and realMdl ~= "" and wDef and wDef.realCal and wDef.realCal ~= "" then
        return string.lower(realMdl) .. "|" .. wDef.realCal
    end
    return "cls:" .. cl
end

function E.AreMagsCompatible(magItemId, wepCls)
    local mCls = E.MagWeaponOf(magItemId)
    if not mCls or not isstring(wepCls) or wepCls == "" then return false end
    if string.lower(mCls) == string.lower(wepCls) then return true end
    local k1 = E.GetMagCompatKey(mCls)
    local k2 = E.GetMagCompatKey(wepCls)
    return k1 ~= nil and k1 == k2
end

local function buildMagBaseName(famLabel, wDef, cap, specialLabel)
    local base = famLabel
    if not base then
        base = tostring(wDef.name or "Маг.")
        if #base > 12 then base = string.sub(base, 1, 11) .. "." end
    end
    if specialLabel then
        return string.format("%s • %dр", base, cap)
    end
    return string.format("%s (%d)", base, cap)
end

function E.GetMagDef(idOrCls)
    if not isstring(idOrCls) or idOrCls == "" then return nil end
    local cls, tag = idOrCls, nil
    if string.sub(idOrCls, 1, 4) == "mag:" then
        cls, tag = E.ParseMagItemId(idOrCls)
    end
    if not cls or cls == "" then return nil end
    local cacheKey = "mag:" .. cls .. (tag or "")
    local arc9Ready = (ARC9 and istable(ARC9.Attachments) and next(ARC9.Attachments) ~= nil) and true or false
    local cached = magDefCache[cacheKey]
    if cached and (cached._arc9Ready or not arc9Ready or (cached.magAttId and cached.magAttId ~= "")) then
        return cached
    end

    local wDef = E.GetWeaponDef(cls)
    if not wDef or wDef.isGrenade or wDef.tierKey == "melee" or wDef.isTube or wDef.tierKey == "nade" or wDef.slot == "none" then
        return nil
    end
    local baseCap = math.max(1, tonumber(wDef.clipSize) or 15)
    local realCal = wDef.realCal or "9×19"
    local mw = wDef.magW or 1
    local mh = wDef.magH or (baseCap > 20 and 2 or 1)
    local wt = wDef.magWeight or 0.28
    local pr = wDef.magPrice or 75
    local compatKey = E.GetMagCompatKey(cls)
    local famLabel = compatKey and MAG_FAMILY_LABELS[compatKey] or nil
    local cap = baseCap
    local mdl = magModelFor(cls, cap, realCal)
    local magAttId, specialLabel, isSpecial = nil, nil, false

    if isstring(tag) and tag ~= "" then
        local first = string.sub(tag, 1, 1)
        local val = string.sub(tag, 2)
        if first == "@" then
            local wantCap = tonumber(val)
            local variants = compatKey and E.SPECIAL_MAG_VARIANTS[compatKey] or nil
            if variants and wantCap then
                for _, v in ipairs(variants) do
                    if v.cap == wantCap then
                        cap, mw, mh, wt, pr, specialLabel, isSpecial = v.cap, v.w, v.h, v.weight, v.price, v.label, true
                        local hit = findBestAttForVariant(cls, v.cap, v.keys)
                        if hit then
                            magAttId = hit.attId
                            if hit.model then mdl = hit.model end
                        end
                        break
                    end
                end
            end
            if not isSpecial and wantCap and wantCap >= 5 and wantCap <= 250 then
                cap = math.floor(wantCap)
                mw, mh, wt, pr = calcSpecialMagStats(cap, baseCap, wDef.tierKey)
                specialLabel = (cap >= 50) and "Барабан" or "Увел."
                isSpecial = true
                local hit = findBestAttForVariant(cls, cap, { tostring(cap) })
                if hit then
                    magAttId = hit.attId
                    if hit.model then mdl = hit.model end
                end
            end
        elseif first == "~" and val ~= "" then
            -- Живой обвес-магазин из ARC9 EFT / MW Base (сначала прямой поиск, даже если seenCap занял двойник!)
            local foundDirect = false
            if ARC9 and istable(ARC9.Attachments) and istable(ARC9.Attachments[val]) then
                local attTbl = ARC9.Attachments[val]
                local dCap = tonumber(attTbl.ClipSize) or tonumber(attTbl.ClipSizeOverride) or tonumber(attTbl.Override_ClipSize) or parseCapFromText(val) or parseCapFromText(attTbl.PrintName)
                if dCap and dCap >= 5 and dCap <= 250 then
                    cap = math.floor(dCap)
                    mw, mh, wt, pr = calcSpecialMagStats(cap, baseCap, wDef.tierKey)
                    specialLabel = (cap >= 50) and "Барабан" or ((cap > baseCap) and "Увел." or "Комп.")
                    magAttId = val
                    isSpecial = (cap ~= baseCap)
                    local aMdl = (isstring(attTbl.Model) and attTbl.Model ~= "") and attTbl.Model or nil
                    if aMdl and (not file or not file.Exists or file.Exists(aMdl, "GAME")) then mdl = aMdl end
                    foundDirect = true
                end
            end
            if not foundDirect then
                local live = scanLiveSpecialMags(cls)
                for _, lv in ipairs(live) do
                    if lv.attId == val then
                        cap, mw, mh, wt, pr, specialLabel, magAttId, isSpecial = lv.cap, lv.w, lv.h, lv.weight, lv.price, lv.label, lv.attId, true
                        if lv.model then mdl = lv.model end
                        break
                    end
                end
            end
        end
    end

    if not isSpecial and not magAttId then
        local defHit = findDefaultArcMagAtt(cls)
        if defHit then
            magAttId = defHit.attId
            if (not mdl or mdl == "" or string.find(string.lower(mdl), "w_", 1, true)) and defHit.model then
                mdl = defHit.model
            end
        end
    end

    local dispName = buildMagBaseName(famLabel, wDef, cap, specialLabel)
    local compatLine = famLabel and ("Совместим со всем семейством " .. famLabel) or ("Магазин для " .. wDef.name)
    local specLine = isSpecial and (specialLabel and (" [" .. specialLabel .. "]") or " [Увел.]") or " [Станд.]"
    local attNote = magAttId and "\nМеняет 3D-магазин прямо на оружии EFT/MW!" or ""
    local iconPath = E.ResolveMagIcon and E.ResolveMagIcon(cls, famLabel, cap, realCal, isSpecial) or nil
    local def = {
        id           = cacheKey,
        forCls       = cls,
        forName      = wDef.name,
        famLabel     = famLabel,
        compatKey    = compatKey,
        pack         = wDef.pack or "HL2",
        name         = dispName,
        cat          = "mag",
        w            = mw,
        h            = mh,
        weight       = wt,
        price        = pr,
        maxStack     = 1,
        magCap       = cap,
        magAttId     = magAttId,
        isSpecialMag = isSpecial,
        realCal      = realCal,
        boxId        = wDef.boxId or E.CALIBER_TO_BOX[realCal] or "ammo_556x45",
        icon         = iconPath,
        model        = mdl,
        desc         = string.format("%s%s • %s • ёмк. %d патр.\nПеретащите коробку %s сюда (или ПКМ → Зарядить)%s", compatLine, specLine, realCal, cap, realCal, attNote),
    }
    def._arc9Ready = arc9Ready
    if arc9Ready or (magAttId and magAttId ~= "") then
        magDefCache[cacheKey] = def
    end
    return def
end

-- Все специальные / увеличенные / барабанные магазины, доступные для данного ствола (EFT/MW + курированный каталог, без дублей!)
function E.GetSpecialMagsForWeapon(cls)
    local out = {}
    if not isstring(cls) or cls == "" then return out end
    local baseDef = E.GetMagDef(cls)
    if not baseDef then return out end
    local seenCap = { [baseDef.magCap] = true }
    local compatKey = baseDef.compatKey

    -- 1) Сначала курированные хитовые варианты семейства (6Л31 60р, D-60, Beta-C, барабан 75р/95р, Glock 33р/50р и т.д.)
    local variants = compatKey and E.SPECIAL_MAG_VARIANTS[compatKey] or nil
    if variants then
        for _, v in ipairs(variants) do
            if not seenCap[v.cap] then
                seenCap[v.cap] = true
                local md = E.GetMagDef(E.MakeMagItemId(cls, "@" .. v.cap))
                if md then out[#out + 1] = md end
            end
        end
    end

    -- 2) Затем живые уникальные магазины из установленных ARC9 EFT / MW Base (новые ёмкости, которых нет выше!)
    local live = scanLiveSpecialMags(cls)
    for _, lv in ipairs(live) do
        if not seenCap[lv.cap] then
            seenCap[lv.cap] = true
            local md = E.GetMagDef(E.MakeMagItemId(cls, "~" .. lv.attId))
            if md then out[#out + 1] = md end
        end
    end

    table.sort(out, function(a, b) return (a.magCap or 0) < (b.magCap or 0) end)
    return out
end

local function gridHasSpeedloader(g, depth)
    if not g or not g.items or (depth or 0) > 3 then return false end
    for _, it in ipairs(g.items) do
        if it.id == "tool_speedloader" then return true end
        if it.inner and istable(it.inner.items) and gridHasSpeedloader(it.inner, (depth or 0) + 1) then
            return true
        end
    end
    return false
end

function E.HasSpeedloader(prof, inBunker)
    if not prof then return false end
    local checkStash = inBunker
    if checkStash == nil then
        if SERVER and E.IsBunkerMap then
            checkStash = E.IsBunkerMap() or prof._zdfInHub
        elseif CLIENT and E.ClientState then
            checkStash = E.ClientState.inBunker and true or false
        end
    end
    local conts = checkStash and { "pockets", "rig", "backpack", "pouch", "stash" } or { "pockets", "rig", "backpack", "pouch" }
    for _, gn in ipairs(conts) do
        local g = E.Grid and E.Grid.GetContainer(prof, gn)
        if gridHasSpeedloader(g, 0) then return true end
    end
    return false
end

function E.CountCompatibleMags(prof, cls, loadedOnly)
    if not prof or not cls or cls == "" then return 0, 0 end
    local rigCnt, bpCnt = 0, 0
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = E.Grid and E.Grid.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if E.IsMagItem(it.id) and E.AreMagsCompatible(it.id, cls) and (not loadedOnly or (it.magAmmo or 0) > 0) then
                    if gn == "backpack" then bpCnt = bpCnt + 1 else rigCnt = rigCnt + 1 end
                end
            end
        end
    end
    return rigCnt, bpCnt
end
