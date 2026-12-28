if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

local ROOT_DIR = "zdf_raid"
local PLY_DIR  = ROOT_DIR .. "/players"

E.Profiles = E.Profiles or {}

local function ensureDirs()
    file.CreateDir(ROOT_DIR)
    file.CreateDir(PLY_DIR)
end

local function playerPath(sid64)
    return PLY_DIR .. "/" .. tostring(sid64) .. ".json"
end

local function mapFile(prefix, mapName)
    local m = E.NormalizeMapName(mapName or game.GetMap())
    if m == "" then m = "unknown" end
    return ROOT_DIR .. "/" .. prefix .. "_" .. m .. ".json"
end

function E.LoadProfile(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return nil end
    local sid = ply:SteamID64()
    if ply:IsBot() or not sid then
        local prof = G.MakeStarterProfile()
        E.Profiles[ply] = prof
        return prof
    end
    ensureDirs()
    local p = playerPath(sid)
    local prof
    if file.Exists(p, "DATA") then
        local raw = util.JSONToTable(file.Read(p, "DATA") or "")
        prof = G.SanitizeProfile(raw)
    else
        prof = G.MakeStarterProfile()
    end
    E.Profiles[ply] = prof
    if E.Quests and E.Quests.EnsureProfileFields then E.Quests.EnsureProfileFields(prof) end
    ply:SetNWInt("ZDF_Cash", prof.cash or 0)
    ply:SetNWInt("ZDF_XP", prof.xp or 0)
    ply:SetNWInt("ZDF_Level", prof.level or 1)
    -- сразу привязываем общий схрон (иначе до таймера успеют записать в пустую копию)
    if E.Coop and E.Coop.BindSharedStash then pcall(E.Coop.BindSharedStash, ply) end
    return prof
end

-- Игрок, который только зашёл (или после вайпа), ещё НЕ в рейде: он в хебе/меню.
-- Без этого клиентский HUD (полосы HP, манекен, подсказки) висел поверх главного меню.
hook.Add("PlayerInitialSpawn", "ZDF_Ext_HubFlag", function(ply)
    timer.Simple(0.2, function()
        if not IsValid(ply) or not ply:IsPlayer() then return end
        if E.IsBunkerMap and E.IsBunkerMap() then
            ply._zdfInHub = true
            ply:SetNWBool("ZDF_InHub", true)
        elseif ply._zdfInHub == nil then
            ply._zdfInHub = true
            ply:SetNWBool("ZDF_InHub", true)
        end
    end)
end)

function E.GetProfile(ply)
    if not IsValid(ply) then return nil end
    if not E.Profiles[ply] then return E.LoadProfile(ply) end
    return E.Profiles[ply]
end

function E.SaveProfile(ply)
    if not IsValid(ply) or ply:IsBot() then return false end
    local sid = ply:SteamID64()
    if not sid then return false end
    local prof = E.Profiles[ply]
    if not prof then return false end
    local inSafe = E.IsSafeHub and E.IsSafeHub(ply) or false
    -- В безопасном хабе/бункере источником истины является регенерируемый prof.hunger/prof.water (а не тик траты TarkovHealth!)
    if not inSafe and E.TM and E.TM.PullSurvivalFromTH then E.TM.PullSurvivalFromTH(ply, prof) end
    -- Фиксируем актуальное состояние HP, конечностей и таймеров эффектов при сохранении в хабе/бункере или после эвакуации
    -- (в хабе не перезаписываем сохранённый thState, пока ApplyHealthState ещё не восстановил его после захода!)
    if E.TM and E.TM.CaptureHealthState and ply:Alive() and ((inSafe and (ply._zdfThEffectsRestored or not prof.thState)) or ply._zdfExtracted) then
        pcall(E.TM.CaptureHealthState, ply, prof)
    end
    -- Сохраняем ВСЕ текущие патроны игрока (включая кастомные калибры CS:S, M9K:R, ARC9, MW, TacRP)
    if ply:Alive() then
        if E.CaptureWeaponClips then E.CaptureWeaponClips(ply) end
        prof.ammo = {}
        local ammoTbl = ply.GetAmmo and ply:GetAmmo() or nil
        if istable(ammoTbl) then
            for id, amt in pairs(ammoTbl) do
                local name = game.GetAmmoName(id)
                if isstring(name) and name ~= "" and name ~= "none" and amt and amt > 0 then
                    prof.ammo[name] = math.Clamp(math.floor(amt), 0, 999)
                end
            end
        else
            for _, name in ipairs({ "Pistol", "357", "SMG1", "Buckshot", "AR2", "XBowBolt", "RPG_Round", "Grenade", "SniperPenetratedRound", "css_9mm", "css_45acp", "css_57mm", "css_50ae", "css_357sig", "css_buckshot", "css_556mm", "css_762mm", "css_556box", "css_338mag" }) do
                local id = game.GetAmmoID(name)
                if id and id >= 0 then
                    local cnt = ply:GetAmmoCount(id)
                    if cnt > 0 then prof.ammo[name] = math.min(999, cnt) end
                end
            end
        end
    end
    ensureDirs()
    -- Если схрон общий, prof.stash - это ссылка на общую сетку. В файл игрока
    -- её содержимое писать нельзя (дубли данных и «воскрешение» вещей при
    -- переключении режима). Отдаём копию с пустым схроном.
    local saveProf = prof
    if E.Coop and E.Coop.SharedStashEnabled and E.Coop.SharedStashEnabled() then
        saveProf = table.Copy(prof)
        local st = prof.stash
        saveProf.stash = G.NewGrid(st and st.w or 10, st and st.h or 30)
    end
    local out = util.TableToJSON(saveProf, true)
    if not out then return false end
    file.Write(playerPath(sid), out)
    ply:SetNWInt("ZDF_Cash", prof.cash or 0)
    ply:SetNWInt("ZDF_XP", prof.xp or 0)
    ply:SetNWInt("ZDF_Level", prof.level or 1)
    return true
end

function E.SaveMapPoints(prefix, list, mapName)
    ensureDirs()
    file.Write(mapFile(prefix, mapName), util.TableToJSON(list or {}, true))
end

function E.LoadMapPoints(prefix, mapName)
    local p = mapFile(prefix, mapName)
    if not file.Exists(p, "DATA") then return {} end
    local t = util.JSONToTable(file.Read(p, "DATA") or "")
    return istable(t) and t or {}
end

-- Полный сброс здоровья игрока к максимуму (Tarkov Health) + еда/вода/стамина.
function E.ResetHealth(ply, prof)
    if not IsValid(ply) then return end
    prof = prof or (E.Profiles and E.Profiles[ply])
    ply._zdfPoisonRec = nil
    ply._zdfStimUntil = nil
    ply._zdfThEffectsRestored = nil
    ply._zdfSurvRestored = nil
    if E.TM and E.TM.HealFullForBunker then
        pcall(E.TM.HealFullForBunker, ply)
    end
    if ply.TH and istable(ply.TH.cap) then
        for k in pairs(ply.TH.cap) do ply.TH.cap[k] = 1 end
    end
    if prof then
        prof.stamina = 100
        prof.hunger = 100
        prof.water = 100
    end
    if ply:Alive() then
        ply:SetHealth(ply:GetMaxHealth())
        ply:SetArmor(math.max(0, ply:GetArmor()))
    end
    local TH = TarkovHealth
    if TH then
        if TH.Sync then pcall(TH.Sync, ply) end
        if TH.SetSurvival then pcall(TH.SetSurvival, ply, 100, 100) end
    end
    if E.TM and E.TM.CaptureHealthState and prof then pcall(E.TM.CaptureHealthState, ply, prof) end
    if E.SyncPlayer then pcall(E.SyncPlayer, ply) end
    if E.SaveProfile then pcall(E.SaveProfile, ply) end
end

concommand.Add("zdf_health_reset", function(ply, _, args)
    local target = string.lower(args and args[1] or "")
    local list = {}
    if target == "all" then
        for _, p in ipairs(player.GetAll()) do list[#list + 1] = p end
    elseif target == "" then
        list = { ply }
    else
        for _, p in ipairs(player.GetAll()) do
            if string.find(string.lower(p:Nick()), target, 1, true) or p:SteamID64() == target then
                list[#list + 1] = p
            end
        end
    end
    if #list == 0 then
        if IsValid(ply) then E.Notify(ply, "Кого лечить-то? zdf_health_reset all | ник | steamid64", "err") end
        return
    end
    for _, p in ipairs(list) do
        if IsValid(p) then E.ResetHealth(p) end
    end
    local msg = "Здоровье восстановлено: " .. #list .. " игр."
    if IsValid(ply) then E.Notify(ply, msg, "ok") else print("[ZDF] " .. msg) end
end)

function E.WipeAllProfiles()
    ensureDirs()
    -- КООП: обнуляем и общий схрон
    if file.Exists("zdf_raid/shared_stash.json", "DATA") then
        file.Delete("zdf_raid/shared_stash.json")
    end
    if E.Coop and E.Coop.ResetStash then E.Coop.ResetStash() end
    for _, fn in ipairs(file.Find(PLY_DIR .. "/*.json", "DATA") or {}) do
        file.Delete(PLY_DIR .. "/" .. fn)
    end
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) then
            local prof = G.MakeStarterProfile()
            E.Profiles[p] = prof
            -- ПОЛНЫЙ сброс: здоровье по всем частям, кровотечения, переломы,
            -- еда/вода и стамина. Без этого Tarkov Health оставался с прошлого раза.
            E.ResetHealth(p, prof)
            p:SetNWInt("ZDF_Cash", prof.cash)
            if E.SyncWeapons then E.SyncWeapons(p) end
            if E.SyncArmor then E.SyncArmor(p) end
            if E.SyncPlayer then E.SyncPlayer(p) end
            E.SaveProfile(p)
        end
    end
end

-- Совместимость с zdl (платные оружейные спавнеры / сундуки)
ZDF.Economy = ZDF.Economy or {}
function ZDF.Economy.GetCash(ply)
    local prof = E.GetProfile(ply)
    return prof and prof.cash or 0
end
function ZDF.Economy.SetCash(ply, val)
    local prof = E.GetProfile(ply)
    if not prof then return end
    prof.cash = math.max(0, math.floor(tonumber(val) or 0))
    ply:SetNWInt("ZDF_Cash", prof.cash)
end
function ZDF.Economy.AddCash(ply, delta)
    local prof = E.GetProfile(ply)
    if not prof then return end
    prof.cash = math.max(0, prof.cash + math.floor(tonumber(delta) or 0))
    ply:SetNWInt("ZDF_Cash", prof.cash)
end

hook.Add("PlayerDisconnected", "ZDF_Ext_SaveOnLeave", function(ply)
    if (E.IsSafeHub and E.IsSafeHub(ply)) or E.IsBunkerMap() or ply._zdfExtracted then
        E.SaveProfile(ply)
    end
    E.Profiles[ply] = nil
end)

hook.Add("ShutDown", "ZDF_Ext_SaveOnShutdown", function()
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and ((E.IsSafeHub and E.IsSafeHub(p)) or E.IsBunkerMap() or p._zdfExtracted) then
            E.SaveProfile(p)
        end
    end
end)
