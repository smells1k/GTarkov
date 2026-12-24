if not CLIENT then return end
-- ============================================================================
--  GTarkov: Клиентский контроллер обязательной тройки Sharktonic:
--    • Tarkov Health System (3821461534)
--    • Tarkov Consumables   (3857452012)
--    • Tarkov Inventory     (3857451387) — только ассеты, встроенный UI выкл.
--  • В главном меню хаба и при открытых окнах GTarkov временно скрывает
--    HUD Tarkov Health System (tarkov_health_hud_mode 0) и глушит визуальные /
--    бинд-хуки только этой тройки, чтобы не перекрывали интерфейс GTarkov.
--  • Не трогает сам GTarkov (ZDF_*/GTarkov*), ARC9 (ARC9_*) и прочие аддоны.
-- ============================================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.Sharktonic = E.Sharktonic or {}
local SK = E.Sharktonic

local cvControl = CreateClientConVar("zdf_sharktonic_control", "1", true, false,
    "Автоуправление HUD/биндами обязательной тройки Sharktonic в меню и UI GTarkov", 0, 1)

local VISUAL_EVENTS = {
    HUDPaint = true,
    HUDPaintBackground = true,
    PreDrawHUD = true,
    PostDrawHUD = true,
    PostRenderVGUI = true,
    DrawOverlay = true,
    RenderScreenspaceEffects = true,
    PostDrawScreenspaceEffects = true,
    PreDrawEffects = true,
    HUDDrawTargetID = true,
    HUDShouldDraw = true,
}

local BIND_EVENTS = {
    PlayerBindPress = true,
}

local ALL_EVENTS = {}
for k in pairs(VISUAL_EVENTS) do ALL_EVENTS[#ALL_EVENTS + 1] = k end
for k in pairs(BIND_EVENTS) do ALL_EVENTS[#ALL_EVENTS + 1] = k end

-- Только идентификаторы обязательной тройки: Health / Consumables (Supplies) / Inventory
local CORE_PATTERNS = {
    "tarkovhealth", "tarkov_health", "t_health",
    "tarkovsupplies", "tarkov_supplies",
    "tarkovconsumables", "tarkov_consumables",
    "tarkovinventory", "tarkov_inventory", "tarkov_inv",
}

local function isCoreSharktonicHook(id)
    local s = string.lower(tostring(id or ""))
    if s == "" then return false end
    if string.find(s, "zdf", 1, true) or string.find(s, "gtarkov", 1, true) or string.find(s, "arc9", 1, true) then return false end
    for _, pat in ipairs(CORE_PATTERNS) do
        if string.find(s, pat, 1, true) then return true end
    end
    return false
end

local function isPlayerInHubOrUI()
    local ply = LocalPlayer()
    if IsValid(E._HubPanel) and E._HubPanel:IsVisible() then return true end
    if IsValid(E._TarkovScreen) and E._TarkovScreen:IsVisible() then return true end
    if IsValid(E.InvFrame) and E.InvFrame:IsVisible() then return true end
    if IsValid(E._RaidFrame) and E._RaidFrame:IsVisible() then return true end
    if IsValid(E._ResultFrame) and E._ResultFrame:IsVisible() then return true end
    if IsValid(E._ModFrame) and E._ModFrame:IsVisible() then return true end
    if IsValid(E._HealthMedPicker) then return true end
    if IsValid(E._HubExitModal) then return true end
    for _, iw in pairs(E.InspectWindows or {}) do
        if IsValid(iw) then return true end
    end
    if IsValid(ply) and ply:GetNWBool("ZDF_InHub", false) then return true end
    return false
end
SK.ShouldHide = isPlayerInHubOrUI

SK._Wrapped = SK._Wrapped or {}
local wrapped = SK._Wrapped

local function makeWrapper(evName, origFn)
    local isVis = VISUAL_EVENTS[evName] or false
    local isBind = BIND_EVENTS[evName] or false
    return function(...)
        if not cvControl:GetBool() then
            return origFn(...)
        end
        if isPlayerInHubOrUI() and (isVis or isBind) then
            return
        end
        return origFn(...)
    end
end

function SK.ScanAndWrap()
    local tbl = hook.GetTable()
    if not istable(tbl) then return 0 end
    local newlyWrapped = 0
    for _, evName in ipairs(ALL_EVENTS) do
        local evTbl = tbl[evName]
        if istable(evTbl) then
            wrapped[evName] = wrapped[evName] or {}
            local wEv = wrapped[evName]
            for id, fn in pairs(evTbl) do
                if isfunction(fn) and isCoreSharktonicHook(id) and not wEv[id] then
                    wEv[id] = fn
                    hook.Add(evName, id, makeWrapper(evName, fn))
                    newlyWrapped = newlyWrapped + 1
                end
            end
        end
    end
    return newlyWrapped
end

function SK.RestoreAll()
    for evName, evMap in pairs(wrapped) do
        for id, origFn in pairs(evMap) do
            if isfunction(origFn) then hook.Add(evName, id, origFn) end
        end
        wrapped[evName] = {}
    end
end

local savedConVars = {}
local function setConVarTemp(name, hide, hideVal)
    if not ConVarExists(name) then return end
    local cv = GetConVar(name)
    if not cv then return end
    if hide then
        if savedConVars[name] == nil then
            local cur = cv:GetString()
            savedConVars[name] = (cur ~= hideVal) and cur or "1"
        end
        if cv:GetString() ~= hideVal then RunConsoleCommand(name, hideVal) end
    elseif savedConVars[name] ~= nil then
        RunConsoleCommand(name, savedConVars[name])
        savedConVars[name] = nil
    end
end

hook.Add("Think", "ZDF_Ext_SharktonicCLGuard", function()
    if not cvControl:GetBool() then return end
    setConVarTemp("tarkov_health_hud_mode", isPlayerInHubOrUI(), "0")
end)

hook.Add("InitPostEntity", "ZDF_Ext_SharktonicCLInit", function()
    SK.ScanAndWrap()
    timer.Simple(1.0, function() SK.ScanAndWrap() end)
    timer.Simple(3.0, function() SK.ScanAndWrap() end)
end)
timer.Create("ZDF_Ext_SharktonicCLScan", 4, 0, function() SK.ScanAndWrap() end)

hook.Add("ShutDown", "ZDF_Ext_SharktonicCLRestore", function()
    for name, origVal in pairs(savedConVars) do
        if ConVarExists(name) then RunConsoleCommand(name, origVal) end
    end
    savedConVars = {}
    SK.RestoreAll()
end)

concommand.Add("zdf_sharktonic_status", function()
    SK.ScanAndWrap()
    local total = 0
    print("══════ [GTarkov Sharktonic Control — обязательная тройка] ══════")
    print("zdf_sharktonic_control = " .. cvControl:GetString()
        .. " | hideNow = " .. tostring(isPlayerInHubOrUI()))
    for _, evName in ipairs(ALL_EVENTS) do
        local evMap = wrapped[evName]
        if evMap then
            local ids = {}
            for id in pairs(evMap) do ids[#ids + 1] = tostring(id) end
            if #ids > 0 then
                table.sort(ids)
                total = total + #ids
                print(string.format("  [%s] (%d): %s", evName, #ids, table.concat(ids, ", ")))
            end
        end
    end
    print("Итого перехвачено хуков тройки: " .. total)
    print("ConVar-ы обязательной тройки:")
    for _, nm in ipairs({ "tarkov_inventory_enabled", "tarkov_health_hud_mode", "tarkov_health_sprint_damage" }) do
        if ConVarExists(nm) then print("  " .. nm .. " = " .. GetConVar(nm):GetString()) end
    end
    print("════════════════════════════════════════════════════════════════")
end)
