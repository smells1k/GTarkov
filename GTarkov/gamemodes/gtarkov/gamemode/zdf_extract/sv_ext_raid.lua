if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_OpenRaidUI")
util.AddNetworkString("ZDF_Ext_AdminCmd")
util.AddNetworkString("ZDF_Ext_Maps")
util.AddNetworkString("ZDF_Ext_RaidResult")
util.AddNetworkString("ZDF_Ext_HubDeploy")
util.AddNetworkString("ZDF_Ext_HubReturn")

local raidEndAt = 0
local raidWarned = {}
local raidReturning = false
local raidNeedsRespawn = false
local playerExtract = {} -- [ply] = { start = t, ent = ent }

-- Очистка старых ящиков, наземного лута, сумок и точек эвакуации перед свежим рейдом на той же карте
local function cleanupRaidLoot(removeExtracts)
    local classes = { "ent_zd_loot_chest", "ent_zdf_loot_crate", "ent_zdf_world_item", "ent_zdf_loot_bag" }
    if removeExtracts then classes[#classes + 1] = "ent_zdf_extract" end
    local removed = 0
    for _, cls in ipairs(classes) do
        for _, ent in ipairs(ents.FindByClass(cls)) do
            if IsValid(ent) then
                ent:Remove()
                removed = removed + 1
            end
        end
    end
    E.RecentLoot = {}
    E.RaidEventMult = 1.0
    E._raidEventNext = 0
    if removed > 0 then
        E.Dbg(string.format("[GTarkov] Очищено объектов прошлого рейда (ящики/лут/сумки): %d", removed))
    end
    return removed
end

-- Возвращает список НЕзакрытых квестовых предметов (turn_in), которых ещё не хватает игроку(ам)
local function getActiveQuestNeededItems(ply, modeFilter)
    local Q = E.Quests
    if not Q or not Q.LIST or not Q.GetStatus then return {} end
    local plys = IsValid(ply) and { ply } or player.GetHumans()
    local seen, out = {}, {}
    for _, p in ipairs(plys) do
        if IsValid(p) then
            local prof = E.GetProfile and E.GetProfile(p) or nil
            if prof and prof.quests then
                for _, qdef in ipairs(Q.LIST) do
                    if Q.GetStatus(prof, qdef) == "active" and istable(qdef.objs) then
                        for i, obj in ipairs(qdef.objs) do
                            if obj.type == "turn_in" and obj.itemId and not seen[obj.itemId] then
                                local cur = Q.GetObjProgress and Q.GetObjProgress(prof, qdef.id, i) or 0
                                local own = Q.CountOwnedItem and Q.CountOwnedItem(prof, obj.itemId, p) or 0
                                local need = tonumber(obj.need) or 1
                                if (cur + own) < need then
                                    local def = E.GetDef and E.GetDef(obj.itemId) or nil
                                    if def then
                                        local catOk = true
                                        if modeFilter == "ammo" then catOk = (def.cat == "ammo")
                                        elseif modeFilter == "med" then catOk = (def.cat == "med")
                                        end
                                        if catOk then
                                            seen[obj.itemId] = true
                                            out[#out + 1] = { id = obj.itemId, def = def, tier = tonumber(def.tier) or 1 }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

local function pickQuestLootDrop(ply, mode, chestTier)
    local needs = getActiveQuestNeededItems(ply, mode)
    if #needs == 0 then return nil end
    local cand = needs[math.random(#needs)]
    local t = cand.tier or 1
    local ct = tonumber(chestTier) or 2
    local chance
    if t <= 2 then
        chance = 0.42
    elseif t == 3 then
        chance = (ct >= 3) and 0.42 or 0.30
    else
        chance = (ct >= 4) and 0.42 or ((ct >= 3) and 0.28 or 0.18)
    end
    if math.random() < chance then
        return cand.id
    end
    return nil
end

local function calcCarriedValue(prof)
    if not prof then return 0 end
    local sum = 0
    local function addItem(it)
        if not it or not it.id then return end
        local d = E.GetDef and E.GetDef(it.id)
        if not d then return end
        local unit = (E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))
        sum = sum + math.max(0, math.floor(tonumber(unit) or 0))
    end
    for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "nvg", "armor", "rig", "backpack" }) do
        if prof.equip and prof.equip[slotId] then addItem(prof.equip[slotId]) end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do addItem(it) end
        end
    end
    return sum
end

local snapshotStartInventory

local function ensureRaidStats(ply, prof)
    if not ply._zdfRaidStats then
        local sUids, sAmts = snapshotStartInventory(prof)
        ply._zdfRaidStats = {
            startTime  = CurTime(),
            startCash  = prof and (prof.cash or 0) or 0,
            startValue = calcCarriedValue(prof),
            startUids  = sUids,
            startAmts  = sAmts,
            kills      = 0,
            headshots  = 0,
            map        = game.GetMap(),
        }
    end
    return ply._zdfRaidStats
end

local function collectTopItems(itemList, limit)
    local rows = {}
    for _, it in ipairs(itemList or {}) do
        if it and it.id then
            local d = E.GetDef and E.GetDef(it.id)
            if d then
                local v = math.max(0, math.floor(tonumber((E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))) or 0))
                rows[#rows + 1] = {
                    id = it.id,
                    name = d.name or it.id,
                    amt = math.max(1, math.floor(tonumber(it.amt) or 1)),
                    val = v,
                    tier = math.Clamp(tonumber(d.tier) or 1, 1, 4),
                    cat = tostring(d.cat or "loot"),
                }
            end
        end
    end
    table.sort(rows, function(a, b) return a.val > b.val end)
    local out = {}
    local cap = limit or 6
    for i = 1, math.min(cap, #rows) do out[i] = rows[i] end
    return out
end

local function collectCarriedItems(prof)
    local list = {}
    if not prof then return list end
    for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "nvg", "eyewear", "armband", "armor", "rig", "backpack" }) do
        if prof.equip and prof.equip[slotId] then list[#list + 1] = prof.equip[slotId] end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack", "pouch" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do list[#list + 1] = it end
        end
    end
    return list
end

snapshotStartInventory = function(prof)
    local uids, amts = {}, {}
    local function rec(it)
        if not it or not it.uid then return end
        uids[it.uid] = true
        amts[it.uid] = math.max(1, math.floor(tonumber(it.amt) or 1))
        if it.inner and istable(it.inner.items) then
            for _, sub in ipairs(it.inner.items) do rec(sub) end
        end
    end
    for _, it in ipairs(collectCarriedItems(prof)) do rec(it) end
    return uids, amts
end

-- Возвращает ТОЛЬКО вещи, найденные в этом рейде (исключает снаряжение, принесённое из бункера!).
local function collectFoundInRaidItems(prof, st)
    local out = {}
    local startUids = (st and st.startUids) or {}
    local startAmts = (st and st.startAmts) or {}
    local function walk(it)
        if not it or not it.id then return end
        if not it.uid or not startUids[it.uid] then
            out[#out + 1] = it
        else
            local curAmt = math.max(1, math.floor(tonumber(it.amt) or 1))
            local oldAmt = startAmts[it.uid] or curAmt
            if curAmt > oldAmt then
                local delta = table.Copy(it)
                delta.amt = curAmt - oldAmt
                out[#out + 1] = delta
            end
        end
        if it.inner and istable(it.inner.items) then
            for _, sub in ipairs(it.inner.items) do walk(sub) end
        end
    end
    for _, it in ipairs(collectCarriedItems(prof)) do walk(it) end
    return out
end

local function calcItemsValue(list)
    local total = 0
    for _, it in ipairs(list or {}) do
        if it and it.id then
            local d = E.GetDef and E.GetDef(it.id)
            if d then
                total = total + math.max(0, math.floor(tonumber((E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))) or 0))
            end
        end
    end
    return total
end

local function sendRaidResult(ply, status, extra)
    if not IsValid(ply) then return end
    local prof = E.GetProfile(ply)
    local st = ensureRaidStats(ply, prof)
    local dur = math.max(0, math.floor(CurTime() - (st.startTime or CurTime())))
    local cashNow = prof and (prof.cash or 0) or 0
    local carriedNow = calcCarriedValue(prof)
    local payload = {
        status         = status or "survived",
        map            = tostring(st.map or game.GetMap()),
        nick           = ply:Nick(),
        duration       = dur,
        kills          = st.kills or 0,
        headshots      = st.headshots or 0,
        cashDelta      = cashNow - (st.startCash or cashNow),
        bonus          = (extra and extra.bonus) or 0,
        carriedVal     = (extra and extra.carriedVal) or carriedNow,
        lostVal        = (extra and extra.lostVal) or 0,
        deathMode      = E.GetDeathModeLabel and E.GetDeathModeLabel() or "",
        totalRaids     = prof and (prof.raids or 0) or 0,
        totalExtracted = prof and (prof.extracted or 0) or 0,
        totalKills     = prof and (prof.kills or 0) or 0,
        returnIn       = (extra and extra.returnIn) or 0,
        topItems       = (extra and extra.topItems) or {},
        killer         = (E.GetLastHitLabel and E.GetLastHitLabel(ply)) or "",
        isAdmin        = E.IsAdmin(ply),
    }
    local raw = util.TableToJSON(payload) or "{}"
    net.Start("ZDF_Ext_RaidResult")
        net.WriteString(raw)
    net.Send(ply)
end

-- Веса редкости оружия по тиру сундука (1=стартовый, 2=обычный mixed, 3=военный tier2, 4=элитный tier3/rare)
local CHEST_WEP_WEIGHTS = {
    [1] = { pistol = 12, melee = 6, grenade = 5, smg = 1.5, shotgun = 0.8 },
    [2] = { pistol = 11, melee = 5, grenade = 5, smg = 4.5, shotgun = 2.5, rifle = 0.4 },
    [3] = { pistol = 6, smg = 8, shotgun = 6, rifle = 3.2, sniper = 0.25 },
    [4] = { pistol = 3, smg = 5, shotgun = 5, rifle = 6.5, sniper = 1.4, mg = 0.65, nade = 0.45 },
}

-- Реальные потолки цен по тирам (синхронно с sh_zdf_buymenu_pricing.lua!)
local CHEST_WEP_MAX_PRICE = { [1] = 4200, [2] = 8500, [3] = 16500, [4] = 36000 }

local function isEliteOnlyWeapon(cls, def)
    local c = string.lower(cls or "")
    for _, pat in ipairs({ "ak50", "mjolnir", "axmc", "sako_trg", "pkm", "pkp", "m60", "rshg2", "rpg", "barrett", "m82", "m107", "at4", "milkor", "xm25" }) do
        if string.find(c, pat, 1, true) then return true end
    end
    return (def and (def.price or 0) >= 22000) or false
end

local function pickWeightedChestWeapon(tier)
    local t = math.Clamp(tonumber(tier) or 2, 1, 4)
    local weights = CHEST_WEP_WEIGHTS[t] or CHEST_WEP_WEIGHTS[2]
    local maxP = CHEST_WEP_MAX_PRICE[t] or 8500
    local buckets, total = {}, 0

    for _, w in ipairs(weapons.GetList() or {}) do
        local cls = w.ClassName
        if cls and w.Spawnable == true and not E.IsExcludedWeapon(cls, w) and E.IsAllowedTraderPack(cls, w) then
            local def = E.GetWeaponDef(cls)
            if def and (def.slot ~= "none" or def.isGrenade) then
                local tk = def.isGrenade and "grenade" or (def.tierKey or "rifle")
                local wt = weights[tk] or 0
                local price = def.price or 0
                local rar = def.eftRarity or 1
                -- Жёсткие запреты: никаких снайперок/пулемётов/гранатомётов в тирах 1–2,
                -- никаких пулемётов/элитного оружия (AK-50, AXMC, Mjölnir, PKM/PKP, RSHG-2, RPG и rar=4) ниже tier 4!
                if (tk == "mg" or tk == "sniper" or tk == "nade") and t <= 2 then wt = 0 end
                if tk == "mg" and t <= 3 then wt = 0 end
                if t <= 3 and (isEliteOnlyWeapon(cls, def) or rar >= 4) then wt = 0 end
                if t == 1 and rar >= 3 then wt = 0 end
                if wt > 0 and price <= maxP then
                    if not buckets[tk] then
                        buckets[tk] = { weight = wt, items = {}, itemWeights = {}, itemTotal = 0 }
                        total = total + wt
                    end
                    local b = buckets[tk]
                    -- Учёт реальной редкости EFT (RarityPvE из SPT): Common падает чаще, Superrare/Elite — крайне редко
                    local rarMult = (rar == 4 and 0.12) or (rar == 3 and 0.42) or (rar == 2 and 0.85) or 1.25
                    if t <= 2 and rar >= 3 then rarMult = rarMult * 0.30 end
                    if t == 4 and (price >= 24000 or isEliteOnlyWeapon(cls, def)) then rarMult = rarMult * 0.25 end
                    b.items[#b.items + 1] = def.id
                    b.itemWeights[#b.itemWeights + 1] = rarMult
                    b.itemTotal = b.itemTotal + rarMult
                end
            end
        end
    end

    if total <= 0 then return "wep:weapon_pistol" end
    local function pickInBucket(b)
        if b.itemTotal and b.itemTotal > 0 then
            local rr = math.random() * b.itemTotal
            for i = 1, #b.items do
                rr = rr - b.itemWeights[i]
                if rr <= 0 then return b.items[i] end
            end
        end
        return b.items[math.random(#b.items)]
    end
    local r = math.random() * total
    for _, b in pairs(buckets) do
        r = r - b.weight
        if r <= 0 then
            return pickInBucket(b)
        end
    end
    for _, b in pairs(buckets) do
        return pickInBucket(b)
    end
    return "wep:weapon_pistol"
end

local function getEquippedAmmoBoxIds(ply)
    local out, seen = {}, {}
    local plys = IsValid(ply) and { ply } or player.GetAll()
    for _, p in ipairs(plys) do
        local prof = IsValid(p) and E.GetProfile(p) or nil
        if prof and prof.equip then
            for _, slot in ipairs({ "primary1", "primary2", "sidearm" }) do
                local it = prof.equip[slot]
                if it and it.id then
                    local d = E.GetDef(it.id)
                    local cls = (d and d.cls) or (string.StartWith(it.id, "wep:") and string.sub(it.id, 5)) or nil
                    local wDef = cls and E.GetWeaponDef and E.GetWeaponDef(cls) or nil
                    local cal = (wDef and wDef.realCal) or (d and d.realCal) or nil
                    local boxId = (wDef and wDef.boxId) or (cal and E.CALIBER_TO_BOX and E.CALIBER_TO_BOX[cal]) or nil
                    if boxId and not seen[boxId] then
                        local bd = E.GetDef(boxId)
                        if bd and bd.cat == "ammo" and not bd.legacyAmmo then
                            seen[boxId] = true
                            out[#out + 1] = boxId
                        end
                    end
                end
            end
        end
    end
    return out
end

local function pickAmmoBoxWeighted(ammoPool, ply, matchChance)
    local chance = matchChance or 0.70
    if math.random() < chance then
        local eq = getEquippedAmmoBoxIds(ply)
        if #eq > 0 then
            local allowed = {}
            if ammoPool and #ammoPool > 0 then
                local inPool = {}
                for _, id in ipairs(ammoPool) do inPool[id] = true end
                for _, id in ipairs(eq) do
                    if inPool[id] then allowed[#allowed + 1] = id end
                end
            end
            if #allowed > 0 then return allowed[math.random(#allowed)] end
            return eq[math.random(#eq)]
        end
    end
    if ammoPool and #ammoPool > 0 then return ammoPool[math.random(#ammoPool)] end
    return "ammo_9x19"
end

local function pickWeightedCategory(weights)
    local total = 0
    for _, entry in ipairs(weights) do total = total + entry[2] end
    if total <= 0 then return nil end
    local r = math.random() * total
    local acc = 0
    for _, entry in ipairs(weights) do
        acc = acc + entry[2]
        if r <= acc then return entry[1] end
    end
    return weights[#weights][1]
end

local LOOT_WEIGHTS_DEFAULT = { { "loot", 58 }, { "food", 15 }, { "med", 13 }, { "ammo", 12 }, { "other", 2 } }
local LOOT_WEIGHTS_ZOMBIE  = { { "loot", 36 }, { "food", 24 }, { "med", 20 }, { "ammo", 20 } }
local LOOT_WEIGHTS_CHEST   = { { "loot", 52 }, { "food", 14 }, { "med", 12 }, { "ammo", 14 }, { "other", 8 } }

-- ── Анти-повтор лута: один и тот же хлам не должен падать снова и снова ──
E.RecentLoot = E.RecentLoot or {}
local RECENT_LOOT_MAX = 18
function E.LootNote(id)
    if not id then return id end
    local rl = E.RecentLoot
    table.insert(rl, 1, id)
    for i = #rl, RECENT_LOOT_MAX + 1, -1 do rl[i] = nil end
    return id
end
function E.LootPick(list)
    if not list or #list == 0 then return nil end
    if #list <= 3 then return E.LootNote(list[math.random(#list)]) end
    local recent = {}
    for _, rid in ipairs(E.RecentLoot) do recent[rid] = true end
    local fresh = {}
    for _, id in ipairs(list) do
        if not recent[id] then fresh[#fresh + 1] = id end
    end
    local src = (#fresh > 0) and fresh or list
    return E.LootNote(src[math.random(#src)])
end

local function buildDynamicLootPool(maxTier)
    local out = {}
    local mt = maxTier or 4
    for id, d in pairs(E.Items or {}) do
        if d and d.cat == "loot" and (d.tier or 1) <= mt then
            -- Более частые вещи тира 1–2 имеют больший вес в пуле
            local reps = ((d.tier or 1) == 1) and 3 or (((d.tier or 1) == 2) and 2 or 1)
            for _ = 1, reps do out[#out + 1] = id end
        end
    end
    if #out == 0 then out = { "loot_bolts", "loot_tape", "loot_wire", "loot_pda", "loot_radio", "loot_cpu" } end
    return out
end

function E.GenerateChestGrid(mode, maxTier, ply)
    local mult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0) * (E.RaidEventMult or 1.0)
    local grid = G.NewGrid(6, 5)
    local tier = maxTier or ((mode == "tier3" or mode == "rare") and 4 or (mode == "tier2" and 3 or (mode == "tier1" and 2 or 2)))
    -- Престиж: чем выше уровень ЧВК, тем лучше лут в тех же ящиках (+1 тир с 20 ур., +2 с 45)
    do
        local lvl = 1
        if IsValid(ply) and E.Quests and E.Quests.GetLevel then
            lvl = tonumber(E.Quests.GetLevel(ply)) or 1
        elseif IsValid(ply) then
            lvl = ply:GetNWInt("ZDF_Level", 1)
        end
        local boost = (lvl >= 45) and 2 or ((lvl >= 20) and 1 or 0)
        if boost > 0 then tier = math.min(4, tier + boost) end
    end
    -- Достойный тарковский лут: ящики больше не бывают пустыми, 2–5 предметов (в ammo/med 2–3)!
    local baseCount
    if mode == "ammo" or mode == "med" then
        baseCount = math.random(3, 4)
    else
        baseCount = math.random(3, tier >= 3 and 6 or 5)
    end
    local count = math.Clamp(math.Round(baseCount * mult), 2, (mode == "med") and 5 or ((mode == "ammo") and 6 or 10))
    local buckets = { loot = {}, food = {}, med = {}, medInj = {}, ammo = {}, other = {} }
    local medBasicPool, medMidPool, medInjPool = {}, {}, {}
    local flatPool = {}
    local gearMaxPrice = (tier >= 4) and 4200 or (tier == 3 and 2400 or 1200)
    for id, d in pairs(E.Items) do
        local tierOk = (d.tier or 1) <= tier and not d.legacyAmmo
        if mode == "med" then
            if d.cat == "med" then
                if d.isInjector then
                    if (d.tier or 1) <= 3 or math.random() < 0.35 then
                        medInjPool[#medInjPool + 1] = id
                    end
                elseif (d.tier or 1) <= 2 and (d.price or 0) <= 850 then
                    medBasicPool[#medBasicPool + 1] = id
                else
                    medMidPool[#medMidPool + 1] = id
                end
            elseif d.cat == "food" and (d.tier or 1) <= 1 then
                medBasicPool[#medBasicPool + 1] = id
            end
        elseif mode == "ammo" then
            if d.cat == "ammo" and not d.legacyAmmo and not d.isSpeedloader then flatPool[#flatPool + 1] = id end
        elseif tierOk then
            if d.cat == "loot" then
                local reps = ((d.tier or 1) <= 2) and 2 or 1
                for _ = 1, reps do buckets.loot[#buckets.loot + 1] = id end
            elseif d.cat == "food" then
                buckets.food[#buckets.food + 1] = id
            elseif d.cat == "med" then
                if d.isInjector then
                    buckets.medInj[#buckets.medInj + 1] = id
                else
                    buckets.med[#buckets.med + 1] = id
                end
            elseif d.cat == "ammo" and not d.isSpeedloader then
                buckets.ammo[#buckets.ammo + 1] = id
            elseif d.cat ~= "weapon" and d.cat ~= "pouch" and d.cat ~= "case" then
                if (d.price or 0) <= gearMaxPrice then
                    buckets.other[#buckets.other + 1] = id
                end
            end
        end
    end
    -- Габаритный фильтр: в маленьком ящике не может лежать большой предмет
    -- (пропановый баллон 3x2 в коробке 2x2 — это то, на что жаловались).
    local sizeCap = (tier <= 1) and 4 or ((tier == 2) and 6 or 999)
    local function lootFits(def)
        if not def then return false end
        local a = (tonumber(def.w) or 1) * (tonumber(def.h) or 1)
        if a <= sizeCap then return true end
        -- крупное снаряжение (оружие/броня/рюкзаки/разгрузки) пропускаем всегда:
        -- именно оно и делает ящик ценным
        local cat = def.cat
        return cat == "weapon" or cat == "armor" or cat == "helmet" or cat == "rig"
            or cat == "backpack" or cat == "case"
    end
    local function addLoot(id, amt, extra)
        local d = E.GetDef(id)
        if not lootFits(d) then return false end
        G.AddItem(grid, G.NewItem(id, amt, extra))
        return true
    end

    local injectorsSpawned = 0
    local maxInjectorsInChest = 1
    for _ = 1, count do
        local id = nil
        if mode == "ammo" then
            if #flatPool > 0 then id = pickAmmoBoxWeighted(flatPool, ply, 0.55) end
        elseif mode == "med" then
            local r = math.random()
            local src
            if r < 0.07 and injectorsSpawned < maxInjectorsInChest and #medInjPool > 0 then
                src = medInjPool
                injectorsSpawned = injectorsSpawned + 1
            elseif r < 0.28 and #medMidPool > 0 then
                src = medMidPool
            else
                src = (#medBasicPool > 0) and medBasicPool or medMidPool
            end
            if src and #src > 0 then id = E.LootPick(src) end
        else
            local cat = pickWeightedCategory(LOOT_WEIGHTS_CHEST)
            if cat == "med" then
                local injChance = (tier >= 3) and 0.12 or 0.05
                if injectorsSpawned < maxInjectorsInChest and #buckets.medInj > 0 and math.random() < injChance then
                    id = E.LootPick(buckets.medInj)
                    injectorsSpawned = injectorsSpawned + 1
                elseif #buckets.med > 0 then
                    id = E.LootPick(buckets.med)
                end
            else
                local b = cat and buckets[cat] or nil
                if not b or #b == 0 then
                    for _, fallback in ipairs({ "loot", "food", "med", "ammo", "other" }) do
                        if #buckets[fallback] > 0 then b = buckets[fallback]; cat = fallback; break end
                    end
                end
                if b and #b > 0 then
                    id = (cat == "ammo") and pickAmmoBoxWeighted(b, ply, 0.65) or E.LootPick(b)
                end
            end
        end
        if id then
            local d = E.GetDef(id)
            local amt
            if d and d.cat == "ammo" then
                -- Щедрые пачки 45–85% от максимума
                local full = d.packAmt or 20
                amt = math.max(5, math.min(full, math.floor(full * (0.45 + math.random() * 0.40))))
            else
                amt = 1
            end
            addLoot(id, amt)
        end
    end
    -- ── СНАРЯЖЕНИЕ В ЯЩИКАХ (HUB-V5.9.21) ──
    -- Рюкзаки, разгрузки и броня выпадали очень редко (они тонули в общем пуле).
    -- Теперь отдельный ролл: в нормальных ящиках шанс ~30%, в элитных — 55%.
    if mode ~= "ammo" and mode ~= "med" then
        local gearChance = (tier >= 3 and 0.55) or (tier == 2 and 0.30) or 0.18
        if math.random() < math.min(0.75, gearChance * mult) then
            local gearPool = {}
            for id, gd in pairs(E.Items) do
                if gd and (gd.cat == "backpack" or gd.cat == "rig") and (gd.tier or 1) <= tier
                    and (gd.price or 0) <= gearMaxPrice * 1.8 then
                    gearPool[#gearPool + 1] = id
                end
            end
            local gid = E.LootPick(gearPool)
            if gid then addLoot(gid, 1) end
        end
    end
    -- ── ЦЕННЫЕ НАХОДКИ (HUB-V5.9.17) ──
    -- Раньше ящики почти всегда набивались дешёвым хламом: 37 из 56 предметов хабара
    -- стоят до $500, а тир 3-4 выпадал крайне редко. Теперь в элитных ящиках ценная
    -- вещь гарантирована, в остальных — с шансом. Это и есть «вау-момент» обыска.
    if mode ~= "ammo" and mode ~= "med" then
        local valPool3, valPool4 = {}, {}
        for id, d in pairs(E.Items) do
            if d and d.cat == "loot" then
                local t = d.tier or 1
                if t >= 4 then
                    valPool4[#valPool4 + 1] = id
                elseif t == 3 then
                    valPool3[#valPool3 + 1] = id
                end
            end
        end
        local valChance = (tier >= 4 and 1.0) or (tier == 3 and 0.55) or (tier == 2 and 0.22) or 0.10
        if math.random() < math.min(0.85, valChance * mult) then
            local src = ((tier >= 3) and #valPool4 > 0) and valPool4 or valPool3
            local vid = E.LootPick(src)
            if vid then addLoot(vid, 1) end
        end
    end
    -- Приоритетный дроп предмета по активным заданиям (включая tier 3-4, чтобы квесты реально выполнялись!)
    local qDrop = pickQuestLootDrop(ply, mode, tier)
    if qDrop then
        local qd = E.GetDef(qDrop)
        local qAmt = (qd and qd.cat == "ammo") and math.max(5, math.min(qd.packAmt or 20, math.floor((qd.packAmt or 20) * 0.6))) or 1
        addLoot(qDrop, qAmt)
    end
    -- Оружие в ящиках с заметно лучшим шансом и нормальным остатком патронов
    -- HUB-V5.9.9: оружие в ящиках реже (было 0.08/0.14/0.22/0.30) — хардкорная экономика
    local wepChance = ({ [1] = 0.05, [2] = 0.10, [3] = 0.16, [4] = 0.22 })[tier] or 0.10
    if mode ~= "med" and mode ~= "ammo" and math.random() < math.min(0.34, wepChance * mult) then
        local pickedId = pickWeightedChestWeapon(tier)
        local pDef = E.GetDef(pickedId)
        local cs = (pDef and pDef.clipSize) or 15
        local initAmmo = math.random(math.max(1, math.floor(cs * 0.25)), math.max(1, math.floor(cs * 0.75)))
        addLoot(pickedId, 1, pDef and not pDef.isGrenade and { clipAmmo = initAmmo } or nil)
        if pDef and pDef.cls and E.GetMagDef and E.GetMagDef(pDef.cls) and math.random() < 0.40 then
            addLoot(E.MakeMagItemId(pDef.cls), 1, { magAmmo = math.random(math.max(1, math.floor(cs * 0.3)), cs) })
        end
    end
    -- Редкий шанс найти Спидлоадер в средних и элитных ящиках
    if tier >= 2 and mode ~= "med" and mode ~= "ammo" and math.random() < math.min(0.06, 0.025 * mult) then
        addLoot("tool_speedloader", 1)
    end
    -- Обвесы ARC9 EFT / MW Base внутри не-мед/не-патронных ящиков
    local attChance = (tier >= 3) and 0.26 or 0.16
    if mode ~= "med" and mode ~= "ammo" and E.Atts and E.Atts.BuildLootPool and math.random() < math.min(0.40, attChance * mult) then
        local apool = E.Atts.BuildLootPool(tier)
        if #apool > 0 then
            addLoot(apool[math.random(#apool)], 1)
        end
    end
    return grid
end

function E.OpenChestContainer(ply, chest)
    if not IsValid(ply) or not IsValid(chest) then return end
    if not chest._zdfExtGrid then
        local mode = (chest.GetLootMode and chest:GetLootMode()) or chest.PresetLootMode or "mixed"
        local maxTier = (mode == "tier1" and 1) or ((mode == "tier3" or mode == "rare") and 4) or (mode == "tier2" and 3) or 2
        chest._zdfExtGrid = E.GenerateChestGrid(mode, maxTier, ply)
    end
    E.OpenContainer(ply, chest, "КОНТЕЙНЕР С ЛУТОМ", chest._zdfExtGrid)
    if E.Quests and E.Quests.OnChestOpened then E.Quests.OnChestOpened(ply, chest) end
end

-- Сундук из ZDL: E открывает НАШ инвентарь обыска (а не его собственное окно).
hook.Add("PlayerUse", "ZDF_Ext_OpenZdlChest", function(ply, ent)
    if not IsValid(ply) or not IsValid(ent) then return end
    if ent:GetClass() ~= "ent_zd_loot_chest" then return end
    local now = CurTime()
    if now < (ply._zdfChestUseAt or 0) then return end
    ply._zdfChestUseAt = now + 1.2
    if ply:GetPos():DistToSqr(ent:GetPos()) > 190 * 190 then return end
    E.OpenChestContainer(ply, ent)
end)

local walkableCache = { map = nil, origin = nil, pts = nil, wholeMap = false, maxDist = 0 }

local DOOR_CLASSES = {
    func_door = true,
    func_door_rotating = true,
    prop_door_rotating = true,
    func_breakable = true,
    func_breakable_surf = true,
}

local function floorFilter(e)
    return not (IsValid(e) and (e:IsPlayer() or e:IsNPC() or e:IsNextBot()))
end

-- При построении карты проходимости игнорируем двери и хрупкие браши, чтобы лут не запирало в стартовой комнате.
local function bfsWallFilter(e)
    if not IsValid(e) then return false end
    if e:IsPlayer() or e:IsNPC() or e:IsNextBot() then return false end
    if DOOR_CLASSES[e:GetClass()] then return false end
    return true
end

local function snapToPlayableFloor(pos)
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 72),
        endpos = pos - Vector(0, 0, 260),
        mask = MASK_PLAYERSOLID,
        filter = floorFilter,
    })
    if tr.Hit and not tr.StartSolid and not tr.HitSky and tr.HitNormal.z >= 0.65 then
        return tr.HitPos + Vector(0, 0, 2), tr
    end
    return nil, tr
end

local function isValidWalkSpot(pos)
    local floored, tr = snapToPlayableFloor(pos)
    if not floored then return nil end
    -- Отсекаем воду и невидимые стены (CONTENTS_PLAYERCLIP — главная причина спавнов за картой на L4D2!)
    local cLow = util.PointContents(floored + Vector(0, 0, 14))
    local cMid = util.PointContents(floored + Vector(0, 0, 44))
    if bit.band(cLow, CONTENTS_WATER) ~= 0 then return nil end
    if bit.band(cLow, CONTENTS_PLAYERCLIP) ~= 0 or bit.band(cMid, CONTENTS_PLAYERCLIP) ~= 0 then return nil end
    if tr.HitTexture and string.find(string.upper(tr.HitTexture), "SKYBOX", 1, true) then return nil end
    -- Компактный hull проверяет свободное место (не бракует точки рядом со стеной/мебелью!)
    local hull = util.TraceHull({
        start = floored + Vector(0, 0, 8),
        endpos = floored + Vector(0, 0, 58),
        mins = Vector(-12, -12, 0),
        maxs = Vector(12, 12, 4),
        mask = MASK_PLAYERSOLID_BRUSHONLY,
    })
    if hull.Hit or hull.StartSolid then return nil end
    return floored
end

local function getPlayableOrigin()
    local rawFallback = nil
    -- 1. Живой игрок, если уже на карте
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p:Alive() then
            if not rawFallback then rawFallback = p:GetPos() end
            local ok = isValidWalkSpot(p:GetPos())
            if ok then return ok end
        end
    end
    -- 2. Реальные точки спавна (включая L4D2 c4m1_milltown_a: info_survivor_position!)
    for _, cls in ipairs({
        "info_survivor_position", "info_player_coop", "info_player_start",
        "info_player_deathmatch", "info_player_terrorist", "info_player_counterterrorist",
    }) do
        for _, ent in ipairs(ents.FindByClass(cls)) do
            if IsValid(ent) then
                if not rawFallback then rawFallback = ent:GetPos() end
                local ok = isValidWalkSpot(ent:GetPos())
                if ok then return ok end
            end
        end
    end
    return rawFallback or Vector(0, 0, 0)
end

-- Строит облако проходимых точек от спавна игрока (не прыгает через PLAYERCLIP-стены!).
-- wholeMap = true: полный обход карты для спавна эвакуаций/ящиков/лута (без обрезки на ~320 точках у спавна).
local function buildWalkableCloud(origin, wholeMap)
    local curMap = game.GetMap()
    if walkableCache.map == curMap and walkableCache.pts and #walkableCache.pts >= 16 then
        if walkableCache.wholeMap then
            local maxR = (walkableCache.maxDist or 1200) + 400
            if not wholeMap or (walkableCache.origin and walkableCache.origin:DistToSqr(origin) < 900 * 900) then
                if wholeMap or (walkableCache.origin and walkableCache.origin:DistToSqr(origin) < maxR * maxR) then
                    return walkableCache.pts
                end
            end
        elseif not wholeMap and walkableCache.origin and walkableCache.origin:DistToSqr(origin) < 900 * 900 then
            return walkableCache.pts
        end
    end

    local maxR        = wholeMap and 16000 or 2800
    local maxR2       = maxR * maxR
    local cellXY      = wholeMap and 190 or 130
    local cellZ       = 110
    local navMaxVisit = wholeMap and 6000 or 700
    local navMaxPts   = wholeMap and 3000 or 280
    local bfsStep     = wholeMap and 280 or 140
    local bfsMaxNodes = wholeMap and 3000 or 750
    local bfsMaxPts   = wholeMap and 2800 or 280

    local startFloor = isValidWalkSpot(origin) or snapToPlayableFloor(origin) or origin
    local pts = {}
    local seen = {}
    local function addUnique(p)
        -- Учитываем Z, чтобы не схлопывать этажи зданий в одну точку!
        local key = string.format("%d:%d:%d", math.floor(p.x / cellXY), math.floor(p.y / cellXY), math.floor(p.z / cellZ))
        if seen[key] then return false end
        seen[key] = true
        pts[#pts + 1] = p
        return true
    end
    addUnique(startFloor)
    local nNav, nBfs, nFb = 0, 0, 0

    -- A) Если загружен navmesh — идём полным BFS от спавна игрока (отсекает изолированные зоны за картой!)
    if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
        local startArea = navmesh.GetNearestNavArea(startFloor, false, 1500, false, true)
        if startArea then
            local queue = { startArea }
            local visited = { [startArea:GetID()] = true }
            local qIdx = 1
            while qIdx <= #queue and qIdx <= navMaxVisit and #pts < navMaxPts do
                local area = queue[qIdx]; qIdx = qIdx + 1
                if area and not area:IsUnderwater() then
                    local c = area:GetCenter()
                    if c:DistToSqr(startFloor) <= maxR2 then
                        local ok = isValidWalkSpot(c)
                        if ok and addUnique(ok) then nNav = nNav + 1 end
                        -- На больших открытых nav-площадках добавляем дополнительные точки по углам
                        if wholeMap and #pts < navMaxPts and area.GetSizeX and area.GetSizeY then
                            local sx, sy = area:GetSizeX() or 0, area:GetSizeY() or 0
                            if sx > 600 or sy > 600 then
                                local hx, hy = math.min(sx * 0.35, 900), math.min(sy * 0.35, 900)
                                for _, off in ipairs({ Vector(hx, hy, 0), Vector(-hx, -hy, 0), Vector(hx, -hy, 0), Vector(-hx, hy, 0) }) do
                                    if #pts >= navMaxPts then break end
                                    local sp = isValidWalkSpot(c + off)
                                    if sp and sp:DistToSqr(startFloor) <= maxR2 and addUnique(sp) then
                                        nNav = nNav + 1
                                    end
                                end
                            end
                        end
                        for _, adj in ipairs(area:GetAdjacentAreas() or {}) do
                            if adj and not visited[adj:GetID()] and not adj:IsUnderwater() then
                                local nc = adj:GetCenter()
                                if math.abs(nc.z - c.z) <= 240 then
                                    local blocked = false
                                    if nc:DistToSqr(c) <= 900 * 900 then
                                        -- TraceLine на +52 не застревает на перилах/бордюрах и пропускает двери, но ловит PLAYERCLIP и стены!
                                        local wtr = util.TraceLine({
                                            start = c + Vector(0, 0, 52),
                                            endpos = nc + Vector(0, 0, 52),
                                            mask = MASK_PLAYERSOLID_BRUSHONLY,
                                            filter = bfsWallFilter,
                                        })
                                        if wtr.Hit then blocked = true end
                                    end
                                    if not blocked then
                                        visited[adj:GetID()] = true
                                        queue[#queue + 1] = adj
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- B) Если navmesh нет или он дал мало точек (разорван дверями/лестницами) — 8-направленный BFS TraceHull по всей карте
    local minNeed = wholeMap and 80 or 28
    if #pts < minNeed then
        local dirs = {
            Vector(1, 0, 0), Vector(-1, 0, 0), Vector(0, 1, 0), Vector(0, -1, 0),
            Vector(0.707, 0.707, 0), Vector(-0.707, 0.707, 0), Vector(0.707, -0.707, 0), Vector(-0.707, -0.707, 0),
        }
        local bfsVisited = {}
        local function bfsKey(p)
            return string.format("%d:%d:%d", math.floor(p.x / cellXY), math.floor(p.y / cellXY), math.floor(p.z / cellZ))
        end
        bfsVisited[bfsKey(startFloor)] = true
        local q = { startFloor }
        local qi = 1
        while qi <= #q and #pts < bfsMaxPts and qi <= bfsMaxNodes do
            local cur = q[qi]; qi = qi + 1
            local offset = math.random(0, 7)
            for k = 0, 7 do
                local d = dirs[((k + offset) % 8) + 1]
                local hStart = cur + Vector(0, 0, 48)
                local hEnd = hStart + d * bfsStep
                -- Быстрый скип, если целевая ячейка уже посещена
                if not bfsVisited[bfsKey(hEnd - Vector(0, 0, 46))] then
                    local tr = util.TraceHull({
                        start = hStart,
                        endpos = hEnd,
                        mins = Vector(-10, -10, -8),
                        maxs = Vector(10, 10, 20),
                        mask = MASK_PLAYERSOLID_BRUSHONLY,
                        filter = bfsWallFilter,
                    })
                    local reach = nil
                    if not tr.StartSolid then
                        if not tr.Hit then
                            reach = tr.HitPos - Vector(0, 0, 46)
                        elseif tr.Fraction >= 0.22 then
                            reach = tr.HitPos - d * 20 - Vector(0, 0, 46)
                        end
                    end
                    if reach and reach:DistToSqr(startFloor) <= maxR2 then
                        local down = util.TraceLine({
                            start = reach + Vector(0, 0, 72),
                            endpos = reach - Vector(0, 0, 200),
                            mask = MASK_PLAYERSOLID,
                            filter = floorFilter,
                        })
                        if down.Hit and not down.StartSolid and not down.HitSky and down.HitNormal.z >= 0.65 then
                            local dz = down.HitPos.z - cur.z
                            if dz >= -200 and dz <= 96 then
                                local ok = isValidWalkSpot(down.HitPos + Vector(0, 0, 2))
                                if ok then
                                    local bk = bfsKey(ok)
                                    if not bfsVisited[bk] then
                                        bfsVisited[bk] = true
                                        q[#q + 1] = ok
                                        if addUnique(ok) then nBfs = nBfs + 1 end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- C) Страховочный радиальный прогон, если старт оказался в тесном/запертом боксе — никогда не оставляем карту пустой!
    if #pts < 20 then
        local fbMax = wholeMap and 6500 or 2400
        for _ = 1, (wholeMap and 320 or 140) do
            local ang = math.rad(math.random(0, 359))
            local dist = math.random(250, fbMax)
            local probe = startFloor + Vector(math.cos(ang) * dist, math.sin(ang) * dist, 180)
            local ok = isValidWalkSpot(probe)
            if ok and addUnique(ok) then nFb = nFb + 1 end
            if #pts >= (wholeMap and 140 or 80) then break end
        end
    end

    local maxDist = 0
    for i = 1, #pts do
        local d = pts[i]:Distance(startFloor)
        if d > maxDist then maxDist = d end
    end

    walkableCache.map = curMap
    walkableCache.origin = startFloor
    walkableCache.pts = pts
    walkableCache.wholeMap = wholeMap and true or false
    walkableCache.maxDist = maxDist
    E.Dbg(string.format("[GTarkov] Облако=%d точек (nav=%d, bfs=%d, fb=%d | максДист=%.0f | режим=%s | карта=%s | старт=%.0f,%.0f,%.0f)",
        #pts, nNav, nBfs, nFb, maxDist, wholeMap and "ВСЯ КАРТА" or "ЛОКАЛЬНО", curMap, startFloor.x, startFloor.y, startFloor.z))
    return pts
end

local function findSafeGroundAround(origin, minDist, maxDist)
    local cloud = buildWalkableCloud(origin)
    if not cloud or #cloud == 0 then return nil end
    local min2, max2 = minDist * minDist, maxDist * maxDist
    local matches = {}
    for i = 1, #cloud do
        local p = cloud[i]
        local d2 = p:DistToSqr(origin)
        if d2 >= min2 and d2 <= max2 then
            matches[#matches + 1] = p
        end
    end
    if #matches == 0 then return nil end
    return matches[math.random(#matches)]
end

local function findFarGround(origin, minDist, maxDist, avoidList, avoidDist, tries)
    avoidList = avoidList or {}
    local avoidSqr = (avoidDist or 0) * (avoidDist or 0)
    for _ = 1, (tries or 18) do
        local pos = findSafeGroundAround(origin, minDist, maxDist)
        if pos then
            local ok = true
            if avoidSqr > 0 then
                for _, ap in ipairs(avoidList) do
                    if pos:DistToSqr(ap) < avoidSqr then ok = false; break end
                end
            end
            if ok then return pos end
        end
    end
    return nil
end

local function spawnSavedPoints()
    local inBunker = E.IsBunkerMap()
    SetGlobalBool("ZDF_InBunkerMap", inBunker)
    E.Dbg(string.format("[GTarkov] Карта=%s | Бункер=%s | Режим=%s",
        tostring(game.GetMap()), tostring(E.GetBunkerMap()), inBunker and "БУНКЕР" or "ВЫЛАЗКА"))

    if inBunker then
        -- Гарантируем мирный бункер без случайных точек эвакуации / рейд-зомби
        for _, ex in ipairs(ents.FindByClass("ent_zdf_extract")) do ex:Remove() end
        for _, n in ipairs(ents.FindByClass("npc_*")) do
            if IsValid(n) and n:GetNWBool("ZDF_RaidNPC", false) then n:Remove() end
        end
        local bPts = E.LoadMapPoints("bunkers")
        for _, pt in ipairs(bPts) do
            local t = ents.Create("ent_zdf_bunker_terminal")
            if IsValid(t) then
                t:SetPos(Vector(pt.x or 0, pt.y or 0, pt.z or 0))
                t:SetAngles(Angle(0, pt.yaw or 0, 0))
                t:Spawn(); t:Activate()
            end
        end
        local trPts = E.LoadMapPoints("traders")
        for _, pt in ipairs(trPts) do
            local t = ents.Create("ent_zdf_trader")
            if IsValid(t) then
                t:SetPos(Vector(pt.x or 0, pt.y or 0, pt.z or 0))
                t:SetAngles(Angle(0, pt.yaw or 0, 0))
                t:Spawn(); t:Activate()
            end
        end
        -- Если админ ещё не расставил терминал/торговца на карте-бункере — ставим рядом со стартом
        if #bPts == 0 or #trPts == 0 then
            local sp = ents.FindByClass("info_player_start")[1]
            local base = IsValid(sp) and sp:GetPos() or Vector(0, 0, 0)
            if #bPts == 0 then
                local pos = findSafeGroundAround(base, 80, 220) or (base + Vector(120, 0, 10))
                local t = ents.Create("ent_zdf_bunker_terminal")
                if IsValid(t) then t:SetPos(pos); t:SetAngles(Angle(0, (base - pos):Angle().y, 0)); t:Spawn(); t:Activate() end
            end
            if #trPts == 0 then
                local pos = findSafeGroundAround(base, 110, 260) or (base + Vector(0, 140, 10))
                local t = ents.Create("ent_zdf_trader")
                if IsValid(t) then t:SetPos(pos); t:SetAngles(Angle(0, (base - pos):Angle().y, 0)); t:Spawn(); t:Activate() end
            end
        end
        SetGlobalFloat("ZDF_RaidEnd", 0)
        SetGlobalFloat("ZDF_RaidDuration", 0)
    else
        local base = getPlayableOrigin()
        walkableCache.pts = nil
        walkableCache.wholeMap = false
        local cloud = buildWalkableCloud(base, true)
        local maxCloudDist = walkableCache.maxDist or 0
        if maxCloudDist < 400 and cloud then
            for i = 1, #cloud do
                local d = cloud[i]:Distance(base)
                if d > maxCloudDist then maxCloudDist = d end
            end
        end
        local span = math.max(maxCloudDist, 1400)
        local extractPositions = {}

        local exPts = E.LoadMapPoints("extracts")
        for i, pt in ipairs(exPts) do
            local ex = ents.Create("ent_zdf_extract")
            if IsValid(ex) then
                local ep = Vector(pt.x or 0, pt.y or 0, pt.z or 0)
                ex:SetPos(ep)
                ex:SetNWString("ZDF_ExtractName", pt.name or ("ВЫХОД " .. i))
                ex:Spawn(); ex:Activate()
                extractPositions[#extractPositions + 1] = ep
            end
        end
        if #exPts == 0 and E.CV.autoExtracts:GetBool() then
            local exSep = math.Clamp(span * 0.22, 650, 2200)
            local made = 0
            for i = 1, 3 do
                local pos = findFarGround(base, math.max(900, span * 0.55), span + 50, extractPositions, exSep, 36)
                    or findFarGround(base, 650, span + 50, extractPositions, 500, 28)
                    or findFarGround(base, 350, span + 50, extractPositions, 300, 20)
                if pos then
                    made = made + 1
                    local ex = ents.Create("ent_zdf_extract")
                    if IsValid(ex) then
                        ex:SetPos(pos)
                        ex:SetNWString("ZDF_ExtractName", "ТОЧКА ЭВАКУАЦИИ " .. made)
                        ex:Spawn(); ex:Activate()
                        extractPositions[#extractPositions + 1] = pos
                    end
                end
            end
        end
        local dur = E.CV.raidTimer:GetInt()
        raidEndAt = dur > 0 and (CurTime() + dur) or 0
        raidWarned = {}
        SetGlobalFloat("ZDF_RaidEnd", raidEndAt)
        SetGlobalFloat("ZDF_RaidDuration", dur > 0 and dur or 0)

        -- Автоспавн лута по всей карте вылазки (распределяем по 3 кольцам: ближняя / средняя / дальняя зона!)
        local mult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0)
        local chestPositions = {}
        local itemPositions = {}
        local maxChestDist, maxItemDist = 0, 0
        local rMid = math.max(600, span * 0.38)
        local rFar = math.max(rMid + 300, span * 0.70)
        -- Больше спавнов именно в средней и дальней зоне карты!
        local rings = {
            { rMid, rFar },        -- среднее кольцо
            { rFar, span + 50 },   -- дальнее кольцо
            { rFar, span + 50 },   -- дальнее кольцо (повышенная плотность)
            { rMid, rFar },        -- среднее кольцо
            { 350,  rMid },        -- ближняя зона
        }

        local function farFromExtracts(pos, minDist)
            local s = minDist * minDist
            for _, ep in ipairs(extractPositions) do
                if pos:DistToSqr(ep) < s then return false end
            end
            return true
        end

        local function pickInBand(lo, hi, usedList, minSep, exClear)
            for _ = 1, 36 do
                local cand = findFarGround(base, lo, hi, usedList, minSep, 1)
                if cand and farFromExtracts(cand, exClear) then return cand end
            end
            return nil
        end

        -- 1. Ящики с лутом — плотно по всем зонам карты.
        -- ZDL (ent_zd_loot_chest) есть — используем его; нет — свой ent_zdf_loot_crate,
        -- чтобы ящики не пропадали из-за отсутствия стороннего аддона.
        local chestClass = scripted_ents.GetStored("ent_zd_loot_chest") and "ent_zd_loot_chest" or "ent_zdf_loot_crate"
        local existingChests = #ents.FindByClass("ent_zd_loot_chest") + #ents.FindByClass("ent_zdf_loot_crate")
        if scripted_ents.GetStored(chestClass) then
            local modes = { "mixed", "tier2", "tier1", "ammo", "med", "tier2", "mixed", "tier3" }
            local extraChests = math.Clamp(math.floor(span / 700), 0, 40)
            -- Плотность: было 14 + 1.4*extra (8..62). Стало заметно гуще.
            local targetChests = math.Clamp(math.Round((26 + extraChests * 2.4) * mult), 14, 96)
            targetChests = math.max(0, targetChests - existingChests)
            for i = 1, targetChests do
                local band = rings[((i - 1) % #rings) + 1]
                local pos = pickInBand(band[1], band[2], chestPositions, 280, 480)
                    or pickInBand(350, span + 50, chestPositions, 220, 420)
                if pos then
                    local ch = ents.Create(chestClass)
                    if IsValid(ch) then
                        local dist = pos:Distance(base)
                        if dist > maxChestDist then maxChestDist = dist end
                        local tier3Chance = (dist >= rFar) and 0.28 or ((dist >= rMid) and 0.16 or 0.08)
                        ch.PresetLootMode = (math.random() < tier3Chance) and "tier3" or modes[(i - 1) % #modes + 1]
                        ch:SetPos(pos)
                        ch:SetAngles(Angle(0, math.random(0, 359), 0))
                        ch:Spawn(); ch:Activate()
                        chestPositions[#chestPositions + 1] = pos
                    end
                end
            end
        end

        -- 2. Наземный лут — весь пул скрапа + еда/медицина/патроны, плотно по всей карте!
        local existingWorld = #ents.FindByClass("ent_zdf_world_item")
        if existingWorld < 4 then
            local floorBuckets = {
                loot = buildDynamicLootPool(4),
                food = { "food_bread", "food_chips", "food_water", "food_juice", "food_cola", "food_sausage", "food_tushonka", "food_sngr_can", "food_iskra", "food_energy", "food_choco" },
                med  = { "med_bandage", "med_bandage_army", "med_esmarch", "med_immob", "med_ai2", "med_analgin", "med_orange", "med_ifak" },
                ammo = { "ammo_9x19", "ammo_9x18", "ammo_9x21", "ammo_762x25", "ammo_45acp", "ammo_545x39", "ammo_556x45", "ammo_58x42", "ammo_300blk", "ammo_366tkm", "ammo_762x39", "ammo_762x51", "ammo_308me", "ammo_762x54r", "ammo_93x64", "ammo_68x51", "ammo_127x55", "ammo_12x70", "ammo_20x70", "ammo_23x75", "ammo_357", "ammo_40x46" },
                other = (function()
                    local list = {}
                    for id, gd in pairs(E.Items) do
                        if gd and (gd.cat == "backpack" or gd.cat == "rig" or gd.cat == "armor")
                            and (gd.tier or 1) <= 2 and (gd.price or 0) <= 2600 then
                            list[#list + 1] = id
                        end
                    end
                    if #list == 0 then list = { "bp_duffle", "bp_daypack", "rig_scout" } end
                    return list
                end)(),
            }
            local qWorldNeeds = getActiveQuestNeededItems(nil, nil)
            local extraItems = math.Clamp(math.floor(span / 550), 0, 40)
            local targetItems = math.Clamp(math.Round((24 + extraItems * 1.4) * mult), 12, 110)
            local qWorldBudget = math.min(4, #qWorldNeeds * 2)
            for i = 1, targetItems do
                local band = rings[((i - 1) % #rings) + 1]
                local pos = pickInBand(math.max(360, band[1]), band[2], itemPositions, 150, 380)
                    or pickInBand(360, span + 50, itemPositions, 130, 340)
                if pos then
                    local dist = pos:Distance(base)
                    if dist > maxItemDist then maxItemDist = dist end
                    local id
                    if qWorldBudget > 0 and #qWorldNeeds > 0 and math.random() < 0.22 then
                        id = qWorldNeeds[math.random(#qWorldNeeds)].id
                        qWorldBudget = qWorldBudget - 1
                    else
                        local cat = pickWeightedCategory(LOOT_WEIGHTS_DEFAULT)
                        local pool = floorBuckets[cat] or floorBuckets.loot
                        id = (cat == "ammo") and pickAmmoBoxWeighted(pool, nil, 0.60) or E.LootPick(pool)
                    end
                    local d = E.GetDef(id)
                    local amt
                    if d and d.cat == "ammo" then
                        local full = d.packAmt or 20
                        amt = math.max(5, math.min(full, math.floor(full * (0.45 + math.random() * 0.40))))
                    else
                        amt = 1
                    end
                    local it = G.NewItem(id, amt)
                    if it then
                        E.SpawnWorldItem(pos + Vector(0, 0, 10), Vector(0, 0, 0), it)
                        itemPositions[#itemPositions + 1] = pos
                    end
                end
            end
        end
        if E.Quests and E.Quests.SetWalkableCloud then E.Quests.SetWalkableCloud(cloud, base, span, extractPositions) end
        E.Dbg(string.format("[GTarkov] Заспавнено: выходы=%d, ящики=%d (до %.0f), лут=%d (до %.0f), облако=%d (макс %.0f)",
            #extractPositions, #ents.FindByClass("ent_zd_loot_chest"), maxChestDist, #ents.FindByClass("ent_zdf_world_item"), maxItemDist, cloud and #cloud or 0, maxCloudDist))
    end
end

local function isRaidHostileEnt(n)
    if not IsValid(n) or n:IsPlayer() then return false end
    if n:GetNWBool("ZDF_RaidNPC", false) then return true end
    if n:IsNPC() or n:IsNextBot() then
        local cls = string.lower(n:GetClass() or "")
        if string.find(cls, "zombie", 1, true)
            or string.find(cls, "headcrab", 1, true)
            or string.find(cls, "antlion", 1, true)
            or string.find(cls, "zombine", 1, true)
            or string.find(cls, "vj_", 1, true)
            or string.find(cls, "zdf_", 1, true) then
            return true
        end
    end
    return false
end

local function cleanupRaidZombies()
    local removed = 0
    for _, n in ipairs(ents.GetAll()) do
        if isRaidHostileEnt(n) then
            n:Remove()
            removed = removed + 1
        end
    end
    if removed > 0 then
        E.Dbg(string.format("[GTarkov] Очищено зомби/NPC после эвакуации: %d", removed))
    end
    return removed
end

E.CleanupRaidZombies = cleanupRaidZombies

function E.ResetRaidTimer(dur)
    dur = math.max(0, math.floor(tonumber(dur) or 0))
    raidEndAt = (dur > 0) and (CurTime() + dur) or 0
    raidWarned = {}
    SetGlobalFloat("ZDF_RaidEnd", raidEndAt)
    SetGlobalFloat("ZDF_RaidDuration", dur)
end

local function returnAllToBunker(reason, instant)
    if raidReturning and not instant then return end
    local bMap = E.NormalizeMapName(E.GetBunkerMap())
    if not bMap or bMap == "" then bMap = "gm_construct" end
    if not file.Exists("maps/" .. bMap .. ".bsp", "GAME") then
        for _, p in ipairs(player.GetAll()) do
            E.Notify(p, "Карта-бункер не найдена: " .. tostring(bMap), "err")
        end
        return
    end
    local alreadyWaiting = raidReturning
    raidReturning = true
    if timer.Exists("ZDF_Ext_ReturnBunkerTimer") then
        timer.Remove("ZDF_Ext_ReturnBunkerTimer")
    end
    for _, p in ipairs(player.GetAll()) do
        if not alreadyWaiting or instant then
            E.Notify(p, (reason or "Возврат в бункер...") .. " (" .. bMap .. ")")
        end
        if p._zdfExtracted or E.IsBunkerMap() then E.SaveProfile(p) end
    end
    -- Сразу чистим зомби и квестовые метки, если эвакуация/возврат запущены
    cleanupRaidZombies()
    if E.Quests and E.Quests.ClearAllSpots then E.Quests.ClearAllSpots() end
    local delay = instant and 0.4 or 15.5
    timer.Create("ZDF_Ext_ReturnBunkerTimer", delay, 1, function()
        cleanupRaidZombies()
        if E.IsMenuHubEnabled() then
            raidReturning = false
            raidNeedsRespawn = true
            raidEndAt = 0
            raidWarned = {}
            SetGlobalFloat("ZDF_RaidEnd", 0)
            SetGlobalFloat("ZDF_RaidDuration", 0)
            cleanupRaidLoot(true)
            for _, p in ipairs(player.GetAll()) do
                if IsValid(p) then E.EnterMenuHub(p) end
            end
            return
        end
        game.ConsoleCommand("changelevel " .. bMap .. "\n")
    end)
end

-- Ручное переключение цели наблюдения (ЛКМ у погибшего)
util.AddNetworkString("ZDF_Ext_SpectateNext")
net.Receive("ZDF_Ext_SpectateNext", function(_, ply)
    if not IsValid(ply) or not ply._zdfSpectating then return end
    local mates = (E.LivingMates and E.LivingMates(ply)) or {}
    if #mates == 0 then return end
    local cur = ply:GetObserverTarget()
    local idx = 1
    for i, m in ipairs(mates) do
        if m == cur then idx = (i % #mates) + 1 break end
    end
    ply:Spectate(OBS_MODE_CHASE)
    ply:SpectateEntity(mates[idx])
    if E.Notify then E.Notify(ply, "Наблюдение: " .. mates[idx]:Nick()) end
end)

concommand.Add("zdf_spectate_next", function(ply)
    if not IsValid(ply) then return end
    net.Start("ZDF_Ext_SpectateNext")
    net.Send(ply)
end)

-- Наблюдение: если цель умерла/ушла — переключаемся на другого живого товарища
timer.Create("ZDF_Ext_DeathSpectate", 1.0, 0, function()
    if E.IsBunkerMap() then return end
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p._zdfSpectating then
            local mates = (E.LivingMates and E.LivingMates(p)) or {}
            if #mates == 0 then
                if E.FinishSpectating then E.FinishSpectating(p) end
            else
                local tgt = p:GetObserverTarget()
                local okTarget = IsValid(tgt) and tgt:IsPlayer() and tgt:Alive() and tgt._zdfInHub == false and not tgt._zdfExtracted
                if not okTarget then
                    p:Spectate(OBS_MODE_CHASE)
                    p:SpectateEntity(mates[math.random(#mates)])
                end
            end
        end
    end
end)

local function checkRaidFinish()
    if E.IsBunkerMap() or raidReturning then return end
    local humans = player.GetHumans()
    if #humans == 0 then return end
    local active = 0
    local deployed = 0
    for _, p in ipairs(humans) do
        if p._zdfInHub == false then
            deployed = deployed + 1
            if p:Alive() and not p._zdfExtracted then active = active + 1 end
        end
    end
    if deployed == 0 then return end
    if active == 0 then
        for _, p in ipairs(humans) do
            if IsValid(p) and p._zdfSpectating and E.FinishSpectating then E.FinishSpectating(p) end
        end
        cleanupRaidZombies()
        if E.CV.autoReturn:GetBool() then
            returnAllToBunker("Вылазка завершена. Возвращаемся в бункер!")
        end
    end
end

-- КООП: живые товарищи, которые ещё в рейде (за ними можно наблюдать)
local function livingMatesImpl(ply)
    local out = {}
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p ~= ply and p:Alive() and p._zdfInHub == false and not p._zdfExtracted then
            out[#out + 1] = p
        end
    end
    return out
end

-- Переводим погибшего в наблюдатели за живым товарищем (в меню он попадёт только
-- когда вылазка закончится для всех)
local function enterDeathSpectateImpl(ply)
    if not IsValid(ply) then return false end
    local mates = livingMatesImpl(ply)
    if #mates == 0 then return false end
    ply._zdfSpectating = true
    local tgt = mates[math.random(#mates)]
    ply:Spectate(OBS_MODE_CHASE)
    ply:SpectateEntity(tgt)
    ply:SetMoveType(MOVETYPE_NONE)
    ply:Freeze(false)
    if E.Notify then
        E.Notify(ply, "Вы погибли. Наблюдаете за товарищем — экран результата будет в конце вылазки.", "err")
    end
    if E.PlayUISound then E.PlayUISound("ui_click", ply) end
    return true
end

local function finishSpectatingImpl(ply)
    if not IsValid(ply) or not ply._zdfSpectating then return end
    ply._zdfSpectating = false
    local info = ply._zdfDeathInfo or {}
    sendRaidResult(ply, "kia", info)
end

E.LivingMates = livingMatesImpl
E.EnterDeathSpectate = enterDeathSpectateImpl
E.FinishSpectating = finishSpectatingImpl

local function applyDeathRules(ply)
    local prof = E.GetProfile(ply)
    if not prof or E.IsBunkerMap() or ply._zdfExtracted then return end
    local status = ply._zdfMIA and "mia" or "kia"
    local lostVal = 0
    local function addLost(it)
        if not it or not it.id then return end
        local d = E.GetDef and E.GetDef(it.id)
        if not d then return end
        local v = (E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))
        lostVal = lostVal + math.max(0, math.floor(tonumber(v) or 0))
    end
    local dropped = {}
    -- ЖЁСТКИЙ ХАРДКОР: при смерти НАВСЕГДА теряется вся экипировка, карманы, разгрузка, рюкзак и патроны.
    -- Сохраняются ТОЛЬКО защищённый подсумок ("pouch"), его содержимое и схрон в бункере!
    for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "eyewear", "armband", "nvg", "armor", "rig", "backpack" }) do
        if prof.equip and prof.equip[slotId] then
            dropped[#dropped + 1] = prof.equip[slotId]
            addLost(prof.equip[slotId])
            prof.equip[slotId] = nil
        end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do dropped[#dropped + 1] = it; addLost(it) end
            g.items = {}
        end
    end
    prof.ammo = {}
    G.SyncContainerSizes(prof)
    local pouchSaved = (prof.pouch and prof.pouch.items and #prof.pouch.items > 0) and " Подсумок сохранён!" or ""
    E.Notify(ply, "Вы погибли! Вся экипировка потеряна навсегда. Схрон и подсумок целы." .. pouchSaved, "err")
    if E.CV.dropOnDeath:GetBool() and #dropped > 0 then
        local okBag, errBag = pcall(E.SpawnLootBag, ply:GetPos(), "Сумка " .. ply:Nick(), dropped)
        if not okBag then ErrorNoHalt("[GTarkov] SpawnLootBag err: " .. tostring(errBag) .. "\n") end
    end
    local okSave, errSave = pcall(E.SaveProfile, ply)
    if not okSave then ErrorNoHalt("[GTarkov] SaveProfile err: " .. tostring(errSave) .. "\n") end
    local info = { lostVal = lostVal, returnIn = 15, topItems = collectTopItems(dropped, 6), status = status }
    ply._zdfDeathInfo = info
    -- КООП: пока товарищи живы — остаёмся наблюдателями, а не летим в меню
    if enterDeathSpectateImpl(ply) then return end
    sendRaidResult(ply, status, info)
end

local RAID_CFG_FILE = "zdf_extract/raid_settings.json"

local function readSavedRaidCfg()
    if not file.Exists(RAID_CFG_FILE, "DATA") then return { cv = {}, th = {} } end
    local tbl = util.JSONToTable(file.Read(RAID_CFG_FILE, "DATA") or "{}")
    if not istable(tbl) then return { cv = {}, th = {} } end
    tbl.cv = istable(tbl.cv) and tbl.cv or {}
    tbl.th = istable(tbl.th) and tbl.th or {}
    return tbl
end

local function applyCvarValue(cv, rawVal)
    if not cv then return nil end
    local s = tostring(rawVal or "")
    local mn, mx = cv:GetMin(), cv:GetMax()
    if mn ~= nil or mx ~= nil then
        local num = tonumber(s)
        if num then
            if mn ~= nil and num < mn then num = mn end
            if mx ~= nil and num > mx then num = mx end
            if math.floor(num) == num then
                s = tostring(math.floor(num))
            else
                s = string.format("%.2f", num):gsub("0+$", ""):gsub("%.$", "")
            end
        end
    end
    cv:SetString(s)
    return s
end

function E.SaveRaidSetting(section, key, val)
    file.CreateDir("zdf_extract")
    local tbl = readSavedRaidCfg()
    if section == "th" then
        tbl.th[tostring(key)] = tostring(val)
    else
        tbl.cv[tostring(key)] = tostring(val)
    end
    file.Write(RAID_CFG_FILE, util.TableToJSON(tbl, true) or "{}")
end

function E.LoadRaidSettings()
    -- Правила хардкора зафиксированы; старые переопределения рейда/медицины из JSON игнорируются.
    if E.CV and E.CV.deathMode then E.CV.deathMode:SetInt(2) end
    if E.TM and E.TM.SyncTHConVars then E.TM.SyncTHConVars() end
end

hook.Add("InitPostEntity", "ZDF_Ext_MapInit", function()
    E.LoadRaidSettings()
    SetGlobalBool("ZDF_InBunkerMap", E.IsBunkerMap())
    timer.Simple(0.3, function()
        E.LoadRaidSettings()
        if E.IsMenuHubEnabled() and not E.IsBunkerMap() then
            raidEndAt = 0
            SetGlobalFloat("ZDF_RaidEnd", 0)
            SetGlobalFloat("ZDF_RaidDuration", 0)
        end
    end)
    timer.Simple(0.8, function()
        if E.IsMenuHubEnabled() and not E.IsBunkerMap() then
            local anyOut = false
            for _, p in ipairs(player.GetHumans()) do
                if IsValid(p) and p._zdfInHub == false then anyOut = true; break end
            end
            if not anyOut then
                raidEndAt = 0
                SetGlobalFloat("ZDF_RaidEnd", 0)
                SetGlobalFloat("ZDF_RaidDuration", 0)
                return
            end
        end
        spawnSavedPoints()
    end)
end)

hook.Add("PostCleanupMap", "ZDF_Ext_MapCleanup", function()
    walkableCache.pts = nil
    timer.Simple(0.5, function()
        if E.IsMenuHubEnabled() and not E.IsBunkerMap() then
            local anyOut = false
            for _, p in ipairs(player.GetHumans()) do
                if IsValid(p) and p._zdfInHub == false then anyOut = true; break end
            end
            if not anyOut then return end
        end
        spawnSavedPoints()
    end)
end)

-- ── Бесшовное меню «Мини-Тарков» прямо на карте (без changelevel!) ──
local function pickRaidDeployPos(ply)
    -- Сначала пробуем точки из walkableCache (вычисленные от спавна), иначе info_player_start
    if walkableCache.pts and #walkableCache.pts >= 8 then
        local extracts = ents.FindByClass("ent_zdf_extract")
        for _ = 1, 20 do
            local p = walkableCache.pts[math.random(#walkableCache.pts)]
            local far = true
            for _, ex in ipairs(extracts) do
                if IsValid(ex) and ex:GetPos():DistToSqr(p) < 650 * 650 then far = false; break end
            end
            if far then return p + Vector(0, 0, 12) end
        end
        return walkableCache.pts[math.random(#walkableCache.pts)] + Vector(0, 0, 12)
    end
    local starts = ents.FindByClass("info_player_start")
    if #starts > 0 then
        return starts[math.random(#starts)]:GetPos() + Vector(0, 0, 10)
    end
    return IsValid(ply) and ply:GetPos() or Vector(0, 0, 32)
end

-- Предупреждение о низком здоровье на сервере (тост + звук). После смерти в рейде HP
-- сбрасывается к 35% и не восстанавливается — игрок должен это видеть, а не угадывать.
local function warnLowHealth(ply, where)
    if not IsValid(ply) or not ply:Alive() then return end
    local hp = math.max(0, ply:Health())
    local maxHp = math.max(1, ply:GetMaxHealth())
    local frac = hp / maxHp
    if frac >= 0.60 then return end
    local now = CurTime()
    if ply._zdfLowHpWarnAt and (now - ply._zdfLowHpWarnAt) < 8 then return end
    ply._zdfLowHpWarnAt = now
    if E.Notify then
        E.Notify(ply, string.format("ЗДОРОВЬЕ %d / %d (%d%%)%s — подлечись, иначе первый же удар зомби станет последним!",
            math.Round(hp), math.Round(maxHp), math.Round(frac * 100), where or ""), "err")
    end
    ply:EmitSound("ui/buttonclickrelease.wav", 62, 100, 0.5)
end

function E.EnterMenuHub(ply)
    if not IsValid(ply) then return end
    local prof = E.GetProfile(ply) or E.LoadProfile(ply)
    local wasInRaid = (ply._zdfInHub == false)
    local wasDead = (not ply:Alive()) or ply._zdfDiedInRaid
    -- Если игрок возвращается из рейда живым — останавливаем кровотечения и запоминаем ТОЧНОЕ HP, конечности, раны, еду и воду!
    if wasInRaid and ply:Alive() and not ply._zdfDiedInRaid and prof and E.TM then
        if E.TM.ClearBleeds then pcall(E.TM.ClearBleeds, ply, prof) end
        if E.TM.CaptureHealthState then pcall(E.TM.CaptureHealthState, ply, prof) end
    end
    playerExtract[ply] = nil
    ply:SetNWFloat("ZDF_ExtProgress", 0)
    ply._zdfExtracted = false
    ply._zdfMIA = false
    ply._zdfInHub = true
    if prof then prof._zdfInHub = true end
    ply:SetNWBool("ZDF_InHub", true)
    if not ply:Alive() then
        ply:Spawn()
    else
        ply:UnSpectate()
    end
    if TarkovSupplies and TarkovSupplies.CancelMedUse and ply.TSU_Using then
        pcall(TarkovSupplies.CancelMedUse, ply)
        ply.TSU_Using = nil
        ply:SetNW2Float("ti_use_end", 0)
        ply:SetNW2Int("ti_use_uid", 0)
        ply:SetNW2String("ti_use_name", "")
        ply:SetNW2Bool("ti_use_freeze", false)
        ply:SetNW2Float("tsu_heal_rate", 0)
    end
    ply:StripWeapons()
    ply:Freeze(true)
    ply:SetMoveType(MOVETYPE_NOCLIP)
    ply:SetNoDraw(true)
    ply:SetNotSolid(true)
    ply:AddFlags(FL_NOTARGET)
    ply:GodEnable()
    ply._zdfBunkerGodSet = true
    -- НЕ восстанавливаем HP в максимум: переносим состояние из рейда (или 35% после гибели, если не режим без потерь).
    if wasDead and prof and E.TM and E.TM.SetPostDeathHealth then
        pcall(E.TM.SetPostDeathHealth, ply, prof, E.GetDeathMode() == 0)
        ply._zdfDiedInRaid = false
    elseif prof and E.TM and E.TM.ApplyHealthState then
        pcall(E.TM.ApplyHealthState, ply, prof)
    end
    -- В хабе/бункере кровотечения всегда остановлены (в т.ч. со старых сохранений).
    if E.TM and E.TM.ClearBleeds then
        pcall(E.TM.ClearBleeds, ply, prof)
    end
    local anyOut = false
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p._zdfInHub == false then anyOut = true; break end
    end
    if not anyOut then
        raidEndAt = 0
        raidWarned = {}
        raidNeedsRespawn = true
        SetGlobalFloat("ZDF_RaidEnd", 0)
        SetGlobalFloat("ZDF_RaidDuration", 0)
    end
    if prof then E.SaveProfile(ply) end
    E.SyncPlayer(ply)
    E.Dbg("[ZDF HUB] EnterMenuHub: " .. ply:Nick() .. " @ " .. game.GetMap())
    warnLowHealth(ply, " в бункере")
end

function E.DeployFromHub(ply)
    if not IsValid(ply) then return end
    if E.IsBunkerMap() then
        E.Notify(ply, "Выберите карту вылазки через кнопку «ВЫБОР КАРТЫ».", "err")
        return
    end
    local prof = E.GetProfile(ply) or E.LoadProfile(ply)
    ply._zdfInHub = false
    if prof then prof._zdfInHub = false end
    ply:SetNWBool("ZDF_InHub", false)
    ply._zdfExtracted = false
    ply._zdfMIA = false
    ply._zdfSpectating = false
    ply._zdfDeathInfo = nil
    if not ply:Alive() then ply:Spawn() else ply:UnSpectate() end
    ply:RemoveFlags(FL_NOTARGET)
    ply:GodDisable()
    ply._zdfBunkerGodSet = false
    ply:SetNoDraw(false)
    ply:SetNotSolid(false)
    ply:SetMoveType(MOVETYPE_WALK)
    ply:Freeze(false)
    -- Tarkov Pack ломает ноги за падение >6 м: спавн/телепорт падением не считаем
    if E.ExtPack and E.ExtPack.Grace then E.ExtPack.Grace(ply, 3) end
    local otherActive = false
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p ~= ply and p._zdfInHub == false and not p._zdfExtracted then
            otherActive = true; break
        end
    end
    if not otherActive and timer.Exists("ZDF_Ext_ReturnBunkerTimer") then
        timer.Remove("ZDF_Ext_ReturnBunkerTimer")
        raidReturning = false
    end
    local chestMissing = ((#ents.FindByClass("ent_zd_loot_chest") + #ents.FindByClass("ent_zdf_loot_crate")) == 0)
    local extractMissing = E.CV.autoExtracts:GetBool() and #ents.FindByClass("ent_zdf_extract") == 0
    local worldMissing = #ents.FindByClass("ent_zdf_world_item") < 4
    if not otherActive and (raidNeedsRespawn or extractMissing or chestMissing or worldMissing) then
        cleanupRaidLoot(true)
        cleanupRaidZombies()
        if E.SpecialZombies and E.SpecialZombies.ResetState then E.SpecialZombies.ResetState() end
        walkableCache.pts = nil
        raidNeedsRespawn = false
        spawnSavedPoints()
    end
    ply:SetPos(pickRaidDeployPos(ply))
    ply:ScreenFade(SCREENFADE.IN, Color(0, 0, 0, 255), 0.75, 0.12)
    if prof then
        prof.raids = (prof.raids or 0) + 1
        ply._zdfRaidStats = nil
        ensureRaidStats(ply, prof)
        if prof.ammo then
            for _, name in ipairs({ "Grenade", "RPG_Round", "css_hegrenade", "css_flashbang", "css_smokegrenade" }) do
                local amt = tonumber(prof.ammo[name]) or 0
                local id = game.GetAmmoID(name)
                if id and id >= 0 and amt > 0 then ply:GiveAmmo(amt, id, true) end
            end
        end
    end
    E.SyncWeapons(ply)
    E.SyncArmor(ply)
    if E.TM and prof and E.TM.ApplyHealthState then
        pcall(E.TM.ApplyHealthState, ply, prof)
    elseif E.TM and prof and E.TM.PushSurvivalToTH then
        pcall(E.TM.PushSurvivalToTH, ply, prof)
    end
    -- Если это первый высадившийся игрок — запускаем таймер рейда и пушим в HUD!
    if raidEndAt <= 0 or raidEndAt <= CurTime() then
        local dur = E.CV.raidTimer:GetInt()
        raidEndAt = (dur > 0) and (CurTime() + dur) or 0
        raidWarned = {}
        SetGlobalFloat("ZDF_RaidEnd", raidEndAt)
        SetGlobalFloat("ZDF_RaidDuration", dur > 0 and dur or 0)
    end
    raidReturning = false
    if E.Quests and E.Quests.OnPlayerDeploy then E.Quests.OnPlayerDeploy(ply) end
    E.SyncPlayer(ply)
    E.Dbg("[ZDF HUB] DeployFromHub: " .. ply:Nick() .. " @ " .. game.GetMap())
    ply:EmitSound("ambient/machines/thumper_startup1.wav", 65, 110, 0.5)
    E.Notify(ply, "ВЫЛАЗКА (" .. E.GetDeathModeLabel() .. "): лутайте [E], держитесь и выходите на зелёной точке!")
    warnLowHealth(ply, " на вылазке")
end

net.Receive("ZDF_Ext_HubDeploy", function(_, ply)
    if not IsValid(ply) or not ply._zdfInHub then return end
    E.DeployFromHub(ply)
    -- КООП: если ушёл лидер лобби — забирает с собой тех, кто нажал «ГОТОВ».
    -- Так не нужны ни F8, ни отдельная кнопка старта: одна кнопка «В РЕЙД».
    local C = E.Coop
    if C and istable(C.Ready) and E.CV and E.CV.coopLobby and E.CV.coopLobby:GetBool() then
        local leader = C.Leader and C.Leader()
        if leader == ply then
            local pulled = 0
            for _, m in ipairs(player.GetHumans()) do
                if IsValid(m) and m ~= ply and m._zdfInHub then
                    local sid = m:SteamID64()
                    if sid ~= "" and C.Ready[sid] then
                        C.Ready[sid] = nil
                        E.DeployFromHub(m)
                        E.Notify(m, "Лидер начал вылазку — идёте вместе.")
                        pulled = pulled + 1
                    end
                end
            end
            if pulled > 0 and C.Broadcast then C.Broadcast() end
        end
    end
end)

net.Receive("ZDF_Ext_HubReturn", function(_, ply)
    if not IsValid(ply) then return end
    if not E.IsMenuHubEnabled() then return end
    E.EnterMenuHub(ply)
end)

hook.Add("PlayerInitialSpawn", "ZDF_Ext_PlayerInit", function(ply)
    ply._zdfExtracted = false
    ply._zdfMIA = false
    local prof = E.LoadProfile(ply)
    if E.IsMenuHubEnabled() then
        -- СРАЗУ синхронно переводим игрока в хаб, чтобы PlayerSpawn / PlayerLoadout / RaidTick не успели начать рейд!
        ply._zdfInHub = true
        if prof then prof._zdfInHub = true end
        ply:SetNWBool("ZDF_InHub", true)
        for _, dt in ipairs({ 0.1, 0.55, 1.4 }) do
            timer.Simple(dt, function()
                if not IsValid(ply) then return end
                if ply._zdfInHub == false then return end
                E.EnterMenuHub(ply)
                if dt == 0.55 then
                    E.Notify(ply, "GTarkov: жёсткий хардкор — при смерти теряется всё кроме подсумка. gtarkov_set — меню и звук.")
                end
            end)
        end
        return
    end
    if not E.IsBunkerMap() and prof then
        prof.raids = (prof.raids or 0) + 1
        ply._zdfRaidStats = nil
        ensureRaidStats(ply, prof)
    end
    timer.Simple(0.6, function()
        if not IsValid(ply) then return end
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        if E.TM and prof and E.TM.ApplyHealthState then
            pcall(E.TM.ApplyHealthState, ply, prof)
        elseif E.TM and prof and E.TM.PushSurvivalToTH then
            E.TM.PushSurvivalToTH(ply, prof)
        end
        E.SyncPlayer(ply)
        if E.IsBunkerMap() then
            E.Notify(ply, "БУНКЕР: [Tab/I] — Инвентарь и торговля. Хардкор зафиксирован; gtarkov_set — меню и звук.")
        else
            E.Notify(ply, "ВЫЛАЗКА (" .. E.GetDeathModeLabel() .. "): ищите ящики/патроны [E], бейте зомби, выход — зелёная точка!")
        end
    end)
end)

hook.Add("PlayerSpawn", "ZDF_Ext_PlayerSpawn", function(ply)
    timer.Simple(0.15, function()
        if not IsValid(ply) or not ply:Alive() then return end
        if E.IsMenuHubEnabled() and (ply._zdfInHub ~= false or ply._zdfExtracted) then
            E.EnterMenuHub(ply)
            return
        end
        if ply._zdfExtracted then
            ply:Spectate(OBS_MODE_ROAMING)
            ply:StripWeapons()
            return
        end
        local prof = E.GetProfile(ply)
        -- Магазинное и трубчатое оружие не использует старый глобальный резерв — сохраняем только гранаты/РПГ!
        if prof and prof.ammo then
            for _, name in ipairs({ "Grenade", "RPG_Round", "css_hegrenade", "css_flashbang", "css_smokegrenade" }) do
                local amt = tonumber(prof.ammo[name]) or 0
                local id = game.GetAmmoID(name)
                if id and id >= 0 and amt > 0 then ply:GiveAmmo(amt, id, true) end
            end
        end
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        if E.TM and prof and E.TM.ApplyHealthState then
            pcall(E.TM.ApplyHealthState, ply, prof)
        elseif E.TM and prof and E.TM.PushSurvivalToTH then
            E.TM.PushSurvivalToTH(ply, prof)
        end
        if E.IsBunkerMap() and E.CV.sandboxBunker:GetBool() then
            ply:GodEnable(); ply._zdfBunkerGodSet = true
        elseif ply._zdfBunkerGodSet then
            ply:GodDisable(); ply._zdfBunkerGodSet = false
        end
        E.SyncPlayer(ply)
        if not E.IsBunkerMap() and E.CV.autoExtracts:GetBool() and #ents.FindByClass("ent_zdf_extract") == 0 then
            walkableCache.pts = nil
            spawnSavedPoints()
        end
    end)
end)

hook.Add("PlayerDeath", "ZDF_Ext_PlayerDeath", function(ply)
    playerExtract[ply] = nil
    ply:SetNWFloat("ZDF_ExtProgress", 0)
    if not E.IsSafeHub(ply) and not ply._zdfExtracted then
        ply._zdfDiedInRaid = true
        if E.Quests and E.Quests.OnPlayerDeath then E.Quests.OnPlayerDeath(ply) end
        applyDeathRules(ply)
        timer.Simple(1.0, checkRaidFinish)
    elseif E.IsBunkerMap() and not ply._zdfExtracted then
        ply._zdfDiedInRaid = true
        E.Notify(ply, "Вы погибли в бункере (бессмертие выключено) — снаряжение и схрон сохранены.", "err")
    end
end)

-- Бессмертие на карте-бункере
hook.Add("EntityTakeDamage", "ZDF_Ext_BunkerGod", function(ent, dmg)
    if E.IsBunkerMap() and E.CV.sandboxBunker:GetBool() and IsValid(ent) and ent:IsPlayer() then
        return true
    end
end)

-- Автоспавн зомби + награды/дроп в вылазках
local nextZombieSpawn = 0
local function countHostiles()
    local c = 0
    for _, n in ipairs(ents.GetAll()) do
        if IsValid(n) and (n:IsNPC() or n:IsNextBot()) and n:Health() > 0 then
            local cls = string.lower(n:GetClass() or "")
            if string.find(cls, "zombie", 1, true) or string.find(cls, "zombine", 1, true) or string.find(cls, "headcrab", 1, true) or string.find(cls, "antlion", 1, true) then
                c = c + 1
            end
        end
    end
    return c
end

local function spawnRaidZombie()
    local humans = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted and p._zdfInHub == false then humans[#humans + 1] = p end
    end
    if #humans == 0 then return end
    local base = humans[math.random(#humans)]:GetPos()
    local pos = findSafeGroundAround(base, 650, 1750)
    if not pos then return end

    local SZ = E.SpecialZombies
    local specCfg = nil
    local cls = "npc_zombie"
    -- 14% шанс на одного из 5 необычных зомби (с учётом лимитов и кулдаунов)
    if SZ and SZ.PickVariant and math.random() < 0.14 then
        specCfg = SZ.PickVariant()
    end
    if specCfg then
        cls = specCfg.cls
    else
        local roll = math.random(1000)
        if roll > 980 and (not SZ or SZ.CanSpawnRareClass("npc_antlionguard")) then
            cls = "npc_antlionguard"
        elseif roll > 945 and (not SZ or SZ.CanSpawnRareClass("npc_poisonzombie")) then
            cls = "npc_poisonzombie"
        elseif roll > 845 then
            cls = "npc_zombine"
        elseif roll > 695 then
            cls = "npc_fastzombie"
        else
            cls = "npc_zombie"
        end
    end

    local n = ents.Create(cls)
    if not IsValid(n) then return end
    n:SetPos(pos + Vector(0, 0, 8))
    n:SetAngles(Angle(0, math.random(0, 359), 0))
    n:Spawn(); n:Activate()
    if specCfg and SZ and SZ.Apply then
        SZ.Apply(n, specCfg)
    else
        local hpMult = math.Clamp(E.CV.enemyHP:GetFloat(), 0.5, 4.0)
        local baseHP = (cls == "npc_antlionguard") and 650 or (cls == "npc_poisonzombie" and 230 or (cls == "npc_zombine" and 145 or (cls == "npc_fastzombie" and 70 or 110)))
        n:SetMaxHealth(math.Round(baseHP * hpMult))
        n:SetHealth(math.Round(baseHP * hpMult))
        if SZ and SZ.MarkRareClassSpawned then SZ.MarkRareClassSpawned(cls) end
    end
    n:SetNWBool("ZDF_RaidNPC", true)
    local target = humans[math.random(#humans)]
    if n.SetEnemy then n:SetEnemy(target) end
    if n.UpdateEnemyMemory then n:UpdateEnemyMemory(target, target:GetPos()) end
end

-- ═══ СЛУЧАЙНЫЕ СОБЫТИЯ РЕЙДА (HUB-V5.9.18) ═══
-- Аирдроп с ценным лутом, прорыв заражённых и «золотой час» на лут.
-- Запускаются сами: в среднем раз в 2-4 минуты, всем в рейде приходит уведомление.
E.RaidEventMult = E.RaidEventMult or 1.0
E._raidEventNext = E._raidEventNext or 0

local function raidEventAnnounce(msg)
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted then
            if E.Notify then E.Notify(p, msg) end
            p:EmitSound("buttons/blip2.wav", 70, 100, 0.5)
        end
    end
end

local function raidEventPos(minD, maxD)
    local humans = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted and p._zdfInHub == false then
            humans[#humans + 1] = p
        end
    end
    if #humans == 0 then return nil end
    local base = humans[math.random(#humans)]:GetPos()
    return findSafeGroundAround(base, minD, maxD)
end

local function eventAirdrop()
    local pos = raidEventPos(420, 900)
    if not pos then return false end
    local spawned = false
    if scripted_ents.GetStored("ent_zd_loot_chest") then
        local ch = ents.Create("ent_zd_loot_chest")
        if IsValid(ch) then
            ch.PresetLootMode = "rare"
            ch:SetPos(pos + Vector(0, 0, 6))
            ch:SetAngles(Angle(0, math.random(0, 359), 0))
            ch:Spawn()
            ch:Activate()
            ch:SetNWBool("ZDF_Airdrop", true)
            -- радиомаяк: писк раз в 6 секунд, чтобы ящик реально можно было найти
            timer.Create("ZDF_Ext_AirdropBeacon", 6, 15, function()
                if not IsValid(ch) then return end
                for _, p in ipairs(player.GetAll()) do
                    if IsValid(p) then p:EmitSound("buttons/button17.wav", 55, 120, 0.35) end
                end
            end)
            spawned = true
        end
    end
    if not spawned then
        -- без ZDL: ценный лут просто рассыпается на землю
        local val = {}
        for id, d in pairs(E.Items or {}) do
            if d and d.cat == "loot" and (d.tier or 1) >= 3 then val[#val + 1] = id end
        end
        if #val > 0 then
            for _ = 1, 3 do
                local id = (E.LootPick and E.LootPick(val)) or val[math.random(#val)]
                if id then
                    E.SpawnWorldItem(pos + Vector(math.random(-30, 30), math.random(-30, 30), 12),
                        Vector(0, 0, 0), G.NewItem(id, 1))
                end
            end
            spawned = true
        end
    end
    if spawned then
        raidEventAnnounce("АИРДРОП: неподалёку сброшен ящик с ценным лутом — ищите по писку маяка!")
    end
    return spawned
end

local function eventSwarm()
    local n = math.random(5, 10)
    for _ = 1, n do spawnRaidZombie() end
    raidEventAnnounce(string.format("ПРОРЫВ: %d заражённых идут на вас!", n))
    return true
end

local function eventGoldHour()
    E.RaidEventMult = 1.8
    raidEventAnnounce("ЗОЛОТОЙ ЧАС: 90 секунд лут в ящиках заметно богаче!")
    timer.Create("ZDF_Ext_GoldHourEnd", 90, 1, function()
        E.RaidEventMult = 1.0
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) and E.Notify then E.Notify(p, "Золотой час закончился.") end
        end
    end)
    return true
end

timer.Create("ZDF_Ext_RaidEvents", 45, 0, function()
    if E.IsBunkerMap() then return end
    if (GetGlobalFloat("ZDF_RaidEnd", 0) or 0) <= 0 then return end
    local now = CurTime()
    if now < (E._raidEventNext or 0) then return end
    E._raidEventNext = now + math.random(110, 220)
    local roll = math.random()
    if roll < 0.36 then
        eventAirdrop()
    elseif roll < 0.74 then
        eventSwarm()
    else
        eventGoldHour()
    end
end)

hook.Add("OnNPCKilled", "ZDF_Ext_NPCReward", function(npc, attacker)
    if E.IsBunkerMap() or not IsValid(npc) then return end
    local cls = string.lower(npc:GetClass() or "")
    local isZ = npc:GetNWBool("ZDF_RaidNPC", false) or string.find(cls, "zombie", 1, true) or string.find(cls, "zombine", 1, true) or string.find(cls, "antlion", 1, true)
    if not isZ then return end
    local ply = IsValid(attacker) and attacker:IsPlayer() and attacker or nil
    if IsValid(ply) then
        local prof = E.GetProfile(ply)
        if prof then
            local mult = (cls == "npc_antlionguard") and 8 or (cls == "npc_poisonzombie" and 2.5 or (cls == "npc_zombine" and 1.3 or (cls == "npc_fastzombie" and 1.4 or 1)))
            local rew = math.floor(E.CV.killReward:GetInt() * mult)
            prof.cash = (prof.cash or 0) + rew
            prof.kills = (prof.kills or 0) + 1
            local st = ensureRaidStats(ply, prof)
            st.kills = (st.kills or 0) + 1
            local isHs = (E.IsNPCHeadshot and E.IsNPCHeadshot(npc)) or (npc.LastHitGroup and npc:LastHitGroup() == HITGROUP_HEAD) or false
            if isHs then
                st.headshots = (st.headshots or 0) + 1
            end
            ply:SetNWInt("ZDF_Cash", prof.cash)
            if E.Quests and E.Quests.OnNPCKilled then E.Quests.OnNPCKilled(ply, cls, isHs) end
        end
    end
    local lootMult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0)
    -- Особые зомби имеют собственную логику смерти и сбалансированный лут
    if npc._zdfSpec and E.SpecialZombies and E.SpecialZombies.HandleDeath then
        E.SpecialZombies.HandleDeath(npc, ply, lootMult)
        return
    end
    -- Лут-сумки с зомби (без завала шприцами!)
    local dropChance = (cls == "npc_antlionguard") and 1.0 or (cls == "npc_poisonzombie" and 0.75 or math.min(0.80, 0.52 * lootMult))
    if math.random() < dropChance then
        local items = {}
        if cls == "npc_antlionguard" then
            items[#items + 1] = G.NewItem("loot_dogtag", 1)
            items[#items + 1] = G.NewItem("loot_intel", 1)
            items[#items + 1] = G.NewItem("med_ifak", 1)
            local hiLoot = buildDynamicLootPool(4)
            items[#items + 1] = G.NewItem(hiLoot[math.random(#hiLoot)], 1)
        elseif cls == "npc_poisonzombie" then
            items[#items + 1] = G.NewItem("loot_reagent", 1)
            if math.random() < 0.38 then
                local common = { "med_bandage", "med_esmarch", "med_analgin", "med_ai2", "food_water", "food_cracker" }
                items[#items + 1] = G.NewItem(common[math.random(#common)], 1)
            end
            -- Шприц с ядовитого зомби теперь редкость (8%!), а не 50% M.U.L.E.
            if math.random() < 0.08 then
                local inj = (math.random() < 0.60) and "med_tg12" or ((math.random() < 0.75) and "med_morphine" or "med_adrenaline")
                items[#items + 1] = G.NewItem(inj, 1)
            end
        else
            local zombieBuckets = {
                loot = buildDynamicLootPool(3),
                food = { "food_cracker", "food_bread", "food_sausage", "food_tushonka", "food_sngr_can", "food_energy", "food_chips", "food_choco", "food_vodka", "food_water", "food_juice", "food_cola" },
                med  = { "med_bandage", "med_bandage_army", "med_esmarch", "med_immob", "med_orange", "med_ai2", "med_analgin" },
                ammo = { "ammo_9x19", "ammo_9x18", "ammo_9x21", "ammo_762x25", "ammo_45acp", "ammo_545x39", "ammo_556x45", "ammo_58x42", "ammo_300blk", "ammo_366tkm", "ammo_762x39", "ammo_762x51", "ammo_308me", "ammo_762x54r", "ammo_93x64", "ammo_68x51", "ammo_127x55", "ammo_12x70", "ammo_20x70", "ammo_23x75" },
            }
            local nDrops = (math.random() < 0.38) and 2 or 1
            for _ = 1, nDrops do
                local cat = pickWeightedCategory(LOOT_WEIGHTS_ZOMBIE)
                local pool = zombieBuckets[cat] or zombieBuckets.loot
                local id
                if cat == "ammo" then
                    id = pickAmmoBoxWeighted(pool, ply, 0.70)
                elseif cat == "med" and math.random() < 0.04 then
                    id = "med_morphine"
                else
                    id = pool[math.random(#pool)]
                end
                local d = E.GetDef(id)
                items[#items + 1] = G.NewItem(id, (d and d.cat == "ammo") and math.min(d.packAmt or 24, 24) or 1)
            end
            local qz = pickQuestLootDrop(ply, nil, 2)
            if qz then
                local qd = E.GetDef(qz)
                items[#items + 1] = G.NewItem(qz, (qd and qd.cat == "ammo") and math.min(qd.packAmt or 20, 20) or 1)
            end
        end
        E.SpawnLootBag(npc:GetPos(), cls == "npc_antlionguard" and "Трофеи босса" or (cls == "npc_poisonzombie" and "Ядовитый заражённый" or "Хабар с заражённого"), items)
    end
end)

-- Главный тик вылазки: эвакуация + таймер + спавн
timer.Create("ZDF_Ext_RaidTick", 0.25, 0, function()
    if E.IsBunkerMap() or raidReturning then return end
    if E.IsMenuHubEnabled() then
        local anyOut = false
        for _, p in ipairs(player.GetHumans()) do
            if p._zdfInHub == false then anyOut = true; break end
        end
        if not anyOut then return end
    end
    local now = CurTime()

    -- Предупреждения по таймеру вылазки (5 мин, 2 мин, 1 мин, 30 сек, 10 сек)
    if raidEndAt > 0 and now < raidEndAt then
        local rem = raidEndAt - now
        local milestones = {
            { t = 300, msg = "До конца вылазки осталось 5 минут!", err = false, snd = "buttons/blip1.wav" },
            { t = 120, msg = "ВНИМАНИЕ: осталось 2 минуты! Пора выдвигаться к эвакуации.", err = true, snd = "buttons/blip1.wav" },
            { t = 60,  msg = "ОСТАЛАСЬ 1 МИНУТА! Бегите к зелёной точке эвакуации!", err = true, snd = "buttons/button17.wav" },
            { t = 30,  msg = "30 СЕКУНД ДО КОНЦА ВЫЛАЗКИ!", err = true, snd = "buttons/button17.wav" },
            { t = 10,  msg = "10 СЕКУНД! Эвакуируйтесь немедленно!", err = true, snd = "buttons/button17.wav" },
        }
        for _, m in ipairs(milestones) do
            if rem <= m.t and not raidWarned[m.t] then
                raidWarned[m.t] = true
                for _, p in ipairs(player.GetAll()) do
                    if IsValid(p) and p:Alive() and not p._zdfExtracted then
                        E.Notify(p, m.msg, m.err and "err" or nil)
                        p:EmitSound(m.snd, 70, m.t <= 60 and 115 or 100, 0.85)
                    end
                end
            end
        end
    end

    -- Таймер вылазки (MIA если не успел!)
    if raidEndAt > 0 and now >= raidEndAt then
        for _, p in ipairs(player.GetAll()) do
            if p:Alive() and not p._zdfExtracted and not p._zdfInHub then
                p._zdfMIA = true
                E.Notify(p, "ВРЕМЯ ВЫШЛО! Вы пропали без вести.", "err")
                p:Kill()
            end
        end
        returnAllToBunker("Время вылазки истекло!")
        return
    end

    -- Проверка зон эвакуации
    local extracts = ents.FindByClass("ent_zdf_extract")
    local holdTime = math.max(2, E.CV.extractTime:GetFloat())
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted then
            local inZone = nil
            for _, ex in ipairs(extracts) do
                if IsValid(ex) and p:GetPos():DistToSqr(ex:GetPos()) <= 145 * 145 then
                    inZone = ex; break
                end
            end
            if inZone then
                local st = playerExtract[p]
                if not st or st.ent ~= inZone then
                    playerExtract[p] = { start = now, ent = inZone, lastTick = 0 }
                    E.Notify(p, "Удерживайте зону эвакуации " .. math.Round(holdTime) .. " сек...")
                    E.PlayUISound("extract_tick", p)
                    playerExtract[p].lastTick = now
                end
                local pSt = playerExtract[p]
                if now - (pSt.lastTick or 0) >= 1.0 then
                    pSt.lastTick = now
                    E.PlayUISound("extract_tick", p)
                end
                local prog = math.Clamp((now - pSt.start) / holdTime, 0, 1)
                p:SetNWFloat("ZDF_ExtProgress", prog)
                if prog >= 1 then
                    playerExtract[p] = nil
                    p:SetNWFloat("ZDF_ExtProgress", 0)
                    -- Захватываем реальный остаток патронов в каждом стволе ДО StripWeapons и сохранения!
                    if p:Alive() and E.CaptureWeaponClips then E.CaptureWeaponClips(p) end
                    p._zdfExtracted = true
                    -- после эвакуации игрока переносит на другую карту: не считаем это падением
                    if E.ExtPack and E.ExtPack.Grace then E.ExtPack.Grace(p, 5) end
                    local prof = E.GetProfile(p)
                    local bonus = math.max(0, E.CV.extractBonus:GetInt())
                    local st = ensureRaidStats(p, prof)
                    local elapsed = math.max(0, math.floor(CurTime() - (st.startTime or CurTime())))
                    local isRunThrough = (elapsed < 75 and (st.kills or 0) == 0)
                    if isRunThrough then bonus = math.floor(bonus * 0.25) end
                    if prof then
                        prof.extracted = (prof.extracted or 0) + 1
                        prof.cash = (prof.cash or 0) + bonus
                        if p:Alive() and E.TM then
                            if E.TM.ClearBleeds then pcall(E.TM.ClearBleeds, p, prof) end
                            if E.TM.CaptureHealthState then pcall(E.TM.CaptureHealthState, p, prof) end
                        end
                    end
                    if E.Quests and E.Quests.OnExtract then E.Quests.OnExtract(p, isRunThrough) end
                    E.SaveProfile(p)
                    E.Notify(p, (isRunThrough and "ПРОБЕЖКА: хабар сохранён (+" or "ЭВАКУАЦИЯ УСПЕШНА! Хабар сохранён (+") .. E.FormatMoney(bonus) .. ").")
                    local firItems = collectFoundInRaidItems(prof, st)
                    local firVal = calcItemsValue(firItems)
                    sendRaidResult(p, isRunThrough and "run_through" or "survived", {
                        bonus = bonus,
                        carriedVal = firVal,
                        returnIn = 15,
                        topItems = collectTopItems(firItems, 6),
                    })
                    p:StripWeapons()
                    p:Spectate(OBS_MODE_ROAMING)
                    checkRaidFinish()
                end
            else
                if playerExtract[p] then
                    playerExtract[p] = nil
                    p:SetNWFloat("ZDF_ExtProgress", 0)
                end
            end
        end
    end

    -- Фоновый спавн зомби (не спавним, пока возвращаемся в хаб или в рейде никого нет!)
    local hasActiveRaider = false
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted and p._zdfInHub == false then
            hasActiveRaider = true; break
        end
    end
    local dens = E.CV.enemyDensity:GetFloat()
    if hasActiveRaider and not raidReturning and dens > 0 and now >= nextZombieSpawn then
        nextZombieSpawn = now + math.max(1.2, 4.5 / dens)
        local cap = math.min(34, math.floor(10 + 10 * dens))
        if countHostiles() < cap then
            spawnRaidZombie()
        end
    end
end)

-- Консольные команды и UI-управление админа
local function sendMaps(ply)
    local maps = E.GetAllowedMaps()
    net.Start("ZDF_Ext_Maps")
        net.WriteString(E.GetBunkerMap())
        net.WriteUInt(#maps, 12)
        for _, m in ipairs(maps) do net.WriteString(m) end
    net.Send(ply)
end

function E.OpenRaidMenu(ply)
    if not IsValid(ply) then return end
    sendMaps(ply)
    net.Start("ZDF_Ext_OpenRaidUI")
    net.Send(ply)
end

net.Receive("ZDF_Ext_AdminCmd", function(_, ply)
    if not IsValid(ply) then return end
    local cmd = net.ReadString()
    local val = net.ReadString()
    if cmd == "request_maps" then sendMaps(ply); return end
    if not E.IsAdmin(ply) then E.Notify(ply, "Нужны права администратора!", "err"); return end

    if cmd == "set_cvar" or cmd == "set_th_cvar" or cmd == "th_heal_all" then
        E.Notify(ply, "Настройка рейда и бесплатное лечение отключены (единые правила хардкора).", "err")
        return
    elseif cmd == "start_raid" then
        local target = E.NormalizeMapName(val)
        if target == "" or not file.Exists("maps/" .. target .. ".bsp", "GAME") then
            E.Notify(ply, "Карта не найдена: " .. tostring(val), "err"); return
        end
        for _, p in ipairs(player.GetAll()) do E.SaveProfile(p) end
        E.Notify(ply, "Запуск вылазки: " .. target .. "...")
        timer.Simple(1.2, function() game.ConsoleCommand("changelevel " .. target .. "\n") end)
    elseif cmd == "set_bunker_here" then
        local cur = E.NormalizeMapName(game.GetMap())
        if cur ~= "" then
            if E.CV and E.CV.bunkerMap then applyCvarValue(E.CV.bunkerMap, cur) else RunConsoleCommand("zdf_bunker_map", cur) end
            E.SaveRaidSetting("cv", "bunkerMap", cur)
            SetGlobalBool("ZDF_InBunkerMap", true)
            E.Notify(ply, "Текущая карта назначена бункером: " .. cur .. " (перезагрузите карту)")
            timer.Simple(0.4, spawnSavedPoints)
        end
    elseif cmd == "return_bunker" then
        returnAllToBunker("Возврат в бункер...", true)
    elseif cmd == "add_extract" then
        local pts = E.LoadMapPoints("extracts")
        local pos = ply:GetPos()
        pts[#pts + 1] = { x = pos.x, y = pos.y, z = pos.z, name = val ~= "" and val or ("ВЫХОД " .. (#pts + 1)) }
        E.SaveMapPoints("extracts", pts)
        local ex = ents.Create("ent_zdf_extract")
        if IsValid(ex) then ex:SetPos(pos); ex:SetNWString("ZDF_ExtractName", pts[#pts].name); ex:Spawn(); ex:Activate() end
        E.Notify(ply, "Точка эвакуации добавлена и сохранена для карты!")
    elseif cmd == "clear_extracts" then
        E.SaveMapPoints("extracts", {})
        for _, e in ipairs(ents.FindByClass("ent_zdf_extract")) do e:Remove() end
        E.Notify(ply, "Все точки эвакуации карты удалены.")
    elseif cmd == "add_bunker" then
        local pos = ply:GetPos(); local yaw = ply:EyeAngles().y + 180
        E.SaveMapPoints("bunkers", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
        for _, e in ipairs(ents.FindByClass("ent_zdf_bunker_terminal")) do e:Remove() end
        local t = ents.Create("ent_zdf_bunker_terminal")
        if IsValid(t) then t:SetPos(pos + ply:GetForward() * 48); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
        E.Notify(ply, "Терминал бункера установлен и сохранён!")
    elseif cmd == "add_trader" then
        local pos = ply:GetPos(); local yaw = ply:EyeAngles().y + 180
        E.SaveMapPoints("traders", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
        for _, e in ipairs(ents.FindByClass("ent_zdf_trader")) do e:Remove() end
        local t = ents.Create("ent_zdf_trader")
        if IsValid(t) then t:SetPos(pos + ply:GetForward() * 64); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
        E.Notify(ply, "Торговец поставлен и сохранён!")
    elseif cmd == "wipe_all" then
        E.WipeAllProfiles()
        E.Notify(ply, "Все схроны и профили полностью сброшены!")
    end
end)

concommand.Add("gtarkov_set", function(p) E.OpenRaidMenu(p) end)
concommand.Add("zdf_extract_place", function(p, _, args)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local pts = E.LoadMapPoints("extracts")
    local pos = p:GetPos()
    local nm = table.concat(args or {}, " ")
    if nm == "" then nm = "ВЫХОД " .. (#pts + 1) end
    pts[#pts + 1] = { x = pos.x, y = pos.y, z = pos.z, name = nm }
    E.SaveMapPoints("extracts", pts)
    local ex = ents.Create("ent_zdf_extract")
    if IsValid(ex) then ex:SetPos(pos); ex:SetNWString("ZDF_ExtractName", nm); ex:Spawn(); ex:Activate() end
    E.Notify(p, "Точка эвакуации «" .. nm .. "» сохранена!")
end)
concommand.Add("zdf_bunker_terminal_place", function(p)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local pos = p:GetPos(); local yaw = p:EyeAngles().y + 180
    E.SaveMapPoints("bunkers", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
    local t = ents.Create("ent_zdf_bunker_terminal")
    if IsValid(t) then t:SetPos(pos + p:GetForward() * 48); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
    E.Notify(p, "Терминал бункера сохранён!")
end)
concommand.Add("zdf_raid_wipe_stash", function(p)
    if IsValid(p) and not E.IsAdmin(p) then return end
    E.WipeAllProfiles()
    if IsValid(p) then E.Notify(p, "Все схроны сброшены!") else print("[ZDF-Extract] Все схроны сброшены.") end
end)

concommand.Add("zdf_test_raid_end", function(p, _, args)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local st = string.lower(args and args[1] or "survived")
    if st ~= "survived" and st ~= "kia" and st ~= "mia" and st ~= "run_through" then st = "survived" end
    local prof = E.GetProfile(p)
    local payload = {
        status         = st,
        map            = game.GetMap(),
        nick           = p:Nick(),
        duration       = (st == "run_through") and 42 or 518,
        kills          = (st == "run_through") and 0 or 14,
        headshots      = (st == "run_through") and 0 or 6,
        cashDelta      = (st == "survived") and 1650 or ((st == "run_through") and 125 or -250),
        bonus          = (st == "survived") and math.max(0, E.CV.extractBonus:GetInt()) or ((st == "run_through") and 50 or 0),
        carriedVal     = calcCarriedValue(prof),
        lostVal        = (st == "kia" or st == "mia") and 3850 or 0,
        deathMode      = E.GetDeathModeLabel and E.GetDeathModeLabel() or "",
        totalRaids     = prof and (prof.raids or 0) or 0,
        totalExtracted = prof and (prof.extracted or 0) or 0,
        totalKills     = prof and (prof.kills or 0) or 0,
        returnIn       = 0,
        topItems       = collectTopItems(collectCarriedItems(prof), 6),
        isAdmin        = true,
    }
    net.Start("ZDF_Ext_RaidResult")
        net.WriteString(util.TableToJSON(payload) or "{}")
    net.Send(p)
end)
