# Zombie Extraction

Режим для Garry's Mod с лутом, схроном, торговцем, эвакуацией, сеточным инвентарём и интеграцией аддонов Tarkov и ARC9.

Внутри нет чужого Lua-кода из Workshop: всё подключается поверх установленных аддонов.

## Установка

1. Подпишитесь на аддоны из списка ниже.
2. Скачайте `zombie_extraction.zip` из раздела [Releases](https://github.com/smells1k/zombie-extraction/releases) (или возьмите папку `zombie_extraction` из репозитория).
3. Распакуйте папку `zombie_extraction` в `garrysmod/addons/`.
4. В меню выбора режима выберите `Zombie Extraction` (либо введите `gamemode zombie_extraction` в консоли).
5. Если включён Tarkov Inventory (`3857451387`), оставьте `tarkov_inventory_enabled 0` (режим сам отключает его встроенный инвентарь).

Для GDroid на Android: папку `zombie_extraction` класть в `/sdcard/srceng/garrysmod/addons/`, аддоны ставить через встроенный загрузчик Workshop. Кроссплея между ПК и Android в GDroid сейчас нет.

## Аддоны из Steam Workshop

Оружие (ARC9 + EFT):
- ARC9 Weapon Base — https://steamcommunity.com/sharedfiles/filedetails/?id=2910505837
- [ARC9] Escape from Tarkov SHARED — https://steamcommunity.com/sharedfiles/filedetails/?id=2917343547
- Коллекция [ARC9] Escape From Tarkov (паки оружия) — https://steamcommunity.com/sharedfiles/filedetails/?id=2952911209

Медицина, еда, вода и ассеты интерфейса (без них работает встроенный фолбэк):
- Tarkov Health System — https://steamcommunity.com/sharedfiles/filedetails/?id=3821461534
- Tarkov Consumables — https://steamcommunity.com/sharedfiles/filedetails/?id=3857452012
- Tarkov Inventory — https://steamcommunity.com/sharedfiles/filedetails/?id=3857451387 (нужен только для ассетов и раскладок, сам инвентарь отключается: `tarkov_inventory_enabled 0`)

Опционально:
- Zombie NPC Spawner (ZNS) — если хотите свои точки спавна зомби (`zdf_raid_enemy_density 0`).

## Управление

- `I` или `F2` (`zdf_inventory`) — инвентарь / схрон
- `F4` (`zdf_raid_menu`) — терминал вылазок и настройки (включая переключатели Tarkov Health System)
- `zdf_trader_menu` — торговец
- `N` (`zdf_nvg`) — ПНВ / тепловизор
- `R` — поворот предмета при перетаскивании
- `H` — окно здоровья (внутри инвентаря при включённом Tarkov Health System)
- `X` — отмена зарядки магазина

## Основные переменные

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

- 3D-модели коробок патронов и скрапа уже вшиты в `zombie_extraction` процедурно и работают без компиляции `.mdl`.
- Иконки и ассеты Escape from Tarkov принадлежат Battlestate Games; права на аддоны из Workshop принадлежат их авторам.
