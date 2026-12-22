if not SERVER then return end
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = E.Grid

util.AddNetworkString("ZDF_Ext_OpenRaidUI")
util.AddNetworkString("ZDF_Ext_AdminCmd")
util.AddNetworkString("ZDF_Ext_Maps")
util.AddNetworkString("ZDF_Ext_RaidResult")

local raidEndAt = 0
local raidWarned = {}
local raidReturning = false
local playerExtract = {} -- [ply] = { start = t, ent = ent }

local function calcCarriedValue(prof)
    if not prof then return 0 end
    local sum = 0
    local function addItem(it)
        if not it or not it.id then return end
        local d = E.GetDef and E.GetDef(it.id)
        if not d then return end
        local unit = (E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))
        sum = sum + math.max(0, math.floor(tonumber(unit) or 0))
    end
    for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "nvg", "armor", "rig", "backpack" }) do
        if prof.equip and prof.equip[slotId] then addItem(prof.equip[slotId]) end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do addItem(it) end
        end
    end
    return sum
end

local function ensureRaidStats(ply, prof)
    if not ply._zdfRaidStats then
        ply._zdfRaidStats = {
            startTime  = CurTime(),
            startCash  = prof and (prof.cash or 0) or 0,
            startValue = calcCarriedValue(prof),
            kills      = 0,
            headshots  = 0,
            map        = game.GetMap(),
        }
    end
    return ply._zdfRaidStats
end

local function collectTopItems(itemList, limit)
    local rows = {}
    for _, it in ipairs(itemList or {}) do
        if it and it.id then
            local d = E.GetDef and E.GetDef(it.id)
            if d then
                local v = math.max(0, math.floor(tonumber((E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))) or 0))
                rows[#rows + 1] = {
                    id = it.id,
                    name = d.name or it.id,
                    amt = math.max(1, math.floor(tonumber(it.amt) or 1)),
                    val = v,
                    tier = math.Clamp(tonumber(d.tier) or 1, 1, 4),
                    cat = tostring(d.cat or "loot"),
                }
            end
        end
    end
    table.sort(rows, function(a, b) return a.val > b.val end)
    local out = {}
    local cap = limit or 6
    for i = 1, math.min(cap, #rows) do out[i] = rows[i] end
    return out
end

local function collectCarriedItems(prof)
    local list = {}
    if not prof then return list end
    for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "nvg", "armor", "rig", "backpack" }) do
        if prof.equip and prof.equip[slotId] then list[#list + 1] = prof.equip[slotId] end
    end
    for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
        local g = prof[gn]
        if g and g.items then
            for _, it in ipairs(g.items) do list[#list + 1] = it end
        end
    end
    return list
end

local function sendRaidResult(ply, status, extra)
    if not IsValid(ply) then return end
    local prof = E.GetProfile(ply)
    local st = ensureRaidStats(ply, prof)
    local dur = math.max(0, math.floor(CurTime() - (st.startTime or CurTime())))
    local cashNow = prof and (prof.cash or 0) or 0
    local carriedNow = calcCarriedValue(prof)
    local payload = {
        status         = status or "survived",
        map            = tostring(st.map or game.GetMap()),
        nick           = ply:Nick(),
        duration       = dur,
        kills          = st.kills or 0,
        headshots      = st.headshots or 0,
        cashDelta      = cashNow - (st.startCash or cashNow),
        bonus          = (extra and extra.bonus) or 0,
        carriedVal     = (extra and extra.carriedVal) or carriedNow,
        lostVal        = (extra and extra.lostVal) or 0,
        deathMode      = E.GetDeathModeLabel and E.GetDeathModeLabel() or "",
        totalRaids     = prof and (prof.raids or 0) or 0,
        totalExtracted = prof and (prof.extracted or 0) or 0,
        totalKills     = prof and (prof.kills or 0) or 0,
        returnIn       = (extra and extra.returnIn) or 0,
        topItems       = (extra and extra.topItems) or {},
        isAdmin        = E.IsAdmin(ply),
    }
    local raw = util.TableToJSON(payload) or "{}"
    net.Start("ZDF_Ext_RaidResult")
        net.WriteString(raw)
    net.Send(ply)
end

-- Веса редкости оружия по тиру сундука (1=дешёвый, 2=обычный mixed, 3=военный tier2, 4=элитный tier3/rare)
local CHEST_WEP_WEIGHTS = {
    [1] = { pistol = 10, melee = 6, grenade = 5, smg = 3, shotgun = 2 },
    [2] = { pistol = 10, melee = 5, grenade = 5, smg = 6, shotgun = 4, rifle = 1.0 },
    [3] = { pistol = 4, smg = 8, shotgun = 7, rifle = 5, sniper = 0.7, mg = 0.35 },
    [4] = { smg = 4, shotgun = 5, rifle = 9, sniper = 4, mg = 2.5, nade = 1.2 },
}

local CHEST_WEP_MAX_PRICE = { [1] = 1550, [2] = 2250, [3] = 3600, [4] = 5500 }

local function pickWeightedChestWeapon(tier)
    local t = math.Clamp(tonumber(tier) or 2, 1, 4)
    local weights = CHEST_WEP_WEIGHTS[t] or CHEST_WEP_WEIGHTS[2]
    local maxP = CHEST_WEP_MAX_PRICE[t] or 2250
    local buckets, total = {}, 0

    for _, w in ipairs(weapons.GetList() or {}) do
        local cls = w.ClassName
        if cls and w.Spawnable == true and not E.IsExcludedWeapon(cls, w) and E.IsAllowedTraderPack(cls, w) then
            local def = E.GetWeaponDef(cls)
            if def and (def.slot ~= "none" or def.isGrenade) then
                local tk = def.isGrenade and "grenade" or (def.tierKey or "rifle")
                local wt = weights[tk] or 0
                local price = def.price or 0
                -- Дополнительная страховка: пулемёты/снайперки/гранатомёты НИКОГДА не падают в тиры 1–2
                if (tk == "mg" or tk == "sniper" or tk == "nade") and t <= 2 then wt = 0 end
                if wt > 0 and (price <= maxP or tk == "mg" or tk == "sniper" or tk == "nade") then
                    if not buckets[tk] then
                        buckets[tk] = { weight = wt, items = {}, itemWeights = {}, itemTotal = 0 }
                        total = total + wt
                    end
                    local b = buckets[tk]
                    -- Учёт реальной редкости EFT (RarityPvE из SPT): Common падает чаще, Superrare/Elite — реже
                    local rar = def.eftRarity or 1
                    local rarMult = (rar == 4 and 0.20) or (rar == 3 and 0.45) or (rar == 2 and 0.85) or 1.25
                    if t <= 2 and rar >= 3 then rarMult = rarMult * 0.35 end
                    b.items[#b.items + 1] = def.id
                    b.itemWeights[#b.itemWeights + 1] = rarMult
                    b.itemTotal = b.itemTotal + rarMult
                end
            end
        end
    end

    if total <= 0 then return "wep:weapon_pistol" end
    local function pickInBucket(b)
        if b.itemTotal and b.itemTotal > 0 then
            local rr = math.random() * b.itemTotal
            for i = 1, #b.items do
                rr = rr - b.itemWeights[i]
                if rr <= 0 then return b.items[i] end
            end
        end
        return b.items[math.random(#b.items)]
    end
    local r = math.random() * total
    for _, b in pairs(buckets) do
        r = r - b.weight
        if r <= 0 then
            return pickInBucket(b)
        end
    end
    for _, b in pairs(buckets) do
        return pickInBucket(b)
    end
    return "wep:weapon_pistol"
end

function E.GenerateChestGrid(mode, maxTier)
    local mult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0)
    local grid = G.NewGrid(6, 5)
    local tier = maxTier or ((mode == "tier3" or mode == "rare") and 4 or (mode == "tier2" and 3 or (mode == "tier1" and 1 or 2)))
    local count = math.Clamp(math.Round(math.random(3, 5) * mult), 2, 10)
    -- 3. Незадействованный спавн в chest (не путаем с legacyAmmo)
    local pool = {}
    for id, d in pairs(E.Items) do
        local ok = (d.tier or 1) <= tier and not d.legacyAmmo
        if mode == "med" then ok = (d.cat == "med" or d.cat == "food")
        elseif mode == "ammo" then ok = (d.cat == "ammo" and not d.legacyAmmo) end
        if ok then pool[#pool + 1] = id end
    end
    for _ = 1, count do
        if #pool > 0 then
            local id = pool[math.random(#pool)]
            local d = E.GetDef(id)
            local amt = (d and d.cat == "ammo") and (d.packAmt or 15) or math.random(1, math.min(2, d and d.maxStack or 1))
            G.AddItem(grid, G.NewItem(id, amt))
        end
    end
    -- Шанс на оружие внутри не-мед/не-патронных сундуков (с честной редкостью по тиру сундука!)
    if mode ~= "med" and mode ~= "ammo" and math.random() < (0.45 * mult) then
        local pickedId = pickWeightedChestWeapon(tier)
        local pDef = E.GetDef(pickedId)
        G.AddItem(grid, G.NewItem(pickedId, 1, pDef and not pDef.isGrenade and { clipAmmo = pDef.clipSize } or nil))
        if pDef and pDef.cls and E.GetMagDef and E.GetMagDef(pDef.cls) then
            G.AddItem(grid, G.NewItem(E.MakeMagItemId(pDef.cls), 1, { magAmmo = math.random(0, pDef.clipSize or 15) }))
        end
    end
    -- Небольшой шанс найти Спидлоадер в редких/средних ящиках
    if tier >= 2 and mode ~= "med" and math.random() < 0.14 then
        G.AddItem(grid, G.NewItem("tool_speedloader", 1))
    end
    -- Реальные обвесы ARC9 EFT / MW Base внутри оружейных и обычных ящиков
    if mode ~= "med" and mode ~= "ammo" and E.Atts and E.Atts.BuildLootPool and math.random() < (0.42 * mult) then
        local apool = E.Atts.BuildLootPool(tier)
        if #apool > 0 then
            local tries = (tier >= 3 and math.random() < 0.45) and 2 or 1
            for _ = 1, tries do
                G.AddItem(grid, G.NewItem(apool[math.random(#apool)], 1))
            end
        end
    end
    return grid
end

function E.OpenChestContainer(ply, chest)
    if not IsValid(ply) or not IsValid(chest) then return end
    if not chest._zdfExtGrid then
        local mode = (chest.GetLootMode and chest:GetLootMode()) or chest.PresetLootMode or "mixed"
        local maxTier = (mode == "tier1" and 1) or ((mode == "tier3" or mode == "rare") and 4) or (mode == "tier2" and 3) or 2
        chest._zdfExtGrid = E.GenerateChestGrid(mode, maxTier)
    end
    E.OpenContainer(ply, chest, "КОНТЕЙНЕР С ЛУТОМ", chest._zdfExtGrid)
end

local walkableCache = { map = nil, origin = nil, pts = nil }

local function floorFilter(e)
    return not (IsValid(e) and (e:IsPlayer() or e:IsNPC() or e:IsNextBot()))
end

local function snapToPlayableFloor(pos)
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 72),
        endpos = pos - Vector(0, 0, 260),
        mask = MASK_PLAYERSOLID,
        filter = floorFilter,
    })
    if tr.Hit and not tr.StartSolid and not tr.HitSky and tr.HitNormal.z >= 0.65 then
        return tr.HitPos + Vector(0, 0, 2), tr
    end
    return nil, tr
end

local function isValidWalkSpot(pos)
    local floored, tr = snapToPlayableFloor(pos)
    if not floored then return nil end
    -- Отсекаем воду и невидимые стены (CONTENTS_PLAYERCLIP — главная причина спавнов за картой на L4D2!)
    local cLow = util.PointContents(floored + Vector(0, 0, 14))
    local cMid = util.PointContents(floored + Vector(0, 0, 44))
    if bit.band(cLow, CONTENTS_WATER) ~= 0 then return nil end
    if bit.band(cLow, CONTENTS_PLAYERCLIP) ~= 0 or bit.band(cMid, CONTENTS_PLAYERCLIP) ~= 0 then return nil end
    if tr.HitTexture and string.find(string.upper(tr.HitTexture), "SKYBOX", 1, true) then return nil end
    -- Компактный hull проверяет свободное место (не бракует точки рядом со стеной/мебелью!)
    local hull = util.TraceHull({
        start = floored + Vector(0, 0, 8),
        endpos = floored + Vector(0, 0, 58),
        mins = Vector(-12, -12, 0),
        maxs = Vector(12, 12, 4),
        mask = MASK_PLAYERSOLID_BRUSHONLY,
    })
    if hull.Hit or hull.StartSolid then return nil end
    return floored
end

local function getPlayableOrigin()
    local rawFallback = nil
    -- 1. Живой игрок, если уже на карте
    for _, p in ipairs(player.GetHumans()) do
        if IsValid(p) and p:Alive() then
            if not rawFallback then rawFallback = p:GetPos() end
            local ok = isValidWalkSpot(p:GetPos())
            if ok then return ok end
        end
    end
    -- 2. Реальные точки спавна (включая L4D2 c4m1_milltown_a: info_survivor_position!)
    for _, cls in ipairs({
        "info_survivor_position", "info_player_coop", "info_player_start",
        "info_player_deathmatch", "info_player_terrorist", "info_player_counterterrorist",
    }) do
        for _, ent in ipairs(ents.FindByClass(cls)) do
            if IsValid(ent) then
                if not rawFallback then rawFallback = ent:GetPos() end
                local ok = isValidWalkSpot(ent:GetPos())
                if ok then return ok end
            end
        end
    end
    return rawFallback or Vector(0, 0, 0)
end

-- Строит облако проходимых точек от спавна игрока (не прыгает через PLAYERCLIP-стены!).
local function buildWalkableCloud(origin)
    local curMap = game.GetMap()
    if walkableCache.map == curMap and walkableCache.pts and #walkableCache.pts >= 16
       and walkableCache.origin and walkableCache.origin:DistToSqr(origin) < 900 * 900 then
        return walkableCache.pts
    end

    local startFloor = isValidWalkSpot(origin) or snapToPlayableFloor(origin) or origin
    local pts = {}
    local seen = {}
    local function addUnique(p)
        local key = string.format("%d:%d", math.floor(p.x / 130), math.floor(p.y / 130))
        if seen[key] then return false end
        seen[key] = true
        pts[#pts + 1] = p
        return true
    end
    addUnique(startFloor)
    local nNav, nBfs, nFb = 0, 0, 0

    -- A) Если загружен navmesh — идём BFS-волной от спавна игрока (отсекает изолированные зоны за картой!)
    if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
        local startArea = navmesh.GetNearestNavArea(startFloor, false, 1200, false, true)
        if startArea then
            local queue = { startArea }
            local visited = { [startArea:GetID()] = true }
            local qIdx = 1
            while qIdx <= #queue and #visited < 800 and #pts < 320 do
                local area = queue[qIdx]; qIdx = qIdx + 1
                if area and not area:IsUnderwater() then
                    local c = area:GetCenter()
                    if c:DistToSqr(startFloor) <= 3800 * 3800 then
                        local ok = isValidWalkSpot(c)
                        if ok and addUnique(ok) then nNav = nNav + 1 end
                        for _, adj in ipairs(area:GetAdjacentAreas() or {}) do
                            if adj and not visited[adj:GetID()] and not adj:IsUnderwater() then
                                local nc = adj:GetCenter()
                                if math.abs(nc.z - c.z) <= 180 then
                                    local blocked = false
                                    if nc:DistToSqr(c) <= 600 * 600 then
                                        -- TraceLine не застревает на перилах/углах, но упирается в PLAYERCLIP и стены!
                                        local wtr = util.TraceLine({
                                            start = c + Vector(0, 0, 44),
                                            endpos = nc + Vector(0, 0, 44),
                                            mask = MASK_PLAYERSOLID_BRUSHONLY,
                                        })
                                        if wtr.Hit then blocked = true end
                                    end
                                    if not blocked then
                                        visited[adj:GetID()] = true
                                        queue[#queue + 1] = adj
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- B) Если navmesh нет или он неполный — компактный 8-направленный BFS TraceHull (шаг 120, проходит двери/крыльца, стопает PLAYERCLIP!)
    if #pts < 28 then
        local dirs = {
            Vector(1, 0, 0), Vector(-1, 0, 0), Vector(0, 1, 0), Vector(0, -1, 0),
            Vector(0.707, 0.707, 0), Vector(-0.707, 0.707, 0), Vector(0.707, -0.707, 0), Vector(-0.707, -0.707, 0),
        }
        local step = 120
        local maxR2 = 3800 * 3800
        local q = { startFloor }
        local qi = 1
        while qi <= #q and #pts < 320 and qi <= 900 do
            local cur = q[qi]; qi = qi + 1
            local offset = math.random(0, 7)
            for k = 0, 7 do
                local d = dirs[((k + offset) % 8) + 1]
                local hStart = cur + Vector(0, 0, 44)
                local hEnd = hStart + d * step
                local tr = util.TraceHull({
                    start = hStart,
                    endpos = hEnd,
                    mins = Vector(-10, -10, -8),
                    maxs = Vector(10, 10, 20),
                    mask = MASK_PLAYERSOLID_BRUSHONLY,
                })
                local reach = nil
                if not tr.StartSolid then
                    if not tr.Hit then
                        reach = tr.HitPos - Vector(0, 0, 42)
                    elseif tr.Fraction >= 0.45 then
                        reach = tr.HitPos - d * 18 - Vector(0, 0, 42)
                    end
                end
                if reach and reach:DistToSqr(startFloor) <= maxR2 then
                    local down = util.TraceLine({
                        start = reach + Vector(0, 0, 56),
                        endpos = reach - Vector(0, 0, 180),
                        mask = MASK_PLAYERSOLID,
                        filter = floorFilter,
                    })
                    if down.Hit and not down.StartSolid and not down.HitSky and down.HitNormal.z >= 0.65 then
                        local dz = down.HitPos.z - cur.z
                        if dz >= -180 and dz <= 64 then
                            local ok = isValidWalkSpot(down.HitPos + Vector(0, 0, 2))
                            if ok and addUnique(ok) then
                                nBfs = nBfs + 1
                                q[#q + 1] = ok
                            end
                        end
                    end
                end
            end
        end
    end

    -- C) Страховочный радиальный прогон, если старт оказался в тесном/запертом боксе — никогда не оставляем карту пустой!
    if #pts < 12 then
        for _ = 1, 140 do
            local ang = math.rad(math.random(0, 359))
            local dist = math.random(220, 2400)
            local probe = startFloor + Vector(math.cos(ang) * dist, math.sin(ang) * dist, 180)
            local ok = isValidWalkSpot(probe)
            if ok and addUnique(ok) then nFb = nFb + 1 end
            if #pts >= 80 then break end
        end
    end

    walkableCache.map = curMap
    walkableCache.origin = startFloor
    walkableCache.pts = pts
    print(string.format("[Zombie Extraction] Облако=%d точек (nav=%d, bfs=%d, fb=%d | карта=%s | старт=%.0f,%.0f,%.0f)",
        #pts, nNav, nBfs, nFb, curMap, startFloor.x, startFloor.y, startFloor.z))
    return pts
end

local function findSafeGroundAround(origin, minDist, maxDist)
    local cloud = buildWalkableCloud(origin)
    if not cloud or #cloud == 0 then return nil end
    local min2, max2 = minDist * minDist, maxDist * maxDist
    local matches = {}
    for i = 1, #cloud do
        local p = cloud[i]
        local d2 = p:DistToSqr(origin)
        if d2 >= min2 and d2 <= max2 then
            matches[#matches + 1] = p
        end
    end
    if #matches == 0 then return nil end
    return matches[math.random(#matches)]
end

local function findFarGround(origin, minDist, maxDist, avoidList, avoidDist, tries)
    avoidList = avoidList or {}
    local avoidSqr = (avoidDist or 0) * (avoidDist or 0)
    for _ = 1, (tries or 18) do
        local pos = findSafeGroundAround(origin, minDist, maxDist)
        if pos then
            local ok = true
            if avoidSqr > 0 then
                for _, ap in ipairs(avoidList) do
                    if pos:DistToSqr(ap) < avoidSqr then ok = false; break end
                end
            end
            if ok then return pos end
        end
    end
    return nil
end

local function spawnSavedPoints()
    local inBunker = E.IsBunkerMap()
    SetGlobalBool("ZDF_InBunkerMap", inBunker)
    print(string.format("[Zombie Extraction] Карта=%s | Бункер=%s | Режим=%s",
        tostring(game.GetMap()), tostring(E.GetBunkerMap()), inBunker and "БУНКЕР" or "ВЫЛАЗКА"))

    if inBunker then
        -- Гарантируем мирный бункер без случайных точек эвакуации / рейд-зомби
        for _, ex in ipairs(ents.FindByClass("ent_zdf_extract")) do ex:Remove() end
        for _, n in ipairs(ents.FindByClass("npc_*")) do
            if IsValid(n) and n:GetNWBool("ZDF_RaidNPC", false) then n:Remove() end
        end
        local bPts = E.LoadMapPoints("bunkers")
        for _, pt in ipairs(bPts) do
            local t = ents.Create("ent_zdf_bunker_terminal")
            if IsValid(t) then
                t:SetPos(Vector(pt.x or 0, pt.y or 0, pt.z or 0))
                t:SetAngles(Angle(0, pt.yaw or 0, 0))
                t:Spawn(); t:Activate()
            end
        end
        local trPts = E.LoadMapPoints("traders")
        for _, pt in ipairs(trPts) do
            local t = ents.Create("ent_zdf_trader")
            if IsValid(t) then
                t:SetPos(Vector(pt.x or 0, pt.y or 0, pt.z or 0))
                t:SetAngles(Angle(0, pt.yaw or 0, 0))
                t:Spawn(); t:Activate()
            end
        end
        -- Если админ ещё не расставил терминал/торговца на карте-бункере — ставим рядом со стартом
        if #bPts == 0 or #trPts == 0 then
            local sp = ents.FindByClass("info_player_start")[1]
            local base = IsValid(sp) and sp:GetPos() or Vector(0, 0, 0)
            if #bPts == 0 then
                local pos = findSafeGroundAround(base, 80, 220) or (base + Vector(120, 0, 10))
                local t = ents.Create("ent_zdf_bunker_terminal")
                if IsValid(t) then t:SetPos(pos); t:SetAngles(Angle(0, (base - pos):Angle().y, 0)); t:Spawn(); t:Activate() end
            end
            if #trPts == 0 then
                local pos = findSafeGroundAround(base, 110, 260) or (base + Vector(0, 140, 10))
                local t = ents.Create("ent_zdf_trader")
                if IsValid(t) then t:SetPos(pos); t:SetAngles(Angle(0, (base - pos):Angle().y, 0)); t:Spawn(); t:Activate() end
            end
        end
        SetGlobalFloat("ZDF_RaidEnd", 0)
        SetGlobalFloat("ZDF_RaidDuration", 0)
    else
        local base = getPlayableOrigin()
        walkableCache.pts = nil
        buildWalkableCloud(base)
        local extractPositions = {}

        local exPts = E.LoadMapPoints("extracts")
        for i, pt in ipairs(exPts) do
            local ex = ents.Create("ent_zdf_extract")
            if IsValid(ex) then
                local ep = Vector(pt.x or 0, pt.y or 0, pt.z or 0)
                ex:SetPos(ep)
                ex:SetNWString("ZDF_ExtractName", pt.name or ("ВЫХОД " .. i))
                ex:Spawn(); ex:Activate()
                extractPositions[#extractPositions + 1] = ep
            end
        end
        if #exPts == 0 and E.CV.autoExtracts:GetBool() then
            local made = 0
            for i = 1, 3 do
                local pos = findFarGround(base, 1000, 3400, extractPositions, 700, 24)
                    or findFarGround(base, 650, 2200, extractPositions, 500, 20)
                    or findFarGround(base, 350, 1400, extractPositions, 300, 16)
                if pos then
                    made = made + 1
                    local ex = ents.Create("ent_zdf_extract")
                    if IsValid(ex) then
                        ex:SetPos(pos)
                        ex:SetNWString("ZDF_ExtractName", "ТОЧКА ЭВАКУАЦИИ " .. made)
                        ex:Spawn(); ex:Activate()
                        extractPositions[#extractPositions + 1] = pos
                    end
                end
            end
        end
        local dur = E.CV.raidTimer:GetInt()
        raidEndAt = dur > 0 and (CurTime() + dur) or 0
        raidWarned = {}
        SetGlobalFloat("ZDF_RaidEnd", raidEndAt)
        SetGlobalFloat("ZDF_RaidDuration", dur > 0 and dur or 0)

        -- Автоспавн лута на карте вылазки (держим СТРОГО вдали от точек эвакуации и друг от друга!)
        local mult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0)
        local chestPositions = {}
        local itemPositions = {}

        local function farFromExtracts(pos, minDist)
            local s = minDist * minDist
            for _, ep in ipairs(extractPositions) do
                if pos:DistToSqr(ep) < s then return false end
            end
            return true
        end

        -- 1. Ящики с лутом (ent_zd_loot_chest, если установлен ZDL)
        local existingChests = #ents.FindByClass("ent_zd_loot_chest")
        if existingChests == 0 and scripted_ents.GetStored("ent_zd_loot_chest") then
            local modes = { "mixed", "ammo", "med", "tier2", "mixed", "ammo", "tier3" }
            local targetChests = math.Clamp(math.Round(10 * mult), 4, 18)
            for i = 1, targetChests do
                local pos = nil
                for _ = 1, 24 do
                    local cand = findFarGround(base, 320, 2800, chestPositions, 280, 1)
                    if cand and farFromExtracts(cand, 550) then pos = cand; break end
                end
                if pos then
                    local ch = ents.Create("ent_zd_loot_chest")
                    if IsValid(ch) then
                        ch.PresetLootMode = modes[(i - 1) % #modes + 1]
                        ch:SetPos(pos + Vector(0, 0, 6))
                        ch:SetAngles(Angle(0, math.random(0, 359), 0))
                        ch:Spawn(); ch:Activate()
                        chestPositions[#chestPositions + 1] = pos
                    end
                end
            end
        end

        -- 2. Наземный лут (работает даже без ZDL, разбросан вдали от эвакуации!)
        local existingWorld = #ents.FindByClass("ent_zdf_world_item")
        if existingWorld < 6 then
            local starterAmmoPool = { "ammo_9x19", "ammo_545x39", "ammo_762x39", "ammo_12x70" }
            local starterNear = { starterAmmoPool[math.random(#starterAmmoPool)], "med_bandage", "food_bread" }
            local floorPool = {
                "ammo_9x19", "ammo_9x18", "ammo_9x21", "ammo_762x25", "ammo_45acp", "ammo_545x39", "ammo_556x45", "ammo_58x42", "ammo_300blk", "ammo_366tkm", "ammo_762x39", "ammo_762x51", "ammo_308me", "ammo_762x54r", "ammo_93x64", "ammo_68x51", "ammo_127x55", "ammo_12x70", "ammo_20x70", "ammo_23x75", "ammo_357", "ammo_40x46",
                "med_bandage", "med_ai2", "med_orange", "med_analgin", "med_ifak",
                "food_tushonka", "food_bread", "food_energy", "food_sausage", "food_chips", "food_water", "food_juice", "food_cola", "food_milk",
                "loot_bolts", "loot_tape", "loot_pda", "loot_cpu",
            }
            local targetItems = math.Clamp(math.Round(14 * mult), 6, 26)
            for idx = 1, targetItems do
                local minD = (idx <= 3) and 220 or 500
                local maxD = (idx <= 3) and 750 or 2600
                local pos = nil
                for _ = 1, 22 do
                    local cand = findFarGround(base, minD, maxD, itemPositions, 150, 1)
                    if cand and farFromExtracts(cand, 450) then pos = cand; break end
                end
                if pos then
                    local id = (idx <= 3) and starterNear[idx] or floorPool[math.random(#floorPool)]
                    local d = E.GetDef(id)
                    local amt = (d and d.cat == "ammo") and (d.packAmt or 30) or 1
                    local it = G.NewItem(id, amt)
                    if it then
                        E.SpawnWorldItem(pos + Vector(0, 0, 10), Vector(0, 0, 0), it)
                        itemPositions[#itemPositions + 1] = pos
                    end
                end
            end
        end
        print(string.format("[Zombie Extraction] Заспавнено: выходы=%d, ящики=%d, лут=%d",
            #extractPositions, #ents.FindByClass("ent_zd_loot_chest"), #ents.FindByClass("ent_zdf_world_item")))
    end
end

local function returnAllToBunker(reason, instant)
    if raidReturning and not instant then return end
    local bMap = E.NormalizeMapName(E.GetBunkerMap())
    if not bMap or bMap == "" then bMap = "gm_construct" end
    if not file.Exists("maps/" .. bMap .. ".bsp", "GAME") then
        for _, p in ipairs(player.GetAll()) do
            E.Notify(p, "Карта-бункер не найдена: " .. tostring(bMap), "err")
        end
        return
    end
    local alreadyWaiting = raidReturning
    raidReturning = true
    if timer.Exists("ZDF_Ext_ReturnBunkerTimer") then
        timer.Remove("ZDF_Ext_ReturnBunkerTimer")
    end
    for _, p in ipairs(player.GetAll()) do
        if not alreadyWaiting or instant then
            E.Notify(p, (reason or "Возврат в бункер...") .. " (" .. bMap .. ")")
        end
        if p._zdfExtracted or E.IsBunkerMap() then E.SaveProfile(p) end
    end
    local delay = instant and 0.4 or 15.5
    timer.Create("ZDF_Ext_ReturnBunkerTimer", delay, 1, function()
        game.ConsoleCommand("changelevel " .. bMap .. "\n")
    end)
end

local function checkRaidFinish()
    if E.IsBunkerMap() or raidReturning then return end
    local humans = player.GetHumans()
    if #humans == 0 then return end
    local active = 0
    for _, p in ipairs(humans) do
        if p:Alive() and not p._zdfExtracted then active = active + 1 end
    end
    if active == 0 and E.CV.autoReturn:GetBool() then
        returnAllToBunker("Вылазка завершена. Возвращаемся в бункер!")
    end
end

local function applyDeathRules(ply)
    local prof = E.GetProfile(ply)
    if not prof or E.IsBunkerMap() or ply._zdfExtracted then return end
    local mode = E.GetDeathMode()
    local status = ply._zdfMIA and "mia" or "kia"
    local lostVal = 0
    local function addLost(it)
        if not it or not it.id then return end
        local d = E.GetDef and E.GetDef(it.id)
        if not d then return end
        local v = (E.GetItemValue and E.GetItemValue(it)) or ((d.price or 0) * (it.amt or 1))
        lostVal = lostVal + math.max(0, math.floor(tonumber(v) or 0))
    end
    if mode == 0 then
        E.SaveProfile(ply)
        E.Notify(ply, "Режим БЕЗ ПОТЕРЬ: всё снаряжение сохранено.")
        sendRaidResult(ply, status, { lostVal = 0, returnIn = 15, topItems = {} })
        return
    end
    local dropped = {}
    if mode == 1 then
        if prof.backpack and prof.backpack.items then
            for _, it in ipairs(prof.backpack.items) do dropped[#dropped + 1] = it; addLost(it) end
            prof.backpack.items = {}
        end
        E.Notify(ply, "Мягкий режим: содержимое рюкзака потеряно, экипировка спасена.", "err")
    else
        for _, slotId in ipairs({ "primary1", "primary2", "pistol", "melee", "helmet", "facecover", "headset", "eyewear", "armband", "nvg", "armor", "rig", "backpack" }) do
            -- Защищённый подсумок ("pouch") и его содержимое НИКОГДА не теряются при смерти!
            if prof.equip and prof.equip[slotId] then dropped[#dropped + 1] = prof.equip[slotId]; addLost(prof.equip[slotId]); prof.equip[slotId] = nil end
        end
        for _, gn in ipairs({ "pockets", "rig", "backpack" }) do
            local g = prof[gn]
            if g and g.items then
                for _, it in ipairs(g.items) do dropped[#dropped + 1] = it; addLost(it) end
                g.items = {}
            end
        end
        prof.ammo = {}
        if not E.CV.keepMoney:GetBool() then prof.cash = 0 end
        G.SyncContainerSizes(prof)
        local pouchSaved = (prof.pouch and prof.pouch.items and #prof.pouch.items > 0) and " Подсумок сохранён!" or ""
        E.Notify(ply, "Вы погибли! Весь рейд-лут потерян. Схрон в бункере цел." .. pouchSaved, "err")
    end
    if E.CV.dropOnDeath:GetBool() and #dropped > 0 then
        local okBag, errBag = pcall(E.SpawnLootBag, ply:GetPos(), "Сумка " .. ply:Nick(), dropped)
        if not okBag then ErrorNoHalt("[Zombie Extraction] SpawnLootBag err: " .. tostring(errBag) .. "\n") end
    end
    local okSave, errSave = pcall(E.SaveProfile, ply)
    if not okSave then ErrorNoHalt("[Zombie Extraction] SaveProfile err: " .. tostring(errSave) .. "\n") end
    sendRaidResult(ply, status, { lostVal = lostVal, returnIn = 15, topItems = collectTopItems(dropped, 6) })
end

hook.Add("InitPostEntity", "ZDF_Ext_MapInit", function()
    SetGlobalBool("ZDF_InBunkerMap", E.IsBunkerMap())
    timer.Simple(0.8, spawnSavedPoints)
end)

hook.Add("PostCleanupMap", "ZDF_Ext_MapCleanup", function()
    walkableCache.pts = nil
    timer.Simple(0.5, spawnSavedPoints)
end)

hook.Add("PlayerInitialSpawn", "ZDF_Ext_PlayerInit", function(ply)
    ply._zdfExtracted = false
    ply._zdfMIA = false
    local prof = E.LoadProfile(ply)
    if not E.IsBunkerMap() and prof then
        prof.raids = (prof.raids or 0) + 1
        ply._zdfRaidStats = nil
        ensureRaidStats(ply, prof)
    end
    timer.Simple(0.6, function()
        if not IsValid(ply) then return end
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        if E.TM then
            if E.IsBunkerMap() then E.TM.HealFullForBunker(ply) elseif prof then E.TM.PushSurvivalToTH(ply, prof) end
        end
        E.SyncPlayer(ply)
        if E.IsBunkerMap() then
            E.Notify(ply, "БУНКЕР: [Tab]/[I] — Схрон и инвентарь, [F4] — Вылазка и настройки.")
        else
            E.Notify(ply, "ВЫЛАЗКА (" .. E.GetDeathModeLabel() .. "): ищите ящики/патроны [E], бейте зомби, выход — зелёная точка!")
        end
    end)
end)

hook.Add("PlayerSpawn", "ZDF_Ext_PlayerSpawn", function(ply)
    timer.Simple(0.15, function()
        if not IsValid(ply) or not ply:Alive() then return end
        if ply._zdfExtracted then
            ply:Spectate(OBS_MODE_ROAMING)
            ply:StripWeapons()
            return
        end
        local prof = E.GetProfile(ply)
        -- Магазинное и трубчатое оружие не использует старый глобальный резерв — сохраняем только гранаты/РПГ!
        if prof and prof.ammo then
            for _, name in ipairs({ "Grenade", "RPG_Round", "css_hegrenade", "css_flashbang", "css_smokegrenade" }) do
                local amt = tonumber(prof.ammo[name]) or 0
                local id = game.GetAmmoID(name)
                if id and id >= 0 and amt > 0 then ply:GiveAmmo(amt, id, true) end
            end
        end
        E.SyncWeapons(ply)
        E.SyncArmor(ply)
        if E.TM then
            if E.IsBunkerMap() then E.TM.HealFullForBunker(ply) elseif prof then E.TM.PushSurvivalToTH(ply, prof) end
        end
        if E.IsBunkerMap() and E.CV.sandboxBunker:GetBool() then
            ply:GodEnable(); ply._zdfBunkerGodSet = true
        elseif ply._zdfBunkerGodSet then
            ply:GodDisable(); ply._zdfBunkerGodSet = false
        end
        E.SyncPlayer(ply)
        if not E.IsBunkerMap() and E.CV.autoExtracts:GetBool() and #ents.FindByClass("ent_zdf_extract") == 0 then
            walkableCache.pts = nil
            spawnSavedPoints()
        end
    end)
end)

hook.Add("PlayerDeath", "ZDF_Ext_PlayerDeath", function(ply)
    playerExtract[ply] = nil
    ply:SetNWFloat("ZDF_ExtProgress", 0)
    if not E.IsBunkerMap() and not ply._zdfExtracted then
        applyDeathRules(ply)
        timer.Simple(1.0, checkRaidFinish)
    elseif E.IsBunkerMap() and not ply._zdfExtracted then
        E.Notify(ply, "Вы погибли в бункере (бессмертие выключено) — снаряжение и схрон сохранены.", "err")
    end
end)

-- Бессмертие на карте-бункере
hook.Add("EntityTakeDamage", "ZDF_Ext_BunkerGod", function(ent, dmg)
    if E.IsBunkerMap() and E.CV.sandboxBunker:GetBool() and IsValid(ent) and ent:IsPlayer() then
        return true
    end
end)

-- Автоспавн зомби + награды/дроп в вылазках
local nextZombieSpawn = 0
local function countHostiles()
    local c = 0
    for _, n in ipairs(ents.GetAll()) do
        if IsValid(n) and (n:IsNPC() or n:IsNextBot()) and n:Health() > 0 then
            local cls = string.lower(n:GetClass() or "")
            if string.find(cls, "zombie", 1, true) or string.find(cls, "headcrab", 1, true) or string.find(cls, "antlion", 1, true) then
                c = c + 1
            end
        end
    end
    return c
end

local function spawnRaidZombie()
    local humans = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted then humans[#humans + 1] = p end
    end
    if #humans == 0 then return end
    local base = humans[math.random(#humans)]:GetPos()
    local pos = findSafeGroundAround(base, 650, 1750)
    if not pos then return end
    local roll = math.random(100)
    local cls = (roll > 96) and "npc_antlionguard" or (roll > 82 and "npc_poisonzombie" or (roll > 56 and "npc_fastzombie" or "npc_zombie"))
    local n = ents.Create(cls)
    if not IsValid(n) then return end
    n:SetPos(pos + Vector(0, 0, 8))
    n:SetAngles(Angle(0, math.random(0, 359), 0))
    n:Spawn(); n:Activate()
    local hpMult = math.Clamp(E.CV.enemyHP:GetFloat(), 0.5, 4.0)
    local baseHP = (cls == "npc_antlionguard") and 650 or (cls == "npc_poisonzombie" and 240 or (cls == "npc_fastzombie" and 75 or 110))
    n:SetMaxHealth(math.Round(baseHP * hpMult))
    n:SetHealth(math.Round(baseHP * hpMult))
    n:SetNWBool("ZDF_RaidNPC", true)
    local target = humans[math.random(#humans)]
    if n.SetEnemy then n:SetEnemy(target) end
    if n.UpdateEnemyMemory then n:UpdateEnemyMemory(target, target:GetPos()) end
end

hook.Add("OnNPCKilled", "ZDF_Ext_NPCReward", function(npc, attacker)
    if E.IsBunkerMap() or not IsValid(npc) then return end
    local cls = string.lower(npc:GetClass() or "")
    local isZ = npc:GetNWBool("ZDF_RaidNPC", false) or string.find(cls, "zombie", 1, true) or string.find(cls, "antlion", 1, true)
    if not isZ then return end
    local ply = IsValid(attacker) and attacker:IsPlayer() and attacker or nil
    if IsValid(ply) then
        local prof = E.GetProfile(ply)
        if prof then
            local mult = (cls == "npc_antlionguard") and 8 or (cls == "npc_poisonzombie" and 3 or (cls == "npc_fastzombie" and 1.5 or 1))
            local rew = math.floor(E.CV.killReward:GetInt() * mult)
            prof.cash = (prof.cash or 0) + rew
            prof.kills = (prof.kills or 0) + 1
            local st = ensureRaidStats(ply, prof)
            st.kills = (st.kills or 0) + 1
            if npc.LastHitGroup and npc:LastHitGroup() == HITGROUP_HEAD then
                st.headshots = (st.headshots or 0) + 1
            end
            ply:SetNWInt("ZDF_Cash", prof.cash)
        end
    end
    -- Лут-сумки с зомби
    local lootMult = math.Clamp(E.CV.lootMult:GetFloat(), 0.3, 3.0)
    local dropChance = (cls == "npc_antlionguard") and 1.0 or (cls == "npc_poisonzombie" and 0.75 or (0.35 * lootMult))
    if math.random() < dropChance then
        local items = {}
        if cls == "npc_antlionguard" then
            items[#items + 1] = G.NewItem("loot_dogtag", 1)
            items[#items + 1] = G.NewItem("loot_intel", 1)
            items[#items + 1] = G.NewItem("med_ifak", 1)
        elseif cls == "npc_poisonzombie" then
            items[#items + 1] = G.NewItem("loot_reagent", 1)
            items[#items + 1] = G.NewItem(math.random(2) == 1 and "med_army" or "med_hercules", 1)
            items[#items + 1] = G.NewItem("food_tushonka", 1)
        else
            local pool = {
                "loot_bolts", "loot_tape", "loot_pda", "loot_cpu",
                "food_cracker", "food_bread", "food_sausage", "food_tushonka", "food_energy", "food_chips", "food_choco", "food_vodka", "food_water", "food_juice", "food_cola",
                "med_bandage", "med_orange", "med_ai2", "med_analgin",
                "ammo_9x19", "ammo_9x18", "ammo_9x21", "ammo_762x25", "ammo_45acp", "ammo_545x39", "ammo_556x45", "ammo_58x42", "ammo_300blk", "ammo_366tkm", "ammo_762x39", "ammo_762x51", "ammo_308me", "ammo_762x54r", "ammo_93x64", "ammo_68x51", "ammo_127x55", "ammo_12x70", "ammo_20x70", "ammo_23x75",
            }
            local id = pool[math.random(#pool)]
            local d = E.GetDef(id)
            items[#items + 1] = G.NewItem(id, (d and d.cat == "ammo") and math.min(d.packAmt or 20, 20) or 1)
        end
        E.SpawnLootBag(npc:GetPos(), cls == "npc_antlionguard" and "Трофеи босса" or "Хабар с заражённого", items)
    end
end)

-- Главный тик вылазки: эвакуация + таймер + спавн
timer.Create("ZDF_Ext_RaidTick", 0.25, 0, function()
    if E.IsBunkerMap() or raidReturning then return end
    local now = CurTime()

    -- Предупреждения по таймеру вылазки (5 мин, 2 мин, 1 мин, 30 сек, 10 сек)
    if raidEndAt > 0 and now < raidEndAt then
        local rem = raidEndAt - now
        local milestones = {
            { t = 300, msg = "До конца вылазки осталось 5 минут!", err = false, snd = "buttons/blip1.wav" },
            { t = 120, msg = "ВНИМАНИЕ: осталось 2 минуты! Пора выдвигаться к эвакуации.", err = true, snd = "buttons/blip1.wav" },
            { t = 60,  msg = "ОСТАЛАСЬ 1 МИНУТА! Бегите к зелёной точке эвакуации!", err = true, snd = "buttons/button17.wav" },
            { t = 30,  msg = "30 СЕКУНД ДО КОНЦА ВЫЛАЗКИ!", err = true, snd = "buttons/button17.wav" },
            { t = 10,  msg = "10 СЕКУНД! Эвакуируйтесь немедленно!", err = true, snd = "buttons/button17.wav" },
        }
        for _, m in ipairs(milestones) do
            if rem <= m.t and not raidWarned[m.t] then
                raidWarned[m.t] = true
                for _, p in ipairs(player.GetAll()) do
                    if IsValid(p) and p:Alive() and not p._zdfExtracted then
                        E.Notify(p, m.msg, m.err and "err" or nil)
                        p:EmitSound(m.snd, 70, m.t <= 60 and 115 or 100, 0.85)
                    end
                end
            end
        end
    end

    -- Таймер вылазки (MIA если не успел!)
    if raidEndAt > 0 and now >= raidEndAt then
        for _, p in ipairs(player.GetAll()) do
            if p:Alive() and not p._zdfExtracted then
                p._zdfMIA = true
                E.Notify(p, "ВРЕМЯ ВЫШЛО! Вы пропали без вести.", "err")
                p:Kill()
            end
        end
        returnAllToBunker("Время вылазки истекло!")
        return
    end

    -- Проверка зон эвакуации
    local extracts = ents.FindByClass("ent_zdf_extract")
    local holdTime = math.max(2, E.CV.extractTime:GetFloat())
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and not p._zdfExtracted then
            local inZone = nil
            for _, ex in ipairs(extracts) do
                if IsValid(ex) and p:GetPos():DistToSqr(ex:GetPos()) <= 145 * 145 then
                    inZone = ex; break
                end
            end
            if inZone then
                local st = playerExtract[p]
                if not st or st.ent ~= inZone then
                    playerExtract[p] = { start = now, ent = inZone, lastTick = 0 }
                    E.Notify(p, "Удерживайте зону эвакуации " .. math.Round(holdTime) .. " сек...")
                    E.PlayUISound("extract_tick", p)
                    playerExtract[p].lastTick = now
                end
                local pSt = playerExtract[p]
                if now - (pSt.lastTick or 0) >= 1.0 then
                    pSt.lastTick = now
                    E.PlayUISound("extract_tick", p)
                end
                local prog = math.Clamp((now - pSt.start) / holdTime, 0, 1)
                p:SetNWFloat("ZDF_ExtProgress", prog)
                if prog >= 1 then
                    playerExtract[p] = nil
                    p:SetNWFloat("ZDF_ExtProgress", 0)
                    p._zdfExtracted = true
                    local prof = E.GetProfile(p)
                    local bonus = math.max(0, E.CV.extractBonus:GetInt())
                    local st = ensureRaidStats(p, prof)
                    local elapsed = math.max(0, math.floor(CurTime() - (st.startTime or CurTime())))
                    local isRunThrough = (elapsed < 75 and (st.kills or 0) == 0)
                    if isRunThrough then bonus = math.floor(bonus * 0.25) end
                    if prof then
                        prof.extracted = (prof.extracted or 0) + 1
                        prof.cash = (prof.cash or 0) + bonus
                    end
                    E.SaveProfile(p)
                    E.Notify(p, (isRunThrough and "ПРОБЕЖКА: хабар сохранён (+" or "ЭВАКУАЦИЯ УСПЕШНА! Хабар сохранён (+") .. E.FormatMoney(bonus) .. ").")
                    sendRaidResult(p, isRunThrough and "run_through" or "survived", {
                        bonus = bonus,
                        carriedVal = calcCarriedValue(prof),
                        returnIn = 15,
                        topItems = collectTopItems(collectCarriedItems(prof), 6),
                    })
                    p:StripWeapons()
                    p:Spectate(OBS_MODE_ROAMING)
                    checkRaidFinish()
                end
            else
                if playerExtract[p] then
                    playerExtract[p] = nil
                    p:SetNWFloat("ZDF_ExtProgress", 0)
                end
            end
        end
    end

    -- Фоновый спавн зомби
    local dens = E.CV.enemyDensity:GetFloat()
    if dens > 0 and now >= nextZombieSpawn then
        nextZombieSpawn = now + math.max(1.2, 4.5 / dens)
        local cap = math.min(34, math.floor(10 + 10 * dens))
        if countHostiles() < cap then
            spawnRaidZombie()
        end
    end
end)

-- Консольные команды и UI-управление админа
local function sendMaps(ply)
    local maps = E.GetAllowedMaps()
    net.Start("ZDF_Ext_Maps")
        net.WriteString(E.GetBunkerMap())
        net.WriteUInt(#maps, 12)
        for _, m in ipairs(maps) do net.WriteString(m) end
    net.Send(ply)
end

function E.OpenRaidMenu(ply)
    if not IsValid(ply) then return end
    sendMaps(ply)
    net.Start("ZDF_Ext_OpenRaidUI")
    net.Send(ply)
end

net.Receive("ZDF_Ext_AdminCmd", function(_, ply)
    if not IsValid(ply) then return end
    local cmd = net.ReadString()
    local val = net.ReadString()
    if cmd == "request_maps" then sendMaps(ply); return end
    if not E.IsAdmin(ply) then E.Notify(ply, "Нужны права администратора!", "err"); return end

    if cmd == "set_cvar" then
        local c = E.CV[val]
        local nv = net.ReadString()
        if c then
            RunConsoleCommand(c:GetName(), nv)
            if E.TM and E.TM.SyncTHConVars then timer.Simple(0.05, E.TM.SyncTHConVars) end
            if val == "sandboxBunker" then
                local on = (nv == "1") and E.IsBunkerMap()
                for _, p in ipairs(player.GetAll()) do
                    if IsValid(p) then
                        if on then p:GodEnable(); p._zdfBunkerGodSet = true
                        elseif p._zdfBunkerGodSet then p:GodDisable(); p._zdfBunkerGodSet = false end
                    end
                end
            end
            E.Notify(ply, "Сохранено: " .. c:GetName() .. " = " .. nv)
        end
    elseif cmd == "set_th_cvar" then
        local nv = net.ReadString()
        local cv = E.TM and E.TM.ALLOWED_TH_CVARS and E.TM.ALLOWED_TH_CVARS[val] and GetConVar(val)
        if cv then
            local clean = (nv == "1") and "1" or ((nv == "0") and "0" or (cv:GetBool() and "0" or "1"))
            RunConsoleCommand(val, clean)
            E.Notify(ply, "TarkovHealth: " .. val .. " = " .. clean)
        end
    elseif cmd == "th_heal_all" then
        if E.TM and E.TM.HealFullForBunker then
            for _, p in ipairs(player.GetAll()) do
                if IsValid(p) and p:Alive() then E.TM.HealFullForBunker(p) end
            end
            E.Notify(ply, "Все игроки полностью вылечены (440 HP, еда/вода 100%)!")
        end
    elseif cmd == "start_raid" then
        local target = E.NormalizeMapName(val)
        if target == "" or not file.Exists("maps/" .. target .. ".bsp", "GAME") then
            E.Notify(ply, "Карта не найдена: " .. tostring(val), "err"); return
        end
        for _, p in ipairs(player.GetAll()) do E.SaveProfile(p) end
        E.Notify(ply, "Запуск вылазки: " .. target .. "...")
        timer.Simple(1.2, function() game.ConsoleCommand("changelevel " .. target .. "\n") end)
    elseif cmd == "set_bunker_here" then
        local cur = E.NormalizeMapName(game.GetMap())
        if cur ~= "" then
            RunConsoleCommand("zdf_bunker_map", cur)
            SetGlobalBool("ZDF_InBunkerMap", true)
            E.Notify(ply, "Текущая карта назначена бункером: " .. cur .. " (перезагрузите карту)")
            timer.Simple(0.4, spawnSavedPoints)
        end
    elseif cmd == "return_bunker" then
        returnAllToBunker("Возврат в бункер...", true)
    elseif cmd == "add_extract" then
        local pts = E.LoadMapPoints("extracts")
        local pos = ply:GetPos()
        pts[#pts + 1] = { x = pos.x, y = pos.y, z = pos.z, name = val ~= "" and val or ("ВЫХОД " .. (#pts + 1)) }
        E.SaveMapPoints("extracts", pts)
        local ex = ents.Create("ent_zdf_extract")
        if IsValid(ex) then ex:SetPos(pos); ex:SetNWString("ZDF_ExtractName", pts[#pts].name); ex:Spawn(); ex:Activate() end
        E.Notify(ply, "Точка эвакуации добавлена и сохранена для карты!")
    elseif cmd == "clear_extracts" then
        E.SaveMapPoints("extracts", {})
        for _, e in ipairs(ents.FindByClass("ent_zdf_extract")) do e:Remove() end
        E.Notify(ply, "Все точки эвакуации карты удалены.")
    elseif cmd == "add_bunker" then
        local pos = ply:GetPos(); local yaw = ply:EyeAngles().y + 180
        E.SaveMapPoints("bunkers", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
        for _, e in ipairs(ents.FindByClass("ent_zdf_bunker_terminal")) do e:Remove() end
        local t = ents.Create("ent_zdf_bunker_terminal")
        if IsValid(t) then t:SetPos(pos + ply:GetForward() * 48); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
        E.Notify(ply, "Терминал бункера установлен и сохранён!")
    elseif cmd == "add_trader" then
        local pos = ply:GetPos(); local yaw = ply:EyeAngles().y + 180
        E.SaveMapPoints("traders", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
        for _, e in ipairs(ents.FindByClass("ent_zdf_trader")) do e:Remove() end
        local t = ents.Create("ent_zdf_trader")
        if IsValid(t) then t:SetPos(pos + ply:GetForward() * 64); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
        E.Notify(ply, "Торговец поставлен и сохранён!")
    elseif cmd == "wipe_all" then
        E.WipeAllProfiles()
        E.Notify(ply, "Все схроны и профили полностью сброшены!")
    end
end)

concommand.Add("zdf_raid_menu", function(p) E.OpenRaidMenu(p) end)
concommand.Add("zdf_extract_place", function(p, _, args)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local pts = E.LoadMapPoints("extracts")
    local pos = p:GetPos()
    local nm = table.concat(args or {}, " ")
    if nm == "" then nm = "ВЫХОД " .. (#pts + 1) end
    pts[#pts + 1] = { x = pos.x, y = pos.y, z = pos.z, name = nm }
    E.SaveMapPoints("extracts", pts)
    local ex = ents.Create("ent_zdf_extract")
    if IsValid(ex) then ex:SetPos(pos); ex:SetNWString("ZDF_ExtractName", nm); ex:Spawn(); ex:Activate() end
    E.Notify(p, "Точка эвакуации «" .. nm .. "» сохранена!")
end)
concommand.Add("zdf_bunker_terminal_place", function(p)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local pos = p:GetPos(); local yaw = p:EyeAngles().y + 180
    E.SaveMapPoints("bunkers", { { x = pos.x, y = pos.y, z = pos.z, yaw = yaw } })
    local t = ents.Create("ent_zdf_bunker_terminal")
    if IsValid(t) then t:SetPos(pos + p:GetForward() * 48); t:SetAngles(Angle(0, yaw, 0)); t:Spawn(); t:Activate() end
    E.Notify(p, "Терминал бункера сохранён!")
end)
concommand.Add("zdf_raid_wipe_stash", function(p)
    if IsValid(p) and not E.IsAdmin(p) then return end
    E.WipeAllProfiles()
    if IsValid(p) then E.Notify(p, "Все схроны сброшены!") else print("[ZDF-Extract] Все схроны сброшены.") end
end)

concommand.Add("zdf_test_raid_end", function(p, _, args)
    if not IsValid(p) or not E.IsAdmin(p) then return end
    local st = string.lower(args and args[1] or "survived")
    if st ~= "survived" and st ~= "kia" and st ~= "mia" and st ~= "run_through" then st = "survived" end
    local prof = E.GetProfile(p)
    local payload = {
        status         = st,
        map            = game.GetMap(),
        nick           = p:Nick(),
        duration       = (st == "run_through") and 42 or 518,
        kills          = (st == "run_through") and 0 or 14,
        headshots      = (st == "run_through") and 0 or 6,
        cashDelta      = (st == "survived") and 1650 or ((st == "run_through") and 125 or -250),
        bonus          = (st == "survived") and math.max(0, E.CV.extractBonus:GetInt()) or ((st == "run_through") and 125 or 0),
        carriedVal     = calcCarriedValue(prof),
        lostVal        = (st == "kia" or st == "mia") and 3850 or 0,
        deathMode      = E.GetDeathModeLabel and E.GetDeathModeLabel() or "",
        totalRaids     = prof and (prof.raids or 0) or 0,
        totalExtracted = prof and (prof.extracted or 0) or 0,
        totalKills     = prof and (prof.kills or 0) or 0,
        returnIn       = 0,
        topItems       = collectTopItems(collectCarriedItems(prof), 6),
        isAdmin        = true,
    }
    net.Start("ZDF_Ext_RaidResult")
        net.WriteString(util.TableToJSON(payload) or "{}")
    net.Send(p)
end)
