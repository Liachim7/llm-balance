# pulsehack-tokens

Плагин Noctalia v5.8.0 (niri/Wayland) `liachim/pulsehack` для показа расхода токенов PulseHack в баре и панели. Статус: готов, версия v2.0.0 (тег `v2`).

## Состав

- `catalog.toml` — локальный каталог источника плагинов Noctalia.
- `pulsehack/` — плагин `liachim/pulsehack` (widget `pulsehack-tokens`, panel `panel`, service `service`), подробности в `pulsehack/README.md`.
- `docs/` — документация версии: `SPEC.md`, `PLAN.md`, `PROGRESS.md`, `SETUP.md`, `WORKFLOW_RESUME.md`.

## Возможности v2

- Опрос всех сохранённых ключей каждый цикл; в панели — per-key данные и сводка (остаток/использовано суммарно).
- Секция «Доступные модели» (`allowed_models`) с расходом по каждой модели.
- Быстрый retry с backoff при ошибках сети; данные не сбрасываются (stale), ошибка видна в тултипе и панели («stale», «повтор через N с»).
- Метка ключа — главный заголовок виджета/панели; переименование кнопкой ✏ в списке ключей.
- Переключение ключа (▶) обновляет данные мгновенно.
- Несколько виджетов в баре — по одному на ключ: per-instance настройка `key_id` (см. `docs/SETUP.md`).

## Установка

Плагин перенесён в систему: `/home/liachim/.local/share/noctalia/plugins/pulsehack-tokens-v1`. Папка `ai-forge/pulsehack-tokens/pulsehack-tokens-v1` — замороженный исходный архив.

```bash
noctalia msg plugins source add pulsehack path /home/liachim/.local/share/noctalia/plugins/pulsehack-tokens-v1
noctalia msg plugins enable liachim/pulsehack
noctalia msg config-set bar.top.start '["launcher","wallpaper","workspaces","media","spacer_2","ram","cpu","liachim/pulsehack:pulsehack-tokens"]'
```

## Ключи API

Ключи не хранятся в настройках и логах. В панели внизу есть блок «API-ключи»: можно добавить несколько ключей (поле ключа + необязательная метка + «Добавить»), переключать активный ключ (▶), закреплять главный ключ (булавка) и удалять ключи (корзина). Всё хранится в `~/.local/state/noctalia/plugins/data/liachim/pulsehack/keys.json` (0600). Старый одиночный ключ из `.../pulsehack/key` переносится автоматически как `main`. Если сохранённых ключей нет, используется `~/.config/litellm/env` (`PULSEHACK_50M_API_KEY`).

Панель открывается ЛКМ по виджету или командой `noctalia msg panel-toggle liachim/pulsehack:panel`; углы панели и карточек прямые (`radius = 0`).
