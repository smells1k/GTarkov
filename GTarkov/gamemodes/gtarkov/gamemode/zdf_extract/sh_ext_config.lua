ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract

local FLAGS = FCVAR_ARCHIVE + FCVAR_REPLICATED + FCVAR_NOTIFY
local FLAGS_R = FCVAR_ARCHIVE + FCVAR_REPLICATED

E.CV = {
    -- Режим потерь при смерти в вылазке: всегда хардкор EFT (теряется всё, кроме защищённого подсумка и схрона)
    deathMode      = CreateConVar("zdf_raid_death_mode",     "2",     FLAGS,   "Зафиксировано: 2=хардкор (теряется всё кроме подсумка)", 2, 2),
    keepMoney      = CreateConVar("zdf_raid_keep_money",     "1",     FLAGS_R, "1=сохранять деньги при смерти даже в хардкоре, 0=терять", 0, 1),
    raidTimer      = CreateConVar("zdf_raid_timer",          "900",   FLAGS_R, "Таймер вылазки в секундах (0=без лимита)", 0, 3600),
    extractTime    = CreateConVar("zdf_raid_extract_time",   "7",     FLAGS_R, "Время удержания зоны эвакуации (сек)", 2, 30),
    autoExtracts   = CreateConVar("zdf_raid_auto_extracts",  "1",     FLAGS_R, "Автоматически создавать точки эвакуации, если их нет на карте", 0, 1),
    lootMult       = CreateConVar("zdf_raid_loot_mult",      "1.4",   FLAGS_R, "Множитель количества и редкости лута в вылазках", 0.3, 3.0),
    enemyDensity   = CreateConVar("zdf_raid_enemy_density",  "1.0",   FLAGS_R, "Плотность автоспавна зомби в вылазке (0=только ZNS)", 0, 3.0),
    enemyHP        = CreateConVar("zdf_raid_enemy_hp",       "1.0",   FLAGS_R, "Множитель здоровья зомби в вылазке", 0.5, 4.0),
    specialZombies = CreateConVar("zdf_raid_special_zombies","1",     FLAGS_R, "1=необычные зомби (броненосец, гончая, кислотник, банши, уголёк), 0=только обычные", 0, 1),
    weightSoft     = CreateConVar("zdf_weight_soft",         "25",    FLAGS_R, "Порог лёгкого перегруза (кг)", 10, 120),
    weightMax      = CreateConVar("zdf_weight_max",          "45",    FLAGS_R, "Максимальный переносимый вес (кг)", 20, 200),
    coopKeys       = CreateConVar("zdf_coop_keys",            "0",     FLAGS_R, "Хоткеи лобби: F7 готов / F8 вылазка (по умолчанию мышью)", 0, 1),
    starterInjCase = CreateConVar("zdf_starter_injcase",     "0",     FLAGS_R, "Выдавать новичку кейс для инъекторов в подсумок (1 = выдавать)", 0, 1),
    startCash      = CreateConVar("zdf_start_cash",          "6000",  FLAGS_R, "Стартовые деньги $ для нового игрока", 0, 50000),
    killReward     = CreateConVar("zdf_raid_kill_reward",    "6",     FLAGS_R, "Деньги за убийство обычного зомби в вылазке", 0, 500),
    extractBonus   = CreateConVar("zdf_raid_extract_bonus",  "100",   FLAGS_R, "Бонус $ за успешную эвакуацию", 0, 5000),
    hungerEnabled  = CreateConVar("zdf_hunger_enabled",      "1",     FLAGS_R, "1=расход сытости и воды, 0=выкл", 0, 1),
    bunkerMap      = CreateConVar("zdf_bunker_map",          "gm_construct", FLAGS, "Имя карты-бункера (без .bsp). На ней безопасный схрон, торговец и запуск вылазок."),
    raidMaps       = CreateConVar("zdf_raid_maps",           "",      FLAGS_R, "Список карт вылазки через запятую (пусто = авто-поиск всех карт кроме бункера)"),
    buySellRatio   = CreateConVar("zdf_trader_sell_ratio",   "0.30",  FLAGS_R, "Доля цены при продаже предметов торговцу", 0.2, 0.95),
    -- служебный маркер: однократная миграция цен на уже существующих серверах (HUB-V5.9.9)
    eco599         = CreateConVar("zdf_eco_599",             "0",     FCVAR_ARCHIVE, "Служебный маркер миграции экономики HUB-V5.9.9"),
    cvDebug        = CreateConVar("zdf_debug",               "0",     FLAGS_R, "1 = подробные логи GTarkov в консоль (по умолчанию тихо)", 0, 1),
    coopLobby      = CreateConVar("zdf_coop_lobby",          "1",     FCVAR_ARCHIVE, "1 = кооп-лобби в бункере (F7 готов, F8 старт группы)", 0, 1),
    coopSharedStash = CreateConVar("zdf_coop_shared_stash",  "1",     FCVAR_ARCHIVE, "1 = ОБЩИЙ схрон на всех игроков", 0, 1),
    coopStashMigrated = CreateConVar("zdf_coop_stash_migrated", "0",  FCVAR_ARCHIVE, "Служебный маркер переноса личных схронов в общий", 0, 1),
    coopSharedSearch = CreateConVar("zdf_coop_shared_search", "1",  FCVAR_ARCHIVE, "1 = обыск контейнера общий для всех (кто обыскал - видят все)", 0, 1),
    coopHealMate   = CreateConVar("zdf_coop_heal_mate",      "1",   FCVAR_ARCHIVE, "1 = можно лечить товарища по H (медикаменты из своих карманов)", 0, 1),
    coopHealRange  = CreateConVar("zdf_coop_heal_range",     "160", FCVAR_ARCHIVE, "Дистанция медпомощи товарищу", 60, 400),
    traderAmmoFee  = CreateConVar("zdf_ammo_price",          "75",    FLAGS_R, "Базовая цена пачки патронов у торговца", 10, 1000),
    dropOnDeath    = CreateConVar("zdf_raid_drop_bag",       "1",     FLAGS_R, "1=сбрасывать рюкзак с потерянным лутом при смерти в рейде", 0, 1),
    autoReturn     = CreateConVar("zdf_raid_auto_return",    "1",     FLAGS_R, "1=автоматически менять карту на бункер после эвакуации/гибели отряда", 0, 1),
    menuHub        = CreateConVar("zdf_menu_hub",            "1",     FLAGS_R, "1=любая карта сразу открывается как меню Мини-Тарков (без перезагрузки между меню и рейдом)", 0, 1),
    sandboxBunker  = CreateConVar("zdf_bunker_godmode",      "1",     FLAGS_R, "1=бессмертие и отсутствие урона/голода на карте-бункере", 0, 1),
    bunkerPockets  = CreateConVar("zdf_pockets_w",           "4",     FLAGS_R, "Ширина карманов (высота всегда 1)", 2, 6),
    stashW         = CreateConVar("zdf_stash_w_v3",          "12",    FLAGS_R, "Ширина схрона в бункере", 6, 18),
    stashH         = CreateConVar("zdf_stash_h_v3",          "80",    FLAGS_R, "Высота схрона в бункере", 8, 120),
}

E.DEATH_LABELS = {
    [0] = "Без потерь (аркада)",
    [1] = "Мягкий (теряется только рюкзак)",
    [2] = "Хардкор Таркова (теряется всё из рейда)",
}

E.EQUIP_SLOTS = {
    { id = "primary1",  name = "НА РЕМНЕ",      accepts = "primary",   sil = "rifle"     },
    { id = "primary2",  name = "ЗА СПИНОЙ",     accepts = "primary",   sil = "rifle"     },
    { id = "pistol",    name = "КОБУРА",        accepts = "pistol",    sil = "holster"   },
    { id = "melee",     name = "НОЖНЫ",         accepts = "melee",     sil = "scabbard"  },
    { id = "helmet",    name = "ГОЛОВА",        accepts = "helmet",    sil = "headwear"  },
    { id = "facecover", name = "ЛИЦО",          accepts = "facecover", sil = "facecover" },
    { id = "headset",   name = "НАУШНИКИ",      accepts = "headset",   sil = "earpiece"  },
    { id = "eyewear",   name = "ОЧКИ",          accepts = "eyewear",   sil = "eyewear"   },
    { id = "armband",   name = "ПОВЯЗКА",       accepts = "armband",   sil = "armband"   },
    { id = "nvg",       name = "ПНВ / ТЕПЛОВ.", accepts = "nvg",       sil = "eyewear"   },
    { id = "armor",     name = "БРОНЕЖИЛЕТ",    accepts = "armor",     sil = "bodyarmor" },
    { id = "rig",       name = "РАЗГРУЗКА",     accepts = "rig",       sil = "rig"       },
    { id = "backpack",  name = "РЮКЗАК",        accepts = "backpack",  sil = "backpack"  },
    { id = "pouch",     name = "ПОДСУМОК",      accepts = "pouch",     sil = "pouch"     },
}

E.SLOT_BY_ID = {}
for _, s in ipairs(E.EQUIP_SLOTS) do E.SLOT_BY_ID[s.id] = s end

function E.NormalizeMapName(m)
    m = string.lower(string.Trim(tostring(m or "")))
    m = string.gsub(m, "%.bsp$", "")
    if not string.match(m, "^[%w_%-]+$") then return "" end
    return m
end

function E.GetBunkerMap()
    local m = E.NormalizeMapName(E.CV.bunkerMap:GetString())
    if m ~= "" and m ~= "0" and m ~= "1" and m ~= "true" and m ~= "false" then
        if not (file and file.Exists) or file.Exists("maps/" .. m .. ".bsp", "GAME") then
            return m
        end
    end
    return "gm_construct"
end

cvars.AddChangeCallback("zdf_bunker_map", function()
    if SERVER then
        SetGlobalBool("ZDF_InBunkerMap", E.IsBunkerMap())
    end
end, "ZDF_Ext_BunkerChanged")

function E.IsBunkerMap()
    local cur = E.NormalizeMapName(game.GetMap())
    local b = E.GetBunkerMap()
    return cur ~= "" and cur == b
end

function E.IsMenuHubEnabled()
    return E.CV and E.CV.menuHub and E.CV.menuHub:GetBool() or false
end

function E.IsPlayerInHub(ply)
    return IsValid(ply) and ply:GetNWBool("ZDF_InHub", false) or false
end

function E.IsSafeHub(ply)
    if E.IsBunkerMap() then return true end
    return IsValid(ply) and (ply._zdfInHub or ply:GetNWBool("ZDF_InHub", false)) or false
end

function E.GetDeathMode()
    return 2
end

function E.GetDeathModeLabel()
    return E.DEATH_LABELS[2]
end

function E.IsAdmin(ply)
    if not IsValid(ply) then return true end
    return ply:IsAdmin() or ply:IsSuperAdmin() or ply:IsListenServerHost()
end

function E.GetAllowedMaps()
    local bunker = E.GetBunkerMap()
    local raw = string.Trim(E.CV.raidMaps:GetString() or "")
    local out, seen = {}, {}
    if raw ~= "" then
        for token in string.gmatch(raw, "[^,%s;]+") do
            local m = E.NormalizeMapName(token)
            if m ~= "" and m ~= bunker and not seen[m] then
                seen[m] = true
                out[#out + 1] = m
            end
        end
    end
    if #out == 0 and file and file.Find then
        local files = file.Find("maps/*.bsp", "GAME") or {}
        for _, fn in ipairs(files) do
            local m = E.NormalizeMapName(fn)
            if m ~= "" and m ~= bunker and not seen[m] then
                seen[m] = true
                out[#out + 1] = m
            end
        end
        table.sort(out)
    end
    return out
end

-- Единая тихая печать (HUB-V5.9.12): по умолчанию в консоль НИЧЕГО не пишется.
-- Включить подробные логи: zdf_debug 1
function E.Dbg(...)
    local cv = E.CV and E.CV.cvDebug
    if not cv or cv:GetInt() ~= 1 then return end
    print(...)
end

function E.FormatMoney(n)
    return "$" .. string.Comma(math.max(0, math.floor(tonumber(n) or 0)))
end
