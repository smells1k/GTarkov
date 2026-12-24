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

local function isQMenuAllowed()
    local E = ZDF and ZDF.Extract
    if E and E.CanOpenSpawnMenu then
        return E.CanOpenSpawnMenu(LocalPlayer()) == true
    end
    return false
end

local function forceCloseQMenu()
    if ispanel(g_SpawnMenu) and IsValid(g_SpawnMenu) then
        if g_SpawnMenu:IsVisible() then
            g_SpawnMenu:SetVisible(false)
        end
        if g_SpawnMenu.Close then
            g_SpawnMenu:Close()
        end
    end
end

function GM:SpawnMenuEnabled()
    return isQMenuAllowed()
end

function GM:SpawnMenuOpen()
    if isQMenuAllowed() then return true end
    forceCloseQMenu()
    return false
end

function GM:OnSpawnMenuOpen()
    if isQMenuAllowed() then
        if self.BaseClass and self.BaseClass.OnSpawnMenuOpen then
            return self.BaseClass.OnSpawnMenuOpen(self)
        end
        return true
    end
    forceCloseQMenu()
    RunConsoleCommand("-menu")
    return false
end

function GM:OnSpawnMenuClose()
    if isQMenuAllowed() then
        if self.BaseClass and self.BaseClass.OnSpawnMenuClose then
            return self.BaseClass.OnSpawnMenuClose(self)
        end
        return
    end
    forceCloseQMenu()
end

-- Жёстко блокируем Q-меню (Sandbox SpawnMenu) для всех, включая админа и singleplayer,
-- если не получено явное разрешение через E.CanOpenSpawnMenu.
hook.Add("SpawnMenuEnabled", "ZDF_Ext_DisableQMenuEnabled", function()
    if not isQMenuAllowed() then
        return false
    end
end)

hook.Add("SpawnMenuOpen", "ZDF_Ext_DisableQMenu", function()
    if not isQMenuAllowed() then
        forceCloseQMenu()
        return false
    end
end)

hook.Add("OnSpawnMenuOpen", "ZDF_Ext_DisableOnSpawnMenuOpen", function()
    if not isQMenuAllowed() then
        forceCloseQMenu()
        RunConsoleCommand("-menu")
        return false
    end
end)

hook.Add("PlayerBindPress", "ZDF_Ext_DisableQMenuBind", function(_, bind, pressed)
    if not pressed then return end
    local b = string.Trim(string.lower(tostring(bind or "")))
    if b == "+menu" and not isQMenuAllowed() then
        forceCloseQMenu()
        RunConsoleCommand("-menu")
        return true
    end
end)

hook.Add("InitPostEntity", "ZDF_Ext_HideQMenu", function()
    timer.Simple(0, function()
        if not isQMenuAllowed() then
            forceCloseQMenu()
        end
    end)
end)

hook.Add("Think", "ZDF_Ext_GuardQMenu", function()
    if not isQMenuAllowed() and ispanel(g_SpawnMenu) and IsValid(g_SpawnMenu) and g_SpawnMenu:IsVisible() then
        forceCloseQMenu()
        RunConsoleCommand("-menu")
    end
end)
