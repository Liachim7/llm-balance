--!nonstrict
-- PulseHack Tokens — background polling service.
-- Fetches the key status from the PulseHack panel API and publishes a compact
-- snapshot into the plugin's shared state for the bar widget and panel.
-- Supports several saved keys with persisted switching and a pinned main key.

local shared = require("./shared.luau")
local providers = require("./providers.luau")

local STATE_DATA = "llmbalance.data"
local STATE_ERROR = "llmbalance.error"
local STATE_STATUS = "llmbalance.status"
local STATE_COMMAND = "llmbalance.command"
local STATE_KEYS = "llmbalance.keys"
local STATE_KEY_SAVED = "llmbalance.key_saved"
local STATE_ALL = "llmbalance.all"

local refresh_seconds = 60
local last_poll = 0
local pending = 0
local poll_gen = 0
local last_ok_at = 0
local last_error = nil
local force_poll = true
local consecutive_failures = 0
local next_retry_at = nil
local snapshots = {}

local store = { version = 1, keys = {}, active = nil, pinned = nil }

local function read_config()
  local secs = tonumber(noctalia.getConfig("refresh_seconds")) or 60
  if secs < 15 then
    secs = 15
  end
  refresh_seconds = math.floor(secs)
end

local function strip_quotes(v)
  local s = shared.trim(v)
  if #s >= 2 then
    local first = s:sub(1, 1)
    local last = s:sub(#s, #s)
    if (first == '"' and last == '"') or (first == "'" and last == "'") then
      return s:sub(2, #s - 1)
    end
  end
  return s
end

local function mask_key(raw)
  local v = strip_quotes(raw or "")
  if #v <= 14 then
    return v ~= "" and "…" or ""
  end
  return v:sub(1, 9) .. "…" .. v:sub(#v - 5)
end

local function data_dir()
  local dir = noctalia.pluginDataDir()
  if type(dir) ~= "string" or dir == "" then
    return nil
  end
  return dir
end

local function store_path()
  local dir = data_dir()
  if not dir then
    return nil
  end
  return dir .. "/keys.json"
end

local function legacy_key_path()
  local dir = data_dir()
  if not dir then
    return nil
  end
  return dir .. "/key"
end

local function read_key_from_file()
  local path = noctalia.getConfig("key_file")
  if type(path) ~= "string" or shared.trim(path) == "" then
    return nil
  end
  local expanded = noctalia.expandPath(shared.trim(path))
  local contents = noctalia.readFile(expanded)
  if type(contents) ~= "string" then
    return nil
  end
  local wanted = noctalia.getConfig("key_name")
  if type(wanted) ~= "string" or shared.trim(wanted) == "" then
    wanted = "PULSEHACK_50M_API_KEY"
  end
  wanted = shared.trim(wanted)
  for line in contents:gmatch("[^\r\n]+") do
    local name, value = line:match("^%s*export%s+([%w_]+)%s*=%s*(.-)%s*$")
    if not name then
      name, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    end
    if name == wanted and value and value ~= "" then
      local v = strip_quotes(value)
      if v ~= "" then
        return v
      end
    end
  end
  return nil
end

local function find_key(id)
  if type(id) ~= "string" or id == "" then
    return nil
  end
  for _, item in ipairs(store.keys) do
    if item.id == id then
      return item
    end
  end
  return nil
end

local function save_store()
  local path = store_path()
  if not path then
    return false
  end
  local body, enc_err = noctalia.json.encode(store, true)
  if not body then
    return false
  end
  local ok = noctalia.writeFile(path, body .. "\n")
  return ok == true
end

local function load_store()
  local path = store_path()
  local loaded = nil
  if path then
    local contents = noctalia.readFile(path)
    if type(contents) == "string" and contents ~= "" then
      local decoded = noctalia.json.decode(contents)
      if type(decoded) == "table" then
        loaded = decoded
      end
    end
  end
  local changed = false
  if type(loaded) == "table" then
    store.keys = {}
    if type(loaded.keys) == "table" then
      for _, item in ipairs(loaded.keys) do
        if type(item) == "table" and type(item.key) == "string" and item.key ~= "" then
          table.insert(store.keys, {
            id = type(item.id) == "string" and item.id or tostring(#store.keys + 1),
            label = type(item.label) == "string" and item.label or "",
            key = strip_quotes(item.key),
            added_at = tonumber(item.added_at) or os.time(),
            last_ok_at = tonumber(item.last_ok_at),
            last_error = type(item.last_error) == "string" and item.last_error or nil,
            package_name = type(item.package_name) == "string" and item.package_name or nil,
            used_pct = tonumber(item.used_pct),
            provider = type(item.provider) == "string" and item.provider or "pulsehack",
            base_url = type(item.base_url) == "string" and item.base_url or nil,
          })
        end
      end
    end
    store.active = type(loaded.active) == "string" and loaded.active or nil
    store.pinned = type(loaded.pinned) == "string" and loaded.pinned or nil
    if store.active and not find_key(store.active) then
      store.active = nil
      changed = true
    end
    if store.pinned and not find_key(store.pinned) then
      store.pinned = nil
      changed = true
    end
  end
  if #store.keys == 0 then
    local legacy = legacy_key_path()
    if legacy then
      local contents = noctalia.readFile(legacy)
      if type(contents) == "string" and strip_quotes(contents) ~= "" then
        local v = strip_quotes(contents)
        table.insert(store.keys, {
          id = "main",
          label = "PulseHack 50M",
          key = v,
          added_at = os.time(),
        })
        store.active = "main"
        store.pinned = "main"
        if legacy then
          noctalia.removeFile(legacy)
        end
        changed = true
      end
    end
  end
  -- migrate from the old pulsehack plugin data dir
  if #store.keys == 0 then
    local dir = data_dir()
    if dir then
      local old = noctalia.readFile(dir .. "/../pulsehack/keys.json")
      if type(old) == "string" and old ~= "" then
        local decoded = noctalia.json.decode(old)
        if type(decoded) == "table" and type(decoded.keys) == "table" then
          for _, item in ipairs(decoded.keys) do
            if type(item) == "table" and type(item.key) == "string" and item.key ~= "" then
              table.insert(store.keys, {
                id = type(item.id) == "string" and item.id or tostring(#store.keys + 1),
                label = type(item.label) == "string" and item.label or "",
                key = strip_quotes(item.key),
                added_at = tonumber(item.added_at) or os.time(),
                last_ok_at = tonumber(item.last_ok_at),
                last_error = type(item.last_error) == "string" and item.last_error or nil,
                package_name = type(item.package_name) == "string" and item.package_name or nil,
                used_pct = tonumber(item.used_pct),
                provider = "pulsehack",
              })
            end
          end
          if type(decoded.active) == "string" then
            store.active = decoded.active
          end
          if type(decoded.pinned) == "string" then
            store.pinned = decoded.pinned
          end
          if #store.keys > 0 then
            changed = true
          end
        end
      end
    end
  end
  if not store.active then
    store.active = store.pinned
    if not store.active and #store.keys > 0 then
      store.active = store.keys[1].id
    end
    changed = true
  end
  if not store.pinned and store.active then
    store.pinned = store.active
    changed = true
  end
  if changed then
    save_store()
  end
end

local function add_key(raw, label, provider, base_url)
  local v = strip_quotes(raw or "")
  if v == "" then
    return nil
  end
  for _, item in ipairs(store.keys) do
    if item.key == v then
      if type(label) == "string" and shared.trim(label) ~= "" then
        item.label = shared.trim(label)
      end
      store.active = item.id
      return item
    end
  end
  local id = tostring(os.time())
  local n = 1
  while find_key(id) do
    n = n + 1
    id = tostring(os.time()) .. "-" .. tostring(n)
  end
  local display = type(label) == "string" and shared.trim(label) or ""
  if display == "" then
    display = mask_key(v)
  end
  local item = {
    id = id,
    label = display,
    key = v,
    added_at = os.time(),
    provider = providers.exists(provider) and provider or "pulsehack",
    base_url = type(base_url) == "string" and base_url ~= "" and base_url or nil,
  }
  table.insert(store.keys, item)
  store.active = id
  return item
end

local function remove_key(id)
  local kept = {}
  local removed = false
  for _, item in ipairs(store.keys) do
    if item.id == id then
      removed = true
    else
      table.insert(kept, item)
    end
  end
  store.keys = kept
  if not removed then
    return false
  end
  if store.pinned == id then
    store.pinned = store.active ~= id and store.active or nil
  end
  if store.active == id then
    store.active = store.pinned
    if not store.active and #store.keys > 0 then
      store.active = store.keys[1].id
    end
  end
  if store.pinned and not find_key(store.pinned) then
    store.pinned = store.active
  end
  return true
end

local function active_key_entry()
  local item = find_key(store.active)
  if item then
    return item
  end
  return find_key(store.pinned)
end

local function publish_keys()
  local items = {}
  for _, item in ipairs(store.keys) do
    table.insert(items, {
      id = item.id,
      label = item.label ~= "" and item.label or mask_key(item.key),
      masked = mask_key(item.key),
      active = item.id == store.active,
      pinned = item.id == store.pinned,
      added_at = item.added_at,
      last_ok_at = item.last_ok_at,
      last_error = item.last_error and shared.redact(item.last_error) or nil,
      package_name = item.package_name,
      used_pct = item.used_pct,
      provider = item.provider or "pulsehack",
    })
  end
  noctalia.state.set(STATE_KEYS, {
    items = items,
    active = store.active,
    pinned = store.pinned,
    has_file_fallback = read_key_from_file() ~= nil,
  })
  noctalia.state.set(STATE_KEY_SAVED, #store.keys > 0 and os.time() or nil)
end

local function publish_status()
  noctalia.state.set(STATE_STATUS, {
    loading = pending > 0,
    last_ok_at = last_ok_at,
    error = last_error,
    retry_in = next_retry_at and math.max(next_retry_at - os.time(), 0) or nil,
  })
end

local function fail(message)
  last_error = shared.redact(message or "error")
  noctalia.state.set(STATE_ERROR, last_error)
  publish_status()
end

local function build_snapshot(fields, entry)
  local snapshot = providers.normalize(fields, nil)
  snapshot.label = entry and tostring(entry.label or "") or ""
  snapshot.fetched_at = os.time()
  return snapshot
end

local function record_result(entry, ok, detail)
  if not entry or entry.id == "__file__" then
    return
  end
  if ok then
    entry.last_ok_at = os.time()
    entry.last_error = nil
    entry.package_name = detail.package_name
    entry.used_pct = detail.used_pct
  else
    entry.last_error = shared.redact(detail)
  end
  save_store()
  publish_keys()
end

local function schedule_retry()
  consecutive_failures = consecutive_failures + 1
  local delay = math.min(3 * 2 ^ (consecutive_failures - 1), refresh_seconds)
  next_retry_at = os.time() + delay
end

local function publish_all()
  local items = {}
  for id, snap in pairs(snapshots) do
    local copy = {}
    for k, v in pairs(snap) do
      copy[k] = v
    end
    copy.id = id
    table.insert(items, copy)
  end
  noctalia.state.set(STATE_ALL, {
    items = items,
    fetched_at = os.time(),
  })
end

local function poll_cycle()
  poll_gen = poll_gen + 1
  pending = 0
  last_poll = os.time()
  force_poll = false
  local targets = {}
  for _, item in ipairs(store.keys) do
    if item.key and item.key ~= "" then
      table.insert(targets, item)
    end
  end
  if #targets == 0 then
    local file_key = read_key_from_file()
    if file_key and file_key ~= "" then
      table.insert(targets, { id = "__file__", label = "key_file", key = file_key })
    end
  end
  if #targets == 0 then
    snapshots = {}
    publish_all()
    noctalia.state.set(STATE_DATA, nil)
    last_error = "no_key"
    noctalia.state.set(STATE_ERROR, last_error)
    schedule_retry()
    publish_status()
    return
  end
  local api_url = noctalia.getConfig("api_url")
  if type(api_url) ~= "string" then
    api_url = nil
  end
  local active_entry = active_key_entry()
  local active_id = active_entry and active_entry.id or nil
  if not active_id and #targets == 1 then
    active_id = targets[1].id
  end
  local gen = poll_gen
  pending = #targets
  publish_status()
  local function on_key_done(entry, result)
    if gen ~= poll_gen then
      return
    end
    pending = math.max(pending - 1, 0)
    local current = find_key(entry.id)
    if result.ok then
      local snapshot = build_snapshot(result.fields, entry)
      snapshots[entry.id] = snapshot
      record_result(current, true, snapshot)
      if entry.id == active_id then
        last_error = nil
        consecutive_failures = 0
        next_retry_at = nil
        last_ok_at = os.time()
        noctalia.state.set(STATE_ERROR, nil)
        noctalia.state.set(STATE_DATA, snapshot)
      end
    else
      local msg = shared.redact(result.error)
      local prev = snapshots[entry.id]
      if type(prev) == "table" then
        prev.error = msg
        prev.fetched_at = os.time()
      else
        snapshots[entry.id] = { error = msg, fetched_at = os.time() }
      end
      record_result(current, false, msg)
      if entry.id == active_id then
        last_error = msg
        noctalia.state.set(STATE_ERROR, msg)
      end
    end
    publish_all()
    publish_status()
    if pending == 0 and active_id then
      local active_snap = snapshots[active_id]
      if type(active_snap) == "table" and active_snap.error then
        schedule_retry()
        publish_status()
      end
    end
  end
  local function run_steps(entry, adapter, steps, cb)
    local results = {}
    local function finish_err(err)
      cb(entry, { ok = false, error = err })
    end
    local function run_next(i)
      if gen ~= poll_gen then
        return
      end
      if i > #steps then
        local fields, perr = adapter.parse(results)
        if type(fields) ~= "table" then
          finish_err(tostring(perr or "parse failed"))
        else
          cb(entry, { ok = true, fields = fields })
        end
        return
      end
      local step = steps[i]
      local opts = {
        url = shared.trim(step.url),
        method = step.method or "GET",
        headers = step.headers or {},
      }
      if step.body ~= nil then
        local body, enc_err = noctalia.json.encode(step.body)
        if not body then
          finish_err("encode: " .. tostring(enc_err))
          return
        end
        opts.body = body
      end
      local started = noctalia.http(opts, function(res)
        if gen ~= poll_gen then
          return
        end
        if not res.ok then
          finish_err("network error")
          return
        end
        local decoded = noctalia.json.decode(res.body or "")
        if type(decoded) ~= "table" then
          if res.status ~= 200 then
            finish_err("HTTP " .. tostring(res.status))
          else
            finish_err("invalid response")
          end
          return
        end
        if res.status >= 400 then
          local msg = decoded.error or decoded.message
          if type(msg) == "table" then
            msg = msg.message
          end
          finish_err(tostring(msg or ("HTTP " .. tostring(res.status))))
          return
        end
        table.insert(results, decoded)
        run_next(i + 1)
      end)
      if not started then
        finish_err("request not started")
      end
    end
    run_next(1)
  end
  for _, entry in ipairs(targets) do
    if not providers.exists(entry.provider) then
      on_key_done(entry, { ok = false, error = "unknown provider" })
    else
      local adapter = providers.get(entry.provider)
      local steps, build_err = adapter.build(entry.key, entry.base_url, api_url)
      if type(steps) ~= "table" then
        on_key_done(entry, { ok = false, error = tostring(build_err or "build failed") })
      else
        run_steps(entry, adapter, steps, on_key_done)
      end
    end
  end
end

local function request_refresh()
  force_poll = true
  poll_cycle()
end

noctalia.state.watch(STATE_COMMAND, function(cmd)
  if type(cmd) ~= "table" then
    return
  end
  local action = cmd.action
  if action == "refresh" then
    request_refresh()
  elseif action == "save_key" or action == "add_key" then
    local item = add_key(cmd.key, cmd.label, cmd.provider, cmd.base_url)
    if item then
      save_store()
      publish_keys()
      request_refresh()
    else
      fail("save_key_failed")
    end
  elseif action == "set_active" then
    local item = find_key(cmd.id)
    if item then
      store.active = item.id
      save_store()
      publish_keys()
      local snap = snapshots[item.id]
      if type(snap) == "table" and not snap.error then
        noctalia.state.set(STATE_DATA, snap)
      end
      request_refresh()
    end
  elseif action == "pin_key" then
    local item = find_key(cmd.id)
    if item then
      if store.pinned == item.id then
        store.pinned = nil
      else
        store.pinned = item.id
        store.active = item.id
      end
      save_store()
      publish_keys()
      request_refresh()
    end
  elseif action == "rename_key" then
    local item = find_key(cmd.id)
    local label = shared.trim(tostring(cmd.label or ""))
    if item and label ~= "" then
      item.label = label
      save_store()
      publish_keys()
      local snap = snapshots[item.id]
      if type(snap) == "table" and not snap.error then
        snap.label = label
        publish_all()
        if store.active == item.id then
          noctalia.state.set(STATE_DATA, snap)
        end
      end
    end
  elseif action == "remove_key" then
    if remove_key(cmd.id) then
      snapshots[cmd.id] = nil
      publish_all()
      save_store()
      publish_keys()
      request_refresh()
    end
  elseif action == "clear_key" then
    store.keys = {}
    store.active = nil
    store.pinned = nil
    snapshots = {}
    local legacy = legacy_key_path()
    if legacy then
      noctalia.removeFile(legacy)
    end
    save_store()
    publish_all()
    noctalia.state.set(STATE_DATA, nil)
    publish_keys()
    request_refresh()
  end
end)

function onConfigChanged()
  read_config()
  request_refresh()
end

function onEnable()
  read_config()
  request_refresh()
end

function onIpc(event, payload)
  if event == "refresh" then
    request_refresh()
  elseif event == "add_key" then
    local item = add_key(payload, "old test key")
    if item then
      save_store()
      publish_keys()
      request_refresh()
    end
  elseif event == "set_active" or event == "pin_key" or event == "remove_key" then
    local id = tostring(payload or "")
    if event == "set_active" then
      local item = find_key(id)
      if item then
        store.active = item.id
        save_store()
        publish_keys()
        request_refresh()
      end
    elseif event == "pin_key" then
      local item = find_key(id)
      if item then
        if store.pinned == item.id then
          store.pinned = nil
        else
          store.pinned = item.id
          store.active = item.id
        end
        save_store()
        publish_keys()
        request_refresh()
      end
    elseif event == "remove_key" then
      if remove_key(id) then
        snapshots[id] = nil
        publish_all()
        save_store()
        publish_keys()
        request_refresh()
      end
    end
  end
end

function update()
  local now = os.time()
  if force_poll or (now - last_poll) >= refresh_seconds then
    poll_cycle()
  elseif last_error ~= nil and next_retry_at ~= nil and now >= next_retry_at then
    poll_cycle()
  end
end

read_config()
noctalia.setUpdateInterval(1000)
load_store()
publish_status()
publish_keys()
poll_cycle()
