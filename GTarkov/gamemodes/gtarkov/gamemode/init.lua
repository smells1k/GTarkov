AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

function GM:PlayerLoadout(ply)
    -- Вся экипировка выдаётся строго из слотов Tarkov-инвентаря (sv_ext_inventory.lua)
    ply:StripWeapons()
    local E = ZDF and ZDF.Extract
    if E and E.IsMenuHubEnabled and E.IsMenuHubEnabled() and ply._zdfInHub ~= false then
        return true
    end
    if E and E.SyncWeapons then
        E.SyncWeapons(ply)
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
    -- [F2] — быстрое открытие инвентаря / схрона (напрямую через net, без хрупкого ConCommand)
    if not IsValid(ply) then return end
    net.Start("ZDF_Ext_OpenInv")
        net.WriteBool(false)
    net.Send(ply)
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
    local E = ZDF and ZDF.Extract
    if E then
        if E.IsPlayerInHub and E.IsPlayerInHub(ply) then return false end
        if E.IsSafeHub and E.IsSafeHub(ply) and E.CV.sandboxBunker:GetBool() then return false end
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
