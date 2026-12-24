# AGENTS.md

Правила проекта llm-balance (дополняют глобальные правила из `/home/liachim/projects/AGENTS.md`).

- Проект завершён и заморожен; плагин перенесён в систему: `/home/liachim/.local/share/noctalia/plugins/llm-balance-v1/` (копия `llm-balance/`, `catalog.toml`, `docs/`, `README.md`, `AGENTS.md`), источник Noctalia `llm-balance` указывает туда.
- Код плагина: `llm-balance/{plugin.toml,service.luau,providers.luau,widget.luau,panel.luau,shared.luau,translations/}`; каталог источника — `catalog.toml`.
- Проверка: `noctalia plugins lint /home/liachim/.local/share/noctalia/plugins/llm-balance-v1` — должно быть 0 ошибок и 0 предупреждений.
- API-ключи не коммитить, не печатать в чат/логи и не класть в файлы проекта; сохранённые ключи хранятся только в `~/.local/state/noctalia/plugins/data/liachim/llm-balance/keys.json` (0600).
- Актуальная реализация — `llm-balance/` (форк pulsehack-tokens v2; старый проект `ai-forge/pulsehack-tokens` заморожен на v2).
- Провайдеры: pulsehack (e2e протестирован), openrouter/openai-billing/litellm (без живого теста — нет ключей). Подписки ChatGPT/Codex не поддерживаются.
- Виджет `liachim/llm-balance:balance` установлен в `bar.top.start`; при обновлении документации проверять фактическое состояние `~/.local/state/noctalia/settings.toml`.
- Коммиты локальные, без remote и `git push` без явного разрешения; завершённая версия фиксируется тегом `v1`.
- После изменений обновлять `docs/SPEC.md`, `docs/SETUP.md`, `docs/PROGRESS.md`, `README.md`.
