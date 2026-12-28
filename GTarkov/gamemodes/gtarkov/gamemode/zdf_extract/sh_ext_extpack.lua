-- ═══════════════════════════════════════════════════════════════════════════
--  МОСТ GTarkov <-> Tarkov Pack (sharktonic): Movement / Animations / Voice Lines
--  Задача: пак работает, но НЕ отбирает контроль у режима.
--  Всё переключаемо конварами, без пака — просто ничего не делает.
-- ═══════════════════════════════════════════════════════════════════════════
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
E = E or ZDF.Extract

E.ExtPack = E.ExtPack or {}

-- Определяем пак по его же конварам (все FCVAR_REPLICATED, видны обеим сторонам)
function E.ExtPack.HasMove()
    return ConVarExists("tarkov_move_enabled") and istable(TarkovMovement)
end
function E.ExtPack.HasAnims()
    return ConVarExists("tarkov_anims_prone")
end
function E.ExtPack.HasVL()
    return ConVarExists("tarkov_voicelines_allow")
end
function E.ExtPack.HasHealth()
    return ConVarExists("tarkov_health_enabled") or (istable(TarkovHealth))
end

function E.ExtPack.Describe()
    local t = {}
    if E.ExtPack.HasMove() then t[#t + 1] = "Movement" end
    if E.ExtPack.HasAnims() then t[#t + 1] = "Animations" end
    if E.ExtPack.HasVL() then t[#t + 1] = "VoiceLines" end
    if #t == 0 then return "Tarkov Pack не найден" end
    return table.concat(t, " + ")
end

-- ── КЛИЕНТ: прячем HUD пака в меню/хабе ───────────────────────────────────
if CLIENT then
    -- У Movement/Health свои виджеты (полосы стамины, манекен, подсказки), и им
    -- всё равно, что игрок в меню. Конваров «спрятать HUD» у них нет, поэтому
    -- временно снимаем их HUDPaint-хуки и возвращаем при выходе в рейд.
    local cvHide = CreateClientConVar("zdf_ext_pack_hud", "1", true, false,
        "Прятать HUD Tarkov Pack в меню/бункере")

    local EVENTS = { "HUDPaint", "PreDrawHUD", "PostDrawHUD" }
    local saved = {}
    local hidden = false

    -- movement обрабатывается его же конваром tarkov_move_hud, хуки не трогаем
    local SKIP = { "invent", "window", "menu", "screen", "shop", "trader", "movement" }

    local function IsPackHook(name)
        local n = string.lower(tostring(name))
        if not string.find(n, "tarkov", 1, true) then return false end
        if string.find(n, "zdf", 1, true) then return false end
        for _, w in ipairs(SKIP) do
            if string.find(n, w, 1, true) then return false end
        end
        return true
    end

    -- ВАЖНО: E.ClientState.inBunker инициализируется один раз при загрузке Lua и
    -- никем не обновляется. Если клиент стартовал в бункере, там он и оставался
    -- true даже в рейде - из-за этого гейт считал рейд «хабом» и глушил HUD
    -- Tarkov Movement НАВСЕГДА. Смотрим только живые признаки.
    local function InHub()
        local ply = LocalPlayer()
        if IsValid(ply) and ply:GetNWBool("ZDF_InHub", false) then return true end
        if E.IsBunkerMap and E.IsBunkerMap() then return true end
        return false
    end

    local function ApplyHide(hide)
        local tbl = hook.GetTable()
        for _, ev in ipairs(EVENTS) do
            local list = tbl[ev] or {}
            saved[ev] = saved[ev] or {}
            if hide then
                local names = {}
                for name in pairs(list) do
                    if IsPackHook(name) then names[#names + 1] = name end
                end
                for _, name in ipairs(names) do
                    if not saved[ev][name] then saved[ev][name] = list[name] end
                    hook.Remove(ev, name)
                end
            else
                for name, fn in pairs(saved[ev]) do
                    if list[name] == nil then hook.Add(ev, name, fn) end
                end
                saved[ev] = {}
            end
        end
    end

    -- HUD Tarkov Movement (манекен стойки + полосы + шум) управляется его же
    -- клиентским конваром tarkov_move_hud (cl_move.lua:12). Это чистый путь:
    -- запоминаем значение игрока и возвращаем его в рейде.
    -- Значение храним в СВОЁМ архивном конваре: SetInt(0) для tarkov_move_hud
    -- сохранялось в конфиг клиента, и после перезапуска игры HUD оставался
    -- выключенным навсегда (наша же ошибка из 5.9.28).
    local savedCv = CreateClientConVar("zdf_ext_pack_hud_saved", "", true, false,
        "Сохранённое значение tarkov_move_hud до скрытия HUD в хабе")
    local movHidden = false
    local healedOnce = false
    local function SetMovementHud(hide)
        local cv = GetConVar("tarkov_move_hud")
        if not cv then return end
        local saved = tonumber(savedCv:GetString() or "")
        if hide then
            local cur = cv:GetInt()
            if cur ~= 0 then
                savedCv:SetString(tostring(cur))
                cv:SetInt(0)
            end
            movHidden = true
        else
            if movHidden then
                local want = (saved and saved > 0) and saved or 1
                if cv:GetInt() ~= want then cv:SetInt(want) end
                movHidden = false
            elseif not healedOnce and saved and saved > 0 and cv:GetInt() == 0 then
                -- подчищаем «навсегда 0», оставшийся от прошлых версий/перезапусков
                cv:SetInt(saved)
            end
            healedOnce = true
        end
    end

    timer.Create("ZDF_ExtPack_HudGate", 0.5, 0, function()
        local on = cvHide:GetBool()
        local hide = on and InHub() and true or false
        SetMovementHud(hide)
        if hide then
            ApplyHide(true)          -- добиваем прочие HUD-хуки пака, если такие есть
        elseif hidden then
            ApplyHide(false)
        end
        hidden = hide
    end)

    return
end

-- ── Наши конвары ──────────────────────────────────────────────────────────
local cvControl  = CreateConVar("zdf_ext_move_control", "1", FCVAR_ARCHIVE,
    "GTarkov управляет Tarkov Movement: бункер, стамина, падения", 0, 1)
local cvBunker   = CreateConVar("zdf_ext_move_bunker", "1", FCVAR_ARCHIVE,
    "В бункере/меню выключать движение и упор лёжа из пака", 0, 1)
local cvNoFall   = CreateConVar("zdf_ext_nofall", "1", FCVAR_ARCHIVE,
    "Не считать падением телепорт/спавн после деплоя (3 с) — иначе пак ломает ноги", 0, 1)
local cvStamLink = CreateConVar("zdf_ext_stam_link", "1", FCVAR_ARCHIVE,
    "Голод/вода/перевес режут максимальную стамину пака", 0, 1)
local cvVLHub    = CreateConVar("zdf_ext_vl_hub", "0", FCVAR_ARCHIVE,
    "Запрещать голосовые/жесты в бункере (0 = не трогать)", 0, 1)

E.ExtPack.cvControl, E.ExtPack.cvBunker = cvControl, cvBunker
E.ExtPack.cvNoFall, E.ExtPack.cvStamLink = cvNoFall, cvStamLink
E.ExtPack.cvVLHub = cvVLHub

-- ── 1. Режим карты: в бункере пак молчит ───────────────────────────────────
local lastBunkerState = nil
local function ApplyPackMapState()
    if not cvControl:GetBool() then return end
    local bunker = E.IsBunkerMap and E.IsBunkerMap() or false
    if bunker == lastBunkerState then return end
    lastBunkerState = bunker
    local rest = bunker and cvBunker:GetBool()

    local cvMove = GetConVar("tarkov_move_enabled")
    if cvMove then cvMove:SetInt(rest and 0 or 1) end
    local cvProne = GetConVar("tarkov_anims_prone")
    if cvProne then cvProne:SetInt(rest and 0 or 1) end
    if cvVLHub:GetBool() then
        local cvVL = GetConVar("tarkov_voicelines_allow")
        if cvVL then cvVL:SetInt(rest and 0 or 1) end
    end
    if E.Dbg then
        E.Dbg(string.format("Tarkov Pack [%s]: бункер=%s, движение=%s",
            E.ExtPack.Describe(), tostring(bunker), tostring(not rest)))
    end
end

timer.Create("ZDF_ExtPack_MapState", 2, 0, ApplyPackMapState)
hook.Add("InitPostEntity", "ZDF_ExtPack_MapState", ApplyPackMapState)
hook.Add("OnGamemodeLoaded", "ZDF_ExtPack_MapState", function() timer.Simple(1, ApplyPackMapState) end)

-- ── 2. Падения после деплоя/эвакуации не калечат ──────────────────────────
function E.ExtPack.Grace(ply, secs)
    if not IsValid(ply) then return end
    ply._zdfFallGrace = CurTime() + (secs or 3)
end

hook.Add("OnPlayerHitGround", "ZDF_ExtPack_FallGrace", function(ply)
    if not cvNoFall:GetBool() or not IsValid(ply) then return end
    if (ply._zdfFallGrace or 0) > CurTime() then return true end
end)

hook.Add("EntityTakeDamage", "ZDF_ExtPack_FallGrace", function(ent, dmg)
    if not cvNoFall:GetBool() then return end
    if not (IsValid(ent) and ent:IsPlayer()) then return end
    if (ent._zdfFallGrace or 0) > CurTime() and (dmg:IsFallDamage() or dmg:GetDamageType() == DMG_CRUSH) then
        return true
    end
end)

-- Переключение карт и респавн — тоже даём грацию (спавн бывает над землёй)
hook.Add("PlayerSpawn", "ZDF_ExtPack_SpawnGrace", function(ply)
    E.ExtPack.Grace(ply, 2)
end)

-- ── 3. Голод/вода/перевес -> максимальная стамина пака ────────────────────
-- Пак считает MaxStamina = 100 + tm_stam_bonus. Бонус пишем только отрицательным,
-- чтобы ничего не «абузить», и только в рейде.
timer.Create("ZDF_ExtPack_Stamina", 1, 0, function()
    if not cvControl:GetBool() or not cvStamLink:GetBool() then return end
    if not E.ExtPack.HasMove() then return end
    if E.IsBunkerMap and E.IsBunkerMap() then return end
    local wMaxCv = E.CV and E.CV.weightMax or nil
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() and ply._zdfInHub == false and not ply._zdfSpectating then
            local hunger = math.Clamp(ply:GetNWFloat("ZDF_Hunger", 100), 0, 100)
            local water  = math.Clamp(ply:GetNWFloat("ZDF_Water", 100), 0, 100)
            local weight = ply:GetNWFloat("ZDF_Weight", 0)
            local wMax   = math.max(10, wMaxCv and wMaxCv:GetFloat() or 60)
            local pen = 0
            if hunger < 60 then pen = pen + (60 - hunger) * 0.42 end   -- до −25
            if water  < 60 then pen = pen + (60 - water)  * 0.42 end   -- до −25
            if weight > wMax * 0.9 then pen = pen + math.min(15, (weight - wMax * 0.9) * 1.6) end
            local bonus = -math.Clamp(math.floor(pen), 0, 35)
            if math.abs(ply:GetNW2Float("tm_stam_bonus", 0) - bonus) >= 1 then
                ply:SetNW2Float("tm_stam_bonus", bonus)
            end
        end
    end
end)

-- ── 4. Диагностика ────────────────────────────────────────────────────────
concommand.Add("zdf_pack_status", function(ply)
    local lines = {
        "Tarkov Pack: " .. E.ExtPack.Describe(),
        "Карта-бункер: " .. tostring(E.IsBunkerMap and E.IsBunkerMap() or false),
        "Control=" .. cvControl:GetInt() .. " Bunker=" .. cvBunker:GetInt() ..
            " NoFall=" .. cvNoFall:GetInt() .. " StamLink=" .. cvStamLink:GetInt(),
    }
    for _, name in ipairs({ "tarkov_move_enabled", "tarkov_move_feel", "tarkov_move_speeds",
                            "tarkov_move_stamina", "tarkov_move_inertia", "tarkov_anims_prone",
                            "tarkov_voicelines_allow" }) do
        local cv = GetConVar(name)
        lines[#lines + 1] = string.format("  %s = %s", name, cv and cv:GetString() or "нет")
    end
    for _, l in ipairs(lines) do
        if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, l) else print(l) end
    end
end)
