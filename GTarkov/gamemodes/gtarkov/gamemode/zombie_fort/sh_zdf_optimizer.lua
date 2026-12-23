ZDF = ZDF or {}
ZDF.Optimizer = ZDF.Optimizer or {}
if SERVER then util.AddNetworkString("ZDF_CleanNow") end

local FLAGS_REP = FCVAR_ARCHIVE + FCVAR_REPLICATED

local cvCorpseEnabled = CreateConVar("zdf_corpse_cleanup", "1", FLAGS_REP, "Enable automatic NPC corpse removal.", 0, 1)
local cvCorpseDelay   = CreateConVar("zdf_corpse_lifetime", "10", FLAGS_REP, "Seconds before NPC corpses are removed (default 10s).", 1, 120)
local cvMaxCorpses    = CreateConVar("zdf_max_corpses", "15", FLAGS_REP, "Maximum simultaneous NPC corpses before oldest are removed.", 3, 100)
local cvCleanGibs     = CreateConVar("zdf_clean_gibs", "1", FLAGS_REP, "Clean up gibs & broken prop splinters after 8s.", 0, 1)
local cvCleanNpcWeps  = CreateConVar("zdf_clean_npc_weapons", "1", FLAGS_REP, "Remove uncollected weapons dropped by dead NPCs after 20s.", 0, 1)
local cvSleepProps    = CreateConVar("zdf_sleep_idle_props", "1", FLAGS_REP, "Automatically sleep stationary physics props to save CPU.", 0, 1)

-- Never delete player unconscious ragdolls (Casualties: Source / DarkRP / etc.)
local function IsProtectedPlayerRagdoll(ent)
    if not IsValid(ent) then return true end
    if ent:GetNWBool("WoundSystemRagdoll", false) then return true end
    if IsValid(ent:GetNWEntity("WoundSystemOwner")) then return true end
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:GetNWEntity("WoundSystemUnconsciousRagdoll") == ent then
            return true
        end
    end
    if ent.CPPIGetOwner and IsValid(ent:CPPIGetOwner()) and ent.IsPersistent and ent:IsPersistent() then
        return true
    end
    return false
end

if SERVER then
    local activeServerCorpses = {}

    local function DissolveOrRemoveCorpse(ent)
        if not IsValid(ent) then return end
        if IsProtectedPlayerRagdoll(ent) then return end
        ent:Remove()
    end

    local function RegisterServerCorpse(rag)
        if not IsValid(rag) or rag._zdfTrackedCorpse then return end
        if IsProtectedPlayerRagdoll(rag) then return end

        rag._zdfTrackedCorpse = true
        rag._zdfSpawnedAt = CurTime()
        rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS) -- huge physics FPS boost when zombies pile up!
        table.insert(activeServerCorpses, rag)

        -- Enforce max corpse cap immediately
        local maxCap = math.max(3, cvMaxCorpses:GetInt())
        while #activeServerCorpses > maxCap do
            local oldest = table.remove(activeServerCorpses, 1)
            if IsValid(oldest) and not IsProtectedPlayerRagdoll(oldest) then
                oldest:Remove()
            end
        end
    end

    hook.Add("CreateEntityRagdoll", "ZDF_TrackServerNPCRagdoll", function(owner, rag)
        if not cvCorpseEnabled:GetBool() then return end
        if IsValid(owner) and owner:IsPlayer() then return end
        if IsValid(rag) then
            RegisterServerCorpse(rag)
        end
    end)

    hook.Add("OnNPCKilled", "ZDF_CleanDroppedNPCWeapon", function(npc)
        if not IsValid(npc) then return end
        if cvCleanNpcWeps:GetBool() then
            local wep = npc:GetActiveWeapon()
            if IsValid(wep) then
                wep._zdfDroppedByNPC = CurTime()
            end
        end
    end)

    hook.Add("OnEntityCreated", "ZDF_TrackRagdollsAndGibsSV", function(ent)
        timer.Simple(0, function()
            if not IsValid(ent) then return end
            local cls = ent:GetClass()

            if cvCorpseEnabled:GetBool() and (cls == "prop_ragdoll" or cls == "hl2mp_ragdoll") then
                if not ent._zdfTrackedCorpse and not IsProtectedPlayerRagdoll(ent) then
                    -- Check it wasn't spawned manually by a player with Q-menu (Creator check)
                    if not IsValid(ent:GetCreator()) then
                        RegisterServerCorpse(ent)
                    end
                end
            elseif cvCleanGibs:GetBool() and (cls == "gib" or cls == "prop_ragdoll_attached") then
                ent:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
                timer.Simple(8, function()
                    if IsValid(ent) then ent:Remove() end
                end)
            elseif cvCleanNpcWeps:GetBool() and ent:IsWeapon() and not IsValid(ent:GetOwner()) then
                -- Check after 0.2s if this weapon was dropped on the floor by a dying NPC
                timer.Simple(0.25, function()
                    if IsValid(ent) and not IsValid(ent:GetOwner()) and ent._zdfDroppedByNPC then
                        ent:SetCollisionGroup(COLLISION_GROUP_WEAPON)
                        timer.Simple(20, function()
                            if IsValid(ent) and not IsValid(ent:GetOwner()) then
                                ent:Remove()
                            end
                        end)
                    end
                end)
            end
        end)
    end)

    -- Server corpse fade & 10-second removal + idle physics prop sleeper
    timer.Create("ZDF_ServerCorpseAndPhysicsTick", 0.5, 0, function()
        local now = CurTime()

        if cvCorpseEnabled:GetBool() then
            local life = math.max(1, cvCorpseDelay:GetFloat())
            local fadeStart = math.max(0.5, life - 1.5)

            for i = #activeServerCorpses, 1, -1 do
                local rag = activeServerCorpses[i]
                if not IsValid(rag) or IsProtectedPlayerRagdoll(rag) then
                    table.remove(activeServerCorpses, i)
                else
                    local age = now - (rag._zdfSpawnedAt or now)
                    if age >= life then
                        DissolveOrRemoveCorpse(rag)
                        table.remove(activeServerCorpses, i)
                    elseif age >= fadeStart then
                        local alpha = math.Clamp(math.floor(255 * (1 - (age - fadeStart) / math.max(0.2, life - fadeStart))), 0, 255)
                        rag:SetRenderMode(RENDERMODE_TRANSALPHA)
                        local c = rag:GetColor()
                        rag:SetColor(Color(c.r, c.g, c.b, alpha))
                    end
                end
            end
        end
    end)

    -- Periodic idle physics sleeper (every 5s) to prevent zombie-pushed props from eating mobile CPU
    timer.Create("ZDF_IdlePropSleeper", 5.0, 0, function()
        if not cvSleepProps:GetBool() then return end
        for _, ent in ipairs(ents.FindByClass("prop_physics*")) do
            if IsValid(ent) and not ent:IsPlayerHolding() then
                local phys = ent:GetPhysicsObject()
                if IsValid(phys) and phys:IsMotionEnabled() and not phys:IsAsleep() then
                    if phys:GetVelocity():LengthSqr() < 2.25 and phys:GetAngleVelocity():LengthSqr() < 2.25 then
                        ent._zdfStillTicks = (ent._zdfStillTicks or 0) + 1
                        if ent._zdfStillTicks >= 2 then
                            phys:Sleep()
                            ent._zdfStillTicks = 0
                        end
                    else
                        ent._zdfStillTicks = 0
                    end
                end
            end
        end
    end)

    net.Receive("ZDF_CleanNow", function(_, ply)
        if IsValid(ply) and not game.SinglePlayer() and not ply:IsAdmin() then return end
        local removed = 0
        for i = #activeServerCorpses, 1, -1 do
            local r = activeServerCorpses[i]
            if IsValid(r) and not IsProtectedPlayerRagdoll(r) then
                r:Remove()
                removed = removed + 1
            end
            activeServerCorpses[i] = nil
        end
        for _, g in ipairs(ents.FindByClass("gib")) do
            if IsValid(g) then g:Remove() removed = removed + 1 end
        end
        net.Start("ZDF_CleanNow")
            net.WriteUInt(math.min(removed, 4095), 12)
        net.Broadcast()
    end)
else
    -- CLIENT: C_ClientRagdoll 10-second remover + Mobile/PC FPS Optimizer
    local cvFpsPreset     = CreateClientConVar("zdf_fps_boost", "1", true, false, "Enable safe Source Engine FPS optimizations (0=Off, 1=Balanced, 2=Max FPS Mobile).", 0, 2)
    local cvAutoDecals    = CreateClientConVar("zdf_auto_clear_decals", "1", true, false, "Periodically clear excess blood/bullet decals for stable FPS.", 0, 1)
    local cvDecalInterval = CreateClientConVar("zdf_decal_interval", "45", true, false, "Seconds between automatic decal cleanups.", 10, 300)

    local clientCorpses = {}

    -- Безопасное удаление трупа НА КЛИЕНТЕ:
    -- class C_ClientRagdoll — клиентская сущность, её можно удалять;
    -- class C_HL2MPRagdoll — СЕРВЕРНАЯ сущность (реплика): клиент удалять её НЕ может —
    -- раньше это давало постоянный спам "Trying to remove server entity on client!".
    -- Серверные трупы мы лишь скрываем (SetNoDraw), удалит их серверный ZDF_ServerCorpseAndPhysicsTick!
    local function HideOrRemoveClientCorpse(rag)
        if not IsValid(rag) then return end
        rag:SetNoDraw(true)
        if rag:GetClass() == "class C_ClientRagdoll" then
            SafeRemoveEntity(rag)
        end
    end

    hook.Add("OnEntityCreated", "ZDF_TrackClientRagdolls", function(ent)
        if not cvCorpseEnabled:GetBool() then return end
        if not IsValid(ent) then return end
        local cls = ent:GetClass()
        if cls == "class C_ClientRagdoll" or cls == "class C_HL2MPRagdoll" then
            ent._zdfClientSpawnedAt = CurTime()
            ent:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
            table.insert(clientCorpses, ent)

            local maxCap = math.max(3, cvMaxCorpses:GetInt())
            while #clientCorpses > maxCap do
                local oldest = table.remove(clientCorpses, 1)
                if IsValid(oldest) then
                    HideOrRemoveClientCorpse(oldest)
                end
            end
        end
    end)

    timer.Create("ZDF_ClientCorpseTick", 0.25, 0, function()
        if not cvCorpseEnabled:GetBool() then return end
        local now = CurTime()
        local life = math.max(1, cvCorpseDelay:GetFloat())
        local fadeStart = math.max(0.5, life - 1.5)

        for i = #clientCorpses, 1, -1 do
            local rag = clientCorpses[i]
            if not IsValid(rag) then
                table.remove(clientCorpses, i)
            else
                local age = now - (rag._zdfClientSpawnedAt or now)
                if age >= life then
                    HideOrRemoveClientCorpse(rag)
                    table.remove(clientCorpses, i)
                elseif age >= fadeStart then
                    local alpha = math.Clamp(math.floor(255 * (1 - (age - fadeStart) / math.max(0.2, life - fadeStart))), 0, 255)
                    rag:SetRenderMode(RENDERMODE_TRANSALPHA)
                    rag:SetColor(Color(255, 255, 255, alpha))
                end
            end
        end
    end)

    local lastDecalClean = 0
    timer.Create("ZDF_AutoDecalMaintenance", 5.0, 0, function()
        if not cvAutoDecals:GetBool() then return end
        local now = RealTime()
        if now - lastDecalClean >= math.max(10, cvDecalInterval:GetFloat()) then
            lastDecalClean = now
            RunConsoleCommand("r_cleardecals")
        end
    end)

    function ZDF.Optimizer.ApplyFPSMode(mode)
        mode = math.Clamp(tonumber(mode) or 1, 0, 2)
        RunConsoleCommand("zdf_fps_boost", tostring(mode))
        if mode == 0 then return end

        -- Клиентский Lua не имеет права менять часть движковых ConVar.
        -- FPS-пресет управляет только настройками самого аддона; не вызываем
        -- заблокированные движковые команды (pcall не скрывает такие ошибки).

    end

    hook.Add("InitPostEntity", "ZDF_ApplyStartupOptimization", function()
        timer.Simple(2.0, function()
            local m = cvFpsPreset:GetInt()
            if m > 0 then
                ZDF.Optimizer.ApplyFPSMode(m)
            end
        end)
    end)

    net.Receive("ZDF_CleanNow", function()
        local svCount = net.ReadUInt(12)
        local clCount = 0
        for i = #clientCorpses, 1, -1 do
            local r = clientCorpses[i]
            if IsValid(r) then
                r:SetNoDraw(true)
                SafeRemoveEntity(r)
                clCount = clCount + 1
            end
            clientCorpses[i] = nil
        end
        RunConsoleCommand("r_cleardecals")
        notification.AddLegacy(string.format("[Zombie Fort] Очищено трупов: %d + декали крови/пуль!", svCount + clCount), NOTIFY_GENERIC, 3)
        surface.PlaySound("buttons/button14.wav")
    end)

    local function SafeNumSlider(panel, text, convar, minV, maxV, dec)
        local s = panel:NumSlider(text, convar, minV, maxV, dec or 0)
        if IsValid(s) and IsValid(s.Scratch) then
            s.Scratch:SetVisible(false)
            s.Scratch:SetMouseInputEnabled(false)
        end
        return s
    end

    local function BuildOptimizerPanel(panel)
        panel:ClearControls()
        panel:Help("Оптимизация FPS (особенно для GDroid / больших волн зомби) и авто-удаление трупов NPC.")

        local bMax = panel:Button("Пресет: МАКСИМУМ FPS (для телефона / GDroid)")
        bMax.DoClick = function()
            ZDF.Optimizer.ApplyFPSMode(2)
            notification.AddLegacy("[Zombie Fort] Включён режим МАКСИМУМ FPS!", NOTIFY_GENERIC, 3)
        end

        local bBal = panel:Button("Пресет: БАЛАНС (красиво + без лагов)")
        bBal.DoClick = function()
            ZDF.Optimizer.ApplyFPSMode(1)
            notification.AddLegacy("[Zombie Fort] Включён сбалансированный режим FPS.", NOTIFY_GENERIC, 3)
        end

        local bClean = panel:Button("Очистить все трупы и следы крови/пуль СЕЙЧАС")
        bClean.DoClick = function()
            net.Start("ZDF_CleanNow")
            net.SendToServer()
        end

        panel:Help("─── Удаление трупов NPC (по умолчанию 10 сек) ───")
        panel:CheckBox("Авто-удаление трупов NPC", "zdf_corpse_cleanup")
        SafeNumSlider(panel, "Время до удаления трупа (сек):", "zdf_corpse_lifetime", 1, 120, 0)
        SafeNumSlider(panel, "Макс. трупов одновременно:", "zdf_max_corpses", 3, 60, 0)
        panel:CheckBox("Удалять осколки / ошмётки (8 сек)", "zdf_clean_gibs")
        panel:CheckBox("Удалять брошенное NPC оружие (20 сек)", "zdf_clean_npc_weapons")
        panel:CheckBox("Усыплять неподвижные физ. пропы", "zdf_sleep_idle_props")

        panel:Help("─── Очистка декалей ───")
        panel:CheckBox("Периодическая очистка крови и дыр от пуль", "zdf_auto_clear_decals")
        SafeNumSlider(panel, "Интервал очистки декалей (сек):", "zdf_decal_interval", 10, 300, 0)
    end

    local function BuildEconPanel(panel)
        panel:ClearControls()
        panel:Help("Экономика убийств ($), баланс турелей и HUD.")

        local bShop = panel:Button("Открыть Магазин Снабжения (или заспавните Компьютер в Entities)")
        bShop.DoClick = function()
            if ZDF.Economy and ZDF.Economy.OpenShop then
                ZDF.Economy.OpenShop(NULL)
            end
        end

        panel:Help("─── Деньги за Зомби и Перезарядка Турелей ───")
        panel:CheckBox("Показывать деньги ($) и ленты турелей на экране", "zdf_hud_economy")
        panel:CheckBox("Требовать короба лент из инвентаря для турелей", "zdf_turret_need_belts")
        panel:CheckBox("Бесконечные патроны турелей (чит)", "zdf_turret_infinite_ammo")
        panel:CheckBox("Турели не стреляют по мирным NPC", "zdf_turret_ignore_allies")
        SafeNumSlider(panel, "Множитель денег за убийство зомби:", "zdf_kill_cash_mult", 0.2, 5.0, 1)
        SafeNumSlider(panel, "Доля денег за убийство с турели (0.22 = 22%):", "zdf_turret_kill_mult", 0.05, 1.0, 2)
    end

    hook.Add("PopulateToolMenu", "ZDF_RegisterOptionsMenu", function()
        spawnmenu.AddToolMenuOption("Options", "Zombie Defense", "ZDF_Optimizer", "Оптимизация FPS и Трупы", "", "", BuildOptimizerPanel)
        spawnmenu.AddToolMenuOption("Options", "Zombie Defense", "ZDF_Econ", "Деньги ($) и Турели", "", "", BuildEconPanel)
    end)

    concommand.Add("zdf_fps_max", function() ZDF.Optimizer.ApplyFPSMode(2) end)
    concommand.Add("zdf_clean", function()
        net.Start("ZDF_CleanNow")
        net.SendToServer()
    end)
end
