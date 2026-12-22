AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

function GM:PlayerLoadout(ply)
    -- Вся экипировка выдаётся строго из слотов Tarkov-инвентаря (sv_ext_inventory.lua)
    ply:StripWeapons()
    if ZDF and ZDF.Extract and ZDF.Extract.SyncWeapons then
        ZDF.Extract.SyncWeapons(ply)
    end
    return true
end

function GM:ShowSpare2(ply)
    -- [F4] — Терминал вылазок и настройки админа
    if ZDF and ZDF.Extract and ZDF.Extract.OpenRaidMenu then
        ZDF.Extract.OpenRaidMenu(ply)
    end
end

function GM:ShowTeam(ply)
    -- [F2] — быстрое открытие инвентаря / схрона
    ply:ConCommand("zdf_inventory")
end

function GM:CanPlayerSuicide(ply)
    return true
end

function GM:PlayerNoClip(ply, desired)
    if desired and ZDF and ZDF.Extract and ZDF.Extract.IsAdmin then
        return ZDF.Extract.IsAdmin(ply)
    end
    return true
end

function GM:PlayerShouldTakeDamage(ply, attacker)
    if ZDF and ZDF.Extract and ZDF.Extract.IsBunkerMap() and ZDF.Extract.CV.sandboxBunker:GetBool() then
        return false
    end
    return true
end

function GM:PlayerSpawnProp(ply, mdl)
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(ply) or false
end

function GM:PlayerSpawnSWEP(ply)
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(ply) or false
end

function GM:PlayerGiveSWEP(ply)
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(ply) or false
end

function GM:PlayerSpawnSENT(ply)
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(ply) or false
end

function GM:PlayerSpawnVehicle(ply)
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(ply) or false
end
