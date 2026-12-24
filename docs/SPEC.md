# LLM Balance — спецификация (v1.0.0)

Плагин Noctalia Shell (plugin_api 43, Luau), id `liachim/llm-balance`.
Эволюция pulsehack-tokens v2: мультипровайдерный мониторинг баланса LLM API-ключей.

## Архитектура

### providers.luau — реестр адаптеров
Каждый адаптер: `{ id, unit ("tokens"|"usd"), default_base_url, needs_base_url, build(key, base_url, api_url) -> steps|nil+err, parse(decoded_steps) -> fields|nil+err }`.

- **pulsehack** — POST `{base}/panel-api/key/check`, body `{key, club_ui=true}`; tokens; `api_url` (настройка) переопределяет URL целиком. Парсинг: `data.stats` (by_model, requests, *_24h, prompt/completion/billed), `recent_logs`, `allowed_models`, remain/used/total/pct, unlimited.
- **openrouter** — GET `{base}/api/v1/key` (Bearer), base по умолчанию `https://openrouter.ai`; usd; `data.{label,usage,limit,limit_remaining,is_free_tier}`; unlimited = limit пуст или <= 0.
- **openai-billing** — два шага GET `{base}/v1/dashboard/billing/subscription` + `/v1/dashboard/billing/usage` (Bearer); usd; требует base_url (one-api/new-api/прокси); `hard_limit_usd`, `total_usage` (центы → /100).
- **litellm** — GET `{base}/key/info?key=<key>` (Bearer); usd; требует base_url; `spend`, `max_budget`, `models`, `expires`; unlimited = max_budget пуст.

`M.normalize(fields, unit)` заполняет недостающие поля нулями/пустыми; `M.order` — порядок для UI; `M.get(id)` с fallback на pulsehack.

### service.luau
- Стейты: `llmbalance.{data,error,status,command,keys,key_saved,all}`. `llmbalance.data` — снимок активного ключа (+`label`, `unit`, `allowed_models`), `llmbalance.all` — `{items=[{id, ...снимок|{error,fetched_at}}], fetched_at}`, `status` — `{loading, last_ok_at, error, retry_in}`.
- poll_cycle: опрашивает ВСЕ ключи; per-key адаптер по `entry.provider` (default pulsehack); `run_steps` — последовательные HTTP-шаги с gen-guard; ошибки: network / HTTP N / invalid response / API msg / empty data.
- Снимки: при ошибке сохраняются stale-поля (prev.error/prev.fetched_at), данные не пропадают.
- Retry backoff: `min(3·2^n, refresh_seconds)`; сброс при успехе.
- Авто-миграция: при пустом store читается `../pulsehack/keys.json` (provider=pulsehack).
- STATE_COMMAND: `refresh`, `save_key`/`add_key` {key,label,provider,base_url}, `set_active` {id} (+мгновенный снимок из кэша), `pin_key` {id}, `rename_key` {id,label}, `remove_key` {id}, `clear_key`.
- onIpc: `refresh`, `add_key` (payload=ключ), `set_active`/`pin_key`/`remove_key` (payload=строка id).
- keys.json: `~/.local/state/noctalia/plugins/data/liachim/llm-balance/keys.json` (600): per-key `{id,label,key,provider,base_url?,added_at,last_ok_at,last_error,package_name,used_pct}`.

### widget.luau (id `balance`)
- Настройки инстанса: `bar_mode` (pct/remaining/used/both), `bar_show_glyph`, `key_id` (пусто = активный ключ).
- `resolve_display()`: при `key_id` ищет снимок ключа в `llmbalance.all` (stale при ошибке), иначе `llmbalance.data`.
- Значения форматируются по `unit`: токены (k/M) или `$` (`shared.fmt_amount`).
- Tooltip: label (или package_name), used/remaining/total, today (только tokens), updated, ошибка.

### panel.luau (id `panel`, 440px)
- Overview (label-заголовок, remain крупно, progress, pct), Today, Models, Allowed models, Summary (при ≥2 ключах), Recent.
- Список ключей: per-key снимок (masked · provider · package · остаток/ошибка), кнопки: сделать активным, ✏ rename (inline), pin, удалить.
- Форма добавления: выбор провайдера (4 кнопки) + base_url (для openai-billing/litellm) + ключ + label.
- При `unit=="usd"` секции Today/Models/Recent скрыты.

### plugin.toml
Настройки плагина: `key_file`, `key_name` (fallback при пустом store), `refresh_seconds` (15–3600, def 60), `api_url` (advanced; ТОЛЬКО pulsehack, полный URL-override).

## Ограничения
- Подписки ChatGPT/Codex НЕ поддерживаются: нет публичного balance-эндпоинта.
- openrouter/openai-billing/litellm — адаптеры написаны по публичным докам API, живого теста не было (нет ключей); pulsehack протестирован e2e.
