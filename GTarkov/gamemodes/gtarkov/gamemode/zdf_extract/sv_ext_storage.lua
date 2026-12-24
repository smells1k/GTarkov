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
    return prof
end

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
    local out = util.TableToJSON(prof, true)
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

function E.WipeAllProfiles()
    ensureDirs()
    for _, fn in ipairs(file.Find(PLY_DIR .. "/*.json", "DATA") or {}) do
        file.Delete(PLY_DIR .. "/" .. fn)
    end
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) then
            local prof = G.MakeStarterProfile()
            E.Profiles[p] = prof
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
