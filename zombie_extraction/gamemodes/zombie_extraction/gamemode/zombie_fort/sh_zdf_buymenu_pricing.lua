-- ============================================================================
-- ZDF — ЦЕНООБРАЗОВАНИЕ МАГАЗИНА [B] (shared). Требование игрока:
-- НИКАКИХ трёх фиксированных цен — у КАЖДОГО оружия своя цена, стабильный
-- «рандом» в диапазоне категории (хэш по классу => цена одинакова у всех
-- и в каждой сессии). Общий диапазон 200–1600; до верха доходят ВЗРЫВЧАТКА
-- и самые мощные снайперки. Припасы — самые дешёвые.
-- ============================================================================
ZDF = ZDF or {}

-- Диапазоны цен по категориям (мин..макс)
-- Подняты под экономику волн: пистолеты/ПП доступны после 1 волны, винтовки — к 2-й, тяжёлое/снайперки — к 3–5+
ZDF.BuyRanges = {
    utility = { 180, 500 },   -- припасы/аптечки/маски/фонари/инструменты
    melee   = { 300, 750 },   -- ближний бой
    pistol  = { 450, 1050 },
    nade    = { 500, 4200 },  -- гранаты/взрывчатка: до максимума!
    smg     = { 950, 1800 },
    shotgun = { 1350, 2400 },
    rifle   = { 1900, 3200 },
    mg      = { 3000, 4600 },
    sniper  = { 2600, 4800 }, -- сильные снайперки тоже у максимума
}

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
    if string.find(tag,"lmg") or string.find(tag,"minigun") or string.find(tag,"dblmg")
       or string.find(tag,"m249") or string.find(tag,"m240") or string.find(tag,"m60")
       or string.find(tag,"rpd") or string.find(tag,"rpk") or string.find(tag,"pkm")
       or string.find(tag,"pkp") or string.find(tag,"pkilo") or string.find(tag,"mg34")
       or string.find(tag,"mg36") or string.find(tag,"mg42") or string.find(tag,"mgolf")
       or string.find(tag,"mkilo3") or string.find(tag,"kilo121") or string.find(tag,"sierrax")
       or string.find(tag,"slima") or string.find(tag,"lima86") or string.find(tag,"bruen")
       or string.find(tag,"finn") or string.find(tag,"raal") or string.find(tag,"holger")
       or string.find(tag,"browning") or string.find(tag,"negev") or string.find(tag,"lewis")
       or string.find(tag,"lamg") or string.find(tag,"stoner") or string.find(tag,"ameli")
       or string.find(tag,"qjb95") or string.find(tag,"sa87")
       or string.find(tag,"рпд") or string.find(tag,"рпк") or string.find(tag,"пкм")
       or string.find(tag,"пкп") or string.find(tag,"печенег") or string.find(tag,"пулем") then
        return "mg"
    end
    -- 2) Гранатомёты и взрывчатка (до пистолетов, чтобы rshg2 не спутать с револьвером)
    if string.find(tag,"grenade") or string.find(tag,"гранат") or string.find(tag,"flash")
       or string.find(tag,"smoke") or string.find(tag,"_c4") or string.find(tag," c4")
       or string.find(tag,"c4 ") or tag == "c4" or string.find(tag,"sticky")
       or string.find(tag,"m79") or string.find(tag,"thumper") or string.find(tag,"rpg")
       or string.find(tag,"rocket") or string.find(tag,"bazooka") or string.find(tag,"nade")
       or string.find(tag,"frag") or string.find(tag,"molotov") or string.find(tag,"incendiary")
       or string.find(tag,"semtex") or string.find(tag,"claymore") or string.find(tag,"satchel")
       or string.find(tag," launcher") or string.find(tag,"m32a1") or string.find(tag,"milkor")
       or string.find(tag,"fn40gl") or string.find(tag,"rshg") or string.find(tag,"ршг")
       or string.find(tag,"vog17") or string.find(tag,"vog25") or string.find(tag,"вог-")
       or string.find(tag,"rgd5") or string.find(tag,"ргд-5") or string.find(tag,"ргн")
       or string.find(tag,"рго") or string.find(tag,"rdg2") or string.find(tag,"рдг-")
       or string.find(tag,"zarya") or string.find(tag,"заря") or string.find(tag,"ф-1")
       or string.find(tag,"v40") or string.find(tag,"m67") or string.find(tag,"m7290")
       or string.find(tag,"m18 ") or string.find(tag,"m18_") then
        return "nade"
    end
    -- 3) Снайперские / DMR / болтовки
    if string.find(tag,"sniper") or string.find(tag,"awp") or string.find(tag,"awm")
       or string.find(tag,"scout") or string.find(tag,"ssg") or string.find(tag,"barrett")
       or string.find(tag,"intervention") or string.find(tag,"svd") or string.find(tag,"svt")
       or string.find(tag,"avt") or string.find(tag,"sv98") or string.find(tag,"sv-98")
       or string.find(tag,"t5000") or string.find(tag,"t-5000") or string.find(tag,"dvl")
       or string.find(tag,"vss") or string.find(tag,"vsk94") or string.find(tag,"rsass")
       or string.find(tag,"sr25") or string.find(tag,"sr-25") or string.find(tag,"g28")
       or string.find(tag,"m110") or string.find(tag,"m1a") or string.find(tag,"m700")
       or string.find(tag,"m40a") or string.find(tag,"m24a") or string.find(tag,"m82")
       or string.find(tag,"m95") or string.find(tag,"m98b") or string.find(tag,"m107")
       or string.find(tag,"m200") or string.find(tag,"cheytac") or string.find(tag,"axmc")
       or string.find(tag,"ax-50") or string.find(tag,"alpha50") or string.find(tag,"hdromeo")
       or string.find(tag,"xmike109") or string.find(tag,"rytec") or string.find(tag,"romeo700")
       or string.find(tag,"sbeta") or string.find(tag,"mk2 carbine") or string.find(tag,"kar98")
       or string.find(tag,"kilo98") or string.find(tag,"mike14") or string.find(tag,"ebr-14")
       or string.find(tag,"sksierra") or string.find(tag,"sks") or string.find(tag,"mosin")
       or string.find(tag,"trg") or string.find(tag,"ak50") or string.find(tag,"ak-50")
       or string.find(tag,"mjolnir") or string.find(tag,"mxlr") or string.find(tag,"vpo215")
       or string.find(tag,"vpo101") or string.find(tag,"g3sg1") or string.find(tag,"sg550")
       or string.find(tag,"mg_delta") or string.find(tag,"dragunov") or string.find(tag,"wa2000")
       or string.find(tag,"tac338") or string.find(tag,"remington 700") or string.find(tag,"crossbow")
       or string.find(tag,"hdr") or string.find(tag,"свд") or string.find(tag,"свт")
       or string.find(tag,"авт") or string.find(tag,"св-98") or string.find(tag,"двл")
       or string.find(tag,"всс") or string.find(tag,"вск-94") or string.find(tag,"мосин")
       or string.find(tag,"горностай") or string.find(tag,"вепрь-хантер")
       or string.find(tag,"скс") or string.find(tag,"винторез") or string.find(tag,"снайпер") then
        return "sniper"
    end
    -- 4) ПП (до дробовиков, чтобы saiga9 не попала в saiga12)
    if string.find(tag,"smg") or string.find(tag,"mp5") or string.find(tag,"mp7") or string.find(tag,"mp9")
       or string.find(tag,"mpx") or string.find(tag,"uzi") or string.find(tag,"mac10") or string.find(tag,"mac-10")
       or string.find(tag,"p90") or string.find(tag,"papa90") or string.find(tag,"ump")
       or string.find(tag,"vector") or string.find(tag,"bizon") or string.find(tag,"mg_beta")
       or string.find(tag,"kriss") or string.find(tag,"tec9") or string.find(tag,"tec-9")
       or string.find(tag,"tmp") or string.find(tag,"stirling") or string.find(tag,"kedr")
       or string.find(tag,"pp1901") or string.find(tag,"pp19") or string.find(tag,"ppsh")
       or string.find(tag,"saiga9") or string.find(tag,"sr2m") or string.find(tag,"sr3")
       or string.find(tag,"9a91") or string.find(tag,"stm9") or string.find(tag,"mpapa5")
       or string.find(tag,"mpapa7") or string.find(tag,"uzulu") or string.find(tag,"charlie9")
       or string.find(tag,"secho") or string.find(tag,"cx-9") or string.find(tag,"smgolf45")
       or string.find(tag,"striker 45") or string.find(tag,"mg_victor") or string.find(tag,"fennec")
       or string.find(tag,"кедр") or string.find(tag,"пп-19") or string.find(tag,"ппш")
       or string.find(tag,"сайга-9") or string.find(tag,"ср-2м") or string.find(tag,"ср-3м")
       or string.find(tag,"9а-91") then
        return "smg"
    end
    -- 5) Дробовики
    if string.find(tag,"shotgun") or string.find(tag,"дробов") or string.find(tag,"sawed")
       or string.find(tag,"xm1014") or string.find(tag,"super90") or string.find(tag,"aa12")
       or string.find(tag,"uts-15") or string.find(tag,"uts15") or string.find(tag,"serbu")
       or string.find(tag,"1887") or string.find(tag,"trench") or string.find(tag,"nova")
       or string.find(tag,"pump") or string.find(tag,"double barrel")
       or string.find(tag,"double-barrel") or string.find(tag,"saiga12") or string.find(tag,"сайга-12")
       or string.find(tag,"сайга fa") or string.find(tag,"m590") or string.find(tag,"590a1")
       or string.find(tag,"m870") or string.find(tag,"mr133") or string.find(tag,"mr153")
       or string.find(tag,"mr155") or string.find(tag,"mr43") or string.find(tag,"mp-43")
       or string.find(tag,"mp133") or string.find(tag,"mp153") or string.find(tag,"mp155")
       or string.find(tag,"mp18") or string.find(tag,"mp-18") or string.find(tag,"mts255")
       or string.find(tag,"мц-255") or string.find(tag,"toz106") or string.find(tag,"тоз-106")
       or string.find(tag,"ks23") or string.find(tag,"кс-23") or string.find(tag,"m3super")
       or string.find(tag,"aalpha12") or string.find(tag,"jak-12") or string.find(tag,"charlie725")
       or string.find(tag,"dpapa12") or string.find(tag,"r9-0") or string.find(tag,"mike26")
       or string.find(tag,"vlk") or string.find(tag,"oscar12") or string.find(tag,"origin-12")
       or string.find(tag,"romeo870") or string.find(tag,"model 680") or string.find(tag,"обрез") then
        return "shotgun"
    end
    -- 6) Пистолеты и револьверы
    if string.find(tag,"pistol") or string.find(tag,"deagle") or string.find(tag,"glock")
       or string.find(tag,"usp") or string.find(tag,"1911") or string.find(tag,"king cobra")
       or string.find(tag,"official police") or string.find(tag,"woodsman")
       or string.find(tag,"beretta") or string.find(tag,"p228") or string.find(tag,"p250")
       or string.find(tag,"p226") or string.find(tag,"fn57") or string.find(tag,"five seven")
       or string.find(tag,"five-seven") or string.find(tag,"fiveseven") or string.find(tag,"fnp")
       or string.find(tag,"fns ") or string.find(tag,"falcon") or string.find(tag,"mp412")
       or string.find(tag,"python") or string.find(tag,"revolver") or string.find(tag,"m9a3")
       or string.find(tag,"m45") or string.find(tag,"pl15") or string.find(tag,"пл-15")
       or string.find(tag,"eft_pm") or string.find(tag,"eft_pb") or string.find(tag,"eft_aps")
       or string.find(tag,"eft_apb") or string.find(tag,"tt33") or string.find(tag,"sr1mp")
       or string.find(tag,"mp443") or string.find(tag,"rsh12") or string.find(tag,"cr200")
       or string.find(tag,"cr50") or string.find(tag,"sp81") or string.find(tag,"pd20")
       or string.find(tag,"makarov") or string.find(tag,"sykov") or string.find(tag,"p320")
       or string.find(tag,"mg_m9") or string.find(tag,"renetti") or string.find(tag,"x16")
       or string.find(tag,".50 gs") or string.find(tag,"грач") or string.find(tag,"ср-1мп")
       or string.find(tag,"рш-12") or string.find(tag,"сп-81") or string.find(tag,"пестик")
       or string.find(tag,"пистол") or string.find(tag,"револьв") then
        return "pistol"
    end
    -- 7) Ближний бой
    if string.find(tag,"knife") or string.find(tag,"нож") or string.find(tag,"machete")
       or string.find(tag,"katana") or string.find(tag,"sword") or string.find(tag,"меч")
       or string.find(tag,"axe") or string.find(tag,"топор") or string.find(tag,"hammer")
       or string.find(tag,"молот") or string.find(tag,"crowbar") or string.find(tag,"melee")
       or string.find(tag,"fist") or string.find(tag,"кулак") then
        return "melee"
    end
    -- 8) Штурмовые и боевые винтовки
    if string.find(tag,"rifle") or string.find(tag,"ak47") or string.find(tag,"ak-47")
       or string.find(tag,"ak74") or string.find(tag,"ak10") or string.find(tag,"ak12")
       or string.find(tag,"ak308") or string.find(tag,"ak545") or string.find(tag,"akm")
       or string.find(tag,"aks") or string.find(tag,"akilo") or string.find(tag,"m4a1")
       or string.find(tag,"mike4") or string.find(tag,"m16") or string.find(tag,"m733")
       or string.find(tag,"sa58") or string.find(tag,"izzyfal") or string.find(tag,"ar15")
       or string.find(tag,"ar-15") or string.find(tag,"adar") or string.find(tag,"famas")
       or string.find(tag,"falpha") or string.find(tag,"aug") or string.find(tag,"g36")
       or string.find(tag,"g3a3") or string.find(tag,"gamma3") or string.find(tag,"scar")
       or string.find(tag,"scharlie") or string.find(tag,"galil") or string.find(tag,"galima")
       or string.find(tag,"hk416") or string.find(tag,"ash12") or string.find(tag,"asval")
       or string.find(tag,"valpha") or string.find(tag,"falima") or string.find(tag,"kilo433")
       or string.find(tag,"mcharlie") or string.find(tag,"sierra552") or string.find(tag,"tango21")
       or string.find(tag,"anovember94") or string.find(tag,"an-94") or string.find(tag,"asierra12")
       or string.find(tag,"oden") or string.find(tag,"mk47") or string.find(tag,"mdr")
       or string.find(tag,"mcx") or string.find(tag,"spear") or string.find(tag,"radian")
       or string.find(tag,"rd704") or string.find(tag,"rfb") or string.find(tag,"qbz")
       or string.find(tag,"nl545") or string.find(tag,"tkpd") or string.find(tag,"velociraptor")
       or string.find(tag,"vpo136") or string.find(tag,"vpo209") or string.find(tag,"tx15")
       or string.find(tag,"tx-15") or string.find(tag,"ак-") or string.find(tag,"акм")
       or string.find(tag,"акс") or string.find(tag,"аш-12") or string.find(tag,"ас \"вал\"")
       or string.find(tag,"автомат") or string.find(tag,"карабин") or string.find(tag,"винтов") then
        return "rifle"
    end
    return nil
end

function ZDF.BuyTierOf(sw, cls)
    local tag = L(cls) .. " " .. L(sw and sw.PrintName)
    if ZDF.IsMinigun(sw,cls) then return "mg" end

    -- 0) УТИЛИТАРНЫЕ ПРИПАСЫ — до всего остального
    if string.find(tag,"medkit") or string.find(tag,"medic") or string.find(tag,"medical")
       or string.find(tag,"stim") or string.find(tag,"ammo") or string.find(tag,"supply")
       or string.find(tag,"припас") or string.find(tag,"аптеч") or string.find(tag,"бандаж")
       or string.find(tag,"armor") or string.find(tag,"plate") or string.find(tag,"bandage")
       or string.find(tag,"health") or string.find(tag,"tool") or string.find(tag,"lantern")
       or string.find(tag,"flashlight") or string.find(tag,"flare") or string.find(tag,"mask")
       or string.find(tag,"hands") or string.find(tag,"комплект") or string.find(tag,"radio")
       or string.find(tag,"walkie") or string.find(tag,"detector") or string.find(tag,"shield") then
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
        if string.find(cat,"sniper") then return "sniper" end
        if string.find(cat,"shotgun") then return "shotgun" end
        if string.find(cat,"pistol") then return "pistol" end
        if string.find(cat,"submachine") or string.find(cat,"smg") then return "smg" end
        if string.find(cat,"assault") or string.find(cat,"rifle") then return "rifle" end
        if string.find(cat,"heavy") or string.find(cat,"machine") then return "mg" end
        if string.find(cat,"melee") or string.find(cat,"knife") then return "melee" end
        if string.find(cat,"grenade") or string.find(cat,"explosive") then return "nade" end
        if string.find(cat,"special") then return "rifle" end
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
    if ZDF.IsMinigun(sw,cls) then return 5200, "mg" end
    if priceCache[cls] then return priceCache[cls][1], priceCache[cls][2] end

    local tier = ZDF.BuyTierOf(sw, cls)
    local r = ZDF.BuyRanges[tier] or { 950, 1800 }
    local mn, mx = r[1], r[2]

    -- сильные снайперки и взрывчатка жмутся к верху диапазона
    if tier == "sniper" then
        local dmg = tonumber(sw and sw.Primary and sw.Primary.Damage) or 0
        if dmg >= 100 then mn = 3600 end
    elseif tier == "nade" then
        local tag = L(cls) .. " " .. L(sw and sw.PrintName)
        if string.find(tag,"rocket") or string.find(tag,"rpg") or string.find(tag,"рпг")
           or string.find(tag,"rshg") or string.find(tag,"ршг") or string.find(tag,"m32")
           or string.find(tag,"fn40") or string.find(tag,"m79") or string.find(tag,"m202")
           or string.find(tag,"m203") or string.find(tag,"xm25") or string.find(tag,"chinalake")
           or string.find(tag,"milkor") or string.find(tag,"mgl") or string.find(tag,"at4")
           or string.find(tag,"rg6") or string.find(tag,"rg-6") or string.find(tag,"gm94")
           or string.find(tag,"гранатом") or string.find(tag," launcher") or string.find(tag,"c4")
           or string.find(tag,"claymore") or string.find(tag,"bazooka") or string.find(tag,"thumper") then
            mn = 3200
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
