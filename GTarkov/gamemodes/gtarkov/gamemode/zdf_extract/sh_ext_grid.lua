ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
local G = {}
E.Grid = G

local uidSeq = 0
function G.NewUID()
    uidSeq = uidSeq + 1
    return string.format("i%d_%d", uidSeq, math.random(100, 999))
end

function G.NewGrid(w, h, layoutId, flags)
    local g = { w = math.max(0, math.floor(w or 0)), h = math.max(0, math.floor(h or 0)), items = {} }
    if isstring(layoutId) and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[layoutId] then
        g.layoutId = layoutId
        local lay = E.POCKET_LAYOUTS[layoutId]
        g.w = lay.cols
        g.h = lay.rows
    end
    if istable(flags) then
        if flags.isPouch then g.isPouch = true end
        if flags.allowAll then g.allowAll = true end
        if isstring(flags.caseId) and flags.caseId ~= "" then g.caseId = flags.caseId end
        if isstring(flags.kind) and flags.kind ~= "" then g.kind = flags.kind end
    end
    return g
end

local function copyAtts(src)
    if not istable(src) then return nil end
    if E.Atts and E.Atts.NormalizeAttMap then
        return E.Atts.NormalizeAttMap(src)
    end
    local out, any = {}, false
    for k, v in pairs(src) do
        if (isstring(k) and k ~= "") or isnumber(k) then
            local ks = tostring(k)
            if not string.StartWith(ks, "s_") then
                ks = "s_" .. string.gsub(ks, "%.", "_")
            end
            if v == false then
                out[ks] = false; any = true
            elseif isstring(v) and v ~= "" then
                out[ks] = v; any = true
            end
        end
    end
    return any and out or nil
end

local function copyGearMods(src)
    if not istable(src) then return nil end
    local out, any = {}, false
    for k, v in pairs(src) do
        if isstring(k) and isstring(v) and v ~= "" and E.GetDef and E.GetDef(v) then
            out[k] = v
            any = true
        end
    end
    return any and out or nil
end

function G.GridAllowsItem(grid, itemId)
    if not grid or not itemId then return false end
    if grid.allowAll then return true end
    local d = E.GetDef and E.GetDef(itemId) or nil
    if grid.isPouch and E.PouchAllows and not E.PouchAllows(itemId) then
        return false, "pouch_deny"
    end
    if grid.caseId and E.CaseAllows and not E.CaseAllows(grid.caseId, itemId) then
        return false, "case_deny"
    end
    if grid.kind == "rig" and d and (d.cat == "rig" or d.cat == "backpack" or d.cat == "pouch" or d.slot == "rig" or d.slot == "backpack" or d.slot == "pouch") then
        return false, "rig_deny"
    end
    return true
end

local function makeInnerSpecGrid(itemId)
    local sp = E.GetContainerSpec and E.GetContainerSpec(itemId) or nil
    if not sp then return nil end
    return G.NewGrid(sp.gridW, sp.gridH, sp.layoutId, {
        caseId = sp.caseId,
        isPouch = sp.isPouch,
        allowAll = sp.allowAll,
        kind = sp.kind,
    })
end

local function sanitizeInnerGrid(rawInner, containerId, usedUids, depth, ejectedOut)
    depth = tonumber(depth) or 1
    if depth > 4 then return nil end
    local sp = E.GetContainerSpec and E.GetContainerSpec(containerId) or nil
    if not sp then return nil end
    local g = makeInnerSpecGrid(containerId)
    if istable(rawInner) and istable(rawInner.items) then
        for _, r in ipairs(rawInner.items) do
            if istable(r) and isstring(r.id) then
                -- Безопасная миграция удалённого S I C C из старых сейвов (в самой игре предмета больше нет!)
                local rid = (r.id == "case_sicc") and "case_docs" or r.id
                local it = G.NewItem(rid, r.amt or 1, {
                    uid        = isstring(r.uid) and r.uid ~= "" and r.uid or G.NewUID(),
                    rot        = tobool(r.rot),
                    x          = math.max(1, math.floor(tonumber(r.x) or 1)),
                    y          = math.max(1, math.floor(tonumber(r.y) or 1)),
                    p          = math.max(1, math.floor(tonumber(r.p) or 1)),
                    dur        = math.Clamp(tonumber(r.dur) or 100, 0, 100),
                    medRes     = tonumber(r.medRes),
                    magAmmo    = r.magAmmo,
                    magCap     = tonumber(r.magCap),
                    magItemId  = isstring(r.magItemId) and r.magItemId or nil,
                    clipAmmo   = r.clipAmmo,
                    magRemoved = r.magRemoved and true or nil,
                    atts       = istable(r.atts) and r.atts or nil,
                    gearMods   = istable(r.gearMods) and r.gearMods or nil,
                    inner      = (depth < 4 and istable(r.inner)) and r.inner or nil,
                    _depth     = depth + 1,
                    _ejected   = ejectedOut,
                })
                if it then
                    if usedUids then
                        if usedUids[it.uid] then it.uid = G.NewUID() end
                        usedUids[it.uid] = true
                    end
                    if G.GridAllowsItem(g, it.id) then
                        local iw, ih = G.GetDims(it)
                        if G.CanPlace(g, it.x, it.y, iw, ih, nil, it.p or 1) then
                            g.items[#g.items + 1] = it
                        else
                            G.AddItem(g, it)
                        end
                    elseif ejectedOut then
                        -- Выкладываем неподходящий предмет (например, старую АИ-2 из кейса инъекторов) в схрон вместо удаления!
                        ejectedOut[#ejectedOut + 1] = it
                    end
                end
            end
        end
    end
    return g
end

function G.NewItem(id, amt, extra)
    local def = E.GetDef(id)
    if not def then return nil end
    local maxS = math.max(1, def.maxStack or 1)
    local it = {
        uid = (extra and extra.uid) or G.NewUID(),
        id  = id,
        amt = math.Clamp(math.floor(tonumber(amt) or 1), 1, maxS),
        rot = (extra and extra.rot) and true or false,
        x   = (extra and extra.x) or 1,
        y   = (extra and extra.y) or 1,
        p   = math.max(1, math.floor(tonumber(extra and extra.p) or 1)),
        dur = (extra and extra.dur) or 100,
    }
    if def.medMax and def.medMax > 1 then
        local mr = (extra and tonumber(extra.medRes)) or def.medMax
        it.medRes = math.Round(math.Clamp(mr, 0.1, def.medMax), 1)
    elseif extra and tonumber(extra.medRes) and tonumber(extra.medRes) > 0 then
        it.medRes = math.Round(tonumber(extra.medRes), 1)
    end
    if def.cat == "mag" then
        local cap = math.max(1, math.floor(tonumber(extra and extra.magCap) or def.magCap or 15))
        local ma = (extra and extra.magAmmo ~= nil) and tonumber(extra.magAmmo) or 0
        it.magCap = (extra and extra.magCap ~= nil and tonumber(extra.magCap) ~= (def.magCap or 15)) and cap or nil
        it.magAmmo = math.Clamp(math.floor(ma), 0, cap)
    elseif def.cat == "weapon" and not def.isGrenade and def.tierKey ~= "melee" and def.tierKey ~= "utility" then
        if extra and extra.clipAmmo ~= nil then
            local maxWithCh = math.max(def.clipSize or 250, tonumber(extra.magCap) or 250) + (def.isTube and 0 or 1)
            it.clipAmmo = math.Clamp(math.floor(tonumber(extra.clipAmmo) or 0), 0, maxWithCh)
        end
        if extra and extra.magCap ~= nil then
            it.magCap = math.Clamp(math.floor(tonumber(extra.magCap) or 0), 1, 250)
        end
        if extra and isstring(extra.magItemId) and extra.magItemId ~= "" then
            it.magItemId = extra.magItemId
        end
        if extra and extra.magRemoved then
            it.magRemoved = true
        end
        if extra and istable(extra.atts) then
            it.atts = copyAtts(extra.atts)
        end
    elseif E.IsOpenableContainer and E.IsOpenableContainer(id) then
        local dep = (extra and tonumber(extra._depth)) or 1
        if dep <= 4 then
            if extra and istable(extra.inner) then
                it.inner = sanitizeInnerGrid(extra.inner, id, nil, dep, extra._ejected)
            elseif E.IsCaseItem and E.IsCaseItem(id) then
                it.inner = makeInnerSpecGrid(id)
            end
        end
    end
    if extra and istable(extra.gearMods) and E.IsGearModdable and E.IsGearModdable(id) then
        local gm = copyGearMods(extra.gearMods)
        if gm then it.gearMods = gm end
    end
    return it
end

function G.GetDims(item, rotatedOverride)
    local def = E.GetDef(item.id)
    if not def then return 1, 1 end
    local rot = rotatedOverride
    if rot == nil then rot = item.rot end
    if rot then return def.h or 1, def.w or 1 end
    return def.w or 1, def.h or 1
end

local function pocketDimsOf(grid, pocketIdx)
    if not grid then return 0, 0, 1 end
    local lay = (isstring(grid.layoutId) and E.POCKET_LAYOUTS) and E.POCKET_LAYOUTS[grid.layoutId] or nil
    if lay and lay.pockets and #lay.pockets > 0 then
        local pIdx = math.floor(tonumber(pocketIdx) or 1)
        if pIdx < 1 or pIdx > #lay.pockets then return 0, 0, 0 end
        local pk = lay.pockets[pIdx]
        return pk[1], pk[2], pIdx
    end
    return math.floor(grid.w or 0), math.floor(grid.h or 0), 1
end

function G.CanPlace(grid, x, y, w, h, ignoreUid, pocketIdx)
    if not grid then return false end
    local pw, ph, pIdx = pocketDimsOf(grid, pocketIdx)
    if pw <= 0 or ph <= 0 then return false end
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    if x < 1 or y < 1 or x + w - 1 > pw or y + h - 1 > ph then return false end
    for _, other in ipairs(grid.items) do
        if other.uid ~= ignoreUid and ((not grid.layoutId) or (other.p or 1) == pIdx) then
            local ow, oh = G.GetDims(other)
            local ox, oy = other.x or 1, other.y or 1
            if x < ox + ow and x + w > ox and y < oy + oh and y + h > oy then
                return false
            end
        end
    end
    return true
end

function G.FindSpace(grid, item)
    if not grid or not item then return nil end
    local def = E.GetDef(item.id)
    if not def then return nil end
    local lay = (isstring(grid.layoutId) and E.POCKET_LAYOUTS) and E.POCKET_LAYOUTS[grid.layoutId] or nil
    local pCount = (lay and lay.pockets) and #lay.pockets or 1
    local orientations = (def.w == def.h) and { false } or { false, true }

    for pIdx = 1, pCount do
        local pw, ph = pocketDimsOf(grid, pIdx)
        for _, rot in ipairs(orientations) do
            local w, h = G.GetDims(item, rot)
            if w <= pw and h <= ph then
                for y = 1, ph - h + 1 do
                    for x = 1, pw - w + 1 do
                        if G.CanPlace(grid, x, y, w, h, nil, pIdx) then
                            return x, y, rot, pIdx
                        end
                    end
                end
            end
        end
    end
    return nil
end

function G.FindItem(grid, uid)
    if not grid or not grid.items then return nil, nil end
    for idx, it in ipairs(grid.items) do
        if it.uid == uid then return it, idx end
    end
    return nil, nil
end

function G.RemoveItem(grid, uid)
    local it, idx = G.FindItem(grid, uid)
    if it and idx then
        table.remove(grid.items, idx)
        return it
    end
    return nil
end

-- Проверяет, лежит ли uid внутри заданной сетки (защита от зацикливания рюкзака в самом себе)
function G.HasUidInside(grid, targetUid, _depth)
    if not grid or not istable(grid.items) or not isstring(targetUid) then return false end
    local dep = _depth or 0
    if dep > 6 then return false end
    for _, it in ipairs(grid.items) do
        if it.uid == targetUid then return true end
        if it.inner and G.HasUidInside(it.inner, targetUid, dep + 1) then return true end
    end
    return false
end

local function ensureItemInner(it)
    if not it or not E.GetContainerSpec then return nil end
    local sp = E.GetContainerSpec(it.id)
    if not sp then return nil end
    if not it.inner then
        it.inner = makeInnerSpecGrid(it.id)
    else
        it.inner.caseId = sp.caseId
        it.inner.isPouch = sp.isPouch and true or nil
        it.inner.allowAll = sp.allowAll and true or nil
        it.inner.kind = sp.kind
        if sp.layoutId and not it.inner.layoutId then
            it.inner.layoutId = sp.layoutId
        end
    end
    return it.inner
end

local function findContainerRec(grid, targetUid, rootName, depth)
    if not grid or not istable(grid.items) or depth > 5 then return nil, nil, nil, 0 end
    for _, it in ipairs(grid.items) do
        if it.uid == targetUid and E.IsOpenableContainer and E.IsOpenableContainer(it.id) then
            ensureItemInner(it)
            return it, rootName, grid, depth
        end
        if it.inner then
            local found, fn, fg, fd = findContainerRec(it.inner, targetUid, "case:" .. it.uid, depth + 1)
            if found then return found, fn, fg, fd end
        end
    end
    return nil, nil, nil, 0
end

-- Поиск кейса / не надетой разгрузки / рюкзака / подсумка по UID (рекурсивно, для "case:<uid>")
function G.FindCaseInProfile(prof, caseUid)
    if not prof or not isstring(caseUid) or caseUid == "" then return nil, nil, nil, 0 end
    local allowStash = (SERVER and ((E.IsBunkerMap and E.IsBunkerMap()) or prof._zdfInHub)) or (CLIENT and E.ClientState and E.ClientState.inBunker)
    local order = allowStash and { "pouch", "pockets", "rig", "backpack", "stash" } or { "pouch", "pockets", "rig", "backpack" }
    for _, gn in ipairs(order) do
        local g = prof[gn]
        if g and g.items then
            local it, fn, fg, fd = findContainerRec(g, caseUid, gn, 1)
            if it then return it, fn, fg, fd end
        end
    end
    return nil, nil, nil, 0
end

-- Рекурсивный поиск любого предмета по UID (включая вложенные сумки и экипировку)
function G.FindItemAnywhere(prof, fromName, uid)
    if not prof or not isstring(uid) then return nil, nil end
    if fromName == "equip" then
        return prof.equip and prof.equip[uid] or nil, nil
    end
    if isstring(fromName) and string.StartWith(fromName, "case:") then
        local c = G.FindCaseInProfile(prof, string.sub(fromName, 6))
        if c and c.inner then return G.FindItem(c.inner, uid), c.inner end
        return nil, nil
    end
    local g = prof[fromName]
    if g and g.items then return G.FindItem(g, uid), g end
    return nil, nil
end

-- Добавляет предмет в сетку: проверка правил подсумка/кейса, стак, затем поиск свободного кармана
function G.CountUsedCells(grid)
    if not grid or not istable(grid.items) then return 0 end
    local used = 0
    for _, it in ipairs(grid.items) do
        local w, h = G.GetDims(it)
        used = used + math.max(1, w) * math.max(1, h)
    end
    return used
end

function G.AddItem(grid, item)
    if not grid or not item then return false, "no_grid" end
    local def = E.GetDef(item.id)
    if not def then return false, "bad_item" end
    local okAllow, whyAllow = G.GridAllowsItem(grid, item.id)
    if not okAllow then return false, whyAllow end
    local maxS = math.max(1, def.maxStack or 1)
    if maxS > 1 then
        for _, other in ipairs(grid.items) do
            if other.id == item.id and other.amt < maxS then
                local add = math.min(maxS - other.amt, item.amt)
                other.amt = other.amt + add
                item.amt = item.amt - add
                if item.amt <= 0 then return true, "stacked" end
            end
        end
    end
    local x, y, rot, pIdx = G.FindSpace(grid, item)
    if not x then return false, "no_space" end
    item.x, item.y, item.rot, item.p = x, y, rot, pIdx or 1
    grid.items[#grid.items + 1] = item
    return true, "placed"
end

-- === Умная Tarkov-сортировка сетки (с поддержкой многосекционных карманов!) ===
local SORT_CAT_ORDER = {
    weapon     = 1,
    mag        = 2,
    ammo       = 3,
    attachment = 4,
    armor      = 5,
    rig        = 6,
    backpack   = 7,
    pouch      = 7.2,
    case       = 7.4,
    med        = 8,
    food       = 9,
    loot       = 10,
}

local function sortGroupOf(def)
    if not def then return 99 end
    if def.isGrenade or def.traderCat == "grenade" then return 8.5 end
    if def.cat == "weapon" and def.tierKey == "melee" then return 1.5 end
    if def.cat == "armor" and def.slot == "helmet" then return 4.8 end
    if def.cat == "ammo" and def.isSpeedloader then return 3.2 end
    return SORT_CAT_ORDER[def.cat or ""] or 20
end

local function packItemsInto(gridW, gridH, ordered, layoutId)
    local tmp = G.NewGrid(gridW, gridH, layoutId)
    local lay = (isstring(layoutId) and E.POCKET_LAYOUTS) and E.POCKET_LAYOUTS[layoutId] or nil
    local pCount = (lay and lay.pockets) and #lay.pockets or 1

    for _, src in ipairs(ordered) do
        local def = E.GetDef(src.id)
        local dw, dh = def and (def.w or 1) or 1, def and (def.h or 1) or 1
        local orients
        if dw == dh then
            orients = { false }
        elseif def and def.cat == "weapon" then
            orients = (dw >= dh) and { false, true } or { true, false }
        else
            orients = { false, true }
        end
        local px, py, prot, pp = nil, nil, false, 1
        for pIdx = 1, pCount do
            local pw, ph = pocketDimsOf(tmp, pIdx)
            for _, rot in ipairs(orients) do
                local w, h = G.GetDims(src, rot)
                if w <= pw and h <= ph then
                    for y = 1, ph - h + 1 do
                        for x = 1, pw - w + 1 do
                            if G.CanPlace(tmp, x, y, w, h, nil, pIdx) then
                                px, py, prot, pp = x, y, rot, pIdx
                                break
                            end
                        end
                        if px then break end
                    end
                end
                if px then break end
            end
            if px then break end
        end
        if not px then return nil end
        local placed = table.Copy(src)
        placed.x, placed.y, placed.rot, placed.p = px, py, prot, pp
        tmp.items[#tmp.items + 1] = placed
    end
    return tmp.items
end

function G.SortGrid(grid)
    if not grid or (grid.w or 0) <= 0 or (grid.h or 0) <= 0 or not istable(grid.items) then
        return false, 0
    end
    if #grid.items <= 1 then return true, 0 end

    -- 1. Объединяем одинаковые стакаемые предметы до maxStack
    local merged = {}
    local stackBuckets = {}
    local mergedCount = 0
    for _, orig in ipairs(grid.items) do
        local def = E.GetDef(orig.id)
        local maxS = def and math.max(1, math.floor(tonumber(def.maxStack) or 1)) or 1
        if maxS > 1 then
            local bucket = stackBuckets[orig.id]
            if not bucket then
                bucket = {}
                stackBuckets[orig.id] = bucket
            end
            local rem = math.max(1, math.floor(tonumber(orig.amt) or 1))
            for _, target in ipairs(bucket) do
                if rem <= 0 then break end
                local space = maxS - (target.amt or 1)
                if space > 0 then
                    local add = math.min(space, rem)
                    target.amt = (target.amt or 1) + add
                    rem = rem - add
                    mergedCount = mergedCount + 1
                end
            end
            if rem > 0 then
                local cp = table.Copy(orig)
                cp.amt = rem
                bucket[#bucket + 1] = cp
                merged[#merged + 1] = cp
            end
        else
            merged[#merged + 1] = table.Copy(orig)
        end
    end

    -- 2. Вариант A: строгий Tarkov-порядок категорий
    local byCategory = table.Copy(merged)
    table.sort(byCategory, function(a, b)
        local da, db = E.GetDef(a.id), E.GetDef(b.id)
        local ga, gb = sortGroupOf(da), sortGroupOf(db)
        if ga ~= gb then return ga < gb end
        if da and db and (da.cat == "mag" or da.cat == "ammo") then
            local ca = tostring(da.realCal or da.caliber or "")
            local cb = tostring(db.realCal or db.caliber or "")
            if ca ~= cb then return ca < cb end
        elseif da and db and da.cat == "attachment" then
            local ka = tostring(da.attKind or "")
            local kb = tostring(db.attKind or "")
            if ka ~= kb then return ka < kb end
        end
        local aa = da and ((da.w or 1) * (da.h or 1)) or 1
        local ab = db and ((db.w or 1) * (db.h or 1)) or 1
        if aa ~= ab then return aa > ab end
        local na = tostring(da and da.name or a.id)
        local nb = tostring(db and db.name or b.id)
        if na ~= nb then return na < nb end
        if (a.magAmmo or 0) ~= (b.magAmmo or 0) then return (a.magAmmo or 0) > (b.magAmmo or 0) end
        if (a.amt or 1) ~= (b.amt or 1) then return (a.amt or 1) > (b.amt or 1) end
        return tostring(a.uid or "") < tostring(b.uid or "")
    end)

    local packed = packItemsInto(grid.w, grid.h, byCategory, grid.layoutId)

    -- 3. Вариант B: FFD по площади (лучше упаковывает в многокарманные разгрузки!)
    if not packed then
        local byArea = table.Copy(merged)
        table.sort(byArea, function(a, b)
            local da, db = E.GetDef(a.id), E.GetDef(b.id)
            local aa = da and ((da.w or 1) * (da.h or 1)) or 1
            local ab = db and ((db.w or 1) * (db.h or 1)) or 1
            if aa ~= ab then return aa > ab end
            local maxa = da and math.max(da.w or 1, da.h or 1) or 1
            local maxb = db and math.max(db.w or 1, db.h or 1) or 1
            if maxa ~= maxb then return maxa > maxb end
            return tostring(da and da.name or a.id) < tostring(db and db.name or b.id)
        end)
        packed = packItemsInto(grid.w, grid.h, byArea, grid.layoutId)
    end

    if not packed then return false, 0 end
    grid.items = packed
    return true, mergedCount
end

function G.CalcGridWeight(grid)
    local total = 0
    if not grid or not grid.items then return 0 end
    for _, it in ipairs(grid.items) do
        total = total + E.GetUnitWeight(it)
        if it.inner then
            total = total + G.CalcGridWeight(it.inner)
        end
    end
    return total
end

function G.CalcProfileWeight(prof)
    if not prof then return 0 end
    local w = 0
    if prof.equip then
        for _, it in pairs(prof.equip) do
            if istable(it) then w = w + E.GetUnitWeight(it) end
        end
    end
    w = w + G.CalcGridWeight(prof.pockets)
    w = w + G.CalcGridWeight(prof.rig)
    w = w + G.CalcGridWeight(prof.backpack)
    w = w + G.CalcGridWeight(prof.pouch)
    return math.Round(w, 2)
end

function G.WeightInfo(weight, softOverride, maxOverride)
    local soft = math.max(5, tonumber(softOverride) or E.CV.weightSoft:GetFloat())
    local maxW = math.max(soft + 5, tonumber(maxOverride) or E.CV.weightMax:GetFloat())
    weight = math.max(0, tonumber(weight) or 0)
    local frac = weight / maxW
    if weight <= soft then
        return { zone = "ok", frac = frac, speed = 1.0, jump = 1.0, sprint = true, pickup = true, label = "НОРМА" }
    elseif frac <= 0.85 then
        return { zone = "warn", frac = frac, speed = 0.88, jump = 0.92, sprint = true, pickup = true, label = "ПЕРЕГРУЗ" }
    elseif frac <= 1.0 then
        return { zone = "heavy", frac = frac, speed = 0.72, jump = 0.78, sprint = true, pickup = true, label = "ТЯЖЁЛЫЙ" }
    else
        return { zone = "over", frac = frac, speed = 0.48, jump = 0.55, sprint = false, pickup = false, label = "КРИТ. ВЕС" }
    end
end

function G.ResizeGridKeep(oldGrid, newW, newH, layoutId, flags)
    local g = G.NewGrid(newW, newH, layoutId, flags)
    local overflow = {}
    if oldGrid and oldGrid.items then
        local sameLay = (oldGrid.layoutId or "") == (g.layoutId or "")
        for _, it in ipairs(oldGrid.items) do
            local w, h = G.GetDims(it)
            local pIdx = math.max(1, math.floor(tonumber(it.p) or 1))
            if sameLay and G.CanPlace(g, it.x or 1, it.y or 1, w, h, nil, pIdx) then
                it.p = pIdx
                g.items[#g.items + 1] = it
            else
                local x, y, rot, np = G.FindSpace(g, it)
                if x then
                    it.x, it.y, it.rot, it.p = x, y, rot, np or 1
                    g.items[#g.items + 1] = it
                else
                    overflow[#overflow + 1] = it
                end
            end
        end
    end
    return g, overflow
end

function G.GetContainer(prof, name)
    if not prof or not isstring(name) then return nil end
    if name == "pockets" then return prof.pockets end
    if name == "rig" then return prof.equip and prof.equip.rig and prof.rig or nil end
    if name == "backpack" then return prof.equip and prof.equip.backpack and prof.backpack or nil end
    if name == "pouch" then return prof.equip and prof.equip.pouch and prof.pouch or nil end
    if name == "stash" then return prof.stash end
    if string.StartWith(name, "case:") then
        local caseIt = G.FindCaseInProfile(prof, string.sub(name, 6))
        return caseIt and caseIt.inner or nil
    end
    return nil
end

function G.SyncContainerSizes(prof)
    local pw = math.Clamp(E.CV.bunkerPockets:GetInt(), 2, 6)
    local sw = math.Clamp(E.CV.stashW:GetInt(), 6, 18)
    local sh = math.Clamp(E.CV.stashH:GetInt(), 8, 120)
    local pLay = (pw == 4 and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS.pockets) and "pockets" or nil
    local ov1, ov2, ov3, ov4
    prof.pockets, ov1 = G.ResizeGridKeep(prof.pockets, pw, 1, pLay)
    prof.stash = G.ResizeGridKeep(prof.stash, sw, sh, nil)

    local rigIt = prof.equip and prof.equip.rig or nil
    local rigDef = rigIt and E.GetDef(rigIt.id) or nil
    if rigDef and rigDef.gridW then
        local rLay = (E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[rigIt.id]) and rigIt.id or nil
        prof.rig, ov2 = G.ResizeGridKeep(prof.rig, rigDef.gridW, rigDef.gridH, rLay)
    else
        prof.rig = G.NewGrid(0, 0)
    end

    local bpIt = prof.equip and prof.equip.backpack or nil
    local bpDef = bpIt and E.GetDef(bpIt.id) or nil
    if bpDef and bpDef.gridW then
        local bLay = (E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[bpIt.id]) and bpIt.id or nil
        prof.backpack, ov3 = G.ResizeGridKeep(prof.backpack, bpDef.gridW, bpDef.gridH, bLay)
    else
        prof.backpack = G.NewGrid(0, 0)
    end

    local pouchIt = prof.equip and prof.equip.pouch or nil
    local pouchDef = pouchIt and E.GetDef(pouchIt.id) or nil
    if pouchDef and pouchDef.gridW then
        prof.pouch, ov4 = G.ResizeGridKeep(prof.pouch, pouchDef.gridW, pouchDef.gridH, nil, { isPouch = true, allowAll = pouchDef.allowAll and true or nil })
    else
        prof.pouch = G.NewGrid(0, 0, nil, { isPouch = true })
    end

    -- Защита от потери вещей при миграции старого сохранения в многосекционные карманы!
    for _, ovList in ipairs({ ov1, ov2, ov3, ov4 }) do
        if ovList and #ovList > 0 then
            for _, lostIt in ipairs(ovList) do
                if not G.AddItem(prof.stash, lostIt) then
                    if not G.AddItem(prof.backpack, lostIt) then
                        G.AddItem(prof.pockets, lostIt)
                    end
                end
            end
        end
    end
end

local function getStarterPistolId()
    if weapons and weapons.GetStored and weapons.GetStored("weapon_css_glock") then
        return "wep:weapon_css_glock"
    end
    return "wep:weapon_pistol"
end

function G.MakeStarterProfile(cash)
    local pistolId = getStarterPistolId()
    local pistolCls = E.WeaponClassOf(pistolId) or "weapon_pistol"
    local pistolDef = E.GetDef(pistolId)
    local pistolClip = (pistolDef and pistolDef.clipSize) or 20
    local starterMagId = E.MakeMagItemId(pistolCls)
    local pw = math.Clamp(E.CV.bunkerPockets:GetInt(), 2, 6)
    local pLay = (pw == 4 and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS.pockets) and "pockets" or nil

    local prof = {
        cash = math.max(0, math.floor(tonumber(cash) or E.CV.startCash:GetInt())),
        hunger = 100,
        water = 100,
        stamina = 100,
        raids = 0,
        extracted = 0,
        kills = 0,
        xp = 0,
        level = 1,
        traderRep = {},
        quests = {},
        equip = {
            pistol   = G.NewItem(pistolId, 1, { clipAmmo = pistolClip }),
            melee    = G.NewItem("wep:weapon_crowbar", 1),
            rig      = G.NewItem("rig_scout", 1),
            backpack = G.NewItem("bp_school", 1),
            pouch    = G.NewItem("pouch_alpha", 1),
        },
        pockets  = G.NewGrid(pw, 1, pLay),
        rig      = G.NewGrid(4, 2, "rig_scout"),
        backpack = G.NewGrid(3, 3),
        pouch    = G.NewGrid(2, 2, nil, { isPouch = true }),
        stash    = G.NewGrid(math.Clamp(E.CV.stashW:GetInt(), 6, 18), math.Clamp(E.CV.stashH:GetInt(), 8, 120)),
        ammo     = {},
    }
    -- Кейс для инъекторов БОЛЬШЕ НЕ ВЫДАЁТСЯ на старте: это Tier-3 контейнер, ему
    -- нечего делать в руках новичка с 6000$. По умолчанию выключено, включается
    -- конваром zdf_starter_injcase 1 (для тестов/старых сохранений).
    if E.CV.starterInjCase and E.CV.starterInjCase:GetBool() then
        local injCase = G.NewItem("case_injector", 1)
        if injCase and injCase.inner then
            G.AddItem(injCase.inner, G.NewItem("med_morphine", 1))
            G.AddItem(prof.pouch, injCase)
        end
    end
    G.AddItem(prof.pouch,    G.NewItem("med_analgin", 1))

    G.AddItem(prof.pockets,  G.NewItem("med_bandage", 2))
    G.AddItem(prof.rig,      G.NewItem(starterMagId, 1, { magAmmo = pistolClip }))
    G.AddItem(prof.rig,      G.NewItem(starterMagId, 1, { magAmmo = pistolClip }))
    G.AddItem(prof.rig,      G.NewItem("ammo_9x19", 45))
    G.AddItem(prof.rig,      G.NewItem("med_ai2", 1))
    G.AddItem(prof.backpack, G.NewItem("food_energy", 1))
    G.AddItem(prof.backpack, G.NewItem("food_bread", 1))
    G.AddItem(prof.backpack, G.NewItem("food_cracker", 2))
    G.AddItem(prof.backpack, G.NewItem("food_water", 2))
    G.AddItem(prof.stash,    G.NewItem("med_orange", 2))
    G.AddItem(prof.stash,    G.NewItem("med_ifak", 1))
    G.AddItem(prof.stash,    G.NewItem("med_hercules", 1))
    G.AddItem(prof.stash,    G.NewItem("ammo_9x19", 90))
    G.AddItem(prof.stash,    G.NewItem(starterMagId, 1, { magAmmo = 0 }))
    G.AddItem(prof.stash,    G.NewItem("food_tushonka", 2))
    G.AddItem(prof.stash,    G.NewItem("food_sausage", 1))
    G.AddItem(prof.stash,    G.NewItem("food_irp", 1))
    G.AddItem(prof.stash,    G.NewItem("food_juice", 2))
    G.AddItem(prof.stash,    G.NewItem("loot_pda", 1))
    return prof
end

local function sanitizeItem(raw, inGrid, usedUids, ejectedOut)
    if not istable(raw) or not isstring(raw.id) then return nil end
    local id = raw.id
    if id == "wep:weapon_zdf_pistol" then id = getStarterPistolId() end
    -- Безопасная миграция удалённого S I C C из старых сейвов (предмет полностью удалён из игры)
    if id == "case_sicc" then id = "case_docs" end
    local def = E.GetDef(id)
    if not def then return nil end
    local it = G.NewItem(id, raw.amt or 1, {
        uid        = isstring(raw.uid) and raw.uid ~= "" and raw.uid or G.NewUID(),
        rot        = inGrid and tobool(raw.rot) or false,
        x          = math.max(1, math.floor(tonumber(raw.x) or 1)),
        y          = math.max(1, math.floor(tonumber(raw.y) or 1)),
        p          = math.max(1, math.floor(tonumber(raw.p) or 1)),
        dur        = math.Clamp(tonumber(raw.dur) or 100, 0, 100),
        medRes     = tonumber(raw.medRes),
        magAmmo    = raw.magAmmo,
        magCap     = tonumber(raw.magCap),
        magItemId  = isstring(raw.magItemId) and raw.magItemId or nil,
        clipAmmo   = raw.clipAmmo,
        magRemoved = raw.magRemoved and true or nil,
        atts       = istable(raw.atts) and raw.atts or nil,
        gearMods   = istable(raw.gearMods) and raw.gearMods or nil,
        inner      = istable(raw.inner) and raw.inner or nil,
        _ejected   = ejectedOut,
    })
    if it and usedUids and it.inner and istable(it.inner.items) then
        local function markUids(g)
            if not g or not istable(g.items) then return end
            for _, sub in ipairs(g.items) do
                if usedUids[sub.uid] then sub.uid = G.NewUID() end
                usedUids[sub.uid] = true
                if sub.inner then markUids(sub.inner) end
            end
        end
        markUids(it.inner)
    end
    return it
end

local function sanitizeGrid(raw, w, h, usedUids, layoutId, flags, ejectedOut)
    local g = G.NewGrid(w, h, layoutId, flags)
    local overflow = {}
    if istable(raw) and istable(raw.items) then
        for _, r in ipairs(raw.items) do
            local it = sanitizeItem(r, true, usedUids, ejectedOut)
            if it then
                if usedUids[it.uid] then it.uid = G.NewUID() end
                usedUids[it.uid] = true
                local iw, ih = G.GetDims(it)
                local okAllow = G.GridAllowsItem(g, it.id)
                if okAllow and G.CanPlace(g, it.x, it.y, iw, ih, nil, it.p or 1) then
                    g.items[#g.items + 1] = it
                elseif okAllow and G.AddItem(g, it) then
                    -- migrated cleanly into pocket layout
                else
                    overflow[#overflow + 1] = it
                end
            end
        end
    end
    return g, overflow
end

function G.SanitizeProfile(raw)
    if not istable(raw) then return G.MakeStarterProfile() end
    local usedUids = {}
    local qXp, qLvl, qRep, qTbl = 0, 1, {}, {}
    if E.Quests and E.Quests.SanitizeData then qXp, qLvl, qRep, qTbl = E.Quests.SanitizeData(raw) end
    local prof = {
        cash      = math.max(0, math.floor(tonumber(raw.cash) or E.CV.startCash:GetInt())),
        hunger    = math.Clamp(tonumber(raw.hunger) or 100, 0, 100),
        water     = math.Clamp(tonumber(raw.water) or 100, 0, 100),
        stamina   = 100,
        raids     = math.max(0, math.floor(tonumber(raw.raids) or 0)),
        extracted = math.max(0, math.floor(tonumber(raw.extracted) or 0)),
        kills     = math.max(0, math.floor(tonumber(raw.kills) or 0)),
        xp        = qXp,
        level     = qLvl,
        traderRep = qRep,
        quests    = qTbl,
        equip     = {},
        ammo      = {},
    }
    if istable(raw.equip) then
        for _, slotInfo in ipairs(E.EQUIP_SLOTS) do
            local r = raw.equip[slotInfo.id]
            if r then
                local it = sanitizeItem(r, false, usedUids)
                if it then
                    local d = E.GetDef(it.id)
                    if d and d.slot == slotInfo.accepts then
                        if usedUids[it.uid] then it.uid = G.NewUID() end
                        usedUids[it.uid] = true
                        prof.equip[slotInfo.id] = it
                    end
                end
            end
        end
    end
    -- Автовыдача стартового подсумка «Альфа» для старых сохранений (без потери вещей!)
    if not prof.equip.pouch then
        prof.equip.pouch = G.NewItem("pouch_alpha", 1)
    end
    if istable(raw.ammo) then
        for k, v in pairs(raw.ammo) do
            if isstring(k) and isnumber(v) and v > 0 then
                prof.ammo[k] = math.Clamp(math.floor(v), 0, 999)
            end
        end
    end
    -- Ручные бинды быстрого доступа [5–8] (строковые ключи "1".."4" -> uid предмета из карманов/разгрузки)
    prof.hotbar = {}
    if istable(raw.hotbar) then
        for i = 1, 4 do
            local key = tostring(i)
            local u = raw.hotbar[key]
            if not isstring(u) or u == "" then u = raw.hotbar[i] end
            if isstring(u) and u ~= "" then
                prof.hotbar[key] = u
            end
        end
    end
    -- Сохраняем точное состояние HP, конечностей, штрафов cap, переломов и таймеров эффектов (не сбрасывать в 440/440 при перезаходе!)
    if tonumber(raw.hp) then prof.hp = math.max(1, math.floor(tonumber(raw.hp))) end
    if tonumber(raw.maxHp) then prof.maxHp = math.max(1, math.floor(tonumber(raw.maxHp))) end
    if istable(raw.thState) and istable(raw.thState.hp) then
        local parts = { "head", "thorax", "stomach", "rarm", "larm", "rleg", "lleg" }
        local thSnap = {
            hp = {}, max = {}, cap = {}, cond = {},
            pkLeft = math.max(0, tonumber(raw.thState.pkLeft) or 0),
            concLeft = math.max(0, tonumber(raw.thState.concLeft) or 0),
            poisonLeft = math.max(0, tonumber(raw.thState.poisonLeft) or 0),
            toxin = (raw.thState.toxin == true) or nil,
        }
        for _, partName in ipairs(parts) do
            if tonumber(raw.thState.hp[partName]) ~= nil then
                thSnap.hp[partName] = math.max(0, tonumber(raw.thState.hp[partName]) or 0)
            end
            if istable(raw.thState.max) and tonumber(raw.thState.max[partName]) then
                thSnap.max[partName] = math.max(1, tonumber(raw.thState.max[partName]))
            end
            if istable(raw.thState.cap) and tonumber(raw.thState.cap[partName]) then
                thSnap.cap[partName] = math.Clamp(tonumber(raw.thState.cap[partName]), 0.1, 1)
            end
            if istable(raw.thState.cond) and tonumber(raw.thState.cond[partName]) ~= nil then
                thSnap.cond[partName] = math.max(0, math.floor(tonumber(raw.thState.cond[partName]) or 0))
            end
        end
        if next(thSnap.hp) ~= nil then
            prof.thState = thSnap
        end
    end
    local pw = math.Clamp(E.CV.bunkerPockets:GetInt(), 2, 6)
    local sw = math.Clamp(E.CV.stashW:GetInt(), 6, 18)
    local sh = math.Clamp(E.CV.stashH:GetInt(), 8, 120)
    local pLay = (pw == 4 and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS.pockets) and "pockets" or nil

    local rigIt = prof.equip.rig
    local rigDef = rigIt and E.GetDef(rigIt.id) or nil
    local rLay = (rigIt and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[rigIt.id]) and rigIt.id or nil

    local bpIt = prof.equip.backpack
    local bpDef = bpIt and E.GetDef(bpIt.id) or nil
    local bLay = (bpIt and E.POCKET_LAYOUTS and E.POCKET_LAYOUTS[bpIt.id]) and bpIt.id or nil

    local pouchIt = prof.equip.pouch
    local pouchDef = pouchIt and E.GetDef(pouchIt.id) or nil

    local ejected = {}
    local ov1, ov2, ov3, ov4, ov5
    prof.stash, ov5    = sanitizeGrid(raw.stash, sw, sh, usedUids, nil, nil, ejected)
    prof.pockets, ov1  = sanitizeGrid(raw.pockets, pw, 1, usedUids, pLay, nil, ejected)
    if rigDef then
        prof.rig, ov2 = sanitizeGrid(raw.rig, rigDef.gridW, rigDef.gridH, usedUids, rLay, nil, ejected)
    else
        prof.rig = G.NewGrid(0, 0)
    end
    if bpDef then
        prof.backpack, ov3 = sanitizeGrid(raw.backpack, bpDef.gridW, bpDef.gridH, usedUids, bLay, nil, ejected)
    else
        prof.backpack = G.NewGrid(0, 0)
    end
    if pouchDef then
        prof.pouch, ov4 = sanitizeGrid(raw.pouch, pouchDef.gridW, pouchDef.gridH, usedUids, nil, { isPouch = true, allowAll = pouchDef.allowAll and true or nil }, ejected)
    else
        prof.pouch = G.NewGrid(0, 0, nil, { isPouch = true })
    end
    for _, ovList in ipairs({ ov1, ov2, ov3, ov4, ov5, ejected }) do
        for _, lostIt in ipairs(ovList or {}) do
            if not G.AddItem(prof.stash, lostIt) then
                if not G.AddItem(prof.backpack, lostIt) then
                    G.AddItem(prof.pockets, lostIt)
                end
            end
        end
    end
    return prof
end
