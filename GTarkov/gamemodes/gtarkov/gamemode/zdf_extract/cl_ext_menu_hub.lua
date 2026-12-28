-- ============================================================================
-- GTarkov: Анимированное главное меню в стиле Escape from Tarkov (SPT 4.1.6)
-- Живая панорама текущей карты GMod + DOF-блюр + параллакс от мыши + дым/пыль
-- + металлический логотип GTARKOV + оранжевая плашка «В разработке»
-- + центрированные кнопки с гранж-плашкой + нижний бар EFT + Geneburn OST (11 треков).
-- Переход Меню <-> Рейд <-> Экстракт происходит МГНОВЕННО, без changelevel!
-- ============================================================================
if SERVER then return end

ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

local hubPanel = nil
local savedTHHudMode = nil
local hubCam = {
    map = nil,
    anchor = nil,
    lookAt = nil,
    ready = false,
}
local parallax = { x = 0, y = 0 }
local trans = {
    wasHub = false,
    wasOtherUI = false,
    enterAt = 0,
    blurPulse = 0,
}

-- Текстуры меню из materials/zdf_extract/menu/
local MAT = {}
local function getMat(key, path, flags)
    if MAT[key] ~= nil then return MAT[key] or nil end
    local m = Material(path, flags or "smooth")
    if m and not m:IsError() then
        MAT[key] = m
        return m
    end
    MAT[key] = false
    return nil
end

local function inHub()
    local ply = LocalPlayer()
    return IsValid(ply) and ply:GetNWBool("ZDF_InHub", false)
end
E.IsInMenuHub = inHub

E.HUB_BAR_H = 38
function E.GetHubBarHeight()
    if inHub() then return E.HUB_BAR_H end
    return 0
end

local bottomBar = nil
local hubView = "menu" -- "menu" | "maps"
local mapSearch = ""
local mapFilter = "all" -- "all" | "bunker" | "raid"
local mapSelected = nil

function E.RaiseHubBottomBar()
    if IsValid(bottomBar) and bottomBar:IsVisible() then
        bottomBar:SetZPos(55)
        if bottomBar.SetPopupStayAtBack then bottomBar:SetPopupStayAtBack(true) end
        if not E._ChatIsOpen then bottomBar:MoveToFront() end
    end
end

-- ВАЖНО: НЕ вызываем E.IsAnyUIOpen(), потому что он смотрит на vgui.CursorVisible()
-- и заставляет само меню скрывать само себя 60 раз в секунду!
local function anyOtherUIOpen()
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
    if gui.IsGameUIVisible() then return true end
    return false
end

-- Временно прячем зелёный силуэт TarkovHealth (делегируется в cl_ext_sharktonic.lua если загружен)
local function setTHHudHidden(hide)
    if E.Sharktonic and E.Sharktonic.ShouldHide then return end
    local cv = GetConVar("tarkov_health_hud_mode")
    if not cv then return end
    if hide then
        if savedTHHudMode == nil then
            local cur = cv:GetString()
            savedTHHudMode = (cur ~= "0") and cur or "2"
        end
        if cv:GetString() ~= "0" then
            RunConsoleCommand("tarkov_health_hud_mode", "0")
        end
    else
        if savedTHHudMode ~= nil then
            RunConsoleCommand("tarkov_health_hud_mode", savedTHHudMode)
            savedTHHudMode = nil
        end
    end
end

-- ════════════════════════════════════════════════════════════════════════════
-- МУЗЫКА ГЛАВНОГО МЕНЮ (GENEBURN OST — ВСЕ 11 ТРЕКОВ ИЗ resources.assets)
-- ════════════════════════════════════════════════════════════════════════════
local cvMusicOn  = CreateClientConVar("zdf_menu_music", "1", true, false, "Включить музыку главного меню (Geneburn OST)", 0, 1)
local cvMusicVol = CreateClientConVar("zdf_menu_music_vol", "0.35", true, false, "Громкость музыки главного меню (0.0 - 1.0)", 0, 1)
local cvMenuBlur = CreateClientConVar("zdf_menu_blur", "1", true, false, "DOF-размытие живой карты в главном меню", 0, 1)
local cvMenuFX   = CreateClientConVar("zdf_menu_fx", "1", true, false, "Дым и летающая пыль в главном меню", 0, 1)
E.CV_MenuMusic = cvMusicOn
E.CV_MenuMusicVol = cvMusicVol

local OST_PLAYLIST = {
    { file = "track1",  alt = "desolated",           title = "Desolated",           artist = "Geneburn" },
    { file = "track2",  alt = "prepare_for_escape",  title = "Prepare for Escape",  artist = "Geneburn" },
    { file = "track3",  alt = "frontier",            title = "Frontier",            artist = "Geneburn" },
    { file = "track4",  alt = "hostile_illusion",    title = "Hostile Illusion",    artist = "Geneburn" },
    { file = "track5",  alt = "dark_horizon",        title = "Dark Horizon",        artist = "Geneburn" },
    { file = "track6",  alt = "betrayal",            title = "Betrayal",            artist = "Geneburn" },
    { file = "track7",  alt = "the_blood_we_spill",  title = "The Blood We Spill",  artist = "Geneburn" },
    { file = "track8",  alt = "denial",              title = "Denial",              artist = "Geneburn" },
    { file = "track9",  alt = "echoes",              title = "Echoes",              artist = "Geneburn" },
    { file = "track10", alt = "rules_of_engagement", title = "Rules of Engagement", artist = "Geneburn" },
    { file = "track11", alt = "eclipse",             title = "Eclipse",             artist = "Geneburn" },
}

local MUSIC_DIR = "sound/zdf_eft/music/"
local MUSIC_EXTS = { ".mp3", ".ogg", ".wav" }

local mus = {
    scanned = false,
    tracks = {},
    failed = {},
    bag = {},
    history = {},
    cur = nil,
    ch = nil,
    loading = false,
    paused = false,
    curVol = 0,
    startedAt = 0,
    loadToken = 0,
    warnedMissing = false,
    lastThink = 0,
}

local function scanMusic()
    mus.scanned = true
    mus.tracks = {}
    mus.failed = {}
    mus.bag = {}
    for _, item in ipairs(OST_PLAYLIST) do
        local foundPath = nil
        for _, base in ipairs({ item.file, item.alt }) do
            for _, ext in ipairs(MUSIC_EXTS) do
                local p = MUSIC_DIR .. base .. ext
                if file.Exists(p, "GAME") then
                    foundPath = p
                    break
                end
            end
            if foundPath then break end
        end
        if foundPath then
            mus.tracks[#mus.tracks + 1] = {
                path = foundPath,
                file = item.file,
                title = item.title,
                artist = item.artist,
            }
        end
    end
    if #mus.tracks == 0 then
        if not mus.warnedMissing then
            mus.warnedMissing = true
            print("[GTarkov MUSIC] Треки не найдены в " .. MUSIC_DIR .. " (ожидаются track1..track11 .mp3/.ogg/.wav).")
        end
    else
        mus.warnedMissing = false
        print(string.format("[GTarkov MUSIC] Найдено треков OST: %d / %d", #mus.tracks, #OST_PLAYLIST))
    end
end
E.RescanMenuMusic = function()
    mus.scanned = false
    scanMusic()
end

local function refillBag()
    mus.bag = {}
    for i = 1, #mus.tracks do
        if not mus.failed[mus.tracks[i].path] then
            mus.bag[#mus.bag + 1] = i
        end
    end
    for i = #mus.bag, 2, -1 do
        local j = math.random(1, i)
        mus.bag[i], mus.bag[j] = mus.bag[j], mus.bag[i]
    end
    if #mus.bag > 1 and mus.cur and mus.tracks[mus.bag[#mus.bag]] == mus.cur then
        mus.bag[1], mus.bag[#mus.bag] = mus.bag[#mus.bag], mus.bag[1]
    end
end

local function stopMusicChannel()
    mus.loadToken = mus.loadToken + 1
    mus.loading = false
    if IsValid(mus.ch) then
        mus.ch:Stop()
    end
    mus.ch = nil
    mus.curVol = 0
end

local function playTrackEntry(entry, pushHistory)
    if not entry then return end
    if pushHistory and mus.cur and mus.cur ~= entry then
        mus.history[#mus.history + 1] = mus.cur
        if #mus.history > 20 then table.remove(mus.history, 1) end
    end
    stopMusicChannel()
    mus.cur = entry
    mus.paused = false
    mus.loading = true
    mus.startedAt = RealTime()
    local tok = mus.loadToken
    sound.PlayFile(entry.path, "noplay noblock", function(ch, errCode, errName)
        if tok ~= mus.loadToken then
            if IsValid(ch) then ch:Stop() end
            return
        end
        mus.loading = false
        if not IsValid(ch) then
            mus.failed[entry.path] = true
            print(string.format("[GTarkov MUSIC] Ошибка загрузки %s (%s: %s)", entry.path, tostring(errCode), tostring(errName)))
            timer.Simple(0.25, function()
                if inHub() and cvMusicOn:GetBool() and not mus.paused then
                    if E.MusicNext then E.MusicNext() end
                end
            end)
            return
        end
        mus.ch = ch
        mus.curVol = 0
        mus.startedAt = RealTime()
        ch:SetVolume(0)
        ch:Play()
    end)
end

local function pickNextTrack()
    if not mus.scanned then scanMusic() end
    if #mus.tracks == 0 then return nil end
    if #mus.bag == 0 then refillBag() end
    if #mus.bag == 0 then return nil end
    local idx = table.remove(mus.bag)
    return mus.tracks[idx]
end

function E.MusicNext()
    local nxt = pickNextTrack()
    if nxt then playTrackEntry(nxt, true) end
end

function E.MusicPrev()
    if IsValid(mus.ch) then
        local t = mus.ch:GetTime() or 0
        if t > 5 then
            mus.ch:SetTime(0)
            mus.paused = false
            mus.ch:Play()
            return
        end
    end
    local prev = table.remove(mus.history)
    if prev and not mus.failed[prev.path] then
        playTrackEntry(prev, false)
    elseif mus.cur and not mus.failed[mus.cur.path] then
        playTrackEntry(mus.cur, false)
    else
        E.MusicNext()
    end
end

function E.MusicTogglePause()
    if not mus.scanned then scanMusic() end
    if #mus.tracks == 0 then return end
    if not IsValid(mus.ch) then
        if not mus.loading then E.MusicNext() end
        return
    end
    mus.paused = not mus.paused
    if mus.paused then
        mus.ch:Pause()
    else
        mus.ch:Play()
    end
end

function E.MusicToggleMute()
    RunConsoleCommand("zdf_menu_music", cvMusicOn:GetBool() and "0" or "1")
end

function E.MusicGetInfo()
    local okCount = 0
    for i = 1, #mus.tracks do
        if not mus.failed[mus.tracks[i].path] then okCount = okCount + 1 end
    end
    return {
        title = mus.cur and mus.cur.title or nil,
        artist = mus.cur and mus.cur.artist or "Geneburn",
        file = mus.cur and mus.cur.file or nil,
        found = #mus.tracks,
        total = #OST_PLAYLIST,
        playable = okCount,
        playing = IsValid(mus.ch) and not mus.paused,
        paused = mus.paused,
        enabled = cvMusicOn:GetBool(),
        vol = math.Clamp(cvMusicVol:GetFloat(), 0, 1),
    }
end

local function updateMenuMusic(hub)
    local now = RealTime()
    local dt = (mus.lastThink > 0) and math.Clamp(now - mus.lastThink, 0, 0.25) or 0.016
    mus.lastThink = now

    if not mus.scanned then
        if hub then scanMusic() else return end
    end
    if #mus.tracks == 0 then return end

    local wantPlay = hub and cvMusicOn:GetBool() and (not mus.paused)
    local targetVol = wantPlay and math.Clamp(cvMusicVol:GetFloat(), 0, 1) or 0

    if wantPlay then
        if (not mus.loading) and (not IsValid(mus.ch)) then
            E.MusicNext()
            return
        end
        if IsValid(mus.ch) then
            local st = mus.ch:GetState()
            if st == GMOD_CHANNEL_STOPPED and (now - mus.startedAt) > 1.5 then
                E.MusicNext()
                return
            elseif st == GMOD_CHANNEL_PAUSED then
                mus.ch:Play()
            end
        end
    end

    if IsValid(mus.ch) then
        local speed = (targetVol > mus.curVol) and 0.55 or 1.15
        if mus.curVol < targetVol then
            mus.curVol = math.min(targetVol, mus.curVol + dt * speed)
        elseif mus.curVol > targetVol then
            mus.curVol = math.max(targetVol, mus.curVol - dt * speed)
        end
        mus.ch:SetVolume(mus.curVol)
        if (not wantPlay) and mus.curVol <= 0.004 then
            if not hub or not cvMusicOn:GetBool() then
                stopMusicChannel()
            end
        end
    end
end

hook.Add("ShutDown", "ZDF_Ext_MenuHubRestoreTH", function()
    setTHHudHidden(false)
    stopMusicChannel()
end)

concommand.Add("zdf_music_next", function() E.MusicNext() end)
concommand.Add("zdf_music_prev", function() E.MusicPrev() end)
concommand.Add("zdf_music_toggle", function() E.MusicToggleMute() end)
concommand.Add("zdf_music_pause", function() E.MusicTogglePause() end)
concommand.Add("zdf_music_rescan", function() E.RescanMenuMusic() end)
concommand.Add("zdf_music_status", function()
    local info = E.MusicGetInfo()
    print(string.format("[GTarkov MUSIC] enabled=%s vol=%.2f found=%d/%d track=%s (%s) playing=%s paused=%s",
        tostring(info.enabled), info.vol, info.found, info.total,
        tostring(info.title or "none"), tostring(info.file or "-"),
        tostring(info.playing), tostring(info.paused)))
end)

-- ════════════════════════════════════════════════════════════════════════════
-- ЖИВАЯ ПАНОРАМНАЯ КАМЕРА НА КАРТЕ GMOD + ПАРАЛЛАКС ОТ МЫШИ
-- ════════════════════════════════════════════════════════════════════════════
local function computePanoramicCam()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    local curMap = game.GetMap()
    local base = ply:GetPos() + Vector(0, 0, 72)

    local dirs = {}
    for a = 0, 315, 45 do
        local rad = math.rad(a)
        dirs[#dirs + 1] = Vector(math.cos(rad), math.sin(rad), 0)
    end

    local seeds = { base }
    for _, rad in ipairs({ 260, 560, 920 }) do
        for _, d in ipairs(dirs) do
            local tr = util.TraceHull({
                start = base,
                endpos = base + d * rad,
                mins = Vector(-16, -16, -16),
                maxs = Vector(16, 16, 16),
                mask = MASK_SOLID_BRUSHONLY,
            })
            if not tr.StartSolid then
                local pt = tr.HitPos - d * 48
                if pt:DistToSqr(base) > 120 * 120 then
                    seeds[#seeds + 1] = pt
                end
            end
        end
    end

    local bestScore = -1
    local bestCam, bestLook = base + Vector(-180, -180, 120), base + Vector(200, 0, 40)

    for _, sd in ipairs(seeds) do
        local upTr = util.TraceLine({ start = sd, endpos = sd + Vector(0, 0, 2600), mask = MASK_SOLID_BRUSHONLY })
        local isOpenSky = upTr.HitSky or ((upTr.HitPos.z - sd.z) > 900)
        local maxH = math.max(70, (upTr.HitPos.z - sd.z) - 85)
        local heights = isOpenSky
            and { math.min(maxH, 420), math.min(maxH, 260) }
            or  { math.min(maxH, 190), math.min(maxH, 110) }

        for _, h in ipairs(heights) do
            local camPt = sd + Vector(0, 0, h)
            local hull = util.TraceHull({
                start = sd,
                endpos = camPt,
                mins = Vector(-16, -16, -16),
                maxs = Vector(16, 16, 16),
                mask = MASK_SOLID_BRUSHONLY,
            })
            if hull.StartSolid then continue end
            camPt = hull.HitPos - Vector(0, 0, 16)
            for _, d in ipairs(dirs) do
                local fwd = Vector(d.x, d.y, isOpenSky and -0.14 or -0.06):GetNormalized()
                local seeTr = util.TraceLine({
                    start = camPt,
                    endpos = camPt + fwd * 3000,
                    mask = MASK_SOLID_BRUSHONLY,
                })
                local dist = seeTr.HitPos:Distance(camPt)
                local score = dist + (isOpenSky and 1400 or 0) + (seeTr.HitSky and 400 or 0)
                if score > bestScore then
                    bestScore = score
                    bestCam = camPt
                    bestLook = camPt + fwd * math.max(400, math.min(dist * 0.75, 1600))
                end
            end
        end
    end

    hubCam.map = curMap
    hubCam.anchor = bestCam
    hubCam.lookAt = bestLook
    hubCam.ready = true
end

hook.Add("CalcView", "ZDF_Ext_MenuHubCam", function(ply, pos, angles, fov)
    if not inHub() then
        hubCam.ready = false
        return
    end
    if (not hubCam.ready) or hubCam.map ~= game.GetMap() then
        computePanoramicCam()
    end

    -- Плавный параллакс от позиции мыши
    local mx = math.Clamp((gui.MouseX() / math.max(1, ScrW())) - 0.5, -0.5, 0.5)
    local my = math.Clamp((gui.MouseY() / math.max(1, ScrH())) - 0.5, -0.5, 0.5)
    parallax.x = Lerp(FrameTime() * 3.8, parallax.x, mx)
    parallax.y = Lerp(FrameTime() * 3.8, parallax.y, my)

    local t = RealTime()
    local orbit = math.sin(t * 0.11) * 58 + math.sin(t * 0.27) * 10 - parallax.x * 36
    local swayZ = math.sin(t * 0.17) * 14 + math.cos(t * 0.09) * 5 - parallax.y * 16
    local baseCam = hubCam.anchor or (pos + Vector(-180, -180, 120))
    local look = hubCam.lookAt or (pos + Vector(200, 0, 40))
    local baseAng = (look - baseCam):Angle()
    local right = baseAng:Right()
    local cand = baseCam + right * orbit + Vector(0, 0, swayZ)
    local safeTr = util.TraceHull({
        start = baseCam,
        endpos = cand,
        mins = Vector(-8, -8, -8),
        maxs = Vector(8, 8, 8),
        mask = MASK_SOLID_BRUSHONLY,
    })
    local finalPos = safeTr.HitPos
    local ang = (look - finalPos):Angle()
    ang.y = ang.y - parallax.x * 4.5 + math.sin(t * 0.08) * 1.1
    ang.p = math.Clamp(ang.p + parallax.y * 2.6 + math.sin(t * 0.14) * 0.6, -10, 22)
    ang.r = math.sin(t * 0.12) * 0.45 - parallax.x * 0.6

    local breathFov = 71 + math.sin(t * 0.15) * 1.4 - (trans.blurPulse or 0) * 3.0
    return {
        origin = finalPos,
        angles = ang,
        fov = breathFov,
        drawviewer = false,
    }
end)

-- Скрываем стандартный HL2/GMod HUD пока открыто меню хаба
local HUB_HIDE_HUD = {
    CHudHealth = true, CHudBattery = true, CHudAmmo = true,
    CHudSecondaryAmmo = true, CHudCrosshair = true, CHudWeaponSelection = true,
    CHudDamageIndicator = true,
}
hook.Add("HUDShouldDraw", "ZDF_Ext_MenuHubHideHUD", function(name)
    if inHub() and HUB_HIDE_HUD[name] then return false end
end)

-- ════════════════════════════════════════════════════════════════════════════
-- АТМОСФЕРНЫЕ ЭФФЕКТЫ: ДЫМ, ПЫЛЬ/БОКЕ, БЛЮР-ПЕРЕХОД
-- ════════════════════════════════════════════════════════════════════════════
local particles = {}
local smokeClouds = {}
local fxSeeded = false

local function seedFX()
    if fxSeeded then return end
    fxSeeded = true
    particles = {}
    for i = 1, 52 do
        local depth = (i <= 20) and 1 or ((i <= 40) and 2 or 3)
        particles[i] = {
            x = math.random(),
            y = math.random(),
            vx = (math.Rand(-0.014, 0.018)) * depth * 0.7,
            vy = (math.Rand(-0.022, -0.006)) * (0.65 + depth * 0.25),
            sz = (depth == 1) and math.Rand(3, 7) or ((depth == 2) and math.Rand(7, 15) or math.Rand(16, 30)),
            a  = (depth == 1) and math.Rand(45, 95) or ((depth == 2) and math.Rand(32, 75) or math.Rand(18, 42)),
            ph = math.Rand(0, math.pi * 2),
            tw = math.Rand(0.6, 1.9),
            dp = depth,
            warm = math.random() < 0.35,
        }
    end
    smokeClouds = {}
    for i = 1, 7 do
        smokeClouds[i] = {
            x = (i - 1) / 6.0 + math.Rand(-0.08, 0.08),
            y = (i <= 4) and math.Rand(0.62, 0.94) or math.Rand(0.18, 0.56),
            vx = math.Rand(0.006, 0.016) * (math.random() < 0.5 and 1 or -1),
            sz = math.Rand(460, 820),
            a  = (i <= 4) and math.Rand(24, 42) or math.Rand(12, 24),
            ph = math.Rand(0, math.pi * 2),
        }
    end
end

local function drawSceneBlur(amount, passes)
    if not cvMenuBlur:GetBool() or amount <= 0.05 then return end
    local mat = getMat("blur", "pp/blurscreen", "")
    if not mat then return end
    surface.SetDrawColor(255, 255, 255, 255)
    surface.SetMaterial(mat)
    passes = passes or 2
    local sw, sh = ScrW(), ScrH()
    for i = 1, passes do
        mat:SetFloat("$blur", (i / passes) * amount)
        mat:Recompute()
        render.UpdateScreenEffectTexture()
        surface.DrawTexturedRect(0, 0, sw, sh)
    end
end

local function drawAtmosphereFX(w, h, dt, t)
    if not cvMenuFX:GetBool() then return end
    seedFX()

    local smokeMat = getMat("smoke", "zdf_extract/menu/smoke_puff.png", "smooth")
    if smokeMat then
        surface.SetMaterial(smokeMat)
        for _, c in ipairs(smokeClouds) do
            c.x = c.x + c.vx * dt
            if c.x > 1.35 then c.x = -0.35 elseif c.x < -0.35 then c.x = 1.35 end
            local px = (c.x - parallax.x * 0.03) * w
            local py = (c.y + math.sin(t * 0.14 + c.ph) * 0.025 - parallax.y * 0.02) * h
            local sz = c.sz * (h / 1080)
            local a = c.a * (0.85 + 0.15 * math.sin(t * 0.25 + c.ph))
            surface.SetDrawColor(168, 178, 170, math.floor(a))
            surface.DrawTexturedRect(px - sz * 0.5, py - sz * 0.5, sz, sz)
        end
    end

    local dotMat = getMat("particle", "zdf_extract/menu/soft_particle.png", "smooth")
    if dotMat then
        surface.SetMaterial(dotMat)
        for _, p in ipairs(particles) do
            p.x = p.x + (p.vx + math.sin(t * 0.45 + p.ph) * 0.004) * dt
            p.y = p.y + p.vy * dt
            if p.y < -0.05 then p.y = 1.05; p.x = math.random() end
            if p.x < -0.05 then p.x = 1.05 elseif p.x > 1.05 then p.x = -0.05 end
            local px = (p.x - parallax.x * (0.015 * p.dp)) * w
            local py = (p.y - parallax.y * (0.012 * p.dp)) * h
            local sz = p.sz * (h / 1080)
            local tw = 0.55 + 0.45 * math.sin(t * p.tw + p.ph)
            local a = math.floor(p.a * tw)
            if p.warm then
                surface.SetDrawColor(238, 224, 188, a)
            else
                surface.SetDrawColor(214, 226, 222, a)
            end
            surface.DrawTexturedRect(px - sz * 0.5, py - sz * 0.5, sz, sz)
        end
    end
end

-- ════════════════════════════════════════════════════════════════════════════
-- ШРИФТЫ GTARKOV
-- ════════════════════════════════════════════════════════════════════════════
local lastFontH = 0
local function ensureFonts()
    local sh = math.Clamp(ScrH() / 1080, 0.72, 1.35)
    if E._HubFontsReady and lastFontH == ScrH() then return sh end
    E._HubFontsReady = true
    lastFontH = ScrH()
    local fn = (E.TI and E.TI.FontName and E.TI.FontName()) or "Bender"
    local function F(nm, sz, wt)
        surface.CreateFont(nm, {
            font = fn,
            size = math.max(11, math.floor(sz * sh)),
            weight = wt or 500,
            antialias = true,
            extended = true,
        })
    end
    F("ZDFHub.Btn",         34, 400)
    F("ZDFHub.BtnHover",    34, 700)
    F("ZDFHub.BannerTitle", 19, 700)
    F("ZDFHub.BannerSub",   14, 500)
    F("ZDFHub.Bar",         15, 600)
    F("ZDFHub.BarAct",      15, 700)
    F("ZDFHub.Micro",       14, 500)
    F("ZDFHub.ModalTitle",  24, 700)
    F("ZDFHub.ModalText",   16, 500)
    -- Совместимость со старыми ссылками
    F("ZDFHub.Title",       38, 700)
    F("ZDFHub.Sub",         14, 600)
    F("ZDFHub.Stat",        16, 600)
    return sh
end

local function playHubUI(key)
    if E.PlayUISound then E.PlayUISound(key) end
end

local function triggerTransition()
    -- Без задержек и всплесков блюра: переключение вкладок мгновенное (как в EFT)
    trans.blurPulse = 0
end

-- ════════════════════════════════════════════════════════════════════════════
-- ПОСТОЯННЫЙ НИЖНИЙ БАР EFT (1-В-1 ПО СКРИНУ ОРИГИНАЛЬНОГО EFT / SPT 4.1.6):
-- Чёрная полоса снизу: слева «≡ ГЛАВНОЕ МЕНЮ» + профиль/деньги/HP,
-- справа плотный ряд «ПЕРСОНАЖ» / «ТОРГОВЦЫ» / «БАРАХОЛКА» + «⚙».
-- Использует иконки и звук клика из Tarkov Inventory с безопасным fallback.
-- ════════════════════════════════════════════════════════════════════════════
local function isInvVisible()
    return IsValid(E._TarkovScreen) and E._TarkovScreen:IsVisible()
end

local hasTIBarClick = nil
local function playBottomBarClick()
    if hasTIBarClick == nil then
        hasTIBarClick = file.Exists("sound/tarkov_inventory/ui/button_bottombar_click.ogg", "GAME")
    end
    if hasTIBarClick then
        surface.PlaySound("tarkov_inventory/ui/button_bottombar_click.ogg")
    else
        playHubUI("ui_click")
    end
end

local function createBottomBar()
    if IsValid(bottomBar) then return bottomBar end
    ensureFonts()

    local bar = vgui.Create("EditablePanel")
    bar:SetSize(ScrW(), E.HUB_BAR_H)
    bar:SetPos(0, ScrH() - E.HUB_BAR_H)
    bar:SetZPos(55)
    bar:MakePopup()
    if bar.SetPopupStayAtBack then bar:SetPopupStayAtBack(true) end
    bar:SetKeyboardInputEnabled(false)
    bar:SetMouseInputEnabled(true)
    bar.Paint = function(_, bw, bh)
        -- Почти чистый чёрный фон и тонкая верхняя кромка 1px как в оригинальном EFT
        surface.SetDrawColor(2, 3, 3, 254)
        surface.DrawRect(0, 0, bw, bh)
        surface.SetDrawColor(42, 45, 43, 244)
        surface.DrawRect(0, 0, bw, 1)
    end

    local leftBtns = {}
    local rightBtns = {}
    local function mkBarTab(targetList, id, label, iconCfg, isActiveFn, onClick, opts)
        opts = opts or {}
        local b = vgui.Create("DButton", bar)
        b:SetText("")
        b._id = id
        b._label = label or ""
        b._iconCfg = iconCfg
        b._padX = opts.padX or 20
        b._minW = opts.minW or 44
        b._iconOnly = opts.iconOnly or false
        b._drawLeftSep = opts.drawLeftSep or false
        b._drawRightSep = opts.drawRightSep or false
        b._showQuestBadge = opts.showQuestBadge or false
        b._wasHov = false
        if opts.tooltip then b:SetTooltip(opts.tooltip) end

        b.CalcWidth = function(s)
            if s._iconOnly then return s._minW end
            surface.SetFont("ZDFHub.BarAct")
            local tw = surface.GetTextSize(s._label)
            local iw = s._iconCfg and ((s._iconCfg.sz or 16) + (s._iconCfg.gap or 9)) or 0
            return math.max(s._minW, tw + iw + s._padX * 2)
        end

        b.Paint = function(s, bw, bh)
            local act = isActiveFn()
            local hov = s:IsHovered()
            if hov and not s._wasHov then
                s._wasHov = true
                playHubUI("ui_hover")
            elseif not hov then
                s._wasHov = false
            end

            if act then
                -- Ровная матовая светло-кремово-серая плашка активной вкладки (1-в-1 как EFT SPT)
                surface.SetDrawColor(164, 162, 149, 255)
                surface.DrawRect(1, 1, bw - 2, bh - 2)
                local tabMat = getMat("tab_active", "zdf_extract/menu/tab_active_bar.png", "smooth")
                if tabMat then
                    surface.SetDrawColor(235, 233, 222, 45)
                    surface.SetMaterial(tabMat)
                    surface.DrawTexturedRect(1, 1, bw - 2, bh - 2)
                end
                surface.SetDrawColor(206, 204, 190, 190)
                surface.DrawRect(1, 1, bw - 2, 1)
                surface.SetDrawColor(124, 122, 112, 150)
                surface.DrawRect(1, bh - 2, bw - 2, 1)
                surface.SetDrawColor(6, 7, 7, 240)
                surface.DrawRect(0, 1, 1, bh - 1)
                surface.DrawRect(bw - 1, 1, 1, bh - 1)
            elseif hov then
                surface.SetDrawColor(34, 37, 35, 250)
                surface.DrawRect(1, 1, bw - 2, bh - 2)
                surface.SetDrawColor(138, 140, 128, 220)
                surface.DrawRect(1, 1, bw - 2, 1)
                surface.SetDrawColor(5, 6, 6, 235)
                surface.DrawRect(0, 1, 1, bh - 1)
                surface.DrawRect(bw - 1, 1, 1, bh - 1)
            else
                -- Тёмно-угольная плашка EFT, чуть светлее чистого чёрного фона между блоками
                surface.SetDrawColor(18, 20, 20, 248)
                surface.DrawRect(1, 1, bw - 2, bh - 2)
                surface.SetDrawColor(36, 39, 38, 220)
                surface.DrawRect(1, 1, bw - 2, 1)
                surface.SetDrawColor(10, 11, 11, 220)
                surface.DrawRect(1, bh - 2, bw - 2, 1)
                surface.SetDrawColor(5, 6, 6, 235)
                surface.DrawRect(0, 1, 1, bh - 1)
                surface.DrawRect(bw - 1, 1, 1, bh - 1)
            end

            local tc = act and Color(14, 14, 12) or (hov and Color(244, 242, 232) or Color(196, 198, 190))

            -- Подбор иконки: приоритет оригинальным спрайтам Tarkov Inventory (если аддон стоит)
            local cfg = s._iconCfg
            local icMat, icTint = nil, tc
            if cfg then
                if act and cfg.tiOn then
                    icMat = getMat("ti_" .. cfg.tiOn, "tarkov_inventory/" .. cfg.tiOn .. ".png", "smooth")
                    if icMat then icTint = Color(255, 255, 255, 255) end
                elseif (not act) and cfg.ti then
                    icMat = getMat("ti_" .. cfg.ti, "tarkov_inventory/" .. cfg.ti .. ".png", "smooth")
                    if icMat then icTint = hov and Color(255, 255, 255, 255) or Color(214, 216, 208, 240) end
                end
                if not icMat and cfg.fb then
                    icMat = getMat("ico_" .. cfg.fb, "zdf_extract/menu/ico_" .. cfg.fb .. ".png", "smooth")
                    icTint = tc
                end
            end

            local isz = (cfg and cfg.sz) or 16
            local ih = (cfg and cfg.h) or isz
            local igap = (cfg and cfg.gap) or 9

            if s._iconOnly then
                if icMat then
                    surface.SetDrawColor(icTint)
                    surface.SetMaterial(icMat)
                    surface.DrawTexturedRect(math.floor((bw - isz) * 0.5), math.floor((bh - ih) * 0.5), isz, ih)
                end
            else
                local font = act and "ZDFHub.BarAct" or "ZDFHub.Bar"
                surface.SetFont(font)
                local tw = surface.GetTextSize(s._label)
                local totalW = (icMat and (isz + igap) or 0) + tw
                local x0 = math.floor((bw - totalW) * 0.5)
                if icMat then
                    surface.SetDrawColor(icTint)
                    surface.SetMaterial(icMat)
                    surface.DrawTexturedRect(x0, math.floor((bh - ih) * 0.5), isz, ih)
                    x0 = x0 + isz + igap
                end
                draw.SimpleText(s._label, font, x0, math.floor(bh * 0.5), tc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
            if s._showQuestBadge and E.QuestsUI and E.QuestsUI.GetBadgeInfo then
                local av, rd = E.QuestsUI.GetBadgeInfo()
                if rd > 0 or av > 0 then
                    local bCol = rd > 0 and Color(238, 194, 88) or Color(122, 206, 132)
                    surface.SetDrawColor(bCol)
                    local cntTxt = tostring(rd > 0 and rd or av)
                    local bW = (#cntTxt >= 2) and 19 or 14
                    surface.DrawRect(bw - bW - 3, 4, bW, 13)
                    draw.SimpleText(cntTxt, "ZDFHub.Micro", bw - bW * 0.5 - 3, 10, Color(12, 14, 12), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
            end
        end

        b.DoClick = function()
            playBottomBarClick()
            onClick()
        end

        targetList[#targetList + 1] = b
        return b
    end

    -- ── СЛЕВА: «≡ ГЛАВНОЕ МЕНЮ» + компактный бейдж игрока (деньги • HP) ──
    mkBarTab(leftBtns, "menu", "ГЛАВНОЕ МЕНЮ",
        { fb = "menu", sz = 16, gap = 10 },
        function() return not isInvVisible() end,
        function()
            triggerTransition()
            if E.CloseInventoryIfOpen then E.CloseInventoryIfOpen() end
            hubView = "menu"
            if IsValid(hubPanel) and hubPanel.SetHubView then hubPanel:SetHubView("menu") end
        end,
        { padX = 20, drawRightSep = true }
    )

    local statusBadge = vgui.Create("DPanel", bar)
    statusBadge.Paint = function(_, bw, bh)
        if bw < 90 then return end
        local prof = E.ClientState and E.ClientState.prof
        local cashTxt = E.FormatMoney and E.FormatMoney((prof and prof.cash) or 0) or tostring((prof and prof.cash) or 0)
        local ply = LocalPlayer()
        local hpTxt = IsValid(ply) and string.format("%d/%d HP", math.max(0, ply:Health()), math.max(1, ply:GetMaxHealth())) or ""
        local ic = getMat("ico_squad", "zdf_extract/menu/ico_squad.png", "smooth")
        surface.SetFont("ZDFHub.Bar")
        local cashW = surface.GetTextSize(cashTxt)
        local sepW = surface.GetTextSize("  •  ")
        local hpW = surface.GetTextSize(hpTxt)
        local showHp = (bw >= (ic and 22 or 0) + cashW + sepW + hpW + 24)
        local x0 = 14
        if ic then
            surface.SetDrawColor(168, 172, 162, 210)
            surface.SetMaterial(ic)
            surface.DrawTexturedRect(x0, math.floor((bh - 16) * 0.5), 16, 16)
            x0 = x0 + 23
        end
        draw.SimpleText(cashTxt, "ZDFHub.Bar", x0, math.floor(bh * 0.5), Color(224, 196, 108), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if showHp and hpTxt ~= "" then
            x0 = x0 + cashW
            draw.SimpleText("  •  ", "ZDFHub.Bar", x0, math.floor(bh * 0.5), Color(96, 102, 94), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            x0 = x0 + sepW
            draw.SimpleText(hpTxt, "ZDFHub.Bar", x0, math.floor(bh * 0.5), Color(148, 206, 98), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    -- ── СПРАВА (1-в-1 EFT): «ПЕРСОНАЖ» / «ТОРГОВЦЫ» / «БАРАХОЛКА» / «⚙» ──
    mkBarTab(rightBtns, "gear", "ПЕРСОНАЖ",
        { ti = "tab_gear", tiOn = "tab_gear_on", fb = "char", sz = 20, h = 19, gap = 8 },
        function()
            if not isInvVisible() then return false end
            local t = E.GetActiveInvTab and E.GetActiveInvTab() or "gear"
            return t == "gear" or t == "health"
        end,
        function()
            triggerTransition()
            if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("gear")
            elseif E.OpenInventory then E.OpenInventory("gear") end
        end,
        { padX = 22, drawLeftSep = true }
    )
    mkBarTab(rightBtns, "tasks", "ЗАДАЧИ",
        { ti = "tab_tasks", tiOn = "tab_tasks_on", fb = "traders", sz = 18, gap = 8 },
        function()
            if not isInvVisible() then return false end
            return (E.GetActiveInvTab and E.GetActiveInvTab() or "") == "tasks"
        end,
        function()
            triggerTransition()
            if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("tasks")
            elseif E.OpenInventory then E.OpenInventory("tasks") end
        end,
        { padX = 20, drawLeftSep = true, showQuestBadge = true }
    )
    mkBarTab(rightBtns, "trader", "ТОРГОВЦЫ",
        { fb = "traders", sz = 18, gap = 8 },
        function()
            if not isInvVisible() then return false end
            local t = E.GetActiveInvTab and E.GetActiveInvTab() or ""
            return t == "trader" or t == "sell"
        end,
        function()
            triggerTransition()
            if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("trader")
            elseif E.OpenInventory then E.OpenInventory("trader") end
        end,
        { padX = 20, drawLeftSep = true }
    )
    mkBarTab(rightBtns, "flea", "БАРАХОЛКА",
        { fb = "flea", sz = 16, gap = 8 },
        function()
            if not isInvVisible() then return false end
            local t = E.GetActiveInvTab and E.GetActiveInvTab() or ""
            return t == "flea"
        end,
        function()
            triggerTransition()
            if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("flea")
            elseif E.OpenInventory then E.OpenInventory("flea") end
        end,
        { padX = 20, drawLeftSep = true }
    )
    mkBarTab(rightBtns, "settings", "",
        { fb = "settings", sz = 17, gap = 0 },
        function() return IsValid(E._RaidFrame) and E._RaidFrame:IsVisible() end,
        function()
            if E.OpenSettingsUI then E.OpenSettingsUI("raid")
            else RunConsoleCommand("gtarkov_set") end
        end,
        { iconOnly = true, minW = 46, drawLeftSep = true, tooltip = "Настройки (gtarkov_set)" }
    )

    bar.PerformLayout = function(_, w, h)
        local gap = 2
        local lx = 0
        for i, b in ipairs(leftBtns) do
            local bw = b:CalcWidth()
            b:SetPos(lx, 0)
            b:SetSize(bw, h)
            lx = lx + bw + (i < #leftBtns and gap or 0)
        end

        local totalR = 0
        local rWidths = {}
        for i, b in ipairs(rightBtns) do
            rWidths[i] = b:CalcWidth()
            totalR = totalR + rWidths[i]
        end
        local totalGaps = gap * math.max(0, #rightBtns - 1)

        -- Если экран очень узкий, аккуратно поджимаем правые вкладки, сохраняя кликабельность
        local availR = math.max(120, w - lx - totalGaps)
        local scaleR = (totalR > availR) and (availR / totalR) or 1
        local rx = w
        for i = #rightBtns, 1, -1 do
            local b = rightBtns[i]
            local bw = math.max(b._iconOnly and 36 or 72, math.floor(rWidths[i] * scaleR))
            rx = rx - bw
            b:SetPos(rx, 0)
            b:SetSize(bw, h)
            if i > 1 then rx = rx - gap end
        end

        local badgeW = math.max(0, rx - lx)
        statusBadge:SetVisible(badgeW >= 100)
        statusBadge:SetPos(lx, 0)
        statusBadge:SetSize(badgeW, h)
    end
    bar:InvalidateLayout(true)

    bottomBar = bar
    E._HubBottomBar = bar
    return bar
end

-- ════════════════════════════════════════════════════════════════════════════
-- СОЗДАНИЕ ПАНЕЛИ ГЛАВНОГО МЕНЮ GTARKOV + ИНТЕГРИРОВАННЫЙ ВЫБОР КАРТ
-- ════════════════════════════════════════════════════════════════════════════
local function fmtDurSimple(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    if sec <= 0 then return "∞" end
    return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

local function createHubPanel()
    if IsValid(hubPanel) then return hubPanel end
    ensureFonts()

    local f = vgui.Create("EditablePanel")
    f:SetSize(ScrW(), ScrH() - E.HUB_BAR_H)
    f:SetPos(0, 0)
    f:SetZPos(10)
    f:MakePopup()
    if f.SetPopupStayAtBack then f:SetPopupStayAtBack(true) end
    f:SetKeyboardInputEnabled(false) -- пропускает Escape / Tab / H / ~
    f:SetMouseInputEnabled(true)
    E._HubPanel = f
    f._lastFrame = RealTime()

    -- ───────────────────────────────────────────────────────────
    -- ВИД 1: ГЛАВНОЕ МЕНЮ (ТОЛЬКО 3 КНОПКИ: В РЕЙД / ИНВЕНТАРЬ / ТОРГОВЛЯ)
    -- ───────────────────────────────────────────────────────────
    local menuWrap = vgui.Create("DPanel", f)
    menuWrap.Paint = function() end

    local mainBtns = {}
    local function addCenterBtn(label, hoverIconKey, fn)
        local b = vgui.Create("DButton", menuWrap)
        b:SetText("")
        b._label = label
        b._hov = 0
        b._wasHov = false
        b._iconKey = hoverIconKey
        b.Paint = function(s, bw, bh)
            local hov = s:IsHovered()
            if hov and not s._wasHov then
                s._wasHov = true
                playHubUI("ui_hover")
            elseif not hov then
                s._wasHov = false
            end
            s._hov = hov and 1 or 0

            local barMat = getMat("btn_hover", "zdf_extract/menu/btn_hover_bar.png", "smooth")
            if s._hov > 0.02 then
                local a = math.floor(255 * s._hov)
                surface.SetDrawColor(0, 0, 0, math.floor(150 * s._hov))
                surface.DrawRect(4, 5, bw - 8, bh - 4)
                if barMat then
                    surface.SetDrawColor(255, 255, 255, a)
                    surface.SetMaterial(barMat)
                    local padX = math.floor((1 - s._hov) * 18)
                    surface.DrawTexturedRect(padX, 0, bw - padX * 2, bh)
                else
                    surface.SetDrawColor(204, 198, 168, a)
                    surface.DrawRect(0, 0, bw, bh)
                end
                if s._iconKey then
                    local ic = getMat("ico_" .. s._iconKey, "zdf_extract/menu/ico_" .. s._iconKey .. ".png", "smooth")
                    if ic then
                        local isz = math.floor(bh * 0.54)
                        surface.SetDrawColor(20, 18, 15, math.floor(230 * s._hov))
                        surface.SetMaterial(ic)
                        surface.DrawTexturedRect(22, math.floor((bh - isz) * 0.5), isz, isz)
                    end
                end
            end

            local useHoverStyle = s._hov > 0.45
            local tx, ty = bw * 0.5, bh * 0.5
            if not useHoverStyle then
                draw.SimpleText(s._label, "ZDFHub.Btn", tx + 1, ty + 2, Color(0, 0, 0, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(s._label, "ZDFHub.Btn", tx, ty, Color(238, 236, 224, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                draw.SimpleText(s._label, "ZDFHub.BtnHover", tx, ty, Color(16, 15, 12, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
        b.DoClick = function()
            playHubUI("ui_forward")
            fn()
        end
        mainBtns[#mainBtns + 1] = b
        return b
    end

    addCenterBtn("В РЕЙД", "map", function()
        triggerTransition()
        f:SetHubView("maps")
    end)
    addCenterBtn("ИНВЕНТАРЬ", "char", function()
        triggerTransition()
        if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("gear")
        elseif E.OpenInventory then E.OpenInventory("gear") end
    end)
    addCenterBtn("ТОРГОВЛЯ", "traders", function()
        triggerTransition()
        if E.OpenOrSwitchInventory then E.OpenOrSwitchInventory("trader")
        elseif E.OpenInventory then E.OpenInventory("trader") end
    end)

    -- Компактный мини-плеер Geneburn OST прямо над правым краем нижнего бара
    local mp = vgui.Create("DPanel", menuWrap)
    mp:SetSize(430, 28)
    mp.Paint = function(_, w, h)
        local info = E.MusicGetInfo and E.MusicGetInfo() or nil
        if not info or info.found == 0 then return end
        local txt = info.enabled
            and (info.title and (info.artist .. " — " .. info.title) or "Geneburn OST")
            or  "Музыка выкл."
        if info.paused and info.enabled then
            txt = "Пауза — " .. (info.title or "Geneburn")
        end
        local ic = getMat("ico_music", "zdf_extract/menu/ico_music.png", "smooth")
        local tx = w - 122
        draw.SimpleText(txt, "ZDFHub.Micro", tx, h * 0.5, info.enabled and Color(208, 206, 192, 225) or Color(128, 132, 124, 190), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        if ic then
            surface.SetFont("ZDFHub.Micro")
            local tw = surface.GetTextSize(txt)
            surface.SetDrawColor(info.enabled and Color(206, 190, 140, 215) or Color(120, 124, 118, 150))
            surface.SetMaterial(ic)
            surface.DrawTexturedRect(tx - tw - 19, math.floor((h - 13) * 0.5), 13, 13)
        end
    end
    local function mkMusicBtn(x, label, tip, fn)
        local b = vgui.Create("DButton", mp)
        b:SetPos(x, 3); b:SetSize(24, 22); b:SetText("")
        b:SetTooltip(tip)
        b.Paint = function(s, w, h)
            local info = E.MusicGetInfo and E.MusicGetInfo() or { found = 0, enabled = true, paused = false }
            if info.found == 0 then return end
            local hov = s:IsHovered()
            surface.SetDrawColor(hov and Color(196, 192, 165, 220) or Color(16, 18, 16, 190))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(hov and Color(235, 228, 196) or Color(76, 82, 74, 190))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            local lbl = isfunction(label) and label(info) or label
            draw.SimpleText(lbl, "ZDFHub.Micro", w * 0.5, h * 0.5, hov and Color(16, 16, 14) or Color(214, 216, 206), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        b.DoClick = function()
            local info = E.MusicGetInfo and E.MusicGetInfo() or { found = 0 }
            if info.found == 0 then return end
            playHubUI("ui_click")
            fn()
        end
        return b
    end
    mkMusicBtn(316, "◄", "Предыдущий трек", function() E.MusicPrev() end)
    mkMusicBtn(344, function(info) return (info.paused or not info.playing) and "►" or "❚❚" end, "Пауза / продолжить", function() E.MusicTogglePause() end)
    mkMusicBtn(372, "►|", "Следующий трек", function() E.MusicNext() end)
    mkMusicBtn(400, function(info) return info.enabled and "♪" or "×" end, "Вкл / выкл музыку", function() E.MusicToggleMute() end)

    -- ───────────────────────────────────────────────────────────
    -- ВИД 2: ИНТЕГРИРОВАННЫЙ ВЫБОР КАРТ (EFT LOCATION SELECT)
    -- ───────────────────────────────────────────────────────────
    local mapsWrap = vgui.Create("DPanel", f)
    mapsWrap:SetVisible(false)
    mapsWrap.Paint = function() end

    local mapsHead = vgui.Create("DPanel", mapsWrap)
    mapsHead.Paint = function(_, w, h)
        surface.SetDrawColor(12, 14, 12, 230)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(196, 102, 34, 230)
        surface.DrawRect(0, 0, 3, h)
        surface.SetDrawColor(66, 72, 60, 210)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("ВЫБОР ЛОКАЦИИ", "ZDFHub.ModalTitle", 16, h * 0.5, Color(238, 234, 218), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    local btnBack = vgui.Create("DButton", mapsHead)
    btnBack:SetText("")
    btnBack.Paint = function(s, w, h)
        local hov = s:IsHovered()
        surface.SetDrawColor(hov and Color(155, 156, 143, 240) or Color(24, 28, 24, 235))
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(hov and Color(232, 208, 154) or Color(78, 84, 72))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("◄ НАЗАД", "ZDFHub.BarAct", w * 0.5, h * 0.5, hov and Color(16, 16, 14) or Color(224, 222, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btnBack.DoClick = function()
        playHubUI("ui_back")
        triggerTransition()
        f:SetHubView("menu")
    end

    local searchWrap = vgui.Create("DPanel", mapsHead)
    searchWrap.Paint = function(_, w, h)
        surface.SetDrawColor(10, 12, 10, 245)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(mapSearch ~= "" and Color(200, 174, 120) or Color(66, 72, 60))
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    local searchBox = vgui.Create("DTextEntry", searchWrap)
    searchBox:SetFont("ZDFHub.Bar")
    searchBox:SetTextColor(Color(232, 228, 216))
    searchBox:SetCursorColor(Color(200, 174, 120))
    searchBox:SetDrawBackground(false)
    searchBox:SetPlaceholderText("Поиск карты...")
    if searchBox.SetPlaceholderColor then searchBox:SetPlaceholderColor(Color(112, 118, 108)) end
    searchBox:SetUpdateOnType(true)
    searchBox.OnGetFocus = function()
        if IsValid(f) then f:SetKeyboardInputEnabled(true) end
    end
    searchBox.OnLoseFocus = function()
        if IsValid(f) then f:SetKeyboardInputEnabled(false) end
    end
    searchBox.OnValueChange = function(_, val)
        mapSearch = string.Trim(string.lower(val or ""))
        if f.RebuildMapGrid then f:RebuildMapGrid() end
    end

    local filterBtns = {}
    local filterDefs = {
        { id = "all",    lbl = "ВСЕ"    },
        { id = "bunker", lbl = "БУНКЕР" },
        { id = "raid",   lbl = "РЕЙД"   },
    }
    for _, fd in ipairs(filterDefs) do
        local fb = vgui.Create("DButton", mapsHead)
        fb:SetText("")
        fb._id = fd.id
        fb.Paint = function(s, w, h)
            local act = (mapFilter == s._id)
            local hov = s:IsHovered()
            surface.SetDrawColor(act and Color(196, 102, 34, 225) or (hov and Color(42, 46, 40, 235) or Color(20, 24, 20, 235)))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(act and Color(240, 158, 72) or Color(66, 72, 60))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(fd.lbl, "ZDFHub.Micro", w * 0.5, h * 0.5, act and Color(18, 14, 10) or Color(216, 214, 202), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        fb.DoClick = function()
            playHubUI("ui_click")
            mapFilter = fd.id
            if f.RebuildMapGrid then f:RebuildMapGrid() end
        end
        filterBtns[#filterBtns + 1] = fb
    end

    -- Сетка карт (левая колонка)
    local mapScroll = vgui.Create("DScrollPanel", mapsWrap)
    local vbar = mapScroll:GetVBar()
    if IsValid(vbar) then
        vbar:SetWide(6)
        vbar.Paint = function(_, w, h) surface.SetDrawColor(14, 16, 14, 180); surface.DrawRect(0, 0, w, h) end
        vbar.btnUp.Paint = function() end
        vbar.btnDown.Paint = function() end
        vbar.btnGrip.Paint = function(s, w, h)
            surface.SetDrawColor(s:IsHovered() and Color(200, 174, 120) or Color(78, 84, 72))
            surface.DrawRect(0, 0, w, h)
        end
    end
    local mapCanvas = vgui.Create("DPanel", mapScroll)
    mapCanvas.Paint = function() end

    -- Правая панель брифинга выбранной карты
    local brief = vgui.Create("DPanel", mapsWrap)
    local deployBtn
    local function doDeployMapNow(targetMap)
        targetMap = string.Trim(tostring(targetMap or ""))
        if targetMap == "" then return end
        local curLower = string.lower(game.GetMap() or "")
        if string.lower(targetMap) == curLower then
            playHubUI("raid_start")
            net.Start("ZDF_Ext_HubDeploy"); net.SendToServer()
        else
            if E.IsAdmin and not E.IsAdmin(LocalPlayer()) then
                playHubUI("ui_back")
                return
            end
            playHubUI("raid_start")
            net.Start("ZDF_Ext_AdminCmd")
                net.WriteString("start_raid")
                net.WriteString(targetMap)
            net.SendToServer()
        end
    end

    -- Последнее предупреждение: если HP ниже 60%, высадка требует подтверждения двумя кнопками
    -- («ВСЁ РАВНО ВЫХОДИТЬ» / «ОТМЕНА — СНАЧАЛА ПОДЛЕЧИТЬСЯ»). Высадка в бункер не спрашивает.
    local function doDeployMap(targetMap)
        targetMap = string.Trim(tostring(targetMap or ""))
        if targetMap == "" then return end
        local bunkerLower = string.lower((E.GetCachedBunkerMap and E.GetCachedBunkerMap()) or (E.GetBunkerMap and E.GetBunkerMap()) or "")
        local isBunkerTarget = bunkerLower ~= "" and string.lower(targetMap) == bunkerLower
        if not isBunkerTarget and E.LowHpWarnInfo and E.LowHpWarnInfo() and E.LowHpConfirm then
            playHubUI("ui_back")
            E.LowHpConfirm(function() doDeployMapNow(targetMap) end)
            return
        end
        doDeployMapNow(targetMap)
    end

    brief.Paint = function(_, w, h)
        local curLower = string.lower(game.GetMap() or "")
        local bunkerLower = string.lower((E.GetCachedBunkerMap and E.GetCachedBunkerMap()) or (E.GetBunkerMap and E.GetBunkerMap()) or "gm_construct")
        local sel = mapSelected or game.GetMap()
        local isCur = (string.lower(sel) == curLower)
        local isBunk = (string.lower(sel) == bunkerLower)

        surface.SetDrawColor(12, 14, 12, 236)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(isCur and Color(118, 196, 132, 220) or Color(196, 102, 34, 220))
        surface.DrawRect(0, 0, w, 2)
        surface.SetDrawColor(68, 74, 62, 225)
        surface.DrawOutlinedRect(0, 0, w, h, 1)

        -- Превью выбранной карты (cover без растягивания)
        local pvW = w - 24
        local pvH = math.Clamp(math.floor(math.min(h * 0.36, pvW * 0.72)), 110, 230)
        local drewThumb = E.DrawMapThumb and E.DrawMapThumb(sel, 12, 12, pvW, pvH, 235) or false
        if not drewThumb then
            local thumb = E.GetMapThumb and E.GetMapThumb(sel) or nil
            if thumb then
                surface.SetDrawColor(255, 255, 255, 235)
                surface.SetMaterial(thumb)
                surface.DrawTexturedRect(12, 12, pvW, pvH)
            else
                surface.SetDrawColor(18, 22, 18, 255)
                surface.DrawRect(12, 12, pvW, pvH)
                surface.SetDrawColor(46, 54, 44, 180)
                local cx, cy = 12 + pvW * 0.5, 12 + pvH * 0.5
                surface.DrawLine(cx - 28, cy, cx + 28, cy)
                surface.DrawLine(cx, cy - 28, cx, cy + 28)
                surface.DrawOutlinedRect(cx - 22, cy - 22, 44, 44, 1)
                draw.SimpleText("НЕТ ПРЕВЬЮ", "ZDFHub.Micro", cx, cy + 36, Color(120, 128, 116), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
        surface.SetDrawColor(68, 74, 62, 220)
        surface.DrawOutlinedRect(12, 12, pvW, pvH, 1)

        local y = 26 + pvH
        draw.SimpleText(string.upper(sel), "ZDFHub.ModalTitle", 16, y, Color(238, 234, 218), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        y = y + 22
        local subTxt = isCur and "ТЕКУЩАЯ КАРТА  •  МГНОВЕННАЯ ВЫСАДКА" or (isBunk and "БАЗА / БУНКЕР  •  ПЕРЕХОД" or "ЗОНА ВЫСАДКИ  •  СМЕНА КАРТЫ")
        local subCol = isCur and Color(138, 212, 148) or (isBunk and Color(228, 202, 136) or Color(224, 152, 86))
        draw.SimpleText(subTxt, "ZDFHub.Micro", 16, y, subCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        y = y + 22

        -- Сводка правил рейда
        local dmLabel = E.GetDeathModeLabel and E.GetDeathModeLabel() or "ХАРДКОР"
        local timerTxt = (E.CV and E.CV.raidTimer) and fmtDurSimple(E.CV.raidTimer:GetInt()) or "∞"
        local extTxt = (E.CV and E.CV.extractTime) and (E.CV.extractTime:GetInt() .. " сек.") or "7 сек."
        local lootTxt = (E.CV and E.CV.lootMult) and string.format("%.1f×", E.CV.lootMult:GetFloat()) or "1.0×"
        local wtTxt = (E.CV and E.CV.weightMax) and (E.CV.weightMax:GetInt() .. " кг") or "45 кг"
        local rows = {
            { "РЕЖИМ ПОТЕРЬ", dmLabel },
            { "ТАЙМЕР РЕЙДА", timerTxt },
            { "ЭВАКУАЦИЯ",    extTxt },
            { "МНОЖИТЕЛЬ ЛУТА", lootTxt },
            { "МАКС. ВЕС",    wtTxt },
        }
        for _, rr in ipairs(rows) do
            if y + 26 > h - 98 then break end
            surface.SetDrawColor(20, 24, 20, 220)
            surface.DrawRect(14, y, w - 28, 26)
            surface.SetDrawColor(48, 54, 44, 190)
            surface.DrawOutlinedRect(14, y, w - 28, 26, 1)
            draw.SimpleText(rr[1], "ZDFHub.Micro", 22, y + 13, Color(148, 154, 142), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(rr[2], "ZDFHub.Bar", w - 22, y + 13, Color(228, 222, 202), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            y = y + 30
        end

        -- КООП: кто идёт, готов ли, и что у него надето
        local Cp = E.Coop
        if E.CV and E.CV.coopLobby and E.CV.coopLobby:GetBool() and Cp
            and type(Cp.Players) == "table" and #Cp.Players > 1 then
            local ry = y + 2
            draw.SimpleText("ГРУППА: " .. #Cp.Players, "ZDFHub.Micro", 22, ry + 8,
                Color(196, 168, 104), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            ry = ry + 20
            for _, pp in ipairs(Cp.Players) do
                if ry + 30 > h - 98 then break end
                local nm = tostring(pp.name or "?")
                local col = pp.ready and Color(150, 224, 150) or Color(176, 180, 170)
                draw.SimpleText((pp.ready and "● " or "○ ") .. nm .. (pp.leader and " (лидер)" or ""),
                    "ZDFHub.Micro", 22, ry + 6, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText("ур." .. tostring(pp.level or 1), "ZDFHub.Micro", w - 22, ry + 6,
                    Color(150, 156, 148), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
                local kit = tostring(pp.kit or "")
                if kit ~= "" then
                    surface.SetFont("ZDFHub.Micro")
                    while kit ~= "" and surface.GetTextSize(kit) > (w - 44) do
                        kit = string.sub(kit, 1, #kit - 2)
                    end
                    if kit ~= tostring(pp.kit or "") then kit = kit .. "…" end
                    draw.SimpleText(kit, "ZDFHub.Micro", 22, ry + 20, Color(140, 146, 136),
                        TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                end
                ry = ry + 32
            end
        else
            draw.SimpleText("Меню и звук: gtarkov_set в консоли", "ZDFHub.Micro", w * 0.5, h - 76, Color(142, 148, 136), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end

    deployBtn = vgui.Create("DButton", brief)
    deployBtn:SetText("")
    deployBtn.Paint = function(s, w, h)
        local curLower = string.lower(game.GetMap() or "")
        local sel = mapSelected or game.GetMap()
        local isCur = (string.lower(sel) == curLower)
        local canGo = isCur or (E.IsAdmin and E.IsAdmin(LocalPlayer()))
        local hov = s:IsHovered() and canGo
        local hoverMat = getMat("btn_hover", "zdf_extract/menu/btn_hover_bar.png", "smooth")
        -- КООП: одна кнопка ведёт по шагам. Сначала «Я ГОТОВ» (подтверждение себя),
        -- когда все готовы — лидер жмёт «ВЫСАДКА», идёт таймер 10 секунд.
        local Cp = E.Coop
        local coopOn = (E.CV and E.CV.coopLobby and E.CV.coopLobby:GetBool()
            and Cp and type(Cp.Players) == "table" and #Cp.Players > 1)
        local meReady, isLeader, allReady = false, false, true
        if coopOn then
            local me = LocalPlayer():Nick()
            for _, pp in ipairs(Cp.Players) do
                if pp.name == me then
                    meReady = pp.ready and true or false
                    isLeader = pp.leader and true or false
                end
                if not pp.ready then allReady = false end
            end
        end
        local btnLabel
        if not coopOn then
            btnLabel = isCur and "ВЫСАДКА (МГНОВЕННО)" or "ПЕРЕЙТИ И ВЫСАДИТЬСЯ"
        elseif not meReady then
            btnLabel = "Я ГОТОВ"
        elseif isLeader and allReady then
            btnLabel = "ВЫСАДКА"
        elseif isLeader then
            btnLabel = "ЖДЁМ ОСТАЛЬНЫХ"
        else
            btnLabel = "ЖДЁМ ЛИДЕРА"
        end
        if not canGo then
            surface.SetDrawColor(28, 30, 28, 220)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(66, 70, 64)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText("ТОЛЬКО АДМИНИСТРАТОР", "ZDFHub.Bar", w * 0.5, h * 0.5, Color(142, 146, 136), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            return
        end
        if hov and hoverMat then
            surface.SetDrawColor(255, 255, 255, 248)
            surface.SetMaterial(hoverMat)
            surface.DrawTexturedRect(0, 0, w, h)
            draw.SimpleText(btnLabel, "ZDFHub.BarAct", w * 0.5, h * 0.5, Color(16, 15, 12), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        else
            surface.SetDrawColor(isCur and Color(42, 86, 48, 240) or Color(168, 86, 28, 235))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(isCur and Color(118, 196, 132) or Color(238, 154, 72))
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(btnLabel, "ZDFHub.BarAct", w * 0.5, h * 0.5, Color(244, 240, 228), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
    deployBtn.DoClick = function()
        local Cp = E.Coop
        local coopOn = (E.CV and E.CV.coopLobby and E.CV.coopLobby:GetBool()
            and Cp and type(Cp.Players) == "table" and #Cp.Players > 1)
        local selNow = mapSelected or game.GetMap()
        local sameMap = (string.lower(selNow) == string.lower(game.GetMap() or ""))
        if coopOn and sameMap then
            local me = LocalPlayer():Nick()
            local meReady, isLeader = false, false
            for _, pp in ipairs(Cp.Players) do
                if pp.name == me then
                    meReady = pp.ready and true or false
                    isLeader = pp.leader and true or false
                end
            end
            playHubUI("ui_click")
            if not meReady then
                net.Start("ZDF_Ext_LobbyReady"); net.SendToServer()
            elseif isLeader then
                playHubUI("raid_start")
                net.Start("ZDF_Ext_LobbyStart"); net.SendToServer()
            else
                if E.Notify then
                    E.Notify(LocalPlayer(), "Ждём: лидер запустит высадку, когда все готовы.")
                else
                    chat.AddText(Color(214, 196, 140), "[GTarkov] ", Color(230, 228, 220),
                        "Ждём: лидер запустит высадку, когда все готовы.")
                end
            end
            return
        end
        doDeployMap(selNow)
    end

    function f:RebuildMapGrid()
        if not IsValid(mapCanvas) then return end
        mapCanvas:Clear()

        local curMap = game.GetMap() or ""
        local curLower = string.lower(curMap)
        local bunkerLower = string.lower((E.GetCachedBunkerMap and E.GetCachedBunkerMap()) or (E.GetBunkerMap and E.GetBunkerMap()) or "gm_construct")

        -- Собираем уникальный список карт: текущая всегда первая!
        local seen = {}
        local allMaps = {}
        if curMap ~= "" then
            seen[curLower] = true
            allMaps[#allMaps + 1] = curMap
        end
        local srvMaps = (E.GetCachedMaps and E.GetCachedMaps()) or {}
        for _, m in ipairs(srvMaps) do
            local ml = string.lower(m or "")
            if ml ~= "" and not seen[ml] then
                seen[ml] = true
                allMaps[#allMaps + 1] = m
            end
        end

        local filtered = {}
        for _, m in ipairs(allMaps) do
            local ml = string.lower(m)
            local isBunk = (ml == bunkerLower)
            local passFilter = (mapFilter == "all")
                or (mapFilter == "bunker" and isBunk)
                or (mapFilter == "raid" and not isBunk)
            local passSearch = (mapSearch == "") or (string.find(ml, mapSearch, 1, true) ~= nil)
            if passFilter and passSearch then
                filtered[#filtered + 1] = m
            end
        end

        if not mapSelected or not seen[string.lower(mapSelected)] then
            mapSelected = curMap
        end

        local cw = math.max(300, mapScroll:GetWide() - 12)
        local gap = 10
        local cols = (cw >= 1100) and 4 or ((cw >= 640) and 3 or ((cw >= 400) and 2 or 1))
        local cardW = math.floor((cw - gap * (cols - 1)) / cols)
        local thumbH = math.floor(cardW * ((cols >= 4) and 0.75 or 0.70))
        local cardH = thumbH + 46

        if #filtered == 0 then
            local empty = vgui.Create("DPanel", mapCanvas)
            empty:SetPos(0, 0); empty:SetSize(cw, 90)
            empty.Paint = function(_, w, h)
                surface.SetDrawColor(16, 18, 16, 220)
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(66, 72, 60)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText("Карты по фильтру не найдены", "ZDFHub.Bar", w * 0.5, h * 0.5, Color(168, 174, 162), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            mapCanvas:SetSize(cw, 100)
            return
        end

        for i, m in ipairs(filtered) do
            local col = (i - 1) % cols
            local row = math.floor((i - 1) / cols)
            local card = vgui.Create("DButton", mapCanvas)
            card:SetPos(col * (cardW + gap), row * (cardH + gap))
            card:SetSize(cardW, cardH)
            card:SetText("")
            local isCur = (string.lower(m) == curLower)
            local isBunk = (string.lower(m) == bunkerLower)

            card.Paint = function(s, w, h)
                local sel = (string.lower(mapSelected or "") == string.lower(m))
                local hov = s:IsHovered()
                surface.SetDrawColor(sel and Color(40, 38, 28, 246) or (hov and Color(28, 32, 26, 242) or Color(16, 18, 16, 232)))
                surface.DrawRect(0, 0, w, h)

                local drewThumb = E.DrawMapThumb and E.DrawMapThumb(m, 2, 2, w - 4, thumbH, sel and 255 or (hov and 240 or 205)) or false
                if not drewThumb then
                    local thumb = E.GetMapThumb and E.GetMapThumb(m) or nil
                    if thumb then
                        surface.SetDrawColor(255, 255, 255, sel and 255 or (hov and 240 or 205))
                        surface.SetMaterial(thumb)
                        surface.DrawTexturedRect(2, 2, w - 4, thumbH)
                    else
                        surface.SetDrawColor(20, 24, 20, 255)
                        surface.DrawRect(2, 2, w - 4, thumbH)
                        local cx, cy = w * 0.5, 2 + thumbH * 0.5
                        surface.SetDrawColor(48, 56, 46, 190)
                        surface.DrawLine(cx - 18, cy, cx + 18, cy)
                        surface.DrawLine(cx, cy - 18, cx, cy + 18)
                        surface.DrawOutlinedRect(cx - 14, cy - 14, 28, 28, 1)
                    end
                end

                local badgeTxt = isCur and "ТЕКУЩАЯ" or (isBunk and "БУНКЕР" or "РЕЙД")
                local badgeCol = isCur and Color(118, 196, 132) or (isBunk and Color(224, 196, 108) or Color(224, 138, 72))
                surface.SetFont("ZDFHub.Micro")
                local bbw = surface.GetTextSize(badgeTxt) + 12
                surface.SetDrawColor(10, 12, 10, 230)
                surface.DrawRect(w - bbw - 7, 7, bbw, 18)
                surface.SetDrawColor(badgeCol)
                surface.DrawOutlinedRect(w - bbw - 7, 7, bbw, 18, 1)
                draw.SimpleText(badgeTxt, "ZDFHub.Micro", w - 7 - bbw * 0.5, 16, badgeCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

                draw.SimpleText(string.upper(m), "ZDFHub.Bar", 10, thumbH + 17, sel and Color(238, 224, 178) or Color(224, 222, 210), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                local hint = sel and "● ВЫБРАНО  •  2×ЛКМ — ВЫСАДКА" or (isCur and "Мгновенный старт" or "ЛКМ — выбрать")
                draw.SimpleText(hint, "ZDFHub.Micro", 10, thumbH + 34, sel and Color(224, 196, 108) or Color(132, 138, 128), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

                surface.SetDrawColor(sel and Color(232, 208, 154) or (hov and Color(160, 150, 118) or Color(64, 70, 58)))
                surface.DrawOutlinedRect(0, 0, w, h, sel and 2 or 1)
            end
            card.DoClick = function()
                playHubUI("ui_click")
                mapSelected = m
            end
            card.DoDoubleClick = function()
                mapSelected = m
                doDeployMap(m)
            end
        end

        local rows = math.ceil(#filtered / cols)
        mapCanvas:SetSize(cw, math.max(120, rows * (cardH + gap)))
    end

    function f:SetHubView(v)
        hubView = (v == "maps") and "maps" or "menu"
        E._HubView = hubView   -- чтобы панель «кто на сервере» не лезла на карту (там свой список)
        menuWrap:SetVisible(hubView == "menu")
        mapsWrap:SetVisible(hubView == "maps")
        if hubView ~= "maps" then
            f:SetKeyboardInputEnabled(false)
        else
            net.Start("ZDF_Ext_AdminCmd")
                net.WriteString("request_maps"); net.WriteString("")
            net.SendToServer()
            f:InvalidateLayout(true)
            f:RebuildMapGrid()
        end
    end

    f.PerformLayout = function(_, w, h)
        local sh = ensureFonts()
        menuWrap:SetPos(0, 0); menuWrap:SetSize(w, h)
        mapsWrap:SetPos(0, 0); mapsWrap:SetSize(w, h)

        -- Меню: строгая горизонтальная центровка логотипа, плашки и 3 кнопок
        local logoW = math.Clamp(math.floor(w * 0.42), 460, 720)
        local logoH = math.floor(logoW * 0.25)
        local logoY = math.max(26, math.floor(h * 0.085))
        local bannerY = logoY + logoH + math.floor(18 * sh)
        local bannerH = math.floor(54 * sh)
        local btnW = math.Clamp(math.floor(420 * sh), 320, 480)
        local btnH = math.Clamp(math.floor(52 * sh), 44, 58)
        local btnGap = math.max(8, math.floor(12 * sh))
        local y0 = bannerY + bannerH + math.floor(34 * sh)
        local bx = math.floor((w - btnW) * 0.5)
        for i, b in ipairs(mainBtns) do
            b:SetPos(bx, y0 + (i - 1) * (btnH + btnGap))
            b:SetSize(btnW, btnH)
        end

        if IsValid(mp) then
            mp:SetPos(w - 442, h - 32)
        end

        -- Экран выбора карт
        local pad = 28
        local innerW = w - pad * 2
        local headH = 48
        mapsHead:SetPos(pad, 24); mapsHead:SetSize(innerW, headH)
        btnBack:SetPos(innerW - 116, 8); btnBack:SetSize(106, 32)

        local fx = innerW - 126
        for i = #filterBtns, 1, -1 do
            fx = fx - 82
            filterBtns[i]:SetPos(fx, 8); filterBtns[i]:SetSize(78, 32)
        end
        local sW = math.Clamp(fx - 260, 140, 280)
        searchWrap:SetPos(fx - sW - 14, 8); searchWrap:SetSize(sW, 32)
        searchBox:SetPos(8, 2); searchBox:SetSize(sW - 16, 28)

        local bodyY = 84
        local bodyH = math.max(200, h - bodyY - 22)
        local briefW = math.Clamp(math.floor(innerW * 0.34), 300, 420)
        local gridW = innerW - briefW - 14
        mapScroll:SetPos(pad, bodyY); mapScroll:SetSize(gridW, bodyH)
        brief:SetPos(pad + gridW + 14, bodyY); brief:SetSize(briefW, bodyH)
        deployBtn:SetPos(14, bodyH - 58); deployBtn:SetSize(briefW - 28, 44)
        if hubView == "maps" then
            f:RebuildMapGrid()
        end
    end
    f:SetHubView(hubView)
    f:InvalidateLayout(true)

    f.Paint = function(self, w, h)
        local now = RealTime()
        local sh = ensureFonts()

        -- Фон (DOF-блюр, цветокор, виньетка, дым и пыль) рисуется в HUDPaintBackground,
        -- чтобы чат (CHudChat) и уведомления всегда оставались чёткими поверх размытия!
        if hubView == "maps" then return end

        -- 1. Логотип GTARKOV (строго по центру, без горизонтального смещения)
        local logoW = math.Clamp(math.floor(w * 0.42), 460, 720)
        local logoH = math.floor(logoW * 0.25)
        local breath = 1.0 + math.sin(now * 0.35) * 0.004
        local dw, dh = logoW * breath, logoH * breath
        local logoY = math.max(26, math.floor(h * 0.085))
        local lx = math.floor((w - dw) * 0.5)
        local ly = math.floor(logoY - (dh - logoH) * 0.5)

        local logoMat = getMat("logo", "zdf_extract/menu/gtarkov_logo.png", "smooth")
        if logoMat then
            surface.SetMaterial(logoMat)
            surface.SetDrawColor(0, 0, 0, 155)
            surface.DrawTexturedRect(lx + 2, ly + 4, dw, dh)
            surface.SetDrawColor(238, 240, 232, 245)
            surface.DrawTexturedRect(lx, ly, dw, dh)
        else
            draw.SimpleText("GTARKOV", "ZDFHub.Title", w * 0.5, ly + dh * 0.5, Color(235, 235, 224), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        -- 2. Оранжевая плашка «В разработке» + напоминание о правилах хардкора
        local banTitle = "Внимание! Проект GTarkov всё ещё находится в разработке."
        local banSub   = "Жёсткий хардкор EFT: при смерти теряется всё кроме подсумка и схрона. gtarkov_set — меню и звук."
        surface.SetFont("ZDFHub.BannerTitle")
        local btw1 = surface.GetTextSize(banTitle)
        surface.SetFont("ZDFHub.BannerSub")
        local btw2 = surface.GetTextSize(banSub)
        local padL = math.floor(58 * sh)
        local padR = math.floor(24 * sh)
        local bannerW = math.min(math.max(math.floor(940 * sh), math.max(btw1, btw2) + padL + padR), w - 48)
        local bannerH = math.floor(54 * sh)
        local bannerX = math.floor((w - bannerW) * 0.5)
        local bannerY = logoY + logoH + math.floor(18 * sh)
        surface.SetDrawColor(196, 102, 34, 224)
        surface.DrawRect(bannerX, bannerY, bannerW, bannerH)
        surface.SetDrawColor(240, 158, 72, 95)
        surface.DrawRect(bannerX, bannerY, bannerW, 1)
        surface.SetDrawColor(84, 38, 12, 165)
        surface.DrawRect(bannerX, bannerY + bannerH - 1, bannerW, 1)

        local warnMat = getMat("ico_warn_hex", "zdf_extract/menu/ico_warn_hex.png", "smooth")
        local wSz = math.floor(32 * sh)
        local textX = bannerX + padL
        if warnMat then
            surface.SetDrawColor(255, 255, 255, 245)
            surface.SetMaterial(warnMat)
            surface.DrawTexturedRect(bannerX + math.floor(14 * sh), bannerY + math.floor((bannerH - wSz) * 0.5), wSz, wSz)
        end
        draw.SimpleText(banTitle, "ZDFHub.BannerTitle", textX, bannerY + math.floor(bannerH * 0.34), Color(18, 14, 10, 250), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(banSub,   "ZDFHub.BannerSub",   textX, bannerY + math.floor(bannerH * 0.72), Color(32, 22, 14, 238), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- 3. Микро-строка версии/карты над нижним баром (без F4!)
        local isBunk = E.IsBunkerMap and E.IsBunkerMap() or false
        local verLine = string.format("GTarkov 0.1  •  %s%s  •  [TAB] Инвентарь  •  [H] Здоровье  •  gtarkov_set — меню и звук",
            string.upper(game.GetMap()), isBunk and " (БУНКЕР)" or "")
        draw.SimpleText(verLine, "ZDFHub.Micro", 14, h - 16, Color(168, 174, 162, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    hubPanel = f
    print("[GTarkov HUB] Анимированное меню (интеграция + карты) создано на " .. game.GetMap())
    return f
end

-- Обновляем сетку карт в реальном времени при ответе сервера
E.OnMapsUpdated = function()
    if IsValid(hubPanel) and hubView == "maps" and hubPanel.RebuildMapGrid then
        hubPanel:RebuildMapGrid()
    end
end

-- Фон хаба (размытие, цветокор, виньетка, дым и пыль) рисуем ДО чата (HUDPaintBackground),
-- чтобы сообщения чата и уведомления всегда оставались резкими поверх меню.
local _lastBgFX = 0
hook.Add("HUDPaintBackground", "ZDF_Ext_MenuHubFX", function()
    if not inHub() or isInvVisible() or gui.IsGameUIVisible() then return end
    local now = RealTime()
    local dt = math.Clamp(now - (_lastBgFX > 0 and _lastBgFX or now), 0, 0.1)
    _lastBgFX = now
    local w, h = ScrW(), ScrH()
    local baseBlur = (hubView == "maps") and 3.6 or 1.9
    drawSceneBlur(baseBlur, (baseBlur > 3.2) and 3 or 2)

    surface.SetDrawColor(8, 12, 11, (hubView == "maps") and 140 or 88)
    surface.DrawRect(0, 0, w, h)
    for i = 0, 12 do
        local k = 1 - i / 12
        surface.SetDrawColor(5, 7, 6, math.floor(135 * k * k))
        surface.DrawRect(0, math.floor(i * h * 0.028), w, math.ceil(h * 0.028) + 1)
        surface.SetDrawColor(5, 7, 6, math.floor(205 * k * k))
        local by = math.floor(h - (i + 1) * h * 0.036)
        surface.DrawRect(0, by, w, math.ceil(h * 0.036) + 1)
    end
    for i = 0, 10 do
        local k = 1 - i / 10
        surface.SetDrawColor(4, 6, 5, math.floor(115 * k * k))
        local sw = math.ceil(w * 0.025) + 1
        surface.DrawRect(math.floor(i * w * 0.025), 0, sw, h)
        surface.DrawRect(math.floor(w - (i + 1) * w * 0.025), 0, sw, h)
    end

    drawAtmosphereFX(w, h, dt, now)
end)

hook.Add("Think", "ZDF_Ext_MenuHubThink", function()
    local hub = inHub()
    setTHHudHidden(hub)
    updateMenuMusic(hub)

    -- Постоянный нижний бар: виден в хабе, меню, выборе карт И поверх инвентаря/торговли/барахолки!
    local modalOpen = gui.IsGameUIVisible()
        or (IsValid(E._RaidFrame) and E._RaidFrame:IsVisible())
        or (IsValid(E._ResultFrame) and E._ResultFrame:IsVisible())
        or (IsValid(E._ModFrame) and E._ModFrame:IsVisible())
    local showBar = hub and not modalOpen
    if showBar then
        if not IsValid(bottomBar) then
            createBottomBar()
        else
            local needY = ScrH() - E.HUB_BAR_H
            if bottomBar:GetWide() ~= ScrW() or bottomBar:GetTall() ~= E.HUB_BAR_H then
                bottomBar:SetSize(ScrW(), E.HUB_BAR_H)
                bottomBar:SetPos(0, needY)
                bottomBar:InvalidateLayout(true)
            end
            if not bottomBar:IsVisible() then
                bottomBar:SetVisible(true)
                bottomBar:MakePopup()
                if bottomBar.SetPopupStayAtBack then bottomBar:SetPopupStayAtBack(true) end
                bottomBar:SetKeyboardInputEnabled(false)
                bottomBar:SetMouseInputEnabled(true)
                E.RaiseHubBottomBar()
            end
        end
    elseif IsValid(bottomBar) then
        if hub then
            bottomBar:SetVisible(false)
        else
            bottomBar:Remove()
            bottomBar = nil
            E._HubBottomBar = nil
        end
    end

    local other = hub and anyOtherUIOpen() or false
    trans.wasHub = hub
    trans.wasOtherUI = other

    local shouldShowHub = hub and not other
    if shouldShowHub then
        if not IsValid(hubPanel) then
            createHubPanel()
        else
            local needH = math.max(360, ScrH() - E.HUB_BAR_H)
            if hubPanel:GetWide() ~= ScrW() or hubPanel:GetTall() ~= needH then
                hubPanel:SetSize(ScrW(), needH)
                hubPanel:InvalidateLayout(true)
            end
            if not hubPanel:IsVisible() then
                hubPanel:SetVisible(true)
                hubPanel:MakePopup()
                if hubPanel.SetPopupStayAtBack then hubPanel:SetPopupStayAtBack(true) end
                hubPanel:SetKeyboardInputEnabled(false)
                hubPanel:SetMouseInputEnabled(true)
                hubPanel:InvalidateLayout(true)
                E.RaiseHubBottomBar()
            end
        end
    elseif IsValid(hubPanel) then
        if hub then
            hubPanel:SetVisible(false)
        else
            hubPanel:Remove()
            hubPanel = nil
            hubView = "menu"
        end
    end
end)

concommand.Add("zdf_hub_status", function()
    local ply = LocalPlayer()
    print(string.format("[GTarkov HUB] map=%s view=%s zdf_menu_hub=%s nw_InHub=%s anyOtherUI=%s hubVis=%s barVis=%s blur=%s fx=%s",
        game.GetMap(),
        tostring(hubView),
        tostring(E.IsMenuHubEnabled and E.IsMenuHubEnabled()),
        tostring(IsValid(ply) and ply:GetNWBool("ZDF_InHub", false)),
        tostring(anyOtherUIOpen()),
        tostring(IsValid(hubPanel) and hubPanel:IsVisible()),
        tostring(IsValid(bottomBar) and bottomBar:IsVisible()),
        tostring(cvMenuBlur:GetBool()),
        tostring(cvMenuFX:GetBool())
    ))
end)
