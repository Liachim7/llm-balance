# LLM Balance — план

## v1 (готово)

1. Порт из pulsehack-tokens v2 (284117b) → новый проект `llm-balance-v1`.
2. providers.luau: адаптеры pulsehack / openrouter / openai-billing / litellm, unit tokens|usd, normalize.
3. service: per-key provider+base_url, run_steps, стейты `llmbalance.*`, retry backoff, авто-миграция из pulsehack.
4. UI: provider-кнопки + base_url в панели, fmt_amount по unit, стейты и id `liachim/llm-balance`.
5. Установка, миграция ключей, живые тесты (pulsehack e2e, фейковый ключ → ошибка без утечки).
6. Документация (SPEC/SETUP/PROGRESS/README).

## Будущее (не планируется)

- Живые тесты openrouter/openai-billing/litellm при появлении ключей.
- Возможные новые адаптеры по запросу.
