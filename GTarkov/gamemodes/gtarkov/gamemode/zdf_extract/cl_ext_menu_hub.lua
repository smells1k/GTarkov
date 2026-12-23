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

-- Временно прячем зелёный силуэт TarkovHealth, пока игрок в главном меню хаба
local function setTHHudHidden(hide)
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

local function drawSceneBlur(panel, amount, passes)
    if not cvMenuBlur:GetBool() or amount <= 0.05 then return end
    local mat = getMat("blur", "pp/blurscreen", "")
    if not mat then return end
    local x, y = panel:LocalToScreen(0, 0)
    surface.SetDrawColor(255, 255, 255, 255)
    surface.SetMaterial(mat)
    passes = passes or 2
    for i = 1, passes do
        mat:SetFloat("$blur", (i / passes) * amount)
        mat:Recompute()
        render.UpdateScreenEffectTexture()
        surface.DrawTexturedRect(-x, -y, ScrW(), ScrH())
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
    trans.blurPulse = 1.0
end

local function openExitConfirm()
    if IsValid(E._HubExitModal) then return end
    ensureFonts()
    playHubUI("ui_popup")
    local ov = vgui.Create("EditablePanel")
    E._HubExitModal = ov
    ov:SetSize(ScrW(), ScrH())
    ov:SetPos(0, 0)
    ov:SetZPos(3000)
    ov:MakePopup()
    ov:SetKeyboardInputEnabled(true)
    ov:SetMouseInputEnabled(true)
    ov.OnKeyCodePressed = function(s, key)
        if key == KEY_ESCAPE then
            playHubUI("ui_back")
            s:Remove()
        end
    end
    ov.Paint = function(s, w, h)
        drawSceneBlur(s, 5.5, 3)
        surface.SetDrawColor(6, 7, 6, 195)
        surface.DrawRect(0, 0, w, h)
    end

    local mw, mh = 430, 170
    local box = vgui.Create("DPanel", ov)
    box:SetSize(mw, mh)
    box:Center()
    box.Paint = function(_, w, h)
        surface.SetDrawColor(16, 18, 16, 250)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(196, 186, 152)
        surface.DrawRect(0, 0, w, 2)
        surface.SetDrawColor(78, 82, 74, 220)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("ВЫХОД ИЗ GTARKOV", "ZDFHub.ModalTitle", w * 0.5, 36, Color(238, 234, 218), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Отключиться от текущей сессии и вернуться в GMod?", "ZDFHub.ModalText", w * 0.5, 76, Color(176, 180, 170), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local hoverMat = getMat("btn_hover", "zdf_extract/menu/btn_hover_bar.png", "smooth")
    local function mkModalBtn(x, w, txt, isConfirm, fn)
        local b = vgui.Create("DButton", box)
        b:SetPos(x, mh - 52); b:SetSize(w, 34); b:SetText("")
        b.Paint = function(s, bw, bh)
            local hov = s:IsHovered()
            if hov and hoverMat then
                surface.SetDrawColor(255, 255, 255, 245)
                surface.SetMaterial(hoverMat)
                surface.DrawTexturedRect(0, 0, bw, bh)
                draw.SimpleText(txt, "ZDFHub.BarAct", bw * 0.5, bh * 0.5, Color(18, 18, 14), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                surface.SetDrawColor(isConfirm and Color(86, 30, 26, 230) or Color(30, 34, 30, 230))
                surface.DrawRect(0, 0, bw, bh)
                surface.SetDrawColor(isConfirm and Color(188, 78, 70) or Color(92, 96, 88))
                surface.DrawOutlinedRect(0, 0, bw, bh, 1)
                draw.SimpleText(txt, "ZDFHub.Bar", bw * 0.5, bh * 0.5, Color(232, 230, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
        b.DoClick = fn
    end
    mkModalBtn(34, 170, "ОТМЕНА", false, function() playHubUI("ui_back"); ov:Remove() end)
    mkModalBtn(mw - 204, 170, "ВЫЙТИ", true, function()
        playHubUI("ui_click")
        stopMusicChannel()
        ov:Remove()
        RunConsoleCommand("disconnect")
    end)
end

-- ════════════════════════════════════════════════════════════════════════════
-- СОЗДАНИЕ ПАНЕЛИ ГЛАВНОГО МЕНЮ GTARKOV (ВЁРСТКА 1:1 КАК В EFT / SPT 4.1.6)
-- ════════════════════════════════════════════════════════════════════════════
local function createHubPanel()
    if IsValid(hubPanel) then return hubPanel end
    ensureFonts()

    local f = vgui.Create("EditablePanel")
    f:SetSize(ScrW(), ScrH())
    f:SetPos(0, 0)
    f:SetZPos(10)
    f:MakePopup()
    f:SetKeyboardInputEnabled(false) -- пропускает Escape / Tab / H / F4
    f:SetMouseInputEnabled(true)
    f._lastFrame = RealTime()

    local isBunkerMap = E.IsBunkerMap and E.IsBunkerMap() or false

    local mainBtns = {}
    local function addCenterBtn(label, hoverIconKey, fn)
        local b = vgui.Create("DButton", f)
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
            s._hov = Lerp(FrameTime() * 16, s._hov, hov and 1 or 0)

            local barMat = getMat("btn_hover", "zdf_extract/menu/btn_hover_bar.png", "smooth")
            if s._hov > 0.02 then
                local a = math.floor(255 * s._hov)
                -- Мягкая тень под гранж-плашкой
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
                        local isz = math.floor(bh * 0.56)
                        surface.SetDrawColor(20, 18, 15, math.floor(230 * s._hov))
                        surface.SetMaterial(ic)
                        surface.DrawTexturedRect(20, math.floor((bh - isz) * 0.5), isz, isz)
                    end
                end
            end

            local useHoverStyle = s._hov > 0.45
            local tx = bw * 0.5
            local ty = bh * 0.5
            if not useHoverStyle then
                -- Чистая тень как в EFT над живым фоном
                draw.SimpleText(s._label, "ZDFHub.Btn", tx + 1, ty + 2, Color(0, 0, 0, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(s._label, "ZDFHub.Btn", tx, ty, Color(238, 236, 224, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                draw.SimpleText(s._label, "ZDFHub.BtnHover", tx, ty, Color(16, 15, 12, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
        b.DoClick = function()
            playHubUI(hoverIconKey == "exit" and "ui_back" or "ui_forward")
            fn()
        end
        mainBtns[#mainBtns + 1] = b
        return b
    end

    -- 6 главных кнопок в точном минималистичном ритме EFT
    addCenterBtn("В РЕЙД", nil, function()
        triggerTransition()
        if isBunkerMap then
            if E.OpenRaidUI then E.OpenRaidUI("raid") end
        else
            net.Start("ZDF_Ext_HubDeploy"); net.SendToServer()
        end
    end)
    addCenterBtn("ПЕРСОНАЖ", "char", function()
        triggerTransition()
        if E.OpenInventory then E.OpenInventory("gear") end
    end)
    addCenterBtn("ТОРГОВЛЯ", "traders", function()
        triggerTransition()
        if E.OpenInventory then E.OpenInventory("trader") end
    end)
    addCenterBtn("ЗДОРОВЬЕ", "health", function()
        triggerTransition()
        if E.OpenInventory then E.OpenInventory("health") end
    end)
    addCenterBtn("ВЫБОР КАРТЫ", "map", function()
        triggerTransition()
        if E.OpenRaidUI then E.OpenRaidUI("raid") end
    end)
    addCenterBtn("ВЫХОД", "exit", function()
        openExitConfirm()
    end)

    -- Нижний постоянный бар EFT (34px)
    local taskBar = vgui.Create("DPanel", f)
    taskBar.Paint = function(_, bw, bh)
        surface.SetDrawColor(10, 11, 10, 248)
        surface.DrawRect(0, 0, bw, bh)
        surface.SetDrawColor(42, 46, 40, 235)
        surface.DrawRect(0, 0, bw, 1)
    end

    local barLeftBtns = {}
    local barRightBtns = {}
    local function mkBarBtn(label, iconKey, isActive, fn, tip)
        local b = vgui.Create("DButton", taskBar)
        b:SetText("")
        b._label = label
        b._iconKey = iconKey
        b._active = isActive
        b._wasHov = false
        if tip then b:SetTooltip(tip) end
        b.Paint = function(s, bw, bh)
            local hov = s:IsHovered()
            if hov and not s._wasHov then
                s._wasHov = true
                playHubUI("ui_hover")
            elseif not hov then
                s._wasHov = false
            end
            if s._active then
                local tabMat = getMat("tab_active", "zdf_extract/menu/tab_active_bar.png", "smooth")
                if tabMat then
                    surface.SetDrawColor(255, 255, 255, 250)
                    surface.SetMaterial(tabMat)
                    surface.DrawTexturedRect(0, 1, bw, bh - 2)
                else
                    surface.SetDrawColor(155, 156, 143, 245)
                    surface.DrawRect(0, 1, bw, bh - 2)
                end
            elseif hov then
                surface.SetDrawColor(44, 48, 42, 230)
                surface.DrawRect(0, 1, bw, bh - 2)
            end
            local tc = s._active and Color(18, 18, 14) or (hov and Color(242, 238, 224) or Color(196, 198, 188))
            local ic = s._iconKey and getMat("ico_" .. s._iconKey, "zdf_extract/menu/ico_" .. s._iconKey .. ".png", "smooth") or nil
            local isz = 16
            if s._label and s._label ~= "" then
                surface.SetFont(s._active and "ZDFHub.BarAct" or "ZDFHub.Bar")
                local tw = surface.GetTextSize(s._label)
                local totalW = (ic and (isz + 7) or 0) + tw
                local x0 = math.floor((bw - totalW) * 0.5)
                if ic then
                    surface.SetDrawColor(tc)
                    surface.SetMaterial(ic)
                    surface.DrawTexturedRect(x0, math.floor((bh - isz) * 0.5), isz, isz)
                    x0 = x0 + isz + 7
                end
                draw.SimpleText(s._label, s._active and "ZDFHub.BarAct" or "ZDFHub.Bar", x0, bh * 0.5, tc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            elseif ic then
                surface.SetDrawColor(tc)
                surface.SetMaterial(ic)
                surface.DrawTexturedRect(math.floor((bw - isz) * 0.5), math.floor((bh - isz) * 0.5), isz, isz)
            end
            -- Тонкий вертикальный разделитель справа
            surface.SetDrawColor(38, 42, 36, 190)
            surface.DrawRect(bw - 1, 6, 1, bh - 12)
        end
        b.DoClick = function()
            playHubUI("ui_click")
            if fn then fn() end
        end
        return b
    end

    barLeftBtns[#barLeftBtns + 1] = { btn = mkBarBtn("ГЛАВНОЕ МЕНЮ", "menu", true, function() end), w = 152 }
    barLeftBtns[#barLeftBtns + 1] = { btn = mkBarBtn("КАРТЫ", "base", false, function() triggerTransition(); if E.OpenRaidUI then E.OpenRaidUI("raid") end end), w = 96 }
    -- Декоративная плашка игрока (1:1 со слотами отряда EFT)
    local squadBadge = vgui.Create("DPanel", taskBar)
    squadBadge.Paint = function(_, bw, bh)
        local ic = getMat("ico_squad", "zdf_extract/menu/ico_squad.png", "smooth")
        if ic then
            surface.SetDrawColor(168, 174, 164, 210)
            surface.SetMaterial(ic)
            surface.DrawTexturedRect(8, math.floor((bh - 16) * 0.5), 16, 16)
        end
        local prof = E.ClientState and E.ClientState.prof
        local cashTxt = E.FormatMoney and E.FormatMoney((prof and prof.cash) or 0) or tostring((prof and prof.cash) or 0)
        local ply = LocalPlayer()
        local hpTxt = IsValid(ply) and string.format("%d/%d HP", math.max(0, ply:Health()), math.max(1, ply:GetMaxHealth())) or ""
        surface.SetFont("ZDFHub.Bar")
        local cw = surface.GetTextSize(cashTxt)
        draw.SimpleText(cashTxt, "ZDFHub.Bar", 32, bh * 0.5, Color(224, 196, 108), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("•  " .. hpTxt, "ZDFHub.Bar", 32 + cw + 12, bh * 0.5, Color(148, 206, 98), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("ПЕРСОНАЖ", "char", false, function() triggerTransition(); if E.OpenInventory then E.OpenInventory("gear") end end), w = 122 }
    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("ТОРГОВЦЫ", "traders", false, function() triggerTransition(); if E.OpenInventory then E.OpenInventory("trader") end end), w = 120 }
    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("БАРАХОЛКА", "flea", false, function() triggerTransition(); if E.OpenInventory then E.OpenInventory("flea") end end), w = 126 }
    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("ПРОДАЖА", "sell", false, function() triggerTransition(); if E.OpenInventory then E.OpenInventory("sell") end end), w = 112 }
    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("ЗДОРОВЬЕ", "health", false, function() triggerTransition(); if E.OpenInventory then E.OpenInventory("health") end end), w = 116 }
    barRightBtns[#barRightBtns + 1] = { btn = mkBarBtn("", "settings", false, function() triggerTransition(); if E.OpenRaidUI then E.OpenRaidUI("admin") end end, "Настройки [F4]"), w = 44 }

    -- Компактный мини-плеер Geneburn OST прямо над правым краем нижнего бара
    local mp = vgui.Create("DPanel", f)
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

    f.PerformLayout = function(_, w, h)
        local sh = ensureFonts()
        local barH = 34
        taskBar:SetPos(0, h - barH)
        taskBar:SetSize(w, barH)

        local lx = 0
        for _, it in ipairs(barLeftBtns) do
            it.btn:SetPos(lx, 0)
            it.btn:SetSize(it.w, barH)
            lx = lx + it.w
        end
        squadBadge:SetPos(lx + 4, 0)
        squadBadge:SetSize(250, barH)

        local rx = w
        for i = #barRightBtns, 1, -1 do
            local it = barRightBtns[i]
            rx = rx - it.w
            it.btn:SetPos(rx, 0)
            it.btn:SetSize(it.w, barH)
        end

        if IsValid(mp) then
            mp:SetPos(w - 442, h - barH - 30)
        end

        -- Центрированные кнопки EFT строго под логотипом и оранжевой плашкой
        local logoW = math.Clamp(math.floor(w * 0.44), 480, 760)
        local logoH = math.floor(logoW * 0.25)
        local logoY = math.max(28, math.floor(h * 0.065))
        local bannerY = logoY + logoH + math.floor(18 * sh)
        local bannerH = math.floor(54 * sh)
        local btnW = math.Clamp(math.floor(430 * sh), 320, 500)
        local btnH = math.Clamp(math.floor(50 * sh), 38, 54)
        local btnGap = math.max(4, math.floor(8 * sh))
        local y0 = bannerY + bannerH + math.floor(24 * sh)
        -- Гарантируем, что стек не залезает на нижний бар на маленьких экранах
        local maxBottom = h - barH - 54
        local stackH = #mainBtns * btnH + (#mainBtns - 1) * btnGap
        if y0 + stackH > maxBottom then
            btnH = math.max(32, math.floor((maxBottom - y0 - (#mainBtns - 1) * 4) / #mainBtns))
            btnGap = 4
        end
        local bx = math.floor((w - btnW) * 0.5)
        for i, b in ipairs(mainBtns) do
            b:SetPos(bx, y0 + (i - 1) * (btnH + btnGap))
            b:SetSize(btnW, btnH)
        end
    end
    f:InvalidateLayout(true)

    f.Paint = function(self, w, h)
        local now = RealTime()
        local dt = math.Clamp(now - (self._lastFrame or now), 0, 0.1)
        self._lastFrame = now
        local sh = ensureFonts()

        -- Плавное затухание блюр-импульса при возврате/открытии экранов
        trans.blurPulse = math.max(0, trans.blurPulse - dt * 2.6)
        local enterElapsed = now - (trans.enterAt or 0)
        local enterFade = math.Clamp(enterElapsed / 0.38, 0, 1)
        local blurAmt = 1.9 + (1 - enterFade) * 4.5 + trans.blurPulse * 4.8

        -- 1. Кинематографичный DOF-блюр живой карты GMod
        drawSceneBlur(self, blurAmt, (blurAmt > 3.2) and 3 or 2)

        -- 2. Холодно-оливковый цветокор + виньетка (как в Tarkov menu)
        surface.SetDrawColor(8, 12, 11, math.floor(88 + (1 - enterFade) * 65 + trans.blurPulse * 55))
        surface.DrawRect(0, 0, w, h)
        -- Верхний и нижний градиенты для контраста логотипа и кнопок
        for i = 0, 12 do
            local k = 1 - i / 12
            surface.SetDrawColor(5, 7, 6, math.floor(135 * k * k))
            surface.DrawRect(0, math.floor(i * h * 0.028), w, math.ceil(h * 0.028) + 1)
            surface.SetDrawColor(5, 7, 6, math.floor(210 * k * k))
            local by = math.floor(h - (i + 1) * h * 0.036)
            surface.DrawRect(0, by, w, math.ceil(h * 0.036) + 1)
        end
        -- Мягкое затемнение по бокам
        for i = 0, 10 do
            local k = 1 - i / 10
            surface.SetDrawColor(4, 6, 5, math.floor(115 * k * k))
            local sw = math.ceil(w * 0.025) + 1
            surface.DrawRect(math.floor(i * w * 0.025), 0, sw, h)
            surface.DrawRect(math.floor(w - (i + 1) * w * 0.025), 0, sw, h)
        end

        -- 3. Дрейфующий дым и летающая пыль/боке
        drawAtmosphereFX(w, h, dt, now)

        -- 4. Логотип GTARKOV (с микро-дыханием и встречным параллаксом)
        local logoW = math.Clamp(math.floor(w * 0.44), 480, 760)
        local logoH = math.floor(logoW * 0.25)
        local breath = 1.0 + math.sin(now * 0.35) * 0.005
        local dw, dh = logoW * breath, logoH * breath
        local lx = math.floor((w - dw) * 0.5 - parallax.x * 16)
        local ly = math.floor(math.max(28, h * 0.065) - (dh - logoH) * 0.5 - parallax.y * 8)

        local logoMat = getMat("logo", "zdf_extract/menu/gtarkov_logo.png", "smooth")
        if logoMat then
            -- Мягкая тень для идеальной читаемости даже на ярких картах
            surface.SetMaterial(logoMat)
            surface.SetDrawColor(0, 0, 0, 155)
            surface.DrawTexturedRect(lx + 2, ly + 4, dw, dh)
            surface.SetDrawColor(238, 240, 232, math.floor(245 * enterFade))
            surface.DrawTexturedRect(lx, ly, dw, dh)
        else
            draw.SimpleText("GTARKOV", "ZDFHub.Title", w * 0.5, ly + dh * 0.5, Color(235, 235, 224), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        -- 5. Оранжевая плашка «В разработке» (точная палитра EFT: rgb 196,102,34)
        local banTitle = "Внимание! Проект GTarkov всё ещё находится в разработке."
        local banSub   = "Часть механик и интерфейса ещё дорабатывается. Возможны баги — спасибо за тест!"
        surface.SetFont("ZDFHub.BannerTitle")
        local btw1 = surface.GetTextSize(banTitle)
        surface.SetFont("ZDFHub.BannerSub")
        local btw2 = surface.GetTextSize(banSub)
        local padL = math.floor(58 * sh)
        local padR = math.floor(24 * sh)
        local bannerW = math.min(math.max(math.floor(940 * sh), math.max(btw1, btw2) + padL + padR), w - 48)
        local bannerH = math.floor(54 * sh)
        local bannerX = math.floor((w - bannerW) * 0.5)
        local bannerY = math.max(28, math.floor(h * 0.065)) + logoH + math.floor(18 * sh)
        local ba = math.floor(218 * enterFade)
        surface.SetDrawColor(196, 102, 34, ba)
        surface.DrawRect(bannerX, bannerY, bannerW, bannerH)
        surface.SetDrawColor(240, 158, 72, math.floor(90 * enterFade))
        surface.DrawRect(bannerX, bannerY, bannerW, 1)
        surface.SetDrawColor(84, 38, 12, math.floor(165 * enterFade))
        surface.DrawRect(bannerX, bannerY + bannerH - 1, bannerW, 1)

        local warnMat = getMat("ico_warn_hex", "zdf_extract/menu/ico_warn_hex.png", "smooth")
        local wSz = math.floor(32 * sh)
        local textX = bannerX + padL
        if warnMat then
            surface.SetDrawColor(255, 255, 255, math.floor(245 * enterFade))
            surface.SetMaterial(warnMat)
            surface.DrawTexturedRect(bannerX + math.floor(14 * sh), bannerY + math.floor((bannerH - wSz) * 0.5), wSz, wSz)
        end
        draw.SimpleText(banTitle, "ZDFHub.BannerTitle", textX, bannerY + math.floor(bannerH * 0.34), Color(18, 14, 10, math.floor(250 * enterFade)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(banSub,   "ZDFHub.BannerSub",   textX, bannerY + math.floor(bannerH * 0.72), Color(32, 22, 14, math.floor(235 * enterFade)), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- 6. Микро-строка версии/карты прямо над нижним баром (как «SPT 4.1.6» в EFT)
        local verLine = string.format("GTarkov 0.1  •  %s%s  •  [TAB] Инвентарь  •  [H] Здоровье  •  [F4] Настройки",
            string.upper(game.GetMap()), isBunkerMap and " (БУНКЕР)" or "")
        draw.SimpleText(verLine, "ZDFHub.Micro", 14, h - 48, Color(168, 174, 162, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    hubPanel = f
    print("[GTarkov HUB] Анимированное меню создано на " .. game.GetMap())
    return f
end

hook.Add("Think", "ZDF_Ext_MenuHubThink", function()
    local hub = inHub()
    setTHHudHidden(hub)
    updateMenuMusic(hub)

    local other = hub and anyOtherUIOpen() or false
    if hub and ((not trans.wasHub) or (trans.wasOtherUI and not other)) then
        trans.enterAt = RealTime()
        trans.blurPulse = math.max(trans.blurPulse, 0.55)
    end
    trans.wasHub = hub
    trans.wasOtherUI = other

    local shouldShow = hub and not other
    if shouldShow then
        if not IsValid(hubPanel) then
            createHubPanel()
        elseif not hubPanel:IsVisible() then
            hubPanel:SetVisible(true)
            hubPanel:MakePopup()
            hubPanel:SetKeyboardInputEnabled(false)
            hubPanel:SetMouseInputEnabled(true)
            hubPanel:InvalidateLayout(true)
        end
    else
        if IsValid(hubPanel) then
            if hub then
                hubPanel:SetVisible(false)
            else
                hubPanel:Remove()
                hubPanel = nil
            end
        end
    end
end)

concommand.Add("zdf_hub_status", function()
    local ply = LocalPlayer()
    print(string.format("[GTarkov HUB] map=%s zdf_menu_hub=%s nw_InHub=%s anyOtherUI=%s panelValid=%s panelVis=%s blur=%s fx=%s",
        game.GetMap(),
        tostring(E.IsMenuHubEnabled and E.IsMenuHubEnabled()),
        tostring(IsValid(ply) and ply:GetNWBool("ZDF_InHub", false)),
        tostring(anyOtherUIOpen()),
        tostring(IsValid(hubPanel)),
        tostring(IsValid(hubPanel) and hubPanel:IsVisible()),
        tostring(cvMenuBlur:GetBool()),
        tostring(cvMenuFX:GetBool())
    ))
end)
