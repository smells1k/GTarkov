if not CLIENT then return end
-- ============================================================================
--  GTarkov: Клиентский контроллер коллекции Sharktonic’s Tarkov Pack (3822486877)
--  • Перехватывает визуальные и ввод/movement хуки сторонних Tarkov-аддонов
--    (вкл. SetupMove / Move / FinishMove / StartCommand / PreDrawHUD / PostRenderVGUI).
--  • В главном меню хаба и при открытых окнах GTarkov глушит чужие HUD / оверлеи /
--    наклоны / стамину.
--  • При zdf_movement_source "gtarkov" (по умолчанию) ПОЛНОСТЬЮ глушит
--    Tarkov Movement (3823120546) и в рейде, чтобы не перекрывал стамину GTarkov!
--  • Не трогает сам GTarkov (ZDF_*/GTarkov*) и ARC9 (ARC9_*).
-- ============================================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

E.Sharktonic = E.Sharktonic or {}
local SK = E.Sharktonic

local cvControl = CreateClientConVar("zdf_sharktonic_control", "1", true, false,
    "Автоуправление HUD/вводом аддонов коллекции Sharktonic в меню и UI GTarkov", 0, 1)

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

local INPUT_EVENTS = {
    PlayerBindPress = true,
    InputMouseApply = true,
    CreateMove = true,
    SetupMove = true,
    Move = true,
    FinishMove = true,
    StartCommand = true,
    CalcView = true,
    CalcViewModelView = true,
    PreDrawViewModel = true,
    KeyPress = true,
    Think = true,
}

local ALL_EVENTS = {}
for k in pairs(VISUAL_EVENTS) do ALL_EVENTS[#ALL_EVENTS + 1] = k end
for k in pairs(INPUT_EVENTS) do ALL_EVENTS[#ALL_EVENTS + 1] = k end

local MATCH_PATTERNS = {
    "tarkov", "tk_", "tmove", "thurt", "tlhs", "tanim",
    "tvoice", "tweapon", "tragdoll", "tsound", "tcons",
    "tinv", "t_health", "t_move", "t_hurt", "t_wpn", "t_inv",
    "sharktonic", "eft_hud", "eft_move", "eft_health", "eft_voice",
}

local function isSharktonicHook(id)
    local s = string.lower(tostring(id or ""))
    if s == "" then return false end
    if string.find(s, "zdf", 1, true) or string.find(s, "gtarkov", 1, true) or string.find(s, "arc9", 1, true) then return false end
    for _, pat in ipairs(MATCH_PATTERNS) do
        if string.find(s, pat, 1, true) then return true end
    end
    return false
end

local function isMovementHook(id)
    local s = string.lower(tostring(id or ""))
    if string.find(s, "tarkovsounds", 1, true) then return false end
    if string.find(s, "tarkovmovement", 1, true) or string.find(s, "tarkov_move", 1, true)
       or string.find(s, "tmove", 1, true) or string.find(s, "t_move", 1, true) then
        return true
    end
    return false
end

local function isWeaponHUDId(id)
    local s = string.lower(tostring(id or ""))
    return string.find(s, "weapon", 1, true)
        or string.find(s, "interact", 1, true)
        or string.find(s, "wpn", 1, true)
end

local function isGTarkovInteractable(ent)
    if not IsValid(ent) then return false end
    local cls = string.lower(ent:GetClass() or "")
    if string.StartWith(cls, "ent_zdf_") then return true end
    if ent:GetNWBool("ZDF_Chest", false) then return true end
    if ent:GetNWBool("ZDF_ExtractZone", false) then return true end
    return false
end

function SK.UseSharktonicMovement()
    local mode = string.lower(string.Trim((E.CV and E.CV.movementSource and E.CV.movementSource:GetString()) or "gtarkov"))
    return mode == "sharktonic"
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

local function isAimingAtGTarkovEnt()
    local ply = LocalPlayer()
    if not IsValid(ply) then return false end
    local tr = ply:GetEyeTrace()
    if tr and IsValid(tr.Entity) and tr.HitPos:DistToSqr(ply:EyePos()) <= (140 * 140) then
        return isGTarkovInteractable(tr.Entity)
    end
    return false
end

SK._Wrapped = SK._Wrapped or {}
local wrapped = SK._Wrapped

local function makeWrapper(evName, id, origFn)
    local isVis = VISUAL_EVENTS[evName] or false
    local isBind = (evName == "PlayerBindPress")
    local isMove = isMovementHook(id)
    local isWepHUD = isWeaponHUDId(id)
    local isUseHook = isWepHUD and (isBind or evName == "HUDPaint" or evName == "PostDrawHUD" or evName == "DrawOverlay")
    local isThink = (evName == "Think")

    return function(...)
        if not cvControl:GetBool() then
            return origFn(...)
        end
        -- Когда выбрана родная система движения GTarkov (по умолчанию),
        -- Tarkov Movement ПОЛНОСТЬЮ отключён — и в меню, и в рейде!
        if isMove and not SK.UseSharktonicMovement() then
            return
        end
        if isPlayerInHubOrUI() then
            -- В хабе/инвентаре не трогаем фоновые Think (кроме movement), глушим весь визуал/ввод
            if isVis or (INPUT_EVENTS[evName] and not isThink) then
                return
            end
        end
        if isUseHook and isAimingAtGTarkovEnt() then
            if isBind then
                local _, bind = ...
                if isstring(bind) and string.find(string.lower(bind), "+use", 1, true) then
                    return
                end
            else
                return
            end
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
                if isfunction(fn) and isSharktonicHook(id) and not wEv[id] then
                    wEv[id] = fn
                    hook.Add(evName, id, makeWrapper(evName, id, fn))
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

local HIDE_CONVARS = {
    { name = "tarkov_health_hud_mode", val = "0" },
    { name = "tarkov_movement_hud",    val = "0" },
    { name = "tarkov_movement_hud_enabled", val = "0" },
    { name = "tarkov_weapon_hud",      val = "0" },
    { name = "tarkov_hurt_enabled",    val = "0" },
}

hook.Add("Think", "ZDF_Ext_SharktonicCLGuard", function()
    if not cvControl:GetBool() then return end
    local hide = isPlayerInHubOrUI()
    local killMove = not SK.UseSharktonicMovement()
    for _, spec in ipairs(HIDE_CONVARS) do
        local forceHide = hide or (killMove and string.find(spec.name, "movement", 1, true) ~= nil)
        setConVarTemp(spec.name, forceHide, spec.val)
    end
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
    print("══════ [GTarkov Sharktonic Control] ══════")
    print("zdf_sharktonic_control = " .. cvControl:GetString()
        .. " | zdf_movement_source = " .. tostring((E.CV and E.CV.movementSource and E.CV.movementSource:GetString()) or "gtarkov")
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
    print("Итого перехвачено хуков: " .. total)
    print("Активные ConVar-ы:")
    for _, nm in ipairs({ "tarkov_inventory_enabled", "tarkov_health_hud_mode", "tarkov_health_sprint_damage", "tarkov_movement_hud", "tarkov_movement_hud_enabled", "tarkov_movement_enabled", "tarkov_weapon_hud", "tarkov_hurt_enabled" }) do
        if ConVarExists(nm) then print("  " .. nm .. " = " .. GetConVar(nm):GetString()) end
    end
    local wp = vgui.GetWorldPanel()
    if IsValid(wp) then
        local found = {}
        for _, ch in ipairs(wp:GetChildren() or {}) do
            if IsValid(ch) and ch:IsVisible() then
                local nm = string.lower(tostring(ch:GetName() or ""))
                local cn = string.lower(tostring(ch:GetClassName() or ""))
                if string.find(nm, "tarkov", 1, true) or string.find(cn, "tarkov", 1, true)
                   or string.find(nm, "eft", 1, true) or string.find(nm, "move", 1, true) then
                    local x, y = ch:GetPos()
                    found[#found + 1] = string.format("%s/%s (%dx%d @ %d,%d)", ch:GetName() or "?", ch:GetClassName() or "?", ch:GetWide(), ch:GetTall(), x, y)
                end
            end
        end
        if #found > 0 then print("VGUI панели Tarkov: " .. table.concat(found, "; ")) end
    end
    print("══════════════════════════════════════════")
end)
