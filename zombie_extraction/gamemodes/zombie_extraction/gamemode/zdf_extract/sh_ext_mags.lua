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
    [".357 SIG"] = "ammo_pistol",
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
    ammo_pistol = { ["9×19"] = true, ["9×18"] = true, ["9×21"] = true, ["7.62×25"] = true, [".45 ACP"] = true, ["5.7×28"] = true, ["4.6×30"] = true, [".357 SIG"] = true },
    ammo_smg    = { ["9×19"] = true, ["9×18"] = true, ["9×21"] = true, ["7.62×25"] = true, [".45 ACP"] = true, ["5.7×28"] = true, ["4.6×30"] = true, [".357 SIG"] = true },
    ammo_rifle  = { ["5.45×39"] = true, ["5.56×45"] = true, ["5.8×42"] = true, [".300 BLK"] = true, ["7.62×39"] = true, ["6.8×51"] = true, ["7.62×51"] = true, [".308 ME"] = true, ["9×39"] = true, [".366 TKM"] = true, ["12.7×55"] = true },
    ammo_buck   = { ["12×70"] = true, ["20×70"] = true, ["23×75"] = true },
    ammo_sniper = { ["7.62×54R"] = true, ["9.3×64"] = true, ["7.62×51"] = true, [".308 ME"] = true, ["6.8×51"] = true, [".338 LM"] = true, [".50 BMG"] = true },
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
    local clip = 0
    if realCap and realCap > 1 then
        clip = realCap
    else
        clip = (cssIt and tonumber(cssIt.clip))
            or (sw and tonumber(sw.ClipSize))
            or (sw and sw.Primary and tonumber(sw.Primary.ClipSize))
            or 0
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
    if ammoDef.ammoType == "__ACTIVE__" then return true end
    if ammoDef.ammoType == "Grenade" then return false end
    if ammoDef.caliber and realCal and ammoDef.caliber == realCal then return true end
    local broad = BROAD_COMPAT[ammoDef.id or ""]
    if broad and realCal and broad[realCal] then return true end
    return false
end

function E.IsMagItem(id)
    return isstring(id) and string.sub(id, 1, 4) == "mag:"
end

function E.MagWeaponOf(id)
    return E.IsMagItem(id) and string.sub(id, 5) or nil
end

function E.MakeMagItemId(cls)
    return "mag:" .. tostring(cls or "")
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

function E.GetMagDef(cls)
    if not isstring(cls) or cls == "" then return nil end
    if magDefCache[cls] then return magDefCache[cls] end
    local wDef = E.GetWeaponDef(cls)
    if not wDef or wDef.isGrenade or wDef.tierKey == "melee" or wDef.isTube or wDef.tierKey == "nade" or wDef.slot == "none" then
        return nil
    end
    local cap = math.max(1, tonumber(wDef.clipSize) or 15)
    local realCal = wDef.realCal or "9×19"
    local mw = wDef.magW or 1
    local mh = wDef.magH or (cap > 20 and 2 or 1)
    local wt = wDef.magWeight or 0.28
    local pr = wDef.magPrice or 75
    local def = {
        id       = "mag:" .. cls,
        forCls   = cls,
        forName  = wDef.name,
        pack     = wDef.pack or "HL2",
        name     = "Маг. " .. wDef.name,
        cat      = "mag",
        w        = mw,
        h        = mh,
        weight   = wt,
        price    = pr,
        maxStack = 1,
        magCap   = cap,
        realCal  = realCal,
        boxId    = wDef.boxId or E.CALIBER_TO_BOX[realCal] or "ammo_556x45",
        model    = magModelFor(cls, cap, realCal),
        desc     = string.format("Магазин для %s • %s • ёмк. %d патр.\nПеретащите коробку %s сюда (или ПКМ → Зарядить)", wDef.name, realCal, cap, realCal),
    }
    magDefCache[cls] = def
    return def
end

function E.HasSpeedloader(prof)
    if not prof then return false end
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = E.Grid and E.Grid.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.id == "tool_speedloader" then return true end
            end
        end
    end
    return false
end

function E.CountCompatibleMags(prof, cls, loadedOnly)
    if not prof or not cls or cls == "" then return 0, 0 end
    local magId = "mag:" .. cls
    local rigCnt, bpCnt = 0, 0
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = E.Grid and E.Grid.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.id == magId and (not loadedOnly or (it.magAmmo or 0) > 0) then
                    if gn == "backpack" then bpCnt = bpCnt + 1 else rigCnt = rigCnt + 1 end
                end
            end
        end
    end
    return rigCnt, bpCnt
end
