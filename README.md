# Level Soundtrack Selector (Crypt of the NecroDancer — Synchrony Mod)

Мод для **Crypt of the NecroDancer (DLC Synchrony)**, позволяющий выбирать отдельный саундтрек (исполнителя) для каждого уровня (включая раздельную настройку `Cold` и `Hot` слоёв в 3-й зоне), каждого босса и лобби — аналогично выбору саундтрека для отдельных персонажей.

## Структура проекта

- [mod.json](file:///c:/Users/robpr/NecrodancerPlaylistMod/mod.json) — манифест мода для Synchrony.
- [scripts/LevelSoundtrack.lua](file:///c:/Users/robpr/NecrodancerPlaylistMod/scripts/LevelSoundtrack.lua) — основной скрипт мода:
  - Регистрирует таблицу настроек `mod.LevelSoundtrack.levels` с автоматическим сохранением в `SynchronyOptions.lua`.
  - Перехватывает `event.musicTrack` для подстановки выбранного саундтрека на уровнях `1-1`..`5-3`, в `3-1`..`3-3` (`Cold` и `Hot` независимо друг от друга), на всех боссах и в лобби.
  - Добавляет меню **«Саундтрек по уровням»** (`Change level soundtrack`) прямо внутрь стандартного меню игры **«Сменить саундтрек»** (`Options → Audio options → Change soundtrack`), а также в настройки модов (`Options → Mod options → Level Soundtrack Selector`).

## Плейлист по умолчанию

| Уровень | Исполнитель по умолчанию | Трек |
| :--- | :--- | :--- |
| **1-1** | `RANDOM` | Случайный исполнитель |
| **1-2** | `OC_REMIX` | Crypteque (1-2 Remix) |
| **1-3** | `A_RIVAL` | Mausoleum Mash (1-3 Remix) |
| **2-1** | `FAMILYJULES7X` | Blaze Hazard (2-1) |
| **2-2** | `A_RIVAL` | Grave Throbbing (2-2 Remix) |
| **2-3** | `GIRLFRIEND_RECORDS` | Portabellohead (2-3 Remix) |
| **3-1 Cold / Hot** | `A_RIVAL` | Igneous Rock (3-1 Remix) |
| **3-2 Cold / Hot** | `FAMILYJULES7X` | Heart of the Flame (3-2) |
| **3-3 Cold / Hot** | `DANNY_B` | A Hot Mess (3-3) |
| **4-1** | `A_RIVAL` | Styx and Stones (4-1 Remix) |
| **4-2** | `GIRLFRIEND_RECORDS` | Heart of the Crypt (4-2 Remix) |
| **4-3** | `DANNY_B` | The Wight to Remain (4-3) |
| **5-1** | `RANDOM` | Случайный исполнитель |
| **5-2** | `A_RIVAL` | Power Cords (5-2 Remix) |
| **5-3** | `DANNY_B` | Six Feet Thunder (5-3) |
| **Боссы и Лобби** | `RANDOM` | Случайный исполнитель |

## Установка и тестирование

Распакованные моды Synchrony загружаются из папки:
`%LOCALAPPDATA%\NecroDancer\mods\LevelSoundtrack`

Для синхронизации изменений из рабочей папки в папку игры выполните:
```powershell
Copy-Item -Path "c:\Users\robpr\NecrodancerPlaylistMod\mod.json" -Destination "$env:LOCALAPPDATA\NecroDancer\mods\LevelSoundtrack\mod.json" -Force
Copy-Item -Path "c:\Users\robpr\NecrodancerPlaylistMod\scripts\*" -Destination "$env:LOCALAPPDATA\NecroDancer\mods\LevelSoundtrack\scripts\" -Recurse -Force
```
*(Поддерживается горячая перезагрузка скриптов без перезапуска игры при включённом моде в меню `Customize → Mods`).*

## Публикация в Steam Workshop / mod.io

1. Запустите игру и откройте **Customize → Mods** (`Настроить → Моды`).
2. Активируйте **Level Soundtrack Selector** в списке модов.
3. Нажмите на мод (или кнопку **Tools / Publish**) в меню модов игры, чтобы упаковать и опубликовать его.

