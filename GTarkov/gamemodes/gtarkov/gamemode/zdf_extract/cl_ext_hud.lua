if SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

local uiFont = (E.TI and E.TI.FontName and E.TI.FontName()) or "Roboto"
surface.CreateFont("ZDF_Ext_Title",    { font = uiFont, size = 22, weight = 800, extended = true })
surface.CreateFont("ZDF_Ext_TimerBig", { font = uiFont, size = 34, weight = 900, extended = true })
surface.CreateFont("ZDF_Ext_TimerMed", { font = uiFont, size = 22, weight = 800, extended = true })
surface.CreateFont("ZDF_Ext_Big",      { font = uiFont, size = 18, weight = 700, extended = true })
surface.CreateFont("ZDF_Ext_Text",     { font = uiFont, size = 15, weight = 600, extended = true })
surface.CreateFont("ZDF_Ext_Small",    { font = uiFont, size = 12, weight = 600, extended = true })
surface.CreateFont("ZDF_Ext_Tiny",     { font = uiFont, size = 11, weight = 700, extended = true })

E.ClientState = E.ClientState or {
    prof = nil, weight = 0, wSoft = 25, wMax = 45, wZone = "ok", wLabel = "НОРМА",
    inBunker = E.IsBunkerMap(), deathMode = 2, container = nil,
}

-- inBunker раньше выставлялся ОДИН раз при загрузке Lua и не обновлялся: стартовал
-- в бункере — и в рейде считалось, что ты в хабе (отсюда схроновое в рейде и
-- заглушенный HUD пака). Держим признак живым: истина — NW-флаг игрока.
hook.Add("Think", "ZDF_Ext_RefreshInBunker", function()
    local st = E.ClientState
    if not st then return end
    local ply = LocalPlayer()
    local v = (IsValid(ply) and ply:GetNWBool("ZDF_InHub", false)) and true or false
    if st.inBunker ~= v then st.inBunker = v end
end)

E.Toasts = E.Toasts or {}
E.MagPackState = E.MagPackState or { active = false }

net.Receive("ZDF_Ext_MagPackState", function()
    local active = net.ReadBool()
    if active then
        E.MagPackState = {
            active  = true,
            magName = net.ReadString(),
            cal     = net.ReadString(),
            cur     = net.ReadUInt(10),
            max     = math.max(1, net.ReadUInt(10)),
        }
    else
        E.MagPackState = { active = false }
    end
end)

net.Receive("ZDF_Ext_Notify", function()
    local msg = net.ReadString()
    local isErr = net.ReadBool()
    E.Toasts[#E.Toasts + 1] = { msg = msg, err = isErr, expire = RealTime() + 4.2 }
    if #E.Toasts > 5 then table.remove(E.Toasts, 1) end
    chat.AddText(isErr and Color(255, 110, 95) or Color(200, 174, 120), "[Вылазка] ", color_white, msg)
end)

-- ═══ Предупреждение о низком здоровье (HUB-V5.9.6) ═══
-- После смерти в рейде HP принудительно падает к 35% и НЕ восстанавливается, поэтому игрок
-- выходит почти трупом, ловит ваншот от зомби и думает, что у него полный HP.
-- Порог предупреждения: меньше 60% от максимума.
E.LOW_HP_WARN = 0.60

-- Возвращает hp, maxHp, frac (0..1) или nil, если предупреждать не о чем
function E.LowHpWarnInfo()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return nil end
    local hp = math.max(0, ply:Health())
    local maxHp = math.max(1, ply:GetMaxHealth())
    local frac = hp / maxHp
    if frac >= (E.LOW_HP_WARN or 0.60) then return nil end
    return hp, maxHp, frac
end

-- Модалка «последнее предупреждение» с двумя кнопками: выходить всё равно / отмена.
-- onContinue вызывается ТОЛЬКО если игрок реально нажал «ВСЁ РАВНО ВЫХОДИТЬ».
function E.LowHpConfirm(onContinue)
    local hp, maxHp, frac = E.LowHpWarnInfo()
    if not hp then if onContinue then onContinue() end return end
    if IsValid(E._LowHpModal) then E._LowHpModal:Remove(); E._LowHpModal = nil end

    local scrW, scrH = ScrW(), ScrH()
    local w = math.min(620, scrW - 80)
    local h = 268
    local f = vgui.Create("EditablePanel")
    f:SetSize(w, h)
    f:SetPos(math.floor((scrW - w) * 0.5), math.floor((scrH - h) * 0.5))
    f:MakePopup()
    f:SetKeyboardInputEnabled(true)
    E._LowHpModal = f

    local pct = math.Round(frac * 100)
    local btnH = 44
    local btnY = h - btnH - 18

    local function close()
        if IsValid(f) then f:Remove() end
        if E._LowHpModal == f then E._LowHpModal = nil end
    end

    f.Paint = function(s, sw, sh)
        local pulse = 0.55 + 0.45 * math.abs(math.sin(RealTime() * 3.0))
        surface.SetDrawColor(10, 11, 9, 248)
        surface.DrawRect(0, 0, sw, sh)
        surface.SetDrawColor(198, 72, 60, 245)
        surface.DrawRect(0, 0, sw, 3)
        surface.SetDrawColor(120, 62, 54, 235)
        surface.DrawOutlinedRect(0, 0, sw, sh, 1)
        -- иконка-полоса здоровья
        local bx, by, bw, bh = 22, 66, sw - 44, 16
        surface.SetDrawColor(26, 29, 24, 255)
        surface.DrawRect(bx, by, bw, bh)
        surface.SetDrawColor(198, 72, 60, math.Round(215 + 40 * pulse))
        surface.DrawRect(bx, by, math.floor(bw * math.Clamp(frac, 0, 1)), bh)
        surface.SetDrawColor(70, 74, 64, 220)
        surface.DrawOutlinedRect(bx, by, bw, bh, 1)
        draw.SimpleText("НИЗКОЕ ЗДОРОВЬЕ", "ZDF_Ext_Big", 22, 34, Color(255, 138, 126), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(string.format("%d / %d  (%d%%)", math.Round(hp), math.Round(maxHp), pct),
            "ZDF_Ext_Big", sw - 22, 34, Color(255, 196, 120), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        draw.SimpleText("Ты выходишь почти трупом: одна тычка зомби может стать последней.", "ZDF_Ext_Tiny", 22, 96, Color(226, 224, 214), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("Подлечись в бункере (аптечка/бинт/инъектор) или выходи осознанно.", "ZDF_Ext_Tiny", 22, 112, Color(160, 164, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    local go = vgui.Create("DButton", f)
    go:SetSize(math.floor((w - 44 - 14) * 0.5), btnH)
    go:SetPos(22, btnY)
    go:SetText("")
    go.Paint = function(s, bw, bh)
        local hov = s:IsHovered()
        surface.SetDrawColor(hov and Color(148, 52, 44, 245) or Color(96, 36, 32, 235))
        surface.DrawRect(0, 0, bw, bh)
        surface.SetDrawColor(198, 72, 60, 235)
        surface.DrawOutlinedRect(0, 0, bw, bh, 1)
        draw.SimpleText("ВСЁ РАВНО ВЫХОДИТЬ", "ZDF_Ext_Tiny", bw * 0.5, bh * 0.5, Color(255, 226, 222), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    go.DoClick = function()
        close()
        surface.PlaySound("ui/buttonclick.wav")
        if onContinue then onContinue() end
    end

    local stay = vgui.Create("DButton", f)
    stay:SetSize(math.floor((w - 44 - 14) * 0.5), btnH)
    stay:SetPos(22 + math.floor((w - 44 - 14) * 0.5) + 14, btnY)
    stay:SetText("")
    stay.Paint = function(s, bw, bh)
        local hov = s:IsHovered()
        surface.SetDrawColor(hov and Color(52, 58, 46, 245) or Color(28, 32, 26, 235))
        surface.DrawRect(0, 0, bw, bh)
        surface.SetDrawColor(200, 174, 120, 230)
        surface.DrawOutlinedRect(0, 0, bw, bh, 1)
        draw.SimpleText("ОТМЕНА — СНАЧАЛА ПОДЛЕЧИТЬСЯ", "ZDF_Ext_Tiny", bw * 0.5, bh * 0.5, Color(232, 208, 154), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    stay.DoClick = function()
        close()
        surface.PlaySound("ui/buttonclickrelease.wav")
    end

    -- ESC / клик мимо = отмена (безопасный вариант по умолчанию)
    f.OnRemove = function() if E._LowHpModal == f then E._LowHpModal = nil end end
    f.OnKeyCodePressed = function(s, key)
        if key == KEY_ESCAPE then close() end
    end
end

local function weightColor(zone)
    if zone == "over" then return Color(255, 85, 85) end
    if zone == "heavy" then return Color(255, 155, 65) end
    if zone == "warn" then return Color(245, 215, 95) end
    return Color(200, 174, 120)
end

local function fmtTime(sec)
    sec = math.max(0, math.floor(sec))
    return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

-- Скрываем дефолтные HL2 полоски здоровья/брони/патронов и стандартный выбор оружия GMod (1-8 заняты режимом!)
local hideHUD = {
    CHudHealth = true, CHudBattery = true, CHudWeaponSelection = true,
    CHudAmmo = true, CHudSecondaryAmmo = true,
}
hook.Add("HUDShouldDraw", "ZDF_Ext_HideDefaultHUD", function(name)
    if hideHUD[name] then return false end
end)

local function fitHudText(txt, font, maxW)
    txt = tostring(txt or "")
    surface.SetFont(font)
    if surface.GetTextSize(txt) <= maxW then return txt end
    local len = string.len(txt)
    while len > 0 do
        while len > 0 and (string.byte(txt, len) or 0) >= 128 and (string.byte(txt, len) or 0) < 192 do
            len = len - 1
        end
        len = len - 1
        if len <= 0 then return ".." end
        local sub = string.sub(txt, 1, len) .. ".."
        if surface.GetTextSize(sub) <= maxW then return sub end
    end
    return txt
end

local EQUIP_SLOT_ORDER = { "primary1", "primary2", "pistol", "melee" }
local EQUIP_SHORT_NAME = { primary1 = "ОСН. 1", primary2 = "ОСН. 2", pistol = "ПИСТ.", melee = "НОЖ" }
local lastClientWeaponCls = nil

local function getWeaponByClass(ply, cls)
    if not IsValid(ply) or not cls or cls == "" then return nil end
    for _, w in ipairs(ply:GetWeapons()) do
        if IsValid(w) and w:GetClass() == cls then return w end
    end
    return nil
end

local function getOwnedGrenadeWeapons(ply)
    local out = {}
    if not IsValid(ply) then return out end
    for _, ow in ipairs(ply:GetWeapons()) do
        if IsValid(ow) then
            local cls = ow:GetClass()
            if cls == "weapon_frag" or (E.IsHandGrenade and E.IsHandGrenade(cls, ow)) then
                local aid = ow:GetPrimaryAmmoType()
                if (aid and aid >= 0 and (ply:GetAmmoCount(aid) > 0 or (ow:Clip1() or 0) > 0)) or (not aid or aid < 0) then
                    out[#out + 1] = ow
                end
            end
        end
    end
    table.sort(out, function(a, b) return a:GetClass() < b:GetClass() end)
    return out
end

local function selectClientSlot(target)
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.ClientState and E.ClientState.prof
    local cls
    if target == "frag" then
        local nades = getOwnedGrenadeWeapons(ply)
        if #nades > 0 then
            local aw = ply:GetActiveWeapon()
            local cur = IsValid(aw) and aw:GetClass() or ""
            local idx = 1
            for i, w in ipairs(nades) do
                if w:GetClass() == cur then idx = (i % #nades) + 1; break end
            end
            cls = nades[idx]:GetClass()
        end
    elseif target == "tools" then
        local aw = ply:GetActiveWeapon()
        local cur = IsValid(aw) and aw:GetClass() or ""
        if cur == "weapon_physgun" and getWeaponByClass(ply, "gmod_tool") then cls = "gmod_tool"
        elseif getWeaponByClass(ply, "weapon_physgun") then cls = "weapon_physgun"
        elseif getWeaponByClass(ply, "gmod_tool") then cls = "gmod_tool" end
    elseif prof and prof.equip then
        local it = prof.equip[target]
        if it and E.IsWeaponItem(it.id) then cls = E.WeaponClassOf(it.id) end
    end
    if cls then
        local wep = getWeaponByClass(ply, cls)
        local aw = ply:GetActiveWeapon()
        if IsValid(aw) and aw:GetClass() ~= cls then lastClientWeaponCls = aw:GetClass() end
        if IsValid(wep) then input.SelectWeapon(wep) end
    end
    net.Start("ZDF_Ext_Action")
        net.WriteString("select_slot")
        net.WriteString(tostring(target))
    net.SendToServer()
end

local function cycleEquippedWeapons(dir)
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    local prof = E.ClientState and E.ClientState.prof
    local list = {}
    if prof and prof.equip then
        for _, slotId in ipairs(EQUIP_SLOT_ORDER) do
            local it = prof.equip[slotId]
            if it and E.IsWeaponItem(it.id) then
                local cls = E.WeaponClassOf(it.id)
                if getWeaponByClass(ply, cls) then list[#list + 1] = slotId end
            end
        end
    end
    local nades = getOwnedGrenadeWeapons(ply)
    if #nades > 0 then list[#list + 1] = "frag" end
    if getWeaponByClass(ply, "weapon_physgun") or getWeaponByClass(ply, "gmod_tool") then list[#list + 1] = "tools" end
    if #list == 0 then return end
    local aw = ply:GetActiveWeapon()
    local curCls = IsValid(aw) and aw:GetClass() or ""
    local curIdx = 1
    for i, slotId in ipairs(list) do
        local isNadeCur = (slotId == "frag" and (curCls == "weapon_frag" or (E.IsHandGrenade and E.IsHandGrenade(curCls))))
        local cls = (slotId == "tools" and (curCls == "weapon_physgun" or curCls == "gmod_tool") and curCls)
            or (prof and prof.equip and prof.equip[slotId] and E.WeaponClassOf(prof.equip[slotId].id))
        if isNadeCur or cls == curCls then curIdx = i; break end
    end
    local nxt = ((curIdx - 1 + dir) % #list) + 1
    selectClientSlot(list[nxt])
end

-- Полный перехват стандартных слотов GMod [1-9, 0, колесо мыши, Q/lastinv]
hook.Add("PlayerBindPress", "ZDF_Ext_OverrideSlots", function(ply, bind, pressed)
    if not pressed then return end
    if gui.IsGameUIVisible() or vgui.CursorVisible() or (IsValid(ply) and ply:IsTyping()) then return end
    if not IsValid(ply) or not ply:Alive() then return end

    if bind == "slot1" then selectClientSlot("primary1"); return true end
    if bind == "slot2" then selectClientSlot("primary2"); return true end
    if bind == "slot3" then selectClientSlot("pistol"); return true end
    if bind == "slot4" then selectClientSlot("melee"); return true end
    if bind == "+reload" then
        local aw = ply:GetActiveWeapon()
        if IsValid(aw) then
            local cls = aw:GetClass()
            local def = E.GetWeaponDef and E.GetWeaponDef(cls) or nil
            if def and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility" and def.tierKey ~= "nade" then
                local now = CurTime()
                local isRel = (aw.GetReloading and aw:GetReloading())
                    or (aw.GetReloadFinishTime and (aw:GetReloadFinishTime() or 0) > now)
                -- R+R проверяем ПЕРВЫМ и без кулдауна: раньше второе нажатие часто
                -- попадало в _reloadSentCooldown и молча съедалось ("не регает").
                if (now - (E._lastReloadTap or 0)) <= 0.38 then
                    -- Двойной R+R: экстренная перезарядка со сбросом старого магазина на землю
                    timer.Remove("ZDF_Ext_PendingReload")
                    E._lastReloadTap = 0
                    E._reloadSentCooldown = now + 0.35
                    net.Start("ZDF_Ext_MagReload")
                        net.WriteBool(true)
                    net.SendToServer()
                    return true
                end
                if isRel or now < (E._reloadSentCooldown or 0) then
                    return true
                end
                do
                    -- Одиночный R: тактическая перезарядка, старый магазин убираем в разгрузку/карманы/рюкзак
                    E._lastReloadTap = now
                    local reqCls = cls
                    timer.Create("ZDF_Ext_PendingReload", 0.30, 1, function()
                        E._lastReloadTap = 0
                        local lp = LocalPlayer()
                        if not IsValid(lp) or not lp:Alive() then return end
                        local curWep = lp:GetActiveWeapon()
                        if not IsValid(curWep) or curWep:GetClass() ~= reqCls then return end
                        E._reloadSentCooldown = CurTime() + 0.30
                        net.Start("ZDF_Ext_MagReload")
                            net.WriteBool(false)
                        net.SendToServer()
                    end)
                end
                return true
            end
        end
    end
    if bind == "slot5" or bind == "slot6" or bind == "slot7" or bind == "slot8" then
        local idx = tonumber(string.sub(bind, 5))
        net.Start("ZDF_Ext_Action")
            net.WriteString("quickuse")
            net.WriteUInt(idx - 4, 4)
        net.SendToServer()
        return true
    end
    if bind == "slot9" then selectClientSlot("frag"); return true end
    if bind == "slot0" then selectClientSlot("tools"); return true end
    -- Не перехватываем колёсико, если зажата [E] (переключение прицелов ARC9 / кратности оптики!)
    local useHeld = ply:KeyDown(IN_USE) or (input.IsKeyDown and input.IsKeyDown(KEY_E))
    if bind == "invnext" then
        if useHeld then return end
        cycleEquippedWeapons(1); return true
    end
    if bind == "invprev" then
        if useHeld then return end
        cycleEquippedWeapons(-1); return true
    end
    if bind == "lastinv" and lastClientWeaponCls then
        local w = getWeaponByClass(ply, lastClientWeaponCls)
        if IsValid(w) then
            local aw = ply:GetActiveWeapon()
            if IsValid(aw) and aw:GetClass() ~= lastClientWeaponCls then
                lastClientWeaponCls = aw:GetClass()
            end
            input.SelectWeapon(w)
            return true
        end
    end
end)

net.Receive("ZDF_Ext_FastReloadFX", function()
    local entIdx = net.ReadUInt(16)
    local speedMul = math.Clamp(net.ReadFloat() or 1.38, 1.05, 2.0)
    local isEmpty = net.ReadBool()
    local arc9ServerScaled = net.ReadBool()
    local lp = LocalPlayer()
    if not IsValid(lp) then return end
    local wep = Entity(entIdx)
    if not IsValid(wep) then wep = lp:GetActiveWeapon() end
    if not IsValid(wep) then return end

    -- 1) Для ARC9: НЕ перебиваем родной перевод анимации под магазин через голый PlayAnimation("reload_fast")!
    -- Сервер уже запустил wep:Reload() с точным *_fast для ЭТОГО магазина либо с ReloadTime * 0.72.
    if wep.ARC9 then
        -- Синхронизируем ускоренную/быструю анимацию сброса магазина на клиенте (1-в-1 с сервером!)
        local origSel = wep.Hook_SelectReloadAnimation
        local usedFast = false
        if origSel == nil or not wep._zdfFastSelActive then
            wep._zdfFastSelActive = true
            wep.Hook_SelectReloadAnimation = function(self, anim, ...)
                local baseAnim = isfunction(origSel) and (origSel(self, anim, ...) or anim) or anim
                local tr = (self.TranslateAnimation and baseAnim) and self:TranslateAnimation(baseAnim) or baseAnim
                if isstring(tr) and tr:find("^reload") and not tr:find("fast") and self.HasAnimation then
                    local cand = tr .. "_fast"
                    if self:HasAnimation(cand) then
                        usedFast = true
                        return cand
                    end
                end
                return baseAnim
            end
            timer.Simple(0.55, function()
                if IsValid(wep) and wep._zdfFastSelActive then
                    wep.Hook_SelectReloadAnimation = origSel
                    wep._zdfFastSelActive = nil
                end
            end)
        end
        timer.Simple(0.04, function()
            if not IsValid(wep) or usedFast then return end
            local vm = (wep.GetVM and wep:GetVM()) or nil
            if IsValid(vm) then vm:SetPlaybackRate(math.max(vm:GetPlaybackRate(), speedMul)) end
        end)
        return
    end

    -- 2) Для MW Base (mg_base использует wep.m_ViewModel / GetViewModel()) и остальных SWEP:
    -- поддерживаем ускоренный PlaybackRate во время перезарядки, чтобы база не сбрасывала его в 1.0 на следующем кадре.
    local stopAt = CurTime() + 1.85
    local startClip = wep:Clip1()
    local trackedVMs = {}
    hook.Add("Think", "ZDF_Ext_FastReloadPulse", function()
        local p = LocalPlayer()
        if not IsValid(p) or not IsValid(wep) or p:GetActiveWeapon() ~= wep or CurTime() >= stopAt or (wep:Clip1() > startClip and CurTime() >= stopAt - 1.35) then
            for vm, _ in pairs(trackedVMs) do
                if IsValid(vm) then vm:SetPlaybackRate(1.0) end
            end
            hook.Remove("Think", "ZDF_Ext_FastReloadPulse")
            return
        end
        local candidates = {}
        if IsValid(wep.m_ViewModel) then candidates[#candidates + 1] = wep.m_ViewModel end
        if wep.GetViewModel then
            local gvm = wep:GetViewModel()
            if IsValid(gvm) then candidates[#candidates + 1] = gvm end
        end
        local pvm = p:GetViewModel()
        if IsValid(pvm) then candidates[#candidates + 1] = pvm end
        for _, vm in ipairs(candidates) do
            if IsValid(vm) then
                trackedVMs[vm] = true
                if math.abs(vm:GetPlaybackRate() - speedMul) > 0.05 then
                    vm:SetPlaybackRate(speedMul)
                end
            end
        end
    end)
end)

hook.Add("HUDPaint", "ZDF_Ext_HUD", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    if ply:GetNWBool("ZDF_InHub", false) then return end
    if E.CV and E.CV.cleanHud and E.CV.cleanHud:GetBool() then return end
    local sw, sh = ScrW(), ScrH()
    local st = E.ClientState
    local inBunker = GetGlobalBool("ZDF_InBunkerMap", E.IsBunkerMap())

    -- 1. Верхняя панель (БУНКЕР или ТАЙМЕР ВЫЛАЗКИ + РЕЖИМ ПОТЕРЬ + БАЛАНС) — стиль EFT
    local topW, topH = 400, 44
    local tx = (sw - topW) / 2
    surface.SetDrawColor(12, 14, 12, 234)
    surface.DrawRect(tx, 12, topW, topH)
    surface.SetDrawColor(inBunker and Color(118, 196, 132, 210) or Color(200, 174, 120, 215))
    surface.DrawRect(tx, 12, topW, 2)
    surface.SetDrawColor(66, 72, 60, 225)
    surface.DrawOutlinedRect(tx, 12, topW, topH, 1)
    if inBunker then
        draw.SimpleText("БУНКЕР  //  БЕЗОПАСНАЯ ЗОНА", "ZDF_Ext_Text", sw / 2, 27, Color(200, 174, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("[Tab/I] Инвентарь и торговля   •   gtarkov_set — меню и звук", "ZDF_Ext_Tiny", sw / 2, 44, Color(156, 156, 144), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        local endT = GetGlobalFloat("ZDF_RaidEnd", 0)
        local durT = GetGlobalFloat("ZDF_RaidDuration", 0)
        local rem = endT > 0 and math.max(0, endT - CurTime()) or -1
        local timeTxt = rem >= 0 and fmtTime(rem) or "∞"
        local pulse = 0.5 + 0.5 * math.sin(CurTime() * 8)
        local timeCol = Color(232, 208, 154)
        local barCol = Color(118, 196, 132)
        local borderCol = Color(200, 174, 120, 215)
        if rem >= 0 and rem <= 60 then
            timeCol = Color(235, math.floor(62 + 45 * pulse), 56)
            barCol = Color(214, 72, 66)
            borderCol = Color(214, 72, 66, math.floor(175 + 80 * pulse))
        elseif rem >= 0 and rem <= 120 then
            timeCol = Color(235, 126, 72)
            barCol = Color(224, 120, 68)
            borderCol = Color(224, 120, 68, math.floor(175 + 70 * pulse))
        elseif rem >= 0 and rem <= 300 then
            timeCol = Color(232, 196, 86)
            barCol = Color(224, 176, 86)
            borderCol = Color(224, 176, 86, 220)
        end

        draw.SimpleText("ВЫЛАЗКА  //  " .. timeTxt, "ZDF_Ext_Big", sw / 2, 27, timeCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(E.GetDeathModeLabel() .. "  •  [Tab/I] Инвентарь", "ZDF_Ext_Tiny", sw / 2, 44, Color(156, 156, 144), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        -- Крупный тарковский таймер в правом верхнем углу
        local tw, th = 188, 66
        local rx, ry = sw - tw - 16, 14
        local bgCol = (rem >= 0 and rem <= 60) and Color(math.floor(42 + 42 * pulse), 14, 14, 242) or Color(12, 14, 12, 236)
        surface.SetDrawColor(bgCol)
        surface.DrawRect(rx, ry, tw, th)
        surface.SetDrawColor(borderCol)
        surface.DrawRect(rx, ry, tw, 2)
        surface.DrawOutlinedRect(rx, ry, tw, th, (rem >= 0 and rem <= 120) and 2 or 1)
        draw.SimpleText("ДО КОНЦА ВЫЛАЗКИ", "ZDF_Ext_Tiny", rx + tw / 2, ry + 13, Color(156, 156, 144), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleTextOutlined(timeTxt, "ZDF_Ext_TimerBig", rx + tw / 2, ry + 39, timeCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
        if rem >= 0 and durT > 0 then
            local frac = math.Clamp(rem / durT, 0, 1)
            surface.SetDrawColor(26, 28, 24, 255)
            surface.DrawRect(rx + 8, ry + th - 10, tw - 16, 4)
            surface.SetDrawColor(barCol)
            surface.DrawRect(rx + 8, ry + th - 10, math.floor((tw - 16) * frac), 4)
        end

        -- Тревожный баннер и пульсация краёв в последнюю минуту (и тик в последние 10 сек)
        if rem >= 0 and rem <= 60 then
            local bwA, bhA = 430, 32
            local bxA, byA = (sw - bwA) / 2, 64
            draw.RoundedBox(5, bxA, byA, bwA, bhA, Color(math.floor(70 + 60 * pulse), 14, 14, 232))
            surface.SetDrawColor(255, 80, 70, math.floor(180 + 75 * pulse))
            surface.DrawOutlinedRect(bxA, byA, bwA, bhA, 2)
            draw.SimpleTextOutlined("ОСТАЛОСЬ " .. timeTxt .. "  •  БЕГИТЕ К ЭВАКУАЦИИ!", "ZDF_Ext_Text", sw / 2, byA + bhA / 2, Color(255, 232, 225), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
            if rem <= 30 then
                local alpha = math.floor(28 + 38 * pulse)
                surface.SetDrawColor(255, 35, 25, alpha)
                surface.DrawRect(0, 0, sw, 6)
                surface.DrawRect(0, sh - 6, sw, 6)
                surface.DrawRect(0, 0, 6, sh)
                surface.DrawRect(sw - 6, 0, 6, sh)
            end
            if rem <= 10 and rem > 0 and ply:Alive() then
                local sec = math.ceil(rem)
                if E._lastTimerTickSec ~= sec then
                    E._lastTimerTickSec = sec
                    surface.PlaySound("buttons/lightswitch2.wav")
                end
            end
        end
    end

    if not ply:Alive() then return end

    -- 2. Левый нижний блок: компактный режим при активном TarkovHealth (без дублирования HP/Еда/Вода!)
    -- Если TarkovHealth не смонтирован — рисуем полный оригинальный блок HP / Броня / Стамина / Вес / Еда / Вода / Деньги.
    local thOn = E.TM and E.TM.HasHealth and E.TM.HasHealth() or false
    -- Tarkov Movement рисует свою полосу стамины в этом же углу — поднимаем свой блок
    local hudLift = (E.ExtPack and E.ExtPack.HasMove and E.ExtPack.HasMove()) and 128 or 0
    local bx, by, bw, bh = 18, (thOn and (sh - 114) or (sh - 152)) - hudLift, 248, thOn and 96 or 134
    surface.SetDrawColor(12, 14, 12, 234)
    surface.DrawRect(bx, by, bw, bh)
    surface.SetDrawColor(66, 72, 60, 225)
    surface.DrawOutlinedRect(bx, by, bw, bh, 1)
    surface.SetDrawColor(200, 174, 120, 195)
    surface.DrawRect(bx, by, bw, 2)

    local hp = math.max(0, ply:Health())
    local maxHp = math.max(1, ply:GetMaxHealth())
    local arm = math.max(0, ply:Armor())
    local maxArm = math.max(1, ply:GetMaxArmor())
    local maxStam = math.max(50, ply:GetNWFloat("ZDF_StaminaMax", 100))
    local stam = math.Clamp(ply:GetNWFloat("ZDF_Stamina", maxStam), 0, maxStam)
    local stamLabel = (maxStam > 100.5) and string.format("СТАМИНА  %d / %d", math.Round(stam), math.Round(maxStam)) or string.format("СТАМИНА  %d%%", math.Round(stam / maxStam * 100))
    local hung = math.Clamp(ply:GetNWFloat("ZDF_Hunger", 100), 0, 100)
    local watr = math.Clamp(ply:GetNWFloat("ZDF_Water", 100), 0, 100)
    local w = st.weight or ply:GetNWFloat("ZDF_Weight", 0)
    local wMax = math.max(10, st.wMax or E.CV.weightMax:GetFloat())
    local wCol = weightColor(st.wZone or "ok")

    local function bar(y, frac, col, label)
        surface.SetDrawColor(24, 27, 22, 255)
        surface.DrawRect(bx + 10, y, bw - 20, 14)
        surface.SetDrawColor(col)
        surface.DrawRect(bx + 10, y, math.floor((bw - 20) * math.Clamp(frac, 0, 1)), 14)
        surface.SetDrawColor(48, 52, 44, 180)
        surface.DrawOutlinedRect(bx + 10, y, bw - 20, 14, 1)
        draw.SimpleTextOutlined(label, "ZDF_Ext_Tiny", bx + 16, y + 7, Color(242, 240, 232), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
    end
    -- Пульсирующая плашка над блоком, когда HP ниже 50% (видно и с TarkovHealth, и без него)
    if (hp / maxHp) < 0.50 then
        local pulse = 0.55 + 0.45 * math.abs(math.sin(RealTime() * 3.4))
        local wy, wh2 = by - 38, 30
        surface.SetDrawColor(10, 12, 10, 234)
        surface.DrawRect(bx, wy, bw, wh2)
        surface.SetDrawColor(196, 62, 54, math.Round(245 * pulse))
        surface.DrawRect(bx, wy, 4, wh2)
        surface.DrawOutlinedRect(bx, wy, bw, wh2, 1)
        draw.SimpleTextOutlined(string.format("! HP %d / %d  (%d%%)", math.Round(hp), math.Round(maxHp), math.Round(hp / maxHp * 100)),
            "ZDF_Ext_Tiny", bx + 12, wy + wh2 * 0.5, Color(255, 178, 170, math.Round(235 + 20 * pulse)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
        draw.SimpleTextOutlined("ПОДЛЕЧИСЬ", "ZDF_Ext_Tiny", bx + bw - 10, wy + wh2 * 0.5,
            Color(255, 140, 128, math.Round(200 + 55 * pulse)), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
    end

    if thOn then
        bar(by + 10, arm / maxArm, Color(78, 138, 188), string.format("БРОНЯ  %d / %d", arm, maxArm))
        bar(by + 28, stam / maxStam, Color(110, 178, 122), stamLabel)
        bar(by + 46, w / wMax, wCol, string.format("ВЕС  %.1f / %.0f кг  (%s)", w, wMax, st.wLabel or "НОРМА"))
        draw.SimpleText("БАЛАНС  •  [H] ЗДОРОВЬЕ", "ZDF_Ext_Tiny", bx + 12, by + 79, Color(152, 156, 142), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(E.FormatMoney(ply:GetNWInt("ZDF_Cash", 0)), "ZDF_Ext_Big", bx + bw - 12, by + 79, Color(232, 208, 154), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    else
        bar(by + 10, hp / maxHp, Color(192, 68, 62), string.format("HP  %d / %d", hp, maxHp))
        bar(by + 28, arm / maxArm, Color(78, 138, 188), string.format("БРОНЯ  %d / %d", arm, maxArm))
        bar(by + 46, stam / maxStam, Color(110, 178, 122), stamLabel)
        bar(by + 64, w / wMax, wCol, string.format("ВЕС  %.1f / %.0f кг  (%s)", w, wMax, st.wLabel or "НОРМА"))

        -- Раздельные шкалы Еды (энергии) и Воды (гидратации) как в EFT
        local halfW = math.floor((bw - 26) / 2)
        local function miniBar(x, y, mw, frac, col, label, iconRel)
            surface.SetDrawColor(24, 27, 22, 255)
            surface.DrawRect(x, y, mw, 14)
            surface.SetDrawColor(col)
            surface.DrawRect(x, y, math.floor(mw * math.Clamp(frac, 0, 1)), 14)
            surface.SetDrawColor(48, 52, 44, 180)
            surface.DrawOutlinedRect(x, y, mw, 14, 1)
            local tx = x + 6
            local im = iconRel and E.TI and E.TI.Mat and E.TI.Mat(iconRel, "smooth") or nil
            if im then
                surface.SetMaterial(im)
                surface.SetDrawColor(255, 255, 255, 235)
                surface.DrawTexturedRect(x + 3, y + 1, 11, 12)
                tx = x + 17
            end
            draw.SimpleTextOutlined(label, "ZDF_Ext_Tiny", tx, y + 7, Color(242, 240, 232), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
        end
        miniBar(bx + 10, by + 84, halfW, hung / 100, hung < 25 and Color(224, 72, 64) or Color(198, 148, 68), string.format("ЕДА %d%%", math.Round(hung)), "icon_energy.png")
        miniBar(bx + 16 + halfW, by + 84, halfW, watr / 100, watr < 25 and Color(224, 72, 64) or Color(72, 158, 214), string.format("ВОДА %d%%", math.Round(watr)), "icon_hydration.png")

        draw.SimpleText("БАЛАНС", "ZDF_Ext_Tiny", bx + 12, by + 116, Color(152, 156, 142), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(E.FormatMoney(ply:GetNWInt("ZDF_Cash", 0)), "ZDF_Ext_Big", bx + bw - 12, by + 116, Color(232, 208, 154), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    -- Индикатор активного «Геркулеса» (+18 кг к лимиту веса, +15% входящий урон)
    local hercRem = ply:GetNWFloat("ZDF_HerculesEnd", 0) - CurTime()
    if hercRem > 0 then
        surface.SetDrawColor(28, 32, 24, 235)
        surface.DrawRect(bx, by - 26, 248, 22)
        surface.SetDrawColor(200, 174, 120, 190)
        surface.DrawOutlinedRect(bx, by - 26, 248, 22, 1)
        draw.SimpleText(string.format("ГЕРКУЛЕС (+18 кг / +15%% урон) • %dс", math.ceil(hercRem)), "ZDF_Ext_Tiny", bx + 10, by - 15, Color(232, 208, 154), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    -- 3. Быстрые слоты [5-8] (ручные бинды из prof.hotbar, только карманы + разгрузка!)
    local prof = st.prof
    if prof then
        local function findHotbarHudItem(uid)
            if not isstring(uid) or uid == "" then return nil end
            for _, gn in ipairs({ "pockets", "rig" }) do
                local g = G.GetContainer(prof, gn)
                if g and g.items then
                    for _, it in ipairs(g.items) do
                        if it.uid == uid then
                            local d = E.GetDef(it.id)
                            if d and (d.cat == "med" or d.cat == "food" or d.cat == "ammo" or d.isGrenade) then
                                return { item = it, def = d }
                            end
                            return nil
                        end
                    end
                end
            end
            return nil
        end
        local quick = {}
        local hb = istable(prof.hotbar) and prof.hotbar or {}
        for i = 1, 4 do
            local u = hb[tostring(i)] or hb[i]
            quick[i] = findHotbarHudItem(u)
        end
        local qSize = 52
        local qGap = 6
        local qx0 = bx + bw + 12
        local qy0 = sh - qSize - 18
        for i = 1, 4 do
            local qx = qx0 + (i - 1) * (qSize + qGap)
            local q = quick[i]
            surface.SetDrawColor(12, 14, 12, 228)
            surface.DrawRect(qx, qy0, qSize, qSize)
            surface.SetDrawColor(q and Color(142, 124, 86, 215) or Color(60, 66, 56, 170))
            surface.DrawOutlinedRect(qx, qy0, qSize, qSize, 1)
            draw.SimpleText("[" .. (i + 4) .. "]", "ZDF_Ext_Tiny", qx + 5, qy0 + 8, Color(200, 174, 120))
            if q then
                draw.SimpleText(fitHudText(q.def.name, "ZDF_Ext_Tiny", qSize - 8), "ZDF_Ext_Tiny", qx + qSize / 2, qy0 + 28, Color(232, 228, 216), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                if (q.item.amt or 1) > 1 then
                    draw.SimpleText("x" .. q.item.amt, "ZDF_Ext_Tiny", qx + qSize - 5, qy0 + qSize - 8, Color(232, 208, 154), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                end
            end
        end

        -- 3b. Правый нижний блок: слоты оружия [1-4]
        local aw = ply:GetActiveWeapon()
        local activeCls = IsValid(aw) and aw:GetClass() or ""
        local wBoxW, wBoxH, wGap = 114, 54, 6
        local wx0 = sw - 18 - (4 * wBoxW + 3 * wGap)
        local wy0 = sh - wBoxH - 18
        local activeMagList = nil
        local activeMagBpCnt = 0
        local activeMagCap = 15
        for i, slotId in ipairs(EQUIP_SLOT_ORDER) do
            local wx = wx0 + (i - 1) * (wBoxW + wGap)
            local it = prof.equip and prof.equip[slotId]
            local def = it and E.GetDef(it.id) or nil
            local cls = it and E.IsWeaponItem(it.id) and E.WeaponClassOf(it.id) or nil
            local isAct = cls and cls == activeCls
            surface.SetDrawColor(isAct and Color(46, 42, 28, 244) or Color(12, 14, 12, 228))
            surface.DrawRect(wx, wy0, wBoxW, wBoxH)
            surface.SetDrawColor(isAct and Color(200, 174, 120, 255) or (def and Color(96, 102, 86, 200) or Color(54, 58, 48, 155)))
            surface.DrawOutlinedRect(wx, wy0, wBoxW, wBoxH, isAct and 2 or 1)
            if isAct then surface.SetDrawColor(200, 174, 120, 240); surface.DrawRect(wx, wy0, wBoxW, 2) end
            draw.SimpleText("[" .. i .. "] " .. EQUIP_SHORT_NAME[slotId], "ZDF_Ext_Tiny", wx + 6, wy0 + 9, isAct and Color(232, 208, 154) or Color(156, 156, 144))
            if def then
                draw.SimpleText(fitHudText(def.name, "ZDF_Ext_Tiny", wBoxW - 12), "ZDF_Ext_Tiny", wx + 6, wy0 + 27, isAct and color_white or Color(210, 225, 215))
                if slotId ~= "melee" and def.cat == "weapon" and not def.isGrenade then
                    local realCap = (E.REAL_MAG_CAPS and E.REAL_MAG_CAPS[string.lower(cls)]) or def.clipSize or 0
                    local wMax = (isAct and IsValid(aw)) and (aw:GetMaxClip1() or 0) or 0
                    local curAmmo
                    if isAct and IsValid(aw) and (wMax > 1 or realCap <= 1) then
                        curAmmo = math.max(0, aw:Clip1())
                    else
                        curAmmo = math.max(0, math.floor(tonumber(it.clipAmmo) or realCap or 0))
                    end
                    local magTxt
                    local magCol = Color(245, 220, 125)
                    if def.isTube then
                        magTxt = string.format("%d  •  %s", curAmmo, def.realCal or "12×70")
                    else
                        local rigLoaded, bpLoaded = 0, 0
                        local rigTotal, bpTotal = 0, 0
                        if E.CountCompatibleMags then
                            rigLoaded, bpLoaded = E.CountCompatibleMags(prof, cls, true)
                            rigTotal, bpTotal = E.CountCompatibleMags(prof, cls, false)
                        end
                        local ammoLabel = (curAmmo > 0) and (tostring(curAmmo - 1) .. "+1") or "0"
                        if it.magRemoved then
                            if curAmmo >= 1 then
                                magTxt = (rigTotal > 0) and string.format("НЕТ МАГ.(+1) • %d/%d", rigLoaded, rigTotal) or "НЕТ МАГ. (+1)"
                                magCol = Color(242, 188, 92)
                            else
                                magTxt = (rigTotal > 0) and string.format("НЕТ МАГ. • %d/%d", rigLoaded, rigTotal) or "НЕТ МАГ."
                                magCol = Color(240, 100, 90)
                            end
                        elseif rigTotal > 0 then
                            magTxt = string.format("%s  •  МАГ:%d/%d", ammoLabel, rigLoaded, rigTotal)
                            if rigLoaded == 0 then magCol = Color(235, 115, 95) end
                        elseif bpTotal > 0 then
                            magTxt = string.format("%s  •  РЮКЗ:%d", ammoLabel, bpTotal)
                            magCol = Color(155, 200, 240)
                        else
                            magTxt = string.format("%s  •  МАГ:0", ammoLabel)
                            magCol = Color(200, 115, 100)
                        end
                        if isAct then
                            local magId = "mag:" .. cls
                            activeMagList = {}
                            activeMagBpCnt = bpTotal
                            activeMagCap = math.max(1, realCap > 0 and realCap or (def.clipSize or 15))
                            for _, gn in ipairs({ "rig", "pockets" }) do
                                local g = G.GetContainer(prof, gn)
                                if g and g.items then
                                    for _, mit in ipairs(g.items) do
                                        if mit.id == magId then
                                            activeMagList[#activeMagList + 1] = {
                                                cur = math.max(0, math.floor(tonumber(mit.magAmmo) or 0)),
                                                cap = activeMagCap,
                                                inRig = (gn == "rig"),
                                            }
                                        end
                                    end
                                end
                            end
                            table.sort(activeMagList, function(a, b) return a.cur > b.cur end)
                        end
                    end
                    draw.SimpleText(magTxt, "ZDF_Ext_Tiny", wx + wBoxW - 6, wy0 + wBoxH - 9, magCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                end
            else
                draw.SimpleText("—", "ZDF_Ext_Small", wx + wBoxW / 2, wy0 + 30, Color(85, 102, 92), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end

        -- Полоса магазинов из разгрузки/карманов для активного оружия ([30/30] [11/30] [0/30])
        local hasMagStrip = activeMagList and (#activeMagList > 0 or activeMagBpCnt > 0)
        if hasMagStrip then
            local maxShow = math.min(#activeMagList, 8)
            local px = sw - 18
            local py = wy0 - 24
            if activeMagBpCnt > 0 then
                local bpTxt = "+" .. activeMagBpCnt .. " рюкз."
                surface.SetFont("ZDF_Ext_Tiny")
                local tw = surface.GetTextSize(bpTxt) + 10
                px = px - tw
                draw.RoundedBox(3, px, py, tw, 18, Color(18, 20, 17, 232))
                surface.SetDrawColor(115, 165, 215, 160)
                surface.DrawOutlinedRect(px, py, tw, 18, 1)
                draw.SimpleText(bpTxt, "ZDF_Ext_Tiny", px + tw / 2, py + 9, Color(165, 210, 250), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                px = px - 4
            end
            if #activeMagList > maxShow then
                local moreTxt = "+" .. (#activeMagList - maxShow)
                surface.SetFont("ZDF_Ext_Tiny")
                local tw = surface.GetTextSize(moreTxt) + 8
                px = px - tw
                draw.RoundedBox(3, px, py, tw, 18, Color(24, 30, 28, 220))
                draw.SimpleText(moreTxt, "ZDF_Ext_Tiny", px + tw / 2, py + 9, Color(185, 200, 190), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                px = px - 4
            end
            for idx = maxShow, 1, -1 do
                local m = activeMagList[idx]
                local frac = math.Clamp(m.cur / math.max(1, m.cap), 0, 1)
                local mc = m.cur <= 0 and Color(235, 90, 90) or (frac >= 0.75 and Color(115, 230, 150) or Color(245, 200, 95))
                local txt = string.format("%d/%d", m.cur, m.cap)
                local bwM = 40
                px = px - bwM
                draw.RoundedBox(3, px, py, bwM, 18, Color(12, 14, 12, 232))
                draw.RoundedBox(2, px + 2, py + 14, math.floor((bwM - 4) * frac), 2, mc)
                surface.SetDrawColor(mc.r, mc.g, mc.b, 180)
                surface.DrawOutlinedRect(px, py, bwM, 18, 1)
                draw.SimpleText(txt, "ZDF_Ext_Tiny", px + bwM / 2, py + 7, mc, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                px = px - 4
            end
            draw.SimpleText("МАГ:", "ZDF_Ext_Tiny", px - 2, py + 9, Color(175, 195, 185), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end

        local nades = getOwnedGrenadeWeapons(ply)
        local hasFrag = #nades > 0
        local hasTools = IsValid(getWeaponByClass(ply, "weapon_physgun")) or IsValid(getWeaponByClass(ply, "gmod_tool"))
        if hasFrag or hasTools then
            local hint = (hasFrag and ("[9] Граната" .. (#nades > 1 and (" ×" .. #nades) or "") .. "  ") or "") .. (hasTools and "[0] Инструменты" or "")
            draw.SimpleText(hint, "ZDF_Ext_Tiny", sw - 18, wy0 - (hasMagStrip and 36 or 10), Color(170, 195, 180), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
    end

    -- 3c. Прогресс-бар зарядки магазина (если без Спидлоадера)
    if E.MagPackState and E.MagPackState.active then
        local pk = E.MagPackState
        local pw, ph = 300, 38
        local px, py = (sw - pw) / 2, sh - 108
        draw.RoundedBox(6, px, py, pw, ph, Color(12, 14, 12, 240))
        surface.SetDrawColor(235, 175, 85, 230)
        surface.DrawOutlinedRect(px, py, pw, ph, 1)
        local frac = math.Clamp((pk.cur or 0) / math.max(1, pk.max or 1), 0, 1)
        draw.RoundedBox(3, px + 8, py + 22, pw - 16, 10, Color(30, 38, 36))
        draw.RoundedBox(3, px + 8, py + 22, math.floor((pw - 16) * frac), 10, Color(235, 175, 85))
        draw.SimpleText(string.format("ЗАРЯДКА: %s (%s)  %d/%d  •  [R]/[X] стоп", pk.magName or "Маг.", pk.cal or "", pk.cur or 0, pk.max or 1),
            "ZDF_Ext_Tiny", px + pw / 2, py + 11, Color(245, 225, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- 4. 3D-маркеры точек эвакуации / лута / терминала бункера
    if not inBunker then
        -- Подсказка задачи вылазки под таймером
        draw.SimpleTextOutlined("ЦЕЛЬ: Обыскивайте ящики и лут [E] • Бейте зомби • Выход через зелёную ЭВАКУАЦИЮ",
            "ZDF_Ext_Tiny", sw / 2, 54, Color(215, 232, 218, 225), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
        draw.SimpleTextOutlined("[Tab]/[I] Инвентарь • Патроны и аптечки: [5–8] или ПКМ",
            "ZDF_Ext_Tiny", sw / 2, 68, Color(165, 190, 175, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)

        for _, ex in ipairs(ents.FindByClass("ent_zdf_extract")) do
            if IsValid(ex) then
                local sc = (ex:GetPos() + Vector(0, 0, 80)):ToScreen()
                if sc.visible then
                    local dist = math.floor(ply:GetPos():Distance(ex:GetPos()) / 52)
                    draw.SimpleTextOutlined(ex:GetNWString("ZDF_ExtractName", "ЭВАКУАЦИЯ") .. " • " .. dist .. " м", "ZDF_Ext_Text",
                        math.Clamp(sc.x, 90, sw - 90), math.Clamp(sc.y, 82, sh - 60), Color(126, 255, 165), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
        -- Подсветка ближайших ящиков, сумок и предметов на земле (до 18 м)
        local pPos = ply:GetPos()
        for _, ch in ipairs(ents.FindByClass("ent_zd_loot_chest")) do
            if IsValid(ch) and ch:GetPos():DistToSqr(pPos) <= 950 * 950 then
                local sc = (ch:GetPos() + Vector(0, 0, 42)):ToScreen()
                if sc.visible then
                    local d = math.floor(pPos:Distance(ch:GetPos()) / 52)
                    draw.SimpleTextOutlined("ЯЩИК ЛУТА [E] • " .. d .. " м", "ZDF_Ext_Tiny", sc.x, sc.y, Color(245, 210, 110), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
        for _, bag in ipairs(ents.FindByClass("ent_zdf_loot_bag")) do
            if IsValid(bag) and bag:GetPos():DistToSqr(pPos) <= 850 * 850 then
                local sc = (bag:GetPos() + Vector(0, 0, 28)):ToScreen()
                if sc.visible then
                    draw.SimpleTextOutlined("ХАБАР [E]", "ZDF_Ext_Tiny", sc.x, sc.y, Color(255, 195, 95), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
        local hsOn = (ply:GetNWString("ZDF_Headset", "") ~= "")
        local itemMaxD2 = hsOn and (930 * 930) or (620 * 620)
        for _, wi in ipairs(ents.FindByClass("ent_zdf_world_item")) do
            if IsValid(wi) then
                local d2 = wi:GetPos():DistToSqr(pPos)
                if d2 > 220 * 220 and d2 <= itemMaxD2 then
                    local sc = (wi:GetPos() + Vector(0, 0, 22)):ToScreen()
                    if sc.visible then
                        draw.SimpleTextOutlined((wi:GetNWString("ZDF_ItemName", "ПРЕДМЕТ")) .. " [E]", "ZDF_Ext_Tiny", sc.x, sc.y, Color(165, 225, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                    end
                end
            end
        end
        -- Тактические наушники ComTac VI: слабые маркеры громких зомби поблизости (600 юн.)
        if hsOn then
            local pulse = 0.55 + 0.45 * math.sin(CurTime() * 6)
            for _, npc in ipairs(ents.FindByClass("npc_*")) do
                if IsValid(npc) and npc:Health() > 0 then
                    local d2 = npc:GetPos():DistToSqr(pPos)
                    if d2 <= 600 * 600 then
                        local pos = npc:GetPos() + Vector(0, 0, 42)
                        local sc = pos:ToScreen()
                        if sc.visible then
                            local alpha = math.Clamp(math.floor((1 - math.sqrt(d2) / 600) * 180 * pulse), 40, 180)
                            local r = 7
                            surface.SetDrawColor(225, 195, 110, alpha)
                            surface.DrawOutlinedRect(sc.x - r, sc.y - r, r * 2, r * 2, 1)
                            draw.SimpleText("!", "ZDF_Ext_Tiny", sc.x, sc.y, Color(235, 200, 115, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                        end
                    end
                end
            end
        end
        local prog = ply:GetNWFloat("ZDF_ExtProgress", 0)
        if prog > 0 then
            local pw, ph = 320, 26
            local px, py = (sw - pw) / 2, sh * 0.68
            draw.RoundedBox(3, px, py, pw, ph, Color(12, 14, 12, 238))
            draw.RoundedBox(2, px + 3, py + 3, math.floor((pw - 6) * prog), ph - 6, Color(118, 196, 132))
            surface.SetDrawColor(200, 174, 120)
            surface.DrawOutlinedRect(px, py, pw, ph, 1)
            draw.SimpleText(string.format("ЭВАКУАЦИЯ... %d%%", math.Round(prog * 100)), "ZDF_Ext_Text", sw / 2, py + ph / 2, Color(232, 228, 216), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    else
        for _, tr in ipairs(ents.FindByClass("ent_zdf_trader")) do
            if IsValid(tr) then
                local sc = (tr:GetPos() + Vector(0, 0, 88)):ToScreen()
                if sc.visible then
                    draw.SimpleTextOutlined("ТОРГОВЕЦ [E]", "ZDF_Ext_Text", sc.x, sc.y, Color(232, 208, 154), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
        for _, bt in ipairs(ents.FindByClass("ent_zdf_bunker_terminal")) do
            if IsValid(bt) then
                local sc = (bt:GetPos() + Vector(0, 0, 74)):ToScreen()
                if sc.visible then
                    draw.SimpleTextOutlined("ТЕРМИНАЛ ВЫЛАЗКИ [E]", "ZDF_Ext_Text", sc.x, sc.y, Color(200, 174, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
    end

    -- 5. Тосты перенесены в DrawOverlay (ZDF_Ext_OverlayUI), чтобы ВСЕГДА быть поверх инвентаря/хаба/чата!

    -- 6. Индикатор надетого ПНВ / тепловизора ([N] вкл/выкл)
    local nvgId = ply:GetNWString("ZDF_NVG", "")
    if nvgId == "" and E.ClientState and E.ClientState.prof and E.ClientState.prof.equip and E.ClientState.prof.equip.nvg then
        nvgId = E.ClientState.prof.equip.nvg.id or ""
    end
    if nvgId ~= "" then
        local nd = E.GetDef and E.GetDef(nvgId)
        local lbl = (nd and nd.nvgMode == "thermal") and "T-7 FLIR" or ((nd and nd.nvgMode == "white") and "GPNVG-18" or "ПНВ-10Т")
        local col = E.NVGActive and ((nd and nd.nvgMode == "thermal") and Color(235, 205, 130) or Color(125, 240, 155)) or Color(155, 160, 150)
        draw.RoundedBox(3, 16, sh - 168, 178, 22, Color(12, 14, 12, 220))
        surface.SetDrawColor(col.r, col.g, col.b, 190)
        surface.DrawOutlinedRect(16, sh - 168, 178, 22, 1)
        draw.SimpleText(string.format("[N] %s: %s", lbl, E.NVGActive and "ВКЛ" or "ВЫКЛ"), "ZDF_Ext_Tiny", 105, sh - 157, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end)

-- ═══════════════════════════════════════════════════════════════════
-- РАБОЧИЕ ПНВ (ПНВ-10Т / GPNVG-18) И ТЕПЛОВИЗОР (T-7 FLIR) НА [N]
-- ═══════════════════════════════════════════════════════════════════
E.NVGActive = false

local function getEquippedNVG(ply)
    if not IsValid(ply) then return "" end
    local nw = ply:GetNWString("ZDF_NVG", "")
    if nw ~= "" then return nw end
    local prof = E.ClientState and E.ClientState.prof
    local it = prof and prof.equip and prof.equip.nvg
    return (it and it.id) or ""
end

function E.ToggleNVG()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then E.NVGActive = false; return end
    if getEquippedNVG(ply) == "" then return end
    E.NVGActive = not E.NVGActive
    if E.PlayUISound then E.PlayUISound(E.NVGActive and "nvg_on" or "nvg_off") end
end

concommand.Add("zdf_nvg", function()
    E.ToggleNVG()
end)

-- Используем edge-detected input.IsKeyDown в Think вместо клиентского PlayerButtonDown:
-- в Garry's Mod Singleplayer хук PlayerButtonDown на клиенте вообще не вызывается!
local nvgKeyWasDown = false
hook.Add("Think", "ZDF_Ext_NVGKeyThink", function()
    local down = input.IsKeyDown(KEY_N)
    if down and not nvgKeyWasDown then
        nvgKeyWasDown = true
        local ply = LocalPlayer()
        if IsValid(ply) and ply:Alive()
           and not gui.IsGameUIVisible()
           and not vgui.CursorVisible()
           and not ply:IsTyping()
           and not IsValid(vgui.GetKeyboardFocus()) then
            E.ToggleNVG()
        end
    elseif not down and nvgKeyWasDown then
        nvgKeyWasDown = false
    end
end)

local NVG_GREEN = {
    ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0.08, ["$pp_colour_addb"] = 0,
    ["$pp_colour_brightness"] = 0.14, ["$pp_colour_contrast"] = 1.25, ["$pp_colour_colour"] = 0.25,
    ["$pp_colour_mulr"] = 0.15, ["$pp_colour_mulg"] = 1.35, ["$pp_colour_mulb"] = 0.18,
}
local NVG_WHITE = {
    ["$pp_colour_addr"] = 0.02, ["$pp_colour_addg"] = 0.06, ["$pp_colour_addb"] = 0.08,
    ["$pp_colour_brightness"] = 0.20, ["$pp_colour_contrast"] = 1.18, ["$pp_colour_colour"] = 0.35,
    ["$pp_colour_mulr"] = 0.72, ["$pp_colour_mulg"] = 1.18, ["$pp_colour_mulb"] = 1.22,
}
local NVG_THERMAL = {
    ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0,
    ["$pp_colour_brightness"] = -0.06, ["$pp_colour_contrast"] = 1.45, ["$pp_colour_colour"] = 0.0,
    ["$pp_colour_mulr"] = 0.78, ["$pp_colour_mulg"] = 0.80, ["$pp_colour_mulb"] = 0.85,
}

hook.Add("RenderScreenspaceEffects", "ZDF_Ext_NVGEffect", function()
    if not E.NVGActive then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then E.NVGActive = false; return end
    local nvgId = getEquippedNVG(ply)
    if nvgId == "" then E.NVGActive = false; return end
    local nd = E.GetDef and E.GetDef(nvgId)
    local mode = nd and nd.nvgMode or "green"
    if mode == "thermal" then
        DrawColorModify(NVG_THERMAL)
    elseif mode == "white" then
        DrawColorModify(NVG_WHITE)
    else
        DrawColorModify(NVG_GREEN)
    end
end)

hook.Add("Think", "ZDF_Ext_NVGLight", function()
    if not E.NVGActive then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    local nvgId = getEquippedNVG(ply)
    if nvgId == "" then E.NVGActive = false; return end
    local nd = E.GetDef and E.GetDef(nvgId)
    local mode = nd and nd.nvgMode or "green"
    if mode == "thermal" then return end
    local dl = DynamicLight(ply:EntIndex() + 7000)
    if dl then
        dl.pos = ply:GetShootPos()
        dl.r = (mode == "white") and 145 or 60
        dl.g = 235
        dl.b = (mode == "white") and 220 or 90
        dl.brightness = (mode == "white") and 1.35 or 1.05
        dl.decay = 1000
        dl.size = (mode == "white") and 900 or 680
        dl.dietime = CurTime() + 0.1
    end
end)

hook.Add("PreDrawHalos", "ZDF_Ext_ThermalHalo", function()
    if not E.NVGActive then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    local nvgId = getEquippedNVG(ply)
    if nvgId == "" then return end
    local nd = E.GetDef and E.GetDef(nvgId)
    if not nd or nd.nvgMode ~= "thermal" then return end
    local targets = {}
    local pPos = ply:GetShootPos()
    for _, ent in ipairs(ents.FindByClass("npc_*")) do
        if IsValid(ent) and ent:Health() > 0 and ent:GetPos():DistToSqr(pPos) <= 2200 * 2200 then
            targets[#targets + 1] = ent
        end
    end
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p ~= ply and p:Alive() and p:GetPos():DistToSqr(pPos) <= 2200 * 2200 then
            targets[#targets + 1] = p
        end
    end
    if #targets > 0 then
        halo.Add(targets, Color(255, 240, 200), 2, 2, 2, true, false)
    end
end)

-- Не даём ARC9 / MW Base запускать собственную перезарядку / сброс магазина в обход ZDF_Ext_MagReload
hook.Add("CreateMove", "ZDF_Ext_SuppressRawReload", function(cmd)
    local lp = LocalPlayer()
    if not IsValid(lp) or not lp:Alive() then return end
    local aw = lp:GetActiveWeapon()
    if not IsValid(aw) then return end
    local def = E.GetWeaponDef and E.GetWeaponDef(aw:GetClass()) or nil
    if def and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility" and def.tierKey ~= "nade" then
        cmd:RemoveKey(IN_RELOAD)
    end
end)

-- ════════════════════════════════════════════════════════════════════════════
--  ЕДИНЫЙ DrawOverlay ПОВЕРХ ВСЕХ VGUI / MakePopup():
--   • Уведомления [Вылазка] (E.Toasts) + квестовые тосты (E._QuestToasts)
--   • Живой чат поверх инвентаря / хаба / вкладок (и пропуск открытого чата!)
-- ════════════════════════════════════════════════════════════════════════════
E._ChatOverlayLog = E._ChatOverlayLog or {}
E._ChatIsOpen = E._ChatIsOpen or false

local function pushChatOverlay(segs)
    if not istable(segs) or #segs == 0 then return end
    local log = E._ChatOverlayLog
    log[#log + 1] = { segs = segs, t0 = RealTime(), expire = RealTime() + 10.5 }
    while #log > 12 do table.remove(log, 1) end
end

local function argsToChatSegs(...)
    local segs = {}
    local curCol = Color(235, 232, 224)
    local n = select("#", ...)
    for i = 1, n do
        local v = select(i, ...)
        if IsColor(v) or (istable(v) and v.r ~= nil and v.g ~= nil and v.b ~= nil) then
            curCol = Color(tonumber(v.r) or 255, tonumber(v.g) or 255, tonumber(v.b) or 255)
        elseif isentity(v) and IsValid(v) and v:IsPlayer() then
            local tc = team.GetColor(v:Team()) or Color(200, 174, 120)
            segs[#segs + 1] = { col = Color(tc.r, tc.g, tc.b), txt = v:Nick() }
        elseif v ~= nil then
            segs[#segs + 1] = { col = curCol, txt = tostring(v) }
        end
    end
    return segs
end

if not E._OrigChatAddText and chat and isfunction(chat.AddText) then
    E._OrigChatAddText = chat.AddText
    chat.AddText = function(...)
        pushChatOverlay(argsToChatSegs(...))
        return E._OrigChatAddText(...)
    end
end

hook.Add("OnPlayerChat", "ZDF_Ext_ChatOverlayCap", function(ply, text, teamChat, isDead)
    local segs = {}
    if isDead then
        segs[#segs + 1] = { col = Color(220, 88, 78), txt = "*МЁРТВ* " }
    end
    if teamChat then
        segs[#segs + 1] = { col = Color(128, 198, 138), txt = "(КОМАНДА) " }
    end
    if IsValid(ply) and ply:IsPlayer() then
        local tc = team.GetColor(ply:Team()) or Color(200, 174, 120)
        segs[#segs + 1] = { col = Color(tc.r, tc.g, tc.b), txt = ply:Nick() }
        segs[#segs + 1] = { col = Color(235, 232, 224), txt = ": " .. tostring(text or "") }
    else
        segs[#segs + 1] = { col = Color(200, 174, 120), txt = "Сервер: " }
        segs[#segs + 1] = { col = Color(235, 232, 224), txt = tostring(text or "") }
    end
    pushChatOverlay(segs)
end)

hook.Add("ChatText", "ZDF_Ext_ChatTextCap", function(_, _, text, typ)
    if typ == "chat" then return end
    if not text or text == "" then return end
    local col = (typ == "joinleave") and Color(156, 178, 152) or Color(200, 174, 120)
    pushChatOverlay({ { col = col, txt = tostring(text) } })
end)

local function syncPopupForChat(open)
    for _, pnl in ipairs({ E._TarkovScreen, E._HubPanel, E._HubBottomBar }) do
        if IsValid(pnl) then
            if pnl.SetPopupStayAtBack then pnl:SetPopupStayAtBack(true) end
            if open then
                pnl:SetKeyboardInputEnabled(false)
            end
        end
    end
    if not open and IsValid(E._TarkovScreen) and E._TarkovScreen:IsVisible() then
        E._TarkovScreen:SetKeyboardInputEnabled(true)
    end
end

hook.Add("StartChat", "ZDF_Ext_ChatOverlayOpen", function()
    E._ChatIsOpen = true
    syncPopupForChat(true)
end)

hook.Add("FinishChat", "ZDF_Ext_ChatOverlayClose", function()
    E._ChatIsOpen = false
    syncPopupForChat(false)
end)

local function isAnyFullscreenOverlay()
    local ply = LocalPlayer()
    if IsValid(E._TarkovScreen) and E._TarkovScreen:IsVisible() then return true end
    if IsValid(E.InvFrame) and E.InvFrame:IsVisible() then return true end
    if IsValid(E._HubPanel) and E._HubPanel:IsVisible() then return true end
    if IsValid(ply) and ply:GetNWBool("ZDF_InHub", false) then return true end
    return false
end

-- Непрозрачные полноэкранные окна, под которыми нативный чат GMod не виден
-- (в прозрачном главном меню хаба нативный чат и так виден — дублировать его нельзя!)
local function isOpaqueOverlayOpen()
    if IsValid(E._TarkovScreen) and E._TarkovScreen:IsVisible() then return true end
    if IsValid(E.InvFrame) and E.InvFrame:IsVisible() then return true end
    if IsValid(E._RaidFrame) and E._RaidFrame:IsVisible() then return true end
    if IsValid(E._ResultFrame) and E._ResultFrame:IsVisible() then return true end
    return false
end

local function questToastColor(kind)
    if kind == "done" or kind == "lvl" then return Color(232, 192, 92) end
    if kind == "fail" then return Color(220, 75, 65) end
    if kind == "ready" or kind == "subtask" then return Color(118, 200, 130) end
    if kind == "spot" then return Color(98, 174, 224) end
    return Color(200, 174, 120)
end

local function drawChatSegments(segs, x, y, maxW, alpha)
    surface.SetFont("ZDF_Ext_Small")
    local cx = x
    for _, sg in ipairs(segs) do
        local txt = sg.txt or ""
        local w = surface.GetTextSize(txt)
        if cx + w > x + maxW then
            local rem = (x + maxW) - cx
            if rem <= 14 then break end
            txt = fitHudText(txt, "ZDF_Ext_Small", rem)
            w = surface.GetTextSize(txt)
        end
        draw.SimpleTextOutlined(txt, "ZDF_Ext_Small", cx, y, Color(sg.col.r, sg.col.g, sg.col.b, math.floor(255 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, math.floor(220 * alpha)))
        cx = cx + w
    end
end

hook.Add("DrawOverlay", "ZDF_Ext_OverlayUI", function()
    if gui.IsGameUIVisible() then return end
    if E.CV and E.CV.cleanHud and E.CV.cleanHud:GetBool() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    local sw, sh = ScrW(), ScrH()
    local now = RealTime()
    local fullUI = isAnyFullscreenOverlay()
    local barH = (E.GetHubBarHeight and E.GetHubBarHeight()) or 0

    -- 1. Чистка устаревших тостов
    local sysToasts = E.Toasts or {}
    for i = #sysToasts, 1, -1 do
        if now >= (sysToasts[i].expire or 0) then table.remove(sysToasts, i) end
    end
    local qToasts = E._QuestToasts or {}
    for i = #qToasts, 1, -1 do
        local qt = qToasts[i]
        if (now - (qt.t0 or 0)) > (qt.dur or 3.4) then table.remove(qToasts, i) end
    end

    -- 2. Отрисовка тостов (квестовые + [Вылазка]) ПОВЕРХ всего VGUI!
    if fullUI then
        -- Стиль Escape from Tarkov: правый нижний угол, стек вверх над нижним баром
        local rx = sw - 18
        local curBottom = sh - barH - 14
        for i = #qToasts, 1, -1 do
            local tst = qToasts[i]
            local age = now - (tst.t0 or now)
            local dur = tst.dur or 3.4
            local alpha = math.Clamp(math.min(age / 0.2, (dur - age) / 0.4), 0, 1)
            local col = questToastColor(tst.kind)
            local tw, th = 396, 48
            local tx = rx - tw
            local ty = curBottom - th
            surface.SetDrawColor(10, 12, 11, math.floor(242 * alpha))
            surface.DrawRect(tx, ty, tw, th)
            surface.SetDrawColor(col.r, col.g, col.b, math.floor(255 * alpha))
            surface.DrawRect(tx, ty, 4, th)
            surface.SetDrawColor(col.r, col.g, col.b, math.floor(175 * alpha))
            surface.DrawOutlinedRect(tx, ty, tw, th, 1)
            draw.SimpleText(fitHudText(tst.title, "ZDF_Ext_Text", tw - 22), "ZDF_Ext_Text", tx + 13, ty + 16, Color(col.r, col.g, col.b, math.floor(255 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(fitHudText(tst.sub, "ZDF_Ext_Tiny", tw - 22), "ZDF_Ext_Tiny", tx + 13, ty + 34, Color(230, 230, 220, math.floor(240 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            curBottom = ty - 6
        end
        for i = #sysToasts, 1, -1 do
            local t = sysToasts[i]
            local rem = (t.expire or now) - now
            local alpha = math.Clamp(rem / 0.45, 0, 1)
            surface.SetFont("ZDF_Ext_Small")
            local tw = math.min(480, math.max(280, surface.GetTextSize(t.msg or "") + 30))
            local th = 26
            local tx = rx - tw
            local ty = curBottom - th
            local col = t.err and Color(220, 82, 74) or Color(200, 174, 120)
            surface.SetDrawColor(10, 12, 11, math.floor(240 * alpha))
            surface.DrawRect(tx, ty, tw, th)
            surface.SetDrawColor(col.r, col.g, col.b, math.floor(255 * alpha))
            surface.DrawRect(tx, ty, 3, th)
            surface.SetDrawColor(66, 72, 60, math.floor(215 * alpha))
            surface.DrawOutlinedRect(tx, ty, tw, th, 1)
            draw.SimpleText(fitHudText(t.msg, "ZDF_Ext_Small", tw - 20), "ZDF_Ext_Small", tx + 12, ty + 13, Color(t.err and 238 or 234, t.err and 120 or 230, t.err and 110 or 218, math.floor(255 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            curBottom = ty - 5
        end
    else
        -- В рейде без открытого инвентаря: сверху по центру (поверх всего HUD и VGUI)
        local tyTop = 72
        for _, t in ipairs(sysToasts) do
            surface.SetFont("ZDF_Ext_Small")
            local tw = surface.GetTextSize(t.msg or "")
            local bw = math.min(sw - 32, math.max(440, tw + 34))
            local bx = math.floor(sw / 2 - bw / 2)
            surface.SetDrawColor(14, 16, 13, 232)
            surface.DrawRect(bx, tyTop, bw, 24)
            surface.SetDrawColor(t.err and Color(214, 82, 74, 215) or Color(200, 174, 120, 200))
            surface.DrawRect(bx, tyTop, 3, 24)
            surface.SetDrawColor(66, 72, 60, 195)
            surface.DrawOutlinedRect(bx, tyTop, bw, 24, 1)
            draw.SimpleText(t.msg, "ZDF_Ext_Small", sw / 2, tyTop + 12, t.err and Color(235, 118, 108) or Color(232, 228, 216), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            tyTop = tyTop + 28
        end
        local tyQ = math.max(106, tyTop + 6)
        for i = #qToasts, 1, -1 do
            local tst = qToasts[i]
            local age = now - (tst.t0 or now)
            local dur = tst.dur or 3.4
            local alpha = math.Clamp(math.min(age / 0.22, (dur - age) / 0.45), 0, 1)
            local col = questToastColor(tst.kind)
            local tw, th = 396, 48
            local tx = (sw - tw) * 0.5
            surface.SetDrawColor(12, 14, 13, math.floor(234 * alpha))
            surface.DrawRect(tx, tyQ, tw, th)
            surface.SetDrawColor(col.r, col.g, col.b, math.floor(255 * alpha))
            surface.DrawRect(tx, tyQ, 4, th)
            surface.SetDrawColor(col.r, col.g, col.b, math.floor(210 * alpha))
            surface.DrawOutlinedRect(tx, tyQ, tw, th, 1)
            draw.SimpleText(fitHudText(tst.title, "ZDF_Ext_Text", tw - 22), "ZDF_Ext_Text", tx + 14, tyQ + 16, Color(col.r, col.g, col.b, math.floor(255 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(fitHudText(tst.sub, "ZDF_Ext_Tiny", tw - 22), "ZDF_Ext_Tiny", tx + 14, tyQ + 34, Color(230, 230, 220, math.floor(235 * alpha)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            tyQ = tyQ + th + 6
        end
    end

    -- 3. Живые строки чата поверх НЕПРОЗРАЧНЫХ окон (инвентарь / торговцы / барахолка / задачи),
    --    чтобы не дублировать нативный чат GMod в прозрачном главном меню хаба!
    local log = E._ChatOverlayLog
    for i = #log, 1, -1 do
        if now >= (log[i].expire or 0) then table.remove(log, i) end
    end
    if isOpaqueOverlayOpen() and not E._ChatIsOpen and #log > 0 then
        local maxShow = math.min(8, #log)
        local maxW = math.min(540, math.floor(sw * 0.42))
        local rowH = 19
        local yBase = sh - barH - 42 - rowH * 0.5
        local bgTop = yBase - (maxShow - 1) * rowH - rowH * 0.5 - 6
        local bgH = maxShow * rowH + 12
        local newestAge = log[#log].expire - now
        local bgAlpha = math.Clamp(newestAge / 1.2, 0, 1)
        surface.SetDrawColor(6, 8, 7, math.floor(175 * bgAlpha))
        surface.DrawRect(14, bgTop, maxW + 16, bgH)
        surface.SetDrawColor(200, 174, 120, math.floor(140 * bgAlpha))
        surface.DrawRect(14, bgTop, 2, bgH)
        local row = 0
        for i = #log, #log - maxShow + 1, -1 do
            local entry = log[i]
            local alpha = math.Clamp((entry.expire - now) / 1.2, 0, 1)
            drawChatSegments(entry.segs, 22, yBase - row * rowH, maxW, alpha)
            row = row + 1
        end
    end

    -- 4. Минималистичный индикатор особого/ядовитого зомби при наведении прицела
    if not isOpaqueOverlayOpen() and IsValid(ply) and ply:Alive() and not GetGlobalBool("ZDF_InBunkerMap", false) then
        local tr = ply:GetEyeTrace()
        local target = tr and tr.Entity
        if IsValid(target) and (target:IsNPC() or target:IsNextBot()) and target:Health() > 0 then
            if tr.HitPos:DistToSqr(ply:GetShootPos()) <= 950 * 950 then
                local specId = target:GetNWString("ZDF_SpecZ", "")
                local cls = string.lower(target:GetClass() or "")
                local label = target:GetNWString("ZDF_SpecZLabel", "")
                local accent = nil
                if specId == "armored" then accent = Color(185, 200, 214)
                elseif specId == "runner" then accent = Color(165, 205, 240)
                elseif specId == "toxic" then accent = Color(145, 224, 108)
                elseif specId == "screamer" then accent = Color(196, 152, 232)
                elseif specId == "pyro" then accent = Color(235, 148, 86)
                elseif cls == "npc_poisonzombie" then label = "ЯДОВИТЫЙ"; accent = Color(152, 208, 118)
                elseif cls == "npc_antlionguard" then label = "СТРАЖ"; accent = Color(235, 178, 92)
                end
                if label ~= "" and accent then
                    local maxH = math.max(1, target:GetMaxHealth() > 0 and target:GetMaxHealth() or target:GetNWInt("ZDF_SpecZMaxHP", 100))
                    local frac = math.Clamp(target:Health() / maxH, 0, 1)
                    local bw, bh = 164, 5
                    local bx, by = math.floor(sw * 0.5 - bw * 0.5), math.floor(sh * 0.5 + 34)
                    draw.SimpleTextOutlined(label, "ZDF_Ext_Small", sw * 0.5, by - 11, accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
                    surface.SetDrawColor(10, 12, 10, 200)
                    surface.DrawRect(bx - 1, by - 1, bw + 2, bh + 2)
                    surface.SetDrawColor(accent.r, accent.g, accent.b, 230)
                    surface.DrawRect(bx, by, math.floor(bw * frac), bh)
                end
            end
        end
    end
end)
