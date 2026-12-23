-- ============================================================================
-- ZDF — СМЕНА МОДЕЛИ ОРУЖИЯ (сервер): меняет вид/мировую модель ТЕКУЩЕГО
-- оружия на другую модель из GMod/модов и запоминает выбор по классу.
--   zdf_wmodel          — перебрать модели по кругу (удобно повесить на кнопку!)
--   zdf_wmodel_set <путь> — поставить конкретную модель
--   zdf_wmodel_reset    — вернуть родную модель оружия
-- КНОПКА: bind F6 zdf_wmodel      (в консоли клиента, один раз)
-- Выбор сохраняется в data/zdf_wmodels.txt и применяется после респавна.
-- ============================================================================
if not SERVER then return end

local PRESETS = {
    "models/weapons/v_pistol.mdl",
    "models/weapons/v_357.mdl",
    "models/weapons/v_smg1.mdl",
    "models/weapons/v_irifle.mdl",
    "models/weapons/v_shotgun.mdl",
    "models/weapons/v_crossbow.mdl",
    "models/weapons/v_ar2.mdl",
    "models/weapons/v_frag.mdl",
}

local saved = {}
local fPath = "zdf_wmodels.txt"
if file.Exists(fPath, "DATA") then
    saved = util.JSONToTable(file.Read(fPath, "DATA") or "") or {}
end

local function Persist()
    file.Write(fPath, util.TableToJSON(saved, true))
end

local function Apply(ply, wep, vm)
    if not IsValid(wep) then return end
    wep.ViewModel = vm
    -- мировую модель подбираем по паре v_ -> w_ (если файл есть)
    local wm = string.gsub(vm, "/v_", "/w_")
    if file.Exists(wm, "GAME") then wep.WorldModel = wm end
    ply:ChatPrint("[Модель оружия] " .. (wep.PrintName or wep:GetClass()) .. " -> " .. vm)
end

local function CycleIndex(cls, list)
    local cur = saved[cls]
    for i, m in ipairs(list) do
        if m == cur then return (i % #list) + 1 end
    end
    return 1
end

local function HeldWeapon(p)
    if not IsValid(p) or not p:IsPlayer() then return nil end
    local w = p:GetActiveWeapon()
    if IsValid(w) then return w end
    return nil
end

concommand.Add("zdf_wmodel", function(p)
    local wep = HeldWeapon(p)
    if not wep then return end
    local cls = wep:GetClass()
    local list = {}
    -- сначала родная модель оружия (для перебора от неё), затем пресеты
    local own = wep.ViewModel or ""
    if own ~= "" then list[#list + 1] = own end
    for _, m in ipairs(PRESETS) do
        if m ~= own and file.Exists(m, "GAME") then list[#list + 1] = m end
    end
    if #list == 0 then return end
    local vm = list[CycleIndex(cls, list)]
    if vm == own then saved[cls] = nil else saved[cls] = vm end
    Persist()
    Apply(p, wep, vm)
end, nil, "Перебрать модель текущего оружия по кругу (повесь на кнопку: bind F6 zdf_wmodel)")

concommand.Add("zdf_wmodel_set", function(p, _, args)
    local wep = HeldWeapon(p)
    if not wep or not args or not args[1] then return end
    local vm = string.Trim(table.concat(args, " "))
    if not file.Exists(vm, "GAME") then
        p:ChatPrint("[Модель оружия] Файл не найден: " .. vm)
        return
    end
    local cls = wep:GetClass()
    saved[cls] = vm
    Persist()
    Apply(p, wep, vm)
end, nil, "zdf_wmodel_set <путь к v_*.mdl> — поставить модель текущему оружию")

concommand.Add("zdf_wmodel_reset", function(p)
    local wep = HeldWeapon(p)
    if not wep then return end
    local cls = wep:GetClass()
    saved[cls] = nil
    Persist()
    local sw = weapons.GetStored(cls)
    if sw then
        wep.ViewModel = sw.ViewModel
        wep.WorldModel = sw.WorldModel
    end
    p:ChatPrint("[Модель оружия] Родная модель возвращена.")
end)

-- Восстановление/применение после респавна и выдачи оружия
hook.Add("PostPlayerSpawn", "ZDF_WModelReapply", function(p)
    if not IsValid(p) then return end
    timer.Simple(0.6, function()
        if not IsValid(p) then return end
        for _, wep in ipairs(p:GetWeapons()) do
            local cls = wep:GetClass()
            if saved[cls] and file.Exists(saved[cls], "GAME") then
                Apply(p, wep, saved[cls])
            end
        end
    end)
end)

print("[ZDF] sv_zdf_wmodel.lua загружен: zdf_wmodel — смена модели оружия (bind F6 zdf_wmodel)")
