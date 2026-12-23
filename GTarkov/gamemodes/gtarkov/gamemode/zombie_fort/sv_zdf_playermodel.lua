-- ============================================================================
-- ZDF — СМЕНА МОДЕЛИ ИГРОКА (сервер)
--   zdf_model <путь>      — сменить модель (сохраняется между картами/рестартами)
--   zdf_model             — показать текущую модель
--   zdf_model_reset       — вернуть классовую модель
-- Примеры: zdf_model models/player/kleiner.mdl
--          zdf_model police.mdl          (сокращение: допишет models/player/)
--          zdf_model models/player/group01/male_07.mdl
-- По умолчанию разрешены только модели из models/player/ (у них есть
-- анимации игрока); zdf_model_any 1 (админ) снимает ограничение.
-- ============================================================================
if not SERVER then return end

local cvAny = CreateConVar("zdf_model_any", "0", { FCVAR_ARCHIVE },
    "0 = только модели из models/player/, 1 = любые .mdl (для админа/хоста)")

local pmCache = {}

local function DataFile(sid64) return "zdf_playermodels/" .. sid64 .. ".txt" end

local function LoadModel(sid64)
    if pmCache[sid64] == nil then
        pmCache[sid64] = (file.Exists(DataFile(sid64), "DATA") and file.Read(DataFile(sid64), "DATA")) or false
    end
    return pmCache[sid64]
end

local function SaveModel(sid64, mdl)
    file.CreateDir("zdf_playermodels")
    pmCache[sid64] = mdl
    file.Write(DataFile(sid64), mdl)
end

local function ValidModel(p, mdl)
    if not mdl or #mdl < 8 or not string.find(mdl, ".mdl", 1, true) then return false end
    if not file.Exists(mdl, "GAME") then return false end
    if not cvAny:GetBool() and not string.find(mdl, "models/player/", 1, true) then
        p:ChatPrint("[ZDF] Разрешены только модели из models/player/ (у них есть анимации игрока). Админ может снять ограничение: zdf_model_any 1")
        return false
    end
    return true
end

concommand.Add("zdf_model", function(p, _, args)
    if not IsValid(p) or not p:IsPlayer() then return end
    local sid = p:SteamID64() or "bot"
    local mdl = table.concat(args, " ")

    if mdl == "" then
        local cur = LoadModel(sid)
        p:ChatPrint(cur and ("[ZDF] Твоя модель: " .. cur) or
            "[ZDF] Модель не задана. Примеры:\n  zdf_model models/player/kleiner.mdl\n  zdf_model police.mdl\n  zdf_model models/player/group01/male_07.mdl")
        return
    end

    mdl = string.Trim(string.lower(mdl))
    -- короткая форма «police.mdl» дописывается до models/player/police.mdl
    if not string.find(mdl, "^models/") then mdl = "models/player/" .. mdl end

    if not ValidModel(p, mdl) then
        p:ChatPrint("[ZDF] Модель «" .. mdl .. "» не найдена в файлах игры/аддонов.")
        return
    end

    SaveModel(sid, mdl)
    p:SetModel(mdl)
    p:ChatPrint("[ZDF] Модель изменена: " .. mdl .. " (сохранена; сброс: zdf_model_reset)")
end, nil, "Сменить модель игрока: zdf_model <путь к .mdl>")

concommand.Add("zdf_model_reset", function(p)
    if not IsValid(p) or not p:IsPlayer() then return end
    local sid = p:SteamID64() or "bot"
    pmCache[sid] = false
    if file.Exists(DataFile(sid), "DATA") then file.Delete(DataFile(sid)) end
    p:ChatPrint("[ZDF] Модель сброшена — вернулась классовая.")
end)

-- Применяем после спавна (0.1с — позже, чем гейммод ставит классовую модель)
hook.Add("PostPlayerSpawn", "ZDF_CustomPlayerModel", function(p)
    if not IsValid(p) then return end
    local m = LoadModel(p:SteamID64() or "bot")
    if not m then return end
    timer.Simple(0.1, function()
        if IsValid(p) and p:Alive() then p:SetModel(m) end
    end)
end)

print("[ZDF] sv_zdf_playermodel.lua загружен: zdf_model <путь> — смена модели игрока")
