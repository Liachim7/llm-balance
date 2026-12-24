# LLM Balance

Noctalia Shell plugin (plugin_api 43, Luau) — multi-provider LLM API balance monitor.

Shows token/USD balance of API keys in the bar, with a detail panel.

## Providers
- **pulsehack** — `POST {base}/panel-api/key/check` (tokens; tested e2e)
- **openrouter** — `GET {base}/api/v1/key` (USD)
- **openai-billing** — `GET {base}/v1/dashboard/billing/{subscription,usage}` (USD; one-api/new-api proxies)
- **litellm** — `GET {base}/key/info?key=...` (USD)

ChatGPT/Codex subscriptions are NOT supported (no public balance endpoint).

## Features
- Multiple keys, all polled each cycle, per-key snapshots (stale data kept on errors, retry with backoff)
- Multi-instance widgets: per-instance `key_id` + `bar_mode` (pct/remaining/used/both)
- Panel: label-first overview, today stats, per-model usage, allowed models, summary, key manager (activate/pin/rename/remove)
- Auto-migration from the former `liachim/pulsehack` plugin data

Plugin id: `liachim/llm-balance` · Widget: `liachim/llm-balance:balance` · MIT license.
