if not SERVER then return end
-- ═══════════════════════════════════════════════════════════════════════════
--  КООП (HUB-V5.9.19): лобби в бункере, синхронизация схрона, общий схрон
-- ═══════════════════════════════════════════════════════════════════════════
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

E.Coop = E.Coop or {}
local C = E.Coop

C.Ready = C.Ready or {}      -- [sid] = true
C.Countdown = 0
C._stash = nil
C._stashSig = ""

local SHARED_FILE = "zdf_raid/shared_stash.json"

util.AddNetworkString("ZDF_Ext_LobbyState")
util.AddNetworkString("ZDF_Ext_LobbyReady")
util.AddNetworkString("ZDF_Ext_LobbyStart")
util.AddNetworkString("ZDF_Ext_CoopKitReq")
util.AddNetworkString("ZDF_Ext_CoopKit")

local function sidOf(p)
    if not IsValid(p) then return "" end
    local s = p:SteamID64()
    if s and s ~= "" then return s end
    return "uid" .. tostring(p:UserID())
end
C.SidOf = sidOf

function C.LobbyEnabled()
    local cv = E.CV and E.CV.coopLobby
    return (not cv) or cv:GetBool()
end

function C.HubPlayers()
    local out = {}
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p._zdfInHub then out[#out + 1] = p end
    end
    return out
end

function C.Leader()
    local host
    local best
    for _, p in ipairs(C.HubPlayers()) do
        if p.IsListenServerHost and p:IsListenServerHost() then
            host = p
            break
        end
        if not best or p:UserID() < best:UserID() then best = p end
    end
    return host or best
end

-- Короткая строка «сет» для панели: что надето и сколько вещей в разгрузке/рюкзаке.
-- Считается на сервере из профиля, клиенту уходит как есть (обрезается по ширине).
local KIT_SLOTS = { "primary", "secondary", "armor", "helmet", "rig", "backpack" }
local function innerN(c)
    if type(c) == "table" and type(c.items) == "table" then return #c.items end
    return 0
end
function C.SetString(ply)
    local prof = IsValid(ply) and E.Profiles and E.Profiles[ply]
    if not prof then return "" end
    local parts = {}
    local eq = prof.equip or {}
    for _, slot in ipairs(KIT_SLOTS) do
        local it = eq[slot]
        if type(it) == "table" and it.id then
            local def = E.GetDef and E.GetDef(it.id)
            local nm = (def and def.name) and tostring(def.name) or ""
            if nm == "" then
                local cls = E.WeaponClassOf and E.WeaponClassOf(it.id)
                nm = cls and string.gsub(cls, "^weapon_", "") or ""
            end
            nm = string.gsub(nm, "^Оружие:%s*", "")
            if nm ~= "" then parts[#parts + 1] = nm end
        end
    end
    local nR, nB = innerN(prof.rig), innerN(prof.backpack)
    if nR > 0 then parts[#parts + 1] = "разгр." .. nR end
    if nB > 0 then parts[#parts + 1] = "рюкз." .. nB end
    if #parts == 0 then return "пусто (голый)" end
    return table.concat(parts, " · ")
end

function C.Broadcast()
    local hub = C.HubPlayers()
    local leader = C.Leader()
    net.Start("ZDF_Ext_LobbyState")
        net.WriteUInt(#hub, 8)
        for _, p in ipairs(hub) do
            net.WriteString(p:Nick() or "?")
            net.WriteBool(C.Ready[sidOf(p)] and true or false)
            net.WriteBool(leader == p)
            net.WriteUInt(math.Clamp(p:GetNWInt("ZDF_Level", 1), 0, 65535), 16)
            net.WriteString(C.SetString(p))
            net.WriteString(sidOf(p))
        end
        net.WriteFloat(C.Countdown > 0 and math.max(0, C.Countdown - CurTime()) or 0)
        net.WriteBool(E.IsBunkerMap() and true or false)
    net.Broadcast()
end

function C.ReadyCount()
    local n = 0
    for _, p in ipairs(C.HubPlayers()) do
        if C.Ready[sidOf(p)] then n = n + 1 end
    end
    return n
end

function C.StartCountdown(ply)
    if not C.LobbyEnabled() then return false end
    if C.Countdown > 0 then return true end
    local hub = C.HubPlayers()
    if #hub == 0 then return false end
    if #hub == 1 then
        -- один в бункере: не держим таймером, высаживаем сразу
        if E.DeployFromHub and IsValid(ply) then E.DeployFromHub(ply) end
        return true
    end
    local missing = {}
    for _, p in ipairs(hub) do
        if not C.Ready[sidOf(p)] then missing[#missing + 1] = p:Nick() end
    end
    if #missing > 0 then
        for _, p in ipairs(hub) do
            if E.Notify then
                E.Notify(p, "Ждём подтверждения: " .. table.concat(missing, ", "), "err")
            end
        end
        return true
    end
    C.Countdown = CurTime() + 10.0
    for _, p in ipairs(hub) do
        if E.Notify then E.Notify(p, "ВСЕ ГОТОВЫ — ВЫСАДКА ЧЕРЕЗ 10 СЕКУНД") end
        if E.PlayUISound then E.PlayUISound("ui_click", p) end
    end
    C.Broadcast()
    timer.Create("ZDF_Ext_LobbyCountdown", 10.0, 1, function()
        C.Countdown = 0
        local list = {}
        for _, p in ipairs(C.HubPlayers()) do list[#list + 1] = p end
        for _, p in ipairs(list) do
            C.Ready[sidOf(p)] = nil
            if E.DeployFromHub then
                local ok, err = pcall(E.DeployFromHub, p)
                if not ok then
                    print("[ZDF COOP] ошибка высадки: " .. tostring(err))
                end
            end
        end
        C.Broadcast()
    end)
    return true
end

-- ── ЧУЖОЙ СЕТ (только просмотр) ─────────────────────────────────────────────
-- Клиент присылает SteamID64 игрока, сервер отдаёт снимок его экипировки и
-- содержимого карманов/разгрузки/рюкзака/подсумка. Ничего не меняется.
-- Отдаём снимок профиля целиком (без схрона): клиент открывает НАСТОЯЩИЙ
-- инвентарь в режиме просмотра. Ничего не меняется, SendAct в этом режиме заблокирован.
net.Receive("ZDF_Ext_CoopKitReq", function(_, ply)
    if not IsValid(ply) then return end
    local sid = net.ReadString()
    local target
    for _, p in ipairs(player.GetHumans()) do
        if tostring(p:SteamID64()) == tostring(sid) then target = p break end
    end
    if not IsValid(target) then return end
    local prof = E.Profiles and E.Profiles[target]
    if not prof then return end

    local function writeItem(it)
        net.WriteBool(it ~= nil)
        if not it then return end
        net.WriteString(tostring(it.id or ""))
        net.WriteString(tostring(it.uid or ""))
        net.WriteUInt(math.Clamp(math.floor(tonumber(it.amt) or 1), 1, 65535), 16)
        net.WriteUInt(math.Clamp(math.floor(tonumber(it.clipAmmo) or 0), 0, 65535), 16)
        net.WriteBool(it.magRemoved and true or false)
    end

    net.Start("ZDF_Ext_CoopKit")
    net.WriteString(target:Nick() or "?")
    net.WriteUInt(math.Clamp(target:GetNWInt("ZDF_Level", 1), 0, 65535), 16)

    local slots = E.EQUIP_SLOTS or {}
    net.WriteUInt(#slots, 8)
    for _, sd in ipairs(slots) do
        net.WriteString(sd.id)
        writeItem((type(prof.equip) == "table") and prof.equip[sd.id] or nil)
    end

    local CONT = { "pockets", "rig", "backpack", "pouch" }
    net.WriteUInt(#CONT, 8)
    for _, cn in ipairs(CONT) do
        local c = prof[cn]
        net.WriteString(cn)
        net.WriteUInt((type(c) == "table" and c.w) or 0, 8)
        net.WriteUInt((type(c) == "table" and c.h) or 0, 8)
        local items = (type(c) == "table" and type(c.items) == "table") and c.items or {}
        net.WriteUInt(math.min(#items, 200), 16)
        for i = 1, math.min(#items, 200) do writeItem(items[i]) end
    end
    net.Send(ply)
end)

net.Receive("ZDF_Ext_LobbyReady", function(_, ply)
    if not IsValid(ply) or not ply._zdfInHub then return end
    local sid = sidOf(ply)
    C.Ready[sid] = (not C.Ready[sid]) and true or nil
    if E.PlayUISound then E.PlayUISound("ui_click", ply) end
    C.Broadcast()
end)

net.Receive("ZDF_Ext_LobbyStart", function(_, ply)
    if not IsValid(ply) or not ply._zdfInHub then return end
    local leader = C.Leader()
    if leader and leader ~= ply and not (E.IsAdmin and E.IsAdmin(ply)) then
        if E.Notify then E.Notify(ply, "Вылазку запускает лидер лобби.", "err") end
        return
    end
    C.StartCountdown(ply)
end)

concommand.Add("zdf_coop_ready", function(ply)
    if not IsValid(ply) or not ply._zdfInHub then return end
    local sid = sidOf(ply)
    C.Ready[sid] = (not C.Ready[sid]) and true or nil
    C.Broadcast()
end)

concommand.Add("zdf_coop_start", function(ply)
    if not IsValid(ply) or not ply._zdfInHub then return end
    C.StartCountdown(ply)
end)

-- ── ОБЩИЙ СХРОН ────────────────────────────────────────────────────────────
-- Единая точка: куда кладётся лут «в схрон». Личный или общий — решает конвар.
-- Привязка: если схрон общий, prof.stash игрока ДОЛЖЕН ссылаться на ту же
-- сетку. Иначе любой код, который пишет через G.GetContainer(prof, "stash")
-- (разрядка магазинов, торговец, выгрузка лута), кладёт вещи в невидимую копию —
-- снаружи это выглядит как «патроны/предметы исчезли».
function C.BindSharedStash(ply)
    if not C.SharedStashEnabled() then return nil end
    local prof = IsValid(ply) and E.Profiles and E.Profiles[ply]
    local g = C.GetStash()
    if prof and g and prof.stash ~= g then prof.stash = g end
    return g
end

function E.StashGrid(ply)
    if C.SharedStashEnabled() then
        return C.BindSharedStash(ply) or C.GetStash()
    end
    local prof = E.GetProfile(ply)
    return prof and prof.stash or nil
end

timer.Create("ZDF_Coop_StashBind", 1, 0, function()
    if not C.SharedStashEnabled() then return end
    for _, p in ipairs(player.GetHumans()) do
        C.BindSharedStash(p)
    end
end)

function C.SharedStashEnabled()
    local cv = E.CV and E.CV.coopSharedStash
    return cv and cv:GetBool() or false
end

function C.Sig(g)
    if not g or not g.items then return "" end
    local parts = {}
    for _, it in ipairs(g.items) do
        parts[#parts + 1] = table.concat({
            tostring(it.uid), tostring(it.id),
            tostring(math.floor(tonumber(it.amt) or 1)),
            tostring(math.floor(tonumber(it.x) or 0)),
            tostring(math.floor(tonumber(it.y) or 0)),
            tostring(math.floor(tonumber(it.p) or 1)),
            tostring(math.floor(tonumber(it.rot) or 1)),
        }, "/")
    end
    return tostring(#g.items) .. "|" .. table.concat(parts, ",")
end

-- Первый запуск: переносим личные схроны игроков в общий (ничего не теряется)
function C.MigrateStashes()
    local cv = E.CV and E.CV.coopStashMigrated
    if not cv or cv:GetInt() == 1 then return end
    cv:SetInt(1)
    local g = C._stash
    if not g then return end
    local moved, kept = 0, 0
    for _, fn in ipairs(file.Find("zdf_raid/players/*.json", "DATA") or {}) do
        local path = "zdf_raid/players/" .. fn
        local raw = util.JSONToTable(file.Read(path, "DATA") or "")
        if istable(raw) and istable(raw.stash) and istable(raw.stash.items) and #raw.stash.items > 0 then
            for _, it in ipairs(raw.stash.items) do
                if istable(it) and it.id then
                    if G.AddItem(g, it) then
                        moved = moved + 1
                    else
                        kept = kept + 1
                    end
                end
            end
            raw.stash.items = {}
            file.Write(path, util.TableToJSON(raw, true) or "{}")
        end
    end
    -- у онлайна тоже чистим личный схрон в памяти, чтобы не было дублей
    for _, p in ipairs(player.GetHumans()) do
        local prof = E.Profiles and E.Profiles[p]
        if prof and istable(prof.stash) and istable(prof.stash.items) then
            prof.stash.items = {}
        end
    end
    if E.Dbg then
        E.Dbg(string.format("[ZDF COOP] Общий схрон: перенесено %d, не поместилось %d", moved, kept))
    end
end

function C.GetStash()
    if C._stash then return C._stash end
    file.CreateDir("zdf_raid")
    local g
    if file.Exists(SHARED_FILE, "DATA") then
        local raw = util.JSONToTable(file.Read(SHARED_FILE, "DATA") or "")
        if istable(raw) and istable(raw.items) then g = raw end
    end
    if not g then
        g = G.NewGrid(math.Clamp(E.CV.stashW:GetInt(), 6, 18), math.Clamp(E.CV.stashH:GetInt(), 8, 120))
    end
    g.w = math.max(1, tonumber(g.w) or 10)
    g.h = math.max(1, tonumber(g.h) or 16)
    g.items = g.items or {}
    C._stash = g
    C.MigrateStashes()
    C._stashSig = C.Sig(g)
    return g
end

function C.SaveStash()
    if not C._stash then return end
    file.CreateDir("zdf_raid")
    file.Write(SHARED_FILE, util.TableToJSON(C._stash, true) or "{}")
    C._stashSig = C.Sig(C._stash)
end

function C.SyncAll()
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and E.SyncPlayer then E.SyncPlayer(p) end
    end
end

function C.ResetStash()
    C._stash = nil
    C._stashSig = ""
end

-- Тик: если общий схрон изменился — сохраняем и рассылаем всем
timer.Create("ZDF_Ext_CoopStashTick", 0.6, 0, function()
    if not C.SharedStashEnabled() then return end
    if #player.GetAll() == 0 and not C._stash then return end
    local g = C.GetStash()
    if C.Sig(g) ~= C._stashSig then
        C.SaveStash()
        C.SyncAll()
    end
end)

-- Лобби: раз в секунду обновляем состояние на клиентах (только если в бункере есть люди)
timer.Create("ZDF_Ext_LobbyBroadcast", 1, 0, function()
    if not C.LobbyEnabled() then return end
    if #C.HubPlayers() > 0 then C.Broadcast() end
end)

hook.Add("PlayerDisconnected", "ZDF_Ext_CoopClean", function(ply)
    if IsValid(ply) then C.Ready[sidOf(ply)] = nil end
    timer.Simple(0.2, function() C.Broadcast() end)
end)

-- ═══════════════════════════════════════════════════════════════════════════
--  МЕДПОМОЩЬ ТОВАРИЩУ + СИНХРОН ОКНА ЛУТА + ДАННЫЕ ДЛЯ HUD
-- ═══════════════════════════════════════════════════════════════════════════
util.AddNetworkString("ZDF_Ext_HelpMate")

local PART_ORDER = { "head", "thorax", "stomach", "larm", "rarm", "lleg", "rleg" }

function C.SyncContainerViewers(ent)
    if not IsValid(ent) then return end
    for ply, cont in pairs(E.OpenContainers or {}) do
        if IsValid(ply) and cont and cont.ent == ent and E.SyncPlayer then
            E.SyncPlayer(ply)
        end
    end
end

local function medKind(d)
    if not d then return "medkit" end
    local t = string.lower(tostring(d.tsuId or "") .. " " .. tostring(d.id or "") .. " " .. tostring(d.name or ""))
    if t:find("esmarch", 1, true) or t:find("tourn", 1, true) or t:find("жгут", 1, true) then return "tourniquet" end
    if t:find("aseptic", 1, true) or t:find("bandage", 1, true) or t:find("бинт", 1, true) then return "bandage" end
    if t:find("immob", 1, true) or t:find("splint", 1, true) or t:find("шин", 1, true) then return "splint" end
    if t:find("surg", 1, true) or t:find("хир", 1, true) then return "surgery" end
    if d.medMax then return "medkit" end
    if t:find("analgin", 1, true) or t:find("morphine", 1, true) or t:find("pain", 1, true) then return "drug" end
    return d.heal and "medkit" or "other"
end
C.MedKind = medKind

local function thStateOf(ply)
    local TH = (E.TM and E.TM.HasHealth and E.TM.HasHealth()) and TarkovHealth or nil
    if TH and ply.TH and ply.TH.hp then return ply.TH, TH end
    return nil, TH
end

-- Что у товарища хуже всего: возвращает "bleed_h", "bleed_l", "fracture" или "hp"
function C.DiagnoseMate(t)
    local st, TH = thStateOf(t)
    if not st then return "hp" end
    local hasLight, hasHeavy, hasFrac, worst, worstFrac = false, false, false, nil, 1.0
    for _, p in ipairs(PART_ORDER) do
        local c = tonumber(st.cond and st.cond[p]) or 0
        if TH and TH.C_HEAVYBLEED and bit.band(c, TH.C_HEAVYBLEED) ~= 0 then hasHeavy = true end
        if TH and TH.C_BLEED and bit.band(c, TH.C_BLEED) ~= 0 then hasLight = true end
        if TH and TH.C_FRACTURE and bit.band(c, TH.C_FRACTURE) ~= 0 then hasFrac = true end
        local hp = tonumber(st.hp and st.hp[p]) or 0
        local mx = math.max(1, (tonumber(st.max and st.max[p]) or 60) * (tonumber(st.cap and st.cap[p]) or 1))
        local frac = hp / mx
        if frac < worstFrac then worstFrac, worst = frac, p end
    end
    if hasHeavy then return "bleed_h" end
    if hasLight then return "bleed_l" end
    if hasFrac then return "fracture" end
    if worst and worstFrac < 0.999 then return "hp" end
    return "ok"
end

local KIND_PRIO = {
    bleed_h  = { tourniquet = 1, medkit = 2, bandage = 3 },
    bleed_l  = { bandage = 1, medkit = 2, tourniquet = 3 },
    fracture = { splint = 1, surgery = 2, medkit = 3 },
    hp       = { medkit = 1, drug = 2 },
}

-- Ищем лучший медикамент помощника под проблему товарища
function C.BestMed(helper, need)
    local prof = E.GetProfile(helper)
    if not prof then return nil end
    local prio = KIND_PRIO[need] or {}
    local best, bestPrio
    for _, gn in ipairs({ "pockets", "rig", "backpack", "pouch" }) do
        local g = E.GetGridFor(helper, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                local d = E.GetDef(it.id)
                if d and d.cat == "med" then
                    local k = medKind(d)
                    local pr = prio[k]
                    if pr and (not bestPrio or pr < bestPrio) then
                        best, bestPrio = { grid = g, item = it, def = d, kind = k, gName = gn }, pr
                    end
                end
            end
        end
        if bestPrio == 1 then break end
    end
    return best
end

local function consumeMed(entry, amount)
    local it = entry.item
    local d = entry.def
    if d.medMax and (d.medMax > 1) then
        local res = tonumber(it.medRes) or d.medMax
        res = res - math.max(1, tonumber(amount) or 1)
        if res <= 0 then
            G.RemoveItem(entry.grid, it.uid)
        else
            it.medRes = res
        end
    elseif (tonumber(it.amt) or 1) > 1 then
        it.amt = it.amt - 1
    else
        G.RemoveItem(entry.grid, it.uid)
    end
end

function C.HealMate(helper, target)
    if not IsValid(helper) or not IsValid(target) then return false, "нет цели" end
    if helper == target then return false, "себя лечите обычными медикаментами" end
    if not helper:Alive() then return false, "вы мертвы" end
    if not target:Alive() then return false, "товарищ уже мёртв" end
    local range = math.Clamp(E.CV.coopHealRange:GetInt(), 60, 400)
    if helper:GetPos():DistToSqr(target:GetPos()) > range * range then
        return false, "слишком далеко (нужно " .. range .. ")"
    end
    local need = C.DiagnoseMate(target)
    if need == "ok" then return false, "у товарища всё в порядке" end
    local med = C.BestMed(helper, need)
    if not med then return false, "нет подходящего медикамента" end

    local st, TH = thStateOf(target)
    local healed, what = 0, med.kind
    if st then
        if need == "bleed_h" and TH then
            local mask = bit.bnot(TH.C_HEAVYBLEED or 2)
            for _, p in ipairs(PART_ORDER) do
                st.cond[p] = bit.band(tonumber(st.cond[p]) or 0, mask)
            end
            consumeMed(med, 40)
        elseif need == "bleed_l" and TH then
            local mask = bit.bnot(TH.C_BLEED or 1)
            for _, p in ipairs(PART_ORDER) do
                st.cond[p] = bit.band(tonumber(st.cond[p]) or 0, mask)
            end
            consumeMed(med, 25)
        elseif need == "fracture" and TH then
            local mask = bit.bnot(TH.C_FRACTURE or 4)
            for _, p in ipairs(PART_ORDER) do
                st.cond[p] = bit.band(tonumber(st.cond[p]) or 0, mask)
            end
            consumeMed(med, 30)
        else
            -- лечим самую побитую конечность
            local amount = math.max(10, tonumber(med.def.heal) or 40)
            local healedNow = 0
            for _ = 1, 3 do
                local worst, worstFrac = nil, 1.0
                for _, p in ipairs(PART_ORDER) do
                    local hp = tonumber(st.hp and st.hp[p]) or 0
                    local mx = math.max(1, (tonumber(st.max and st.max[p]) or 60) * (tonumber(st.cap and st.cap[p]) or 1))
                    local frac = hp / mx
                    if frac < worstFrac then worstFrac, worst = frac, p end
                end
                if not worst or worstFrac >= 0.999 then break end
                local hp = tonumber(st.hp[worst]) or 0
                local mx = math.max(1, (tonumber(st.max and st.max[worst]) or 60) * (tonumber(st.cap and st.cap[worst]) or 1))
                local add = math.min(amount, mx - hp)
                st.hp[worst] = hp + add
                healedNow = healedNow + add
                amount = amount - add
                if amount <= 0 then break end
            end
            healed = healedNow
            consumeMed(med, math.max(10, healedNow))
        end
        if TH and TH.Sync then pcall(TH.Sync, target) end
        if E.TM and E.TM.CaptureHealthState then
            local tprof = E.GetProfile(target)
            pcall(E.TM.CaptureHealthState, target, tprof)
        end
    else
        -- без Tarkov Health System: обычное HP
        local before = target:Health()
        target:SetHealth(math.min(target:GetMaxHealth(), before + (tonumber(med.def.heal) or 25)))
        healed = target:Health() - before
        consumeMed(med, 25)
    end

    if E.SyncPlayer then E.SyncPlayer(helper) end
    if E.SyncPlayer then E.SyncPlayer(target) end
    if E.Notify then
        E.Notify(helper, string.format("Помощь оказана: %s → %s (%s)", med.def.name or "медикамент", target:Nick(), what))
        E.Notify(target, string.format("%s оказал помощь: %s%s", helper:Nick(), med.def.name or "медикамент",
            healed > 0 and (" (+" .. math.floor(healed) .. " HP)") or ""))
    end
    helper:EmitSound("items/medshot4.wav", 60, 100, 0.5)
    target:EmitSound("items/medshot4.wav", 60, 100, 0.5)
    return true
end

net.Receive("ZDF_Ext_HelpMate", function(_, ply)
    if not IsValid(ply) then return end
    if E.CV.coopHealMate and not E.CV.coopHealMate:GetBool() then return end
    -- ближайший живой товарищ в радиусе
    local range = math.Clamp(E.CV.coopHealRange:GetInt(), 60, 400)
    local best, bestD = nil, range * range
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p ~= ply and p:Alive() then
            local d = ply:GetPos():DistToSqr(p:GetPos())
            if d <= bestD then best, bestD = p, d end
        end
    end
    if not best then
        if E.Notify then E.Notify(ply, "Рядом нет товарища — подойдите ближе.", "err") end
        return
    end
    local ok, why = C.HealMate(ply, best)
    if not ok and E.Notify then E.Notify(ply, "Помощь не удалась: " .. tostring(why), "err") end
end)

concommand.Add("zdf_coop_heal", function(ply)
    if not IsValid(ply) then return end
    net.Start("ZDF_Ext_HelpMate")
    net.Send(ply)
end)

-- Данные для HUD: HP товарищей и их состояние (раз в секунду, только в рейде)
timer.Create("ZDF_Ext_CoopMateVitals", 1, 0, function()
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) then
            p:SetNWInt("ZDF_HP", math.max(0, math.floor(p:Health())))
            p:SetNWInt("ZDF_MaxHP", math.max(1, math.floor(p:GetMaxHealth())))
            local need = p:Alive() and C.DiagnoseMate(p) or "dead"
            p:SetNWString("ZDF_Cond", need)
        end
    end
end)
