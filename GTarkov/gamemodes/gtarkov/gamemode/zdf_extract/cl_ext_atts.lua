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

    local previewH = 220
    local wepMat = E.GetIconMaterial and E.GetIconMaterial(wdef) or nil
    if wdef.model and wdef.model ~= "" and (not file or not file.Exists or file.Exists(wdef.model, "GAME")) then
        local mp = vgui.Create("DModelPanel", leftPnl)
        mp:SetPos(8, 68); mp:SetSize(leftW - 16, previewH)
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
        im:SetPos(14, 78); im:SetSize(leftW - 28, previewH - 20)
        im:SetMaterial(wepMat)
        if im.SetKeepAspect then im:SetKeepAspect(true) end
    end

    local infoY = 68 + previewH + 14
    local infoPnl = vgui.Create("DPanel", leftPnl)
    infoPnl:SetPos(12, infoY); infoPnl:SetSize(leftW - 24, bh - infoY - 62)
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
        local empty = vgui.Create("DPanel", attScroll)
        empty:Dock(TOP); empty:SetTall(110)
        empty.Paint = function(_, w, h)
            draw.RoundedBox(4, 0, 0, w, h, C.card)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("Нет подходящих обвесов в инвентаре" .. (E.ClientState.inBunker and " и схроне." or "."), "ZDF_Ext_Small", w / 2, h / 2 - 12, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("Купите модуль у торговца («Обвесы») или найдите в рейде.", "ZDF_Ext_Tiny", w / 2, h / 2 + 12, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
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
end

local function clSnapshotArcTree(slotList)
    local out = {}
    if not istable(slotList) then return out end
    for i, sl in ipairs(slotList) do
        if istable(sl) then
            out[i] = {
                Installed = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil,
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

local function applyAttsOnClient(wep, btype, itemAtts, attHash)
    if not IsValid(wep) then return end
    local wantMagAtt = (wep.GetNW2String and wep:GetNW2String("ZDF_MagAttId", "")) or ""
    if btype == "arc9" and istable(wep.Attachments) then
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
                        local defNode = istable(defList) and defList[i] or nil
                        local path = prefix and (prefix .. "." .. i) or tostring(i)
                        local isHidden = sl.Hidden and true or false
                        local isSkipped = clIsSkippedArcSlot(sl)
                        local target = nil
                        if isHidden then
                            target = (defNode and defNode.Installed) or ((isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil)
                        elseif isSkipped then
                            -- Если вставлен реальный расширенный/барабанный магазин из инвентаря — ставим его;
                            -- иначе сбрасываем магазины/камуфляж/чармы/стикеры на ЗАВОДСКОЙ стандарт (убираем 60-ки и моды из песочницы!)
                            if wantMagAtt ~= "" and E.SlotAcceptsMagAtt and E.SlotAcceptsMagAtt(sl, wantMagAtt) then
                                target = wantMagAtt
                            elseif defNode ~= nil then
                                target = defNode.Installed
                            else
                                target = (isstring(sl.Installed) and sl.Installed ~= "") and sl.Installed or nil
                            end
                        else
                            local want = A.GetAtt(itemAtts, path)
                            local defAtt = defNode and defNode.Installed or nil
                            if want == false then
                                target = sl.Integral and defAtt or nil
                            elseif isstring(want) and want ~= "" and ARC9 and ARC9.Attachments and ARC9.Attachments[want] then
                                target = want
                            else
                                target = defAtt
                            end
                        end
                        local node = { Installed = target, SubAttachments = {} }
                        if target and depth < 3 then
                            local attTbl = ARC9 and ARC9.Attachments and ARC9.Attachments[target] or nil
                            if attTbl and istable(attTbl.Attachments) and #attTbl.Attachments > 0 then
                                local subDef = (defNode and defNode.Installed == target and istable(defNode.SubAttachments)) and defNode.SubAttachments or nil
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
