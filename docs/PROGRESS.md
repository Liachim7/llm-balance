# LLM Balance — прогресс

## Итерация 1 (v1.0.0, master)

Коммиты: d502b21 (порт из pulsehack-tokens v2, 284117b) → 7906490 (providers: multi-provider core, per-key provider+base_url, usd, стейты llmbalance.*) → c928c87 (panel/widget/plugin: provider select + base_url форма, usd форматирование, id liachim/llm-balance, i18n) → docs (SPEC/SETUP/PLAN/PROGRESS/README/catalog).

### Сделано
- Универсализация: 4 адаптера провайдеров (pulsehack токены; openrouter/openai-billing/litellm USD), per-key provider+base_url, нормализованные снимки с unit.
- Смена id: liachim/pulsehack → liachim/llm-balance; авто-миграция ключей из старого keys.json (проверена: ключ 1798151120 'PulseHack' переехал, работает).
- Унаследовано из pulsehack-tokens v2: multi-key опрос со stale-снимками, retry backoff, rename, multi-instance key_id/bar_mode, секция allowed models, сводка.

### Тесты (живые)
- `noctalia plugins lint` → 0 errors 0 warnings.
- Миграция: keys.json новый, 1 ключ pulsehack, last_ok_at обновляется.
- E2E pulsehack: данные реального ключа опрашиваются через providers-конвейер.
- Ошибка: фейковый ключ (sk-test-fake-999) → «Ключ не найден. Проверьте правильность ввода.» без утечки ключа; реальный ключ продолжал обновляться; после remove_key — чисто.
- Виджет: `noctalia msg plugin liachim/llm-balance:balance all refresh` → dispatched 1.
- Старая копия pulsehack-tokens-v1 удалена; в ~/~local/share/noctalia/plugins/ только llm-balance-v1.

### Без живого теста
- openrouter / openai-billing / litellm (нет ключей) — адаптеры по публичным докам API.
- ChatGPT/Codex подписки — не поддерживаются (нет публичного balance-эндпоинта), отражено в docs.
