if SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid
local A = E.Atts

local C = {
    bg      = Color(14, 17, 15, 248),
    panel   = Color(20, 24, 21, 245),
    card    = Color(28, 33, 29, 248),
    cardLit = Color(40, 46, 38, 250),
    sel     = Color(58, 52, 34, 255),
    gold    = Color(200, 174, 120),
    goldDim = Color(142, 124, 86),
    line    = Color(66, 72, 62, 220),
    pale    = Color(230, 232, 224),
    muted   = Color(156, 162, 150),
    dim     = Color(108, 114, 104),
    green   = Color(118, 214, 148),
    greenBg = Color(36, 74, 52),
    red     = Color(235, 105, 92),
    redBg   = Color(78, 34, 30),
}

local function fitText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local lo, hi = 1, #txt
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        if surface.GetTextSize(string.sub(txt, 1, mid) .. "…") <= maxW then lo = mid else hi = mid - 1 end
    end
    return string.sub(txt, 1, math.max(1, lo)) .. "…"
end

-- === Блокировка встроенной бесплатной кастомизации ARC9 EFT и MW Base ===
local lastBlockMsg = 0
local function notifyUseModMenu()
    if CurTime() - lastBlockMsg < 1.2 then return end
    lastBlockMsg = CurTime()
    E.PlayUISound("ui_error")
    chat.AddText(Color(200, 174, 120), "[GTarkov] ", Color(235, 220, 195), "Сборка оружия: откройте [Tab] → ПКМ по стволу → «Модифицировать».")
end

local function isActiveModWeapon(ply)
    if not IsValid(ply) or not ply:Alive() then return false, nil end
    local wep = ply:GetActiveWeapon()
    if not IsValid(wep) then return false, nil end
    local bt = A.GetWeaponBaseType(wep:GetClass())
    if not bt then return false, nil end
    return true, wep
end

local function isBlockableBind(bind)
    local bl = string.lower(tostring(bind or ""))
    if bl == "" then return false end
    if string.sub(bl, 1, 1) == "-" then return false end
    if string.find(bl, "menu_context", 1, true) then return true end
    if string.find(bl, "arc9_custom", 1, true) then return true end
    if string.find(bl, "mw_custom", 1, true) then return true end
    if string.find(bl, "mwbase_custom", 1, true) then return true end
    if string.find(bl, "mgbase_custom", 1, true) then return true end
    if string.find(bl, "mg_custom", 1, true) then return true end
    return false
end

local function closeCustomizeMenus(wep)
    local closed = false
    if IsValid(wep) then
        local origSetC  = wep._zdfOrigSetCustomize or wep.SetCustomize
        local origSetIC = wep._zdfOrigSetIsCustomizing or wep.SetIsCustomizing
        local origSetCu = wep._zdfOrigSetCustomizing or wep.SetCustomizing
        local origTog   = wep._zdfOrigToggleCustomize or wep.ToggleCustomize
        local origCust  = wep._zdfOrigCustomize or wep.Customize

        if wep.GetCustomize and wep:GetCustomize() and origSetC then
            pcall(origSetC, wep, false); closed = true
        end
        if wep.GetIsCustomizing and wep:GetIsCustomizing() and origSetIC then
            pcall(origSetIC, wep, false); closed = true
        end
        if wep.GetCustomizing and wep:GetCustomizing() and origSetCu then
            pcall(origSetCu, wep, false); closed = true
        end
        if wep.IsCustomizing then
            local ok, v = pcall(wep.IsCustomizing, wep)
            if ok and v then
                if origSetCu then pcall(origSetCu, wep, false) end
                if origSetIC then pcall(origSetIC, wep, false) end
                if origSetC  then pcall(origSetC, wep, false) end
                if origTog   then pcall(origTog, wep, false) end
                if origCust  then pcall(origCust, wep, false) end
                wep.m_bCustomizing = false
                closed = true
            end
        end
        if wep.m_bCustomizing then
            wep.m_bCustomizing = false
            if origSetCu then pcall(origSetCu, wep, false) end
            closed = true
        end
        if wep.Customizing == true then
            wep.Customizing = false
            closed = true
        end
        for _, fn in ipairs({ "CloseCustomizeMenu", "DestroyCustomizeMenu", "CloseCustomizationMenu", "RemoveCustomizeMenu" }) do
            if isfunction(wep[fn]) then
                pcall(wep[fn], wep)
            end
        end
        for _, field in ipairs({ "CustomizeMenu", "m_CustomizeMenu", "m_pCustomizeMenu", "CustomizePanel", "m_CustomizePanel", "CustomizationMenu", "m_CustomizationMenu" }) do
            local p = wep[field]
            if ispanel(p) and IsValid(p) then
                p:Remove()
                wep[field] = nil
                closed = true
            end
        end
    end
    if ispanel(MW_CUSTOMIZEMENU) and IsValid(MW_CUSTOMIZEMENU) then
        MW_CUSTOMIZEMENU:Remove()
        closed = true
    end
    if ispanel(g_ContextMenu) and IsValid(g_ContextMenu) and g_ContextMenu:IsVisible() then
        g_ContextMenu:Close()
        closed = true
    end
    local invOpen = ispanel(E.InvFrame) and IsValid(E.InvFrame)
    local modOpen = modCtx and ispanel(modCtx.frame) and IsValid(modCtx.frame)
    if closed and not invOpen and not modOpen then
        gui.EnableScreenClicker(false)
    end
    return closed
end

local CUSTOM_BLOCK_METHODS = {
    "Customize", "ToggleCustomize", "SetCustomize", "SetIsCustomizing", "SetCustomizing",
    "CustomizeMenu", "CustomizationMenu",
    "OpenCustomizeMenu", "CreateCustomizeMenu", "ShowCustomizeMenu", "ToggleCustomizeMenu",
    "OpenCustomizationMenu", "CreateCustomizationMenu", "ShowCustomizationMenu",
    "SetCustomization", "ToggleCustomization", "StartCustomizing",
}

local function patchCustomMethods(tbl)
    if not istable(tbl) or tbl._zdfCustomPatched then return end
    tbl._zdfCustomPatched = true
    if isfunction(tbl.SetCustomize) then tbl._zdfOrigSetCustomize = tbl.SetCustomize end
    if isfunction(tbl.SetIsCustomizing) then tbl._zdfOrigSetIsCustomizing = tbl.SetIsCustomizing end
    if isfunction(tbl.SetCustomizing) then tbl._zdfOrigSetCustomizing = tbl.SetCustomizing end
    if isfunction(tbl.ToggleCustomize) then tbl._zdfOrigToggleCustomize = tbl.ToggleCustomize end
    if isfunction(tbl.Customize) then tbl._zdfOrigCustomize = tbl.Customize end
    if isfunction(tbl.CanCustomize) then
        tbl.CanCustomize = function(s)
            if istable(s) and s._zdfAllowMod then return true end
            return false
        end
    end
    for _, mn in ipairs(CUSTOM_BLOCK_METHODS) do
        local orig = tbl[mn]
        if isfunction(orig) then
            tbl[mn] = function(s, val, ...)
                if val == false or (istable(s) and s._zdfAllowMod) then
                    return orig(s, val, ...)
                end
                notifyUseModMenu()
                return false
            end
        end
    end
end

local function isMwOrArc9CustomName(name)
    local nl = string.lower(tostring(name or ""))
    if string.find(nl, "zdf_", 1, true) then return false end
    local isBase = string.find(nl, "mgbase", 1, true) or string.find(nl, "mg_base", 1, true)
        or string.find(nl, "mwbase", 1, true) or string.find(nl, "mw_base", 1, true)
        or string.find(nl, "mw_custom", 1, true) or string.find(nl, "mg_custom", 1, true)
        or string.find(nl, "arc9_custom", 1, true)
    return isBase and true or false
end

local wrappedCmds = {}
local function wrapExternalCustomHooksAndCmds()
    -- 1. Перехватываем консольные команды кастомизации (mgbase_customize, +mgbase_customize, mw_customize и т.д.)
    local cmds = concommand.GetTable and concommand.GetTable() or {}
    for name, fn in pairs(cmds) do
        if not wrappedCmds[name] and isfunction(fn) and not string.StartWith(string.lower(name), "-") then
            local nl = string.lower(name)
            if (string.find(nl, "mgbase", 1, true) or string.find(nl, "mwbase", 1, true) or string.find(nl, "mw_", 1, true) or string.find(nl, "mg_", 1, true) or string.find(nl, "arc9", 1, true))
               and string.find(nl, "custom", 1, true) and not string.find(nl, "zdf_", 1, true) then
                wrappedCmds[name] = true
                concommand.Add(name, function(ply, cmd, args, argStr)
                    local active, wep = isActiveModWeapon(LocalPlayer())
                    if active then
                        notifyUseModMenu()
                        closeCustomizeMenus(wep)
                        return
                    end
                    return fn(ply, cmd, args, argStr)
                end)
            end
        end
    end

    -- 2. Оборачиваем хуки MW Base / ARC9 на открытие контекст-меню и кнопки (даже если они срабатывают раньше наших в pairs())
    local ht = hook.GetTable and hook.GetTable() or {}
    for _, ev in ipairs({ "ContextMenuOpen", "OnContextMenuOpen", "PlayerButtonDown", "PlayerBindPress" }) do
        local list = ht[ev]
        if istable(list) then
            for hname, fn in pairs(list) do
                if isfunction(fn) and isMwOrArc9CustomName(hname) then
                    local key = "_zdfWrapped_" .. ev .. "_" .. tostring(hname)
                    if not E[key] then
                        E[key] = true
                        hook.Add(ev, hname, function(...)
                            local active, wep = isActiveModWeapon(LocalPlayer())
                            if active then
                                if ev == "PlayerButtonDown" then
                                    local btn = select(2, ...)
                                    local cv = GetConVar("mgbase_binds_customize")
                                    local cKey = (cv and cv:GetInt() > 0) and cv:GetInt() or KEY_C
                                    if btn == cKey or btn == KEY_C then
                                        notifyUseModMenu()
                                        closeCustomizeMenus(wep)
                                        return
                                    end
                                    return fn(...)
                                elseif ev == "PlayerBindPress" then
                                    local bind = select(2, ...)
                                    if isBlockableBind(bind) then
                                        notifyUseModMenu()
                                        closeCustomizeMenus(wep)
                                        return true
                                    end
                                    return fn(...)
                                elseif ev == "ContextMenuOpen" then
                                    notifyUseModMenu()
                                    closeCustomizeMenus(wep)
                                    return false
                                else -- OnContextMenuOpen
                                    notifyUseModMenu()
                                    timer.Simple(0, function() closeCustomizeMenus(wep) end)
                                    return
                                end
                            end
                            return fn(...)
                        end)
                    end
                end
            end
        end
    end

    -- 3. Патчим базовые таблицы SWEP для MW Base (mg_base)
    if weapons and weapons.GetStored then
        local mgBase = weapons.GetStored("mg_base")
        if istable(mgBase) then patchCustomMethods(mgBase) end
    end
end

hook.Add("ARC9_PreventCustomize", "ZDF_Ext_BlockARC9Customize", function()
    return true
end)

hook.Add("ContextMenuOpen", "ZDF_Ext_BlockFreeContextMenu", function()
    local active, wep = isActiveModWeapon(LocalPlayer())
    if active then
        notifyUseModMenu()
        timer.Simple(0, function() closeCustomizeMenus(wep) end)
        return false
    end
end)

hook.Add("OnContextMenuOpen", "ZDF_Ext_BlockFreeOnContextMenu", function()
    local active, wep = isActiveModWeapon(LocalPlayer())
    if active then
        notifyUseModMenu()
        timer.Simple(0, function() closeCustomizeMenus(wep) end)
        return true
    end
end)

hook.Add("PlayerButtonDown", "ZDF_Ext_BlockMWCustomizeKey", function(ply, btn)
    if ply ~= LocalPlayer() then return end
    if not IsFirstTimePredicted() then return end
    if vgui.CursorVisible() or gui.IsGameUIVisible() or ply:IsTyping() then return end
    local active, wep = isActiveModWeapon(ply)
    if not active then return end
    local cv = GetConVar("mgbase_binds_customize")
    local bindBtn = (cv and cv:GetInt() > 0) and cv:GetInt() or nil
    if (bindBtn and btn == bindBtn) then
        notifyUseModMenu()
        closeCustomizeMenus(wep)
        return
    end
    -- Проверяем бинд для "+menu_context" (по умолчанию C)
    if btn == KEY_C then
        local cBind = input.LookupKeyBinding and string.lower(tostring(input.LookupKeyBinding(KEY_C) or "")) or ""
        if cBind == "" or string.find(cBind, "menu_context", 1, true) or string.find(cBind, "custom", 1, true) then
            notifyUseModMenu()
            closeCustomizeMenus(wep)
        end
    end
end)

hook.Add("PlayerBindPress", "ZDF_Ext_BlockFreeCustomBinds", function(ply, bind, pressed)
    if not pressed or not IsValid(ply) or not ply:Alive() then return end
    if isBlockableBind(bind) then
        local active, wep = isActiveModWeapon(ply)
        if active then
            -- В бункере [C] с обычным инструментом остаётся свободным; блокируется только на ARC9/MW!
            notifyUseModMenu()
            closeCustomizeMenus(wep)
            return true
        end
    end
end)

timer.Create("ZDF_Ext_BlockCustomClient", 0.12, 0, function()
    local active, wep = isActiveModWeapon(LocalPlayer())
    if not active then return end
    patchCustomMethods(wep)
    closeCustomizeMenus(wep)
end)

-- Клиентская диагностика MW/ARC9 хуков и команд кастомизации
concommand.Add("zdf_atts_debug_cl", function()
    print("[ZDF_ATTS CL DEBUG]")
    local cv = GetConVar("mgbase_binds_customize")
    print("  mgbase_binds_customize =", cv and cv:GetString() or "nil")
    local cmds = concommand.GetTable and concommand.GetTable() or {}
    for name in pairs(cmds) do
        local nl = string.lower(name)
        if string.find(nl, "mgbase", 1, true) or string.find(nl, "mw_custom", 1, true) or string.find(nl, "arc9_custom", 1, true) then
            print("  cmd:", name)
        end
    end
    local ht = hook.GetTable and hook.GetTable() or {}
    for ev, list in pairs(ht) do
        for hname in pairs(list or {}) do
            local hl = string.lower(tostring(hname))
            if string.find(hl, "mgbase", 1, true) or string.find(hl, "mg_base", 1, true) or string.find(hl, "mwbase", 1, true) or string.find(hl, "customiz", 1, true) then
                print("  hook:", ev, hname)
            end
        end
    end
    local lp = LocalPlayer()
    local w = IsValid(lp) and lp:GetActiveWeapon()
    if IsValid(w) then
        print("  active:", w:GetClass(), "base:", tostring(A.GetWeaponBaseType(w:GetClass())))
        for k, v in pairs(w:GetTable() or {}) do
            if isfunction(v) and string.find(string.lower(tostring(k)), "custom", 1, true) then
                print("  wep method:", k)
            end
        end
    end
end)

-- === Окно модификации оружия в стиле Escape from Tarkov ===
local modCtx = nil -- { frame, fromName, uid, isSlot, slotId, selectedPath }

local function findCurrentWeaponItem()
    if not modCtx or not E.ClientState or not E.ClientState.prof then return nil end
    local prof = E.ClientState.prof
    if modCtx.isSlot then
        return prof.equip and prof.equip[modCtx.slotId] or nil
    end
    local g = G.GetContainer(prof, modCtx.fromName)
    if not g then return nil end
    return G.FindItem(g, modCtx.uid)
end

local function collectOwnedAtts(slot)
    local out = {}
    local prof = E.ClientState and E.ClientState.prof
    if not prof or not slot then return out end
    local locs = {
        { id = "pockets",  lbl = "Карманы" },
        { id = "rig",      lbl = "Разгрузка" },
        { id = "backpack", lbl = "Рюкзак" },
    }
    if E.ClientState.inBunker then
        locs[#locs + 1] = { id = "stash", lbl = "Схрон" }
    end
    for _, loc in ipairs(locs) do
        local g = G.GetContainer(prof, loc.id)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if A.IsAttItem(it.id) and A.IsAttCompatibleWithSlot(slot, it.id) then
                    local d = E.GetDef(it.id)
                    if d then
                        out[#out + 1] = { item = it, def = d, loc = loc.id, locLbl = loc.lbl }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return (a.def.price or 0) > (b.def.price or 0) end)
    return out
end

-- Все модули, которые В ПРИНЦИПЕ вставляются в слот (даже если их нет в инвентаре).
-- Нужно, чтобы в мод-меню было видно, ЧТО искать у торговца/на барахолке, а не только «нет обвесов».
local compatPoolCache = {}
local function collectCompatiblePool(slot, btype, limit)
    if not slot then return {} end
    local key = tostring(btype) .. "|" .. tostring(slot.path) .. "|" .. tostring(slot.catStr or "")
    local cached = compatPoolCache[key]
    if cached then return cached end
    local out = {}
    if btype == "arc9" and ARC9 and istable(ARC9.Attachments) then
        for aid, raw in pairs(ARC9.Attachments) do
            if not A.IsIgnoredAtt("arc9", aid, raw) then
                local itemId = A.MakeItemId("arc9", aid)
                if A.IsAttCompatibleWithSlot(slot, itemId) then
                    local d = E.GetDef(itemId)
                    if d then out[#out + 1] = { id = itemId, def = d } end
                end
            end
        end
    elseif btype == "mw" and istable(MW_ATTS) then
        for aid, raw in pairs(MW_ATTS) do
            if not A.IsIgnoredAtt("mw", aid, raw) then
                local itemId = A.MakeItemId("mw", aid)
                if A.IsAttCompatibleWithSlot(slot, itemId) then
                    local d = E.GetDef(itemId)
                    if d then out[#out + 1] = { id = itemId, def = d } end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local pa, pb = (a.def.price or 0), (b.def.price or 0)
        if pa == pb then return tostring(a.id) < tostring(b.id) end
        return pa < pb
    end)
    local lim = limit or 60
    while #out > lim do table.remove(out) end
    compatPoolCache[key] = out
    return out
end

local function drawAttIcon(parent, x, y, w, h, def)
    local mat = def and E.GetIconMaterial and E.GetIconMaterial(def) or nil
    if mat then
        local img = vgui.Create("DImage", parent)
        img:SetPos(x, y); img:SetSize(w, h)
        img:SetMaterial(mat)
        if img.SetKeepAspect then img:SetKeepAspect(true) end
        img:SetMouseInputEnabled(false)
        return img
    end
    local pnl = vgui.Create("DPanel", parent)
    pnl:SetPos(x, y); pnl:SetSize(w, h)
    pnl:SetMouseInputEnabled(false)
    pnl.Paint = function(_, pw, ph)
        draw.RoundedBox(3, 0, 0, pw, ph, Color(36, 40, 36))
        draw.SimpleText("MOD", "ZDF_Ext_Tiny", pw / 2, ph / 2, C.goldDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    return pnl
end

function E.RefreshModMenuIfOpen()
    if not modCtx or not IsValid(modCtx.frame) then modCtx = nil; return end
    local f = modCtx.frame
    local wepIt = findCurrentWeaponItem()
    if not wepIt or not E.IsWeaponItem(wepIt.id) then
        f:Close(); return
    end
    local cls = E.WeaponClassOf(wepIt.id)
    local wdef = E.GetDef(wepIt.id)
    local btype = A.GetWeaponBaseType(cls)
    if not wdef or not btype then f:Close(); return end

    if IsValid(modCtx.body) then modCtx.body:Remove() end
    local fw, fh = f:GetWide(), f:GetTall()
    local body = vgui.Create("DPanel", f)
    body:SetPos(12, 52); body:SetSize(fw - 24, fh - 64)
    body.Paint = function() end
    modCtx.body = body

    local bw, bh = body:GetWide(), body:GetTall()
    local leftW = 300
    local midW  = math.min(360, math.floor((bw - leftW - 24) * 0.52))
    local rightX = leftW + midW + 24
    local rightW = bw - rightX

    local slots = A.GetWeaponSlots(cls, wepIt.atts)
    local modsVal, modsCnt = A.CalcModsValue(cls, wepIt.atts)

    -- Выбранный слот
    local selSlot = nil
    for _, s in ipairs(slots) do
        if s.path == modCtx.selectedPath then selSlot = s; break end
    end
    if not selSlot and #slots > 0 then
        selSlot = slots[1]
        modCtx.selectedPath = selSlot.path
    end

    -- 1. Левая колонка: карточка и 3D-превью оружия
    local leftPnl = vgui.Create("DPanel", body)
    leftPnl:SetPos(0, 0); leftPnl:SetSize(leftW, bh)
    leftPnl.Paint = function(_, w, h)
        draw.RoundedBox(5, 0, 0, w, h, C.panel)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText(wdef.pack == "MW" and "MODERN WARFARE" or "ESCAPE FROM TARKOV", "ZDF_Ext_Tiny", 14, 16, C.gold)
        draw.SimpleText(fitText(wdef.name, "ZDF_Ext_Big", w - 28), "ZDF_Ext_Big", 14, 34, C.pale)
        surface.SetDrawColor(C.goldDim)
        surface.DrawRect(14, 58, w - 28, 1)
    end

    local previewH = 196
    local wepMat = E.GetIconMaterial and E.GetIconMaterial(wdef) or nil
    local useLivePreview = (E.DrawItemVisual ~= nil and E.LiveIcons and E.LiveIcons.GetLiveBase and E.LiveIcons.GetLiveBase(wepIt.id, wdef) ~= nil)
    if useLivePreview then
        local pv = vgui.Create("DPanel", leftPnl)
        pv:SetPos(8, 66); pv:SetSize(leftW - 16, previewH)
        pv.Paint = function(s, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(14, 15, 18, 220))
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            if E.ProcessIconBakeQueue then E.ProcessIconBakeQueue(1) end
            E.DrawItemVisual(s, wepIt.id, wdef, 10, 10, w - 20, h - 20, false, 255, nil, wepIt, false)
            draw.SimpleText("3D-СБОРКА + МАГАЗИН", "ZDF_Ext_Tiny", 8, 6, C.dim)
        end
    elseif wdef.model and wdef.model ~= "" and (not file or not file.Exists or file.Exists(wdef.model, "GAME")) then
        local mp = vgui.Create("DModelPanel", leftPnl)
        mp:SetPos(8, 66); mp:SetSize(leftW - 16, previewH)
        mp:SetModel(wdef.model)
        mp.LayoutEntity = function(_, ent)
            if IsValid(ent) then ent:SetAngles(Angle(0, RealTime() * 14 % 360, 0)) end
        end
        local ent = mp:GetEntity()
        if IsValid(ent) then
            local lo, hi = ent:GetModelBounds()
            local sz = hi - lo
            local ctr = (lo + hi) * 0.5
            local d = math.max(sz.x, sz.y, sz.z, 10) * 1.95
            mp:SetLookAt(ctr)
            mp:SetCamPos(ctr + Vector(d * 0.75, d * 0.65, d * 0.22))
            mp:SetFOV(38)
        end
    elseif wepMat then
        local im = vgui.Create("DImage", leftPnl)
        im:SetPos(14, 76); im:SetSize(leftW - 28, previewH - 20)
        im:SetMaterial(wepMat)
        if im.SetKeepAspect then im:SetKeepAspect(true) end
    end

    -- Карточка вставленного магазина с его реальной 3D-моделью
    local magCardY = 66 + previewH + 8
    local magCardH = 74
    local curMagDef = nil
    if wepIt.magRemoved ~= true then
        if wepIt.magItemId and E.GetDef then
            curMagDef = E.GetDef(wepIt.magItemId)
        elseif E.GetMagDef then
            curMagDef = E.GetMagDef(cls)
        end
    end
    local curMagCap = (curMagDef and curMagDef.magCap) or wdef.clipSize or 30
    local curMagAmmo = math.Clamp(math.floor(tonumber(wepIt.clipAmmo) or 0), 0, curMagCap + 1)
    local magCard = vgui.Create("DPanel", leftPnl)
    magCard:SetPos(12, magCardY); magCard:SetSize(leftW - 24, magCardH)
    magCard.Paint = function(_, w, h)
        draw.RoundedBox(4, 0, 0, w, h, C.card)
        surface.SetDrawColor(wepIt.magRemoved == true and Color(150, 70, 50) or C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        local tx = 72
        draw.SimpleText("МАГАЗИН", "ZDF_Ext_Tiny", tx, 8, C.gold)
        if wepIt.magRemoved == true then
            draw.SimpleText("Не вставлен", "ZDF_Ext_Small", tx, 24, Color(220, 120, 90))
            draw.SimpleText("Вставьте в инвентаре / R", "ZDF_Ext_Tiny", tx, 44, C.dim)
        elseif curMagDef then
            draw.SimpleText(fitText(curMagDef.name or "Магазин", "ZDF_Ext_Small", w - tx - 8), "ZDF_Ext_Small", tx, 24, C.pale)
            local lbl = string.format("%d / %d патр. • %s", curMagAmmo, curMagCap, tostring(curMagDef.realCal or wdef.realCal or ""))
            draw.SimpleText(fitText(lbl, "ZDF_Ext_Tiny", w - tx - 8), "ZDF_Ext_Tiny", tx, 44, C.muted)
            draw.SimpleText("Смена: перетащите в инвентаре", "ZDF_Ext_Tiny", tx, 57, C.dim)
        else
            draw.SimpleText("Штатный", "ZDF_Ext_Small", tx, 24, C.pale)
            draw.SimpleText(string.format("%d / %d патр.", curMagAmmo, curMagCap), "ZDF_Ext_Tiny", tx, 44, C.muted)
        end
    end
    if wepIt.magRemoved ~= true and curMagDef and curMagDef.model and curMagDef.model ~= ""
        and (not file or not file.Exists or file.Exists(curMagDef.model, "GAME")) then
        local mmp = vgui.Create("DModelPanel", magCard)
        mmp:SetPos(4, 4); mmp:SetSize(62, magCardH - 8)
        mmp:SetModel(curMagDef.model)
        mmp.LayoutEntity = function(_, ent)
            if IsValid(ent) then ent:SetAngles(Angle(0, RealTime() * 28 % 360, 0)) end
        end
        local ent = mmp:GetEntity()
        if IsValid(ent) then
            local lo, hi = ent:GetModelBounds()
            local sz = hi - lo
            local ctr = (lo + hi) * 0.5
            local d = math.max(sz.x, sz.y, sz.z, 6) * 2.15
            mmp:SetLookAt(ctr)
            mmp:SetCamPos(ctr + Vector(d * 0.78, d * 0.62, d * 0.25))
            mmp:SetFOV(36)
        end
    end

    local infoY = magCardY + magCardH + 8
    local infoPnl = vgui.Create("DPanel", leftPnl)
    infoPnl:SetPos(12, infoY); infoPnl:SetSize(leftW - 24, bh - infoY - 56)
    infoPnl.Paint = function(_, w, h)
        draw.RoundedBox(4, 0, 0, w, h, C.card)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        local rows = {
            { "Калибр",         wdef.realCal or "—" },
            { "Вес (база)",     string.format("%.2f кг", wdef.weight or 0) },
            { "Слотов сборки",  tostring(#slots) },
            { "Уст. модов",     tostring(modsCnt) },
            { "Базовая цена",   E.FormatMoney(wdef.price or 0) },
            { "Бонус за моды",  "+" .. E.FormatMoney(modsVal) },
        }
        local y = 12
        for _, r in ipairs(rows) do
            draw.SimpleText(r[1], "ZDF_Ext_Small", 12, y, C.muted)
            draw.SimpleText(r[2], "ZDF_Ext_Small", w - 12, y, r[1] == "Бонус за моды" and C.green or C.pale, TEXT_ALIGN_RIGHT)
            y = y + 22
        end
        draw.SimpleText("Подсказка: чтобы найти новые обвесы,", "ZDF_Ext_Tiny", 12, h - 34, C.dim)
        draw.SimpleText("загляни к торговцу («Обвесы») или в ящики.", "ZDF_Ext_Tiny", 12, h - 18, C.dim)
    end

    local closeBtn = vgui.Create("DButton", leftPnl)
    closeBtn:SetPos(12, bh - 48); closeBtn:SetSize(leftW - 24, 36); closeBtn:SetText("")
    closeBtn.Paint = function(s, w, h)
        draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(64, 58, 42) or C.card)
        surface.SetDrawColor(C.goldDim)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("ГОТОВО • ЗАКРЫТЬ", "ZDF_Ext_Small", w / 2, h / 2, C.gold, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    closeBtn.DoClick = function()
        E.PlayUISound("ui_close")
        f:Close()
    end

    -- 2. Средняя колонка: реальные слоты оружия
    local midPnl = vgui.Create("DPanel", body)
    midPnl:SetPos(leftW + 12, 0); midPnl:SetSize(midW, bh)
    midPnl.Paint = function(_, w, h)
        draw.RoundedBox(5, 0, 0, w, h, C.panel)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("СЛОТЫ МОДИФИКАЦИИ (" .. #slots .. ")", "ZDF_Ext_Small", 12, 12, C.gold)
        draw.SimpleText("ШТАТ — заменяется на новый, МОД — можно снять", "ZDF_Ext_Tiny", 12, 26, C.dim)
    end

    local slotScroll = vgui.Create("DScrollPanel", midPnl)
    slotScroll:SetPos(8, 42); slotScroll:SetSize(midW - 16, bh - 50)

    for _, sl in ipairs(slots) do
        local isSel = (selSlot and selSlot.path == sl.path)
        local indent = (sl.depth or 0) * 14
        local instDef = sl.installed and A.GetDef(A.MakeItemId(btype, sl.installed)) or nil
        local isCustom = sl.installed and sl.installed ~= sl.defaultId
        local row = vgui.Create("DButton", slotScroll)
        row:Dock(TOP)
        row:DockMargin(indent, 0, 0, 5)
        row:SetTall(54)
        row:SetText("")
        row.Paint = function(s, w, h)
            local bg = isSel and C.sel or (s:IsHovered() and C.cardLit or C.card)
            draw.RoundedBox(4, 0, 0, w, h, bg)
            surface.SetDrawColor(isSel and C.gold or (isCustom and Color(110, 175, 130, 190) or C.line))
            surface.DrawOutlinedRect(0, 0, w, h, isSel and 2 or 1)
            local prefix = (sl.depth and sl.depth > 0) and "↳ " or ""
            draw.SimpleText(prefix .. sl.label, "ZDF_Ext_Tiny", 56, 12, C.goldDim)
            local sptRow = (btype == "arc9" and E.SPT_ATTS and sl.installed) and E.SPT_ATTS[sl.installed] or nil
            local nm = (instDef and instDef.name) or (sptRow and sptRow[1]) or (sl.installed or "ПУСТО")
            draw.SimpleText(fitText(nm, "ZDF_Ext_Small", w - 118), "ZDF_Ext_Small", 56, 32, (instDef or sptRow) and C.pale or C.dim)
            if isCustom then
                draw.RoundedBox(3, w - 58, 7, 48, 15, C.greenBg)
                draw.SimpleText("МОД", "ZDF_Ext_Tiny", w - 34, 14, C.green, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            elseif sl.installed and sl.installed == sl.defaultId then
                draw.SimpleText("ШТАТ", "ZDF_Ext_Tiny", w - 10, 14, C.dim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
        end
        row.OnCursorEntered = function() E.PlayUISound("ui_hover") end
        row.DoClick = function()
            E.PlayUISound("ui_click")
            modCtx.selectedPath = sl.path
            E.RefreshModMenuIfOpen()
        end

        if instDef then
            drawAttIcon(row, 8, 7, 40, 40, instDef)
        else
            local emptyBox = vgui.Create("DPanel", row)
            emptyBox:SetPos(8, 7); emptyBox:SetSize(40, 40); emptyBox:SetMouseInputEnabled(false)
            emptyBox.Paint = function(_, pw, ph)
                draw.RoundedBox(3, 0, 0, pw, ph, Color(18, 21, 18))
                surface.SetDrawColor(50, 56, 48)
                surface.DrawOutlinedRect(0, 0, pw, ph, 1)
                draw.SimpleText("+", "ZDF_Ext_Big", pw / 2, ph / 2, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end

        if isCustom and not sl.required then
            local rm = vgui.Create("DButton", row)
            rm:SetPos(midW - 16 - indent - 58, 27); rm:SetSize(50, 20); rm:SetText("")
            rm.Paint = function(s, w, h)
                draw.RoundedBox(3, 0, 0, w, h, s:IsHovered() and Color(115, 44, 38) or C.redBg)
                draw.SimpleText("Снять", "ZDF_Ext_Tiny", w / 2, h / 2, C.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            rm.DoClick = function()
                net.Start("ZDF_Ext_AttRemove")
                    net.WriteString(modCtx.fromName or "")
                    net.WriteString(modCtx.uid or "")
                    net.WriteBool(modCtx.isSlot and true or false)
                    net.WriteString(modCtx.slotId or "")
                    net.WriteString(sl.path)
                net.SendToServer()
            end
        end
    end

    -- 3. Правая колонка: подходящие обвесы из инвентаря / схрона
    local rightPnl = vgui.Create("DPanel", body)
    rightPnl:SetPos(rightX, 0); rightPnl:SetSize(rightW, bh)
    local owned = selSlot and collectOwnedAtts(selSlot) or {}
    rightPnl.Paint = function(_, w, h)
        draw.RoundedBox(5, 0, 0, w, h, C.panel)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        local title = selSlot and ("СОВМЕСТИМЫЕ: " .. string.upper(selSlot.label) .. " (" .. #owned .. ")") or "НЕТ СЛОТОВ"
        draw.SimpleText(fitText(title, "ZDF_Ext_Small", w - 24), "ZDF_Ext_Small", 12, 14, C.gold)
    end

    local attScroll = vgui.Create("DScrollPanel", rightPnl)
    attScroll:SetPos(8, 34); attScroll:SetSize(rightW - 16, bh - 42)

    if not selSlot then return end
    if #owned == 0 then
        -- Нет в инвентаре/схроне — показываем, ЧТО вообще подходит в этот слот и что из этого
        -- есть у торговца прямо сейчас. Раньше тут был просто тупик «нет обвесов».
        local pool = collectCompatiblePool(selSlot, btype, 12)
        local traderOffers = {}
        if istable(E.TraderData) and istable(E.TraderData.items) then
            for _, off in ipairs(E.TraderData.items) do
                if istable(off) and off.cat == "attachment" then traderOffers[off.id] = off end
            end
        end
        local atTrader = 0
        for _, e in ipairs(pool) do if traderOffers[e.id] then atTrader = atTrader + 1 end end

        local head = vgui.Create("DPanel", attScroll)
        head:Dock(TOP); head:SetTall(74)
        head.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.card)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("В инвентаре" .. (E.ClientState.inBunker and "/схроне" or "") .. " пусто", "ZDF_Ext_Small", w / 2, 18, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            local sub = (#pool > 0)
                and string.format("Подходят %d модулей, у торговца сейчас: %d", #pool, atTrader)
                or "В эту категорию вообще нет модулей в сборке ARC9/MW"
            draw.SimpleText(fitText(sub, "ZDF_Ext_Tiny", w - 20), "ZDF_Ext_Tiny", w / 2, 40, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("Что искать — ниже (иконка = превью, установить нельзя)", "ZDF_Ext_Tiny", w / 2, 58, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        for _, e in ipairs(pool) do
            local ad = e.def
            local off = traderOffers[e.id]
            local card = vgui.Create("DPanel", attScroll)
            card:Dock(TOP); card:DockMargin(0, 0, 0, 6); card:SetTall(58)
            card.Paint = function(_, w, h)
                draw.RoundedBox(4, 0, 0, w, h, C.card)
                surface.SetDrawColor(off and Color(226, 184, 96, 170) or C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText(fitText(ad.name, "ZDF_Ext_Small", w - 76 - 8), "ZDF_Ext_Small", 62, 16, C.pale)
                local sub = string.format("%s  •  %.2f кг  •  %s", ad.attKindLbl or "Модуль", ad.weight or 0.2, E.FormatMoney(ad.price or 0))
                draw.SimpleText(fitText(sub, "ZDF_Ext_Tiny", w - 76 - 8), "ZDF_Ext_Tiny", 62, 36, C.muted)
                if off then
                    draw.RoundedBox(3, w - 74, 6, 66, 15, Color(52, 44, 18))
                    draw.SimpleText("У ТОРГ.", "ZDF_Ext_Tiny", w - 41, 14, Color(226, 184, 96), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
            end
            drawAttIcon(card, 8, 7, 46, 44, ad)
        end
        return
    end

    for _, entry in ipairs(owned) do
        local ad = entry.def
        local card = vgui.Create("DPanel", attScroll)
        card:Dock(TOP); card:DockMargin(0, 0, 0, 6); card:SetTall(62)
        card.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.card)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(fitText(ad.name, "ZDF_Ext_Small", w - 180), "ZDF_Ext_Small", 64, 18, C.pale)
            local sub = string.format("%s  •  %.2f кг  •  %s  •  %s", ad.attKindLbl or "Модуль", ad.weight or 0.2, entry.locLbl, E.FormatMoney(ad.price or 0))
            draw.SimpleText(fitText(sub, "ZDF_Ext_Tiny", w - 180), "ZDF_Ext_Tiny", 64, 40, C.muted)
        end
        drawAttIcon(card, 8, 7, 48, 48, ad)

        local instBtn = vgui.Create("DButton", card)
        instBtn:SetPos(rightW - 16 - 108, 16); instBtn:SetSize(98, 30); instBtn:SetText("")
        instBtn.Paint = function(s, w, h)
            draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(52, 104, 72) or C.greenBg)
            surface.SetDrawColor(C.green)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("УСТАНОВИТЬ", "ZDF_Ext_Tiny", w / 2, h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        instBtn.DoClick = function()
            net.Start("ZDF_Ext_AttInstall")
                net.WriteString(modCtx.fromName or "")
                net.WriteString(modCtx.uid or "")
                net.WriteBool(modCtx.isSlot and true or false)
                net.WriteString(modCtx.slotId or "")
                net.WriteString(selSlot.path)
                net.WriteString(entry.loc)
                net.WriteString(entry.item.uid)
            net.SendToServer()
        end
    end
end

function E.OpenModMenu(fromName, item, isSlot, slotId)
    if not item or not E.IsWeaponItem(item.id) then return end
    local cls = E.WeaponClassOf(item.id)
    if not A.GetWeaponBaseType(cls) then
        chat.AddText(Color(200, 174, 120), "[GTarkov] ", color_white, "Это оружие не поддерживает модификацию.")
        return
    end
    if modCtx and IsValid(modCtx.frame) then modCtx.frame:Close() end

    local sw, sh = ScrW(), ScrH()
    local fw = math.min(1120, sw - 60)
    local fh = math.min(680, sh - 60)
    local f = vgui.Create("DFrame")
    f:SetSize(fw, fh)
    f:Center()
    f:SetTitle("")
    f:ShowCloseButton(true)
    f:MakePopup()
    f.Paint = function(_, w, h)
        draw.RoundedBox(7, 0, 0, w, h, C.bg)
        surface.SetDrawColor(C.goldDim)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(C.gold)
        surface.DrawRect(0, 0, w, 3)
        draw.SimpleText("МОДИФИКАЦИЯ ОРУЖИЯ", "ZDF_Ext_Title", 16, 26, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(E.ClientState.inBunker and "ИСТОЧНИК: ИНВЕНТАРЬ + СХРОН" or "ИСТОЧНИК: ТОЛЬКО С СОБОЙ В РЕЙДЕ", "ZDF_Ext_Tiny", w - 52, 26, C.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end
    f.OnClose = function()
        modCtx = nil
        E._ModFrame = nil
        E._UIBlockAttackUntil = CurTime() + 0.30
    end

    E._ModFrame = f
    modCtx = {
        frame        = f,
        fromName     = fromName,
        uid          = item.uid,
        isSlot       = isSlot and true or false,
        slotId       = slotId,
        selectedPath = nil,
    }
    E.PlayUISound("ui_open")
    E.RefreshModMenuIfOpen()
end

-- Прямая клиентская синхронизация обвесов (работает даже если arc9_atts_nocustomize 1!)
local function clIsSkippedArcSlot(sl)
    local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
    local cl = string.lower(catStr)
    return string.find(cl, "universal_camo", 1, true)
        or string.find(cl, "charm", 1, true)
        or string.find(cl, "sticker", 1, true)
        or string.find(cl, "cosmetic", 1, true)
        or string.find(cl, "_mag", 1, true)
        or string.find(cl, "mag_", 1, true)
        or string.find(cl, "ammo", 1, true)
        or (string.find(cl, "extra", 1, true) and not string.find(cl, "extract", 1, true))
end

local function clCatOverlapArc(a, b)
    if not a or not b then return false end
    local sa = {}
    if istable(a) then for _, v in ipairs(a) do if isstring(v) then sa[string.lower(v)] = true end end
    elseif isstring(a) then sa[string.lower(a)] = true end
    if istable(b) then for _, v in ipairs(b) do if isstring(v) and sa[string.lower(v)] then return true end end
    elseif isstring(b) then if sa[string.lower(b)] then return true end end
    return false
end

local function clMatchDefSubArc(defList, idx, sl)
    if not istable(defList) then return nil end
    local d = defList[idx]
    if istable(d) and (not sl or not sl.Category or not d.Category or clCatOverlapArc(sl.Category, d.Category)) then
        return d
    end
    if sl and sl.Category then
        for _, cand in ipairs(defList) do
            if istable(cand) and cand.Category and clCatOverlapArc(sl.Category, cand.Category) then
                return cand
            end
        end
    end
    return istable(d) and d or nil
end

local function clAttFitsArcSlot(attId, sl)
    if not isstring(attId) or attId == "" or not ARC9 or not istable(ARC9.Attachments) then return false end
    local at = ARC9.Attachments[attId]
    if not istable(at) then return false end
    return clCatOverlapArc(at.Category, sl and sl.Category)
end

local function clSnapshotArcTree(slotList)
    local out = {}
    if not istable(slotList) then return out end
    for i, sl in ipairs(slotList) do
        if istable(sl) then
            out[i] = {
                Installed = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil,
                Category = sl.Category,
                SubAttachments = istable(sl.SubAttachments) and clSnapshotArcTree(sl.SubAttachments) or {},
            }
        end
    end
    return out
end

local function clearArc9Caches(wep)
    if not IsValid(wep) then return end
    -- Обходим баг ARC9 sh_subatts.lua:45 (`+ 3 < CurTime()` возвращает старый GetSubSlotListCache навсегда)
    wep.GetSubSlotListCache = nil
    wep.ElementTablesCache  = nil
    wep.ElementsCache       = nil
    wep.AffectorsCache      = nil
    wep.AttPosCache         = {}
    wep.CacheLastInvalidation = CurTime()
end

local function patchArc9Entity(wep)
    if not IsValid(wep) then return end
    if not wep._zdfArc9Patched then
        wep._zdfArc9Patched = true
        -- Гасим внутренний PruneAttachments() внутри ARC9 SWEP:ReceiveWeapon() на клиенте (sh_net.lua:120)
        if wep.PruneAttachments then
            wep.PruneAttachments = function() return end
        end
    end
    -- Глушим автозагрузку/сохранение пресетов ARC9 из песочницы на клиенте
    for _, pn in ipairs({ "LoadPreset", "LoadPresetFromTable", "SavePreset", "ImportPreset" }) do
        if isfunction(wep[pn]) and not wep["_zdfBlocked_" .. pn] then
            wep["_zdfBlocked_" .. pn] = true
            wep[pn] = function() return false end
        end
    end
end

local function patchArc9BaseClient()
    if not weapons or not weapons.GetStored then return end
    local arc9Base = weapons.GetStored("arc9_base")
    if istable(arc9Base) and not arc9Base._zdfBasePresetPatched then
        arc9Base._zdfBasePresetPatched = true
        for _, pn in ipairs({ "LoadPreset", "LoadPresetFromTable", "SavePreset", "ImportPreset" }) do
            if isfunction(arc9Base[pn]) then
                arc9Base[pn] = function() return false end
            end
        end
        if arc9Base.PruneAttachments then
            arc9Base.PruneAttachments = function() return end
        end
    end
end

local function clGetFactoryArcTree(cls, fallbackSlots)
    if weapons and weapons.Get then
        local sw = weapons.Get(cls)
        if istable(sw) and istable(sw.Attachments) and #sw.Attachments > 0 then
            return sw.Attachments
        end
    end
    return fallbackSlots
end

local function isClientWepReloading(wep)
    if not IsValid(wep) then return false end
    if wep.GetReloading and wep:GetReloading() then return true end
    if wep.GetReloadFinishTime and (wep:GetReloadFinishTime() or 0) > CurTime() then return true end
    return false
end

local function applyAttsOnClient(wep, btype, itemAtts, attHash)
    if not IsValid(wep) then return end
    -- Не сносим ViewModel (KillModel/SetupModel) посреди перезарядки — иначе обрывается анимация HK416!
    if btype == "arc9" and isClientWepReloading(wep) then return end
    local wantMagAtt = (wep.GetNW2String and wep:GetNW2String("ZDF_MagAttId", "")) or ""
    if btype == "arc9" and istable(wep.Attachments) then
        local wantMagCap = (wep.GetNW2Int and wep:GetNW2Int("ZDF_MagCap", 0)) or 0
        patchArc9Entity(wep)
        local ok, err = pcall(function()
            -- Берём ЧИСТОЕ заводское дерево из weapons.Get(cls), чтобы не наследовать обвесы/60-ку из песочницы!
            if not wep._zdfDefaultTree and #wep.Attachments > 0 then
                wep._zdfDefaultTree = clSnapshotArcTree(clGetFactoryArcTree(wep:GetClass(), wep.Attachments))
            end
            -- Для саб-слотов ВСЕГДА берём каноническую attTbl.Attachments, чтобы пустой sl.SubAttachments не обнулил ветку
            local function buildTree(slotList, defList, prefix, depth)
                local out = {}
                if not istable(slotList) then return out end
                for i, sl in ipairs(slotList) do
                    if istable(sl) then
                        local defNode = clMatchDefSubArc(defList, i, sl)
                        local defCand = (defNode and isstring(defNode.Installed) and defNode.Installed ~= "") and defNode.Installed or nil
                        if defCand and sl.Category and not clAttFitsArcSlot(defCand, sl) then defCand = nil end
                        local slDef = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil
                        local path = prefix and (prefix .. "." .. i) or tostring(i)
                        local isHidden = sl.Hidden and true or false
                        local isSkipped = clIsSkippedArcSlot(sl)
                        local target = nil
                        if isHidden then
                            target = defCand or slDef
                        elseif isSkipped then
                            -- Если вставлен реальный расширенный/барабанный магазин из инвентаря — ставим его (с кросс-подбором по ёмкости);
                            -- иначе сбрасываем магазины/камуфляж/чармы/стикеры на ЗАВОДСКОЙ стандарт
                            if wantMagAtt ~= "" and E.SlotAcceptsMagAtt and E.SlotAcceptsMagAtt(sl, wantMagAtt) then
                                target = wantMagAtt
                            elseif wantMagCap >= 5 and E.FindMagAttForSlotAndCap and (function()
                                local cl = string.lower(istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or ""))
                                return (string.find(cl, "_mag", 1, true) or string.find(cl, "mag_", 1, true) or cl == "mag" or string.find(cl, "stanag", 1, true) or string.find(cl, "glockmag", 1, true))
                                    and not (string.find(cl, "ammo", 1, true) or string.find(cl, "magwell", 1, true) or string.find(cl, "magcatch", 1, true) or string.find(cl, "magrelease", 1, true))
                            end)() then
                                local fbAtt = E.FindMagAttForSlotAndCap(sl, wantMagCap, wantMagCap == 33 and "bigstick" or "")
                                target = fbAtt or ((defNode ~= nil) and (defCand or slDef) or slDef)
                            elseif defNode ~= nil then
                                target = defCand or slDef
                            else
                                target = slDef
                            end
                        else
                            local want = A.GetAtt(itemAtts, path)
                            local defAtt = defCand or slDef
                            if want == false then
                                target = sl.Integral and defAtt or nil
                            elseif isstring(want) and want ~= "" and ARC9 and ARC9.Attachments and ARC9.Attachments[want] then
                                target = want
                            else
                                target = defAtt
                            end
                        end
                        local node = { Installed = target, SubAttachments = {} }
                        if target and depth < 5 then
                            local attTbl = ARC9 and ARC9.Attachments and ARC9.Attachments[target] or nil
                            if attTbl and istable(attTbl.Attachments) and #attTbl.Attachments > 0 then
                                -- Сохраняем совместимые заводские саб-слоты (напр. газблок HK416 при замене ствола 14.5" -> 20"!)
                                local subDef = (defNode and istable(defNode.SubAttachments) and #defNode.SubAttachments > 0) and defNode.SubAttachments
                                    or (istable(sl.SubAttachments) and sl.SubAttachments or nil)
                                node.SubAttachments = buildTree(attTbl.Attachments, subDef, path, depth + 1)
                            end
                        end
                        out[i] = node
                    end
                end
                return out
            end
            local tree = buildTree(wep.Attachments, wep._zdfDefaultTree, nil, 0)
            if wep.BuildSubAttachments then wep:BuildSubAttachments(tree) end
            clearArc9Caches(wep)
            if wep.BuildAttachmentAddresses then pcall(wep.BuildAttachmentAddresses, wep) end
            if wep.InvalidateCache then wep:InvalidateCache() end
            if wep.DoInvalidateCache then wep:DoInvalidateCache() end
            if wep.KillModel then wep:KillModel() end
            local lp = LocalPlayer()
            local hasVM = IsValid(lp) and wep:GetOwner() == lp and IsValid(lp:GetViewModel())
            if wep.SetupModel then
                wep:SetupModel(true)
                if hasVM then
                    wep:SetupModel(false)
                end
            end
            if wep.BuildMultiSight then wep:BuildMultiSight() end
            if wep.CheckPPs then wep:CheckPPs() end
            wep.InvalidateSelectIcon = true
            wep._zdfAppliedClHash = (attHash or util.TableToJSON(itemAtts or {}) or "{}") .. "|mag:" .. wantMagAtt
            wep._zdfBuiltVM = hasVM and (istable(wep.VModel) and #wep.VModel > 0 or table.IsEmpty(itemAtts or {}))
        end)
        if not ok then
            print("[ZDF_ATTS CL ERR] arc9: " .. tostring(err))
        end
    elseif btype == "mw" then
        wep._zdfAppliedClHash = (attHash or util.TableToJSON(itemAtts or {}) or "{}") .. "|mag:" .. wantMagAtt
        wep._zdfBuiltVM = true
    end
end

local pendingAttSync = {} -- [entIdx] = { cls, btype, atts, hash }
local lastClReqAt = {}
local lastClRebuildAt = {}

local function requestServerAttSync(entIdx)
    local now = CurTime()
    if (lastClReqAt[entIdx] or 0) > now then return end
    lastClReqAt[entIdx] = now + 1.2
    net.Start("ZDF_Ext_AttRequest")
    net.SendToServer()
end

net.Receive("ZDF_Ext_AttSync", function()
    local wep = net.ReadEntity()
    local entIdx = net.ReadUInt(16)
    local cls = net.ReadString()
    local btype = net.ReadString()
    local json = net.ReadString()
    local atts = util.JSONToTable(json or "{}") or {}
    if A.NormalizeAttMap then atts = A.NormalizeAttMap(atts) or {} end
    local normJson = util.TableToJSON(atts) or "{}"
    local prev = pendingAttSync[entIdx]
    local seq = ((prev and prev.seq) or 0) + 1
    pendingAttSync[entIdx] = { cls = cls, btype = btype, atts = atts, hash = normJson, seq = seq }

    -- Даже если net.ReadEntity() вернул NULL во время загрузки — Entity(entIdx) подхватит сторож ZDF_Ext_ClAttWatch!
    if IsValid(wep) then
        wep._zdfSyncSeq = (wep._zdfSyncSeq or 0) + 1
        local mySeq = wep._zdfSyncSeq
        local hasAtts = not table.IsEmpty(atts)
        applyAttsOnClient(wep, btype, atts, normJson)
        for _, delay in ipairs({ 0.22, 0.75, 1.80 }) do
            timer.Simple(delay, function()
                if not IsValid(wep) or wep._zdfSyncSeq ~= mySeq then return end
                local vmOk = (wep._zdfBuiltVM == true) and (not hasAtts or (istable(wep.VModel) and #wep.VModel > 0))
                local curMagAtt = (wep.GetNW2String and wep:GetNW2String("ZDF_MagAttId", "")) or ""
                if btype == "arc9" and (wep._zdfAppliedClHash ~= (normJson .. "|mag:" .. curMagAtt) or not vmOk) then
                    applyAttsOnClient(wep, btype, atts, normJson)
                end
            end)
        end
    end
end)

-- Клиентский сторож: после перезахода (даже долгой загрузки!) сам дотягивает обвесы и пересобирает ViewModel ARC9
timer.Create("ZDF_Ext_ClAttWatch", 0.35, 0, function()
    local lp = LocalPlayer()
    if not IsValid(lp) or not lp:Alive() then return end
    local wep = lp:GetActiveWeapon()
    if not IsValid(wep) then return end
    local btype = A.GetWeaponBaseType(wep:GetClass())
    if not btype then return end
    if btype == "arc9" then patchArc9Entity(wep) end

    local entIdx = wep:EntIndex()
    local rec = pendingAttSync[entIdx]
    if not rec then
        requestServerAttSync(entIdx)
        return
    end
    if btype ~= "arc9" then return end

    local hasAtts = istable(rec.atts) and not table.IsEmpty(rec.atts)
    local vmMissing = not istable(wep.VModel) or (hasAtts and #wep.VModel == 0)
    local curMagAtt = (wep.GetNW2String and wep:GetNW2String("ZDF_MagAttId", "")) or ""
    local needApply = (wep._zdfAppliedClHash ~= (rec.hash .. "|mag:" .. curMagAtt))
        or (hasAtts and (not wep._zdfBuiltVM or vmMissing))
    if not needApply then return end

    local now = CurTime()
    if (lastClRebuildAt[entIdx] or 0) > now then return end
    lastClRebuildAt[entIdx] = now + 0.8
    applyAttsOnClient(wep, rec.btype, rec.atts, rec.hash)
end)

hook.Add("EntityRemoved", "ZDF_Ext_AttPendingCleanup", function(ent)
    if not IsValid(ent) then return end
    local idx = ent:EntIndex()
    if idx and idx > 0 then
        pendingAttSync[idx] = nil
        lastClReqAt[idx] = nil
        lastClRebuildAt[idx] = nil
    end
end)

-- Запрашиваем синк всех экипированных стволов + оборачиваем хуки/команды MW Base и ARC9 после загрузки
hook.Add("InitPostEntity", "ZDF_Ext_AttClReady", function()
    patchArc9BaseClient()
    wrapExternalCustomHooksAndCmds()
    for _, delay in ipairs({ 1.5, 3.5, 6.5 }) do
        timer.Simple(delay, function()
            patchArc9BaseClient()
            wrapExternalCustomHooksAndCmds()
            if IsValid(LocalPlayer()) then
                net.Start("ZDF_Ext_AttRequest")
                net.SendToServer()
            end
        end)
    end
end)
timer.Simple(1.0, function() patchArc9BaseClient(); wrapExternalCustomHooksAndCmds() end)

-- ═══════════════════════════════════════════════════════════════════════════
-- ЖИВЫЕ 3D-ИКОНКИ ОРУЖИЯ ARC9 EFT (точная математика официального ARC-9!)
-- Реализовано 1-в-1 по cl_model.lua / sh_subatts.lua / sh_elements.lua / cl_drawmodel.lua:
--   • base model = sw.WorldModelMirror or sw.ViewModel + ResetSequence("idle") + SetupBones()
--   • вложенные слоты наследуют parent.Bone и складывают Pos по Rotate(-att_ang) с -sp
--   • GetAttachmentPos: LocalToWorld(Vector(p.x, -p.y, p.z)), RotateAroundAxis(F:r, R:p, U:y),
--     ModelOffset по aang:Forward()*x + Right()*y + Up()*z
--   • AttachmentElements: Installed + InstalledElements + UnInstalledElements + DefaultElements
--     + ActivateElements + Category → Bodygroups / AttPosMods / Models / Skin / HideBones
--   • BoneMerge (EF_BONEMERGE + SetParent) и масштаб через EnableMatrix("RenderMultiply")
-- zdf_live_icons_v2: 0=выкл, 1=схрон/экипировка/мод., 2=всё включая торговцев
-- ═══════════════════════════════════════════════════════════════════════════
do
    local cvLiveIcons = CreateClientConVar("zdf_live_icons_v2", "1", false, false,
        "Живые 3D-иконки оружия ARC9 EFT + MW Base (0=выкл, 1=схрон/экипировка/мод., 2=всё)")
    local cvLiveIconsMW = CreateClientConVar("zdf_live_icons_mw", "1", false, false,
        "Живые 3D-иконки оружия MW Base mg_* (0=выкл, 1=вкл)")
    local cvLiveFill = CreateClientConVar("zdf_live_fill", "0.92", false, false,
        "Заполнение ячейки живыми 3D-иконками ARC9 EFT (0.70–0.96, по умолчанию 0.92)")

    local LI = {}
    E.LiveIcons = LI
    function LI.GetFill()
        local v = cvLiveFill and cvLiveFill:GetFloat() or 0.92
        return math.Clamp(v, 0.70, 0.96)
    end

    local attPool = {}
    local mdlExistCache = {}
    local lastLiveDump = {}

    local function mdlExists(path)
        if not isstring(path) or path == "" then return false end
        local c = mdlExistCache[path]
        if c ~= nil then return c end
        local ok = (not file or not file.Exists or file.Exists(path, "GAME")) and true or false
        mdlExistCache[path] = ok
        return ok
    end

    local function resetPoolEnt(e)
        if e.SetParent then e:SetParent(NULL) end
        if e.RemoveEffects and EF_BONEMERGE then e:RemoveEffects(EF_BONEMERGE) end
        if e.DisableMatrix then pcall(e.DisableMatrix, e, "RenderMultiply") end
        if e.SetMaterial then e:SetMaterial("") end
        if e.SetSubMaterial then
            for si = 0, 7 do e:SetSubMaterial(si, "") end
        end
        if e.SetModelScale then e:SetModelScale(1, 0) end
        if e.SetColor then e:SetColor(color_white) end
        if e.SetSkin then e:SetSkin(0) end
        local nbg = e.GetNumBodyGroups and e:GetNumBodyGroups() or 0
        for b = 0, nbg - 1 do e:SetBodygroup(b, 0) end
    end

    local function getPoolEnt(idx, mdl)
        local e = attPool[idx]
        if not IsValid(e) then
            e = ClientsideModel(mdl, RENDERGROUP_OTHER)
            if not IsValid(e) then return nil end
            e:SetNoDraw(true)
            attPool[idx] = e
        else
            resetPoolEnt(e)
            if string.lower(e:GetModel() or "") ~= string.lower(mdl) then
                e:SetModel(mdl)
            end
        end
        local em = string.lower(e:GetModel() or "")
        if em == "" or em == "models/error.mdl" then
            mdlExistCache[mdl] = false
            return nil
        end
        resetPoolEnt(e)
        return e
    end

    function LI.Cleanup()
        for i = #attPool, 1, -1 do
            local e = attPool[i]
            if IsValid(e) then
                if e.SetParent then e:SetParent(NULL) end
                e:Remove()
            end
            attPool[i] = nil
        end
    end

    local function getMagAttId(item)
        if not istable(item) or not item.magItemId or not E.GetDef then return nil end
        local md = E.GetDef(item.magItemId)
        if md and isstring(md.magAttId) and md.magAttId ~= "" then
            return md.magAttId
        end
        return nil
    end

    function LI.GetMode() return cvLiveIcons and cvLiveIcons:GetInt() or 1 end


    function LI.HasCustomState(item)
        if not istable(item) then return false end
        if item.magRemoved == true then return true end
        if item.magItemId and E.GetDef then
            local md = E.GetDef(item.magItemId)
            if md and md.isSpecialMag == true then return true end
        end
        if istable(item.atts) then
            for _ in pairs(item.atts) do return true end
        end
        return false
    end

    -- ═══ MW-пистолеты: 3D-иконки ОТКЛЮЧЕНЫ ═══
    -- Сборка mg_base для пистолетов отдаёт заваленный ракурс, поэтому для них показываем
    -- штатную иконку предмета, а не живое 3D. Вернуть обратно: zdf_ti_mw_pistols 1
    local cvMwPistolIcons = CreateConVar("zdf_ti_mw_pistols", "0", FCVAR_ARCHIVE,
        "Живые 3D-иконки для пистолетов MW Base (0 = выкл, 1 = вкл)")

    -- ═══ MW: 3D-иконки ОТКЛЮЧЕНЫ ПОЛНОСТЬЮ (HUB-V5.9.5) ═══
    -- Причина: у world-моделей mg_base НЕТ костей дула/приклада (tag_reflex / tag_mag_attach
    -- есть, muzB и rearB = nil), ось ствола строится по габаритам меша, и часть стволов
    -- сборка кладёт ВЕРТИКАЛЬНО - в широкой ячейке получается узкая полоска вместо оружия.
    -- Стабилизировать ракурс не удалось (попытки V5.8.2-V5.9.4 откачены), поэтому для ВСЕХ
    -- стволов MW показывается 2D-иконка предмета. Вернуть 3D: zdf_ti_mw_icons 1
    local cvMwNo3D = CreateConVar("zdf_ti_mw_icons", "0", FCVAR_ARCHIVE,
        "Живые 3D-иконки для ВСЕГО оружия MW Base (0 = 2D-иконки, 1 = 3D)")
    local mwPistolClsCache = {}

    -- База оружия = MW? Проверяем ОБЯЗАТЕЛЬНО, иначе под «MW-пистолеты» попадали
    -- CS:S/HL2/M9K пистолеты (Dual Elites, USP .45 и т.п.) и у них пропадала 3D-иконка.
    local function isMwBaseClass(cls)
        if not isstring(cls) or cls == "" then return false end
        if string.sub(string.lower(cls), 1, 3) == "mg_" then return true end
        if A and A.GetWeaponBaseType then
            local ok, bt = pcall(A.GetWeaponBaseType, cls)
            if ok and bt == "mw" then return true end
        end
        return false
    end

    function LI.IsMwPistol(cls, def, sw)
        if not cvMwPistolIcons or cvMwPistolIcons:GetBool() then return false end
        if not isMwBaseClass(cls) then return false end
        local lc = isstring(cls) and string.lower(cls) or ""
        if lc ~= "" then
            local hit = mwPistolClsCache[lc]
            if hit ~= nil then return hit end
        end
        local res = false
        if istable(def) and (def.tierKey == "pistol" or def.slot == "pistol") then
            res = true
        else
            local cat = string.lower(tostring(sw and sw.Category or ""))
            local base = string.lower(tostring(sw and sw.Base or ""))
            if string.find(cat, "pistol", 1, true) or string.find(cat, "handgun", 1, true)
                or string.find(base, "pistol", 1, true) or string.find(base, "handgun", 1, true) then
                res = true
            end
        end
        if lc ~= "" then mwPistolClsCache[lc] = res end
        return res
    end

    -- «Показывать MW без 3D»: либо выключено глобально, либо это пистолет MW
    function LI.IsMwNo3D(cls, def, sw)
        if not isMwBaseClass(cls) then return false end
        if cvMwNo3D and not cvMwNo3D:GetBool() then
            if isstring(cls) then mwPistolClsCache[string.lower(cls)] = true end
            return true
        end
        return LI.IsMwPistol(cls, def, sw)
    end

    local liveBaseCache = {}
    local liveBaseCacheMode, liveBaseCacheMw = -1, -1
    local keyCache = setmetatable({}, { __mode = "k" })

    -- Смена zdf_ti_mw_pistols сразу пересобирает кэш «живая иконка или нет» и сбрасывает запечённые RT
    cvars.RemoveChangeCallback("zdf_ti_mw_pistols", "zdf_mw_pistol_refresh")
    cvars.AddChangeCallback("zdf_ti_mw_pistols", function(_, _, new)
        for k in pairs(liveBaseCache) do liveBaseCache[k] = nil end
        for k in pairs(mwPistolClsCache) do mwPistolClsCache[k] = nil end
        if LocalPlayer and IsValid(LocalPlayer()) then pcall(function() LocalPlayer():ConCommand("zdf_rebuild_icons") end) end
        E.Dbg("[ZDF] MW-пистолеты: 3D-иконки " .. ((tostring(new) == "1") and "ВКЛ" or "ВЫКЛ") .. ", инвентарь перерисуется.")
    end, "zdf_mw_pistol_refresh")

    -- Смена zdf_ti_mw_icons: сброс кэша и запечённых RT, чтобы 2D/3D переключились сразу
    cvars.RemoveChangeCallback("zdf_ti_mw_icons", "zdf_mw_icons_refresh")
    cvars.AddChangeCallback("zdf_ti_mw_icons", function(_, _, new)
        for k in pairs(liveBaseCache) do liveBaseCache[k] = nil end
        for k in pairs(mwPistolClsCache) do mwPistolClsCache[k] = nil end
        if LocalPlayer and IsValid(LocalPlayer()) then pcall(function() LocalPlayer():ConCommand("zdf_rebuild_icons") end) end
        E.Dbg("[ZDF] MW: 3D-иконки " .. ((tostring(new) == "1") and "ВКЛ" or "ВЫКЛ (2D-иконки)") .. ", инвентарь перерисуется.")
    end, "zdf_mw_icons_refresh")

    function LI.GetLiveBase(itemId, def)
        local mode = cvLiveIcons and cvLiveIcons:GetInt() or 1
        if mode <= 0 then return nil end
        if not def or def.cat ~= "weapon" or def.isGrenade then return nil end
        local mwMode = cvLiveIconsMW and cvLiveIconsMW:GetInt() or 1
        if mode ~= liveBaseCacheMode or mwMode ~= liveBaseCacheMw then
            liveBaseCache = {}
            liveBaseCacheMode, liveBaseCacheMw = mode, mwMode
        end
        local ck = tostring(itemId)
        local cached = liveBaseCache[ck]
        if cached ~= nil then return cached or nil end
        local cls = E.WeaponClassOf and E.WeaponClassOf(itemId) or def.cls
        if not cls or not A.GetWeaponBaseType then liveBaseCache[ck] = false; return nil end
        local btype = A.GetWeaponBaseType(cls)
        -- Используем weapons.GetStored(cls) (БЕЗ глубокого table.Copy!) и кэшируем результат навсегда
        local res = false
        if btype == "arc9" and ARC9 and istable(ARC9.Attachments) then
            local sw = (weapons and weapons.GetStored and weapons.GetStored(cls)) or (weapons and weapons.Get and weapons.Get(cls)) or nil
            if sw and istable(sw.Attachments) then res = "arc9" end
        elseif btype == "mw" and mwMode > 0 and istable(MW_ATTS)
            and (not cvMwNo3D or cvMwNo3D:GetBool()) then
            local sw = (weapons and weapons.GetStored and weapons.GetStored(cls)) or (weapons and weapons.Get and weapons.Get(cls)) or nil
            if sw and istable(sw.Customization) and #sw.Customization > 0
                and not LI.IsMwPistol(cls, def, sw) then
                res = "mw"
            end
        end
        liveBaseCache[ck] = res
        return res or nil
    end

    function LI.ShouldLive(itemId, def, item, isTraderCard)
        local mode = cvLiveIcons and cvLiveIcons:GetInt() or 1
        if mode <= 0 then return false end
        if not LI.GetLiveBase(itemId, def) then return false end
        if mode >= 2 then return true end
        if not isTraderCard then return true end
        return LI.HasCustomState(item)
    end

    function LI.BuildKey(itemId, item, isRot, def)
        local now = RealTime()
        if istable(item) then
            local rec = keyCache[item]
            local rotFlag = isRot and true or false
            if rec and rec.rot == rotFlag and rec.id == itemId and rec.mag == item.magItemId
                and rec.rem == item.magRemoved and rec.attsRef == item.atts and (now - rec.t) < 0.35 then
                return rec.key
            end
        end
        local parts = {}
        if istable(item) and istable(item.atts) then
            for k, v in pairs(item.atts) do
                parts[#parts + 1] = tostring(k) .. "=" .. (v == false and "0" or tostring(v))
            end
            table.sort(parts)
        end
        local magTag = (istable(item) and item.magRemoved == true) and "X" or (tostring(getMagAttId(item) or "D") .. ":" .. tostring(istable(item) and (tonumber(item.magCap) or 0) or 0))
        local btype = def and LI.GetLiveBase(itemId, def) or "arc9"
        local pfx = (btype == "mw") and "LIVEMW5|" or "LIVE49|"
        local key = pfx .. tostring(itemId) .. "|M:" .. magTag .. "|A:" .. table.concat(parts, ";") .. (isRot and "|R" or "|N")
        if istable(item) then
            keyCache[item] = { key = key, rot = isRot and true or false, id = itemId, mag = item.magItemId, rem = item.magRemoved, attsRef = item.atts, t = now }
        end
        return key
    end

    local function applyBodygroups(ent, bgs)
        if not IsValid(ent) or not bgs then return end
        if isstring(bgs) then
            if ent.SetBodyGroups then
                pcall(ent.SetBodyGroups, ent, bgs)
            else
                for i = 1, #bgs do
                    local v = tonumber(string.sub(bgs, i, i))
                    if v then ent:SetBodygroup(i - 1, v) end
                end
            end
        elseif istable(bgs) then
            for k, v in pairs(bgs) do
                if istable(v) then
                    local ind = v.ind ~= nil and v.ind or v[1]
                    local bg = v.bg ~= nil and v.bg or v[2]
                    if ind ~= nil and bg ~= nil then
                        ent:SetBodygroup(tonumber(ind) or 0, tonumber(bg) or 0)
                    end
                elseif isnumber(k) and isnumber(v) then
                    ent:SetBodygroup(k, v)
                end
            end
        end
    end

    local function isSkipVisualSlot(catStr)
        local cl = string.lower(tostring(catStr or ""))
        if string.find(cl, "universal_camo", 1, true) then return true end
        if string.find(cl, "charm", 1, true) then return true end
        if string.find(cl, "sticker", 1, true) then return true end
        if string.find(cl, "cosmetic", 1, true) then return true end
        if string.find(cl, "extra", 1, true) and not string.find(cl, "extract", 1, true) then return true end
        return false
    end

    local function isMagSlot(catStr)
        local cl = string.lower(tostring(catStr or ""))
        if string.find(cl, "magwell", 1, true) or string.find(cl, "magcatch", 1, true)
            or string.find(cl, "magrelease", 1, true) or string.find(cl, "magpouch", 1, true)
            or string.find(cl, "maglock", 1, true) or string.find(cl, "magbutton", 1, true) then
            return false
        end
        return (string.find(cl, "_mag", 1, true) ~= nil)
            or (string.find(cl, "mag_", 1, true) ~= nil)
            or (cl == "mag")
            or (string.find(cl, "stanag", 1, true) ~= nil)
            or (string.find(cl, "akmag", 1, true) ~= nil)
            or (string.find(cl, "pmag", 1, true) ~= nil)
            or (string.find(cl, "glockmag", 1, true) ~= nil)
    end

    local function getAttTblSafe(attId)
        if not isstring(attId) or attId == "" or not ARC9 then return nil end
        if ARC9.GetAttTable then
            local t = ARC9.GetAttTable(attId)
            if istable(t) then return t end
        end
        return ARC9.Attachments and ARC9.Attachments[attId] or nil
    end

    local function applyRenderScale(ent, sc)
        if not IsValid(ent) then return end
        local v = isvector(sc) and sc or Vector(sc, sc, sc)
        if math.abs(v.x - 1) < 0.002 and math.abs(v.y - 1) < 0.002 and math.abs(v.z - 1) < 0.002 then return end
        if Matrix and ent.EnableMatrix then
            local mat = Matrix()
            mat:Scale(v)
            ent:EnableMatrix("RenderMultiply", mat)
        elseif ent.SetModelScale then
            ent:SetModelScale(math.Clamp((v.x + v.y + v.z) / 3, 0.1, 3.0), 0)
        end
    end

    local function markElList(dst, list)
        if isstring(list) and list ~= "" then
            dst[list] = true
        elseif istable(list) then
            for _, el in ipairs(list) do
                if isstring(el) and el ~= "" then dst[el] = true end
            end
        end
    end

    local function copyVec(v)
        if not v then return Vector(0, 0, 0) end
        return Vector(v.x or v[1] or 0, v.y or v[2] or 0, v.z or v[3] or 0)
    end

    local function copyAng(a)
        if not a then return Angle(0, 0, 0) end
        return Angle(a.p or a[1] or 0, a.y or a[2] or 0, a.r or a[3] or 0)
    end

    local function setIdleSequence(ent, sw)
        if not IsValid(ent) or not ent.LookupSequence or not ent.ResetSequence then return end
        local cands = {}
        local anims = istable(sw) and sw.Animations or nil
        if istable(anims) and istable(anims.idle) then
            local src = anims.idle.Source
            if isstring(src) then cands[#cands + 1] = src
            elseif istable(src) then
                for _, s in ipairs(src) do
                    if isstring(s) then cands[#cands + 1] = s end
                end
            end
        end
        cands[#cands + 1] = "idle"
        cands[#cands + 1] = "idle_raw"
        cands[#cands + 1] = "Idle"
        for _, nm in ipairs(cands) do
            local seq = ent:LookupSequence(nm)
            if seq and seq >= 0 then
                ent:ResetSequence(seq)
                if ent.SetCycle then ent:SetCycle(0) end
                if ent.SetPoseParameter then ent:SetPoseParameter("sights", 0) end
                return
            end
        end
    end

    -- Собирает полную 3D-модель ARC9 EFT с точной математикой HaodongMo/ARC-9!
    function LI.PrepareArc9Assembly(cls, item, baseEnt, basePos, baseAng, fallbackModel)
        local sw = weapons and weapons.Get and weapons.Get(cls) or nil
        if not sw or not IsValid(baseEnt) or not (ARC9 and istable(ARC9.Attachments)) then return nil end

        local chosenMdl = nil
        if isstring(sw.WorldModelMirror) and sw.WorldModelMirror ~= "" and mdlExists(sw.WorldModelMirror) then
            chosenMdl = sw.WorldModelMirror
        elseif isstring(sw.ViewModel) and sw.ViewModel ~= "" and mdlExists(sw.ViewModel) then
            chosenMdl = sw.ViewModel
        elseif isstring(fallbackModel) and fallbackModel ~= "" and mdlExists(fallbackModel) then
            chosenMdl = fallbackModel
        elseif isstring(sw.WorldModel) and sw.WorldModel ~= "" and mdlExists(sw.WorldModel) then
            chosenMdl = sw.WorldModel
        end
        if not chosenMdl then return nil end

        resetPoolEnt(baseEnt)
        if string.lower(baseEnt:GetModel() or "") ~= string.lower(chosenMdl) then
            baseEnt:SetModel(chosenMdl)
        end
        local em = string.lower(baseEnt:GetModel() or "")
        if em == "" or em == "models/error.mdl" then return nil end
        resetPoolEnt(baseEnt)

        baseEnt:SetSkin(tonumber(sw.DefaultSkin) or 0)
        applyBodygroups(baseEnt, sw.DefaultBodygroups)
        setIdleSequence(baseEnt, sw)

        local bOrg = basePos or Vector(0, 0, 0)
        local bRot = baseAng or Angle(0, 0, 0)
        baseEnt:SetPos(bOrg)
        baseEnt:SetAngles(bRot)
        if baseEnt.SetRenderOrigin then baseEnt:SetRenderOrigin(bOrg) end
        if baseEnt.SetRenderAngles then baseEnt:SetRenderAngles(bRot) end
        if baseEnt.InvalidateBoneCache then pcall(baseEnt.InvalidateBoneCache, baseEnt) end
        if baseEnt.SetupBones then pcall(baseEnt.SetupBones, baseEnt) end

        local itemAtts = (istable(item) and istable(item.atts)) and item.atts or {}
        local magRemoved = (istable(item) and item.magRemoved == true) or false
        local magAttOverride = getMagAttId(item)
        local magItemDef = (istable(item) and item.magItemId and E.GetDef) and E.GetDef(item.magItemId) or nil
        local magCapOverride = math.floor(tonumber((magItemDef and magItemDef.magCap) or (istable(item) and item.magCap)) or 0)
        local magHintOverride = (magItemDef and isstring(magItemDef.name) and string.find(string.lower(magItemDef.name), "big", 1, true)) and "bigstick" or ((magCapOverride == 33 or magCapOverride == 31) and "bigstick" or "")
        local function resolveMagForSlot(sl, defId)
            if magRemoved then return nil end
            if magAttOverride and getAttTblSafe(magAttOverride) and (not sl.Category or clAttFitsArcSlot(magAttOverride, sl)) then
                return magAttOverride
            end
            if magCapOverride >= 5 and E.FindMagAttForSlotAndCap then
                local fb = E.FindMagAttForSlotAndCap(sl, magCapOverride, magHintOverride)
                if fb and getAttTblSafe(fb) then return fb end
            end
            return defId
        end
        -- Берём реальное заводское дерево вложенных обвесов оружия (sw.Attachments[i].SubAttachments)!
        -- В ARC9 EFT именно там лежат штатные ствол/цевьё/газблок MCX, пистолетная рукоятка/дульник/сошки РПД, целик АК-12!
        local defTree = clSnapshotArcTree(clGetFactoryArcTree(cls, sw.Attachments))

        -- Проход 1: определяем все активные обвесы и набор элементов В ДЕТЕРМИНИРОВАННОМ ПОРЯДКЕ (как sh_elements.lua)
        local activeEls = {}
        local activeElOrder = {}
        local function addElName(nm)
            if isstring(nm) and nm ~= "" and not activeEls[nm] then
                activeEls[nm] = true
                activeElOrder[#activeElOrder + 1] = nm
            end
        end
        local function addElList(list)
            if isstring(list) then addElName(list)
            elseif istable(list) then
                for _, el in ipairs(list) do addElName(el) end
            end
        end
        addElList(sw.DefaultElements)
        local extraAttEleTables = {}
        local skipDump = {}

        local function collectElements(slotList, defList, prefix, depth)
            if depth > 5 or not istable(slotList) then return end
            for i, sl in ipairs(slotList) do
                if istable(sl) then
                    local defNode = clMatchDefSubArc(defList, i, sl)
                    local defCand = (defNode and isstring(defNode.Installed) and defNode.Installed ~= "") and defNode.Installed or nil
                    if defCand and sl.Category and not clAttFitsArcSlot(defCand, sl) then defCand = nil end
                    local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
                    local path = prefix and (prefix .. "." .. i) or tostring(i)
                    if sl.Hidden then
                        skipDump[#skipDump + 1] = "  [HIDDEN_SLOT] " .. path .. " cat=" .. catStr .. " inst=" .. tostring(defCand or sl.Installed)
                    elseif not isSkipVisualSlot(catStr) then
                        local defId = defCand
                            or ((isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil)
                        local inst
                        if isMagSlot(catStr) then
                            inst = resolveMagForSlot(sl, defId)
                        else
                            local ov = A.GetAtt and A.GetAtt(itemAtts, path) or nil
                            if ov == false then inst = nil
                            elseif isstring(ov) and ov ~= "" then inst = ov
                            else inst = defId end
                        end

                        local attTbl = inst and getAttTblSafe(inst) or nil
                        if attTbl then
                            addElList(sl.InstalledElements)
                            addElName(inst)
                            addElList(attTbl.ActivateElements)
                            addElList(attTbl.Category)
                            if istable(attTbl.Element) then
                                extraAttEleTables[#extraAttEleTables + 1] = attTbl.Element
                            end
                            if istable(attTbl.Attachments) and #attTbl.Attachments > 0 then
                                local subDef = (defNode and istable(defNode.SubAttachments) and #defNode.SubAttachments > 0) and defNode.SubAttachments
                                    or (istable(sl.SubAttachments) and sl.SubAttachments or nil)
                                collectElements(attTbl.Attachments, subDef, path, depth + 1)
                            end
                        else
                            if inst then
                                skipDump[#skipDump + 1] = "  [NO_ATT_TBL] " .. path .. " inst=" .. tostring(inst)
                            end
                            addElList(sl.UnInstalledElements)
                            addElList(sl.EmptyElements)
                        end
                    end
                end
            end
        end
        collectElements(sw.Attachments, defTree, nil, 0)

        -- Собираем активные таблицы AttachmentElements + AttPosMods + HideBones + Skin/Bodygroups (детерминированно!)
        local function readBgStr(ent)
            local out = {}
            local nb = ent.GetNumBodyGroups and ent:GetNumBodyGroups() or 0
            for b = 0, math.min(nb - 1, 24) do out[#out + 1] = tostring(ent:GetBodygroup(b) or 0) end
            return table.concat(out, "")
        end
        local fakeWep = setmetatable({
            Attachments = sw.Attachments or {},
            GetElements = function() return activeEls end,
            HasElement = function(_, el) return activeEls[el] == true end,
            GetValue = function(_, k) return sw[k] end,
            GetProcessedValue = function(_, k) return sw[k] end,
            GetOwner = function() return NULL end,
            Clip1 = function() return magRemoved and 0 or 30 end,
            GetLoadedRounds = function() return magRemoved and 0 or 30 end,
            GetMaxClip1 = function() return 30 end,
            GetSight = function() return {} end,
            GetCustomize = function() return false end,
            GetUBGL = function() return false end,
            GetReloading = function() return false end,
            GetSafe = function() return false end,
            GetFiremode = function() return 1 end,
            GetNWInt = function() return 0 end,
            GetNWBool = function() return false end,
            GetNWFloat = function() return 0 end,
            GetNWString = function() return "" end,
            GetNW2Int = function() return 0 end,
            GetNW2Bool = function() return false end,
            GetNW2Float = function() return 0 end,
            GetNW2String = function() return "" end,
            RunHook = function() end,
        }, { __index = sw })

        local elHookStatus = "none"
        if isfunction(sw.Hook_ModifyElements) then
            local okE, resE = pcall(sw.Hook_ModifyElements, fakeWep, activeEls)
            if okE and istable(resE) then
                for k, v in pairs(resE) do
                    if v and not activeEls[k] then
                        activeEls[k] = true
                        activeElOrder[#activeElOrder + 1] = k
                    end
                end
                elHookStatus = "ok"
            else
                elHookStatus = okE and "ok-nil" or ("err:" .. tostring(resE))
            end
        end

        local activeEleTables = {}
        local attPosMods = {}
        local hiddenBones = {}
        if istable(sw.HideBones) then
            for _, bn in ipairs(sw.HideBones) do if isstring(bn) then hiddenBones[bn] = true end end
        end
        if istable(sw.AttachmentElements) then
            for _, elName in ipairs(activeElOrder) do
                local ae = sw.AttachmentElements[elName]
                if istable(ae) then activeEleTables[#activeEleTables + 1] = ae end
            end
        end
        for _, ae in ipairs(extraAttEleTables) do
            activeEleTables[#activeEleTables + 1] = ae
        end
        for _, ae in ipairs(activeEleTables) do
            if istable(ae.AttPosMods) then
                for addr, mod in pairs(ae.AttPosMods) do
                    if istable(mod) then attPosMods[addr] = mod end
                end
            end
            if istable(ae.HideBones) then
                for _, bn in ipairs(ae.HideBones) do if isstring(bn) then hiddenBones[bn] = true end end
            end
            if ae.Bodygroups then applyBodygroups(baseEnt, ae.Bodygroups) end
            if ae.VMBodygroups then applyBodygroups(baseEnt, ae.VMBodygroups) end
            if ae.Skin then baseEnt:SetSkin(tonumber(ae.Skin) or 0) end
        end

        local bgsBeforeHook = readBgStr(baseEnt)
        local bgHookStatus = "none"
        if isfunction(sw.Hook_ModifyBodygroups) then
            local okB, errB = pcall(sw.Hook_ModifyBodygroups, fakeWep, { model = baseEnt, elements = activeEls })
            bgHookStatus = okB and "ok" or ("err:" .. tostring(errB))
        end
        local bgsAfterHook = readBgStr(baseEnt)
        -- У c_rpd.mdl (darsu_eft) в статичном кадре idle лента links.smd (BG[2]) свисает вертикальной палкой до пола —
        -- прячем висящую ленту для иконки, но сам круглый бубен mag.smd (BG[3]) оставляем при вставленном магазине!
        if string.find(string.lower(chosenMdl), "c_rpd.mdl", 1, true) then
            baseEnt:SetBodygroup(2, 0)
            baseEnt:SetBodygroup(3, magRemoved and 0 or 1)
            bgsAfterHook = readBgStr(baseEnt)
        end
        if isfunction(sw.Hook_ModifySkin) then
            pcall(sw.Hook_ModifySkin, fakeWep, { model = baseEnt, elements = activeEls })
        end

        -- Проход 2: строим плоский список деталей с точной математикой BuildSubAttachmentTree (sh_subatts.lua:104-147)
        local drawList = {}
        local function buildFlatSlots(slotList, defList, prefix, depth, pBone, pPos, pAng, pScale)
            if depth > 5 or not istable(slotList) then return end
            for i, sl in ipairs(slotList) do
                if istable(sl) and not sl.Hidden and not sl.NoDraw then
                    local defNode = clMatchDefSubArc(defList, i, sl)
                    local defCand = (defNode and isstring(defNode.Installed) and defNode.Installed ~= "") and defNode.Installed or nil
                    if defCand and sl.Category and not clAttFitsArcSlot(defCand, sl) then defCand = nil end
                    local catStr = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
                    if not isSkipVisualSlot(catStr) then
                        local path = prefix and (prefix .. "." .. i) or tostring(i)
                        local defId = defCand
                            or ((isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil)
                        local inst
                        if isMagSlot(catStr) then
                            inst = resolveMagForSlot(sl, defId)
                        else
                            local ov = A.GetAtt and A.GetAtt(itemAtts, path) or nil
                            if ov == false then inst = nil
                            elseif isstring(ov) and ov ~= "" then inst = ov
                            else inst = defId end
                        end

                        local attTbl = inst and getAttTblSafe(inst) or nil
                        if attTbl then
                            local sBone, sPos, sAng, sScale
                            if depth == 0 then
                                sBone = sl.Bone
                                sPos = copyVec(sl.Pos)
                                sAng = copyAng(sl.Ang)
                                sScale = tonumber(sl.Scale) or 1
                                local mod = attPosMods[i]
                                if mod then
                                    if mod.Bone then sBone = mod.Bone end
                                    if mod.Pos then sPos = copyVec(mod.Pos) end
                                    if mod.Ang then sAng = copyAng(mod.Ang) end
                                    if mod.Scale then sScale = tonumber(mod.Scale) or sScale end
                                end
                            else
                                -- ОФИЦИАЛЬНАЯ ФОРМУЛА ARC-9 sh_subatts.lua:108-147
                                sBone = pBone
                                sScale = (tonumber(sl.Scale) or 1) * (pScale or 1)
                                local offAng = Angle(0, 0, 0)
                                local fwd, upv, rgt = offAng:Forward(), offAng:Up(), offAng:Right()
                                local negPAng = Angle(-pAng.p, -pAng.y, -pAng.r)
                                fwd:Rotate(negPAng)
                                upv:Rotate(negPAng)
                                rgt:Rotate(negPAng)
                                local sp = copyVec(sl.Pos) * sScale
                                sPos = Vector(pPos.x, pPos.y, pPos.z)
                                    + (fwd * -sp.x) + (rgt * -sp.y) + (upv * -sp.z)
                                local subA = copyAng(sl.Ang)
                                sAng = Angle(pAng.p + subA.p, pAng.y + subA.y, pAng.r + subA.r)
                                sAng:Normalize()
                            end

                            if istable(attTbl.HideBones) then
                                for _, bn in ipairs(attTbl.HideBones) do if isstring(bn) then hiddenBones[bn] = true end end
                            end

                            drawList[#drawList + 1] = {
                                path = path,
                                inst = inst,
                                sl = sl,
                                attTbl = attTbl,
                                bone = sBone,
                                pos = sPos,
                                ang = sAng,
                                scale = sScale,
                            }

                            if istable(attTbl.Attachments) and #attTbl.Attachments > 0 then
                                local subDef = (defNode and istable(defNode.SubAttachments) and #defNode.SubAttachments > 0) and defNode.SubAttachments
                                    or (istable(sl.SubAttachments) and sl.SubAttachments or nil)
                                buildFlatSlots(attTbl.Attachments, subDef, path, depth + 1, sBone, sPos, sAng, sScale)
                            end
                        end
                    end
                end
            end
        end
        buildFlatSlots(sw.Attachments, defTree, nil, 0, nil, nil, nil, 1)

        local function getBaseBonePose(boneName)
            if not isstring(boneName) or boneName == "" or not baseEnt.LookupBone then
                return nil, nil
            end
            local bid = baseEnt:LookupBone(boneName)
            if not bid or bid < 0 then return nil, nil end
            if baseEnt.GetBoneMatrix then
                local bm = baseEnt:GetBoneMatrix(bid)
                if bm then
                    local bp, ba = bm:GetTranslation(), bm:GetAngles()
                    if bp and ba then return bp, ba end
                end
            end
            if baseEnt.GetBonePosition then
                local bp, ba = baseEnt:GetBonePosition(bid)
                if bp and ba then return bp, ba end
            end
            return nil, nil
        end

        -- ОФИЦИАЛЬНАЯ ФОРМУЛА ARC-9 cl_model.lua:134-157 (GetAttachmentPos)
        local function calcArc9WorldPose(boneName, slotPos, slotAng, slotScale, atttbl)
            local bpos, bang = getBaseBonePose(boneName)
            if not bpos or not bang then return nil, nil end

            local apos, aang = LocalToWorld(Vector(slotPos.x, -slotPos.y, slotPos.z), bang, bpos, bang)
            local finalAng = Angle(slotAng.p, slotAng.y, slotAng.r)
            if atttbl and atttbl.ModelAngleOffset then
                local ma = atttbl.ModelAngleOffset
                finalAng.p = finalAng.p + (ma.p or 0)
                finalAng.y = finalAng.y + (ma.y or 0)
                finalAng.r = finalAng.r + (ma.r or 0)
            end
            aang:Set(bang)
            aang:RotateAroundAxis(aang:Forward(), finalAng.r)
            aang:RotateAroundAxis(aang:Right(),   finalAng.p)
            aang:RotateAroundAxis(aang:Up(),      finalAng.y)

            if atttbl and atttbl.ModelOffset then
                local mo = atttbl.ModelOffset * (slotScale or 1)
                apos = apos + aang:Forward() * mo.x + aang:Right() * mo.y + aang:Up() * mo.z
            end
            return apos, aang
        end

        local drawEnts = { baseEnt }
        local poolIdx = 0
        local dumpLines = {}

        -- 1) Дополнительные модели из AttachmentElements (ele.Models)
        for _, ae in ipairs(activeEleTables) do
            if istable(ae.Models) then
                for _, emSpec in ipairs(ae.Models) do
                    if istable(emSpec) and isstring(emSpec.Model) and mdlExists(emSpec.Model) and poolIdx < 52 then
                        poolIdx = poolIdx + 1
                        local ent = getPoolEnt(poolIdx, emSpec.Model)
                        if IsValid(ent) then
                            if emSpec.Skin then ent:SetSkin(tonumber(emSpec.Skin) or 0) end
                            if emSpec.Bodygroups then applyBodygroups(ent, emSpec.Bodygroups) end
                            local scVec = emSpec.ScaleVector or (Vector(1, 1, 1) * (tonumber(emSpec.Scale) or 1))
                            applyRenderScale(ent, scVec)
                            if emSpec.BoneMerge and EF_BONEMERGE then
                                ent:AddEffects(EF_BONEMERGE)
                                ent:SetParent(baseEnt)
                                drawEnts[#drawEnts + 1] = ent
                            else
                                local apos, aang = calcArc9WorldPose(emSpec.Bone, copyVec(emSpec.Pos), copyAng(emSpec.Ang), tonumber(emSpec.Scale) or 1, nil)
                                if apos and aang then
                                    ent:SetPos(apos); ent:SetAngles(aang)
                                    if ent.SetRenderOrigin then ent:SetRenderOrigin(apos) end
                                    if ent.SetRenderAngles then ent:SetRenderAngles(aang) end
                                    if ent.InvalidateBoneCache then pcall(ent.InvalidateBoneCache, ent) end
                                    if ent.SetupBones then pcall(ent.SetupBones, ent) end
                                    drawEnts[#drawEnts + 1] = ent
                                end
                            end
                        end
                    end
                end
            end
        end

        -- 2) Все модели установленных обвесов (и магазина!)
        for _, node in ipairs(drawList) do
            local attTbl = node.attTbl
            local mdl = attTbl.Model
            if attTbl.NoDraw then
                dumpLines[#dumpLines + 1] = string.format("  [SKIP_NODRAW] %s (%s)", node.path, node.inst)
            elseif hiddenBones[node.bone or -1] then
                dumpLines[#dumpLines + 1] = string.format("  [HIDDEN_BONE] %s (%s) bone=%s", node.path, node.inst, tostring(node.bone))
            elseif isstring(mdl) and mdl ~= "" then
                if not mdlExists(mdl) then
                    dumpLines[#dumpLines + 1] = string.format("  [NO_MDL_FILE] %s (%s) mdl=%s", node.path, node.inst, mdl)
                elseif poolIdx < 56 then
                    poolIdx = poolIdx + 1
                    local ent = getPoolEnt(poolIdx, mdl)
                    if IsValid(ent) then
                        if attTbl.ModelSkin then ent:SetSkin(tonumber(attTbl.ModelSkin) or 0) end
                        if attTbl.ModelBodygroups then applyBodygroups(ent, attTbl.ModelBodygroups) end
                        if isstring(attTbl.ModelMaterial) and attTbl.ModelMaterial ~= "" then
                            for si = 0, 4 do ent:SetSubMaterial(si, attTbl.ModelMaterial) end
                        end
                        if attTbl.RTScopeSubmatIndex then
                            ent:SetSubMaterial(attTbl.RTScopeSubmatIndex, "vgui/black")
                        end
                        local sc = math.Clamp((tonumber(node.scale) or 1) * (tonumber(attTbl.Scale) or 1), 0.15, 3.0)
                        applyRenderScale(ent, sc)

                        if attTbl.BoneMerge and EF_BONEMERGE then
                            if ent.SetRenderOrigin then ent:SetRenderOrigin(nil) end
                            if ent.SetRenderAngles then ent:SetRenderAngles(nil) end
                            ent:SetPos(bOrg); ent:SetAngles(bRot)
                            ent:AddEffects(EF_BONEMERGE)
                            ent:SetParent(baseEnt)
                            if ent.InvalidateBoneCache then pcall(ent.InvalidateBoneCache, ent) end
                            if ent.SetupBones then pcall(ent.SetupBones, ent) end
                            drawEnts[#drawEnts + 1] = ent
                            dumpLines[#dumpLines + 1] = string.format("  [BM] %s (%s) -> %s", node.path, node.inst, mdl)
                        else
                            local apos, aang = calcArc9WorldPose(node.bone, node.pos, node.ang, node.scale, attTbl)
                            if apos and aang then
                                ent:SetPos(apos); ent:SetAngles(aang)
                                if ent.SetRenderOrigin then ent:SetRenderOrigin(apos) end
                                if ent.SetRenderAngles then ent:SetRenderAngles(aang) end
                                if ent.InvalidateBoneCache then pcall(ent.InvalidateBoneCache, ent) end
                                if ent.SetupBones then pcall(ent.SetupBones, ent) end
                                drawEnts[#drawEnts + 1] = ent
                                dumpLines[#dumpLines + 1] = string.format("  [OK] %s (%s) bone=%s pos=%s -> apos=%s",
                                    node.path, node.inst, tostring(node.bone), tostring(node.pos), tostring(apos))
                            else
                                dumpLines[#dumpLines + 1] = string.format("  [NO_BONE] %s (%s) bone=%s",
                                    node.path, node.inst, tostring(node.bone))
                            end
                        end
                    end
                end
            else
                dumpLines[#dumpLines + 1] = string.format("  [EL_ONLY] %s (%s) bone=%s", node.path, node.inst, tostring(node.bone))
            end
        end
        for _, sl in ipairs(skipDump) do dumpLines[#dumpLines + 1] = sl end
        local bgStr = {}
        local nbg = baseEnt.GetNumBodyGroups and baseEnt:GetNumBodyGroups() or 0
        for b = 0, math.min(nbg - 1, 24) do
            bgStr[#bgStr + 1] = tostring(baseEnt:GetBodygroup(b) or 0)
        end
        local seqNm = (baseEnt.GetSequence and baseEnt.GetSequenceName) and tostring(baseEnt:GetSequenceName(baseEnt:GetSequence())) or "?"

        lastLiveDump[string.lower(cls)] = {
            mdl = chosenMdl,
            seq = seqNm,
            bgs = bgsBeforeHook .. " -> " .. bgsAfterHook,
            hooks = "el=" .. elHookStatus .. " bg=" .. bgHookStatus,
            activeEls = activeElOrder,
            lines = dumpLines,
        }

        -- Собираем габарит по всем успешно прикреплённым частям (используем только валидные позы!)
        local bmin, bmax
        local function expandPts(ent, isBoneMerged)
            if not IsValid(ent) then return end
            local lo, hi = ent:GetModelBounds()
            if not lo or not hi or (hi - lo):LengthSqr() < 0.04 then return end
            local pos = isBoneMerged and bOrg or ent:GetPos()
            local ang = isBoneMerged and bRot or ent:GetAngles()
            for _, x in ipairs({ lo.x, hi.x }) do
                for _, y in ipairs({ lo.y, hi.y }) do
                    for _, z in ipairs({ lo.z, hi.z }) do
                        local wp = LocalToWorld(Vector(x, y, z), angle_zero, pos, ang)
                        -- Предохранитель от единичного выброса/невидимой кости (>80 ед. от ствола)
                        if (wp - bOrg):LengthSqr() <= 6400 then
                            if not bmin then
                                bmin = Vector(wp.x, wp.y, wp.z)
                                bmax = Vector(wp.x, wp.y, wp.z)
                            else
                                if wp.x < bmin.x then bmin.x = wp.x end; if wp.y < bmin.y then bmin.y = wp.y end; if wp.z < bmin.z then bmin.z = wp.z end
                                if wp.x > bmax.x then bmax.x = wp.x end; if wp.y > bmax.y then bmax.y = wp.y end; if wp.z > bmax.z then bmax.z = wp.z end
                            end
                        end
                    end
                end
            end
        end
        for i, ent in ipairs(drawEnts) do
            local isBM = (i > 1 and EF_BONEMERGE and ent:IsEffectActive(EF_BONEMERGE)) or false
            expandPts(ent, isBM)
        end
        bmin = bmin or Vector(-10, -4, -4)
        bmax = bmax or Vector(10, 4, 4)

        return {
            bmin = bmin,
            bmax = bmax,
            count = #drawEnts,
            draw = function()
                for _, ent in ipairs(drawEnts) do
                    if IsValid(ent) then ent:DrawModel() end
                end
            end,
        }
    end


    -- ═══════════════════════════════════════════════════════════════════════
    -- ЖИВЫЕ 3D-ИКОНКИ MW BASE (mg_base: Viper / MushroomGuy)
    --   • Base = sw.ViewModel (все attachment_vm_*.mdl имеют EF_BONEMERGE под v_*.mdl), фоллбэк WorldModel
    --   • Слоты sw.Customization[i]: при пустом item.atts[i] ставим стоковый grp[1];
    --     магазинный слот реагирует на item.magRemoved / item.magItemId; перки пропускаем
    --   • Наследование полей через MW_ATTS[id].Base + ExcludedAttachments/ExcludedCategories
    --   • Bodygroups (числовые и строковые через FindBodygroupByName) + безопасный вызов Appearance / PostProcess
    --   • Автоопределение вектора дула (muzzleDir) для гарантированного разворота ствола влево
    -- ═══════════════════════════════════════════════════════════════════════
    local function getMwAttTbl(attId)
        if not isstring(attId) or attId == "" or not istable(MW_ATTS) then return nil end
        return MW_ATTS[attId]
    end

    local function getMwField(tbl, key)
        local cur = tbl
        local guard = 0
        while istable(cur) and guard < 8 do
            local v = cur[key]
            if v ~= nil then return v end
            local bn = cur.Base
            if isstring(bn) and bn ~= "" and istable(MW_ATTS) then
                cur = MW_ATTS[bn]
            else
                break
            end
            guard = guard + 1
        end
        return nil
    end

    local function applyMwBodygroups(ent, bgs)
        if not IsValid(ent) or not bgs then return end
        if isstring(bgs) then
            applyBodygroups(ent, bgs)
        elseif istable(bgs) then
            for k, v in pairs(bgs) do
                if isstring(k) then
                    local bid = ent.FindBodygroupByName and ent:FindBodygroupByName(k) or -1
                    if bid and bid >= 0 then
                        local val = tonumber(v) or (v == true and 1 or 0)
                        ent:SetBodygroup(bid, val)
                    end
                elseif istable(v) then
                    local ind = v.ind ~= nil and v.ind or v[1]
                    local bg = v.bg ~= nil and v.bg or v[2]
                    if isstring(ind) and ent.FindBodygroupByName then
                        ind = ent:FindBodygroupByName(ind)
                    end
                    if isnumber(ind) and ind >= 0 and bg ~= nil then
                        ent:SetBodygroup(ind, tonumber(bg) or 0)
                    end
                elseif isnumber(k) and isnumber(v) then
                    ent:SetBodygroup(k, v)
                end
            end
        end
    end

    local function isMwMagSlot(slotCat, firstId, grp)
        local cl = string.lower(tostring(slotCat or ""))
        if cl == "magazines" or cl == "magazine" or string.find(cl, "mag", 1, true) then return true end
        local fl = string.lower(tostring(firstId or ""))
        if string.find(fl, "_mag", 1, true) or string.find(fl, "xmag", 1, true) or string.find(fl, "drum", 1, true) then return true end
        if istable(grp) then
            for k = 2, math.min(#grp, 5) do
                local al = string.lower(tostring(grp[k] or ""))
                if string.find(al, "_mag", 1, true) or string.find(al, "xmag", 1, true) then return true end
            end
        end
        return false
    end

    local function isMwSkipCat(catStr, attId)
        local cl = string.lower(tostring(catStr or ""))
        if cl == "perks" or cl == "perk" or cl == "ammo" then return true end
        local al = string.lower(tostring(attId or ""))
        if string.StartWith(al, "att_perk") then return true end
        if string.find(al, "_perk_", 1, true) then return true end
        return false
    end

    local function setMwIdleSequence(ent, sw)
        if not IsValid(ent) or not ent.LookupSequence or not ent.ResetSequence then return end
        local cands = {}
        local anims = istable(sw) and sw.Animations or nil
        if istable(anims) then
            for _, k in ipairs({ "Idle", "idle", "Draw", "draw", "Inspect", "inspect" }) do
                local an = anims[k]
                if istable(an) and istable(an.Sequences) then
                    for _, s in ipairs(an.Sequences) do
                        if isstring(s) then cands[#cands + 1] = s end
                    end
                elseif istable(an) and isstring(an.Source) then
                    cands[#cands + 1] = an.Source
                end
            end
        end
        for _, nm in ipairs({ "idle", "Idle", "idle_raw", "reference", "ref", "draw" }) do
            cands[#cands + 1] = nm
        end
        for _, nm in ipairs(cands) do
            local seq = ent:LookupSequence(nm)
            if seq and seq >= 0 then
                ent:ResetSequence(seq)
                if ent.SetCycle then ent:SetCycle(0) end
                if ent.SetPlaybackRate then ent:SetPlaybackRate(0) end
                return
            end
        end
        ent:ResetSequence(0)
        if ent.SetCycle then ent:SetCycle(0) end
    end

    local function readMwBgStr(ent)
        local out = {}
        local nb = ent.GetNumBodyGroups and ent:GetNumBodyGroups() or 0
        for b = 0, math.min(nb - 1, 24) do out[#out + 1] = tostring(ent:GetBodygroup(b) or 0) end
        return table.concat(out, "")
    end

    function LI.PrepareMwAssembly(cls, item, baseEnt, basePos, baseAng, fallbackModel)
        local sw = weapons and weapons.Get and weapons.Get(cls) or nil
        if not sw or not IsValid(baseEnt) or not istable(MW_ATTS) or not istable(sw.Customization) then return nil end

        -- В mg_base sw.ViewModel — это пустые руки models/weapons/c_arms.mdl (0 tag_* костей)!
        -- Настоящая ствольная коробка и полный скелет tag_* лежат в sw.WorldModel (w_*.mdl) или sw.VModel.
        local function isUsableMwBase(p)
            if not isstring(p) or p == "" then return false end
            local pl = string.lower(p)
            if string.find(pl, "c_arms", 1, true) or string.find(pl, "c_hands", 1, true) then return false end
            return mdlExists(p)
        end
        local chosenMdl = nil
        if isUsableMwBase(sw.WorldModel) then
            chosenMdl = sw.WorldModel
        elseif isUsableMwBase(sw.VModel) then
            chosenMdl = sw.VModel
        elseif isUsableMwBase(fallbackModel) then
            chosenMdl = fallbackModel
        elseif isUsableMwBase(sw.ViewModel) then
            chosenMdl = sw.ViewModel
        end
        if not chosenMdl then return nil end

        resetPoolEnt(baseEnt)
        if string.lower(baseEnt:GetModel() or "") ~= string.lower(chosenMdl) then
            baseEnt:SetModel(chosenMdl)
        end
        local em = string.lower(baseEnt:GetModel() or "")
        if em == "" or em == "models/error.mdl" then return nil end
        resetPoolEnt(baseEnt)

        baseEnt:SetSkin(tonumber(sw.DefaultSkin) or 0)
        if sw.DefaultBodygroups then applyMwBodygroups(baseEnt, sw.DefaultBodygroups) end
        setMwIdleSequence(baseEnt, sw)

        local bOrg = basePos or Vector(0, 0, 0)
        local bRot = baseAng or Angle(0, 0, 0)
        baseEnt:SetPos(bOrg)
        baseEnt:SetAngles(bRot)
        if baseEnt.SetRenderOrigin then baseEnt:SetRenderOrigin(bOrg) end
        if baseEnt.SetRenderAngles then baseEnt:SetRenderAngles(bRot) end
        if baseEnt.InvalidateBoneCache then pcall(baseEnt.InvalidateBoneCache, baseEnt) end
        if baseEnt.SetupBones then pcall(baseEnt.SetupBones, baseEnt) end

        local itemAtts = (istable(item) and istable(item.atts)) and item.atts or {}
        local magRemoved = (istable(item) and item.magRemoved == true) or false
        local magAttOverride = getMagAttId(item)

        -- Проход 1: выбираем активный обвес в каждом слоте sw.Customization (1..N)
        local slotsChosen = {}
        local excludedIds = {}
        local excludedCats = {}
        local skipDump = {}

        for i, grp in ipairs(sw.Customization) do
            if istable(grp) and #grp >= 1 then
                local defId = isstring(grp[1]) and grp[1] or nil
                local defTbl = defId and getMwAttTbl(defId) or nil
                local catStr = tostring(defTbl and getMwField(defTbl, "Category") or "")
                if catStr == "" and #grp >= 2 then
                    local t2 = getMwAttTbl(grp[2])
                    catStr = tostring(t2 and getMwField(t2, "Category") or "")
                end

                local isMag = isMwMagSlot(catStr, defId, grp)
                local ov = A.GetAtt and A.GetAtt(itemAtts, tostring(i)) or nil
                local inst = nil
                local isCustom = false

                if isMag then
                    if magRemoved then
                        inst = nil
                        isCustom = true
                    elseif magAttOverride and getMwAttTbl(magAttOverride) then
                        inst = magAttOverride
                        isCustom = true
                    elseif ov == false then
                        inst = nil
                        isCustom = true
                    elseif isstring(ov) and ov ~= "" and getMwAttTbl(ov) then
                        inst = ov
                        isCustom = true
                    else
                        inst = defId
                    end
                elseif isMwSkipCat(catStr, defId) then
                    skipDump[#skipDump + 1] = "  [SKIP_CAT] " .. i .. " cat=" .. catStr .. " id=" .. tostring(defId)
                else
                    if ov == false then
                        inst = nil
                        isCustom = true
                    elseif isstring(ov) and ov ~= "" and getMwAttTbl(ov) then
                        inst = ov
                        isCustom = true
                    else
                        inst = defId
                    end
                end

                if inst then
                    local at = getMwAttTbl(inst)
                    if at then
                        local ac = tostring(getMwField(at, "Category") or catStr)
                        slotsChosen[#slotsChosen + 1] = { idx = i, id = inst, tbl = at, cat = ac, isCustom = isCustom }
                        if isCustom then
                            local exA = getMwField(at, "ExcludedAttachments")
                            if istable(exA) then
                                for _, eid in ipairs(exA) do
                                    if isstring(eid) then excludedIds[eid] = true end
                                end
                            end
                            local exC = getMwField(at, "ExcludedCategories")
                            if istable(exC) then
                                for _, ec in ipairs(exC) do
                                    if isstring(ec) then excludedCats[string.lower(ec)] = true end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Проход 2: фильтруем стоковые слоты, которые явно исключены установленными обвесами (напр. глушёный ствол убирает дульник!)
        local activeList = {}
        local activeByCat = {}
        local activeById = {}
        for _, sc in ipairs(slotsChosen) do
            if not sc.isCustom and (excludedIds[sc.id] or excludedCats[string.lower(sc.cat or "")]) then
                skipDump[#skipDump + 1] = "  [EXCLUDED] " .. sc.idx .. " " .. sc.id .. " (" .. tostring(sc.cat) .. ")"
            else
                activeList[#activeList + 1] = sc
                activeById[sc.id] = sc.tbl
                if sc.cat and sc.cat ~= "" then activeByCat[string.lower(sc.cat)] = sc.tbl end
            end
        end

        local bgsBefore = readMwBgStr(baseEnt)
        local fakeWep = setmetatable({
            Customization = sw.Customization or {},
            GetViewModel = function() return baseEnt end,
            GetWorldModel = function() return baseEnt end,
            GetOwner = function() return NULL end,
            GetAttachmentInUseForSlot = function(_, slot)
                for _, sc in ipairs(activeList) do
                    if sc.idx == slot then return sc.tbl end
                end
                return nil
            end,
            GetAllAttachmentsInUse = function()
                local out = {}
                for _, sc in ipairs(activeList) do out[sc.idx] = sc.tbl end
                return out
            end,
            HasAttachment = function(_, id) return activeById[id] ~= nil end,
            HasCategory = function(_, cat) return activeByCat[string.lower(tostring(cat or ""))] ~= nil end,
            LookupBone = function(_, bn) return baseEnt.LookupBone and baseEnt:LookupBone(bn) or -1 end,
            GetBoneCount = function() return baseEnt.GetBoneCount and baseEnt:GetBoneCount() or 0 end,
            FindBodygroupByName = function(_, nm) return baseEnt.FindBodygroupByName and baseEnt:FindBodygroupByName(nm) or -1 end,
            SetBodygroup = function(_, b, v) if baseEnt.SetBodygroup then baseEnt:SetBodygroup(b, v) end end,
            GetBodygroup = function(_, b) return baseEnt.GetBodygroup and baseEnt:GetBodygroup(b) or 0 end,
            SetSkin = function(_, s) if baseEnt.SetSkin then baseEnt:SetSkin(s) end end,
            Clip1 = function() return magRemoved and 0 or 30 end,
            GetMaxClip1 = function() return 30 end,
            GetNWInt = function() return 0 end,
            GetNWBool = function() return false end,
            GetNWFloat = function() return 0 end,
            GetNWString = function() return "" end,
        }, { __index = sw })

        -- Проход 3: создаём модели обвесов, применяем Bodygroups/Appearance/PostProcess
        local drawEnts = { baseEnt }
        local poolIdx = 0
        local dumpLines = {}
        local appCount, appErrs = 0, 0

        for _, sc in ipairs(activeList) do
            local at = sc.tbl
            local mdl = getMwField(at, "Model")
            local skin = getMwField(at, "Skin") or getMwField(at, "ModelSkin")
            local wBgs = getMwField(at, "WeaponBodygroups")
            local aBgs = getMwField(at, "Bodygroups")
            local mat = getMwField(at, "Material") or getMwField(at, "OverrideMaterial")
            local boneNm = getMwField(at, "Bone")
            local bmFlag = getMwField(at, "BoneMerge")

            -- Переключаем бодигрупы на основном стволе (WeaponBodygroups / строковые Bodygroups)
            if wBgs then applyMwBodygroups(baseEnt, wBgs) end

            -- Официальный хук mg_base: att:Appearance(model, category)
            local appFn = getMwField(at, "Appearance")
            if isfunction(appFn) then
                local okA, errA = pcall(appFn, at, baseEnt, sc.cat)
                if okA then appCount = appCount + 1
                else
                    appErrs = appErrs + 1
                    dumpLines[#dumpLines + 1] = string.format("  [APP_ERR] %d %s: %s", sc.idx, sc.id, tostring(errA))
                end
            end

            if isstring(mdl) and mdl ~= "" then
                if not mdlExists(mdl) then
                    dumpLines[#dumpLines + 1] = string.format("  [NO_MDL_FILE] %d (%s) mdl=%s", sc.idx, sc.id, mdl)
                elseif poolIdx < 56 then
                    poolIdx = poolIdx + 1
                    local ent = getPoolEnt(poolIdx, mdl)
                    if IsValid(ent) then
                        if skin ~= nil then ent:SetSkin(tonumber(skin) or 0) end
                        if aBgs then applyMwBodygroups(ent, aBgs) end
                        if isstring(mat) and mat ~= "" then ent:SetMaterial(mat) end
                        local subMats = getMwField(at, "SubMaterials")
                        if istable(subMats) then
                            for si, sm in pairs(subMats) do
                                if isnumber(si) and isstring(sm) then ent:SetSubMaterial(si, sm) end
                            end
                        end
                        local scVal = tonumber(getMwField(at, "Scale")) or 1
                        if math.abs(scVal - 1) > 0.002 then applyRenderScale(ent, scVal) end

                        -- Стандарт mg_base — EF_BONEMERGE + SetParent(baseEnt); фоллбэк на кость если BoneMerge == false
                        if bmFlag == false and isstring(boneNm) and boneNm ~= "" and baseEnt.LookupBone then
                            local bid = baseEnt:LookupBone(boneNm)
                            local bm = (bid and bid >= 0 and baseEnt.GetBoneMatrix) and baseEnt:GetBoneMatrix(bid) or nil
                            if bm then
                                local bp, ba = bm:GetTranslation(), bm:GetAngles()
                                local off = getMwField(at, "Offset")
                                local lp = copyVec(getMwField(at, "Pos") or (istable(off) and off.Pos))
                                local la = copyAng(getMwField(at, "Ang") or (istable(off) and off.Ang))
                                local wp, wa = LocalToWorld(lp, la, bp, ba)
                                ent:SetPos(wp); ent:SetAngles(wa)
                                if ent.SetRenderOrigin then ent:SetRenderOrigin(wp) end
                                if ent.SetRenderAngles then ent:SetRenderAngles(wa) end
                                if ent.InvalidateBoneCache then pcall(ent.InvalidateBoneCache, ent) end
                                if ent.SetupBones then pcall(ent.SetupBones, ent) end
                                drawEnts[#drawEnts + 1] = ent
                                dumpLines[#dumpLines + 1] = string.format("  [BONE] %d (%s) bone=%s -> %s", sc.idx, sc.id, boneNm, mdl)
                            else
                                dumpLines[#dumpLines + 1] = string.format("  [NO_BONE] %d (%s) bone=%s", sc.idx, sc.id, boneNm)
                            end
                        elseif EF_BONEMERGE then
                            if ent.SetRenderOrigin then ent:SetRenderOrigin(nil) end
                            if ent.SetRenderAngles then ent:SetRenderAngles(nil) end
                            ent:SetPos(bOrg); ent:SetAngles(bRot)
                            ent:SetParent(baseEnt)
                            ent:AddEffects(EF_BONEMERGE)
                            if ent.InvalidateBoneCache then pcall(ent.InvalidateBoneCache, ent) end
                            if ent.SetupBones then pcall(ent.SetupBones, ent) end
                            drawEnts[#drawEnts + 1] = ent
                            dumpLines[#dumpLines + 1] = string.format("  [BM] %d (%s) -> %s", sc.idx, sc.id, mdl)
                        end
                    end
                end
            else
                if aBgs then applyMwBodygroups(baseEnt, aBgs) end
                dumpLines[#dumpLines + 1] = string.format("  [BG_ONLY] %d (%s) cat=%s", sc.idx, sc.id, tostring(sc.cat))
            end
        end

        -- Второй мягкий проход PostProcess (многие MW-пушки чистят мушку/целик здесь, когда видят HasCategory("Sights"))
        for _, sc in ipairs(activeList) do
            local ppFn = getMwField(sc.tbl, "PostProcess")
            if isfunction(ppFn) then
                pcall(ppFn, sc.tbl, fakeWep)
            end
        end
        if baseEnt.InvalidateBoneCache then pcall(baseEnt.InvalidateBoneCache, baseEnt) end
        if baseEnt.SetupBones then pcall(baseEnt.SetupBones, baseEnt) end

        for _, sl in ipairs(skipDump) do dumpLines[#dumpLines + 1] = sl end
        local bgsAfter = readMwBgStr(baseEnt)
        local seqNm = (baseEnt.GetSequence and baseEnt.GetSequenceName) and tostring(baseEnt:GetSequenceName(baseEnt:GetSequence())) or "?"

        -- Вычисляем 3D-базис w_*.mdl (у mg_base worldmodels повёрнуты стволом вверх/вниз и боком!)
        -- и поворачиваем baseEnt так, чтобы дуло смотрело СТРОГО в +X (влево для камеры), а верх — в +Z!
        local function boneWorldPos(bn)
            if not baseEnt.LookupBone then return nil end
            local bid = baseEnt:LookupBone(bn)
            if not bid or bid < 0 then return nil end
            if baseEnt.GetBoneMatrix then
                local bm = baseEnt:GetBoneMatrix(bid)
                if bm then return bm:GetTranslation() end
            end
            if baseEnt.GetBonePosition then
                local bp = baseEnt:GetBonePosition(bid)
                if bp then return bp end
            end
            return nil
        end
        local function boneWorldAng(bn)
            if not baseEnt.LookupBone then return nil end
            local bid = baseEnt:LookupBone(bn)
            if not bid or bid < 0 then return nil end
            if baseEnt.GetBoneMatrix then
                local bm = baseEnt:GetBoneMatrix(bid)
                if bm then return bm:GetAngles() end
            end
            if baseEnt.GetBonePosition then
                local _, ba = baseEnt:GetBonePosition(bid)
                if ba then return ba end
            end
            return nil
        end
        local function firstBonePos(list)
            for _, bn in ipairs(list) do
                local p = boneWorldPos(bn)
                if p then return p, bn end
            end
            return nil, nil
        end

        local muzPos, muzBone = firstBonePos({ "tag_silencer", "tag_muzzle", "tag_flash", "muzzle", "tag_barrel_attach", "tag_barrel" })
        -- Исключаем рукоятку/магазин из оси ствола, иначе пистолеты (.50 GS, Renetti) ложатся под 35°!
        local rearPos, rearBone = firstBonePos({ "tag_stock_attach", "tag_stock", "tag_buttstock", "tag_slide", "tag_receiver", "tag_weapon" })
        local topPos, topBone = firstBonePos({ "tag_reflex", "tag_optic", "tag_scope", "tag_holo", "tag_sight", "tag_irons_rear", "tag_rail", "tag_receiver_attach" })
        local botPos, botBone = firstBonePos({ "tag_pistolgrip_attach", "tag_mag_attach", "tag_magazine", "tag_grip_attach", "tag_foregrip", "tag_folding_grip" })
        local wepPos, wepBone = firstBonePos({ "tag_slide", "tag_receiver", "tag_weapon", "tag_origin", "ValveBiped.Bip01_R_Hand" })
        local wepAng = wepBone and boneWorldAng(wepBone) or nil

        local isPistolBone = (rearBone == "tag_slide" or rearBone == "tag_receiver" or (not boneWorldPos("tag_stock_attach") and not boneWorldPos("tag_stock")))
        local fwdVec = nil
        if isPistolBone and wepAng then
            -- Для пистолетов берём точную ось ствола/затвора, и лишь проверяем знак по дулу
            fwdVec = wepAng:Forward()
            if muzPos and wepPos and (muzPos - wepPos):LengthSqr() > 0.5 then
                if fwdVec:Dot((muzPos - wepPos):GetNormalized()) < 0 then fwdVec = -fwdVec end
            end
        elseif muzPos and rearPos and (muzPos - rearPos):LengthSqr() > 4 then
            fwdVec = (muzPos - rearPos):GetNormalized()
        elseif muzPos and wepPos and (muzPos - wepPos):LengthSqr() > 1 then
            fwdVec = (muzPos - wepPos):GetNormalized()
        elseif muzPos and (muzPos - bOrg):LengthSqr() > 1 then
            fwdVec = (muzPos - bOrg):GetNormalized()
        elseif wepAng then
            fwdVec = wepAng:Forward()
        end

        if not fwdVec then
            local lo, hi = baseEnt:GetModelBounds()
            if lo and hi then
                local sz = hi - lo
                if sz.x >= sz.y and sz.x >= sz.z then fwdVec = Vector(1, 0, 0)
                elseif sz.y >= sz.x and sz.y >= sz.z then fwdVec = Vector(0, 1, 0)
                else fwdVec = Vector(0, 0, 1) end
            else
                fwdVec = Vector(1, 0, 0)
            end
        end

        local upVec = nil
        if topPos and (botPos or wepPos) then
            local ref = botPos or wepPos
            local d = topPos - ref
            d = d - fwdVec * d:Dot(fwdVec)
            if d:LengthSqr() > 0.25 then upVec = d:GetNormalized() end
        end
        if not upVec and botPos and (muzPos or wepPos) then
            local ref = muzPos or wepPos
            local d = ref - botPos
            d = d - fwdVec * d:Dot(fwdVec)
            if d:LengthSqr() > 0.25 then upVec = d:GetNormalized() end
        end
        if not upVec and wepAng then
            local d = wepAng:Up()
            d = d - fwdVec * d:Dot(fwdVec)
            if d:LengthSqr() > 0.25 then upVec = d:GetNormalized() end
        end
        if not upVec then
            local d = Vector(0, 0, 1)
            d = d - fwdVec * d:Dot(fwdVec)
            if d:LengthSqr() < 0.04 then d = Vector(1, 0, 0) - fwdVec * fwdVec.x end
            upVec = d:GetNormalized()
        end

        -- Поворачиваем baseEnt (вместе со всеми EF_BONEMERGE частями): fwdVec -> +X (влево), upVec -> +Z (вверх)
        local fAng = fwdVec:Angle()
        local rollRad = math.atan2(upVec:Dot(fAng:Right()), upVec:Dot(fAng:Up()))
        fAng:RotateAroundAxis(fwdVec, math.deg(rollRad))
        local _, alignAng = WorldToLocal(Vector(0, 0, 0), angle_zero, Vector(0, 0, 0), fAng)
        bRot = alignAng

        baseEnt:SetAngles(bRot)
        if baseEnt.SetRenderAngles then baseEnt:SetRenderAngles(bRot) end
        if baseEnt.InvalidateBoneCache then pcall(baseEnt.InvalidateBoneCache, baseEnt) end
        if baseEnt.SetupBones then pcall(baseEnt.SetupBones, baseEnt) end
        for i = 2, #drawEnts do
            local e = drawEnts[i]
            if IsValid(e) then
                if e.InvalidateBoneCache then pcall(e.InvalidateBoneCache, e) end
                if e.SetupBones then pcall(e.SetupBones, e) end
            end
        end

        local muzzleDir = Vector(1, 0, 0)
        lastLiveDump[string.lower(cls)] = {
            mdl = chosenMdl,
            seq = seqNm,
            bgs = bgsBefore .. " -> " .. bgsAfter,
            hooks = string.format("mw app=%d err=%d muzB=%s rearB=%s topB=%s botB=%s ang=%.0f,%.0f,%.0f",
                appCount, appErrs, tostring(muzBone), tostring(rearBone), tostring(topBone), tostring(botBone),
                bRot.p, bRot.y, bRot.r),
            activeEls = {},
            lines = dumpLines,
        }

        -- Габарит по всем прикреплённым частям (используем выровненный bRot!)
        local bmin, bmax
        local function expandPts(ent, isBoneMerged)
            if not IsValid(ent) then return end
            local lo, hi = ent:GetModelBounds()
            if not lo or not hi or (hi - lo):LengthSqr() < 0.04 then return end
            local pos = isBoneMerged and bOrg or ent:GetPos()
            local ang = isBoneMerged and bRot or ent:GetAngles()
            for _, x in ipairs({ lo.x, hi.x }) do
                for _, y in ipairs({ lo.y, hi.y }) do
                    for _, z in ipairs({ lo.z, hi.z }) do
                        local wp = LocalToWorld(Vector(x, y, z), angle_zero, pos, ang)
                        if (wp - bOrg):LengthSqr() <= 6400 then
                            if not bmin then
                                bmin = Vector(wp.x, wp.y, wp.z)
                                bmax = Vector(wp.x, wp.y, wp.z)
                            else
                                if wp.x < bmin.x then bmin.x = wp.x end; if wp.y < bmin.y then bmin.y = wp.y end; if wp.z < bmin.z then bmin.z = wp.z end
                                if wp.x > bmax.x then bmax.x = wp.x end; if wp.y > bmax.y then bmax.y = wp.y end; if wp.z > bmax.z then bmax.z = wp.z end
                            end
                        end
                    end
                end
            end
        end
        for i, ent in ipairs(drawEnts) do
            local isBM = (i > 1 and EF_BONEMERGE and ent:IsEffectActive(EF_BONEMERGE)) or false
            expandPts(ent, isBM)
        end
        bmin = bmin or Vector(-10, -4, -4)
        bmax = bmax or Vector(10, 4, 4)

        return {
            bmin = bmin,
            bmax = bmax,
            muzzleDir = muzzleDir,
            count = #drawEnts,
            draw = function()
                for _, ent in ipairs(drawEnts) do
                    if IsValid(ent) then ent:DrawModel() end
                end
            end,
        }
    end


    concommand.Add("zdf_arc9_probe", function()
        local lp = LocalPlayer()
        local wep = IsValid(lp) and lp:GetActiveWeapon() or nil
        if not IsValid(wep) then print("No active weapon"); return end
        print("===== ZDF ARC9 PROBE =====")
        print("cls=" .. tostring(wep:GetClass()) .. " vm=" .. tostring(wep.ViewModel) .. " hold=" .. tostring(wep.GetHoldType and wep:GetHoldType() or "?"))
        print("MissingParts=" .. tostring(wep.MissingParts) .. " GetMissing=" .. tostring(wep.HasMissingParts and wep:HasMissingParts() or "?") .. " pm=" .. tostring(lp:GetModel()))
        print("VModelCount=" .. tostring(istable(wep.VModel) and #wep.VModel or -1) .. " Elements=" .. tostring(istable(wep.Elements) and table.Count(wep.Elements) or -1))
        local function dumpSl(list, pfx, d)
            if d > 4 or not istable(list) then return end
            for i, sl in ipairs(list) do
                if istable(sl) then
                    local p = pfx and (pfx .. "." .. i) or tostring(i)
                    local cat = istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category or "")
                    print(string.format("  [%s] inst=%s cat=%s req=%s int=%s", p, tostring(sl.Installed), cat, tostring(sl.Required), tostring(sl.Integral)))
                    if istable(sl.SubAttachments) and #sl.SubAttachments > 0 then dumpSl(sl.SubAttachments, p, d + 1) end
                end
            end
        end
        dumpSl(wep.Attachments, nil, 0)
        print("===== END ARC9 PROBE =====")
    end)

    concommand.Add("zdf_mw_icon_probe", function(_, _, args)
        local flt = (args and args[1]) and string.lower(args[1]) or nil
        print("===== ZDF MW ICON PROBE =====")
        if not istable(MW_ATTS) then print("MW_ATTS: NIL"); return end
        local shown = 0
        for _, w in ipairs(weapons.GetList() or {}) do
            local cls = w and w.ClassName or ""
            if string.StartWith(cls, "mg_") and cls ~= "mg_base" then
                if (not flt and (cls == "mg_mike4" or cls == "mg_akilo47" or cls == "mg_mpapa5" or cls == "mg_deagle"))
                    or (flt and (string.find(string.lower(cls), flt, 1, true) or string.find(string.lower(w.PrintName or ""), flt, 1, true))) then
                    shown = shown + 1
                    if shown > 4 then break end
                    local sw = weapons.Get(cls) or {}
                    local pMdl = (isstring(sw.WorldModel) and sw.WorldModel ~= "") and sw.WorldModel or sw.VModel
                    print(string.format("\n[%s] %s | WM=%s | VModel=%s | VM=%s | #Cust=%d",
                        cls, tostring(w.PrintName), tostring(sw.WorldModel), tostring(sw.VModel), tostring(sw.ViewModel),
                        istable(sw.Customization) and #sw.Customization or 0))
                    if isstring(pMdl) and pMdl ~= "" then
                        local tmp = ClientsideModel(pMdl, RENDERGROUP_OTHER)
                        if IsValid(tmp) then
                            local tags = {}
                            local nb = tmp.GetBoneCount and tmp:GetBoneCount() or 0
                            for bi = 0, nb - 1 do
                                local bn = tmp:GetBoneName(bi) or ""
                                if string.find(string.lower(bn), "tag_", 1, true) or string.find(string.lower(bn), "muzzle", 1, true) then
                                    tags[#tags + 1] = bn
                                end
                            end
                            print("  BASE bones=" .. nb .. " tags(" .. #tags .. "): " .. table.concat(tags, ", "))
                            local bgs = tmp.GetBodyGroups and tmp:GetBodyGroups() or {}
                            for _, bg in ipairs(bgs) do
                                local sm = {}
                                for sid, snm in pairs(bg.submodels or {}) do sm[#sm + 1] = tostring(sid) .. ":" .. tostring(snm) end
                                table.sort(sm)
                                print(string.format("  BG[%d] %s: %s", bg.id or -1, tostring(bg.name), table.concat(sm, ", ")))
                            end
                            tmp:Remove()
                        end
                    end
                    for i, grp in ipairs(sw.Customization or {}) do
                        if istable(grp) and #grp >= 1 then
                            local d1 = grp[1]
                            local at = getMwAttTbl(d1)
                            print(string.format("  [%d] def=%s cat=%s mdl=%s base=%s app=%s pp=%s opts=%d",
                                i, tostring(d1),
                                tostring(at and getMwField(at, "Category")),
                                tostring(at and getMwField(at, "Model")),
                                tostring(at and at.Base),
                                tostring(at and isfunction(getMwField(at, "Appearance"))),
                                tostring(at and isfunction(getMwField(at, "PostProcess"))),
                                #grp))
                        end
                    end
                end
            end
        end
        print("===== END MW PROBE (shown=" .. shown .. ") =====")
    end)

    concommand.Add("zdf_live_icon_dump", function(_, _, args)
        local flt = args and args[1] and string.lower(args[1]) or nil
        print("===== ZDF LIVE ICON DUMP =====")
        for cls, info in pairs(lastLiveDump) do
            if not flt or string.find(cls, flt, 1, true) then
                print("[" .. cls .. "] base=" .. tostring(info.mdl) .. " seq=" .. tostring(info.seq) .. " bgs=" .. tostring(info.bgs) .. " " .. tostring(info.hooks) .. " parts=" .. #info.lines)
                for _, l in ipairs(info.lines) do print(l) end
            end
        end
        print("===== END LIVE ICON DUMP =====")
    end)

    concommand.Add("zdf_bg_probe", function(_, _, args)
        local flt = (args and args[1]) and string.lower(args[1]) or nil
        print("===== ZDF BG PROBE =====")
        for _, cls in ipairs({ "arc9_eft_mcx", "arc9_eft_rpd", "arc9_eft_ak12" }) do
            if not flt or string.find(cls, flt, 1, true) then
                local sw = weapons and weapons.Get and weapons.Get(cls)
                local dmp = lastLiveDump[cls]
                print("\n[" .. cls .. "] hasHookEl=" .. tostring(sw and isfunction(sw.Hook_ModifyElements))
                    .. " hasHookBG=" .. tostring(sw and isfunction(sw.Hook_ModifyBodygroups))
                    .. " defBG=" .. tostring(sw and sw.DefaultBodygroups)
                    .. " live=" .. tostring(dmp and (dmp.bgs .. " " .. dmp.hooks) or "nil"))
                if sw and isstring(sw.ViewModel) then
                    local tmp = ClientsideModel(sw.ViewModel, RENDERGROUP_OTHER)
                    if IsValid(tmp) then
                        local bgs = tmp.GetBodyGroups and tmp:GetBodyGroups() or {}
                        for _, bg in ipairs(bgs) do
                            local sm = {}
                            for sid, snm in pairs(bg.submodels or {}) do sm[#sm + 1] = tostring(sid) .. ":" .. tostring(snm) end
                            table.sort(sm)
                            print(string.format("  BG[%d] %s (%d): %s", bg.id or -1, tostring(bg.name), bg.num or 0, table.concat(sm, ", ")))
                        end
                        tmp:Remove()
                    end
                end
                if dmp and dmp.activeEls then
                    print("  activeEls: " .. table.concat(dmp.activeEls, ", "))
                end
                if sw and istable(sw.Attachments) then
                    local function printDefSubs(node, path)
                        if not istable(node) or not istable(node.SubAttachments) or #node.SubAttachments == 0 then return end
                        for j, sn in ipairs(node.SubAttachments) do
                            if istable(sn) then
                                local sp = path .. "." .. j
                                print(string.format("    DEF_SUB [%s] inst=%s", sp, tostring(sn.Installed)))
                                printDefSubs(sn, sp)
                            end
                        end
                    end
                    for i, sl in ipairs(sw.Attachments) do
                        if istable(sl) and isstring(sl.Installed) and sl.Installed ~= "" then
                            printDefSubs(sl, tostring(i))
                            local at = getAttTblSafe(sl.Installed)
                            if at and istable(at.Attachments) and #at.Attachments > 0 then
                                print(string.format("  SUBS of [%d] %s (%d):", i, sl.Installed, #at.Attachments))
                                for j, sub in ipairs(at.Attachments) do
                                    local sat = (istable(sub) and isstring(sub.Installed)) and getAttTblSafe(sub.Installed) or nil
                                    print(string.format("    [%d.%d] cat=%s inst=%s hid=%s mdl=%s",
                                        i, j,
                                        istable(sub.Category) and table.concat(sub.Category, ",") or tostring(sub.Category),
                                        tostring(sub.Installed),
                                        tostring(sub.Hidden),
                                        tostring(sat and sat.Model)))
                                end
                            end
                        end
                    end
                end
            end
        end
        print("===== END BG PROBE =====")
    end)

    -- Диагностика родных функций иконок и реальной структуры ARC9 в текущей сборке GMod
    concommand.Add("zdf_arc9_icon_probe", function(_, _, args)
        print("===== ZDF ARC9 ICON PROBE =====")
        if not ARC9 then print("ARC9 table: NIL"); return end
        local aKeys = {}
        for k, v in pairs(ARC9) do
            local kl = string.lower(tostring(k))
            if type(v) == "function" and (string.find(kl, "icon", 1, true) or string.find(kl, "model", 1, true) or string.find(kl, "att", 1, true) or string.find(kl, "draw", 1, true) or string.find(kl, "render", 1, true) or string.find(kl, "preset", 1, true) or string.find(kl, "bone", 1, true)) then
                aKeys[#aKeys + 1] = tostring(k)
            end
        end
        table.sort(aKeys)
        print("ARC9 funcs (" .. #aKeys .. "): " .. table.concat(aKeys, ", "))

        local ply = LocalPlayer()
        local pr = (E.ClientState and E.ClientState.prof) or E.ClientProfile
        local targetItems = {}
        if IsValid(ply) and pr then
            local function scan(g, gn)
                if not g or not g.items then return end
                for _, it in ipairs(g.items) do
                    local d = E.GetDef and E.GetDef(it.id)
                    if d and d.cat == "weapon" and not d.isGrenade then
                        local cls = E.WeaponClassOf and E.WeaponClassOf(it.id) or d.cls
                        if cls and A.GetWeaponBaseType and A.GetWeaponBaseType(cls) == "arc9" then
                            targetItems[#targetItems + 1] = { gn = gn, it = it, cls = cls, name = d.name }
                        end
                    end
                end
            end
            scan(pr.stash, "stash")
            scan(pr.backpack, "backpack")
            scan(pr.rig, "rig")
        end

        -- Всегда показываем методы arc9_base (иконки, модели, обвесы, бонмердж)
        local baseSw = weapons.GetStored and weapons.GetStored("arc9_base") or weapons.Get("arc9_base")
        if istable(baseSw) then
            local bf = {}
            for k, v in pairs(baseSw) do
                local kl = string.lower(tostring(k))
                if type(v) == "function" and (string.find(kl, "icon", 1, true) or string.find(kl, "draw", 1, true) or string.find(kl, "model", 1, true) or string.find(kl, "setup", 1, true) or string.find(kl, "att", 1, true) or string.find(kl, "spawn", 1, true) or string.find(kl, "bone", 1, true) or string.find(kl, "render", 1, true) or string.find(kl, "kill", 1, true)) then
                    bf[#bf + 1] = tostring(k)
                end
            end
            table.sort(bf)
            print("arc9_base funcs (" .. #bf .. "): " .. table.concat(bf, ", "))
        end
        -- И проверяем наличие родных полей ARC9.Render* / SWEP icon
        print("SWEP.DrawWeaponSelectionIcon=" .. tostring(baseSw and baseSw.DrawWeaponSelectionIcon ~= nil)
            .. " | BuildAttachmentTree=" .. tostring(baseSw and baseSw.BuildAttachmentTree ~= nil)
            .. " | DoDrawModel=" .. tostring(baseSw and baseSw.DoDrawModel ~= nil))

        -- Если в схроне вдруг не нашлось, берём живые классы из weapons.GetList()
        if #targetItems == 0 then
            for _, w in ipairs(weapons.GetList() or {}) do
                local cls = w and w.ClassName or ""
                if string.find(cls, "arc9_eft_mcx", 1, true) or string.find(cls, "arc9_eft_rpd", 1, true) or string.find(cls, "arc9_eft_ak12", 1, true) or string.find(cls, "arc9_eft_vpo209", 1, true) then
                    targetItems[#targetItems + 1] = { gn = "list", it = {}, cls = cls, name = w.PrintName or cls }
                end
            end
        end

        local wantCls = args and args[1] and string.lower(args[1]) or nil
        local shown = 0
        for _, rec in ipairs(targetItems) do
            if not wantCls or string.find(string.lower(rec.cls), wantCls, 1, true) or string.find(string.lower(rec.name or ""), wantCls, 1, true) then
                shown = shown + 1
                if shown > 4 then break end
                local sw = weapons.Get(rec.cls) or {}
                print(string.format("\n--- [%s] %s (%s) ---", rec.gn, tostring(rec.name), rec.cls))
                print("  VM=" .. tostring(sw.ViewModel) .. " | WM=" .. tostring(sw.WorldModel))
                print("  DefaultBG=" .. tostring(sw.DefaultBodygroups) .. " | IconOff=" .. tostring(sw.Icon_Offset) .. " | WMOff=" .. tostring(sw.WorldModelOffset ~= nil))
                print("  item.atts=" .. util.TableToJSON(rec.it.atts or {}))
                print("  magRemoved=" .. tostring(rec.it.magRemoved) .. " | magItemId=" .. tostring(rec.it.magItemId))
                local nSlots = istable(sw.Attachments) and #sw.Attachments or 0
                print("  #sw.Attachments=" .. nSlots)
                for i = 1, math.min(nSlots, 12) do
                    local sl = sw.Attachments[i]
                    if istable(sl) then
                        local inst = (A.GetAtt and A.GetAtt(rec.it.atts or {}, tostring(i)))
                        if inst == nil or inst == "" then inst = sl.Installed end
                        local at = (isstring(inst) and ARC9.Attachments and ARC9.Attachments[inst]) or nil
                        print(string.format("    [%d] cat=%s bone=%s pos=%s ang=%s sc=%s inst=%s | mdl=%s bm=%s mOff=%s mAng=%s",
                            i,
                            istable(sl.Category) and table.concat(sl.Category, ",") or tostring(sl.Category),
                            tostring(sl.Bone),
                            tostring(sl.Pos),
                            tostring(sl.Ang),
                            tostring(sl.Scale),
                            tostring(inst),
                            tostring(at and at.Model),
                            tostring((at and at.BoneMerge) or sl.BoneMerge),
                            tostring(at and at.ModelOffset),
                            tostring(at and at.ModelAngleOffset)
                        ))
                    end
                end
            end
        end
        print("===== END PROBE (found arc9 items=" .. #targetItems .. ") =====")
    end)

    -- Список спрайтов Tarkov Inventory (для «засекреченных» предметов и штриховки обыска)
concommand.Add("zdf_ti_assets", function(_, _, args)
    local full = (args and args[1] == "all") and true or false
    local function dump(dir)
        local files, dirs = file.Find(dir .. "*", "GAME")
        files, dirs = files or {}, dirs or {}
        print("[ZDF] " .. dir .. ": файлов " .. #files .. ", папок " .. #dirs)
        for _, d in ipairs(dirs) do print("   [" .. d .. "]/") end
        local shown = 0
        for _, f in ipairs(files) do
            local fl = string.lower(f)
            local rel = full or fl:find("pat", 1, true) or fl:find("unk", 1, true)
                or fl:find("secr", 1, true) or fl:find("strip", 1, true)
                or fl:find("quest", 1, true) or fl:find("closed", 1, true)
            if rel and (full or shown < 24) then
                print("   " .. f)
                shown = shown + 1
            end
        end
        if not full and #files > shown then
            print("   ... ещё " .. (#files - shown) .. " шт. (полностью: zdf_ti_assets all)")
        end
    end
    dump("materials/tarkov_inventory/")
    dump("materials/tarkov_inventory/inspect/")
end)

-- Диагностика магазинов MW: класс, ClipSize, все магазины из Customization с их ёмкостью
concommand.Add("zdf_mw_mag_dump", function()
    local ply = LocalPlayer()
    local wep = IsValid(ply) and ply:GetActiveWeapon() or NULL
    if not IsValid(wep) then print("[ZDF] Возьмите оружие MW в руки и повторите.") return end
    local cls = wep:GetClass()
    local sw = (weapons.GetStored and weapons.GetStored(cls)) or (weapons.Get and weapons.Get(cls)) or {}
    local btype = "?"
    if A and A.GetWeaponBaseType then local ok, bt = pcall(A.GetWeaponBaseType, cls); if ok then btype = tostring(bt) end end
    local primClip = istable(sw.Primary) and sw.Primary.ClipSize or nil
    print(string.format("[ZDF] %s | base=%s | WEP.ClipSize=%s | Primary.ClipSize=%s | MW_ATTS=%s",
        cls, btype, tostring(sw.ClipSize), tostring(primClip), tostring(istable(MW_ATTS))))
    local stockCap, stockAtt = nil, nil
    if E.MwDefaultMagCap then stockCap, stockAtt = E.MwDefaultMagCap(sw) end
    print(string.format("[ZDF] стоковый магазин: %s (ёмкость %s)", tostring(stockAtt or "?"), tostring(stockCap or "не определена")))
    if istable(sw.Customization) then
        for gi, grp in ipairs(sw.Customization) do
            if istable(grp) then
                local gn = tostring(grp.Name or grp.Category or ("group" .. gi))
                local parts = {}
                for k = 1, #grp do
                    local ac = grp[k]
                    if isstring(ac) then
                        local cap = (E.MwAttMagCap and E.MwAttMagCap(istable(MW_ATTS) and MW_ATTS[ac] or nil, ac)) or nil
                        parts[#parts + 1] = ac .. (cap and ("=" .. cap) or "")
                    end
                end
                if #parts > 0 then print(string.format("[ZDF]  grp%d '%s': %s", gi, gn, table.concat(parts, ", "))) end
            end
        end
    end
end)

concommand.Add("zdf_mag_debug", function()
        local lp = LocalPlayer()
        local w = IsValid(lp) and lp:GetActiveWeapon() or nil
        print("===== ZDF MAG DEBUG =====")
        if IsValid(w) then
            print("ACTIVE WEP:", w:GetClass(), "NW2 ZDF_MagAttId=", tostring(w:GetNW2String("ZDF_MagAttId", "")), "ZDF_MagCap=", tostring(w:GetNW2Int("ZDF_MagCap", 0)), "clip=", w:Clip1(), "max=", w:GetMaxClip1())
        end
        local prof = E.GetLocalProfile and E.GetLocalProfile() or (E.ClientProfile or nil)
        if prof and prof.equip then
            for _, sn in ipairs({ "primary1", "primary2", "pistol" }) do
                local it = prof.equip[sn]
                if it then
                    local md = it.magItemId and E.GetDef and E.GetDef(it.magItemId) or nil
                    local cls = E.WeaponClassOf and E.WeaponClassOf(it.id) or "?"
                    print(string.format("  [%s] wep=%s magItemId=%s magRemoved=%s magCap=%s | magDef.magAttId=%s magDef.model=%s",
                        sn, tostring(cls), tostring(it.magItemId), tostring(it.magRemoved), tostring(it.magCap),
                        tostring(md and md.magAttId), tostring(md and md.model)))
                    local dump = lastLiveDump[string.lower(tostring(cls))]
                    if dump then
                        print("    liveDump mdl=" .. tostring(dump.mdl) .. " seq=" .. tostring(dump.seq) .. " bgs=" .. tostring(dump.bgs))
                    end
                end
            end
        end
        print("===== END MAG DEBUG =====")
    end)
end
