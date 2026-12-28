if not SERVER then return end
-- ============================================================
--  GTarkov: Серверный движок побочных квестов EFT
-- ============================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid
local Q = E.Quests

if not Q then ErrorNoHalt("[GTarkov] sh_ext_quests.lua not loaded!\n") return end

util.AddNetworkString("ZDF_Ext_QuestAccept")
util.AddNetworkString("ZDF_Ext_QuestTurnIn")
util.AddNetworkString("ZDF_Ext_QuestComplete")
util.AddNetworkString("ZDF_Ext_QuestTrack")
util.AddNetworkString("ZDF_Ext_QuestSpots")
util.AddNetworkString("ZDF_Ext_QuestToast")
util.AddNetworkString("ZDF_Ext_QuestHold")

local mapCloud = nil
local mapBase = nil
local mapSpan = 1400
local mapExtracts = {}

local playerSpots = {}   -- [ply] = { { id, qid, objIdx, label, kind, pos, done } }
local playerHold = {}    -- [ply] = { spotId, startAt, frac }
local spotSeq = 0
local chestCredit = {}   -- [ply] = { [entIndex] = true }

local function sendToast(ply, title, sub, kind)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    net.Start("ZDF_Ext_QuestToast")
        net.WriteString(tostring(title or ""))
        net.WriteString(tostring(sub or ""))
        net.WriteString(tostring(kind or "prog"))
    net.Send(ply)
end

local function syncSpots(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local list = playerSpots[ply] or {}
    local active = {}
    for _, sp in ipairs(list) do
        if not sp.done then active[#active + 1] = sp end
    end
    net.Start("ZDF_Ext_QuestSpots")
        net.WriteUInt(math.min(24, #active), 6)
        for i = 1, math.min(24, #active) do
            local sp = active[i]
            net.WriteUInt(sp.id, 16)
            net.WriteString(sp.qid)
            net.WriteUInt(sp.objIdx, 6)
            net.WriteString(sp.label)
            net.WriteString(sp.kind)
            net.WriteVector(sp.pos)
        end
    net.Send(ply)
end

local function clearHold(ply)
    if playerHold[ply] then
        playerHold[ply] = nil
        if IsValid(ply) then
            net.Start("ZDF_Ext_QuestHold")
                net.WriteUInt(0, 16)
                net.WriteFloat(0)
            net.Send(ply)
        end
    end
end

function Q.ClearPlayerSpots(ply)
    playerSpots[ply] = nil
    chestCredit[ply] = nil
    clearHold(ply)
    if IsValid(ply) then syncSpots(ply) end
end

function Q.ClearAllSpots()
    for _, p in ipairs(player.GetAll()) do
        Q.ClearPlayerSpots(p)
    end
end

function Q.SetWalkableCloud(cloud, base, span, extractPositions)
    mapCloud = cloud
    mapBase = base
    mapSpan = math.max(1200, tonumber(span) or 1400)
    mapExtracts = extractPositions or {}
end

local function getFallbackGround(origin)
    local ang = math.random() * math.pi * 2
    local dist = math.random(420, 1200)
    local startPos = (origin or Vector(0, 0, 0)) + Vector(math.cos(ang) * dist, math.sin(ang) * dist, 180)
    local tr = util.TraceLine({
        start = startPos,
        endpos = startPos - Vector(0, 0, 900),
        mask = MASK_SOLID_BRUSHONLY,
    })
    if tr.Hit and not tr.StartSolid then
        return tr.HitPos + Vector(0, 0, 2)
    end
    return origin or Vector(0, 0, 0)
end

local function pickSpotPos(ply, used)
    local refPos = mapBase or (IsValid(ply) and ply:GetPos()) or Vector(0, 0, 0)
    if istable(mapCloud) and #mapCloud >= 8 then
        local lo = math.min(600, mapSpan * 0.20)
        local hi = math.max(950, mapSpan * 0.85)
        for pass = 1, 2 do
            for _ = 1, 40 do
                local cand = mapCloud[math.random(1, #mapCloud)]
                local dBase = cand:Distance(refPos)
                if pass == 2 or (dBase >= lo and dBase <= hi) then
                    local ok = true
                    for _, u in ipairs(used) do
                        if cand:DistToSqr(u) < 420 * 420 then ok = false; break end
                    end
                    if ok and pass == 1 then
                        for _, ep in ipairs(mapExtracts) do
                            if cand:DistToSqr(ep) < 320 * 320 then ok = false; break end
                        end
                    end
                    if ok then return cand end
                end
            end
        end
        return mapCloud[math.random(1, #mapCloud)]
    end
    return getFallbackGround(refPos)
end

-- Создать отсутствующие квестовые точки [E] для игрока в текущем рейде
function Q.RebuildPlayerSpots(ply, silent)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if E.IsBunkerMap() or ply._zdfInHub ~= false then
        Q.ClearPlayerSpots(ply)
        return
    end
    local prof = E.GetProfile(ply)
    if not prof then return end
    Q.EnsureProfileFields(prof)

    playerSpots[ply] = playerSpots[ply] or {}
    local existing = playerSpots[ply]
    local used = {}
    local haveCount = {} -- [qid..":"..objIdx] = count active
    for _, sp in ipairs(existing) do
        if not sp.done then
            used[#used + 1] = sp.pos
            local k = sp.qid .. ":" .. sp.objIdx
            haveCount[k] = (haveCount[k] or 0) + 1
        end
    end

    local added = 0
    for _, qdef in ipairs(Q.LIST) do
        if Q.GetStatus(prof, qdef) == "active" then
            for i, obj in ipairs(qdef.objs) do
                if obj.type == "interact" then
                    local cur = Q.GetObjProgress(prof, qdef.id, i)
                    local rem = (obj.need or 1) - cur
                    local k = qdef.id .. ":" .. i
                    local have = haveCount[k] or 0
                    while have < rem do
                        spotSeq = spotSeq + 1
                        local pos = pickSpotPos(ply, used)
                        used[#used + 1] = pos
                        existing[#existing + 1] = {
                            id = spotSeq,
                            qid = qdef.id,
                            objIdx = i,
                            label = obj.spotLabel or qdef.name,
                            kind = obj.spotKind or "marker",
                            pos = pos,
                            done = false,
                        }
                        have = have + 1
                        added = added + 1
                    end
                end
            end
        end
    end

    if added > 0 and not silent then
        sendToast(ply, "КВЕСТОВЫЕ ТОЧКИ НА КАРТЕ", "Отмечено целей [E]: " .. added, "spot")
    end
    syncSpots(ply)
end

-- Начисление XP + проверка повышения уровня ЧВК
function Q.AddXP(ply, amount, reason)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    Q.EnsureProfileFields(prof)
    local oldLvl = Q.GetLevelFromXP(prof.xp)
    prof.xp = prof.xp + amount
    local newLvl = Q.GetLevelFromXP(prof.xp)
    prof.level = newLvl
    ply:SetNWInt("ZDF_XP", prof.xp)
    ply:SetNWInt("ZDF_Level", newLvl)
    if newLvl > oldLvl then
        sendToast(ply, "УРОВЕНЬ ПОВЫШЕН: " .. newLvl .. " ЧВК", "Открыты новые контракты торговцев!", "lvl")
        if E.PlayUISound then E.PlayUISound("trader_buy", ply) end
        ply:EmitSound("buttons/bell1.wav", 65, 115, 0.45)
        if E.Notify then E.Notify(ply, "Поздравляем! Новый уровень ЧВК: " .. newLvl .. (reason and (" (" .. reason .. ")") or "")) end
        -- ── ПРЕСТИЖ (HUB-V5.9.18): уровень без потолка, каждые 5 уровней — премия,
        -- с 20 ур. лут в ящиках на тир выше, с 45 — на два (см. sv_ext_raid.GenerateChestGrid)
        if newLvl % 5 == 0 then
            local bonus = 1500 + newLvl * 120
            prof.cash = math.max(0, (tonumber(prof.cash) or 0) + bonus)
            if E.Notify then
                E.Notify(ply, string.format("ПРЕМИЯ ЗА УРОВЕНЬ %d: +$%s", newLvl, string.Comma(bonus)))
            end
            if E.PlayUISound then E.PlayUISound("ui_click", ply) end
        end
        if newLvl == 60 or newLvl == 100 or newLvl == 150 or newLvl == 200 or newLvl == 250 then
            for _, p in ipairs(player.GetAll()) do
                if IsValid(p) and E.Notify then
                    E.Notify(p, string.format("%s достиг %d уровня ЧВК!", ply:Nick(), newLvl))
                end
            end
        end
    end
end

local function bumpObj(ply, prof, qdef, objIdx, delta, toastLabel)
    local qs = prof.quests and prof.quests[qdef.id]
    if not qs or qs.status ~= "active" then return false end
    qs.prog = qs.prog or {}
    local obj = qdef.objs[objIdx]
    if not obj then return false end
    local key = tostring(objIdx)
    local need = obj.need or 1
    local cur = math.max(0, math.floor(tonumber(qs.prog[key] or qs.prog[objIdx]) or 0))
    if cur >= need then return false end
    local wasReady = Q.IsAllObjsDone(prof, qdef)
    local nxt = math.min(need, cur + (delta or 1))
    qs.prog[key] = nxt
    local nowReady = Q.IsAllObjsDone(prof, qdef)
    if nowReady and not wasReady then
        sendToast(ply, "МОЖНО СДАТЬ: " .. qdef.name, "Откройте вкладку «ЗАДАЧИ» для награды!", "ready")
    elseif nxt == need then
        sendToast(ply, "ЦЕЛЬ ВЫПОЛНЕНА", (qdef.name .. " — " .. (toastLabel or obj.text)), "subtask")
    end
    return true
end

-- Хуки событий рейда
function Q.OnPlayerDeploy(ply)
    chestCredit[ply] = {}
    clearHold(ply)
    Q.RebuildPlayerSpots(ply, false)
    local prof = E.GetProfile(ply)
    if prof then
        Q.EnsureProfileFields(prof)
        ply:SetNWInt("ZDF_XP", prof.xp)
        ply:SetNWInt("ZDF_Level", prof.level)
    end
end

function Q.OnNPCKilled(ply, npcCls, isHeadshot)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local prof = E.GetProfile(ply)
    if not prof then return end
    Q.EnsureProfileFields(prof)
    local cls = string.lower(tostring(npcCls or ""))
    local isFast = (cls == "npc_fastzombie" or cls == "npc_fastzombie_torso")
    local isPoison = (cls == "npc_poisonzombie" or cls == "npc_antlionguard")
    local isBoss = (cls == "npc_antlionguard")

    -- Базовый XP за убийство
    local xpGain = isBoss and 300 or (isPoison and 95 or (isFast and 55 or 35))
    if isHeadshot then xpGain = xpGain + 20 end
    Q.AddXP(ply, xpGain)

    local changed = false
    for _, qdef in ipairs(Q.LIST) do
        if Q.GetStatus(prof, qdef) == "active" then
            for i, obj in ipairs(qdef.objs) do
                if obj.type == "kill" then
                    local f = obj.filter or "any"
                    local match = (f == "any")
                        or (f == "headshot" and isHeadshot)
                        or (f == "fast" and isFast)
                        or (f == "poison" and isPoison)
                        or (f == "boss" and isBoss)
                    if match and bumpObj(ply, prof, qdef, i, 1, obj.text) then
                        changed = true
                    end
                end
            end
        end
    end
    if changed then
        E.SaveProfile(ply)
        E.SyncPlayer(ply)
    end
end

function Q.OnChestOpened(ply, chest)
    if not IsValid(ply) or not IsValid(chest) then return end
    if E.IsBunkerMap() or ply._zdfInHub ~= false then return end
    chestCredit[ply] = chestCredit[ply] or {}
    local ei = chest:EntIndex()
    if chestCredit[ply][ei] then return end
    chestCredit[ply][ei] = true

    local prof = E.GetProfile(ply)
    if not prof then return end
    Q.EnsureProfileFields(prof)
    Q.AddXP(ply, 45)

    local changed = false
    for _, qdef in ipairs(Q.LIST) do
        if Q.GetStatus(prof, qdef) == "active" then
            for i, obj in ipairs(qdef.objs) do
                if obj.type == "loot_chest" and bumpObj(ply, prof, qdef, i, 1, obj.text) then
                    changed = true
                end
            end
        end
    end
    if changed then
        E.SaveProfile(ply)
        E.SyncPlayer(ply)
    end
end

function Q.OnExtract(ply, isRunThrough)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    Q.ClearPlayerSpots(ply)
    local prof = E.GetProfile(ply)
    if not prof then return end
    Q.EnsureProfileFields(prof)
    Q.AddXP(ply, isRunThrough and 60 or 260, isRunThrough and "Пробежка" or "Эвакуация")

    local changed = false
    for _, qdef in ipairs(Q.LIST) do
        if Q.GetStatus(prof, qdef) == "active" then
            for i, obj in ipairs(qdef.objs) do
                if obj.type == "extract" then
                    if not (obj.noRunThrough and isRunThrough) then
                        if bumpObj(ply, prof, qdef, i, 1, obj.text) then
                            changed = true
                        end
                    end
                end
            end
        end
    end
    if changed then
        E.SaveProfile(ply)
        E.SyncPlayer(ply)
    end
end

function Q.OnPlayerDeath(ply)
    Q.ClearPlayerSpots(ply)
end

-- Проверка удержания [E] возле активных квестовых точек
local HOLD_TIME = 2.6
local USE_DIST_SQR = 120 * 120
local nextUseCheck = 0
hook.Add("Think", "ZDF_Ext_QuestSpotThink", function()
    local now = CurTime()
    if now < nextUseCheck then return end
    nextUseCheck = now + 0.08
    if E.IsBunkerMap() then return end

    for ply, list in pairs(playerSpots) do
        if not IsValid(ply) or not ply:Alive() or ply._zdfInHub ~= false or ply._zdfExtracted then
            clearHold(ply)
        else
            local holdingUse = ply:KeyDown(IN_USE)
            local pPos = ply:GetPos()
            local best = nil
            local bestD = USE_DIST_SQR
            for _, sp in ipairs(list) do
                if not sp.done then
                    local d = pPos:DistToSqr(sp.pos)
                    if d < bestD then
                        bestD = d
                        best = sp
                    end
                end
            end
            if best and holdingUse then
                local h = playerHold[ply]
                if not h or h.spotId ~= best.id then
                    h = { spotId = best.id, startAt = now, lastSent = 0 }
                    playerHold[ply] = h
                    ply:EmitSound("buttons/blip1.wav", 48, 96, 0.3)
                end
                local frac = math.Clamp((now - h.startAt) / HOLD_TIME, 0, 1)
                if (now - h.lastSent) >= 0.08 or frac >= 1 then
                    h.lastSent = now
                    net.Start("ZDF_Ext_QuestHold")
                        net.WriteUInt(best.id, 16)
                        net.WriteFloat(frac)
                    net.Send(ply)
                end
                if frac >= 1 then
                    best.done = true
                    clearHold(ply)
                    local prof = E.GetProfile(ply)
                    local qdef = Q.BY_ID[best.qid]
                    if prof and qdef then
                        Q.EnsureProfileFields(prof)
                        bumpObj(ply, prof, qdef, best.objIdx, 1, best.label)
                        Q.AddXP(ply, 150)
                        E.SaveProfile(ply)
                        E.SyncPlayer(ply)
                    end
                    syncSpots(ply)
                end
            else
                clearHold(ply)
            end
        end
    end
end)

-- ── Вспомогательное изъятие нужных предметов ──
local function removeItemsFromProfile(prof, itemId, need, ply)
    local left = need
    local order = { "stash", "backpack", "rig", "pockets", "pouch" }
    local shared = Q.StashGridFor and Q.StashGridFor(ply) or nil
    local tookShared = false
    for _, gn in ipairs(order) do
        if left <= 0 then break end
        local g = (gn == "stash" and shared) or G.GetContainer(prof, gn)
        if gn == "stash" and shared then tookShared = true end
        if g and g.items then
            for i = #g.items, 1, -1 do
                if left <= 0 then break end
                local it = g.items[i]
                if it and it.id == itemId then
                    local cur = math.max(1, math.floor(tonumber(it.amt) or 1))
                    if cur <= left then
                        left = left - cur
                        table.remove(g.items, i)
                    else
                        it.amt = cur - left
                        left = 0
                    end
                end
            end
        end
    end
    if tookShared and E.Coop and E.Coop.SaveStash then pcall(E.Coop.SaveStash) end
    return need - left
end

-- ── Выдача наградных предметов ──
local function grantRewardItem(prof, itemId, amt)
    local d = E.GetDef and E.GetDef(itemId) or nil
    if not d then return false end
    -- Не понижаем уже надетый подсумок выше по рангу (Beta -> Epsilon -> Kappa)
    if d.cat == "pouch" and prof.equip and prof.equip.pouch then
        local curDef = E.GetDef(prof.equip.pouch.id)
        local curSlots = curDef and ((curDef.gridW or 0) * (curDef.gridH or 0)) or 0
        local newSlots = (d.gridW or 0) * (d.gridH or 0)
        if curSlots >= newSlots then
            -- Компенсация деньгами если лучший подсумок уже есть
            prof.cash = (prof.cash or 0) + math.max(500, math.floor((d.price or 4000) * 0.5))
            return true
        end
    end
    local rem = math.max(1, math.floor(tonumber(amt) or 1))
    local maxSt = math.max(1, tonumber(d.maxStack) or 1)
    local placedAny = false
    while rem > 0 do
        local chunk = math.min(rem, maxSt)
        local it = G.NewItem(itemId, chunk)
        if not it then break end
        local ok = false
        for _, gn in ipairs({ "stash", "backpack", "rig", "pockets" }) do
            local g = G.GetContainer(prof, gn)
            if g and g.w > 0 and G.AddItem(g, it) then ok = true; break end
        end
        if not ok then break end
        placedAny = true
        rem = rem - chunk
    end
    return placedAny
end

-- ── Провал задания (звук quest_fail + уведомление) ──
function Q.FailQuest(ply, qid, reason)
    if not IsValid(ply) then return false end
    local qdef = Q.BY_ID[qid]
    local prof = E.GetProfile(ply)
    if not qdef or not prof then return false end
    Q.EnsureProfileFields(prof)
    local qs = prof.quests and prof.quests[qid]
    if not qs or qs.status ~= "active" then return false end
    qs.status = "failed"
    qs.tracked = nil
    qs.failAt = os.time()
    E.SaveProfile(ply)
    E.SyncPlayer(ply)
    sendToast(ply, "ЗАДАЧА ПРОВАЛЕНА: " .. qdef.name, tostring(reason or "Контракт можно взять повторно вне рейда."), "fail")
    return true
end

-- ── Net-обработчики действий игрока ──
net.Receive("ZDF_Ext_QuestAccept", function(_, ply)
    if not (E.IsSafeHub and E.IsSafeHub(ply)) then
        E.Notify(ply, "Брать задания можно только вне рейда (в бункере или главном меню)!", "err")
        if E.PlayUISound then E.PlayUISound("ui_error", ply) end
        return
    end
    local qid = net.ReadString()
    local qdef = Q.BY_ID[qid]
    local prof = E.GetProfile(ply)
    if not qdef or not prof then return end
    Q.EnsureProfileFields(prof)
    if Q.GetStatus(prof, qdef) ~= "available" then
        E.Notify(ply, "Этот контракт сейчас недоступен.", "err")
        return
    end
    -- Авто-отслеживание если отслеживаемых < 3
    local trk = 0
    for _, qs in pairs(prof.quests) do
        if qs.status == "active" and qs.tracked then trk = trk + 1 end
    end
    prof.quests[qid] = {
        status = "active",
        prog = {},
        tracked = (trk < 3) and true or nil,
    }
    E.SaveProfile(ply)
    E.SyncPlayer(ply)
    sendToast(ply, "ЗАДАЧА ПРИНЯТА", qdef.name, "accept")
    if ply._zdfInHub == false and not E.IsBunkerMap() then
        Q.RebuildPlayerSpots(ply, false)
    end
end)

net.Receive("ZDF_Ext_QuestTurnIn", function(_, ply)
    if not (E.IsSafeHub and E.IsSafeHub(ply)) then
        E.Notify(ply, "Сдавать предметы по заданиям можно только вне рейда (в бункере или главном меню)!", "err")
        if E.PlayUISound then E.PlayUISound("ui_error", ply) end
        return
    end
    local qid = net.ReadString()
    local objIdx = math.max(1, net.ReadUInt(6) or 1)
    local qdef = Q.BY_ID[qid]
    local prof = E.GetProfile(ply)
    if not qdef or not prof then return end
    Q.EnsureProfileFields(prof)
    if Q.GetStatus(prof, qdef) ~= "active" then return end
    local obj = qdef.objs[objIdx]
    if not obj or obj.type ~= "turn_in" then return end
    local cur = Q.GetObjProgress(prof, qid, objIdx)
    local needLeft = (obj.need or 1) - cur
    if needLeft <= 0 then return end
    local have = Q.CountOwnedItem(prof, obj.itemId, ply)
    if have <= 0 then
        local d = E.GetDef and E.GetDef(obj.itemId) or nil
        E.Notify(ply, "Нет нужного предмета: " .. (d and d.name or obj.itemId), "err")
        return
    end
    local take = math.min(needLeft, have)
    local removed = removeItemsFromProfile(prof, obj.itemId, take, ply)
    if removed > 0 then
        local wasObjDone = (cur + removed) >= (obj.need or 1)
        bumpObj(ply, prof, qdef, objIdx, removed, obj.text)
        local d = E.GetDef and E.GetDef(obj.itemId) or nil
        E.Notify(ply, string.format("Передано: %s ×%d (%s)", d and d.name or obj.itemId, removed, qdef.name))
        if not wasObjDone and E.PlayUISound then E.PlayUISound("ui_click", ply) end
        E.SaveProfile(ply)
        E.SyncPlayer(ply)
    end
end)

net.Receive("ZDF_Ext_QuestComplete", function(_, ply)
    if not (E.IsSafeHub and E.IsSafeHub(ply)) then
        E.Notify(ply, "Завершать задания и получать награды можно только вне рейда (в бункере или главном меню)!", "err")
        if E.PlayUISound then E.PlayUISound("ui_error", ply) end
        return
    end
    local qid = net.ReadString()
    local qdef = Q.BY_ID[qid]
    local prof = E.GetProfile(ply)
    if not qdef or not prof then return end
    Q.EnsureProfileFields(prof)
    if Q.GetStatus(prof, qdef) ~= "ready" then
        E.Notify(ply, "Не все цели задачи выполнены.", "err")
        return
    end
    local rew = qdef.rewards or {}
    local lostItems = 0
    if istable(rew.items) then
        for _, ri in ipairs(rew.items) do
            if not grantRewardItem(prof, ri.id, ri.amt or 1) then
                lostItems = lostItems + 1
            end
        end
    end
    -- HUB-V5.9.9: хардкорный баланс — денежные награды за квесты урезаны до 65%.
    -- XP и репутация не тронуты. Вернуть как было: поставить множитель 1.0
    local QUEST_CASH_MUL = 0.65
    local cash = math.max(0, math.floor((tonumber(rew.cash) or 0) * QUEST_CASH_MUL))
    prof.cash = (prof.cash or 0) + cash
    if rew.rep and qdef.trader then
        local curRep = tonumber(prof.traderRep[qdef.trader]) or 0
        prof.traderRep[qdef.trader] = math.Round((curRep + rew.rep) * 100) / 100
    end
    prof.quests[qid].status = "completed"
    prof.quests[qid].tracked = nil
    prof.quests[qid].doneAt = os.time()

    ply:SetNWInt("ZDF_Cash", prof.cash)
    if rew.xp and rew.xp > 0 then
        Q.AddXP(ply, rew.xp, qdef.name)
    end
    E.SaveProfile(ply)
    E.SyncPlayer(ply)
    local tr = Q.TRADER_BY_ID[qdef.trader]
    sendToast(ply, "ЗАДАЧА ВЫПОЛНЕНА: " .. qdef.name,
        string.format("+%s • +%d XP • +%s %.2f", E.FormatMoney(cash), rew.xp or 0, tr and tr.tag or "", rew.rep or 0),
        "done")
    if lostItems > 0 then
        E.Notify(ply, "Внимание: часть предметов не влезла в схрон (" .. lostItems .. ")!", "err")
    end
end)

net.Receive("ZDF_Ext_QuestTrack", function(_, ply)
    local qid = net.ReadString()
    local prof = E.GetProfile(ply)
    if not prof or not prof.quests or not prof.quests[qid] then return end
    local qs = prof.quests[qid]
    if qs.status ~= "active" then return end
    qs.tracked = not qs.tracked and true or nil
    E.SaveProfile(ply)
    E.SyncPlayer(ply)
end)

hook.Add("PlayerInitialSpawn", "ZDF_Ext_QuestInitNW", function(ply)
    timer.Simple(1.2, function()
        if not IsValid(ply) then return end
        local prof = E.GetProfile(ply)
        if prof then
            Q.EnsureProfileFields(prof)
            ply:SetNWInt("ZDF_XP", prof.xp)
            ply:SetNWInt("ZDF_Level", prof.level)
        end
    end)
end)

hook.Add("PlayerDisconnected", "ZDF_Ext_QuestCleanup", function(ply)
    playerSpots[ply] = nil
    playerHold[ply] = nil
    chestCredit[ply] = nil
end)
