<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="previews/gtarkov_logo_banner.png">
    <source media="(prefers-color-scheme: light)" srcset="previews/gtarkov_logo_banner_light.png">
    <img alt="GTarkov" src="previews/gtarkov_logo_banner.png" width="760">
  </picture>
</p>

<p align="center">
  <a href="https://smells1k.github.io/GTarkov/">
    <img alt="Сайт проекта GTarkov" src="https://img.shields.io/badge/%F0%9F%8C%90_%D0%A1%D0%B0%D0%B9%D1%82_%D0%BF%D1%80%D0%BE%D0%B5%D0%BA%D1%82%D0%B0-smells1k.github.io%2FGTarkov-c9aa6c?style=for-the-badge&labelColor=111210">
  </a>
  <a href="https://github.com/smells1k/GTarkov/releases/latest">
    <img alt="Релиз v2.2.0" src="https://img.shields.io/badge/%F0%9F%93%A6_%D0%A1%D0%BA%D0%B0%D1%87%D0%B0%D1%82%D1%8C-v2.2.0_(74.4_MB)-4f7f38?style=for-the-badge&labelColor=111210">
  </a>
  <a href="https://github.com/smells1k/GTarkov/releases/tag/v2.2.0">
    <img alt="Сборка HUB-V4.6" src="https://img.shields.io/badge/%D0%A1%D0%B1%D0%BE%D1%80%D0%BA%D0%B0-HUB--V4.6-6e7366?style=for-the-badge&labelColor=111210">
  </a>
</p>

<p align="center">
  <strong>🌐 Сайт проекта: <a href="https://smells1k.github.io/GTarkov/">https://smells1k.github.io/GTarkov/</a></strong> ·
  <a href="https://github.com/smells1k/GTarkov/releases/latest">Скачать GTarkov.zip (v2.2.0)</a> ·
  <a href="https://smells1k.github.io/GTarkov/#screens">Скриншоты</a> ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

# GTarkov

Режим для **Garry's Mod** в стиле **Escape from Tarkov**: анимированное главное меню поверх живой карты, сеточный инвентарь, схрон, торговцы, барахолка, медицина по конечностям, эвакуация, 3D-коробки патронов и лута, кастомные магазины с досыланием `+1` и интеграция аддонов **ARC9 / EFT / Tarkov Health**.

> **Статус проекта:** в активной разработке (`BUILD 2026-12-24-GTARKOV-HUB-V4.6` (`v2.2.0`)). Возможны баги и изменения баланса. Перед первым рейдом настройте режим под себя командой **`gtarkov_set`**.

## Основные возможности

- **Интегрированное меню EFT (`cl_ext_menu_hub.lua` + `cl_ext_eft_screen.lua`)**:
  - Живая панорама карты GMod с дыханием камеры, параллаксом, `pp/blurscreen` DOF, дымом и частицами пыли. Фон рисуется в `HUDPaintBackground` — чат и уведомления `[Вылазка]` остаются резкими поверх размытия.
  - В центре главного меню — только **3 кнопки**: `В РЕЙД`, `ИНВЕНТАРЬ`, `ТОРГОВЛЯ` (строго по центру, мгновенный отклик без задержек).
  - Постоянный нижний бар (`38px`) растянут на всю ширину и остаётся на экране в меню, выборе карт, инвентаре, торговле и барахолке: новый бар 1-в-1 как в EFT — слева **`≡ ГЛАВНОЕ МЕНЮ`** + баланс/HP, справа плотный ряд **`ПЕРСОНАЖ`**, **`ТОРГОВЦЫ`**, **`БАРАХОЛКА`**, **`⚙`** (настройки `gtarkov_set`).
  - **Интегрированный выбор карт** прямо внутри меню (`В РЕЙД` → поиск, фильтры, превью локаций, сводка правил, кнопка `ВЫСАДКА`).
- **Настройки через консоль (`gtarkov_set`)**: клавиши `F4` и `M` отключены — переработанное окно настроек (`РЕЙД И БАЛАНС`, `МЕНЮ И ЗВУК`, `МЕДИЦИНА`) применяет ползунки мгновенно.
- **Сохранение HP и травм из рейда**: в хабе/бункере здоровье, конечности, кровотечения, переломы, сытость и вода больше не восстанавливаются автоматически (лечитесь медикаментами или едой; `GodMode` только блокирует новый урон).
- **Встроенный OST-плеер (11 треков Geneburn)** + компактный мини-плеер в главном меню — все 11 треков (`.ogg`, ~48.5 МБ) **уже вшиты в `GTarkov.zip` из раздела Releases**.
- **3D-лут, закрытые коробки патронов и одиночные гильзы/патроны**: `576` пар `.vmt`/`.vtf` с `$color2` фолбэком против белых моделей.
- **Живые 3D-иконки для ARC9 EFT (`HUB-V4.0`–`V4.5`)**: отображение вложенных заводских обвесов (`defTree`), правильный профиль, авто-кадрирование (`92%×88%`) и фикс `RPD` (на очереди — **MW Base**).
- **Отключено Q-меню (Sandbox SpawnMenu)**: полная блокировка `+menu` и `SpawnMenuOpen` для всех, включая админа и singleplayer.
- **Россыпь 33 типов патронов** (`round_*.png`) вместо запечатанных коробок, drag-and-drop контейнеров/инжекторов и двусторонний ховер слот↔обвес.
- **Вкладка «ЗДОРОВЬЕ» в стиле EFT Wiki** с поиском и фильтрами медикаментов на каждую конечность.

## Установка

1. Подпишитесь на аддоны из Steam Workshop (список ниже).
2. Скачайте **`GTarkov.zip`** (74.4 МБ, включает 11 треков Geneburn OST) из раздела [Releases](https://github.com/smells1k/GTarkov/releases/latest).
3. Распакуйте папку `GTarkov` в `garrysmod/addons/`.
4. **Полностью перезапустите Garry's Mod** (нужно для подгрузки текстур меню и обновления кэша материалов моделей).
5. В меню выбора режима выберите **`GTarkov`** (либо выполните `gamemode gtarkov` в консоли).
6. Если включён Tarkov Inventory (`3857451387`), оставьте `tarkov_inventory_enabled 0` (режим сам отключает его встроенный инвентарь).

Для **GDroid на Android**: кладите папку `GTarkov` в `/sdcard/srceng/garrysmod/addons/` (имя папки режима `gamemodes/gtarkov/` в нижнем регистре для совместимости с Android/Linux). Кроссплея между ПК и Android в GDroid сейчас нет.

### Музыка главного меню (11 треков Geneburn OST)

Все 11 треков в формате **OGG Vorbis** уже находятся в `GTarkov.zip` по пути `GTarkov/sound/zdf_eft/music/`:

`track1` *Desolated* · `track2` *Prepare for Escape* · `track3` *Frontier* · `track4` *Hostile Illusion* · `track5` *Dark Horizon* · `track6` *Betrayal* · `track7` *The Blood We Spill* · `track8` *Denial* · `track9` *Echoes* · `track10` *Rules of Engagement* · `track11` *Eclipse*

Внутри git-дерева репозитория аудиофайлы исключены через `.gitignore`, чтобы не утяжелять клонирование — берите полный архив из [Releases](https://github.com/smells1k/GTarkov/releases/latest). После добавления своих треков выполните в консоли `zdf_music_rescan`.

## Аддоны из Steam Workshop

Оружие (ARC9 + EFT):
- ARC9 Weapon Base — https://steamcommunity.com/sharedfiles/filedetails/?id=2910505837
- [ARC9] Escape from Tarkov SHARED — https://steamcommunity.com/sharedfiles/filedetails/?id=2917343547
- Коллекция [ARC9] Escape From Tarkov (паки оружия) — https://steamcommunity.com/sharedfiles/filedetails/?id=2952911209

Медицина, еда, вода и ассеты интерфейса (без них работает встроенный фолбэк):
- Tarkov Health System — https://steamcommunity.com/sharedfiles/filedetails/?id=3821461534
- Tarkov Consumables — https://steamcommunity.com/sharedfiles/filedetails/?id=3857452012
- Tarkov Inventory — https://steamcommunity.com/sharedfiles/filedetails/?id=3857451387 (нужен только для ассетов и раскладок; сам инвентарь отключается: `tarkov_inventory_enabled 0`)

Опционально:
- Zombie NPC Spawner (ZNS) — если хотите свои точки спавна зомби (`zdf_raid_enemy_density 0`).

## Управление

- `Tab`, `I` или `F2` (`zdf_inventory`) — инвентарь / схрон
- `gtarkov_set` (в консоли) — окно настроек (`РЕЙД И БАЛАНС`, `МЕНЮ И ЗВУК`, `МЕДИЦИНА`); клавиши `F4` и `M` отключены
- `zdf_trader_menu` — торговец
- `N` (`zdf_nvg`) — ПНВ / тепловизор
- `R` — поворот предмета при перетаскивании; `R+R` — сброс магазина
- `H` — вкладка «ЗДОРОВЬЕ» (внутри инвентаря при включённом Tarkov Health System)
- `X` — отмена зарядки магазина

## Основные переменные (ConVars)

### Главное меню и звук
- `zdf_menu_hub` (`1`) — включать стартовое меню GTarkov при входе на карту
- `zdf_menu_blur` (`1`) — DOF-размытие живого фона
- `zdf_menu_fx` (`1`) — частицы пыли и дыма
- `zdf_menu_music` (`1`) — автопроигрывание OST в главном меню
- `zdf_menu_music_vol` (`0.35`) — громкость музыки меню
- `zdf_music_rescan` — пересканировать `sound/zdf_eft/music/`
- `zdf_hub_status` — вывести состояние меню и плеера в консоль

### Рейд и баланс
- `zdf_raid_death_mode` (`2`) — потери при смерти: `0` без потерь, `1` рюкзак, `2` всё из рейда (схрон цел)
- `zdf_raid_keep_money` (`1`) — сохранять деньги даже в хардкоре
- `zdf_raid_drop_bag` (`1`) — сбрасывать сумку с лутом на месте смерти
- `zdf_raid_timer` (`900`) — таймер рейда в секундах (`0` = без лимита)
- `zdf_raid_extract_time` (`7`) — время эвакуации в секундах
- `zdf_bunker_map` (`gm_construct`) — карта-бункер
- `zdf_bunker_godmode` (`1`) — бессмертие и отключение расхода еды/воды в бункере
- `zdf_raid_maps` (`""`) — список карт вылазки через запятую (пусто = авто)
- `zdf_raid_enemy_density` (`1.0`) — плотность автоспавна зомби (`0` = только ZNS)
- `zdf_raid_enemy_hp` (`1.0`) — множитель HP зомби
- `zdf_raid_loot_mult` (`1.0`) — множитель лута
- `zdf_weight_soft` (`25`) / `zdf_weight_max` (`45`) — порог перегруза и макс. вес (кг)
- `zdf_hunger_enabled` (`1`) — расход сытости и воды

## Планы развития: поддержка мультиплеера

> **Текущий статус:** мультиплеер **пока НЕ в разработке** — сначала полностью доводим до ума саму вылазку (соло-ядро, AI зомби, баланс лута, точки эвакуации, медицину, экономику и интерфейс).

### Этап 1 (сейчас) — доводка вылазки
- Стабильность цикла высадки, спавна/AI зомби, лутания и эвакуации.
- Баланс экономики, цен, патронов, медицины по конечностям и перегруза.
- Полировка инвентаря, магазинов (`+1`, сброс `R+R`), меню и `gtarkov_set`.

### Этап 2 (потом) — полноценный мультиплеер
- **Отряды и кооперативная вылазка:** совместная высадка, статусы союзников, общий таймер рейда и отключаемый friendly fire в `gtarkov_set`.
- **Единый лут и контейнеры на сервере:** синхронное открытие ящиков, трупов и сброшенных сумок с защитой от дюпов при одновременном перетаскивании.
- **Раздельные профили (`SteamID64`):** независимые схроны, баланс, торговцы и точное сохранение HP/травм; выход одного игрока не сбрасывает рейд остальным.
- **Режимы правил PvE / PvP / отряды:** кооп против зомби или свободный PvP с лутом поверженных игроков, киллфидом и личными итогами вылазки.
- **Барахолка между игроками:** собственные лоты игроков поверх текущих NPC-лотов и прямой обмен предметами в хабе.
- **Оптимизация сети и выделенный сервер:** отправка дельт инвентаря вместо полных таблиц, строгая серверная валидация действий и поддержка dedicated server.

## Сайт проекта

**Живой сайт проекта:** [https://smells1k.github.io/GTarkov/](https://smells1k.github.io/GTarkov/) (исходник — `docs/index.html`, хостится через GitHub Pages).

## Примечания

- 3D-модели коробок патронов, патронов и лута вшиты в `GTarkov` процедурно (вместе с `576` парами `.vmt`/`.vtf`) и работают без компиляции `.mdl`.
- Название, иконки и ассеты *Escape from Tarkov* принадлежат **Battlestate Games**; права на аддоны из Workshop принадлежат их авторам.
