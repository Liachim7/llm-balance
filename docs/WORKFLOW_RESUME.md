# Протокол продолжения разработки и передачи контекста (WORKFLOW_RESUME)

## Инструкция для агента при запуске этой сессии
1. **НЕ проводи опрос/интервью пользователя заново.** Требования уже собраны.
2. Прочитай для восстановления контекста:
   - `/home/liachim/projects/AGENTS.md`, `ENVIRONMENT.md`;
   - `ai-forge/Промты/PROMPT.md`;
   - `llm-balance-v1/AGENTS.md`;
   - `llm-balance-v1/docs/SPEC.md`, `PLAN.md`, `PROGRESS.md`, `SETUP.md`.
3. Проверь Git в `llm-balance-v1`: `git status`, `git log -n 3`.
4. Проект завершён и заморожен: правки — только по прямой команде пользователя.

---

## Текущий статус проекта
- **Путь к проекту:** `ai-forge/llm-balance/llm-balance-v1`
- **Название / суть проекта:** LLM Balance — мультипровайдерный монитор баланса LLM API для Noctalia Shell (виджет бара + панель).
- **Текущий этап по docs/PLAN.md:** v1 готов (v1.0.0, тег `v1`), проект заморожен.
- **Текущая точка остановки:** приёмка пользователем; возможные будущие адаптеры — только по запросу.
- **Команда проверки:** `noctalia plugins lint /home/liachim/.local/share/noctalia/plugins/llm-balance-v1` (0 ошибок, 0 предупреждений).
- **Команда запуска/обновления:** `noctalia msg plugin liachim/llm-balance:service all refresh`; панель — `noctalia msg panel-toggle liachim/llm-balance:panel`.
- **Git:** ветка `master`, HEAD `4d6229e`, тег `v1`, remote отсутствует.

## Ключевые архитектурные решения и ограничения (не нарушать!)
- Плагин `liachim/llm-balance` (plugin_api 43, Luau); код в `llm-balance/`: `providers.luau`, `service.luau`, `widget.luau`, `panel.luau`, `shared.luau`, `translations/`.
- Системная установка: `/home/liachim/.local/share/noctalia/plugins/llm-balance-v1/`; источник `llm-balance` (kind=path) в `~/.local/state/noctalia/settings.toml`.
- Виджет `liachim/llm-balance:balance` в `bar.top.start`; панель `liachim/llm-balance:panel`.
- Ключи API не коммитить и не логировать; хранилище — `~/.local/state/noctalia/plugins/data/liachim/llm-balance/keys.json` (0600).
- Провайдеры: pulsehack (e2e), openrouter/openai-billing/litellm (по докам, без живого теста); ChatGPT/Codex не поддерживаются.
- Авто-миграция из `data/liachim/pulsehack/keys.json` при пустом хранилище; старая копия `pulsehack-tokens-v1` удалена.
- Только локальные коммиты, без remote и `git push`; завершённая версия — тег `v1`.
- После изменений обновлять `docs/SPEC.md`, `docs/SETUP.md`, `docs/PROGRESS.md`, `README.md` и Report 06.

## История последних изменений
- 25.12.2026: проект `llm-balance` создан как форк `pulsehack-tokens` v2; коммиты `d502b21` → `7906490` → `c928c87` → `4d6229e`; тег `v1`; документация, Report 06, структура проекта и реестр оформлены.
