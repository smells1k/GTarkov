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

E.TraderSeed = E.TraderSeed or math.random(1000, 999999)
E.TraderStockNum = E.TraderStockNum or 1
E.TraderRerollCost = 150
E.PrevTraderAttIds = E.PrevTraderAttIds or {}
local activeOffers = {} -- [id] = offer

local function canTrade(ply)
    if not IsValid(ply) or not ply:Alive() then return false end
    if E.IsBunkerMap() then return true end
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

    -- Статичные предметы (броня, разгрузки, рюкзаки, мед, еда, реальные калибры + спидлоадер; старые коробки скрыты)
    for id, d in pairs(E.Items) do
        if d.cat ~= "loot" and not d.legacyAmmo then
            local buyAmt = (d.cat == "ammo") and (d.packAmt or 1) or 1
            local price = (d.cat == "ammo") and math.max(15, math.floor((d.price or 5) * buyAmt)) or math.max(10, math.floor(d.price or 100))
            local cat = d.traderCat or d.cat
            local off = { id = id, amt = buyAmt, price = price, cat = cat, name = d.name, tier = d.cat }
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
    pickRandom(rng, buckets.pistol,   6,  list, usedIds)
    pickRandom(rng, buckets.smg,      6,  list, usedIds)
    pickRandom(rng, buckets.shotgun,  5,  list, usedIds)
    pickRandom(rng, buckets.rifle,    10, list, usedIds)
    pickRandom(rng, buckets.sniper,   4,  list, usedIds)
    pickRandom(rng, buckets.mg,       3,  list, usedIds)
    if rng(100) <= 35 then
        pickRandom(rng, buckets.launcher, 1, list, usedIds)
    end
    pickRandom(rng, buckets.melee,    6,  list, usedIds)
    pickRandom(rng, buckets.grenade,  6,  list, usedIds)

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

    -- Магазины: ВСЕГДА под личное оружие игрока (экипировка + схрон) + под текущий завоз!
    local magSeen = {}
    local function addMagForWeapon(cls, forOwned)
        if not cls or magSeen[cls] or not E.GetMagDef then return end
        local md = E.GetMagDef(cls)
        if not md then return end
        magSeen[cls] = true
        local off = {
            id = md.id, amt = 1, price = md.price, cat = "mag",
            name = md.name, pack = md.pack or "HL2", cal = md.realCal,
            cap = md.magCap, forOwned = forOwned and true or false,
        }
        list[#list + 1] = off
        activeOffers[md.id] = off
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
                pickRandom(rng, ownedCands, 10, list, usedIds, avoid)
            end
        end

        -- Широкий ассортимент по ВСЕМ категориям из полного пула EFT + MW (с анти-повтором прошлого завоза)
        pickRandom(rng, byKind.optic,     9, list, usedIds, avoid)
        pickRandom(rng, byKind.muzzle,    7, list, usedIds, avoid)
        pickRandom(rng, byKind.foregrip,  5, list, usedIds, avoid)
        pickRandom(rng, byKind.tactical,  5, list, usedIds, avoid)
        pickRandom(rng, byKind.stock,     5, list, usedIds, avoid)
        pickRandom(rng, byKind.barrel,    4, list, usedIds, avoid)
        pickRandom(rng, byKind.handguard, 4, list, usedIds, avoid)
        pickRandom(rng, byKind.mount,     3, list, usedIds, avoid)
        pickRandom(rng, byKind.pgrip,     3, list, usedIds, avoid)
        pickRandom(rng, byKind.receiver,  2, list, usedIds, avoid)
        pickRandom(rng, byKind.other,     2, list, usedIds, avoid)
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
        rerollCost = E.TraderRerollCost or 150,
        items      = buildCatalog(ply),
    }
    local comp = util.Compress(util.TableToJSON(payload) or "{}") or ""
    net.Start("ZDF_Ext_TraderList")
        net.WriteUInt(#comp, 32)
        net.WriteData(comp, #comp)
    net.Send(ply)
end

function E.RotateTraderStock(silent)
    local prev = {}
    for id, off in pairs(activeOffers) do
        if off and off.cat == "attachment" then prev[id] = true end
    end
    E.PrevTraderAttIds = prev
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

net.Receive("ZDF_Ext_TraderReq", function(_, ply)
    sendCatalog(ply)
end)

net.Receive("ZDF_Ext_TraderRotate", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Торговец доступен только в бункере!", "err"); return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    local cost = E.IsAdmin(ply) and 0 or (E.TraderRerollCost or 150)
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

net.Receive("ZDF_Ext_TraderBuy", function(_, ply)
    if not canTrade(ply) then E.Notify(ply, "Торговец доступен в бункере!", "err"); return end
    local id = net.ReadString()
    local targetName = net.ReadString() or ""
    local gx = net.ReadUInt(6) or 0
    local gy = net.ReadUInt(6) or 0
    local rot = net.ReadBool() and true or false

    if table.IsEmpty(activeOffers) then buildCatalog(ply) end
    local offer = activeOffers[id]
    if not offer and E.IsMagItem and E.IsMagItem(id) then
        local cls = E.MagWeaponOf(id)
        local md = cls and E.GetMagDef(cls) or nil
        if md then offer = { id = md.id, amt = 1, price = md.price, cat = "mag", name = md.name } end
    end
    if not offer then E.Notify(ply, "Товар отсутствует в текущем завозе.", "err"); return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    if (prof.cash or 0) < offer.price then
        E.Notify(ply, "Недостаточно денег! Нужно " .. E.FormatMoney(offer.price), "err")
        return
    end
    local extra = nil
    if E.IsMagItem and E.IsMagItem(offer.id) then
        extra = { magAmmo = 0 }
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
        local okAllow = G.GridAllowsItem(tg, item.id)
        if not okAllow then
            E.Notify(ply, "В защищённый подсумок нельзя положить этот предмет!", "err")
            return
        end
        local tp = math.max(1, net.ReadUInt(6) or 1)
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
                    -- Часть стака влилась в ячейку, остаток докладываем куда поместится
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
        if E.IsBunkerMap() then
            placed = G.AddItem(prof.stash, item)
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
    prof.cash = prof.cash - offer.price
    E.SaveProfile(ply)
    E.PlayUISound("trader_buy", ply)
    E.Notify(ply, "Куплено: " .. offer.name .. " (-" .. E.FormatMoney(offer.price) .. ")")
    E.SyncPlayer(ply)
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
