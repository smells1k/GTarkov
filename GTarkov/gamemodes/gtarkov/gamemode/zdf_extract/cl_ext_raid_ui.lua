if SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

local raidFrame
local resultFrame
local cachedBunkerMap = "gm_construct"
local cachedMaps = {}
local thumbCache = {}

local function playUI(key)
    if E.PlayUISound then
        E.PlayUISound(key)
    elseif key == "ui_click" then
        surface.PlaySound("UI/buttonclick.wav")
    end
end

-- Аутентичная палитра Escape From Tarkov (угольно-оливковый графит, стальные рамки, кремово-золотой акцент)
local C = {
    bg      = Color(12, 14, 12, 252),
    header  = Color(18, 20, 17, 255),
    panel   = Color(20, 23, 19, 255),
    card    = Color(25, 29, 24, 255),
    cardHov = Color(36, 41, 33, 255),
    cardSel = Color(44, 42, 30, 255),
    input   = Color(13, 15, 13, 255),
    line    = Color(66, 72, 60, 225),
    lineDk  = Color(42, 46, 38, 210),
    lineLit = Color(200, 174, 120, 240),
    gold    = Color(200, 174, 120),
    goldHi  = Color(232, 208, 154),
    goldDk  = Color(62, 54, 34),
    goldHv  = Color(88, 76, 46),
    green   = Color(118, 196, 132),
    greenDk = Color(36, 68, 42),
    greenHv = Color(48, 92, 56),
    amber   = Color(224, 176, 86),
    amberDk = Color(76, 56, 24),
    amberHv = Color(104, 78, 32),
    red     = Color(214, 82, 74),
    redDk   = Color(82, 28, 26),
    redHv   = Color(116, 38, 34),
    blue    = Color(136, 182, 214),
    pale    = Color(232, 228, 216),
    muted   = Color(156, 156, 144),
    dim     = Color(98, 100, 90),
}

local PREFIX_META = {
    gm  = { id = "gm",  label = "GM",  col = Color(142, 192, 224) },
    rp  = { id = "rp",  label = "RP",  col = Color(156, 204, 126) },
    cs  = { id = "cs",  label = "CS",  col = Color(216, 178, 102) },
    de  = { id = "de",  label = "DE",  col = Color(216, 152, 92)  },
    ttt = { id = "ttt", label = "TTT", col = Color(208, 138, 178) },
    zm  = { id = "zm",  label = "ZM",  col = Color(214, 96, 86)   },
    zs  = { id = "zm",  label = "ZS",  col = Color(214, 96, 86)   },
}

local function getMapMeta(mapName)
    local lower = string.lower(mapName or "")
    local pref = string.match(lower, "^([a-z0-9]+)_") or ""
    if PREFIX_META[pref] then return PREFIX_META[pref] end
    return { id = "other", label = pref ~= "" and string.upper(string.sub(pref, 1, 4)) or "MAP", col = Color(166, 168, 154) }
end

local function getMapThumb(mapName)
    local key = string.lower(mapName or "")
    if thumbCache[key] ~= nil then return thumbCache[key] or nil end
    for _, path in ipairs({ "maps/thumb/" .. key .. ".png", "maps/" .. key .. ".png" }) do
        if file.Exists(path, "GAME") then
            local mat = Material(path, "noclamp smooth")
            if mat and not mat:IsError() then
                thumbCache[key] = mat
                return mat
            end
        end
    end
    thumbCache[key] = false
    return nil
end

local function fmtDuration(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local m = math.floor(sec / 60)
    local s = sec % 60
    return string.format("%02d:%02d", m, s)
end

local function fmtSignedMoney(val)
    val = math.floor(tonumber(val) or 0)
    local fmt = E.FormatMoney and E.FormatMoney(math.abs(val)) or ("$" .. math.abs(val))
    if val > 0 then return "+" .. fmt end
    if val < 0 then return "-" .. fmt end
    return fmt
end

local function fitText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local chars = utf8 and utf8.len and utf8.len(txt) or #txt
    if chars and utf8 and utf8.sub then
        while chars > 1 do
            chars = chars - 1
            local s = utf8.sub(txt, 1, chars) .. "…"
            if surface.GetTextSize(s) <= maxW then return s end
        end
    else
        while #txt > 2 do
            txt = string.sub(txt, 1, #txt - 1)
            if surface.GetTextSize(txt .. "…") <= maxW then return txt .. "…" end
        end
    end
    return "…"
end

-- Фирменные тактические угловые скобки EFT
local function drawBrackets(x, y, w, h, len, col)
    len = math.min(len or 8, math.floor(math.min(w, h) * 0.4))
    surface.SetDrawColor(col or C.gold)
    surface.DrawRect(x, y, len, 1)
    surface.DrawRect(x, y, 1, len)
    surface.DrawRect(x + w - len, y, len, 1)
    surface.DrawRect(x + w - 1, y, 1, len)
    surface.DrawRect(x, y + h - 1, len, 1)
    surface.DrawRect(x, y + h - len, 1, len)
    surface.DrawRect(x + w - len, y + h - 1, len, 1)
    surface.DrawRect(x + w - 1, y + h - len, 1, len)
end

local function styleScroll(sc)
    local vbar = sc:GetVBar()
    if not IsValid(vbar) then return end
    vbar:SetWide(6)
    vbar:SetHideButtons(true)
    vbar.Paint = function(_, w, h)
        surface.SetDrawColor(14, 16, 14, 210)
        surface.DrawRect(0, 0, w, h)
    end
    vbar.btnGrip.Paint = function(s, w, h)
        surface.SetDrawColor(s:IsHovered() and C.gold or Color(86, 88, 76, 210))
        surface.DrawRect(1, 0, w - 2, h)
    end
end

local function makeBtn(parent, txt, style, fn, font)
    local b = vgui.Create("DButton", parent)
    b:SetText("")
    b._label = txt
    b._style = style or "dark"
    b._font = font or "ZDF_Ext_Small"
    b._wasHov = false
    b.Paint = function(s, w, h)
        local dis = not s:IsEnabled()
        local hov = s:IsHovered() and not dis
        if hov and not s._wasHov then
            s._wasHov = true
            playUI("ui_hover")
        elseif not hov then
            s._wasHov = false
        end
        local bg, bd, tc, brCol
        if dis then
            bg, bd, tc = Color(22, 24, 21, 210), Color(48, 52, 44, 170), C.dim
        elseif s._style == "green" then
            bg, bd, tc, brCol = hov and C.greenHv or C.greenDk, C.green, C.pale, C.green
        elseif s._style == "gold" then
            bg, bd, tc, brCol = hov and C.goldHv or C.goldDk, C.gold, C.goldHi, C.goldHi
        elseif s._style == "amber" then
            bg, bd, tc, brCol = hov and C.amberHv or C.amberDk, C.amber, Color(255, 232, 174), C.amber
        elseif s._style == "red" then
            bg, bd, tc, brCol = hov and C.redHv or C.redDk, C.red, Color(255, 214, 208), C.red
        elseif s._style == "tab_on" then
            bg, bd, tc, brCol = Color(48, 44, 30, 255), C.gold, C.goldHi, C.gold
        else
            bg, bd, tc = hov and C.cardHov or C.card, hov and C.gold or C.line, hov and C.goldHi or C.pale
            brCol = hov and C.gold or nil
        end
        surface.SetDrawColor(bg)
        surface.DrawRect(0, 0, w, h)
        if not dis and hov then
            surface.SetDrawColor(232, 214, 168, 14)
            surface.DrawRect(1, 1, w - 2, math.floor(h * 0.45))
        end
        surface.SetDrawColor(bd)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        if brCol then drawBrackets(0, 0, w, h, 5, brCol) end
        if s._style == "tab_on" then
            surface.SetDrawColor(C.gold)
            surface.DrawRect(1, h - 2, w - 2, 2)
        end
        draw.SimpleText(s._label, s._font, w * 0.5, h * 0.5, tc, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    if fn then
        b.DoClick = function(s)
            if not s:IsEnabled() then return end
            playUI(s._style == "tab_on" and "ui_tab" or "ui_click")
            fn(s)
        end
    end
    return b
end

local function openConfirmModal(parent, title, msg, okText, onConfirm)
    playUI("ui_popup")
    local ov = vgui.Create("DPanel", parent)
    ov:SetPos(0, 0)
    ov:SetSize(parent:GetWide(), parent:GetTall())
    ov.Paint = function(_, w, h)
        surface.SetDrawColor(6, 7, 6, 215)
        surface.DrawRect(0, 0, w, h)
    end
    local mw, mh = 430, 174
    local box = vgui.Create("DPanel", ov)
    box:SetSize(mw, mh)
    box:SetPos((ov:GetWide() - mw) * 0.5, (ov:GetTall() - mh) * 0.5)
    box.Paint = function(_, w, h)
        surface.SetDrawColor(C.panel)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.red)
        surface.DrawRect(0, 0, w, 2)
        surface.SetDrawColor(Color(150, 72, 66, 225))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        drawBrackets(0, 0, w, h, 10, C.red)
        draw.SimpleText(title, "ZDF_Ext_Big", 18, 26, C.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    local lbl = vgui.Create("DLabel", box)
    lbl:SetPos(18, 48); lbl:SetSize(mw - 36, 58)
    lbl:SetFont("ZDF_Ext_Text"); lbl:SetTextColor(C.pale); lbl:SetWrap(true); lbl:SetText(msg)
    local bCancel = makeBtn(box, "ОТМЕНА", "dark", function() playUI("ui_back"); ov:Remove() end)
    bCancel:SetPos(mw - 262, mh - 46); bCancel:SetSize(114, 32)
    local bOk = makeBtn(box, okText, "red", function() ov:Remove(); onConfirm() end)
    bOk:SetPos(mw - 136, mh - 46); bOk:SetSize(118, 32)
end

net.Receive("ZDF_Ext_Maps", function()
    cachedBunkerMap = net.ReadString()
    local n = net.ReadUInt(12)
    cachedMaps = {}
    for i = 1, n do cachedMaps[#cachedMaps + 1] = net.ReadString() end
    if IsValid(raidFrame) and raidFrame.Refresh then raidFrame:Refresh() end
end)

local function sendAdmin(cmd, val, nv)
    net.Start("ZDF_Ext_AdminCmd")
        net.WriteString(cmd)
        net.WriteString(tostring(val or ""))
        if cmd == "set_cvar" or cmd == "set_th_cvar" then
            net.WriteString(tostring(nv or ""))
        end
    net.SendToServer()
end

-- ═══════════════════════════════════════════════════════════════════
-- ЭКРАН ИСХОДА РЕЙДА В СТИЛЕ ESCAPE FROM TARKOV
-- ═══════════════════════════════════════════════════════════════════
local STATUS_STYLE = {
    survived = {
        title = "УСПЕШНО ЭВАКУИРОВАН",
        sub   = "SURVIVED  •  ХАБАР СОХРАНЁН",
        col   = Color(122, 206, 138),
        bgTop = Color(22, 42, 26, 220),
        sound = "raid_survived",
    },
    run_through = {
        title = "ПРОБЕЖКА",
        sub   = "RUN THROUGH  •  БЫСТРЫЙ ВЫХОД",
        col   = Color(226, 184, 96),
        bgTop = Color(42, 34, 18, 220),
        sound = "raid_run_through",
    },
    kia = {
        title = "УБИТ В БОЮ",
        sub   = "K.I.A.  •  СНАРЯЖЕНИЕ УТРАЧЕНО",
        col   = Color(222, 82, 74),
        bgTop = Color(48, 16, 16, 230),
        sound = "raid_kia",
    },
    mia = {
        title = "ПРОПАЛ БЕЗ ВЕСТИ",
        sub   = "M.I.A.  •  ВРЕМЯ ВЫЛАЗКИ ИСТЕКЛО",
        col   = Color(228, 146, 72),
        bgTop = Color(46, 26, 14, 230),
        sound = "raid_mia",
    },
}

function E.OpenRaidResultScreen(info)
    if not istable(info) then return end
    if IsValid(raidFrame) then raidFrame:Close() end
    if IsValid(resultFrame) then resultFrame:Remove() end

    local stKey = string.lower(tostring(info.status or "survived"))
    local sty = STATUS_STYLE[stKey] or STATUS_STYLE.survived
    local openedAt = RealTime()
    local returnIn = tonumber(info.returnIn) or 0
    local isAdm = info.isAdmin or E.IsAdmin(LocalPlayer())

    playUI(sty.sound)

    local f = vgui.Create("DPanel")
    resultFrame = f
    E._ResultFrame = f
    f:SetSize(ScrW(), ScrH())
    f:SetPos(0, 0)
    f:SetZPos(32700)
    f:MoveToFront()
    f:MakePopup()
    f:SetKeyboardInputEnabled(true)
    f:SetMouseInputEnabled(true)
    f:SetAlpha(0)
    f:AlphaTo(255, 0.35, 0)

    local closeBtn -- объявление заранее для ESC
    f.OnKeyCodePressed = function(_, key)
        -- Защита от случайного закрытия экрана смерти нажатием SPACE/ESC/ENTER в момент гибели
        if RealTime() - openedAt < 1.25 then return end
        if key == KEY_ESCAPE or key == KEY_SPACE or key == KEY_ENTER then
            playUI("ui_close")
            f:Remove()
        end
    end

    local cardW = math.min(860, ScrW() - 40)
    local topItems = istable(info.topItems) and info.topItems or {}
    local hasItems = #topItems > 0
    local cardH = math.min(hasItems and 628 or 540, ScrH() - 32)
    local cx = math.floor((ScrW() - cardW) * 0.5)
    local cy = math.floor((ScrH() - cardH) * 0.5)

    local durTxt = fmtDuration(info.duration)
    local kills = math.floor(tonumber(info.kills) or 0)
    local hs = math.floor(tonumber(info.headshots) or 0)
    local cashDelta = math.floor(tonumber(info.cashDelta) or 0)
    local bonus = math.floor(tonumber(info.bonus) or 0)
    local carriedVal = math.floor(tonumber(info.carriedVal) or 0)
    local lostVal = math.floor(tonumber(info.lostVal) or 0)
    local totR = math.floor(tonumber(info.totalRaids) or 0)
    local totE = math.floor(tonumber(info.totalExtracted) or 0)
    local totK = math.floor(tonumber(info.totalKills) or 0)
    local isDead = (stKey == "kia" or stKey == "mia")

    local stats = {
        { lbl = "ВРЕМЯ В РЕЙДЕ",           val = durTxt, col = C.pale },
        { lbl = "УБИЙСТВ / В ГОЛОВУ",      val = string.format("%d  (%d HS)", kills, hs), col = kills > 0 and C.goldHi or C.muted },
        { lbl = "ИЗМЕНЕНИЕ БАЛАНСА",       val = fmtSignedMoney(cashDelta), col = cashDelta > 0 and C.green or (cashDelta < 0 and C.red or C.muted) },
        { lbl = "БОНУС ЭВАКУАЦИИ",         val = bonus > 0 and ("+" .. (E.FormatMoney and E.FormatMoney(bonus) or ("$" .. bonus))) or "—", col = bonus > 0 and C.green or C.dim },
        { lbl = isDead and "ПОТЕРЯННЫЙ ЛУТ" or "ЦЕННОСТЬ ВЫНЕСЕННОГО",
          val = isDead and (lostVal > 0 and ("-" .. (E.FormatMoney and E.FormatMoney(lostVal) or ("$" .. lostVal))) or "$0") or (E.FormatMoney and E.FormatMoney(carriedVal) or ("$" .. carriedVal)),
          col = isDead and (lostVal > 0 and C.red or C.muted) or C.goldHi },
        { lbl = "КАРЬЕРА (ВЫЖИВ. / ВСЕГО)", val = string.format("%d / %d  •  %d уб.", totE, totR, totK), col = C.blue },
    }

    f.Paint = function(_, w, h)
        -- Глубокая затемняющая подложка + виньетка
        surface.SetDrawColor(6, 7, 6, 232)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(sty.bgTop.r, sty.bgTop.g, sty.bgTop.b, 85)
        surface.DrawRect(0, 0, w, math.floor(h * 0.42))
        -- Тонкая горизонтальная полоса сканлайна
        surface.SetDrawColor(sty.col.r, sty.col.g, sty.col.b, 35)
        surface.DrawRect(0, cy - 18, w, 1)
        surface.DrawRect(0, cy + cardH + 18, w, 1)

        -- Основная карточка статуса
        surface.SetDrawColor(16, 18, 15, 250)
        surface.DrawRect(cx, cy, cardW, cardH)
        surface.SetDrawColor(sty.col.r, sty.col.g, sty.col.b, 190)
        surface.DrawRect(cx, cy, cardW, 3)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(cx, cy, cardW, cardH, 1)
        drawBrackets(cx, cy, cardW, cardH, 18, sty.col)

        -- Шапка со статусом
        local midX = cx + cardW * 0.5
        surface.SetDrawColor(sty.bgTop)
        surface.DrawRect(cx + 1, cy + 3, cardW - 2, 138)
        -- Декоративные линии по бокам статуса
        local barW = math.floor(cardW * 0.16)
        surface.SetDrawColor(sty.col.r, sty.col.g, sty.col.b, 120)
        surface.DrawRect(cx + 28, cy + 56, barW, 1)
        surface.DrawRect(cx + cardW - 28 - barW, cy + 56, barW, 1)

        draw.SimpleText(sty.sub, "ZDF_Ext_Small", midX, cy + 28, C.gold, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(sty.title, "ZDF_Ext_Title", midX, cy + 62, sty.col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        local metaLine = string.format("%s   •   КАРТА: %s   •   %s",
            tostring(info.nick or LocalPlayer():Nick()),
            string.upper(tostring(info.map or game.GetMap())),
            tostring(info.deathMode ~= "" and info.deathMode or "РЕЙД"))
        draw.SimpleText(fitText(metaLine, "ZDF_Ext_Small", cardW - 60), "ZDF_Ext_Small", midX, cy + 106, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        surface.SetDrawColor(C.lineDk)
        surface.DrawRect(cx + 24, cy + 141, cardW - 48, 1)
        draw.SimpleText("ИТОГОВАЯ СТАТИСТИКА ВЫЛАЗКИ", "ZDF_Ext_Tiny", midX, cy + 160, C.gold, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        -- 2x3 сетка карточек статистики
        local padX, gap = 28, 12
        local cols = 3
        local sw = math.floor((cardW - padX * 2 - gap * (cols - 1)) / cols)
        local sh = 96
        for i, st in ipairs(stats) do
            local idx = i - 1
            local col = idx % cols
            local row = math.floor(idx / cols)
            local sx = cx + padX + col * (sw + gap)
            local sy = cy + 180 + row * (sh + gap)
            surface.SetDrawColor(C.card)
            surface.DrawRect(sx, sy, sw, sh)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(sx, sy, sw, sh, 1)
            surface.SetDrawColor(st.col.r, st.col.g, st.col.b, 145)
            surface.DrawRect(sx, sy, 3, sh)
            drawBrackets(sx, sy, sw, sh, 7, Color(st.col.r, st.col.g, st.col.b, 110))
            draw.SimpleText(fitText(st.lbl, "ZDF_Ext_Tiny", sw - 18), "ZDF_Ext_Tiny", sx + 14, sy + 24, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(fitText(st.val, "ZDF_Ext_Big", sw - 18), "ZDF_Ext_Big", sx + 14, sy + 58, st.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        -- Нижняя секция: ТОП-6 вынесенных / потерянных предметов
        if hasItems then
            local listY = cy + 398
            surface.SetDrawColor(C.lineDk)
            surface.DrawRect(cx + 24, listY - 8, cardW - 48, 1)
            local listTitle = isDead and "ПОТЕРЯННЫЕ ПРЕДМЕТЫ (ТОП-6 ПО ЦЕННОСТИ)" or "НАЙДЕНО В РЕЙДЕ (ТОП-6 ПО ЦЕННОСТИ)"
            draw.SimpleText(listTitle, "ZDF_Ext_Tiny", midX, listY + 6, isDead and C.red or C.gold, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            local gapI = 8
            local colsI = 3
            local iw = math.floor((cardW - padX * 2 - gapI * (colsI - 1)) / colsI)
            local ih = 46
            for i = 1, math.min(6, #topItems) do
                local rowI = topItems[i]
                local ix = cx + padX + ((i - 1) % colsI) * (iw + gapI)
                local iy = listY + 20 + math.floor((i - 1) / colsI) * (ih + 6)
                local tCol = (rowI.tier >= 4 and C.goldHi) or (rowI.tier == 3 and Color(188, 148, 224)) or (rowI.tier == 2 and C.blue) or C.muted
                surface.SetDrawColor(22, 25, 21, 245)
                surface.DrawRect(ix, iy, iw, ih)
                surface.SetDrawColor(tCol.r, tCol.g, tCol.b, 175)
                surface.DrawRect(ix, iy, 3, ih)
                surface.SetDrawColor(C.line)
                surface.DrawOutlinedRect(ix, iy, iw, ih, 1)
                local nameStr = tostring(rowI.name or rowI.id or "?")
                if (rowI.amt or 1) > 1 then nameStr = nameStr .. " ×" .. rowI.amt end
                draw.SimpleText(fitText(nameStr, "ZDF_Ext_Tiny", iw - 14), "ZDF_Ext_Tiny", ix + 10, iy + 15, C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                local vTxt = (isDead and "-" or "") .. (E.FormatMoney and E.FormatMoney(rowI.val or 0) or ("$" .. tostring(rowI.val or 0)))
                draw.SimpleText(vTxt, "ZDF_Ext_Tiny", ix + 10, iy + 33, isDead and C.red or C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        end

        -- Нижняя строка: обратный отсчёт возврата в бункер
        local footY = cy + cardH - 96
        surface.SetDrawColor(C.lineDk)
        surface.DrawRect(cx + 24, footY, cardW - 48, 1)
        if returnIn > 0 then
            local rem = math.max(0, math.ceil(returnIn - (RealTime() - openedAt)))
            local txt = rem > 0 and string.format("ВОЗВРАТ В БУНКЕР ЧЕРЕЗ: %d СЕК.", rem) or "ЗАГРУЗКА БУНКЕРА..."
            draw.SimpleText(txt, "ZDF_Ext_Small", midX, footY + 20, C.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        else
            draw.SimpleText("ПРЕДПРОСМОТР ЭКРАНА ИСХОДА  •  [ESC / ПРОБЕЛ] ЗАКРЫТЬ", "ZDF_Ext_Tiny", midX, footY + 20, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end

    local btnY = cy + cardH - 58
    local btnStash = makeBtn(f, "СХРОН / ТОРГОВЕЦ", "dark", function()
        playUI("ui_forward")
        f:Remove()
        if E.IsMenuHubEnabled and E.IsMenuHubEnabled() then
            net.Start("ZDF_Ext_HubReturn"); net.SendToServer()
            timer.Simple(0.25, function() if E.OpenInventory then E.OpenInventory("gear") end end)
        elseif E.OpenInventory then
            E.OpenInventory("stash")
        end
    end)
    btnStash:SetPos(cx + 28, btnY); btnStash:SetSize(196, 38)

    if isAdm then
        local btnBunk = makeBtn(f, "В БУНКЕР СЕЙЧАС", "gold", function()
            sendAdmin("return_bunker")
            f:Remove()
        end)
        btnBunk:SetPos(cx + math.floor((cardW - 196) * 0.5), btnY); btnBunk:SetSize(196, 38)
    end

    closeBtn = makeBtn(f, "ПРОДОЛЖИТЬ", stKey == "survived" and "green" or "amber", function()
        playUI("ui_close")
        f:Remove()
        if E.IsMenuHubEnabled and E.IsMenuHubEnabled() then
            net.Start("ZDF_Ext_HubReturn"); net.SendToServer()
        end
    end, "ZDF_Ext_Big")
    closeBtn:SetPos(cx + cardW - 224, btnY); closeBtn:SetSize(196, 38)
end

net.Receive("ZDF_Ext_RaidResult", function()
    local raw = net.ReadString()
    local data = util.JSONToTable(raw or "{}")
    if data then
        xpcall(E.OpenRaidResultScreen, function(err)
            ErrorNoHalt("[GTarkov] OpenRaidResultScreen err: " .. tostring(err) .. "\n")
        end, data)
    end
end)

-- ═══════════════════════════════════════════════════════════════════
-- ТЕРМИНАЛ БУНКЕРА (СТИЛЬ ESCAPE FROM TARKOV)
-- ═══════════════════════════════════════════════════════════════════
function E.OpenRaidUI(startTab)
    if IsValid(raidFrame) then
        raidFrame:Close()
        return
    end
    playUI("ui_open")
    net.Start("ZDF_Ext_AdminCmd")
        net.WriteString("request_maps"); net.WriteString("")
    net.SendToServer()

    local lp = LocalPlayer()
    local isAdm = E.IsAdmin(lp)
    local fw = math.min(1080, ScrW() - 28)
    local fh = math.min(706, ScrH() - 28)

    local searchQuery = ""
    local activeFilter = "all"
    local selectedMap = nil

    local f = vgui.Create("DFrame")
    raidFrame = f
    E._RaidFrame = f
    f:SetSize(fw, fh)
    f:Center()
    f:SetTitle("")
    f:ShowCloseButton(false)
    f:SetDraggable(true)
    f:MakePopup()
    f.OnClose = function(s)
        E._RaidFrame = nil
        E._UIBlockAttackUntil = CurTime() + 0.30
        if not s._silentClose then playUI("ui_close") end
    end
    f.Paint = function(_, w, h)
        surface.SetDrawColor(C.bg)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        -- Верхняя шапка
        surface.SetDrawColor(C.header)
        surface.DrawRect(1, 1, w - 2, 54)
        surface.SetDrawColor(C.gold)
        surface.DrawRect(0, 0, w, 2)
        surface.SetDrawColor(C.line)
        surface.DrawRect(0, 55, w, 1)
        drawBrackets(0, 0, w, h, 14, C.gold)

        -- Вертикальный тактический маркер возле заголовка
        surface.SetDrawColor(C.gold)
        surface.DrawRect(14, 12, 3, 32)
        draw.SimpleText("ТЕРМИНАЛ ВЫЛАЗОК", "ZDF_Ext_Title", 26, 21, C.goldHi, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("GTARKOV  •  ВЫБОР ЛОКАЦИИ И КОНФИГУРАЦИЯ РЕЙДА", "ZDF_Ext_Tiny", 26, 40, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- Баланс игрока в центре шапки
        local cash = IsValid(lp) and lp:GetNWInt("ZDF_Cash", 0) or 0
        local cashStr = E.FormatMoney and E.FormatMoney(cash) or ("$" .. cash)
        local cx = math.floor(w * 0.52)
        surface.SetDrawColor(C.card)
        surface.DrawRect(cx - 82, 11, 164, 34)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(cx - 82, 11, 164, 34, 1)
        draw.SimpleText("БАЛАНС", "ZDF_Ext_Tiny", cx, 20, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(cashStr, "ZDF_Ext_Small", cx, 35, C.goldHi, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- Кнопка закрытия ✕
    local btnClose = vgui.Create("DButton", f)
    btnClose:SetPos(fw - 44, 12); btnClose:SetSize(32, 32); btnClose:SetText("")
    btnClose.Paint = function(s, w, h)
        surface.SetDrawColor(s:IsHovered() and C.redDk or C.card)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(s:IsHovered() and C.red or C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("✕", "ZDF_Ext_Text", w * 0.5, h * 0.5, s:IsHovered() and Color(255, 220, 215) or C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btnClose.DoClick = function() f:Close() end

    -- Вкладки в шапке
    local pRaid = vgui.Create("DPanel", f)
    local pAdmin = vgui.Create("DPanel", f)
    pRaid:SetPos(12, 64); pRaid:SetSize(fw - 24, fh - 74); pRaid.Paint = function() end
    pAdmin:SetPos(12, 64); pAdmin:SetSize(fw - 24, fh - 74); pAdmin.Paint = function() end

    local tabRaid, tabAdmin
    local function setTab(id)
        pRaid:SetVisible(id == "raid")
        pAdmin:SetVisible(id == "admin")
        tabRaid._style = (id == "raid") and "tab_on" or "dark"
        tabAdmin._style = (id == "admin") and "tab_on" or "dark"
    end
    tabRaid = makeBtn(f, "ВЫЛАЗКИ", "tab_on", function() setTab("raid") end, "ZDF_Ext_Small")
    tabRaid:SetPos(fw - 320, 12); tabRaid:SetSize(128, 32)
    tabAdmin = makeBtn(f, isAdm and "НАСТРОЙКИ" or "НАСТРОЙКИ (ЛОК)", "dark", function() setTab("admin") end, "ZDF_Ext_Small")
    tabAdmin:SetPos(fw - 186, 12); tabAdmin:SetSize(134, 32)
    setTab(startTab == "admin" and "admin" or "raid")

    -- ═══════════════════════════════════════════════════════════
    -- 1. ВКЛАДКА «ВЫЛАЗКИ» — ПОИСК, ФИЛЬТРЫ, ПРЕВЬЮ КАРТ
    -- ═══════════════════════════════════════════════════════════
    local rw, rh = pRaid:GetWide(), pRaid:GetTall()

    local statBar = vgui.Create("DPanel", pRaid)
    statBar:SetPos(0, 0); statBar:SetSize(rw, 42)
    statBar.Paint = function(_, w, h)
        local dm = E.GetDeathMode()
        local dmCol = dm == 0 and C.green or (dm == 1 and C.amber or C.red)
        local chips = {
            { lbl = "БАЗА / БУНКЕР", val = E.GetBunkerMap(),      col = C.goldHi },
            { lbl = "РЕЖИМ ПОТЕРЬ",  val = E.GetDeathModeLabel(), col = dmCol },
            { lbl = "ТАЙМЕР РЕЙДА",  val = (E.CV.raidTimer:GetInt() > 0) and fmtDuration(E.CV.raidTimer:GetInt()) or "∞", col = C.blue },
            { lbl = "ЭВАКУАЦИЯ",     val = E.CV.extractTime:GetInt() .. " сек.", col = C.amber },
        }
        local gap = 8
        local cw = math.floor((w - gap * 3) / 4)
        for i, ch in ipairs(chips) do
            local cx = (i - 1) * (cw + gap)
            surface.SetDrawColor(C.panel)
            surface.DrawRect(cx, 0, cw, h)
            surface.SetDrawColor(ch.col.r, ch.col.g, ch.col.b, 175)
            surface.DrawRect(cx, 0, 3, h)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(cx, 0, cw, h, 1)
            draw.SimpleText(ch.lbl, "ZDF_Ext_Tiny", cx + 12, 13, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(fitText(ch.val, "ZDF_Ext_Small", cw - 20), "ZDF_Ext_Small", cx + 12, 29, ch.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    local toolBar = vgui.Create("DPanel", pRaid)
    toolBar:SetPos(0, 50); toolBar:SetSize(rw, 38)
    toolBar.Paint = function(_, w, h)
        surface.SetDrawColor(C.panel)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end

    local searchW = math.min(310, math.floor(rw * 0.34))
    local searchWrap = vgui.Create("DPanel", toolBar)
    searchWrap:SetPos(6, 5); searchWrap:SetSize(searchW, 28)
    searchWrap.Paint = function(_, w, h)
        surface.SetDrawColor(C.input)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(searchQuery ~= "" and C.gold or C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetDrawColor(searchQuery ~= "" and C.gold or C.muted)
        surface.DrawOutlinedRect(9, 8, 9, 9, 1)
        surface.DrawLine(17, 16, 21, 20)
    end

    local searchBox = vgui.Create("DTextEntry", searchWrap)
    searchBox:SetPos(26, 2); searchBox:SetSize(searchW - 54, 24)
    searchBox:SetFont("ZDF_Ext_Small")
    searchBox:SetTextColor(C.pale)
    searchBox:SetCursorColor(C.gold)
    searchBox:SetHighlightColor(Color(148, 128, 78, 160))
    searchBox:SetDrawBackground(false)
    searchBox:SetPlaceholderText("Поиск локации...")
    if searchBox.SetPlaceholderColor then searchBox:SetPlaceholderColor(C.dim) end
    searchBox:SetUpdateOnType(true)

    local btnClrSearch = vgui.Create("DButton", searchWrap)
    btnClrSearch:SetPos(searchW - 24, 3); btnClrSearch:SetSize(22, 22); btnClrSearch:SetText("")
    btnClrSearch.Paint = function(s, w, h)
        if searchQuery == "" then return end
        draw.SimpleText("✕", "ZDF_Ext_Tiny", w * 0.5, h * 0.5, s:IsHovered() and C.goldHi or C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btnClrSearch.DoClick = function()
        playUI("ui_click")
        searchBox:SetValue("")
        searchQuery = ""
        if IsValid(f) and f.Refresh then f:Refresh() end
    end

    searchBox.OnValueChange = function(_, val)
        searchQuery = string.lower(string.Trim(val or ""))
        if IsValid(f) and f.Refresh then f:Refresh() end
    end

    local filterHolder = vgui.Create("DPanel", toolBar)
    filterHolder:SetPos(searchW + 14, 5); filterHolder:SetSize(rw - searchW - 126, 28)
    filterHolder.Paint = function() end

    local countLbl = vgui.Create("DPanel", toolBar)
    countLbl:SetPos(rw - 110, 5); countLbl:SetSize(102, 28)
    countLbl._shown = 0
    countLbl._total = 0
    countLbl.Paint = function(s, w, h)
        draw.SimpleText(string.format("%d / %d", s._shown, s._total), "ZDF_Ext_Small", w - 4, h * 0.5, C.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    local mapScroll = vgui.Create("DScrollPanel", pRaid)
    mapScroll:SetPos(0, 96); mapScroll:SetSize(rw, rh - 164)
    styleScroll(mapScroll)
    local mapCanvas = vgui.Create("DPanel", mapScroll)
    mapCanvas:SetSize(rw - 12, 300)
    mapCanvas.Paint = function() end

    -- Нижняя панель навигации и запуска вылазки
    local botBar = vgui.Create("DPanel", pRaid)
    botBar:SetPos(0, rh - 60); botBar:SetSize(rw, 60)
    botBar.Paint = function(_, w, h)
        surface.SetDrawColor(C.panel)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        drawBrackets(0, 0, w, h, 8, C.gold)
        local midLeft, midRight = 458, w - 254
        local avail = midRight - midLeft
        if avail >= 110 then
            local cx = math.floor((midLeft + midRight) * 0.5)
            if selectedMap then
                local meta = getMapMeta(selectedMap)
                draw.SimpleText("ЦЕЛЬ ВЫСАДКИ", "ZDF_Ext_Tiny", cx, 19, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(fitText(selectedMap, "ZDF_Ext_Big", avail - 12), "ZDF_Ext_Big", cx, 40, meta.col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                draw.SimpleText(fitText("Выберите локацию выше", "ZDF_Ext_Small", avail - 12), "ZDF_Ext_Small", cx, h * 0.5, C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
    end

    local btnBunker = makeBtn(botBar, "В БУНКЕР", "amber", function()
        f._silentClose = true
        sendAdmin("return_bunker"); f:Close()
    end)
    btnBunker:SetPos(10, 12); btnBunker:SetSize(112, 36)

    local btnStash = makeBtn(botBar, "СХРОН", "dark", function()
        f._silentClose = true
        playUI("ui_forward"); f:Close(); if E.OpenInventory then E.OpenInventory("stash") end
    end)
    btnStash:SetPos(128, 12); btnStash:SetSize(96, 36)

    local btnTrader = makeBtn(botBar, "ТОРГОВЕЦ", "gold", function()
        f._silentClose = true
        playUI("ui_forward"); f:Close(); if E.OpenInventory then E.OpenInventory("trader") end
    end)
    btnTrader:SetPos(230, 12); btnTrader:SetSize(112, 36)

    local btnSell = makeBtn(botBar, "ПРОДАЖА", "dark", function()
        f._silentClose = true
        playUI("ui_forward"); f:Close(); if E.OpenInventory then E.OpenInventory("sell") end
    end)
    btnSell:SetPos(348, 12); btnSell:SetSize(102, 36)

    local btnDeploy = makeBtn(botBar, isAdm and "НАЧАТЬ ВЫЛАЗКУ  →" or "ТОЛЬКО АДМИН", "green", function()
        if not selectedMap then return end
        f._silentClose = true
        playUI("raid_start")
        sendAdmin("start_raid", selectedMap)
        f:Close()
    end, "ZDF_Ext_Big")
    btnDeploy:SetPos(rw - 246, 11); btnDeploy:SetSize(236, 38)
    btnDeploy:SetEnabled(false)

    -- ═══════════════════════════════════════════════════════════
    -- 2. ВКЛАДКА «НАСТРОЙКИ» — В СТИЛЕ EFT
    -- ═══════════════════════════════════════════════════════════
    local aScroll = vgui.Create("DScrollPanel", pAdmin)
    aScroll:SetPos(0, 0); aScroll:SetSize(pAdmin:GetWide(), pAdmin:GetTall())
    styleScroll(aScroll)
    local aW = pAdmin:GetWide() - 12
    local aCanvas = vgui.Create("DPanel", aScroll)
    aCanvas:SetSize(aW, 740)
    aCanvas.Paint = function() end

    local function sectionBox(x, y, w, h, title, col)
        local p = vgui.Create("DPanel", aCanvas)
        p:SetPos(x, y); p:SetSize(w, h)
        p.Paint = function(_, pw, ph)
            surface.SetDrawColor(C.panel)
            surface.DrawRect(0, 0, pw, ph)
            surface.SetDrawColor(col or C.gold)
            surface.DrawRect(0, 0, pw, 2)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, pw, ph, 1)
            drawBrackets(0, 0, pw, ph, 8, col or C.gold)
            draw.SimpleText(title, "ZDF_Ext_Small", 14, 18, col or C.goldHi, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        return p
    end

    local halfW = math.floor((aW - 12) * 0.5)

    local leftBox = sectionBox(0, 0, halfW, 388, "РЕЖИМ ПОТЕРЬ И ПРАВИЛА ВЫЛАЗКИ", C.gold)
    local dmModes = {
        { id = 0, name = "БЕЗ ПОТЕРЬ",  desc = "Весь лут и экипировка сохраняются", col = C.green },
        { id = 1, name = "МЯГКИЙ",      desc = "При смерти теряется только рюкзак", col = C.amber },
        { id = 2, name = "ХАРДКОР EFT", desc = "Теряется всё из рейда, схрон цел",  col = C.red   },
    }
    local dmCardW = math.floor((halfW - 28 - 12) / 3)
    for i, dm in ipairs(dmModes) do
        local b = vgui.Create("DButton", leftBox)
        b:SetPos(14 + (i - 1) * (dmCardW + 6), 34)
        b:SetSize(dmCardW, 56)
        b:SetText("")
        b:SetEnabled(isAdm)
        b.Paint = function(s, w, h)
            local act = (E.GetDeathMode() == dm.id)
            local hov = s:IsHovered() and isAdm
            surface.SetDrawColor(act and Color(dm.col.r * 0.22, dm.col.g * 0.22, dm.col.b * 0.22, 245) or (hov and C.cardHov or C.card))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and dm.col or (hov and C.gold or C.line))
            surface.DrawOutlinedRect(0, 0, w, h, act and 2 or 1)
            if act then drawBrackets(0, 0, w, h, 7, dm.col) end
            draw.SimpleText(dm.id .. " • " .. dm.name, "ZDF_Ext_Tiny", w * 0.5, 18, act and dm.col or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText(fitText(dm.desc, "ZDF_Ext_Tiny", w - 10), "ZDF_Ext_Tiny", w * 0.5, 38, act and C.pale or C.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        b.DoClick = function()
            if not isAdm then return end
            playUI("ui_click")
            sendAdmin("set_cvar", "deathMode", dm.id)
        end
    end

    local toggles = {
        { lbl = "Сохранять деньги при смерти (даже в хардкоре)", key = "keepMoney"     },
        { lbl = "Сбрасывать лут-сумку на месте смерти",           key = "dropOnDeath"   },
        { lbl = "Автоматически создавать точки эвакуации",        key = "autoExtracts"  },
        { lbl = "Автовозврат в бункер после эвакуации",           key = "autoReturn"    },
        { lbl = "Бессмертие и отдых на карте-бункере",            key = "sandboxBunker" },
        { lbl = "Расход еды и воды во время вылазки",            key = "hungerEnabled" },
    }
    for i, tg in ipairs(toggles) do
        local row = vgui.Create("DButton", leftBox)
        row:SetPos(14, 102 + (i - 1) * 44)
        row:SetSize(halfW - 28, 38)
        row:SetText("")
        row:SetEnabled(isAdm)
        row.Paint = function(s, w, h)
            local on = E.CV[tg.key]:GetBool()
            local hov = s:IsHovered() and isAdm
            surface.SetDrawColor(hov and C.cardHov or C.card)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(on and Color(180, 154, 100, 190) or C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(fitText(tg.lbl, "ZDF_Ext_Small", w - 68), "ZDF_Ext_Small", 12, h * 0.5, isAdm and (on and C.pale or C.muted) or C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local sw, sh = 40, 20
            local sx, sy = w - sw - 10, (h - sh) * 0.5
            surface.SetDrawColor(on and C.goldDk or Color(24, 26, 22))
            surface.DrawRect(sx, sy, sw, sh)
            surface.SetDrawColor(on and C.gold or C.line)
            surface.DrawOutlinedRect(sx, sy, sw, sh, 1)
            local kx = on and (sx + sw - 17) or (sx + 3)
            surface.SetDrawColor(on and C.goldHi or C.muted)
            surface.DrawRect(kx, sy + 3, 14, 14)
        end
        row.DoClick = function()
            if not isAdm then return end
            playUI("ui_click")
            sendAdmin("set_cvar", tg.key, E.CV[tg.key]:GetBool() and "0" or "1")
        end
    end

    local rightBox = sectionBox(halfW + 12, 0, aW - halfW - 12, 388, "ПАРАМЕТРЫ ВЫЛАЗКИ, ЛУТА И ВЕСА", C.amber)
    local rBoxW = aW - halfW - 12
    local sliders = {
        { lbl = "Таймер вылазки (0 = ∞)",   key = "raidTimer",    mn = 0,   mx = 2400, dec = 0, unit = " с" },
        { lbl = "Время эвакуации",          key = "extractTime",  mn = 2,   mx = 20,   dec = 0, unit = " с" },
        { lbl = "Множитель лута",           key = "lootMult",     mn = 0.3, mx = 3.0,  dec = 1, unit = "×"  },
        { lbl = "Плотность зомби (0=ZNS)",  key = "enemyDensity", mn = 0,   mx = 3.0,  dec = 1, unit = "×"  },
        { lbl = "Множитель HP зомби",       key = "enemyHP",      mn = 0.5, mx = 4.0,  dec = 1, unit = "×"  },
        { lbl = "Порог перегруза",          key = "weightSoft",   mn = 10,  mx = 80,   dec = 0, unit = " кг" },
        { lbl = "Максимальный вес",         key = "weightMax",    mn = 20,  mx = 120,  dec = 0, unit = " кг" },
    }
    for i, sl in ipairs(sliders) do
        local row = vgui.Create("DPanel", rightBox)
        row:SetPos(14, 34 + (i - 1) * 48)
        row:SetSize(rBoxW - 28, 42)
        row._val = E.CV[sl.key]:GetFloat()
        row._drag = false
        local trackX, trackY, trackW, trackH = 10, 28, rBoxW - 48, 6
        row.Paint = function(s, w, h)
            surface.SetDrawColor(C.card)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(C.line)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            local frac = math.Clamp((s._val - sl.mn) / math.max(0.001, sl.mx - sl.mn), 0, 1)
            draw.SimpleText(sl.lbl, "ZDF_Ext_Small", 10, 12, isAdm and C.pale or C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local valTxt = (sl.dec > 0 and string.format("%." .. sl.dec .. "f", s._val) or tostring(math.Round(s._val))) .. sl.unit
            draw.SimpleText(valTxt, "ZDF_Ext_Small", w - 10, 12, isAdm and C.goldHi or C.dim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            surface.SetDrawColor(Color(12, 14, 12))
            surface.DrawRect(trackX, trackY, trackW, trackH)
            surface.SetDrawColor(isAdm and C.gold or C.dim)
            surface.DrawRect(trackX, trackY, math.max(4, math.floor(trackW * frac)), trackH)
            local kx = trackX + math.floor(trackW * frac)
            surface.SetDrawColor(isAdm and (s._drag and color_white or C.goldHi) or C.dim)
            surface.DrawRect(kx - 4, trackY - 3, 8, 12)
        end
        local function updateFromCursor(s)
            if not isAdm then return end
            local cx = s:CursorPos()
            local frac = math.Clamp((cx - trackX) / trackW, 0, 1)
            local raw = sl.mn + (sl.mx - sl.mn) * frac
            s._val = sl.dec > 0 and math.Round(raw, sl.dec) or math.Round(raw)
            s._sendAt = RealTime() + 0.25
        end
        row.OnMousePressed = function(s, mc)
            if mc == MOUSE_LEFT and isAdm then
                s._drag = true
                s:MouseCapture(true)
                updateFromCursor(s)
            end
        end
        row.OnCursorMoved = function(s)
            if s._drag then updateFromCursor(s) end
        end
        row.OnMouseReleased = function(s)
            if s._drag then
                s._drag = false
                s:MouseCapture(false)
                s._sendAt = nil
                s._holdUntil = RealTime() + 0.65
                sendAdmin("set_cvar", sl.key, s._val)
            end
        end
        row.Think = function(s)
            if s._sendAt and RealTime() >= s._sendAt then
                s._sendAt = nil
                s._holdUntil = RealTime() + 0.65
                sendAdmin("set_cvar", sl.key, s._val)
            end
            if not s._drag and (not s._holdUntil or RealTime() >= s._holdUntil) then
                s._val = E.CV[sl.key]:GetFloat()
            end
        end
    end

    local mapBox = sectionBox(0, 400, aW, 182, "КАРТА-БУНКЕР И ОБЪЕКТЫ НА ТЕКУЩЕЙ КАРТЕ", C.blue)

    local bInputWrap = vgui.Create("DPanel", mapBox)
    bInputWrap:SetPos(14, 36); bInputWrap:SetSize(aW - 220, 32)
    bInputWrap.Paint = function(_, w, h)
        surface.SetDrawColor(C.input)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    local bEntry = vgui.Create("DTextEntry", bInputWrap)
    bEntry:SetPos(10, 4); bEntry:SetSize(aW - 240, 24)
    bEntry:SetFont("ZDF_Ext_Text"); bEntry:SetTextColor(C.pale); bEntry:SetCursorColor(C.gold)
    bEntry:SetDrawBackground(false); bEntry:SetText(E.GetBunkerMap()); bEntry:SetEnabled(isAdm)

    local bSave = makeBtn(mapBox, "СОХРАНИТЬ БУНКЕР", "gold", function()
        sendAdmin("set_cvar", "bunkerMap", bEntry:GetValue())
    end)
    bSave:SetPos(aW - 196, 36); bSave:SetSize(182, 32); bSave:SetEnabled(isAdm)

    local acts = {
        { txt = "Текущую → Бункер",   st = "amber", fn = function() sendAdmin("set_bunker_here", "") end },
        { txt = "+ Точка эвакуации",  st = "green", fn = function() sendAdmin("add_extract", "") end },
        { txt = "Очистить выходы",    st = "dark",  fn = function() sendAdmin("clear_extracts") end },
        { txt = "+ Терминал бункера", st = "dark",  fn = function() sendAdmin("add_bunker") end },
        { txt = "+ Торговец",         st = "dark",  fn = function() sendAdmin("add_trader") end },
    }
    local aw = math.floor((aW - 28 - 8 * 4) / 5)
    for i, a in ipairs(acts) do
        local ab = makeBtn(mapBox, a.txt, a.st, a.fn)
        ab:SetPos(14 + (i - 1) * (aw + 8), 80); ab:SetSize(aw, 36); ab:SetEnabled(isAdm)
    end

    local wipeBtn = makeBtn(mapBox, "СБРОСИТЬ ВСЕ СХРОНЫ И ПРОФИЛИ (ВАЙП)", "red", function()
        openConfirmModal(f, "ПОДТВЕРЖДЕНИЕ ВАЙПА", "Полностью сбросить схроны, экипировку и деньги всех игроков? Это действие нельзя отменить.", "ВАЙПНУТЬ", function()
            sendAdmin("wipe_all")
        end)
    end)
    wipeBtn:SetPos(14, 128); wipeBtn:SetSize(aW - 28, 36); wipeBtn:SetEnabled(isAdm)

    if E.TM and E.TM.HasHealth and E.TM.HasHealth() then
        local thBox = sectionBox(0, 594, aW, 144, "СИСТЕМА ЗДОРОВЬЯ TARKOV HEALTH (ЕДИНЫЙ КОНТРОЛЬ)", Color(204, 96, 86))
        local thToggles = {
            { lbl = "Реальные 440 HP",        cv = "tarkov_health_real_hp"       },
            { lbl = "Кровотечения",           cv = "tarkov_health_bleeding"      },
            { lbl = "Переломы",               cv = "tarkov_health_fractures"     },
            { lbl = "Голод и жажда (TH)",     cv = "tarkov_health_survival"      },
            { lbl = "Урон от падения",        cv = "tarkov_health_fall_damage"   },
            { lbl = "Урон от бега на ногах",  cv = "tarkov_health_sprint_damage" },
        }
        local colsT = 3
        local tw = math.floor((aW - 28 - 8 * (colsT - 1)) / colsT)
        for i, tg in ipairs(thToggles) do
            local colT = (i - 1) % colsT
            local rowT = math.floor((i - 1) / colsT)
            local b = vgui.Create("DButton", thBox)
            b:SetPos(14 + colT * (tw + 8), 32 + rowT * 36); b:SetSize(tw, 30); b:SetText("")
            b:SetEnabled(isAdm)
            b.Paint = function(s, w, h)
                local cv = GetConVar(tg.cv)
                local on = cv and cv:GetBool() or false
                surface.SetDrawColor(s:IsHovered() and isAdm and C.cardHov or C.card)
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(on and Color(204, 96, 86, 220) or C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText(fitText(tg.lbl .. ": " .. (on and "ВКЛ" or "ВЫКЛ"), "ZDF_Ext_Tiny", w - 10), "ZDF_Ext_Tiny", w * 0.5, h * 0.5, on and Color(252, 220, 214) or C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            b.DoClick = function()
                if not isAdm then return end
                local cv = GetConVar(tg.cv)
                playUI("ui_click")
                sendAdmin("set_th_cvar", tg.cv, (cv and cv:GetBool()) and "0" or "1")
            end
        end
        local healBtn = makeBtn(thBox, "ВЫЛЕЧИТЬ ВСЕХ ИГРОКОВ (440 HP, ЕДА/ВОДА 100%)", "green", function()
            sendAdmin("th_heal_all", "")
        end)
        healBtn:SetPos(14, 104); healBtn:SetSize(aW - 28, 30); healBtn:SetEnabled(isAdm)
        aCanvas:SetTall(752)
    else
        aCanvas:SetTall(596)
    end

    -- Клиентский блок: Музыка главного меню (доступно каждому игроку)
    local musY = (E.TM and E.TM.HasHealth and E.TM.HasHealth()) and 750 or 594
    local musBox = sectionBox(0, musY, aW, 112, "МУЗЫКА В ГЛАВНОМ МЕНЮ (GENEBURN OST — ЛИЧНЫЕ НАСТРОЙКИ)", C.gold)

    local mToggle = vgui.Create("DButton", musBox)
    mToggle:SetPos(14, 34); mToggle:SetSize(188, 34); mToggle:SetText("")
    mToggle.Paint = function(s, w, h)
        local cv = GetConVar("zdf_menu_music")
        local on = cv and cv:GetBool() or false
        surface.SetDrawColor(s:IsHovered() and C.cardHov or C.card)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(on and C.gold or C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("МУЗЫКА: " .. (on and "ВКЛ" or "ВЫКЛ"), "ZDF_Ext_Small", w * 0.5, h * 0.5, on and C.goldHi or C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    mToggle.DoClick = function()
        playUI("ui_click")
        if E.MusicToggleMute then E.MusicToggleMute() end
    end

    local mVolRow = vgui.Create("DPanel", musBox)
    mVolRow:SetPos(212, 34); mVolRow:SetSize(aW - 434, 34)
    mVolRow._drag = false
    local mvX, mvY, mvW, mvH = 12, 22, math.max(80, aW - 458), 6
    mVolRow.Paint = function(s, w, h)
        local cv = GetConVar("zdf_menu_music_vol")
        local val = cv and math.Clamp(cv:GetFloat(), 0, 1) or 0.35
        surface.SetDrawColor(C.card)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(C.line)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("ГРОМКОСТЬ", "ZDF_Ext_Tiny", 12, 10, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(math.Round(val * 100) .. "%", "ZDF_Ext_Tiny", w - 12, 10, C.goldHi, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(Color(12, 14, 12))
        surface.DrawRect(mvX, mvY, mvW, mvH)
        surface.SetDrawColor(C.gold)
        surface.DrawRect(mvX, mvY, math.max(4, math.floor(mvW * val)), mvH)
        local kx = mvX + math.floor(mvW * val)
        surface.SetDrawColor(s._drag and color_white or C.goldHi)
        surface.DrawRect(kx - 4, mvY - 3, 8, 12)
    end
    local function setMusicVolFromCursor(s)
        local cx = s:CursorPos()
        local frac = math.Clamp((cx - mvX) / mvW, 0, 1)
        RunConsoleCommand("zdf_menu_music_vol", string.format("%.2f", frac))
    end
    mVolRow.OnMousePressed = function(s, mc)
        if mc == MOUSE_LEFT then
            s._drag = true
            s:MouseCapture(true)
            setMusicVolFromCursor(s)
        end
    end
    mVolRow.OnCursorMoved = function(s)
        if s._drag then setMusicVolFromCursor(s) end
    end
    mVolRow.OnMouseReleased = function(s)
        if s._drag then
            s._drag = false
            s:MouseCapture(false)
        end
    end

    local bPrev = makeBtn(musBox, "◄ ПРЕД.", "dark", function() if E.MusicPrev then E.MusicPrev() end end)
    bPrev:SetPos(aW - 212, 34); bPrev:SetSize(64, 34)
    local bPause = makeBtn(musBox, "❚❚ / ►", "dark", function() if E.MusicTogglePause then E.MusicTogglePause() end end)
    bPause:SetPos(aW - 144, 34); bPause:SetSize(64, 34)
    local bNext = makeBtn(musBox, "СЛЕД. ►", "dark", function() if E.MusicNext then E.MusicNext() end end)
    bNext:SetPos(aW - 76, 34); bNext:SetSize(62, 34)

    local mInfo = vgui.Create("DPanel", musBox)
    mInfo:SetPos(14, 74); mInfo:SetSize(aW - 28, 28)
    mInfo.Paint = function(_, w, h)
        local info = E.MusicGetInfo and E.MusicGetInfo() or nil
        if not info or info.found == 0 then
            draw.SimpleText("Файлы не найдены: скопируйте track1..track11 (.mp3/.ogg/.wav) в sound/zdf_eft/music/", "ZDF_Ext_Tiny", 4, h * 0.5, C.amber, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            return
        end
        local tr = info.title and (info.artist .. " — " .. info.title) or "Ожидание запуска в меню..."
        draw.SimpleText("СЕЙЧАС: " .. tr, "ZDF_Ext_Small", 4, h * 0.5, info.enabled and C.pale or C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(string.format("ТРЕКОВ: %d / %d", info.found, info.total), "ZDF_Ext_Tiny", w - 4, h * 0.5, C.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end
    aCanvas:SetTall(musY + 124)

    -- ═══════════════════════════════════════════════════════════
    -- ОБНОВЛЕНИЕ СЕТКИ КАРТ, ПОИСКА И ФИЛЬТРОВ
    -- ═══════════════════════════════════════════════════════════
    function f:Refresh()
        local curMap = string.lower(game.GetMap() or "")
        local bunkerMap = string.lower(cachedBunkerMap or E.GetBunkerMap() or "")

        local catCounts = { all = #cachedMaps, gm = 0, rp = 0, cs = 0, de = 0, ttt = 0, zm = 0, other = 0 }
        for _, m in ipairs(cachedMaps) do
            local meta = getMapMeta(m)
            catCounts[meta.id] = (catCounts[meta.id] or 0) + 1
        end

        filterHolder:Clear()
        local filterDefs = {
            { id = "all",   label = "ВСЕ" },
            { id = "gm",    label = "GM"  },
            { id = "rp",    label = "RP"  },
            { id = "cs",    label = "CS"  },
            { id = "de",    label = "DE"  },
            { id = "ttt",   label = "TTT" },
            { id = "zm",    label = "ZM"  },
            { id = "other", label = "ПРОЧ." },
        }
        local fx = 0
        for _, fd in ipairs(filterDefs) do
            local cnt = catCounts[fd.id] or 0
            if fd.id == "all" or cnt > 0 then
                local txt = string.format("%s (%d)", fd.label, cnt)
                surface.SetFont("ZDF_Ext_Tiny")
                local bwF = math.max(54, surface.GetTextSize(txt) + 16)
                if fx + bwF > filterHolder:GetWide() then break end
                local fb = vgui.Create("DButton", filterHolder)
                fb:SetPos(fx, 0); fb:SetSize(bwF, 28); fb:SetText("")
                fb.Paint = function(s, w, h)
                    local act = (activeFilter == fd.id)
                    surface.SetDrawColor(act and C.goldDk or (s:IsHovered() and C.cardHov or C.card))
                    surface.DrawRect(0, 0, w, h)
                    surface.SetDrawColor(act and C.gold or C.line)
                    surface.DrawOutlinedRect(0, 0, w, h, 1)
                    draw.SimpleText(txt, "ZDF_Ext_Tiny", w * 0.5, h * 0.5, act and C.goldHi or C.pale, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                fb.DoClick = function()
                    playUI("ui_tab")
                    activeFilter = fd.id
                    f:Refresh()
                end
                fx = fx + bwF + 4
            end
        end

        local filtered = {}
        for _, m in ipairs(cachedMaps) do
            local ml = string.lower(m)
            local meta = getMapMeta(m)
            local okCat = (activeFilter == "all" or meta.id == activeFilter)
            local okQ = (searchQuery == "" or string.find(ml, searchQuery, 1, true) ~= nil)
            if okCat and okQ then filtered[#filtered + 1] = m end
        end

        countLbl._shown = #filtered
        countLbl._total = #cachedMaps

        local selValid = false
        for _, m in ipairs(filtered) do
            if m == selectedMap then selValid = true; break end
        end
        if not selValid then selectedMap = filtered[1] end
        btnDeploy:SetEnabled(isAdm and selectedMap ~= nil)

        mapCanvas:Clear()
        local cwTotal = mapScroll:GetWide() - 12
        local cols = (cwTotal >= 900) and 4 or ((cwTotal >= 640) and 3 or 2)
        local gap = 10
        local cardW = math.floor((cwTotal - gap * (cols - 1)) / cols)
        local cardH = 162
        local thumbH = 110

        if #filtered == 0 then
            local empty = vgui.Create("DPanel", mapCanvas)
            empty:SetPos(0, 0); empty:SetSize(cwTotal, 180)
            empty.Paint = function(_, w, h)
                surface.SetDrawColor(C.panel)
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(C.line)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                local msg = (#cachedMaps == 0) and "Другие карты не найдены (установите карты или задайте zdf_raid_maps)" or ("По запросу «" .. searchQuery .. "» ничего не найдено")
                draw.SimpleText(msg, "ZDF_Ext_Text", w * 0.5, h * 0.5 - 10, C.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                if #cachedMaps > 0 then
                    draw.SimpleText("Попробуйте очистить поиск или выбрать вкладку «ВСЕ»", "ZDF_Ext_Small", w * 0.5, h * 0.5 + 16, C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
            end
            mapCanvas:SetTall(190)
            return
        end

        for i, m in ipairs(filtered) do
            local idx = i - 1
            local col = idx % cols
            local row = math.floor(idx / cols)
            local x = col * (cardW + gap)
            local y = row * (cardH + gap)
            local meta = getMapMeta(m)
            local ml = string.lower(m)
            local isCur = (ml == curMap)
            local isBunk = (ml == bunkerMap)
            local thumb = getMapThumb(m)

            local card = vgui.Create("DButton", mapCanvas)
            card:SetPos(x, y); card:SetSize(cardW, cardH); card:SetText("")
            card:SetTooltip(m .. (isBunk and "\n[Карта-бункер]" or "") .. (isCur and "\n[Текущая карта]" or "") .. (isAdm and "\n[ЛКМ: выбрать • 2×ЛКМ: начать вылазку]" or "\n[Запуск вылазки доступен только админу]"))
            card._wasHov = false
            card.Paint = function(s, w, h)
                local sel = (selectedMap == m)
                local hov = s:IsHovered()
                if hov and not s._wasHov then
                    s._wasHov = true
                    playUI("ui_hover")
                elseif not hov then
                    s._wasHov = false
                end
                surface.SetDrawColor(sel and C.cardSel or (hov and C.cardHov or C.card))
                surface.DrawRect(0, 0, w, h)

                if thumb then
                    local vpX, vpY = mapScroll:LocalToScreen(0, 0)
                    local vpW, vpH = mapScroll:GetWide(), mapScroll:GetTall()
                    local sx, sy = s:LocalToScreen(1, 1)
                    local x1, y1 = math.max(sx, vpX), math.max(sy, vpY)
                    local x2, y2 = math.min(sx + w - 2, vpX + vpW), math.min(sy + thumbH, vpY + vpH)
                    if x2 > x1 and y2 > y1 then
                        render.SetScissorRect(x1, y1, x2, y2, true)
                        surface.SetDrawColor(255, 255, 255, sel and 255 or (hov and 240 or 212))
                        surface.SetMaterial(thumb)
                        local tw = thumb.Width and thumb:Width() or 512
                        local th = thumb.Height and thumb:Height() or 512
                        if tw <= 0 then tw = 512 end
                        if th <= 0 then th = 512 end
                        local sc = math.max((w - 2) / tw, thumbH / th)
                        local dw, dh = tw * sc, th * sc
                        surface.DrawTexturedRect((w - dw) * 0.5, 1 + (thumbH - dh) * 0.5, dw, dh)
                        render.SetScissorRect(0, 0, 0, 0, false)
                    end
                    surface.SetDrawColor(12, 14, 12, 130)
                    surface.DrawRect(1, thumbH - 22, w - 2, 23)
                else
                    surface.SetDrawColor(16, 18, 15, 255)
                    surface.DrawRect(1, 1, w - 2, thumbH)
                    surface.SetDrawColor(meta.col.r, meta.col.g, meta.col.b, 22)
                    for gx = 20, w - 10, 24 do surface.DrawLine(gx, 1, gx, thumbH) end
                    for gy = 20, thumbH - 4, 24 do surface.DrawLine(1, gy, w - 1, gy) end
                    local rcx, rcy = w * 0.5, thumbH * 0.5
                    surface.SetDrawColor(meta.col.r, meta.col.g, meta.col.b, 65)
                    surface.DrawOutlinedRect(rcx - 24, rcy - 24, 48, 48, 1)
                    surface.DrawLine(rcx - 36, rcy, rcx + 36, rcy)
                    surface.DrawLine(rcx, rcy - 36, rcx, rcy + 36)
                    draw.SimpleText(meta.label, "ZDF_Ext_Title", rcx, rcy, Color(meta.col.r, meta.col.g, meta.col.b, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end

                surface.SetDrawColor(12, 14, 12, 225)
                surface.DrawRect(7, 7, 36, 17)
                surface.SetDrawColor(meta.col.r, meta.col.g, meta.col.b, 210)
                surface.DrawOutlinedRect(7, 7, 36, 17, 1)
                draw.SimpleText(meta.label, "ZDF_Ext_Tiny", 25, 15, meta.col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

                if isBunk or isCur then
                    local bTxt = isBunk and "БУНКЕР" or "ТЕКУЩАЯ"
                    local bCol = isBunk and C.goldHi or C.green
                    surface.SetFont("ZDF_Ext_Tiny")
                    local bwB = surface.GetTextSize(bTxt) + 12
                    surface.SetDrawColor(12, 14, 12, 230)
                    surface.DrawRect(w - bwB - 7, 7, bwB, 17)
                    surface.SetDrawColor(bCol)
                    surface.DrawOutlinedRect(w - bwB - 7, 7, bwB, 17, 1)
                    draw.SimpleText(bTxt, "ZDF_Ext_Tiny", w - 7 - bwB * 0.5, 15, bCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end

                surface.SetDrawColor(sel and C.gold or C.line)
                surface.DrawRect(1, thumbH + 1, w - 2, 1)
                draw.SimpleText(fitText(m, "ZDF_Ext_Small", w - 16), "ZDF_Ext_Small", 10, thumbH + 18, sel and C.goldHi or C.pale, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                if sel then
                    draw.SimpleText("● ВЫБРАНО", "ZDF_Ext_Tiny", 10, thumbH + 37, C.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                else
                    draw.SimpleText(isAdm and "ЛКМ — выбрать  •  2×ЛКМ — старт" or "Только просмотр", "ZDF_Ext_Tiny", 10, thumbH + 37, C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                end

                surface.SetDrawColor(sel and C.gold or (hov and Color(148, 138, 102) or C.line))
                surface.DrawOutlinedRect(0, 0, w, h, sel and 2 or 1)
                if sel or hov then drawBrackets(0, 0, w, h, 9, sel and C.goldHi or C.gold) end
            end
            card.DoClick = function()
                playUI("ui_click")
                selectedMap = m
                btnDeploy:SetEnabled(isAdm)
            end
            card.DoDoubleClick = function()
                if not isAdm then return end
                f._silentClose = true
                playUI("raid_start")
                selectedMap = m
                sendAdmin("start_raid", m)
                f:Close()
            end
        end

        local rows = math.ceil(#filtered / cols)
        mapCanvas:SetTall(math.max(120, rows * (cardH + gap)))
    end

    f:Refresh()
end

hook.Add("PopulateToolMenu", "ZDF_Ext_ToolMenu", function()
    spawnmenu.AddToolMenuOption("Utilities", "GTarkov", "ZDF_Ext_Settings", "Настройки вылазок", "", "", function(panel)
        panel:Help("Режим потерь при смерти: 0 = без потерь, 1 = мягкий (рюкзак), 2 = хардкор (всё из рейда, схрон цел).")
        panel:NumSlider("Режим потерь (0/1/2)", "zdf_raid_death_mode", 0, 2, 0)
        panel:CheckBox("Не сбрасывать деньги в хардкоре", "zdf_raid_keep_money")
        panel:CheckBox("Сбрасывать лут-сумку при смерти", "zdf_raid_drop_bag")
        panel:NumSlider("Таймер вылазки (сек)", "zdf_raid_timer", 0, 2400, 0)
        panel:NumSlider("Время эвакуации (сек)", "zdf_raid_extract_time", 2, 20, 0)
        panel:NumSlider("Множитель лута", "zdf_raid_loot_mult", 0.3, 3.0, 1)
        panel:NumSlider("Плотность зомби", "zdf_raid_enemy_density", 0, 3.0, 1)
        panel:NumSlider("HP зомби (множитель)", "zdf_raid_enemy_hp", 0.5, 4.0, 1)
        panel:NumSlider("Порог перегруза (кг)", "zdf_weight_soft", 10, 80, 0)
        panel:NumSlider("Макс. вес (кг)", "zdf_weight_max", 20, 120, 0)
        panel:CheckBox("DOF-размытие живой карты в меню", "zdf_menu_blur")
        panel:CheckBox("Дым и летающая пыль в меню", "zdf_menu_fx")
        panel:CheckBox("Музыка главного меню (Geneburn OST)", "zdf_menu_music")
        panel:NumSlider("Громкость музыки меню", "zdf_menu_music_vol", 0, 1, 2)
        panel:TextEntry("Карта-бункер", "zdf_bunker_map")
        panel:Button("Открыть терминал вылазок", "zdf_raid_menu")
        panel:Button("Открыть инвентарь / схрон", "zdf_inventory")
        panel:Button("Поставить точку эвакуации здесь", "zdf_extract_place")
        panel:Button("Поставить терминал бункера здесь", "zdf_bunker_terminal_place")
        panel:Button("Тест экрана: Выжил", "zdf_test_raid_end survived")
        panel:Button("Тест экрана: K.I.A.", "zdf_test_raid_end kia")
    end)
end)

net.Receive("ZDF_Ext_OpenRaidUI", E.OpenRaidUI)

local raidKeyDownM = false
hook.Remove("PlayerButtonDown", "ZDF_Ext_RaidKey")
hook.Add("Think", "ZDF_Ext_RaidKeyThink", function()
    local down = input.IsKeyDown(KEY_M)
    if down and not raidKeyDownM then
        raidKeyDownM = true
        local ply = LocalPlayer()
        if IsValid(ply)
           and not gui.IsGameUIVisible()
           and not vgui.CursorVisible()
           and not ply:IsTyping()
           and not IsValid(vgui.GetKeyboardFocus()) then
            E.OpenRaidUI()
        end
    elseif not down and raidKeyDownM then
        raidKeyDownM = false
    end
end)
