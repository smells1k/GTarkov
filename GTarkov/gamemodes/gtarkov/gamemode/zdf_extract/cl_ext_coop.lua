-- ═══════════════════════════════════════════════════════════════════════════
--  КООП-ЛОББИ (HUB-V5.9.19): список игроков в бункере, готовность, старт группы
-- ═══════════════════════════════════════════════════════════════════════════
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local C = E.Coop or {}
E.Coop = C

C.Players = {}
C.CountdownEnd = 0
C.InBunker = false
C.LobbyOn = false

local FONT_T  = "ZDFTI.Small"
local FONT_H  = "ZDFTI.Big"
local FONT_I  = "ZDFTI.Item"

-- В GMod НЕТ surface.IsValidFont (из-за этого падало лобби и баннер наблюдателя).
-- Держим свой реестр созданных шрифтов.
local madeFonts = {}
local FONT_DEFS = {
    { "ZDF_CoopSmall", 14, 500 },
    { "ZDF_CoopBig",   18, 700 },
    { "ZDF_CoopItem",  16, 600 },
}

local function ensureFonts()
    for _, d in ipairs(FONT_DEFS) do
        local name = d[1]
        if not madeFonts[name] then
            surface.CreateFont(name, {
                font = "Roboto", size = d[2], weight = d[3],
                antialias = true, extended = true, -- extended: иначе кириллица квадратами
            })
            madeFonts[name] = true
        end
    end
end
ensureFonts()

local function font(which)
    if madeFonts[which] then return which end
    if madeFonts[FONT_I] then return FONT_I end
    return "DermaDefault"
end

net.Receive("ZDF_Ext_LobbyState", function()
    local n = net.ReadUInt(8)
    local list = {}
    for _ = 1, n do
        list[#list + 1] = {
            name = net.ReadString(),
            ready = net.ReadBool(),
            leader = net.ReadBool(),
            level = net.ReadUInt(16),
            kit = net.ReadString(),
            sid = net.ReadString(),
        }
    end
    C.CountdownEnd = RealTime() + net.ReadFloat()
    C.InBunker = net.ReadBool()
    C.Players = list
end)

concommand.Add("zdf_coop_ready", function()
    net.Start("ZDF_Ext_LobbyReady")
    net.SendToServer()
end)

concommand.Add("zdf_coop_start", function()
    net.Start("ZDF_Ext_LobbyStart")
    net.SendToServer()
end)

-- Клики по панели лобби
local btnReady, btnStart = nil, nil

-- Чужой сет: сервер прислал снимок профиля — открываем НАСТОЯЩИЙ инвентарь
-- в режиме просмотра (E.ViewProf), всё редактирование в нём заблокировано.
net.Receive("ZDF_Ext_CoopKit", function()
    local nick = net.ReadString()
    local level = net.ReadUInt(16)
    local function readItem()
        if not net.ReadBool() then return nil end
        return {
            id = net.ReadString(),
            uid = net.ReadString(),
            amt = net.ReadUInt(16),
            clipAmmo = net.ReadUInt(16),
            magRemoved = net.ReadBool(),
        }
    end
    local snap = { nick = nick, level = level, equip = {}, _viewOnly = true }
    local nSlots = net.ReadUInt(8)
    for _ = 1, nSlots do
        local slotId = net.ReadString()
        snap.equip[slotId] = readItem()
    end
    local nC = net.ReadUInt(8)
    for _ = 1, nC do
        local key = net.ReadString()
        local cw, ch = net.ReadUInt(8), net.ReadUInt(8)
        local n = net.ReadUInt(16)
        local items = {}
        for k = 1, n do
            local it = readItem()
            if it then items[k] = it end
        end
        snap[key] = { w = cw, h = ch, items = items }
    end

    local anySlot = false
    for _, it in pairs(snap.equip) do if it then anySlot = true break end end
    if not anySlot then
        chat.AddText(Color(214, 196, 140), "[GTarkov] ", Color(230, 228, 220),
            "У " .. tostring(nick) .. " пустая экипировка.")
        return
    end

    E.ViewProf = snap
    E.ViewProfNick = nick
    -- если у игрока уже открыт его инвентарь — сначала закрываем, иначе OpenInventory
    -- просто закроет экран (и покажется, что открылся «свой» инвентарь)
    local wasOpen = IsValid(E._TarkovScreen) and E._TarkovScreen
    if wasOpen and wasOpen.CloseScreen then
        wasOpen:CloseScreen()
        timer.Simple(0.1, function()
            if E.OpenInventory and E.ViewProf then E.OpenInventory("gear", true) end
        end)
        return
    end
    if E.OpenInventory then
        E.OpenInventory("gear", true)
    else
        chat.AddText(Color(214, 196, 140), "[GTarkov] ", Color(230, 228, 220),
            "Экран инвентаря ещё не загружен, попробуй ещё раз.")
    end
    if not E._CoopKitWatcher then
        E._CoopKitWatcher = true
        hook.Add("Think", "ZDF_CoopKitCloseWatch", function()
            if not E.ViewProf then return end
            local open = IsValid(E._TarkovScreen) or (E.IsAnyUIOpen and E.IsAnyUIOpen())
            if open then return end
            E.ViewProf = nil
            E.ViewProfNick = nil
        end)
    end
end)

-- Клики: строка в панели «НА СЕРВЕРЕ» = посмотреть сет этого игрока, X = закрыть.
local kitClickHeld = false
local ROW_RECTS = nil

local function inRect(x, y, r)
    return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

hook.Add("Think", "ZDF_CoopKitClick", function()
    local down = input.IsMouseDown(MOUSE_LEFT)
    if not down then kitClickHeld = false return end
    if kitClickHeld then return end
    kitClickHeld = true
    if not (vgui.CursorVisible() or gui.IsGameUIVisible()) then return end
    local x, y = gui.MousePos()
    if E.ViewProf then return end   -- открыт чужой инвентарь: строки не дёргаем
    if not C.LobbyOn or not ROW_RECTS then return end
    local mySid = LocalPlayer():SteamID64()
    for _, rr in ipairs(ROW_RECTS) do
        if inRect(x, y, rr) and rr.sid and rr.sid ~= "" then
            if rr.sid == mySid then
                -- Свой ник: обычный инвентарь, всё двигается/используется как всегда
                if E.ViewProf then E.ViewProf = nil; E.ViewProfNick = nil end
                if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("gear") end
                return
            end
            net.Start("ZDF_Ext_CoopKitReq")
                net.WriteString(rr.sid)
            net.SendToServer()
            return
        end
    end
end)

-- Кнопок в панели нет: это чистая сводка «кто на сервере и с чем».
-- Готовность подтверждается на экране выбора карты, старт — «ВЫСАДКА» у лидера.

-- F7/F8 больше не нужны: в панели есть кнопки мышью. Хочешь хоткеи — zdf_coop_keys 1
hook.Add("PlayerButtonDown", "ZDF_CoopLobbyKeys", function(ply, btn)
    if ply ~= LocalPlayer() then return end
    if not C.LobbyOn then return end
    local cv = GetConVar("zdf_coop_keys")
    if not (cv and cv:GetBool()) then return end
    if btn == KEY_F7 then
        concommand.Run(ply, "zdf_coop_ready")
    elseif btn == KEY_F8 then
        concommand.Run(ply, "zdf_coop_start")
    end
end)

hook.Add("HUDPaint", "ZDF_CoopLobbyHUD", function()
    local st = E.ClientState
    local inBunker = (st and st.inBunker) or false
    C.LobbyOn = inBunker and (#C.Players > 0)
    ROW_RECTS = nil
    if not C.LobbyOn then return end
    -- На экране выбора карты список группы уже нарисован в брифинге — не дублируем.
    if E._HubView == "maps" then return end
    ROW_RECTS = {}

    local x, y = 24, 250
    local w = 380
    local pad = 10
    local rowH = 34
    local h = 44 + #C.Players * rowH + 24

    surface.SetDrawColor(12, 14, 13, 232)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(150, 126, 74, 220)
    surface.DrawOutlinedRect(x, y, w, h, 1)
    surface.SetDrawColor(190, 158, 92, 235)
    surface.DrawRect(x, y, 4, h)

    local fH, fI, fS = font("ZDF_CoopBig"), font("ZDF_CoopItem"), font("ZDF_CoopSmall")
    draw.SimpleText("НА СЕРВЕРЕ: " .. #C.Players, fH, x + pad, y + 16, Color(238, 222, 176),
        TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local ry = y + 38
    local mx, my = gui.MousePos()
    for _, p in ipairs(C.Players) do
        -- строка кликабельна: посмотреть сет этого игрока
        ROW_RECTS[#ROW_RECTS + 1] = { x = x, y = ry, w = w, h = rowH, sid = p.sid }
        if mx >= x and mx <= x + w and my >= ry and my <= ry + rowH then
            surface.SetDrawColor(58, 62, 50, 90)
            surface.DrawRect(x + 4, ry, w - 8, rowH)
        end
        local nm = p.name or "?"
        local col = p.leader and Color(246, 226, 172) or Color(228, 230, 222)
        draw.SimpleText(nm, fI, x + pad, ry + 9, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if p.leader then
            draw.SimpleText("(лидер)", fS, x + pad, ry + 23, Color(196, 168, 104),
                TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        draw.SimpleText("ур." .. tostring(p.level or 1), fS, x + w - pad, ry + 9,
            Color(152, 158, 150), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        local kit = tostring(p.kit or "")
        if kit ~= "" then
            surface.SetFont(fS)
            while kit ~= "" and surface.GetTextSize(kit) > (w - pad * 2) do
                kit = string.sub(kit, 1, #kit - 2)
            end
            if kit ~= tostring(p.kit or "") then kit = kit .. "…" end
            draw.SimpleText(kit, fS, x + pad + (p.leader and 48 or 0), ry + 23,
                Color(146, 152, 142), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        ry = ry + rowH
    end

    local cd = C.CountdownEnd - RealTime()
    if cd > 0 then
        draw.SimpleText(string.format("ВЫСАДКА ЧЕРЕЗ %.0f", math.ceil(cd)), fH, x + w / 2, y + h - 12,
            Color(248, 208, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        draw.SimpleText("ЛКМ по игроку — его сет · старт: «ВЫСАДКА» у лидера", fS, x + w / 2, y + h - 12,
            Color(134, 140, 132), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
--  HUD КОМАНДЫ: HP товарищей + помощь по H
-- ═══════════════════════════════════════════════════════════════════════════
concommand.Add("zdf_coop_heal", function()
    net.Start("ZDF_Ext_HelpMate")
    net.SendToServer()
end)

hook.Add("PlayerButtonDown", "ZDF_CoopHealKey", function(ply, btn)
    if ply ~= LocalPlayer() then return end
    if btn ~= KEY_H then return end
    local st = E.ClientState
    if not st or st.inBunker then return end
    concommand.Run(ply, "zdf_coop_heal")
end)

local COND_TXT = {
    ok       = { "НОРМА",             Color(150, 214, 150) },
    hp       = { "РАНЕН",             Color(236, 186, 92)  },
    bleed_l  = { "КРОВОТЕЧЕНИЕ",      Color(232, 120, 92)  },
    bleed_h  = { "СИЛЬНОЕ КРОВОТЕЧЕНИЕ", Color(238, 72, 66) },
    fracture = { "ПЕРЕЛОМ",           Color(226, 176, 84)  },
    dead     = { "МЁРТВ",             Color(150, 150, 150) },
}

hook.Add("HUDPaint", "ZDF_CoopMateHUD", function()
    local st = E.ClientState
    if not st or st.inBunker then return end
    local me = LocalPlayer()
    local mates = {}
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p ~= me then mates[#mates + 1] = p end
    end
    if #mates == 0 then return end

    local w = 250
    local x = ScrW() - w - 24
    local y = 190
    local rowH = 40
    local h = 28 + #mates * rowH + 26
    surface.SetDrawColor(12, 14, 13, 225)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(120, 132, 118, 200)
    surface.DrawOutlinedRect(x, y, w, h, 1)

    local fH, fS = font("ZDF_CoopItem"), font("ZDF_CoopSmall")
    draw.SimpleText("КОМАНДА", fS, x + 10, y + 14, Color(206, 212, 198), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("H — помочь", fS, x + w - 10, y + 14, Color(150, 156, 146), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

    local ry = y + 28
    for _, p in ipairs(mates) do
        local hp = p:GetNWInt("ZDF_HP", 0)
        local mx = math.max(1, p:GetNWInt("ZDF_MaxHP", 100))
        local cond = p:GetNWString("ZDF_Cond", "ok")
        local info = COND_TXT[cond] or COND_TXT.ok
        local frac = math.Clamp(hp / mx, 0, 1)
        local barCol = frac > 0.6 and Color(120, 200, 120) or (frac > 0.3 and Color(232, 186, 72) or Color(232, 84, 72))

        draw.SimpleText(p:Nick(), fH, x + 10, ry + 6, Color(232, 238, 226), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(info[1], fS, x + w - 10, ry + 6, info[2], TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(24, 26, 24, 240)
        surface.DrawRect(x + 10, ry + 20, w - 20, 8)
        surface.SetDrawColor(barCol)
        surface.DrawRect(x + 10, ry + 20, math.floor((w - 20) * frac), 8)
        draw.SimpleText(hp .. " / " .. mx, fS, x + w - 10, ry + 32, Color(176, 182, 170), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        ry = ry + rowH
    end

    local distHint = "подойди к товарищу ближе"
    for _, p in ipairs(mates) do
        local d = LocalPlayer():GetPos():Distance(p:GetPos())
        if d <= 160 then distHint = "можно помочь (" .. math.floor(d) .. ")" break end
    end
    draw.SimpleText(distHint, fS, x + w / 2, y + h - 10, Color(140, 146, 136), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

-- ═══════════════════════════════════════════════════════════════════════════
--  НАБЛЮДЕНИЕ ПОСЛЕ СМЕРТИ (вместо мгновенного меню)
-- ═══════════════════════════════════════════════════════════════════════════
concommand.Add("zdf_spectate_next", function()
    net.Start("ZDF_Ext_SpectateNext")
    net.SendToServer()
end)

hook.Add("PlayerBindPress", "ZDF_CoopSpectateClick", function(ply, bind, pressed)
    if not pressed or ply ~= LocalPlayer() then return end
    if ply:Alive() then return end
    local st = E.ClientState
    if not st or st.inBunker then return end
    if bind == "+attack" or bind == "+attack2" then
        concommand.Run(ply, "zdf_spectate_next")
        return true
    end
end)

hook.Add("HUDPaint", "ZDF_CoopSpectateBanner", function()
    local me = LocalPlayer()
    if not IsValid(me) or me:Alive() then return end
    local st = E.ClientState
    if not st or st.inBunker then return end
    local tgt = me:GetObserverTarget()
    local tname = (IsValid(tgt) and tgt:IsPlayer()) and tgt:Nick() or "товарищ"
    local w, h = 460, 62
    local x, y = ScrW() / 2 - w / 2, 90
    surface.SetDrawColor(14, 12, 12, 232)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(190, 74, 66, 235)
    surface.DrawOutlinedRect(x, y, w, h, 1)
    surface.SetDrawColor(214, 78, 68, 245)
    surface.DrawRect(x, y, w, 3)
    local fH, fS = font("ZDF_CoopBig"), font("ZDF_CoopSmall")
    draw.SimpleText("ВЫ ПОГИБЛИ — НАБЛЮДЕНИЕ", fH, x + w / 2, y + 20, Color(240, 190, 180), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText("Смотрю за: " .. tname .. "   ·   ЛКМ / ПКМ — сменить товарища", fS,
        x + w / 2, y + 44, Color(206, 196, 188), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)
