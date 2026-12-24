# LLM Balance (Noctalia plugin)

Универсальный монитор баланса LLM API для Noctalia Shell: виджет в баре + панель.
Форк/эволюция плагина PulseHack Tokens v2 (`ai-forge/pulsehack-tokens`, репо `Liachim7/pulsehack-tokens`), переписанный под любых провайдеров.

## Возможности v1

- **Multi-provider**: адаптеры `pulsehack`, `openrouter`, `openai-billing` (one-api/new-api/прокси с `/v1/dashboard/billing/*`), `litellm`. Valuta: токены или USD — единый UI.
- **Multi-key**: опрос ВСЕХ сохранённых ключей каждый цикл; per-key снапшоты (stale-данные при ошибке), сводка по всем ключам в панели.
- **Multi-instance**: несколько виджетов в баре — per-instance настройка `key_id` показывает конкретный ключ; `bar_mode` (pct/remaining/used/both) тоже per-instance.
- Retry с backoff при ошибках сети, сброс при успехе; label-переименование ключей; быстрые IPC-команды.
- АВТО-МИГРАЦИЯ из старого плагина `liachim/pulsehack` (keys.json импортируется, provider=pulsehack).

## Ограничения (честно)

- Подписки **ChatGPT/Codex не поддерживаются**: у них нет публичного balance-эндпоинта, polling невозможен.
- Адаптеры `openrouter`/`openai-billing`/`litellm` написаны по докам API, живой тест не проводился (нет ключей). `pulsehack` протестирован end-to-end.

## Установка

Из GitHub (рекомендуется):

```bash
git clone https://github.com/Liachim7/llm-balance.git /tmp/llm-balance
cp -r /tmp/llm-balance/llm-balance/ ~/.local/share/noctalia/plugins/llm-balance-v1/
```

Либо из локальной копии проекта:

```bash
cp -r llm-balance/ ~/.local/share/noctalia/plugins/llm-balance-v1/
noctalia plugins lint ~/.local/share/noctalia/plugins/llm-balance-v1
# settings.toml: [[plugins.source]] path="~/.local/share/noctalia/plugins/llm-balance-v1" name="llm-balance"
# bar.top.start += "liachim/llm-balance:balance"; [plugins] enabled=["liachim/llm-balance"]
```

Подробности — `docs/SETUP.md`, архитектура — `docs/SPEC.md`, прогресс — `docs/PROGRESS.md`.

## Структура

```
llm-balance/          # код плагина (plugin.toml, service/widget/panel/shared/providers.luau, translations/)
docs/                 # SPEC, SETUP, PLAN, PROGRESS
catalog.toml          # каталог источника
```

Лицензия MIT. Ключи API не коммитятся и не логируются (redact).
