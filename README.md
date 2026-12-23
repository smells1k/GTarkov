<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="previews/gtarkov_logo_banner.png">
    <source media="(prefers-color-scheme: light)" srcset="previews/gtarkov_logo_banner_light.png">
    <img alt="GTarkov" src="previews/gtarkov_logo_banner.png" width="760">
  </picture>
</p>

# GTarkov

Режим для **Garry's Mod** в стиле **Escape from Tarkov** (ранее назывался *Zombie Extraction*): анимированное главное меню поверх живой карты, сеточный инвентарь, схрон, торговцы, барахолка, медицина по конечностям, эвакуация, 3D-коробки патронов и лута, кастомные магазины с досыланием `+1` и интеграция аддонов **ARC9 / EFT / Tarkov Health**.

Внутри нет чужого Lua-кода из Steam Workshop — всё подключается поверх установленных аддонов (и аккуратно падает в фолбэк, если опциональный аддон не стоит).

> **Статус проекта:** в активной разработке (`BUILD 2026-12-23-GTARKOV-HUB`). Возможны баги и изменения баланса.

## Что нового после ребрендинга `zombie_extraction` → `GTarkov`

- **Полный ребрендинг в `GTarkov`**: папка аддона `GTarkov/`, игровой режим `gamemodes/gtarkov/gtarkov.txt` (`gamemode gtarkov`), `addon.json`, `logo.png`, `icon24.png`, категории энтити, префиксы логов и чата.
  - Пространство имён сохранений (`garrysmod/data/zdf_extract/`), материалов (`materials/zdf_extract/`) и переменных (`zdf_*`) сохранено — **схрон, деньги, конфиги и бинды не сбрасываются**.
- **Анимированное главное меню EFT (`cl_ext_menu_hub.lua`)**:
  - Живая панорама карты GMod с дыханием камеры, параллаксом от мыши, `pp/blurscreen` DOF и блюр-переходами.
  - Дым и частицы пыли в 3 планах глубины, оливковая цветокоррекция, виньетка.
  - Логотип `GTARKOV` с прозрачным трафаретным силуэтом, оранжевая плашка «В разработке» с автошириной, гранж-плашка кнопок, нижний постоянный бар EFT (`34px`).
- **Встроенный OST-плеер (11 треков Geneburn)** + компактный мини-плеер в главном меню (аудиофайлы в репозиторий не включены — см. ниже).
- **3D-лут, закрытые коробки патронов и одиночные гильзы/патроны**: `567` пар `.vmt`/`.vtf` с `$color2` фолбэком против белых моделей.
- **Вкладка «ЗДОРОВЬЕ» в стиле EFT Wiki** с поиском и фильтрами медикаментов на каждую конечность.

## Установка

1. Подпишитесь на аддоны из Steam Workshop (список ниже).
2. Скачайте **`GTarkov.zip`** из раздела [Releases](https://github.com/smells1k/GTarkov/releases) (или возьмите папку `GTarkov/` из репозитория).
3. **Если раньше стояла старая версия** — удалите папку `garrysmod/addons/zombie_extraction`, чтобы GMod не монтировал оба режима одновременно.
4. Распакуйте папку `GTarkov` в `garrysmod/addons/`.
5. **Полностью перезапустите Garry's Mod** (нужно для подгрузки новых текстур меню и обновления кэша материалов моделей).
6. В меню выбора режима выберите **`GTarkov`** (либо выполните `gamemode gtarkov` в консоли).
7. Если включён Tarkov Inventory (`3857451387`), оставьте `tarkov_inventory_enabled 0` (режим сам отключает его встроенный инвентарь).

Для **GDroid на Android**: кладите папку `GTarkov` в `/sdcard/srceng/garrysmod/addons/` (имя папки режима `gamemodes/gtarkov/` в нижнем регистре для совместимости с Android/Linux). Кроссплея между ПК и Android в GDroid сейчас нет.

### Музыка главного меню (опционально)

Аудиофайлы Escape from Tarkov (Geneburn) не распространяются в репозитории. Чтобы включить OST-плеер в главном меню, положите треки в `GTarkov/sound/zdf_eft/music/` (`.mp3`, `.ogg` или `.wav`) с именами:

`track1` *Desolated* · `track2` *Prepare for Escape* · `track3` *Frontier* · `track4` *Hostile Illusion* · `track5` *Dark Horizon* · `track6` *Betrayal* · `track7` *The Blood We Spill* · `track8` *Denial* · `track9` *Echoes* · `track10` *Rules of Engagement* · `track11` *Eclipse*

Подробности — в `GTarkov/sound/zdf_eft/music/PUT_TRACKS_HERE.txt`. После добавления выполните в консоли `zdf_music_rescan`.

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
- `F4` или `M` (`zdf_raid_menu`) — терминал вылазок, музыка и настройки (включая переключатели Tarkov Health System)
- `zdf_trader_menu` — торговец
- `N` (`zdf_nvg`) — ПНВ / тепловизор
- `R` — поворот предмета при перетаскивании; `R+R` — сброс магазина
- `H` — вкладка «ЗДОРОВЬЕ» (внутри инвентаря при включённом Tarkov Health System)
- `X` — отмена зарядки магазина

## Основные переменные (ConVars)

### Главное меню и звук
- `zdf_menu_hub` (`1`) — включать стартовое меню GTarkov при входе на карту
- `zdf_menu_blur` (`1`) — DOF-размытие живого фона и блюр-переходы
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

## Примечания

- 3D-модели коробок патронов, патронов и лута вшиты в `GTarkov` процедурно (вместе с `567` парами `.vmt`/`.vtf`) и работают без компиляции `.mdl`.
- Название, иконки и ассеты *Escape from Tarkov* принадлежат **Battlestate Games**; права на аддоны из Workshop принадлежат их авторам.
