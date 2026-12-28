if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_TraderReq")
util.AddNetworkString("ZDF_Ext_TraderList")
util.AddNetworkString("ZDF_Ext_TraderBuy")
util.AddNetworkString("ZDF_Ext_TraderSell")
util.AddNetworkString("ZDF_Ext_TraderSellBatch")
util.AddNetworkString("ZDF_Ext_TraderRotate")
util.AddNetworkString("ZDF_Ext_FleaReq")
util.AddNetworkString("ZDF_Ext_FleaList")
util.AddNetworkString("ZDF_Ext_FleaBuy")
util.AddNetworkString("ZDF_Ext_FleaRotate")

E.TraderSeed = E.TraderSeed or math.random(1000, 999999)
E.TraderStockNum = E.TraderStockNum or 1
E.TraderRerollCost = 800
E.PrevTraderAttIds = E.PrevTraderAttIds or {}
local activeOffers = {} -- [id] = offer

E.FleaSeed = E.FleaSeed or math.random(1000, 9999999)
E.FleaStockNum = E.FleaStockNum or 1
E.FleaRerollCost = 1400
local activeFleaOffers = {} -- [id] = offer

local FLEA_SELLERS = {
    "Scav_Kaban", "Zarya_99", "TarkovBazar", "Mechanic_Alt", "Dikiy_14",
    "Balkon_77", "Prapor_Vnuk", "KillaOpt", "Shturm_19", "Bunker_404",
    "LootGoblin", "Volk_MSK", "Gluhar_Sale", "Baryga_V2", "ChikiBriki",
}

local function canTrade(ply)
    if not IsValid(ply) or not ply:Alive() then return false end
    if E.IsSafeHub(ply) then return true end
    for _, tr in ipairs(ents.FindByClass("ent_zdf_trader")) do
        if IsValid(tr) and ply:GetPos():DistToSqr(tr:GetPos()) <= 260 * 260 then
            return true
        end
    end
    return false
end

-- Простой детерминированный PRNG для стабильного завоза между открытиями окна
local function makeRng(seed)
    local s = math.abs(math.floor(seed or 1)) % 2147483647
    if s == 0 then s = 1337 end
    return function(maxN)
        s = (s * 48271) % 2147483647
        return (s % maxN) + 1
    end
end

local function pickRandom(rng, pool, count, out, used, avoid)
    if #pool == 0 or count <= 0 then return end
    local copy = {}
    for i = 1, #pool do copy[i] = pool[i] end
    for i = #copy, 2, -1 do
        local j = rng(i)
        copy[i], copy[j] = copy[j], copy[i]
    end
    local picked = 0
    -- Сначала берём только свежие позиции (которых НЕ было в прошлом завозе)
    for pass = (avoid and 1 or 2), 2 do
        for i = 1, #copy do
            local off = copy[i]
            if not used[off.id] and (pass == 2 or not avoid[off.id]) then
                used[off.id] = true
                out[#out + 1] = off
                picked = picked + 1
                if picked >= count then return end
            end
        end
    end
end

local function buildCatalog(ply)
    local rng = makeRng(E.TraderSeed)
    local list, usedIds, seenCls = {}, {}, {}

    -- Статичные предметы (броня, разгрузки, рюкзаки, мед, еда, реальные калибры + спидлоадер; старые коробки и questOnly скрыты)
    for id, d in pairs(E.Items) do
        if d.cat ~= "loot" and not d.legacyAmmo and not d.questOnly and not d.hideTrader then
            local buyAmt = (d.cat == "ammo") and (d.packAmt or 1) or 1
            local hasBarter = (istable(d.barter) and #d.barter > 0)
            local price = hasBarter and 0 or ((d.cat == "ammo") and math.max(15, math.floor((d.price or 5) * buyAmt)) or math.max(10, math.floor(d.price or 100)))
            local cat = d.traderCat or d.cat
            local off = { id = id, amt = buyAmt, price = price, cat = cat, name = d.name, tier = d.cat }
            if hasBarter then off.barter = d.barter end
            list[#list + 1] = off
            usedIds[id] = true
        end
    end

    -- Собираем чистый пул оружия ТОЛЬКО из CS:S, ARC9 EFT и Modern Warfare (без кулаков и мусора!)
    local buckets = {
        pistol = {}, smg = {}, shotgun = {}, rifle = {}, sniper = {}, mg = {}, launcher = {},
        melee = {}, grenade = {},
    }

    local function considerWeapon(cls, sw)
        if not cls or seenCls[cls] then return end
        if E.IsExcludedWeapon(cls, sw) then return end
        if not E.IsAllowedTraderPack(cls, sw) then return end
        local def = E.GetWeaponDef(cls)
        if not def then return end
        seenCls[cls] = true
        local tcat = def.traderCat or "weapon"
        local off = {
            id = def.id, amt = 1, price = def.price, cat = tcat,
            name = def.name, pack = def.pack or "HL2", tier = def.tierKey or "rifle",
        }
        if tcat == "grenade" then
            buckets.grenade[#buckets.grenade + 1] = off
        elseif tcat == "melee" then
            buckets.melee[#buckets.melee + 1] = off
        elseif def.slot ~= "none" then
            local bk = buckets[def.tierKey] or buckets.rifle
            bk[#bk + 1] = off
        end
    end

    if CSS_CFG and CSS_CFG.Items then
        for _, it in pairs(CSS_CFG.Items) do
            local cls = it.class
            local sw = cls and weapons.GetStored(cls) or nil
            if sw then considerWeapon(cls, sw) end
        end
    end
    for _, w in ipairs(weapons.GetList() or {}) do
        if w.ClassName and w.Spawnable == true then
            considerWeapon(w.ClassName, w)
        end
    end

    -- Ограниченная ротация: сбалансированный завоз (~34 ствола + 6 ножей + 6 гранат)
    -- АНТИ-ПОВТОР (HUB-V5.9.9): те же стволы, что были в двух прошлых завозах, не выпадают.
    -- Раньше avoid передавался только обвесам, поэтому стволы шли почти без изменений.
    local avoidWep = E.PrevTraderWepIds or {}
    pickRandom(rng, buckets.pistol,   6,  list, usedIds, avoidWep)
    pickRandom(rng, buckets.smg,      6,  list, usedIds, avoidWep)
    pickRandom(rng, buckets.shotgun,  5,  list, usedIds, avoidWep)
    pickRandom(rng, buckets.rifle,    12, list, usedIds, avoidWep)
    pickRandom(rng, buckets.sniper,   5,  list, usedIds, avoidWep)
    pickRandom(rng, buckets.mg,       4,  list, usedIds, avoidWep)
    if rng(100) <= 35 then
        pickRandom(rng, buckets.launcher, 1, list, usedIds, avoidWep)
    end
    pickRandom(rng, buckets.melee,    6,  list, usedIds, avoidWep)
    pickRandom(rng, buckets.grenade,  6,  list, usedIds, avoidWep)

    -- Гарантированный резерв, если на сервере вообще нет CS:S/EFT/MW
    if #buckets.pistol + #buckets.rifle + #buckets.smg == 0 then
        for _, cls in ipairs({ "weapon_crowbar", "weapon_pistol", "weapon_357", "weapon_smg1", "weapon_shotgun", "weapon_ar2", "weapon_crossbow" }) do
            local def = E.GetWeaponDef(cls)
            if def and not usedIds[def.id] then
                usedIds[def.id] = true
                list[#list + 1] = {
                    id = def.id, amt = 1, price = def.price,
                    cat = def.traderCat or "weapon", name = def.name, pack = "HL2", tier = def.tierKey,
                }
            end
        end
    end

    -- Магазины: строго 1 стандартный магазин на СЕМЕЙСТВО (compatKey), БЕЗ дублей АК/STANAG/Glock!
    -- + Настоящие расширенные / 4-рядные / барабанные магазины EFT & MW (тоже по 1 на семейство+ёмкость).
    local magSeen = {}
    local specialSeen = {}
    local specialOwned, specialStock = {}, {}
    local function addMagForWeapon(cls, forOwned)
        if not cls or not E.GetMagDef then return end
        local md = E.GetMagDef(cls)
        if not md then return end
        local dedupKey = md.compatKey or cls
        if not magSeen[dedupKey] then
            magSeen[dedupKey] = true
            local off = {
                id = md.id, amt = 1, price = md.price, cat = "mag",
                name = md.name, pack = md.pack or "HL2", cal = md.realCal,
                cap = md.magCap, forOwned = forOwned and true or false,
            }
            list[#list + 1] = off
            activeOffers[md.id] = off
        end
        if E.GetSpecialMagsForWeapon then
            for _, sm in ipairs(E.GetSpecialMagsForWeapon(cls)) do
                local sk = (sm.compatKey or cls) .. "|" .. tostring(sm.magCap or 0)
                if not specialSeen[sk] then
                    specialSeen[sk] = true
                    local soff = {
                        id = sm.id, amt = 1, price = sm.price, cat = "mag",
                        name = sm.name, pack = sm.pack or "HL2", cal = sm.realCal,
                        cap = sm.magCap, forOwned = forOwned and true or false,
                        isSpecialMag = true,
                    }
                    if forOwned then
                        specialOwned[#specialOwned + 1] = soff
                    else
                        specialStock[#specialStock + 1] = soff
                    end
                end
            end
        end
    end

    if IsValid(ply) and E.GetProfile then
        local prof = E.GetProfile(ply)
        if prof then
            if prof.equip then
                for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                    local it = prof.equip[sn]
                    if it and E.IsWeaponItem(it.id) then addMagForWeapon(E.WeaponClassOf(it.id), true) end
                end
            end
            for _, gn in ipairs({ "pockets", "rig", "backpack", "stash" }) do
                local g = G.GetContainer(prof, gn)
                if g and g.items then
                    for _, it in ipairs(g.items) do
                        if E.IsWeaponItem(it.id) then addMagForWeapon(E.WeaponClassOf(it.id), true) end
                    end
                end
            end
        end
    end
    -- Добавляем магазины для оружия из текущего завоза
    for _, off in ipairs(list) do
        if off.cat == "weapon" and E.IsWeaponItem(off.id) then
            addMagForWeapon(E.WeaponClassOf(off.id), false)
        end
    end
    -- Добавляем специальные/увеличенные/барабанные магазины (все под личные стволы до 16 шт. + ротация до 12 под завоз)
    for i = 1, math.min(#specialOwned, 16) do
        local soff = specialOwned[i]
        if not usedIds[soff.id] then
            usedIds[soff.id] = true
            list[#list + 1] = soff
            activeOffers[soff.id] = soff
        end
    end
    local pickedSpec = {}
    pickRandom(rng, specialStock, 12, pickedSpec, usedIds)
    for _, soff in ipairs(pickedSpec) do
        list[#list + 1] = soff
        activeOffers[soff.id] = soff
    end

    -- Обвесы ARC9 EFT / MW Base (приоритетно под личное оружие игрока + популярные модули!)
    if E.Atts and E.Atts.BuildLootPool then
        local ownedCls = {}
        if IsValid(ply) and E.GetProfile then
            local prof = E.GetProfile(ply)
            if prof then
                if prof.equip then
                    for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                        local it = prof.equip[sn]
                        if it and E.IsWeaponItem(it.id) then ownedCls[#ownedCls + 1] = E.WeaponClassOf(it.id) end
                    end
                end
                for _, gn in ipairs({ "pockets", "rig", "backpack", "stash" }) do
                    local g = G.GetContainer(prof, gn)
                    if g and g.items then
                        for _, it in ipairs(g.items) do
                            if E.IsWeaponItem(it.id) then ownedCls[#ownedCls + 1] = E.WeaponClassOf(it.id) end
                        end
                    end
                end
            end
        end
        local avoid = E.PrevTraderAttIds or {}
        local ownedClsSet = {}
        local ownedCands = {}
        for _, cls in ipairs(ownedCls) do ownedClsSet[cls] = true end
        local allIds = E.Atts.BuildLootPool(4, nil, nil)
        local byKind = {
            optic = {}, muzzle = {}, foregrip = {}, tactical = {}, stock = {},
            barrel = {}, handguard = {}, mount = {}, pgrip = {}, receiver = {}, other = {},
            -- пистолетная специфика (USP/P226/Glock): затвор, УСМ, курок, задержка, мушка, целик
            slide = {}, trigger = {}, hammer = {}, slock = {}, fsight = {}, rsight = {},
        }
        for _, id in ipairs(allIds) do
            local d = E.GetDef(id)
            if d and not usedIds[id] then
                local off = {
                    id = id, amt = 1, price = d.price or 220, cat = "attachment",
                    name = d.name, pack = d.pack or "EFT", kind = d.attKindLbl or "Модуль",
                }
                local k = d.attKind or "other"
                if not byKind[k] then k = "other" end
                byKind[k][#byKind[k] + 1] = off
            end
        end

        -- Стабильная сортировка перед перемешиванием (чтобы порядок не зависел от pairs())
        local function sortById(t)
            table.sort(t, function(a, b) return a.id < b.id end)
        end
        for _, tbl in pairs(byKind) do sortById(tbl) end

        -- До 10 свежих модулей, гарантированно подходящих под личное оружие игрока (без повтора прошлого завоза)
        if next(ownedClsSet) and E.Atts.BuildCompatMatcher then
            local matchers = {}
            for cls in pairs(ownedClsSet) do
                local m = E.Atts.BuildCompatMatcher({ id = E.MakeWeaponItemId(cls), atts = {} })
                if m then matchers[#matchers + 1] = m end
            end
            if #matchers > 0 then
                for _, tbl in pairs(byKind) do
                    for _, off in ipairs(tbl) do
                        local stub = { id = off.id }
                        for _, m in ipairs(matchers) do
                            if m.matches(stub) then
                                ownedCands[#ownedCands + 1] = off
                                break
                            end
                        end
                    end
                end
                sortById(ownedCands)
                -- 14 вместо 10: узкие модули (пистолетные глушители, стволы с резьбой под конкретный ствол)
                -- иначе до них просто не доходила очередь случайного выбора
                pickRandom(rng, ownedCands, 14, list, usedIds, avoid)
            end
        end

        -- Широкий ассортимент по ВСЕМ категориям из полного пула EFT + MW (с анти-повтором прошлого завоза)
        pickRandom(rng, byKind.optic,     9, list, usedIds, avoid)
        pickRandom(rng, byKind.muzzle,    9, list, usedIds, avoid)
        pickRandom(rng, byKind.foregrip,  5, list, usedIds, avoid)
        pickRandom(rng, byKind.tactical,  5, list, usedIds, avoid)
        pickRandom(rng, byKind.stock,     5, list, usedIds, avoid)
        pickRandom(rng, byKind.barrel,    4, list, usedIds, avoid)
        pickRandom(rng, byKind.handguard, 4, list, usedIds, avoid)
        pickRandom(rng, byKind.mount,     3, list, usedIds, avoid)
        pickRandom(rng, byKind.pgrip,     3, list, usedIds, avoid)
        pickRandom(rng, byKind.receiver,  2, list, usedIds, avoid)
        pickRandom(rng, byKind.other,     4, list, usedIds, avoid)
        pickRandom(rng, byKind.slide,     2, list, usedIds, avoid)
        pickRandom(rng, byKind.trigger,   1, list, usedIds, avoid)
        pickRandom(rng, byKind.hammer,    1, list, usedIds, avoid)
        pickRandom(rng, byKind.slock,     1, list, usedIds, avoid)
        pickRandom(rng, byKind.fsight,    1, list, usedIds, avoid)
        pickRandom(rng, byKind.rsight,    1, list, usedIds, avoid)
    end

    table.sort(list, function(a, b)
        if a.cat == b.cat then
            if a.cat == "mag" and (a.forOwned ~= b.forOwned) then return a.forOwned == true end
            return (a.price or 0) < (b.price or 0)
        end
        return tostring(a.cat) < tostring(b.cat)
    end)

    activeOffers = {}
    for _, off in ipairs(list) do
        activeOffers[off.id] = off
    end
    return list
end

local function sendCatalog(ply)
    if not IsValid(ply) then return end
    local payload = {
        stockNum   = E.TraderStockNum or 1,
        rerollCost = E.TraderRerollCost or 450,
        items      = buildCatalog(ply),
    }
    local comp = util.Compress(util.TableToJSON(payload) or "{}") or ""
    net.Start("ZDF_Ext_TraderList")
        net.WriteUInt(#comp, 32)
        net.WriteData(comp, #comp)
    net.Send(ply)
end

-- Красивое округление цены лота барахолки
local function roundFleaPrice(p)
    p = math.max(15, math.floor(p or 15))
    if p >= 25000 then return math.floor((p + 50) / 100) * 100 end
    if p >= 5000  then return math.floor((p + 25) / 50) * 50 end
    if p >= 800   then return math.floor((p + 5) / 10) * 10 end
    return math.floor((p + 2) / 5) * 5
end

-- Разнообразная высокая наценка для барахолки (редкое выгодное предложение / обычная / дефицит)
local function fleaPriceMeta(rng, basePrice, cat, tier, isSpecial)
    local bp = math.max(10, tonumber(basePrice) or 100)
    local roll = rng(100)
    local mult, deal, hot = 1.8, false, false
    if roll <= 4 then
        -- Редкая удачная сделка от игрока (всё равно дороже торговца!)
        mult = 1.18 + (rng(15) - 1) * 0.01
        deal = true
    elseif roll >= 92 then
        -- Дефицит / спекулянтская накрутка
        mult = 2.75 + (rng(91) - 1) * 0.01
        hot = true
    elseif cat == "case" or cat == "injector" then
        mult = 1.75 + (rng(141) - 1) * 0.01
    elseif cat == "loot" then
        mult = 1.45 + (rng(116) - 1) * 0.01
    elseif cat == "weapon" then
        mult = 1.45 + (rng(111) - 1) * 0.01
    elseif cat == "armor" or cat == "plate" or cat == "helm_att" or cat == "rig" or cat == "backpack" then
        mult = 1.50 + (rng(121) - 1) * 0.01
    elseif cat == "attachment" then
        mult = 1.55 + (rng(126) - 1) * 0.01
    elseif cat == "mag" and isSpecial then
        mult = 1.65 + (rng(121) - 1) * 0.01
    else
        mult = 1.35 + (rng(81) - 1) * 0.01
    end
    local price = roundFleaPrice(bp * mult)
    local realMarkup = math.floor((price / bp) * 100 + 0.5) / 100
    local seller = FLEA_SELLERS[rng(#FLEA_SELLERS)]
    return price, realMarkup, seller, deal, hot
end

-- Построение каталога БАРАХОЛКИ: почти ВСЕ предметы игры с разными большими ценами
local function buildFleaCatalog(ply)
    local rng = makeRng(E.FleaSeed)
    local list, usedIds, seenCls = {}, {}, {}

    local function pushFlea(off, baseP, isSpecial, catKey)
        if not off or not off.id or usedIds[off.id] then return end
        usedIds[off.id] = true
        local price, mk, seller, deal, hot = fleaPriceMeta(rng, baseP, catKey or off.cat, off.tier, isSpecial)
        off.basePrice = math.max(10, math.floor(baseP or 10))
        off.price = price
        off.markup = mk
        off.seller = seller
        off.isFlea = true
        if deal then off.fleaDeal = true end
        if hot then off.fleaHot = true end
        list[#list + 1] = off
    end

    -- 1. ВСЕ статичные предметы (включая хлам/бартер, кейсы за наличку, ВСЕ шприцы, броню, плиты, шлемы, еду, патроны)
    local staticIds = {}
    for id, d in pairs(E.Items) do
        if not d.legacyAmmo and not d.questOnly and not d.hideTrader then
            staticIds[#staticIds + 1] = id
        end
    end
    table.sort(staticIds)
    for _, id in ipairs(staticIds) do
        local d = E.Items[id]
        local buyAmt = (d.cat == "ammo") and (d.packAmt or 1) or 1
        local baseP = (d.cat == "ammo") and math.max(15, math.floor((d.price or 5) * buyAmt)) or math.max(10, math.floor(d.price or 100))
        local cat = d.traderCat or d.cat
        local catKey = d.isInjector and "injector" or (d.cat == "case" and "case" or d.cat)
        pushFlea({ id = id, amt = buyAmt, cat = cat, name = d.name, tier = d.cat }, baseP, false, catKey)
    end

    -- 2. Почти ВСЁ валидное оружие CS:S, ARC9 EFT и Modern Warfare (до 260 стволов + ножи + гранаты)
    local wepPool = {}
    local function considerFleaWep(cls, sw)
        if not cls or seenCls[cls] then return end
        if E.IsExcludedWeapon(cls, sw) then return end
        if not E.IsAllowedTraderPack(cls, sw) then return end
        local def = E.GetWeaponDef(cls)
        if not def then return end
        seenCls[cls] = true
        wepPool[#wepPool + 1] = { cls = cls, def = def }
    end
    if CSS_CFG and CSS_CFG.Items then
        for _, it in pairs(CSS_CFG.Items) do
            local cls = it.class
            local sw = cls and weapons.GetStored(cls) or nil
            if sw then considerFleaWep(cls, sw) end
        end
    end
    for _, w in ipairs(weapons.GetList() or {}) do
        if w.ClassName and w.Spawnable == true then
            considerFleaWep(w.ClassName, w)
        end
    end
    table.sort(wepPool, function(a, b) return a.cls < b.cls end)
    local maxWeps = math.min(#wepPool, 260)
    local magSeen, specSeen = {}, {}
    for i = 1, maxWeps do
        local rec = wepPool[i]
        local def = rec.def
        local tcat = def.traderCat or "weapon"
        pushFlea({
            id = def.id, amt = 1, cat = tcat, name = def.name,
            pack = def.pack or "HL2", tier = def.tierKey or "rifle",
        }, def.price or 400, false, tcat)

        -- Стандартный магазин (1 на семейство)
        if E.GetMagDef then
            local md = E.GetMagDef(rec.cls)
            if md then
                local dk = md.compatKey or rec.cls
                if not magSeen[dk] then
                    magSeen[dk] = true
                    pushFlea({
                        id = md.id, amt = 1, cat = "mag", name = md.name,
                        pack = md.pack or "HL2", cal = md.realCal, cap = md.magCap,
                    }, md.price or 120, false, "mag")
                end
            end
        end
        -- Все расширенные / барабанные магазины
        if E.GetSpecialMagsForWeapon then
            for _, sm in ipairs(E.GetSpecialMagsForWeapon(rec.cls)) do
                local sk = (sm.compatKey or rec.cls) .. "|" .. tostring(sm.magCap or 0)
                if not specSeen[sk] then
                    specSeen[sk] = true
                    pushFlea({
                        id = sm.id, amt = 1, cat = "mag", name = sm.name,
                        pack = sm.pack or "HL2", cal = sm.realCal, cap = sm.magCap, isSpecialMag = true,
                    }, sm.price or 350, true, "mag")
                end
            end
        end
    end

    -- 3. Широкий выбор модулей оружия (приоритетно под стволы игрока + до 180 популярных обвесов)
    if E.Atts and E.Atts.BuildLootPool then
        local allIds = E.Atts.BuildLootPool(4, nil, nil)
        table.sort(allIds)
        local ownedClsSet = {}
        if IsValid(ply) and E.GetProfile then
            local prof = E.GetProfile(ply)
            if prof then
                if prof.equip then
                    for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                        local it = prof.equip[sn]
                        if it and E.IsWeaponItem(it.id) then ownedClsSet[E.WeaponClassOf(it.id)] = true end
                    end
                end
                for _, gn in ipairs({ "pockets", "rig", "backpack", "stash" }) do
                    local g = G.GetContainer(prof, gn)
                    if g and g.items then
                        for _, it in ipairs(g.items) do
                            if E.IsWeaponItem(it.id) then ownedClsSet[E.WeaponClassOf(it.id)] = true end
                        end
                    end
                end
            end
        end
        local attAdded = 0
        if next(ownedClsSet) and E.Atts.BuildCompatMatcher then
            local matchers = {}
            for cls in pairs(ownedClsSet) do
                local m = E.Atts.BuildCompatMatcher({ id = E.MakeWeaponItemId(cls), atts = {} })
                if m then matchers[#matchers + 1] = m end
            end
            for _, id in ipairs(allIds) do
                if attAdded >= 70 then break end
                local d = E.GetDef(id)
                if d and not usedIds[id] then
                    local stub = { id = id }
                    for _, m in ipairs(matchers) do
                        if m.matches(stub) then
                            pushFlea({
                                id = id, amt = 1, cat = "attachment", name = d.name,
                                pack = d.pack or "EFT", kind = d.attKindLbl or "Модуль",
                                forOwned = true,
                            }, d.price or 260, false, "attachment")
                            attAdded = attAdded + 1
                            break
                        end
                    end
                end
            end
        end
        -- Остальные обвесы по кругу из полного пула
        local step = math.max(1, math.floor(#allIds / 140))
        local idx = rng(step)
        while attAdded < 180 and idx <= #allIds do
            local id = allIds[idx]
            local d = E.GetDef(id)
            if d and not usedIds[id] then
                pushFlea({
                    id = id, amt = 1, cat = "attachment", name = d.name,
                    pack = d.pack or "EFT", kind = d.attKindLbl or "Модуль",
                }, d.price or 260, false, "attachment")
                attAdded = attAdded + 1
            end
            idx = idx + step
        end
    end

    table.sort(list, function(a, b)
        if a.cat == b.cat then return (a.price or 0) < (b.price or 0) end
        return tostring(a.cat) < tostring(b.cat)
    end)

    activeFleaOffers = {}
    for _, off in ipairs(list) do
        activeFleaOffers[off.id] = off
    end
    return list
end

local function sendFleaCatalog(ply)
    if not IsValid(ply) then return end
    local payload = {
        stockNum   = E.FleaStockNum or 1,
        rerollCost = E.FleaRerollCost or 850,
        items      = buildFleaCatalog(ply),
    }
    local comp = util.Compress(util.TableToJSON(payload) or "{}") or ""
    net.Start("ZDF_Ext_FleaList")
        net.WriteUInt(#comp, 32)
        net.WriteData(comp, #comp)
    net.Send(ply)
end

function E.RotateFleaStock(silent)
    E.FleaSeed = (math.random(1000, 9999999) + math.floor((SysTime() or CurTime() or 0) * 1000) % 999983 + (E.FleaStockNum or 0) * 6271) % 2147483640 + 1
    E.FleaStockNum = (E.FleaStockNum or 0) + 1
    buildFleaCatalog()
    if not silent then
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) then sendFleaCatalog(p) end
        end
    end
end

function E.RotateTraderStock(silent)
    local prev = {}
    local prevWep = {}
    for id, off in pairs(activeOffers) do
        if off and off.cat == "attachment" then prev[id] = true end
        -- Стволы/ножи/гранаты прошлого завоза — в кольцо последних двух завозов
        if off and (off.cat == "weapon" or off.cat == "melee" or off.cat == "grenade"
            or off.cat == "launcher" or (E.IsWeaponItem and E.IsWeaponItem(id))) then
            prevWep[id] = true
        end
    end
    E.PrevTraderAttIds = prev
    local ring = E.PrevTraderWepRing or {}
    ring[#ring + 1] = prevWep
    while #ring > 2 do table.remove(ring, 1) end
    E.PrevTraderWepRing = ring
    local avoidWep = {}
    for _, set in ipairs(ring) do
        for id in pairs(set) do avoidWep[id] = true end
    end
    E.PrevTraderWepIds = avoidWep
    E.TraderSeed = (math.random(1000, 9999999) + math.floor((SysTime() or CurTime() or 0) * 1000) % 999983 + (E.TraderStockNum or 0) * 7919) % 2147483640 + 1
    E.TraderStockNum = (E.TraderStockNum or 0) + 1
    buildCatalog()
    if not silent then
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) then sendCatalog(p) end
        end
    end
end

hook.Add("InitPostEntity", "ZDF_Ext_InitTraderStock", function()
    timer.Simple(1.5, function() E.RotateTraderStock(true) end)
end)

-- ═══ HUB-V5.9.9: однократная миграция экономики ═══
-- Конвары zdf_* помечены FCVAR_ARCHIVE, поэтому на уже существующем сервере в конфиге
-- лежат СТАРЫЕ значения (0.42 и т.д.) и новый дефолт сам не применится. Здесь мы один раз
-- опускаем их до хардкорных и ставим маркер, чтобы больше не трогать настройки игрока.
local function ecoMigrate599()
    local CV = E.CV
    if not CV or not CV.eco599 then return end
    if CV.eco599:GetInt() == 1 then return end
    local changed = {}
    if CV.buySellRatio and CV.buySellRatio:GetFloat() > 0.30 then
        CV.buySellRatio:SetFloat(0.30); changed[#changed + 1] = "доля продажи 0.30"
    end
    if CV.killReward and CV.killReward:GetInt() > 6 then
        CV.killReward:SetInt(6); changed[#changed + 1] = "убийство $6"
    end
    if CV.extractBonus and CV.extractBonus:GetInt() > 100 then
        CV.extractBonus:SetInt(100); changed[#changed + 1] = "эвакуация $100"
    end
    if CV.startCash and CV.startCash:GetInt() > 6000 then
        CV.startCash:SetInt(6000); changed[#changed + 1] = "старт $6000"
    end
    CV.eco599:SetInt(1)
    E.Dbg("[ZDF] Экономика HUB-V5.9.9 применена один раз: " .. ((#changed > 0) and table.concat(changed, ", ") or "уже актуальна"))
end

hook.Add("InitPostEntity", "ZDF_EcoMigrate599", function()
    timer.Simple(2.0, ecoMigrate599)
end)

net.Receive("ZDF_Ext_TraderReq", function(_, ply)
    sendCatalog(ply)
end)

net.Receive("ZDF_Ext_FleaReq", function(_, ply)
    sendFleaCatalog(ply)
end)

net.Receive("ZDF_Ext_TraderRotate", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Торговец доступен только в бункере!", "err"); return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local cost = E.IsAdmin(ply) and 0 or (E.TraderRerollCost or 450)
    if cost > 0 and (prof.cash or 0) < cost then
        E.Notify(ply, "Нужно " .. E.FormatMoney(cost) .. " чтобы обновить завоз!", "err")
        return
    end
    if cost > 0 then
        prof.cash = prof.cash - cost
        E.SaveProfile(ply)
    end
    E.RotateTraderStock(false)
    E.PlayUISound("trader_reroll", ply)
    E.Notify(ply, string.format("Завоз торговца обновлён (#%d)%s", E.TraderStockNum, cost > 0 and (" (-" .. E.FormatMoney(cost) .. ")") or " (бесплатно — админ)"))
    E.SyncPlayer(ply)
end)

net.Receive("ZDF_Ext_FleaRotate", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Барахолка доступна только в бункере!", "err"); return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local cost = E.IsAdmin(ply) and 0 or (E.FleaRerollCost or 850)
    if cost > 0 and (prof.cash or 0) < cost then
        E.Notify(ply, "Нужно " .. E.FormatMoney(cost) .. " чтобы обновить лоты барахолки!", "err")
        return
    end
    if cost > 0 then
        prof.cash = prof.cash - cost
        E.SaveProfile(ply)
    end
    E.RotateFleaStock(false)
    E.PlayUISound("trader_reroll", ply)
    E.Notify(ply, string.format("Лоты барахолки обновлены (#%d)%s", E.FleaStockNum, cost > 0 and (" (-" .. E.FormatMoney(cost) .. ")") or " (бесплатно — админ)"))
    E.SyncPlayer(ply)
end)

local function executeBuy(ply, offer, targetName, gx, gy, rot, tp, isFlea)
    local prof = E.GetProfile(ply)
    if not prof then return end
    local barterGrids = { "stash", "backpack", "rig", "pockets", "pouch" }
    local isBarter = (not isFlea) and istable(offer.barter) and #offer.barter > 0
    if isBarter then
        local missing = {}
        for _, req in ipairs(offer.barter) do
            local have = 0
            for _, gn in ipairs(barterGrids) do
                local g = G.GetContainer(prof, gn)
                if g and g.items then
                    for _, it in ipairs(g.items) do
                        if it.id == req.id then have = have + (tonumber(it.amt) or 1) end
                    end
                end
            end
            if have < (req.amt or 1) then
                local rd = E.GetDef(req.id)
                missing[#missing + 1] = string.format("%s (%d/%d)", rd and rd.name or req.id, have, req.amt or 1)
            end
        end
        if #missing > 0 then
            E.Notify(ply, "Для бартера не хватает: " .. table.concat(missing, ", "), "err")
            return
        end
    end
    local effPrice = offer.price
    local repDisc = (not isFlea and not isBarter and E.Quests and E.Quests.GetRepDiscount) and E.Quests.GetRepDiscount(prof) or 0
    if repDisc > 0 and effPrice > 0 then effPrice = math.max(1, math.floor(effPrice * (1 - repDisc))) end
    if not isBarter and (prof.cash or 0) < effPrice then
        E.Notify(ply, "Недостаточно денег! Нужно " .. E.FormatMoney(effPrice), "err")
        return
    end
    local extra = nil
    if E.IsMagItem and E.IsMagItem(offer.id) then
        local md = E.GetDef(offer.id)
        extra = { magAmmo = 0 }
        if md and md.magCap and md.magCap > 1 then
            extra.magCap = math.floor(md.magCap)
        end
    elseif E.IsWeaponItem(offer.id) then
        local wd = E.GetDef(offer.id)
        if wd and not wd.isGrenade and wd.tierKey ~= "melee" and wd.tierKey ~= "utility" then
            extra = { clipAmmo = wd.clipSize or 15 }
        end
    end
    local item = G.NewItem(offer.id, offer.amt, extra)
    if not item then return end

    local placed = false
    local allowedTargets = { stash = true, backpack = true, rig = true, pockets = true, pouch = true }
    if allowedTargets[targetName] then
        local tg = E.GetGridFor(ply, targetName)
        if not tg or tg.w <= 0 or tg.h <= 0 then
            E.Notify(ply, "Этот контейнер сейчас недоступен (не надет)!", "err")
            return
        end
        if not G.GridAllowsItem(tg, item.id) then
            E.Notify(ply, "В защищённый подсумок нельзя положить этот предмет!", "err")
            return
        end
        if gx >= 1 and gy >= 1 then
            local d = E.GetDef(item.id)
            local stacked = false
            if d and (d.maxStack or 1) > 1 then
                for _, other in ipairs(tg.items) do
                    if other.id == item.id and other.amt < d.maxStack and ((not tg.layoutId) or (other.p or 1) == tp) then
                        local ow, oh = G.GetDims(other)
                        if gx >= other.x and gx < other.x + ow and gy >= other.y and gy < other.y + oh then
                            local add = math.min(d.maxStack - other.amt, item.amt)
                            other.amt = other.amt + add
                            item.amt = item.amt - add
                            if item.amt <= 0 then
                                placed = true
                                stacked = true
                            end
                            break
                        end
                    end
                end
            end
            if not stacked then
                local iw, ih = G.GetDims(item, rot)
                if G.CanPlace(tg, gx, gy, iw, ih, nil, tp) then
                    item.x, item.y, item.rot, item.p = gx, gy, rot, tg.layoutId and tp or 1
                    tg.items[#tg.items + 1] = item
                    placed = true
                elseif item.amt < (offer.amt or 1) then
                    G.AddItem(tg, item)
                    placed = true
                else
                    E.Notify(ply, "Нет места в выбранных ячейках!", "err")
                    return
                end
            end
        else
            placed = G.AddItem(tg, item)
            if not placed then
                E.Notify(ply, "Нет места в выбранном контейнере!", "err")
                return
            end
        end
    else
        if E.IsSafeHub(ply) then
            local sg = (E.StashGrid and E.StashGrid(ply)) or prof.stash
            if sg then placed = G.AddItem(sg, item) end
        end
        if not placed then
            for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
                local g = G.GetContainer(prof, gn)
                if g and g.w > 0 and G.AddItem(g, item) then placed = true; break end
            end
        end
    end
    if not placed then
        E.Notify(ply, "Нет места ни в схроне, ни в инвентаре!", "err")
        return
    end
    if isBarter then
        for _, req in ipairs(offer.barter) do
            local need = req.amt or 1
            for _, gn in ipairs(barterGrids) do
                if need <= 0 then break end
                local g = G.GetContainer(prof, gn)
                if g and g.items then
                    for i = #g.items, 1, -1 do
                        if need <= 0 then break end
                        local it = g.items[i]
                        if it and it.id == req.id then
                            local cur = math.max(1, tonumber(it.amt) or 1)
                            if cur <= need then
                                need = need - cur
                                table.remove(g.items, i)
                            else
                                it.amt = cur - need
                                need = 0
                            end
                        end
                    end
                end
            end
        end
        E.SaveProfile(ply)
        E.PlayUISound("trader_buy", ply)
        E.Notify(ply, "Бартер завершён: " .. offer.name)
    else
        prof.cash = prof.cash - effPrice
        E.SaveProfile(ply)
        E.PlayUISound("trader_buy", ply)
        local prefix = isFlea and "Куплено на барахолке: " or "Куплено: "
        local discTag = (repDisc > 0) and string.format(" (скидка реп. -%d%%)", math.Round(repDisc * 100)) or ""
        E.Notify(ply, prefix .. offer.name .. " (-" .. E.FormatMoney(effPrice) .. ")" .. discTag)
    end
    E.SyncPlayer(ply)
end

net.Receive("ZDF_Ext_TraderBuy", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Торговец доступен в бункере!", "err"); return end
    local id = net.ReadString()
    local targetName = net.ReadString() or ""
    local gx = net.ReadUInt(6) or 0
    local gy = net.ReadUInt(6) or 0
    local rot = net.ReadBool() and true or false
    local tp = math.max(1, net.ReadUInt(6) or 1)

    if table.IsEmpty(activeOffers) then buildCatalog(ply) end
    local offer = activeOffers[id]
    if not offer and E.IsMagItem and E.IsMagItem(id) then
        local md = E.GetMagDef and E.GetMagDef(id) or nil
        if md then offer = { id = md.id, amt = 1, price = md.price, cat = "mag", name = md.name, cap = md.magCap } end
    end
    if not offer then E.Notify(ply, "Товар отсутствует в текущем завозе.", "err"); return end
    executeBuy(ply, offer, targetName, gx, gy, rot, tp, false)
end)

net.Receive("ZDF_Ext_FleaBuy", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Барахолка доступна в бункере!", "err"); return end
    local id = net.ReadString()
    local targetName = net.ReadString() or ""
    local gx = net.ReadUInt(6) or 0
    local gy = net.ReadUInt(6) or 0
    local rot = net.ReadBool() and true or false
    local tp = math.max(1, net.ReadUInt(6) or 1)

    if table.IsEmpty(activeFleaOffers) then buildFleaCatalog(ply) end
    local offer = activeFleaOffers[id]
    if not offer then E.Notify(ply, "Лот уже снят с барахолки — обновите список.", "err"); return end
    executeBuy(ply, offer, targetName, gx, gy, rot, tp, true)
end)

net.Receive("ZDF_Ext_TraderSell", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Продажа доступна только в бункере!", "err"); return end
    local fromName = net.ReadString()
    local uid = net.ReadString()
    local prof = E.GetProfile(ply)
    local fg = E.GetGridFor(ply, fromName)
    if not prof or not fg or fromName == "container" then return end
    local it = G.FindItem(fg, uid)
    if not it then return end
    local ratio = math.Clamp(E.CV.buySellRatio:GetFloat(), 0.2, 0.95)
    local val = math.max(5, math.floor(E.GetItemValue(it) * ratio))
    local d = E.GetDef(it.id)
    G.RemoveItem(fg, uid)
    prof.cash = (prof.cash or 0) + val
    E.SaveProfile(ply)
    E.PlayUISound("trader_sell", ply)
    E.Notify(ply, "Продано: " .. (d and d.name or it.id) .. " (+" .. E.FormatMoney(val) .. ")")
    E.SyncPlayer(ply)
end)

net.Receive("ZDF_Ext_TraderSellBatch", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Продажа доступна только в бункере!", "err"); return end
    local count = math.Clamp(net.ReadUInt(8), 0, 120)
    if count <= 0 then return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local ratio = math.Clamp(E.CV.buySellRatio:GetFloat(), 0.2, 0.95)
    local sold, totalVal = 0, 0
    local seen = {}
    for _ = 1, count do
        local fromName = net.ReadString()
        local uid = net.ReadString()
        if not seen[uid] and fromName ~= "container" then
            seen[uid] = true
            local fg = E.GetGridFor(ply, fromName)
            if fg then
                local it = G.FindItem(fg, uid)
                if it then
                    local val = math.max(5, math.floor(E.GetItemValue(it) * ratio))
                    G.RemoveItem(fg, uid)
                    sold = sold + 1
                    totalVal = totalVal + val
                end
            end
        end
    end
    if sold <= 0 then E.Notify(ply, "Нечего продавать.", "err"); return end
    prof.cash = (prof.cash or 0) + totalVal
    E.SaveProfile(ply)
    E.PlayUISound("trader_sell", ply)
    E.Notify(ply, string.format("Продано предметов: %d (+%s)", sold, E.FormatMoney(totalVal)))
    E.SyncPlayer(ply)
end)

-- Принудительный завоз торговца/барахолки (для проверки ассортимента).
-- zdf_trader_restock            — новый завоз торговца
-- zdf_trader_restock flea       — новый завоз барахолки
concommand.Add("zdf_trader_restock", function(ply, cmd, args)
    if IsValid(ply) and not E.IsAdmin(ply) then
        E.Notify(ply, "Только для администратора.", "err")
        return
    end
    local which = string.lower(tostring((args and args[1]) or ""))
    if which == "flea" then
        if E.RotateFleaStock then E.RotateFleaStock() end
        local msg = "[ZDF] Барахолка пересобрана (завоз обновлён)."
        if IsValid(ply) then E.Notify(ply, msg, "ok") end
        MsgN(msg)
    else
        if E.RotateTraderStock then E.RotateTraderStock(false) end
        local msg = "[ZDF] Завоз торговца обновлён (#" .. tostring(E.TraderStockNum or 0) .. ")."
        if IsValid(ply) then E.Notify(ply, msg, "ok") end
        MsgN(msg)
    end
end)
