# LLM Balance — установка (v1.0.0)

## Установка

```bash
# 1. Копия плагина в систему
cp -r llm-balance/ ~/.local/share/noctalia/plugins/llm-balance-v1/

# 2. Линт
noctalia plugins lint ~/.local/share/noctalia/plugins/llm-balance-v1
# ожидание: 0 errors, 0 warnings

# 3. Источник и включение (settings.toml)
# [[plugins.source]] kind="path" path="~/.local/share/noctalia/plugins/llm-balance-v1" name="llm-balance"
# [plugins] enabled=["liachim/llm-balance"]

# 4. Виджет в бар
# bar.top.start: "liachim/llm-balance:balance"

# 5. Применить
noctalia msg config-reload
```

## Миграция с pulsehack-tokens

Выполняется автоматически: при первом запуске с пустым хранилищем service читает старый
`~/.local/state/noctalia/plugins/data/liachim/pulsehack/keys.json` и импортирует ключи
(provider=pulsehack, active/pinned сохраняются). После проверки:

```bash
rm -rf ~/.local/share/noctalia/plugins/pulsehack-tokens-v1   # старая копия
# settings.toml: убрать liachim/pulsehack из enabled и bar.top.start
```

Старая папка данных `data/liachim/pulsehack` не удаляется (бэкап).

## Провайдеры

| Provider | Endpoint | Единица | Base URL |
|---|---|---|---|
| pulsehack | POST `{base}/panel-api/key/check` | токены | `https://pulsehack.ru` |
| openrouter | GET `{base}/api/v1/key` | USD | `https://openrouter.ai` |
| openai-billing | GET `{base}/v1/dashboard/billing/{subscription,usage}` | USD | нужен (one-api/new-api/прокси) |
| litellm | GET `{base}/key/info?key=...` | USD | нужен |

Ключ добавляется в панели: провайдер → (base_url) → ключ → label.
ChatGPT/Codex подписки НЕ поддерживаются (нет публичного balance-эндпоинта).

## IPC-команды

```bash
noctalia msg plugin liachim/llm-balance:service all refresh
noctalia msg plugin liachim/llm-balance:service all add_key 'sk-...'
noctalia msg plugin liachim/llm-balance:service all set_active '1798151120'
noctalia msg plugin liachim/llm-balance:service all pin_key '1798151120'
noctalia msg plugin liachim/llm-balance:service all remove_key '1798151120'
# виджет (несколько инстансов — target all):
noctalia msg plugin liachim/llm-balance:balance all refresh
```

## Несколько виджетов (по одному на ключ)

```toml
# settings.toml
[widget.pulse]
type = "liachim/llm-balance:balance"
key_id = "1798151120"          # пусто = активный ключ
bar_mode = "remaining"          # pct/remaining/used/both

bar.top.start = [ ..., "liachim/llm-balance:balance", "pulse" ]
```

## Настройки

- `refresh_seconds` (15–3600, def 60) — период опроса всех ключей.
- `api_url` (advanced) — полный URL-override, ТОЛЬКО для pulsehack.
- `key_file` / `key_name` — fallback-ключ из файла при пустом хранилище (def `~/.config/litellm/env`, `PULSEHACK_50M_API_KEY`).

Данные: `~/.local/state/noctalia/plugins/data/liachim/llm-balance/keys.json` (600).
