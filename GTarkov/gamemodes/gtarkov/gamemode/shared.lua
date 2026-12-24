DeriveGamemode("sandbox")

GM.Name    = "GTarkov"
GM.Author  = "GTarkov"
GM.Email   = ""
GM.Website = ""

-- Весь код GTarkov грузится СТРОГО внутри этого игрового режима,
-- чтобы не перекрывать Sandbox, TTT, DarkRP и любые другие режимы!
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}

local function loadShared(path)
    if SERVER then AddCSLuaFile(path) end
    include(path)
end
local function loadServer(path)
    if SERVER then include(path) end
end
local function loadClient(path)
    if SERVER then AddCSLuaFile(path) else include(path) end
end

-- Оставленные утилиты базового аддона (цены, оптимизатор, модели, спавны, wmodel)
loadShared("zombie_fort/sh_zdf_buymenu_pricing.lua")
loadShared("zombie_fort/sh_zdf_optimizer.lua")
loadServer("zombie_fort/sv_zdf_playermodel.lua")
loadServer("zombie_fort/sv_zdf_spawns_and_fly.lua")
loadServer("zombie_fort/sv_zdf_wmodel.lua")

-- Ядро GTarkov (строгий порядок зависимостей)
loadShared("zdf_extract/sh_ext_config.lua")
loadShared("zdf_extract/sh_ext_eft_ui.lua")
loadShared("zdf_extract/sh_ext_tarkov_med.lua")
loadShared("zdf_extract/sh_ext_spt_data.lua")
loadShared("zdf_extract/sh_ext_items.lua")
loadShared("zdf_extract/sh_ext_atts.lua")
loadShared("zdf_extract/sh_ext_mag_models.lua")
loadShared("zdf_extract/sh_ext_mags.lua")
loadShared("zdf_extract/sh_ext_grid.lua")
loadShared("zdf_extract/sh_ext_quests.lua")

loadServer("zdf_extract/sv_ext_storage.lua")
loadServer("zdf_extract/sv_ext_atts.lua")
loadServer("zdf_extract/sv_ext_inventory.lua")
loadServer("zdf_extract/sv_ext_mags.lua")
loadServer("zdf_extract/sv_ext_trader.lua")
loadServer("zdf_extract/sv_ext_raid.lua")
loadServer("zdf_extract/sv_ext_quests.lua")
loadServer("zdf_extract/sv_ext_sharktonic.lua")

loadClient("zdf_extract/cl_ext_custom_meshes.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_ammo2.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_ammo3.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_scrap.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_ammo_packs.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_rounds.lua")
loadClient("zdf_extract/cl_ext_custom_meshes_loot_all.lua")
loadClient("zdf_extract/cl_ext_hud.lua")
loadClient("zdf_extract/cl_ext_atts.lua")
loadClient("zdf_extract/cl_ext_inventory.lua")
loadClient("zdf_extract/cl_ext_inspect.lua")
loadClient("zdf_extract/cl_ext_quests.lua")
loadClient("zdf_extract/cl_ext_eft_screen.lua")
loadClient("zdf_extract/cl_ext_raid_ui.lua")
loadClient("zdf_extract/cl_ext_menu_hub.lua")
loadClient("zdf_extract/cl_ext_sharktonic.lua")

function GM:IsBunker()
    return ZDF and ZDF.Extract and ZDF.Extract.IsBunkerMap and ZDF.Extract.IsBunkerMap() or false
end

print("[GTarkov] BUILD 2026-12-24-GTARKOV-HUB-V5.6.4 загружен (zdf_menu_hub=" .. tostring(ZDF.Extract.CV and ZDF.Extract.CV.menuHub and ZDF.Extract.CV.menuHub:GetString() or "?") .. ").")
