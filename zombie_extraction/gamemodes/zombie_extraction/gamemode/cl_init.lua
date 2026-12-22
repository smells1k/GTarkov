include("shared.lua")

function GM:ScoreboardShow()
    -- [Tab] открывает тактический инвентарь / схрон вместо таблицы Sandbox
    if ZDF and ZDF.Extract and ZDF.Extract.OpenInventory then
        ZDF.Extract.OpenInventory()
    end
    return true
end

function GM:ScoreboardHide()
    return true
end

function GM:SpawnMenuEnabled()
    return true
end

function GM:SpawnMenuOpen()
    return ZDF and ZDF.Extract and ZDF.Extract.IsAdmin(LocalPlayer()) or false
end
