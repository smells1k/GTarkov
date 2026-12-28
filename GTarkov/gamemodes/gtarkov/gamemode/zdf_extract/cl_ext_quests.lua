if not CLIENT then return end
-- ============================================================
--  GTarkov: Клиентский интерфейс побочных квестов EFT
--  Вкладка ЗАДАЧИ, HUD-трекер, 3D-точки [E], тосты, бейджи
-- ============================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local Q = E.Quests
E.QuestsUI = E.QuestsUI or {}
local QUI = E.QuestsUI

local cvQuestHud = CreateClientConVar("zdf_quest_hud", "1", true, false, "Показывать мини-трекер задач в рейде (0/1)")

-- ── Состояние вкладки и рейда ──
local selTrader = "all"
local selFilter = "all"    -- "all" | "active" | "available" | "completed"
local selQuestId = nil
local listScroll, listScrollMax = 0, 0
local detScroll, detScrollMax = 0, 0

local hitTraders = {}
local hitFilters = {}
local hitCards = {}
local hitBtns = {}
local listClipRect = nil
local detClipRect = nil

local activeSpots = {}     -- { { id, qid, objIdx, label, kind, pos } }
local holdState = { spotId = 0, frac = 0, at = 0 }
local toasts = E._QuestToasts or {}          -- { { title, sub, kind, t0, dur } }
E._QuestToasts = toasts

local COL = {
    bgDark   = Color(12, 13, 12, 232),
    panel    = Color(17, 19, 18, 240),
    panelHi  = Color(24, 27, 25, 248),
    card     = Color(20, 22, 21, 242),
    cardSel  = Color(36, 40, 34, 252),
    cardHov  = Color(28, 32, 28, 248),
    edge     = Color(58, 62, 56, 220),
    edgeHi   = Color(168, 152, 108, 220),
    gold     = Color(224, 194, 122),
    text     = Color(228, 228, 218),
    sub      = Color(156, 160, 148),
    dim      = Color(108, 112, 104),
    green    = Color(122, 206, 132),
    greenBg  = Color(30, 62, 34, 235),
    amber    = Color(238, 194, 88),
    amberBg  = Color(64, 50, 18, 235),
    blue     = Color(118, 182, 228),
    red      = Color(224, 92, 82),
    btnAcc   = Color(48, 72, 42, 245),
    btnAccHv = Color(62, 98, 52, 250),
    btnTurn  = Color(74, 62, 30, 245),
    btnTurnH = Color(104, 86, 40, 250),
    btnDone  = Color(54, 96, 48, 250),
    btnDoneH = Color(76, 132, 66, 255),
}

local SPOT_COLOR = {
    item   = Color(242, 202, 92),
    marker = Color(248, 148, 64),
    intel  = Color(116, 198, 248),
    radio  = Color(142, 214, 196),
    bio    = Color(122, 232, 142),
    note   = Color(224, 208, 148),
}

local function inRect(r, mx, my)
    return r and mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h
end

local function fitText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local chars = {}
    local i, len = 1, #txt
    while i <= len do
        local b = string.byte(txt, i)
        local step = (b >= 240 and 4) or (b >= 224 and 3) or (b >= 192 and 2) or 1
        chars[#chars + 1] = string.sub(txt, i, i + step - 1)
        i = i + step
    end
    local lo, hi = 1, #chars
    local best = ""
    while lo <= hi do
        local mid = math.floor((lo + hi) * 0.5)
        local sub = table.concat(chars, "", 1, mid) .. "..."
        if surface.GetTextSize(sub) <= maxW then
            best = sub
            lo = mid + 1
        else
            hi = mid - 1
        end
    end
    return best ~= "" and best or "..."
end

local function wrapText(txt, font, maxW)
    surface.SetFont(font)
    local words = string.Explode(" ", tostring(txt or ""))
    local lines, cur = {}, ""
    for _, w in ipairs(words) do
        local cand = (cur == "") and w or (cur .. " " .. w)
        if surface.GetTextSize(cand) <= maxW then
            cur = cand
        else
            if cur ~= "" then lines[#lines + 1] = cur end
            cur = w
        end
    end
    if cur ~= "" then lines[#lines + 1] = cur end
    return lines
end

local function drawBox(x, y, w, h, bg, edge)
    surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a or 255)
    surface.DrawRect(x, y, w, h)
    if edge then
        surface.SetDrawColor(edge.r, edge.g, edge.b, edge.a or 255)
        surface.DrawOutlinedRect(x, y, w, h)
    end
end

-- ── Net-приёмники ──
net.Receive("ZDF_Ext_QuestSpots", function()
    local n = net.ReadUInt(6)
    activeSpots = {}
    for i = 1, n do
        activeSpots[i] = {
            id = net.ReadUInt(16),
            qid = net.ReadString(),
            objIdx = net.ReadUInt(6),
            label = net.ReadString(),
            kind = net.ReadString(),
            pos = net.ReadVector(),
        }
    end
end)

net.Receive("ZDF_Ext_QuestHold", function()
    local sid = net.ReadUInt(16)
    local frac = net.ReadFloat()
    holdState.spotId = sid
    holdState.frac = math.Clamp(frac, 0, 1)
    holdState.at = RealTime()
end)

local QUEST_TOAST_SOUND = {
    accept  = "quest_accept",
    subtask = "quest_subtask",
    ready   = "quest_complete",
    done    = "quest_finished",
    fail    = "quest_fail",
}

net.Receive("ZDF_Ext_QuestToast", function()
    local title = net.ReadString()
    local sub = net.ReadString()
    local kind = net.ReadString()
    toasts[#toasts + 1] = { title = title, sub = sub, kind = kind, t0 = RealTime(), dur = (kind == "lvl" or kind == "done" or kind == "fail" or kind == "ready") and 4.4 or 3.4 }
    if #toasts > 4 then table.remove(toasts, 1) end
    local sk = QUEST_TOAST_SOUND[kind]
    if sk and E.PlayUISound then
        E.PlayUISound(sk)
    end
end)

-- ── Бейдж для вкладки и нижнего бара хаба ──
function QUI.GetBadgeInfo()
    local prof = E.ClientState and E.ClientState.prof or nil
    if not prof or not Q then return 0, 0 end
    local avail, _, ready = Q.GetSummaryCounts(prof)
    return avail, ready
end

local function statusLabel(st, minLvl)
    if st == "ready" then return "СДАТЬ!", COL.amber, COL.amberBg end
    if st == "active" then return "АКТИВЕН", COL.green, COL.greenBg end
    if st == "available" then return "ДОСТУПЕН", COL.blue, Color(24, 42, 58, 230) end
    if st == "completed" then return "ВЫПОЛНЕНО", COL.dim, Color(28, 30, 28, 210) end
    return "УР. " .. (minLvl or 1), COL.dim, Color(28, 28, 28, 210)
end

-- В схроне/бункере доступен весь список контрактов, в рейде — только взятые
local function IsSafeNow()
    if E.IsSafeHub and E.IsSafeHub(LocalPlayer()) then return true end
    if E.IsPlayerInHub and E.IsPlayerInHub(LocalPlayer()) then return true end
    if E.IsBunkerMap and E.IsBunkerMap() then return true end
    return false
end

local function getFilteredQuests(prof)
    local out = {}
    local lockedCnt = 0
    local safe = IsSafeNow()
    local orderW = { ready = 1, active = 2, available = 3, locked = 4, completed = 5 }
    for _, q in ipairs(Q.LIST) do
        if selTrader == "all" or q.trader == selTrader then
            local st = Q.GetStatus(prof, q)
            if st == "locked" then
                -- По Таркову: недоступные задания скрыты, пока не выполнены требуемые квесты и уровень!
                lockedCnt = lockedCnt + 1
            else
                local ok
                if not safe then
                    -- В рейде: только то, что игрок реально взял (активно или к сдаче)
                    ok = (st == "active" or st == "ready")
                else
                    ok = (selFilter == "all")
                        or (selFilter == "active" and (st == "active" or st == "ready"))
                        or (selFilter == "available" and st == "available")
                        or (selFilter == "completed" and st == "completed")
                end
                if ok then
                    out[#out + 1] = { def = q, status = st, w = orderW[st] or 9 }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.w ~= b.w then return a.w < b.w end
        if (a.def.minLvl or 1) ~= (b.def.minLvl or 1) then return (a.def.minLvl or 1) < (b.def.minLvl or 1) end
        return a.def.name < b.def.name
    end)
    return out, lockedCnt
end

-- ── Вкладка «ЗАДАЧИ» внутри ZDF_TarkovScreen (1920x1080 virtual coord) ──
function QUI.DrawTab(prof, mx, my, scX, scY, scS)
    hitTraders, hitFilters, hitCards, hitBtns = {}, {}, {}, {}
    local X = scX or function(v) return v end
    local Y = scY or function(v) return v end
    local S = scS or function(v) return v end

    if not prof or not Q then return end
    local inSafeHub = IsSafeNow()
    if not inSafeHub then
        selFilter = "active"   -- в рейде фильтры схрона не работают
    end
    local xp = math.max(0, tonumber(prof.xp) or 0)
    local lvl, inLvl, span, pct = Q.GetLevelFromXP(xp)
    local avail, active, ready, done = Q.GetSummaryCounts(prof)
    if not inSafeHub then avail = 0 end   -- «ДОСТУПНО» — информация схрона
    local discPct = math.Round(Q.GetRepDiscount(prof) * 100)

    -- ── Верхняя полоса уровня ЧВК и статистики контрактов ──
    local bx, by, bw, bh = X(24), Y(62), S(1872), S(62)
    drawBox(bx, by, bw, bh, COL.panel, COL.edge)
    surface.SetDrawColor(COL.gold.r, COL.gold.g, COL.gold.b, 180)
    surface.DrawRect(bx, by, S(4), bh)

    draw.SimpleText("УР. " .. lvl, "ZDFTI.Big", bx + S(18), by + bh * 0.36, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    draw.SimpleText("ОПЕРАТИВНИК ЧВК", "ZDFTI.Small", bx + S(18), by + bh * 0.72, COL.sub, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    -- Полоса XP
    local px, py, pw, ph = bx + S(190), by + S(26), S(540), S(12)
    drawBox(px, py, pw, ph, Color(8, 10, 9, 250), Color(52, 56, 50, 220))
    surface.SetDrawColor(COL.gold.r, COL.gold.g, COL.gold.b, 220)
    surface.DrawRect(px + 1, py + 1, math.floor((pw - 2) * pct), ph - 2)
    draw.SimpleText(string.format("ОПЫТ: %s / %s XP", string.Comma(inLvl), string.Comma(span)), "ZDFTI.Item", px, py - S(14), COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText(string.format("ВСЕГО: %s XP", string.Comma(xp)), "ZDFTI.Item", px + pw, py - S(14), COL.sub, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

    -- Сводка справа
    local stats = {
        { lbl = "ВЫПОЛНЕНО", val = done .. "/" .. #Q.LIST, col = COL.green },
        { lbl = "В РАБОТЕ",  val = tostring(active), col = COL.text },
        { lbl = "К СДАЧЕ",   val = tostring(ready), col = ready > 0 and COL.amber or COL.dim },
        { lbl = "ДОСТУПНО",  val = tostring(avail), col = avail > 0 and COL.blue or COL.dim },
        { lbl = "СКИДКА РЕП.", val = "-" .. discPct .. "%", col = discPct > 0 and COL.gold or COL.sub },
    }
    local sx0 = bx + bw - S(26)
    for i = #stats, 1, -1 do
        local st = stats[i]
        local sw = S(162)
        sx0 = sx0 - sw
        draw.SimpleText(st.lbl, "ZDFTI.Small", sx0 + sw, by + S(16), COL.sub, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        draw.SimpleText(st.val, "ZDFTI.Mid", sx0 + sw, by + S(41), st.col, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    -- ── 3 колонки: Торговцы (310) | Список квестов (660) | Карточка (878) ──
    local cy = Y(138)
    local ch = Y(998) - cy

    -- 1. Левая колонка: Торговцы + фильтры статуса
    local lx, lw = X(24), S(308)
    drawBox(lx, cy, lw, ch, COL.panel, COL.edge)
    draw.SimpleText("ТОРГОВЦЫ", "ZDFTI.Small", lx + S(14), cy + S(16), COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local ty = cy + S(34)
    local function drawTraderRow(id, name, role, tag, col, avCnt, rdCnt, repTxt)
        local rh = S(58)
        local r = { id = id, x = lx + S(8), y = ty, w = lw - S(16), h = rh }
        hitTraders[#hitTraders + 1] = r
        local on = (selTrader == id)
        local hov = inRect(r, mx, my)
        drawBox(r.x, r.y, r.w, r.h, on and COL.cardSel or (hov and COL.cardHov or COL.card), on and COL.edgeHi or COL.edge)
        surface.SetDrawColor(col.r, col.g, col.b, on and 255 or 180)
        surface.DrawRect(r.x, r.y, S(4), r.h)
        draw.SimpleText(name, "ZDFTI.Mid", r.x + S(14), r.y + S(19), on and color_white or COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(role .. (repTxt and (" • " .. repTxt) or ""), "ZDFTI.Small", r.x + S(14), r.y + S(40), COL.sub, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local bxBadge = r.x + r.w - S(10)
        if rdCnt > 0 then
            drawBox(bxBadge - S(26), r.y + S(10), S(26), S(18), COL.amberBg, COL.amber)
            draw.SimpleText(tostring(rdCnt), "ZDFTI.Small", bxBadge - S(13), r.y + S(19), COL.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            bxBadge = bxBadge - S(32)
        end
        if avCnt > 0 then
            drawBox(bxBadge - S(26), r.y + S(10), S(26), S(18), Color(22, 46, 26, 240), COL.green)
            draw.SimpleText("+" .. avCnt, "ZDFTI.Small", bxBadge - S(13), r.y + S(19), COL.green, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        ty = ty + rh + S(6)
    end

    drawTraderRow("all", "Все торговцы", "Все контракты (" .. #Q.LIST .. ")", "ВСЕ", COL.gold, avail, ready, nil)
    for _, tr in ipairs(Q.TRADERS) do
        local av, rd = 0, 0
        for _, q in ipairs(Q.LIST) do
            if q.trader == tr.id then
                local st = Q.GetStatus(prof, q)
                if st == "available" then
                    if inSafeHub then av = av + 1 end
                elseif st == "ready" then rd = rd + 1 end
            end
        end
        local rep = Q.GetTraderRep(prof, tr.id)
        drawTraderRow(tr.id, tr.name, tr.role, tr.tag, tr.col, av, rd, string.format("РЕП %.2f", rep))
    end

    -- Фильтры статуса внизу левой колонки
    local fy = ty + S(14)
    draw.SimpleText("ФИЛЬТР СТАТУСА", "ZDFTI.Small", lx + S(14), fy, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    fy = fy + S(16)
    local flts
    if inSafeHub then
        flts = {
            { id = "all",       lbl = "Все задания" },
            { id = "active",    lbl = "В процессе / К сдаче" },
            { id = "available", lbl = "Доступные к взятию" },
            { id = "completed", lbl = "Выполненные" },
        }
    else
        flts = {
            { id = "active",    lbl = "ВЗЯТЫЕ ЗАДАНИЯ" },
        }
    end
    for _, f in ipairs(flts) do
        local fr = { id = f.id, x = lx + S(10), y = fy, w = lw - S(20), h = S(34) }
        hitFilters[#hitFilters + 1] = fr
        local on = (selFilter == f.id)
        local hov = inRect(fr, mx, my)
        drawBox(fr.x, fr.y, fr.w, fr.h, on and COL.cardSel or (hov and COL.cardHov or COL.bgDark), on and COL.edgeHi or COL.edge)
        draw.SimpleText(f.lbl, "ZDFTI.Item", fr.x + S(12), fr.y + fr.h * 0.5, on and COL.gold or COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        fy = fy + S(40)
    end

    -- 2. Средняя колонка: Список карточек квестов
    local mx0, mw = lx + lw + S(12), S(664)
    drawBox(mx0, cy, mw, ch, COL.panel, COL.edge)
    draw.SimpleText("ПОБОЧНЫЕ КОНТРАКТЫ", "ZDFTI.Small", mx0 + S(14), cy + S(16), COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local list, lockedCnt = getFilteredQuests(prof)
    local needSel = true
    for _, e in ipairs(list) do if e.def.id == selQuestId then needSel = false; break end end
    if needSel then selQuestId = list[1] and list[1].def.id or nil end

        local lcx, lcy, lcw, lch = mx0 + S(6), cy + S(32), mw - S(12), ch - S(38)
    listClipRect = { x = lcx, y = lcy, w = lcw, h = lch }
    local cardH, cardGap = S(78), S(6)
    local totalH = #list * (cardH + cardGap) + (lockedCnt > 0 and S(40) or 0)
    listScrollMax = math.max(0, totalH - lch + S(10))
    listScroll = math.Clamp(listScroll, 0, listScrollMax)

    render.SetScissorRect(lcx, lcy, lcx + lcw, lcy + lch, true)
    local iy = lcy - listScroll
    for _, entry in ipairs(list) do
        local q = entry.def
        local st = entry.status
        local tr = Q.TRADER_BY_ID[q.trader]
        local r = { id = q.id, x = lcx + S(2), y = iy, w = lcw - S(8), h = cardH }
        if iy + cardH >= lcy and iy <= lcy + lch then
            hitCards[#hitCards + 1] = r
            local on = (selQuestId == q.id)
            local hov = inRect(r, mx, my) and inRect(listClipRect, mx, my)
            drawBox(r.x, r.y, r.w, r.h, on and COL.cardSel or (hov and COL.cardHov or COL.card), on and COL.edgeHi or (st == "ready" and COL.amber or COL.edge))
            if tr then
                surface.SetDrawColor(tr.col.r, tr.col.g, tr.col.b, on and 255 or 190)
                surface.DrawRect(r.x, r.y, S(4), r.h)
            end

            local qs = prof.quests and prof.quests[q.id]
            local star = (qs and qs.tracked) and "★ " or ""
            draw.SimpleText(fitText(star .. q.name, "ZDFTI.Mid", r.w - S(150)), "ZDFTI.Mid", r.x + S(14), r.y + S(19),
                st == "completed" and COL.sub or (on and color_white or COL.text), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            local stTxt, stCol, stBg = statusLabel(st, q.minLvl)
            local bwTag = S(106)
            drawBox(r.x + r.w - bwTag - S(8), r.y + S(8), bwTag, S(22), stBg, stCol)
            draw.SimpleText(stTxt, "ZDFTI.Small", r.x + r.w - bwTag * 0.5 - S(8), r.y + S(19), stCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            draw.SimpleText((tr and tr.name or q.trader) .. "  •  +" .. string.Comma(q.rewards.cash or 0) .. " ₽  •  +" .. string.Comma(q.rewards.xp or 0) .. " XP",
                "ZDFTI.Small", r.x + S(14), r.y + S(42), COL.sub, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            -- Суммарный прогресс-бар
            local doneSum, needSum = 0, 0
            for i, o in ipairs(q.objs) do
                local n = o.need or 1
                needSum = needSum + n
                local p = (st == "completed") and n or Q.GetObjProgress(prof, q.id, i)
                doneSum = doneSum + math.min(n, p)
            end
            local frac = needSum > 0 and math.Clamp(doneSum / needSum, 0, 1) or 0
            local pxB, pyB, pwB, phB = r.x + S(14), r.y + S(58), r.w - S(28), S(8)
            drawBox(pxB, pyB, pwB, phB, Color(8, 10, 9, 240))
            local barCol = (st == "completed") and COL.dim or (st == "ready" and COL.amber or COL.green)
            surface.SetDrawColor(barCol.r, barCol.g, barCol.b, 225)
            surface.DrawRect(pxB, pyB, math.floor(pwB * frac), phB)
        end
        iy = iy + cardH + cardGap
    end
    if lockedCnt > 0 then
        drawBox(lcx + S(2), iy + S(2), lcw - S(8), S(32), Color(20, 22, 20, 210), COL.edge)
        draw.SimpleText("Ещё закрытых контрактов (откроются после текущих и уровня): " .. lockedCnt, "ZDFTI.Small", lcx + lcw * 0.5, iy + S(18), COL.sub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    if #list == 0 then
        draw.SimpleText(lockedCnt > 0 and "Новые контракты откроются после выполнения текущих" or "Нет контрактов под выбранный фильтр", "ZDFTI.Mid", lcx + lcw * 0.5, lcy + S(80), COL.sub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    render.SetScissorRect(0, 0, 0, 0, false)

    -- 3. Правая колонка: Подробности выбранного квеста
    local rx, rw = mx0 + mw + S(12), X(1896) - (mx0 + mw + S(12))
    drawBox(rx, cy, rw, ch, COL.panel, COL.edge)
    local qdef = selQuestId and Q.BY_ID[selQuestId] or nil
    if not qdef then
        draw.SimpleText("Выберите контракт слева", "ZDFTI.Big", rx + rw * 0.5, cy + ch * 0.5, COL.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        return
    end

    local st = Q.GetStatus(prof, qdef)
    local tr = Q.TRADER_BY_ID[qdef.trader]
    local stTxt, stCol, stBg = statusLabel(st, qdef.minLvl)

    local dy = cy + S(18)
    draw.SimpleText(tr and string.upper(tr.name) or "", "ZDFTI.Small", rx + S(22), dy, tr and tr.col or COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    drawBox(rx + rw - S(132), dy - S(12), S(112), S(24), stBg, stCol)
    draw.SimpleText(stTxt, "ZDFTI.Small", rx + rw - S(76), dy, stCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    dy = dy + S(28)

    draw.SimpleText(fitText(qdef.name, "ZDFTI.Big", rw - S(44)), "ZDFTI.Big", rx + S(22), dy, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    dy = dy + S(28)

    -- Линия разделителя
    surface.SetDrawColor(COL.edge.r, COL.edge.g, COL.edge.b, 200)
    surface.DrawRect(rx + S(22), dy, rw - S(44), 1)
    dy = dy + S(14)

    -- Прокручиваемая средняя область деталей
    local detTop = dy
    local footerH = S(78)
    local detH = (cy + ch - footerH) - detTop
    detClipRect = { x = rx + S(4), y = detTop, w = rw - S(8), h = detH }
    render.SetScissorRect(detClipRect.x, detClipRect.y, detClipRect.x + detClipRect.w, detClipRect.y + detClipRect.h, true)
    local curY = detTop - detScroll

    -- Описание
    local dLines = wrapText(qdef.desc, "ZDFTI.Item", rw - S(48))
    for _, line in ipairs(dLines) do
        draw.SimpleText(line, "ZDFTI.Item", rx + S(22), curY, COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        curY = curY + S(20)
    end
    curY = curY + S(14)

    -- Требования к открытию (если заблокирован)
    if st == "locked" then
        local reqs = {}
        if (qdef.minLvl or 1) > (lvl or 1) then reqs[#reqs + 1] = "Уровень ЧВК " .. qdef.minLvl end
        if qdef.req then
            for _, rqId in ipairs(qdef.req) do
                local rqDef = Q.BY_ID[rqId]
                local rqSt = rqDef and Q.GetStatus(prof, rqDef) or "locked"
                if rqSt ~= "completed" then reqs[#reqs + 1] = "Выполнить «" .. (rqDef and rqDef.name or rqId) .. "»" end
            end
        end
        drawBox(rx + S(20), curY, rw - S(40), S(42), Color(48, 22, 20, 220), COL.red)
        draw.SimpleText(fitText("ТРЕБУЕТСЯ: " .. table.concat(reqs, ", "), "ZDFTI.Small", rw - S(62)), "ZDFTI.Small", rx + S(32), curY + S(21), Color(248, 178, 170), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        curY = curY + S(54)
    end

    -- Цели
    draw.SimpleText("ЦЕЛИ ЗАДАНИЯ", "ZDFTI.Small", rx + S(22), curY, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    curY = curY + S(22)
    for i, obj in ipairs(qdef.objs) do
        local need = obj.need or 1
        local cur = (st == "completed") and need or Q.GetObjProgress(prof, qdef.id, i)
        local isDoneObj = (cur >= need)
        local oh = (obj.type == "turn_in" and st == "active" and not isDoneObj) and S(64) or S(48)
        drawBox(rx + S(20), curY, rw - S(40), oh, isDoneObj and Color(22, 42, 24, 210) or COL.card, isDoneObj and COL.green or COL.edge)
        draw.SimpleText(fitText(obj.text, "ZDFTI.Item", rw - S(160)), "ZDFTI.Item", rx + S(34), curY + S(16),
            isDoneObj and COL.green or COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(cur .. " / " .. need, "ZDFTI.Mid", rx + rw - S(34), curY + S(16),
            isDoneObj and COL.green or COL.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

        local opw = rw - S(68)
        drawBox(rx + S(34), curY + S(32), opw, S(6), Color(8, 10, 9, 250))
        surface.SetDrawColor(isDoneObj and COL.green or COL.amber)
        surface.DrawRect(rx + S(34), curY + S(32), math.floor(opw * math.Clamp(cur / need, 0, 1)), S(6))

        -- Кнопка ПЕРЕДАТЬ для turn_in (СТРОГО вне рейда!)
        if obj.type == "turn_in" and st == "active" and not isDoneObj then
            local have = Q.CountOwnedItem(prof, obj.itemId)
            local canTurn = inSafeHub and (have > 0)
            local btnW, btnH = S(168), S(22)
            local bxT, byT = rx + rw - S(34) - btnW, curY + S(40)
            local rBtn = { action = "turn_in", qid = qdef.id, objIdx = i, x = bxT, y = byT, w = btnW, h = btnH, disabled = (not canTurn) }
            if inRect(detClipRect, mx, my) then hitBtns[#hitBtns + 1] = rBtn end
            local hv = inRect(rBtn, mx, my) and canTurn
            drawBox(bxT, byT, btnW, btnH, canTurn and (hv and COL.btnTurnH or COL.btnTurn) or Color(32, 32, 32, 220), canTurn and COL.amber or COL.edge)
            draw.SimpleText(not inSafeHub and "СДАЧА ВНЕ РЕЙДА" or (have > 0 and ("ПЕРЕДАТЬ (" .. math.min(need - cur, have) .. ")") or "НЕТ В СХРОНЕ"),
                "ZDFTI.Small", bxT + btnW * 0.5, byT + btnH * 0.5, canTurn and color_white or COL.dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("В наличии: " .. have, "ZDFTI.Small", rx + S(34), byT + btnH * 0.5, have > 0 and COL.green or COL.sub, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        curY = curY + oh + S(8)
    end

    -- Награды
    curY = curY + S(12)
    draw.SimpleText("НАГРАДЫ ЗА ВЫПОЛНЕНИЕ", "ZDFTI.Small", rx + S(22), curY, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    curY = curY + S(24)
    local rew = qdef.rewards or {}
    local chips = {
        { txt = "+" .. E.FormatMoney(rew.cash or 0), col = COL.gold },
        { txt = "+" .. string.Comma(rew.xp or 0) .. " XP", col = COL.blue },
        { txt = string.format("+%.2f РЕП (%s)", rew.rep or 0, tr and tr.tag or ""), col = tr and tr.col or COL.green },
    }
    local cxR = rx + S(20)
    for _, chp in ipairs(chips) do
        surface.SetFont("ZDFTI.Item")
        local cw = surface.GetTextSize(chp.txt) + S(24)
        drawBox(cxR, curY, cw, S(30), COL.card, chp.col)
        draw.SimpleText(chp.txt, "ZDFTI.Item", cxR + cw * 0.5, curY + S(15), chp.col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        cxR = cxR + cw + S(8)
    end
    curY = curY + S(40)

    if istable(rew.items) then
        for _, ri in ipairs(rew.items) do
            local d = E.GetDef and E.GetDef(ri.id) or nil
            local nm = (d and d.name or ri.id) .. ((ri.amt or 1) > 1 and (" ×" .. ri.amt) or "")
            local isSpecial = (d and (d.cat == "pouch" or d.cat == "case"))
            drawBox(rx + S(20), curY, rw - S(40), S(32), isSpecial and Color(46, 38, 18, 225) or COL.card, isSpecial and COL.gold or COL.edge)
            draw.SimpleText("• " .. nm, "ZDFTI.Item", rx + S(34), curY + S(16), isSpecial and COL.gold or COL.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if isSpecial then
                draw.SimpleText(d.cat == "pouch" and "ПОДСУМОК" or "КЕЙС", "ZDFTI.Small", rx + rw - S(34), curY + S(16), COL.gold, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
            curY = curY + S(38)
        end
    end

    detScrollMax = math.max(0, (curY + detScroll) - (detTop + detH) + S(18))
    detScroll = math.Clamp(detScroll, 0, detScrollMax)
    render.SetScissorRect(0, 0, 0, 0, false)

    -- ── Нижняя панель действий ──
    local fyB = cy + ch - footerH + S(10)
    surface.SetDrawColor(COL.edge.r, COL.edge.g, COL.edge.b, 200)
    surface.DrawRect(rx + S(20), fyB - S(10), rw - S(40), 1)
    if st == "available" then
        if not inSafeHub then
            drawBox(rx + S(20), fyB, rw - S(40), S(52), Color(34, 24, 24, 225), COL.red)
            draw.SimpleText("ПРИНЯТИЕ ЗАДАНИЙ ТОЛЬКО ВНЕ РЕЙДА (В БУНКЕРЕ / МЕНЮ)", "ZDFTI.Small", rx + rw * 0.5, fyB + S(26), Color(242, 168, 162), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        else
            local r = { action = "accept", qid = qdef.id, x = rx + S(20), y = fyB, w = rw - S(40), h = S(52) }
            hitBtns[#hitBtns + 1] = r
            local hv = inRect(r, mx, my)
            drawBox(r.x, r.y, r.w, r.h, hv and COL.btnAccHv or COL.btnAcc, COL.green)
            draw.SimpleText("ПРИНЯТЬ ЗАДАНИЕ", "ZDFTI.Mid", r.x + r.w * 0.5, r.y + r.h * 0.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    elseif st == "ready" then
        if not inSafeHub then
            drawBox(rx + S(20), fyB, rw - S(40), S(52), Color(34, 28, 18, 225), COL.amber)
            draw.SimpleText("СДАЧА И НАГРАДА ТОЛЬКО ВНЕ РЕЙДА (ЭВАКУИРУЙТЕСЬ В БУНКЕР)", "ZDFTI.Small", rx + rw * 0.5, fyB + S(26), COL.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        else
            local r = { action = "complete", qid = qdef.id, x = rx + S(20), y = fyB, w = rw - S(40), h = S(52) }
            hitBtns[#hitBtns + 1] = r
            local hv = inRect(r, mx, my)
            drawBox(r.x, r.y, r.w, r.h, hv and COL.btnDoneH or COL.btnDone, COL.amber)
            draw.SimpleText("ЗАВЕРШИТЬ И ПОЛУЧИТЬ НАГРАДУ", "ZDFTI.Mid", r.x + r.w * 0.5, r.y + r.h * 0.5, COL.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    elseif st == "active" then
        local qs = prof.quests and prof.quests[qdef.id]
        local trk = qs and qs.tracked
        local r = { action = "track", qid = qdef.id, x = rx + S(20), y = fyB, w = rw - S(40), h = S(52) }
        hitBtns[#hitBtns + 1] = r
        local hv = inRect(r, mx, my)
        drawBox(r.x, r.y, r.w, r.h, hv and COL.cardSel or COL.card, trk and COL.gold or COL.edge)
        draw.SimpleText(trk and "★ ОТСЛЕЖИВАЕТСЯ В HUD  (НАЖМИТЕ ЧТОБЫ СКРЫТЬ)" or "☆ ОТСЛЕЖИВАТЬ В HUD РЕЙДА",
            "ZDFTI.Mid", r.x + r.w * 0.5, r.y + r.h * 0.5, trk and COL.gold or COL.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    elseif st == "completed" then
        drawBox(rx + S(20), fyB, rw - S(40), S(52), Color(20, 26, 20, 220), COL.edge)
        draw.SimpleText("✓ КОНТРАКТ ВЫПОЛНЕН", "ZDFTI.Mid", rx + rw * 0.5, fyB + S(26), COL.green, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        drawBox(rx + S(20), fyB, rw - S(40), S(52), Color(28, 22, 22, 220), COL.edge)
        draw.SimpleText("НЕДОСТУПЕН — ВЫПОЛНИТЕ ТРЕБОВАНИЯ ВЫШЕ", "ZDFTI.Small", rx + rw * 0.5, fyB + S(26), COL.sub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

function QUI.OnMousePressed(mx, my)
    for _, r in ipairs(hitTraders) do
        if inRect(r, mx, my) then
            selTrader = r.id
            listScroll, detScroll = 0, 0
            if E.PlayUISound then E.PlayUISound("ui_click") end
            return true
        end
    end
    for _, r in ipairs(hitFilters) do
        if inRect(r, mx, my) then
            selFilter = r.id
            listScroll, detScroll = 0, 0
            if E.PlayUISound then E.PlayUISound("ui_click") end
            return true
        end
    end
    for _, r in ipairs(hitCards) do
        if inRect(r, mx, my) then
            selQuestId = r.id
            detScroll = 0
            if E.PlayUISound then E.PlayUISound("ui_click") end
            return true
        end
    end
    for _, b in ipairs(hitBtns) do
        if not b.disabled and inRect(b, mx, my) then
            if b.action == "accept" then
                net.Start("ZDF_Ext_QuestAccept"); net.WriteString(b.qid); net.SendToServer()
            elseif b.action == "turn_in" then
                net.Start("ZDF_Ext_QuestTurnIn"); net.WriteString(b.qid); net.WriteUInt(b.objIdx, 6); net.SendToServer()
            elseif b.action == "complete" then
                net.Start("ZDF_Ext_QuestComplete"); net.WriteString(b.qid); net.SendToServer()
            elseif b.action == "track" then
                net.Start("ZDF_Ext_QuestTrack"); net.WriteString(b.qid); net.SendToServer()
            end
            return true
        end
    end
    return false
end

function QUI.OnMouseWheeled(delta, mx, my)
    if inRect(listClipRect, mx, my) then
        listScroll = math.Clamp(listScroll - delta * 56, 0, listScrollMax)
        return true
    elseif inRect(detClipRect, mx, my) then
        detScroll = math.Clamp(detScroll - delta * 56, 0, detScrollMax)
        return true
    end
    return false
end

-- ── 3D-свечение активных квестовых точек в рейде ──
local spotMat = Material("sprites/light_glow02_add")
hook.Add("PostDrawTranslucentRenderables", "ZDF_Ext_QuestSpots3D", function(depth, sky)
    if depth or sky then return end
    if #activeSpots == 0 then return end
    if LocalPlayer():GetNWBool("ZDF_InHub", false) then return end
    local t = RealTime()
    render.SetMaterial(spotMat)
    for _, sp in ipairs(activeSpots) do
        local col = SPOT_COLOR[sp.kind] or COL.gold
        local pulse = 0.72 + 0.28 * math.sin(t * 3.5 + sp.id)
        local p = sp.pos + Vector(0, 0, 18 + math.sin(t * 2.2 + sp.id) * 4)
        render.DrawSprite(p, 38 * pulse, 38 * pulse, Color(col.r, col.g, col.b, math.floor(195 * pulse)))
        -- Кольцо на земле
        render.DrawBeam(sp.pos + Vector(0, 0, 2), sp.pos + Vector(0, 0, 62), 6, 0, 1, Color(col.r, col.g, col.b, 95))
    end
end)

-- ── HUD: 2D-маркеры точек [E], кольцо удержания, трекер (тосты рисуются в DrawOverlay!) ──
hook.Add("HUDPaint", "ZDF_Ext_QuestHUD", function()
    local ply = LocalPlayer()
    if not IsValid(ply) or not Q then return end
    if E.CV and E.CV.cleanHud and E.CV.cleanHud:GetBool() then return end
    local sw, sh = ScrW(), ScrH()
    local inHub = ply:GetNWBool("ZDF_InHub", false) or GetGlobalBool("ZDF_InBunkerMap", false)

    if inHub or not ply:Alive() then return end

    -- 2. 2D-маркеры квест-точек [E] в мире + кольцо удержания
    if #activeSpots > 0 then
        local myPos = ply:GetPos()
        for _, sp in ipairs(activeSpots) do
            local distU = myPos:Distance(sp.pos)
            local distM = math.max(1, math.floor(distU * 0.0254))
            local scr = (sp.pos + Vector(0, 0, 46)):ToScreen()
            if scr.visible then
                local col = SPOT_COLOR[sp.kind] or COL.gold
                local near = distU <= 125
                local sx, sy = math.Clamp(scr.x, 40, sw - 40), math.Clamp(scr.y, 40, sh - 40)
                local sz = near and 9 or 6
                surface.SetDrawColor(col.r, col.g, col.b, near and 255 or 210)
                draw.NoTexture()
                surface.DrawPoly({
                    { x = sx, y = sy - sz },
                    { x = sx + sz, y = sy },
                    { x = sx, y = sy + sz },
                    { x = sx - sz, y = sy },
                })
                local lbl = near and ("[E] " .. sp.label) or (sp.label .. " • " .. distM .. "м")
                draw.SimpleTextOutlined(lbl, "ZDF_Ext_Tiny", sx, sy - 16, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
            end
        end
        if holdState.spotId > 0 and (RealTime() - holdState.at) < 0.25 and holdState.frac > 0 then
            local bw, bh = 220, 14
            local bx, by = (sw - bw) * 0.5, sh * 0.62
            drawBox(bx, by, bw, bh, Color(10, 12, 11, 238), COL.amber)
            surface.SetDrawColor(COL.amber)
            surface.DrawRect(bx + 2, by + 2, math.floor((bw - 4) * holdState.frac), bh - 4)
            draw.SimpleTextOutlined("ВЫПОЛНЕНИЕ ЦЕЛИ... " .. math.floor(holdState.frac * 100) .. "%",
                "ZDF_Ext_Tiny", sw * 0.5, by - 12, COL.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
        end
    end

    -- 3. Компактный трекер задач справа под таймером рейда
    if not cvQuestHud:GetBool() then return end
    local prof = E.ClientState and E.ClientState.prof or nil
    if not prof then return end
    local tracked = {}
    for _, q in ipairs(Q.LIST) do
        local qs = prof.quests and prof.quests[q.id]
        if qs and qs.status == "active" and qs.tracked then
            tracked[#tracked + 1] = q
            if #tracked >= 3 then break end
        end
    end
    if #tracked == 0 then return end

    local tw = 248
    local rx, ry = sw - tw - 16, 90
    local lines = {}
    for _, q in ipairs(tracked) do
        local isReady = Q.IsAllObjsDone(prof, q)
        lines[#lines + 1] = { header = true, txt = q.name, col = isReady and COL.amber or COL.gold }
        for i, obj in ipairs(q.objs) do
            local cur = Q.GetObjProgress(prof, q.id, i)
            local need = obj.need or 1
            local doneObj = cur >= need
            lines[#lines + 1] = {
                header = false,
                txt = (doneObj and "✓ " or "• ") .. obj.text,
                cnt = cur .. "/" .. need,
                col = doneObj and COL.green or COL.text,
            }
        end
    end
    local bh = 22 + #lines * 16 + 6
    drawBox(rx, ry, tw, bh, Color(12, 14, 13, 210), Color(62, 66, 58, 200))
    surface.SetDrawColor(COL.gold.r, COL.gold.g, COL.gold.b, 220)
    surface.DrawRect(rx, ry, tw, 2)
    draw.SimpleText("АКТИВНЫЕ ЗАДАЧИ", "ZDF_Ext_Tiny", rx + 8, ry + 11, COL.gold, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    local ly = ry + 26
    for _, ln in ipairs(lines) do
        if ln.header then
            draw.SimpleText(fitText(ln.txt, "ZDF_Ext_Tiny", tw - 16), "ZDF_Ext_Tiny", rx + 8, ly, ln.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        else
            draw.SimpleText(fitText(ln.txt, "ZDF_Ext_Tiny", tw - 54), "ZDF_Ext_Tiny", rx + 12, ly, ln.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ln.cnt, "ZDF_Ext_Tiny", rx + tw - 8, ly, ln.col, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        ly = ly + 16
    end
end)
