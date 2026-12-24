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
    return false
end

function GM:SpawnMenuOpen()
    return false
end

function GM:OnSpawnMenuOpen()
    if IsValid(g_SpawnMenu) then
        g_SpawnMenu:Close()
    end
    return false
end

function GM:OnSpawnMenuClose()
    if IsValid(g_SpawnMenu) then
        g_SpawnMenu:Close()
    end
end

-- Жёстко блокируем Q-меню (Sandbox SpawnMenu) для всех, включая админа и singleplayer,
-- даже если сторонний аддон перехватит GM:SpawnMenuOpen или вызовет +menu напрямую.
hook.Add("SpawnMenuOpen", "ZDF_Ext_DisableQMenu", function()
    if IsValid(g_SpawnMenu) then
        g_SpawnMenu:Close()
    end
    return false
end)

hook.Add("PlayerBindPress", "ZDF_Ext_DisableQMenuBind", function(_, bind, pressed)
    if not pressed then return end
    local b = string.Trim(string.lower(tostring(bind or "")))
    if b == "+menu" then
        if IsValid(g_SpawnMenu) then
            g_SpawnMenu:Close()
        end
        return true
    end
end)

hook.Add("InitPostEntity", "ZDF_Ext_HideQMenu", function()
    timer.Simple(0, function()
        if IsValid(g_SpawnMenu) then
            g_SpawnMenu:SetVisible(false)
            g_SpawnMenu:Close()
        end
    end)
end)
