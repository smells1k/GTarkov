if not SERVER then return end
-- ============================================================================
--  GTarkov: Серверный контроллер обязательной тройки Sharktonic:
--    • Tarkov Health System (3821461534)
--    • Tarkov Consumables   (3857452012)
--    • Tarkov Inventory     (3857451387) — только ассеты, встроенный UI выкл.
--  • Удерживает tarkov_inventory_enabled 0 (ассеты 3857451387 смонтированы)
--  • Удерживает tarkov_health_sprint_damage 0 (правила хардкора GTarkov)
--  • Блокирует посторонние world-use взаимодействия в хабе (кроме ent_zdf_*)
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

local function enforceServerRules()
    if ConVarExists("tarkov_inventory_enabled") then
        local cv = GetConVar("tarkov_inventory_enabled")
        if cv and cv:GetBool() then RunConsoleCommand("tarkov_inventory_enabled", "0") end
    end
    if ConVarExists("tarkov_health_sprint_damage") then
        local cv = GetConVar("tarkov_health_sprint_damage")
        if cv and cv:GetFloat() ~= 0 then RunConsoleCommand("tarkov_health_sprint_damage", "0") end
    end
end

hook.Add("InitPostEntity", "ZDF_Ext_SharktonicSVInit", function()
    enforceServerRules()
    timer.Simple(0.5, enforceServerRules)
    timer.Simple(2.5, function()
        enforceServerRules()
        local hasTH = (TarkovHealth ~= nil) and "OK" or "no"
        local hasTC = (TarkovSupplies ~= nil) and "OK" or "no"
        local hasTI = (file and file.Exists("materials/tarkov_inventory/slot_fill.png", "GAME")) and "OK" or "no"
        if E.Dbg then
            E.Dbg(string.format("[GTarkov Sharktonic] Сервер (обязательная тройка): Health=%s, Consumables=%s, TI-assets=%s", hasTH, hasTC, hasTI))
        end
    end)
end)

timer.Create("ZDF_Ext_SharktonicSVGuard", 4, 0, enforceServerRules)

hook.Add("PlayerUse", "ZDF_Ext_SharktonicHubUseGuard", function(ply, ent)
    if not IsValid(ply) then return end
    if ply._zdfInHub or ply:GetNWBool("ZDF_InHub", false) then
        if not isGTarkovInteractable(ent) then return false end
    end
end)

concommand.Add("zdf_sharktonic_sv_status", function(ply)
    if IsValid(ply) and E.IsAdmin and not E.IsAdmin(ply) then return end
    local lines = {
        "[GTarkov Sharktonic SV — обязательная тройка]",
        "  TarkovHealth (3821461534) = " .. tostring(TarkovHealth ~= nil),
        "  TarkovSupplies (3857452012) = " .. tostring(TarkovSupplies ~= nil),
        "  TI-assets (3857451387) = " .. tostring(file and file.Exists("materials/tarkov_inventory/slot_fill.png", "GAME") or false),
        "  tarkov_inventory_enabled = " .. (ConVarExists("tarkov_inventory_enabled") and GetConVar("tarkov_inventory_enabled"):GetString() or "N/A"),
        "  tarkov_health_sprint_damage = " .. (ConVarExists("tarkov_health_sprint_damage") and GetConVar("tarkov_health_sprint_damage"):GetString() or "N/A"),
    }
    for _, ln in ipairs(lines) do
        print(ln)
        if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, ln) end
    end
end)
