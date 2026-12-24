if not SERVER then return end
-- ============================================================================
--  GTarkov: Серверный контроллер коллекции Sharktonic’s Tarkov Pack (3822486877)
--  • Удерживает tarkov_inventory_enabled 0 (ассеты 3857451387 смонтированы)
--  • Удерживает tarkov_health_sprint_damage 0 (правила хардкора GTarkov)
--  • При zdf_movement_source "gtarkov" (по умолчанию) полностью отключает
--    серверные хуки Tarkov Movement (SetupMove/Move/FinishMove/StartCommand/Think),
--    чтобы его стамина, инерция и скорость НЕ перекрывали стамину GTarkov!
--  • При zdf_movement_source "sharktonic" отдаёт движение/стамину Tarkov Movement.
-- ============================================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.Sharktonic = E.Sharktonic or {}
local SK = E.Sharktonic

local function isGTarkovInteractable(ent)
    if not IsValid(ent) then return false end
    local cls = string.lower(ent:GetClass() or "")
    if string.StartWith(cls, "ent_zdf_") then return true end
    if ent:GetNWBool("ZDF_Chest", false) then return true end
    if ent:GetNWBool("ZDF_ExtractZone", false) then return true end
    return false
end
SK.IsGTarkovEnt = isGTarkovInteractable

function SK.UseSharktonicMovement()
    local mode = string.lower(string.Trim((E.CV and E.CV.movementSource and E.CV.movementSource:GetString()) or "gtarkov"))
    return mode == "sharktonic"
end

local function isMovementHook(id)
    local s = string.lower(tostring(id or ""))
    if s == "" then return false end
    if string.find(s, "zdf", 1, true) or string.find(s, "gtarkov", 1, true) or string.find(s, "arc9", 1, true) then return false end
    -- Не трогаем звуки снаряжения (TarkovSounds_GearMove)!
    if string.find(s, "tarkovsounds", 1, true) then return false end
    if string.find(s, "tarkovmovement", 1, true) or string.find(s, "tarkov_move", 1, true)
       or string.find(s, "tmove", 1, true) or string.find(s, "t_move", 1, true) then
        return true
    end
    return false
end

local SV_MOVE_EVENTS = { "SetupMove", "Move", "FinishMove", "StartCommand", "PlayerPostThink", "PlayerTick", "Think", "KeyPress", "PlayerSpawn" }
SK._WrappedSV = SK._WrappedSV or {}
local wrappedSV = SK._WrappedSV

function SK.ScanAndWrapServer()
    local tbl = hook.GetTable()
    if not istable(tbl) then return 0 end
    local n = 0
    for _, ev in ipairs(SV_MOVE_EVENTS) do
        local evTbl = tbl[ev]
        if istable(evTbl) then
            wrappedSV[ev] = wrappedSV[ev] or {}
            for id, fn in pairs(evTbl) do
                if isfunction(fn) and isMovementHook(id) and not wrappedSV[ev][id] then
                    wrappedSV[ev][id] = fn
                    local orig = fn
                    hook.Add(ev, id, function(...)
                        if not SK.UseSharktonicMovement() then return end
                        return orig(...)
                    end)
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function enforceServerRules()
    if ConVarExists("tarkov_inventory_enabled") then
        local cv = GetConVar("tarkov_inventory_enabled")
        if cv and cv:GetBool() then RunConsoleCommand("tarkov_inventory_enabled", "0") end
    end
    if ConVarExists("tarkov_health_sprint_damage") then
        local cv = GetConVar("tarkov_health_sprint_damage")
        if cv and cv:GetFloat() ~= 0 then RunConsoleCommand("tarkov_health_sprint_damage", "0") end
    end
    -- Если есть стандартный enable-convar у Tarkov Movement — синхронизируем с zdf_movement_source!
    local wantMove = SK.UseSharktonicMovement() and "1" or "0"
    for _, nm in ipairs({ "tarkov_movement_enabled", "tarkov_move_enabled", "tm_enabled" }) do
        if ConVarExists(nm) then
            local cv = GetConVar(nm)
            if cv and cv:GetString() ~= wantMove then RunConsoleCommand(nm, wantMove) end
        end
    end
    for _, nm in ipairs({ "tarkov_interaction_enabled", "tarkov_interact_enabled" }) do
        if ConVarExists(nm) then
            local cv = GetConVar(nm)
            if cv and cv:GetBool() then RunConsoleCommand(nm, "0") end
        end
    end
    SK.ScanAndWrapServer()
end

hook.Add("InitPostEntity", "ZDF_Ext_SharktonicSVInit", function()
    enforceServerRules()
    timer.Simple(0.5, enforceServerRules)
    timer.Simple(2.5, function()
        enforceServerRules()
        local hasTH = (TarkovHealth ~= nil) and "OK" or "no"
        local hasTC = (TarkovSupplies ~= nil) and "OK" or "no"
        local hasTI = (file and file.Exists("materials/tarkov_inventory/slot_fill.png", "GAME")) and "OK" or "no"
        local moveSrc = SK.UseSharktonicMovement() and "sharktonic" or "gtarkov"
        print(string.format("[GTarkov Sharktonic] Сервер: Health=%s, Consumables=%s, TI-assets=%s, Movement=%s", hasTH, hasTC, hasTI, moveSrc))
    end)
end)

timer.Create("ZDF_Ext_SharktonicSVGuard", 4, 0, enforceServerRules)

hook.Add("PlayerUse", "ZDF_Ext_SharktonicHubUseGuard", function(ply, ent)
    if not IsValid(ply) then return end
    if ply._zdfInHub or ply:GetNWBool("ZDF_InHub", false) then
        if not isGTarkovInteractable(ent) then return false end
    end
end)

hook.Add("ShutDown", "ZDF_Ext_SharktonicSVRestore", function()
    for ev, map in pairs(wrappedSV) do
        for id, orig in pairs(map) do
            if isfunction(orig) then hook.Add(ev, id, orig) end
        end
        wrappedSV[ev] = {}
    end
end)

concommand.Add("zdf_sharktonic_sv_status", function(ply)
    if IsValid(ply) and E.IsAdmin and not E.IsAdmin(ply) then return end
    SK.ScanAndWrapServer()
    local lines = {
        "[GTarkov Sharktonic SV]",
        "  zdf_movement_source = " .. tostring((E.CV and E.CV.movementSource and E.CV.movementSource:GetString()) or "gtarkov"),
        "  TarkovHealth = " .. tostring(TarkovHealth ~= nil),
        "  TarkovSupplies = " .. tostring(TarkovSupplies ~= nil),
        "  tarkov_inventory_enabled = " .. (ConVarExists("tarkov_inventory_enabled") and GetConVar("tarkov_inventory_enabled"):GetString() or "N/A"),
        "  tarkov_health_sprint_damage = " .. (ConVarExists("tarkov_health_sprint_damage") and GetConVar("tarkov_health_sprint_damage"):GetString() or "N/A"),
    }
    for _, ev in ipairs(SV_MOVE_EVENTS) do
        local m = wrappedSV[ev]
        if m then
            local ids = {}
            for id in pairs(m) do ids[#ids + 1] = tostring(id) end
            if #ids > 0 then lines[#lines + 1] = string.format("  [SV %s]: %s", ev, table.concat(ids, ", ")) end
        end
    end
    for _, ln in ipairs(lines) do
        print(ln)
        if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, ln) end
    end
end)
