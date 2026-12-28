-- ============================================================
--  GTarkov: Побочные квесты торговцев (EFT style, без сюжета)
--  Уровень ЧВК / XP, репутация, 26 побочных контрактов, награды
-- ============================================================
ZDF = ZDF or {}
ZDF.Extract = ZDF.Extract or {}
local E = ZDF.Extract
E.Quests = E.Quests or {}
local Q = E.Quests

-- ── Торговцы (побочные поручения, репутация -> скидка до 18%) ──
Q.TRADERS = {
    { id = "prapor",      name = "Прапор",      role = "Вооружение",   col = Color(214, 178, 98),  tag = "ПРП" },
    { id = "therapist",   name = "Терапевт",    role = "Медицина",     col = Color(118, 206, 152), tag = "ТЕР" },
    { id = "skier",       name = "Лыжник",      role = "Контрабанда",  col = Color(196, 148, 224), tag = "ЛЫЖ" },
    { id = "mechanic",    name = "Механик",     role = "Электроника",  col = Color(116, 182, 228), tag = "МЕХ" },
    { id = "peacekeeper", name = "Миротворец",  role = "Спецсвязь",    col = Color(128, 210, 218), tag = "МИР" },
    { id = "jaeger",      name = "Егерь",       role = "Охота",        col = Color(188, 204, 118), tag = "ЕГР" },
}

Q.TRADER_BY_ID = {}
for _, t in ipairs(Q.TRADERS) do
    Q.TRADER_BY_ID[t.id] = t
end

-- ── Кривая XP -> Уровень ЧВК (1..60) ──
function Q.XPForLevel(lvl)
    lvl = math.max(1, math.floor(tonumber(lvl) or 1))
    if lvl <= 1 then return 0 end
    local total = 0
    for i = 1, lvl - 1 do
        total = total + math.floor(1000 + (i - 1) * 650 + (i - 1) * (i - 1) * 110)
    end
    return total
end

function Q.GetLevelFromXP(xp)
    xp = math.max(0, math.floor(tonumber(xp) or 0))
    local lvl = 1
    while lvl < 250 do
        local nxt = Q.XPForLevel(lvl + 1)
        if xp < nxt then
            local curBase = Q.XPForLevel(lvl)
            local span = math.max(1, nxt - curBase)
            local inLvl = xp - curBase
            return lvl, inLvl, span, math.Clamp(inLvl / span, 0, 1)
        end
        lvl = lvl + 1
    end
    return 250, 0, 1, 1
end

-- ── Скидка у торговца по суммарной репутации (0%..18%) ──
function Q.GetTotalRep(prof)
    if not prof or not istable(prof.traderRep) then return 0 end
    local sum = 0
    for _, t in ipairs(Q.TRADERS) do
        sum = sum + math.max(0, tonumber(prof.traderRep[t.id]) or 0)
    end
    return sum
end

function Q.GetTraderRep(prof, traderId)
    if not prof or not istable(prof.traderRep) then return 0 end
    return tonumber(prof.traderRep[traderId]) or 0
end

function Q.GetRepDiscount(prof)
    local rep = Q.GetTotalRep(prof)
    -- 0.10 реп ≈ 1%, потолок 18% при 1.80+ суммарной репутации
    return math.Clamp(rep * 0.10, 0, 0.18)
end

-- ── Каталог 26 побочных квестов EFT (БЕЗ сюжетных глав!) ──
-- Типы целей:
--   kill       : filter = "any" | "fast" | "poison" | "boss" | "headshot"
--   loot_chest : обыск новых ящиков в рейде
--   turn_in    : сдача itemId (из схрона/инвентаря)
--   extract    : эвакуация (noRunThrough = true — не засчитывает пробежку)
--   interact   : удержание [E] на процедурно созданной точке в рейде
Q.LIST = {
    -- ── ПРАПОР (6) ──
    {
        id = "prapor_debut",
        trader = "prapor",
        name = "Проба пера",
        minLvl = 1,
        desc = "Покажи, на что годишься в зоне: выйди в рейд и зачисти первых заражённых. Для разминки хватит пяти штук.",
        objs = {
            { type = "kill", filter = "any", need = 5, text = "Устранить заражённых в рейде" },
        },
        rewards = {
            cash = 1800, xp = 1200, rep = 0.08,
            items = { { id = "med_ai2", amt = 2 }, { id = "food_irpb", amt = 1 } },
        },
    },
    {
        id = "prapor_picnic",
        trader = "prapor",
        name = "Пикник со стрельбой",
        minLvl = 1,
        req = { "prapor_debut" },
        desc = "Стаи расплодились у подъездов к выходу. Прореди их как следует — патроны отобьются.",
        objs = {
            { type = "kill", filter = "any", need = 15, text = "Устранить заражённых в рейде" },
        },
        rewards = {
            cash = 4200, xp = 2600, rep = 0.10,
            items = { { id = "case_ammo", amt = 1 }, { id = "loot_bolts", amt = 2 } },
        },
    },
    {
        id = "prapor_checking",
        trader = "prapor",
        name = "Проверка на вшивость",
        minLvl = 2,
        req = { "prapor_debut" },
        desc = "В одном из брошенных секторов осталась посылка — бронзовые часы на цепочке. Забери маяк [E] и вынеси живым.",
        objs = {
            { type = "interact", spotKind = "item", spotLabel = "Бронзовые часы", need = 1, text = "Забрать бронзовые часы на точке [E]" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 5500, xp = 3400, rep = 0.12,
            items = { { id = "loot_gold_watch", amt = 1 }, { id = "med_ifak", amt = 2 } },
        },
    },
    {
        id = "prapor_oil",
        trader = "prapor",
        name = "Нефтянка",
        minLvl = 2,
        req = { "prapor_checking" },
        desc = "Ребята с тыла просят отметить две топливные точки маркерами MS2000. Подойди, удерживай [E] и не зевай.",
        objs = {
            { type = "interact", spotKind = "marker", spotLabel = "Топливная точка", need = 2, text = "Пометить топливные точки [E]" },
        },
        rewards = {
            cash = 6800, xp = 4000, rep = 0.12,
            items = { { id = "loot_fuel", amt = 1 }, { id = "loot_propane", amt = 1 }, { id = "food_mre", amt = 1 } },
        },
    },
    {
        id = "prapor_delivery",
        trader = "prapor",
        name = "Посылка из прошлого",
        minLvl = 3,
        req = { "prapor_oil" },
        desc = "Схорон курьера ещё не вскрыли. Найди его кейс, проверь по пути ящики и уходи через эвакуацию.",
        objs = {
            { type = "interact", spotKind = "intel", spotLabel = "Кейс курьера", need = 1, text = "Забрать кейс курьера [E]" },
            { type = "loot_chest", need = 4, text = "Обыскать ящики с лутом" },
            { type = "extract", noRunThrough = true, need = 1, text = "Выжить и эвакуироваться" },
        },
        rewards = {
            cash = 8500, xp = 5200, rep = 0.15,
            items = { { id = "case_mag", amt = 1 }, { id = "med_afak", amt = 2 } },
        },
    },
    {
        id = "prapor_punisher",
        trader = "prapor",
        name = "Каратель",
        minLvl = 4,
        req = { "prapor_picnic" },
        desc = "Нужна жёсткая зачистка сектора — двадцать пять голов, из них минимум восемь точными попаданиями.",
        objs = {
            { type = "kill", filter = "any", need = 25, text = "Устранить заражённых" },
            { type = "kill", filter = "headshot", need = 8, text = "Убить попаданием в голову" },
        },
        rewards = {
            cash = 14000, xp = 7500, rep = 0.20,
            items = { { id = "case_weapon", amt = 1 }, { id = "pouch_beta", amt = 1 } },
        },
    },

    -- ── ТЕРАПЕВТ (5) ──
    {
        id = "ther_first",
        trader = "therapist",
        name = "Первый в очереди",
        minLvl = 1,
        desc = "В лазарете не хватает перевязки и воды. Передай базовый набор и осмотри пару контейнеров в рейде.",
        objs = {
            { type = "turn_in", itemId = "med_bandage", need = 2, text = "Передать: Бинт асептический" },
            { type = "turn_in", itemId = "food_water", need = 1, text = "Передать: Вода (0.6л)" },
            { type = "loot_chest", need = 2, text = "Обыскать ящики с лутом" },
        },
        rewards = {
            cash = 1600, xp = 1100, rep = 0.08,
            items = { { id = "med_salewa", amt = 1 }, { id = "food_juice", amt = 2 } },
        },
    },
    {
        id = "ther_shortage",
        trader = "therapist",
        name = "Дефицит",
        minLvl = 1,
        req = { "ther_first" },
        desc = "Нужны проверенные аптечки Salewa для раненых. Достань две штуки и передай мне — в долгу не останусь.",
        objs = {
            { type = "turn_in", itemId = "med_salewa", need = 2, text = "Передать: Аптечка Salewa" },
        },
        rewards = {
            cash = 4800, xp = 2800, rep = 0.10,
            items = { { id = "med_grizzly", amt = 1 }, { id = "med_morphine", amt = 2 } },
        },
    },
    {
        id = "ther_aquarius",
        trader = "therapist",
        name = "Операция «Водолей»",
        minLvl = 2,
        req = { "ther_first" },
        desc = "Разведка видела склад с чистой водой в опасной зоне. Найди тайник, проверь метку [E] и возвращайся.",
        objs = {
            { type = "interact", spotKind = "bio", spotLabel = "Тайник с водой", need = 1, text = "Осмотреть тайник с водой [E]" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 4500, xp = 3000, rep = 0.10,
            items = { { id = "food_water", amt = 3 }, { id = "case_food", amt = 1 } },
        },
    },
    {
        id = "ther_provisions",
        trader = "therapist",
        name = "Дефицит продовольствия",
        minLvl = 2,
        req = { "ther_shortage" },
        desc = "Людям нужна провизия длительного хранения. Принеси банки тушёнки — выдам медицинский кейс.",
        objs = {
            { type = "turn_in", itemId = "food_tushonka", need = 3, text = "Передать: Тушёнка (мал.)" },
            { type = "turn_in", itemId = "food_sngr_can", need = 1, text = "Передать: Тушёнка (бол.)" },
        },
        rewards = {
            cash = 6000, xp = 3600, rep = 0.12,
            items = { { id = "case_meds", amt = 1 }, { id = "med_propital", amt = 2 } },
        },
    },
    {
        id = "ther_clinic",
        trader = "therapist",
        name = "Частная клиника",
        minLvl = 4,
        req = { "ther_provisions" },
        desc = "Для спасения тяжёлых нужен дефибриллятор, обезболивающие и свежая биопроба из зоны заражения.",
        objs = {
            { type = "turn_in", itemId = "loot_ledx_proxy", need = 1, text = "Передать: Мед. дефибриллятор" },
            { type = "turn_in", itemId = "med_morphine", need = 2, text = "Передать: Шприц Морфин" },
            { type = "interact", spotKind = "bio", spotLabel = "Биопроба", need = 1, text = "Взять биопробу в рейде [E]" },
        },
        rewards = {
            cash = 18000, xp = 9000, rep = 0.22,
            items = { { id = "case_injector", amt = 1 }, { id = "med_surv12", amt = 2 } },
        },
    },

    -- ── ЛЫЖНИК (4) ──
    {
        id = "skier_supplier",
        trader = "skier",
        name = "Поставщик",
        minLvl = 1,
        desc = "Поройся в ящиках на локации и занеси мне немного крепёжного барахла. Нормальное начало для бизнеса.",
        objs = {
            { type = "loot_chest", need = 5, text = "Обыскать ящики с лутом" },
            { type = "turn_in", itemId = "loot_bolts", need = 2, text = "Передать: Болты и гайки" },
            { type = "turn_in", itemId = "loot_tape", need = 1, text = "Передать: Армированный скотч" },
        },
        rewards = {
            cash = 2400, xp = 1500, rep = 0.08,
            items = { { id = "loot_wrench", amt = 1 }, { id = "med_analgin", amt = 2 } },
        },
    },
    {
        id = "skier_flash",
        trader = "skier",
        name = "Что на флешке?",
        minLvl = 2,
        req = { "skier_supplier" },
        desc = "Говорят, по сектору гуляют накопители со старыми базами. Принеси две флешки — заплачу щедро.",
        objs = {
            { type = "turn_in", itemId = "loot_usb", need = 2, text = "Передать: Флешка / Мини-КПК" },
        },
        rewards = {
            cash = 6200, xp = 3800, rep = 0.12,
            items = { { id = "loot_intel", amt = 1 }, { id = "case_docs", amt = 1 } },
        },
    },
    {
        id = "skier_intel",
        trader = "skier",
        name = "Крупная рыба",
        minLvl = 3,
        req = { "skier_flash" },
        desc = "Нужно перехватить папку разведданных в горячей точке, подчистить хвосты и спокойно выйти.",
        objs = {
            { type = "interact", spotKind = "intel", spotLabel = "Папка разведданных", need = 1, text = "Забрать папку разведданных [E]" },
            { type = "kill", filter = "any", need = 10, text = "Устранить заражённых" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 9200, xp = 5400, rep = 0.15,
            items = { { id = "loot_comtac", amt = 1 }, { id = "med_ibuprofen", amt = 1 } },
        },
    },
    {
        id = "skier_chemical",
        trader = "skier",
        name = "Реагент",
        minLvl = 3,
        req = { "skier_supplier" },
        desc = "Покупатель ждёт реагент и растворитель, плюс отметь маячком точку сброса.",
        objs = {
            { type = "turn_in", itemId = "loot_reagent", need = 1, text = "Передать: Лаб. реагент" },
            { type = "turn_in", itemId = "loot_solvent", need = 1, text = "Передать: Растворитель Р-4" },
            { type = "interact", spotKind = "marker", spotLabel = "Точка сброса", need = 1, text = "Отметить точку сброса [E]" },
        },
        rewards = {
            cash = 7800, xp = 4500, rep = 0.14,
            items = { { id = "loot_pda", amt = 1 }, { id = "med_stim", amt = 2 } },
        },
    },

    -- ── МЕХАНИК (4) ──
    {
        id = "mech_toolset",
        trader = "mechanic",
        name = "Инструментарий",
        minLvl = 1,
        desc = "Верстак стоит без дела. Занеси ключ, кабель и шланг — подгоню кейс для хлама и нормальный блок питания.",
        objs = {
            { type = "turn_in", itemId = "loot_wrench", need = 1, text = "Передать: Разводной ключ" },
            { type = "turn_in", itemId = "loot_wire", need = 2, text = "Передать: Катушка кабеля" },
            { type = "turn_in", itemId = "loot_hose", need = 1, text = "Передать: Гофрированный шланг" },
        },
        rewards = {
            cash = 2600, xp = 1600, rep = 0.08,
            items = { { id = "loot_powerbank", amt = 1 }, { id = "case_junk", amt = 1 } },
        },
    },
    {
        id = "mech_signal",
        trader = "mechanic",
        name = "Сигнал",
        minLvl = 2,
        req = { "mech_toolset" },
        desc = "Два ретранслятора молчат. Подойди к каждому узлу и сними телеметрию [E].",
        objs = {
            { type = "interact", spotKind = "radio", spotLabel = "Радиоточка", need = 2, text = "Настроить радиоточки [E]" },
        },
        rewards = {
            cash = 5800, xp = 3400, rep = 0.12,
            items = { { id = "loot_radio", amt = 1 }, { id = "loot_batteries", amt = 2 } },
        },
    },
    {
        id = "mech_farm",
        trader = "mechanic",
        name = "Ферма",
        minLvl = 3,
        req = { "mech_signal" },
        desc = "Собираю вычислительный узел. Принеси видеокарты, накопитель и аккумулятор.",
        objs = {
            { type = "turn_in", itemId = "loot_gpu", need = 2, text = "Передать: Видеокарта" },
            { type = "turn_in", itemId = "loot_cpu", need = 1, text = "Передать: Жёсткий диск" },
            { type = "turn_in", itemId = "loot_battery", need = 1, text = "Передать: Аккумулятор" },
        },
        rewards = {
            cash = 15000, xp = 8000, rep = 0.18,
            items = { { id = "loot_oscilloscope", amt = 1 }, { id = "loot_combine_core", amt = 1 } },
        },
    },
    {
        id = "mech_server",
        trader = "mechanic",
        name = "Техобслуживание",
        minLvl = 4,
        req = { "mech_signal" },
        desc = "В зоне остался живой серверный шкаф. Сними дампы с терминала и принеси плату контроллера.",
        objs = {
            { type = "interact", spotKind = "radio", spotLabel = "Серверный терминал", need = 1, text = "Осмотреть терминал [E]" },
            { type = "turn_in", itemId = "loot_server_blade", need = 1, text = "Передать: Плата контроллера" },
        },
        rewards = {
            cash = 13500, xp = 7200, rep = 0.18,
            items = { { id = "loot_pnv10t", amt = 1 }, { id = "med_hercules", amt = 1 } },
        },
    },

    -- ── МИРОТВОРЕЦ (3) ──
    {
        id = "pk_cargo",
        trader = "peacekeeper",
        name = "Гуманитарный груз",
        minLvl = 2,
        desc = "Бортовой самописец потерян на периметре. Отметь чёрный ящик [E] и возвращайся на базу.",
        objs = {
            { type = "interact", spotKind = "marker", spotLabel = "Чёрный ящик", need = 1, text = "Отметить чёрный ящик [E]" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 5200, xp = 3200, rep = 0.10,
            items = { { id = "food_mre", amt = 2 }, { id = "med_ifak", amt = 1 } },
        },
    },
    {
        id = "pk_headhunter",
        trader = "peacekeeper",
        name = "Чистая работа",
        minLvl = 3,
        req = { "pk_cargo" },
        desc = "Без лишней стрельбы и шума: двенадцать точных попаданий в голову.",
        objs = {
            { type = "kill", filter = "headshot", need = 12, text = "Устранить заражённых в голову" },
        },
        rewards = {
            cash = 9800, xp = 5600, rep = 0.15,
            items = { { id = "loot_satphone", amt = 1 }, { id = "med_calok", amt = 2 } },
        },
    },
    {
        id = "pk_classified",
        trader = "peacekeeper",
        name = "Утечка данных",
        minLvl = 4,
        req = { "pk_headhunter" },
        desc = "На объекте всплыли бумаги «Террагруп». Изъять досье в рейде, дополнить разведданными и уйти живым.",
        objs = {
            { type = "interact", spotKind = "intel", spotLabel = "Досье «Террагруп»", need = 1, text = "Изъять досье в рейде [E]" },
            { type = "turn_in", itemId = "loot_intel", need = 1, text = "Передать: Папка разведданных" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 16500, xp = 8800, rep = 0.22,
            items = { { id = "loot_gpnvg", amt = 1 }, { id = "pouch_epsilon", amt = 1 } },
        },
    },

    -- ── ЕГЕРЬ (4) ──
    {
        id = "jaeg_acquaint",
        trader = "jaeger",
        name = "Знакомство",
        minLvl = 1,
        desc = "Старый лесник оставил схрон-записку на локации. Найди её [E] и донеси себя до выхода.",
        objs = {
            { type = "interact", spotKind = "note", spotLabel = "Послание Егеря", need = 1, text = "Найти послание Егеря [E]" },
            { type = "extract", noRunThrough = true, need = 1, text = "Эвакуироваться без «Пробежки»" },
        },
        rewards = {
            cash = 2500, xp = 1700, rep = 0.10,
            items = { { id = "food_honey", amt = 1 }, { id = "food_choco", amt = 2 }, { id = "med_vaseline", amt = 1 } },
        },
    },
    {
        id = "jaeg_survival",
        trader = "jaeger",
        name = "Путь выживальщика",
        minLvl = 2,
        req = { "jaeg_acquaint" },
        desc = "Быстрые твари — главная беда в полях. Отстреляй шестерых и проверь четыре ящика.",
        objs = {
            { type = "kill", filter = "fast", need = 6, text = "Убить быстрых зомби" },
            { type = "loot_chest", need = 4, text = "Обыскать ящики с лутом" },
        },
        rewards = {
            cash = 6400, xp = 3900, rep = 0.12,
            items = { { id = "med_goldenstar", amt = 1 }, { id = "food_irpb", amt = 2 } },
        },
    },
    {
        id = "jaeg_poison",
        trader = "jaeger",
        name = "Охота на мутантов",
        minLvl = 3,
        req = { "jaeg_survival" },
        desc = "Ядовитые особи и прочая нечисть расползаются всё дальше. Убери три токсичных цели и восьмерых обычных.",
        objs = {
            { type = "kill", filter = "poison", need = 3, text = "Убить ядовитых зомби / стража" },
            { type = "kill", filter = "any", need = 8, text = "Устранить любых заражённых" },
        },
        rewards = {
            cash = 11200, xp = 6400, rep = 0.16,
            items = { { id = "med_army", amt = 1 }, { id = "med_propital", amt = 2 } },
        },
    },
    {
        id = "jaeg_collector",
        trader = "jaeger",
        name = "Коллекционер",
        minLvl = 5,
        req = { "prapor_delivery", "ther_provisions", "skier_intel", "mech_farm" },
        desc = "Большой побочный контракт для опытных оперативников. Собери пять редких трофеев и зачисти 30 целей — отдам «Каппу».",
        objs = {
            { type = "turn_in", itemId = "loot_gold_watch", need = 1, text = "Передать: Золотые часы" },
            { type = "turn_in", itemId = "loot_dogtag", need = 1, text = "Передать: Жетон босса" },
            { type = "turn_in", itemId = "loot_blackbox", need = 1, text = "Передать: Чёрный ящик" },
            { type = "turn_in", itemId = "loot_bio_sample", need = 1, text = "Передать: Биопроба в колбе" },
            { type = "turn_in", itemId = "loot_classified", need = 1, text = "Передать: Досье «Террагруп»" },
            { type = "kill", filter = "any", need = 30, text = "Устранить заражённых" },
        },
        rewards = {
            cash = 35000, xp = 18000, rep = 0.35,
            items = { { id = "pouch_kappa", amt = 1 }, { id = "loot_t7", amt = 1 } },
        },
    },
}

Q.BY_ID = {}
for _, q in ipairs(Q.LIST) do
    Q.BY_ID[q.id] = q
end

-- ── Вспомогательные функции состояния (shared) ──
function Q.EnsureProfileFields(prof)
    if not prof then return end
    prof.xp = math.max(0, math.floor(tonumber(prof.xp) or 0))
    prof.level = Q.GetLevelFromXP(prof.xp)
    if not istable(prof.traderRep) then prof.traderRep = {} end
    for _, t in ipairs(Q.TRADERS) do
        prof.traderRep[t.id] = math.max(0, math.Round((tonumber(prof.traderRep[t.id]) or 0) * 100) / 100)
    end
    if not istable(prof.quests) then prof.quests = {} end
end

function Q.IsUnlocked(prof, qdef)
    if not qdef or not prof then return false end
    local lvl = Q.GetLevelFromXP(prof.xp or 0)
    if lvl < (qdef.minLvl or 1) then return false end
    if qdef.req then
        for _, reqId in ipairs(qdef.req) do
            local rq = prof.quests and prof.quests[reqId]
            if not rq or rq.status ~= "completed" then return false end
        end
    end
    return true
end

function Q.IsAllObjsDone(prof, qdef)
    if not prof or not qdef then return false end
    local qs = prof.quests and prof.quests[qdef.id]
    if not qs then return false end
    local prog = qs.prog or {}
    for i, obj in ipairs(qdef.objs) do
        local cur = tonumber(prog[tostring(i)] or prog[i]) or 0
        if cur < (obj.need or 1) then return false end
    end
    return true
end

-- Статус: "locked" | "available" | "active" | "ready" | "completed"
function Q.GetStatus(prof, qdef)
    if not qdef or not prof then return "locked" end
    local qs = prof.quests and prof.quests[qdef.id]
    if qs then
        if qs.status == "completed" then return "completed" end
        if qs.status == "active" then
            if Q.IsAllObjsDone(prof, qdef) then return "ready" end
            return "active"
        end
        -- Если квест был провален — при выполненных требованиях его можно взять заново
    end
    if Q.IsUnlocked(prof, qdef) then return "available" end
    return "locked"
end

function Q.GetObjProgress(prof, qid, idx)
    local qs = prof and prof.quests and prof.quests[qid]
    if not qs or not qs.prog then return 0 end
    return math.max(0, math.floor(tonumber(qs.prog[tostring(idx)] or qs.prog[idx]) or 0))
end

-- Общий схрон (кооп) живёт НЕ в prof.stash, а в отдельной сетке. Без этого
-- серверная проверка «есть ли предмет» видела 0 при «В наличии: 1» в окне.
function Q.StashGridFor(ply)
    if IsValid(ply) and E.StashGrid then
        local ok, g = pcall(E.StashGrid, ply)
        if ok and istable(g) then return g end
    end
    return nil
end

function Q.CountOwnedItem(prof, itemId, ply)
    if not prof or not itemId or not E.Grid then return 0 end
    local G = E.Grid
    local shared = Q.StashGridFor(ply)
    local total = 0
    for _, gn in ipairs({ "stash", "backpack", "rig", "pockets", "pouch" }) do
        local g = (gn == "stash" and shared) or G.GetContainer(prof, gn)
        if g and g.items then
            for _, it in ipairs(g.items) do
                if it.id == itemId then
                    total = total + math.max(1, math.floor(tonumber(it.amt) or 1))
                end
            end
        end
    end
    return total
end

function Q.GetSummaryCounts(prof)
    local avail, active, ready, done = 0, 0, 0, 0
    if not prof then return avail, active, ready, done end
    for _, q in ipairs(Q.LIST) do
        local st = Q.GetStatus(prof, q)
        if st == "available" then avail = avail + 1
        elseif st == "active" then active = active + 1
        elseif st == "ready" then ready = ready + 1
        elseif st == "completed" then done = done + 1 end
    end
    return avail, active, ready, done
end

-- Компактная санитизация данных квестов для сохранения JSON
function Q.SanitizeData(raw)
    local xp = math.max(0, math.floor(tonumber(raw and raw.xp) or 0))
    local lvl = Q.GetLevelFromXP(xp)
    local rep = {}
    for _, t in ipairs(Q.TRADERS) do
        local v = (raw and istable(raw.traderRep)) and tonumber(raw.traderRep[t.id]) or 0
        rep[t.id] = math.max(0, math.Round((v or 0) * 100) / 100)
    end
    local quests = {}
    if raw and istable(raw.quests) then
        for qid, qs in pairs(raw.quests) do
            if isstring(qid) and Q.BY_ID[qid] and istable(qs) then
                local st = (qs.status == "completed" or qs.status == "active") and qs.status or nil
                if st then
                    local cleanProg = {}
                    if istable(qs.prog) then
                        local qdef = Q.BY_ID[qid]
                        for i, obj in ipairs(qdef.objs) do
                            local k = tostring(i)
                            local pv = math.max(0, math.floor(tonumber(qs.prog[k] or qs.prog[i]) or 0))
                            if pv > 0 then cleanProg[k] = math.min(obj.need or 999, pv) end
                        end
                    end
                    quests[qid] = {
                        status = st,
                        prog = cleanProg,
                        tracked = (qs.tracked == true) and true or nil,
                        doneAt = tonumber(qs.doneAt) or nil,
                    }
                end
            end
        end
    end
    return xp, lvl, rep, quests
end
