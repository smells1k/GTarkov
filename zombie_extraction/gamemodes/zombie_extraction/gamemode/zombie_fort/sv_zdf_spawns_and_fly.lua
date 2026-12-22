-- ============================================================================
-- ZDF — РЕЖИМ ПОЛЁТА И СВОИ ТОЧКИ РЕСПАВНА (сервер)
--
--   zdf_fly           — вкл/выкл полёт (noclip) у вызывающего
--   zdf_setspawn      — добавить точку респавна там, где стоишь
--   zdf_spawnlist     — список точек карты
--   zdf_clearspawns   — удалить все точки карты
--   zdf_fly_admins_only 1 — полёт только админ/хост (0 = всем)
--
-- Точки хранятся в data/zdf_spawns/<карта>.txt и переживают рестарт.
-- Спавн игрока: если точки заданы — появляется в случайной из них.
-- Если точек НЕТ и дефолтный спавн «за картой» (пустота под ногами, как
-- на nmr rooftop) — игрок переносится на землю по навмешу.
-- Зомби спавнятся по земле (навмеш/рейкаст с проверкой опоры) — в воздух
-- и за карту не попадают (фикс Vector:IsInWorld в gamemode/init.lua).
-- ============================================================================
if not SERVER then return end

local cvAdminsOnly = CreateConVar("zdf_fly_admins_only", "1", { FCVAR_ARCHIVE, FCVAR_NOTIFY },
    "1 = zdf_fly только для админа/хоста, 0 = полёт всем игрокам")

local function Allowed(p)
    if not IsValid(p) then return false end
    if not cvAdminsOnly:GetBool() then return true end
    return p:IsAdmin() or p:IsListenServerHost()
end

-- ------------------------------------------------------------- ПОЛЁТ --------
concommand.Add("zdf_fly", function(p)
    if not IsValid(p) or not p:IsPlayer() then return end
    if not Allowed(p) then
        p:ChatPrint("[ZDF] Полёт разрешён только админам/хосту (zdf_fly_admins_only 0 — всем).")
        return
    end
    if p:GetMoveType() == MOVETYPE_NOCLIP then
        p._zdfFly = false
        p:SetMoveType(MOVETYPE_WALK)
        p:ChatPrint("[ZDF] Полёт: ВЫКЛ")
    else
        p._zdfFly = true
        p:SetMoveType(MOVETYPE_NOCLIP)
        p:ChatPrint("[ZDF] Полёт: ВКЛ")
    end
end, nil, "Переключить режим полёта (noclip)")

-- ------------------------------------------------- ТОЧКИ РЕСПАВНА -----------
local spawnCache = {}

local function MapFile()
    return "zdf_spawns/" .. game.GetMap() .. ".txt"
end

local function LoadSpawns()
    local map = game.GetMap()
    if spawnCache[map] then return spawnCache[map] end
    local t = { pts = {} }
    if file.Exists(MapFile(), "DATA") then
        local raw = file.Read(MapFile(), "DATA")
        local json = raw and util.JSONToTable(raw)
        if json and json.pts then t.pts = json.pts end
    end
    spawnCache[map] = t
    return t
end

local function SaveSpawns(t)
    file.CreateDir("zdf_spawns")
    file.Write(MapFile(), util.TableToJSON(t, true))
end

concommand.Add("zdf_setspawn", function(p)
    if not Allowed(p) then p:ChatPrint("[ZDF] Точки респавна задаёт админ/хост.") return end
    local t = LoadSpawns()
    local pos = p:GetPos()
    t.pts[#t.pts + 1] = { x = pos.x, y = pos.y, z = pos.z + 4, yaw = math.floor(p:EyeAngles().yaw) }
    SaveSpawns(t)
    p:ChatPrint("[ZDF] Точка респавна #" .. #t.pts .. " добавлена. Всего точек: " .. #t.pts)
end, nil, "Добавить точку респавна в месте, где стоишь")

concommand.Add("zdf_spawnlist", function(p)
    if not IsValid(p) or not p:IsPlayer() then return end
    local t = LoadSpawns()
    p:ChatPrint("[ZDF] Точек респавна на карте «" .. game.GetMap() .. "»: " .. #t.pts)
    for i, pt in ipairs(t.pts) do
        p:ChatPrint(string.format("  #%d: %.0f %.0f %.0f (yaw %d)", i, pt.x, pt.y, pt.z, pt.yaw or 0))
    end
end)

concommand.Add("zdf_clearspawns", function(p)
    if not Allowed(p) then p:ChatPrint("[ZDF] Только админ/хост.") return end
    local t = LoadSpawns()
    t.pts = {}
    SaveSpawns(t)
    p:ChatPrint("[ZDF] Все точки респавна карты удалены.")
end)

-- Под точкой должна быть твёрдая опора в пределах 300u («не в воздухе»)
local function HasGround(pos)
    local tr = util.TraceLine({
        start  = pos + Vector(0, 0, 4),
        endpos = pos - Vector(0, 0, 300),
        mask   = MASK_SOLID_BRUSHONLY,
    })
    return tr.Hit
end

-- Случайная точка НА ЗЕМЛЕ по навмешу рядом с живыми игроками
local function GroundPosNearPlayers()
    if not (navmesh and navmesh.IsLoaded and navmesh.IsLoaded()) then return nil end
    local plys = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() then plys[#plys + 1] = p end
    end
    if #plys == 0 then return nil end
    local areas = navmesh.Find(plys[math.random(#plys)]:GetPos(), 2200, 200, 200)
    local ok = {}
    for _, a in ipairs(areas or {}) do
        if a and not a:IsUnderwater() then
            local c = a:GetCenter()
            if HasGround(c) then ok[#ok + 1] = c + Vector(0, 0, 8) end
        end
    end
    if #ok == 0 then return nil end
    return ok[math.random(#ok)]
end

-- --------------------------------------------------- СПАВН ИГРОКА -----------
hook.Add("PostPlayerSpawn", "ZDF_CustomSpawnsAndFly", function(ply)
    if not IsValid(ply) then return end

    -- полёт сохраняется после респавна
    if ply._zdfFly then
        timer.Simple(0, function()
            if IsValid(ply) then ply:SetMoveType(MOVETYPE_NOCLIP) end
        end)
    end

    timer.Simple(0.05, function()
        if not IsValid(ply) or not ply:Alive() then return end

        local t = LoadSpawns()
        if #t.pts > 0 then
            local pt = t.pts[math.random(#t.pts)]
            -- точка могла «потерять» землю — ищем валидную
            if not HasGround(Vector(pt.x, pt.y, pt.z)) then
                local valid = {}
                for _, q in ipairs(t.pts) do
                    if HasGround(Vector(q.x, q.y, q.z)) then valid[#valid + 1] = q end
                end
                if #valid > 0 then pt = valid[math.random(#valid)] end
            end
            ply:SetPos(Vector(pt.x, pt.y, pt.z))
            ply:SetEyeAngles(Angle(0, pt.yaw or 0, 0))
            ply:SetVelocity(vector_origin)
            return
        end

        -- Своих точек нет: если дефолтный спавн «за картой» (пустота под
        -- ногами) — переносим игрока на землю по навмешу.
        local pos = ply:GetPos()
        if not HasGround(pos) then
            local gp = GroundPosNearPlayers()
            if gp then
                ply:SetPos(gp)
                ply:SetVelocity(vector_origin)
                ply:ChatPrint("[ZDF] Дефолтный спавн был за картой — перенесён на землю. Поставь свои точки: zdf_setspawn!")
            end
        end
    end)
end)

print("[ZDF] sv_zdf_spawns_and_fly.lua загружен: zdf_fly / zdf_setspawn / zdf_clearspawns")
