# PulseHack Tokens

Noctalia bar widget and panel showing PulseHack token balance and usage (`liachim/pulsehack`, version 2.0.0).

- Bar widget (`liachim/pulsehack:pulsehack-tokens`): used percent (or remaining/used tokens), left click opens the panel, middle click refreshes; per-instance `key_id` setting shows a specific key instead of the active one, so several widget instances can be placed on the bar (see `docs/SETUP.md`); on network errors the last snapshot is kept (stale) and the glyph turns error-colored.
- Panel (`liachim/pulsehack:panel`): header is the key label (package secondary), square cards (`radius = 0`) with the remaining/used/total tokens, progress bar, 24h traffic, usage by model, allowed models card, recent requests, all-keys summary (2+ keys), and an API keys card at the bottom: list of keys with per-key snapshot data (label, masked key, package, remaining/percent or error, "main"/"active" badges; switch, rename, pin/unpin and remove buttons), add-key row (key password field, optional label field, **Add** button) and the file-fallback source label; footer shows "stale" and "retry in N s" while an error persists.
- Service (`liachim/pulsehack:service`): polls `POST https://pulsehack.ru/panel-api/key/check` for **all saved keys** every `refresh_seconds` (default 60 s, minimum 15 s) in parallel; on failures retries quickly with exponential backoff (`min(3·2^n, refresh_seconds)`) and resets the counter on success; `set_active` triggers an immediate re-poll.

## API keys

Keys are never stored in `settings.toml` or logged. Multiple keys are persisted in `~/.local/state/noctalia/plugins/data/liachim/pulsehack/keys.json` (file `0600`, directory `0700`):

- `active` — the key currently polled; clicking switch saves it;
- `pinned` — the main key; pinning also makes it active, unpinning clears the pin;
- a legacy single-key file `.../pulsehack/key` is migrated to item `id="main"` (`PulseHack 50M`, active + pinned) and removed;
- when no keys are saved, the key is read from `key_file` (`~/.config/litellm/env`) under `key_name` (`PULSEHACK_50M_API_KEY`).

Panel actions go through `noctalia.state` command `pulsehack.command`: `refresh`, `save_key`/`add_key` (`key`, optional `label`), `set_active` (`id`, immediate re-poll), `rename_key` (`id`, `label`), `pin_key` (`id`), `remove_key` (`id`), `clear_key`. Published states: `pulsehack.data` (active key snapshot incl. `label`, `allowed_models`, `unlimited`), `pulsehack.all` (`{items=[{id, ...snapshot | {error, fetched_at}}]}` — per-key snapshots), `pulsehack.keys` (`items`, `active`, `pinned`, `has_file_fallback`), `pulsehack.status` (`{loading, last_ok_at, error, retry_in}`), `pulsehack.key_saved` (timestamp when keys exist, else `nil`).
