# SETUP

## Требования

- Noctalia v5.8.0 (niri/Wayland), `plugin_api = 43`.
- Ключ PulseHack: сохранённый в панели плагина (см. ниже) или в `/home/liachim/.config/litellm/env` (`PULSEHACK_50M_API_KEY`).

## Подключение

Плагин установлен в систему: `/home/liachim/.local/share/noctalia/plugins/pulsehack-tokens-v1` (копия `pulsehack/`, `catalog.toml`, `README.md`, `AGENTS.md`, `docs/`). Проект `ai-forge/pulsehack-tokens/pulsehack-tokens-v1` заморожен как исходный архив.

```bash
noctalia plugins lint /home/liachim/.local/share/noctalia/plugins/pulsehack-tokens-v1
noctalia msg plugins source add pulsehack path /home/liachim/.local/share/noctalia/plugins/pulsehack-tokens-v1
noctalia msg plugins enable liachim/pulsehack
```

Виджет: `liachim/pulsehack:pulsehack-tokens` в `bar.top.start` (или через Настройки → Панель → Виджеты).

Пример добавления в бар:

```bash
noctalia msg config-set bar.top.start '["launcher","wallpaper","workspaces","media","spacer_2","ram","cpu","liachim/pulsehack:pulsehack-tokens"]'
```

Панель: `noctalia msg panel-toggle liachim/pulsehack:panel` или ЛКМ по виджету.

## Ключи API

1. В панели плагина внизу в блоке «API-ключи» ввести ключ в поле «Ключ PulseHack (sk-…)», при желании метку и нажать «Добавить» — ключ запишется в `~/.local/state/noctalia/plugins/data/liachim/pulsehack/keys.json` (режим `0600`). Старый одиночный файл `.../pulsehack/key` переносится туда автоматически как ключ `main` (`PulseHack 50M`).
2. В списке ключей: кнопка ▶ делает ключ активным (переключение опрашиваемого ключа сохраняется в `keys.json`), кнопка-булавка закрепляет/открепляет главный ключ (закрепление также делает его активным), корзина удаляет ключ. Активный ключ выделен, метки «основной» и «активный» показываются бейджами.
3. Если ключ не добавлен, используется файл из настроек `key_file` (`~/.config/litellm/env`) и переменная `key_name` (`PULSEHACK_50M_API_KEY`).
4. Каждый цикл (`refresh_seconds`) опрашиваются все сохранённые ключи; в списке панели у каждого ключа видны актуальные остаток/процент, при ошибке — её текст. Кнопка ✏ переименовывает ключ (метка — главный заголовок виджета и панели).

## Несколько виджетов (по одному на ключ)

Виджет поддерживает per-instance настройку `key_id`. Второй инстанс добавляется в `settings.toml`:

```toml
[widget.phtest]
type = "liachim/pulsehack:pulsehack-tokens"
key_id = "1798151120"   # id ключа из списка панели (pulsehack.keys)
bar_mode = "remaining"
```

и имя секции (`"phtest"`) — в конец массива `bar.top.start`. Идентификаторы ключей видны в панели или в `~/.local/state/noctalia/plugins/data/liachim/pulsehack/keys.json`.

## Настройки

`refresh_seconds` (60), `key_file`, `key_name`, `api_url`; у виджета `bar_mode`, `bar_show_glyph` и per-instance `key_id` (пустая строка = активный ключ).
