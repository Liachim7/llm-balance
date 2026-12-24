--!nonstrict
-- LLM Balance — details panel.
-- Overview of remaining/used tokens, today's traffic, usage by model and the
-- most recent requests. Also manages saved keys: add, switch, pin, rename
-- and remove, with the selection persisted by the service.

local shared = require("./shared.luau")

local STATE_DATA = "llmbalance.data"
local STATE_ERROR = "llmbalance.error"
local STATE_STATUS = "llmbalance.status"
local STATE_COMMAND = "llmbalance.command"
local STATE_KEYS = "llmbalance.keys"
local STATE_ALL = "llmbalance.all"

local data = nil
local error_text = nil
local status = nil
local keys_state = nil
local all_state = nil

local render -- forward declaration, assigned below (input handlers reference it)

local CARD = {
  gap = 6,
  padding = 12,
  radius = 0,
  fill = "surface_container",
  border = "outline_variant/0.18",
  borderWidth = 1,
}

local function section_title(text)
  return ui.label({
    text = text,
    fontSize = 12,
    fontWeight = "semibold",
    color = "on_surface_variant",
  })
end

local function stat_row(label, value, color)
  return ui.row({ align = "center", justify = "space_between", gap = 8 }, {
    ui.label({ text = label, color = "on_surface_variant" }),
    ui.label({ text = value, fontWeight = "medium", color = color or "on_surface" }),
  })
end

local function refresh()
  noctalia.state.set(STATE_COMMAND, { action = "refresh" })
end

local function close_panel()
  panel.close()
end

local function build_overview()
  local pct = tonumber(data.used_pct) or 0
  local ratio = pct / 100
  if ratio < 0 then
    ratio = 0
  elseif ratio > 1 then
    ratio = 1
  end
  local bar_fill = "primary"
  if pct >= 90 then
    bar_fill = "error"
  elseif pct >= 75 then
    bar_fill = "tertiary"
  end

  local children = {
    ui.row({ align = "center", justify = "space_between", gap = 8, fill = true }, {
      ui.label({
        text = (data.label ~= nil and data.label ~= "")
          and data.label
          or (data.package_name ~= "" and data.package_name or noctalia.tr("panel.title")),
        fontSize = 15,
        fontWeight = "bold",
        color = "on_surface",
        flexGrow = 1,
      }),
      ui.label({
        text = noctalia.tr("status.active"),
        fontSize = 11,
        fontWeight = "medium",
        color = "primary",
      }),
    }),
    ui.row({ align = "baseline", justify = "space_between", gap = 8, fill = true }, {
      ui.label({
        text = shared.fmt_amount(data.remain_tokens, data.unit),
        fontSize = 26,
        fontWeight = "bold",
        color = "primary",
        flexGrow = 1,
      }),
      ui.label({
        text = noctalia.tr("panel.remaining"),
        fontSize = 12,
        color = "on_surface_variant",
      }),
    }),
    ui.progress({
      progress = ratio,
      fill = bar_fill,
      track = "on_surface/0.12",
      height = 8,
      radius = 0,
      width = 400,
    }),
    ui.row({ align = "center", justify = "space_between", gap = 8, fill = true }, {
      ui.label({
        text = string.format("%s %s", noctalia.tr("panel.used_short"), shared.format_percent(pct)),
        fontSize = 12,
        color = "on_surface_variant",
      }),
      ui.label({
        text = string.format("%s / %s", shared.fmt_amount(data.used_tokens, data.unit), shared.fmt_amount(data.total_tokens, data.unit)),
        fontSize = 12,
        color = "on_surface_variant",
      }),
    }),
    ui.row({ align = "center", justify = "space_between", gap = 8, fill = true }, {
      ui.label({
        text = string.format("%s · %s",
          data.package_name ~= "" and data.package_name or "—",
          data.name ~= "" and data.name or "—"),
        fontSize = 11,
        color = "on_surface_variant",
        flexGrow = 1,
      }),
      ui.label({
        text = data.key_masked ~= "" and data.key_masked or "",
        fontSize = 11,
        color = "on_surface_variant",
      }),
    }),
  }
  return ui.column(CARD, children)
end

local function build_today()
  local card = ui.column(CARD, {
    section_title(noctalia.tr("panel.today")),
    stat_row(noctalia.tr("panel.tokens_24h"), shared.format_tokens(data.tokens_24h)),
    stat_row(noctalia.tr("panel.requests_24h"), tostring(data.requests_24h)),
    stat_row(noctalia.tr("panel.requests_total"), tostring(data.requests)),
    stat_row(noctalia.tr("panel.prompt_tokens"), shared.format_tokens(data.prompt_tokens)),
    stat_row(noctalia.tr("panel.completion_tokens"), shared.format_tokens(data.completion_tokens)),
  })
  return card
end

local function build_models()
  local rows = { section_title(noctalia.tr("panel.by_model")) }
  local models = type(data.by_model) == "table" and data.by_model or {}
  if #models == 0 then
    table.insert(rows, ui.label({
      text = noctalia.tr("panel.no_data"),
      fontSize = 12,
      color = "on_surface_variant",
    }))
  else
    for _, item in ipairs(models) do
      table.insert(rows, ui.row({
        align = "center",
        justify = "space_between",
        gap = 8,
        fill = true,
      }, {
        ui.label({
          text = item.model ~= "" and item.model or "—",
          fontSize = 12,
          fontWeight = "medium",
          color = "on_surface",
          flexGrow = 1,
        }),
        ui.label({
          text = string.format("%s · %d", shared.format_tokens(item.tokens), item.requests),
          fontSize = 12,
          color = "on_surface_variant",
        }),
      }))
    end
  end
  return ui.column(CARD, rows)
end

local function build_recent()
  local rows = { section_title(noctalia.tr("panel.recent")) }
  local logs = type(data.recent_logs) == "table" and data.recent_logs or {}
  if #logs == 0 then
    table.insert(rows, ui.label({
      text = noctalia.tr("panel.no_data"),
      fontSize = 12,
      color = "on_surface_variant",
    }))
  else
    local shown = 0
    for _, item in ipairs(logs) do
      if shown >= 8 then
        break
      end
      shown = shown + 1
      local left = string.format("%s  %s", shared.format_clock(item.created_at), item.model or "—")
      local right = string.format("%s · %s", shared.format_tokens(item.tokens), shared.format_ago(item.created_at))
      table.insert(rows, ui.row({
        align = "center",
        justify = "space_between",
        gap = 8,
        fill = true,
      }, {
        ui.label({
          text = left,
          fontSize = 12,
          color = "on_surface",
          flexGrow = 1,
        }),
        ui.label({
          text = right,
          fontSize = 12,
          color = "on_surface_variant",
        }),
      }))
    end
  end
  return ui.column(CARD, rows)
end

local function find_snapshot(id)
  local items = type(all_state) == "table" and type(all_state.items) == "table" and all_state.items or {}
  for _, snap in ipairs(items) do
    if type(snap) == "table" and snap.id == id then
      return snap
    end
  end
  return nil
end

local function build_allowed_models()
  local allowed = type(data.allowed_models) == "table" and data.allowed_models or {}
  local usage = {}
  local models = type(data.by_model) == "table" and data.by_model or {}
  for _, item in ipairs(models) do
    if type(item) == "table" and item.model then
      usage[item.model] = item
    end
  end
  local rows = { section_title(noctalia.tr("panel.allowed_models")) }
  if #allowed == 0 then
    table.insert(rows, ui.label({
      text = noctalia.tr("panel.no_data"),
      fontSize = 12,
      color = "on_surface_variant",
    }))
  else
    for _, m in ipairs(allowed) do
      local u = usage[m]
      local right = u and string.format("%s · %d", shared.format_tokens(u.tokens), u.requests) or "—"
      table.insert(rows, ui.row({
        align = "center",
        justify = "space_between",
        gap = 8,
        fill = true,
      }, {
        ui.label({
          text = tostring(m),
          fontSize = 12,
          fontWeight = "medium",
          color = "on_surface",
          flexGrow = 1,
        }),
        ui.label({
          text = right,
          fontSize = 12,
          color = "on_surface_variant",
        }),
      }))
    end
  end
  return ui.column(CARD, rows)
end

local function build_summary()
  local items = type(all_state) == "table" and type(all_state.items) == "table" and all_state.items or {}
  if #items < 2 then
    return nil
  end
  local remaining = 0
  local used = 0
  local errors = 0
  local unlimited = false
  for _, snap in ipairs(items) do
    if type(snap) == "table" then
      if snap.error then
        errors = errors + 1
      else
        remaining = remaining + (tonumber(snap.remain_tokens) or 0)
        used = used + (tonumber(snap.used_tokens) or 0)
        if snap.unlimited == true then
          unlimited = true
        end
      end
    end
  end
  local rows = {
    section_title(noctalia.tr("panel.summary")),
    stat_row(noctalia.tr("panel.summary_keys"), string.format("%d / %d", #items - errors, #items)),
    stat_row(noctalia.tr("panel.summary_remaining"), unlimited and noctalia.tr("panel.unlimited") or shared.format_tokens(remaining)),
    stat_row(noctalia.tr("panel.summary_used"), shared.format_tokens(used)),
  }
  if errors > 0 then
    table.insert(rows, stat_row(noctalia.tr("panel.summary_errors"), tostring(errors), "error"))
  end
  return ui.column(CARD, rows)
end

local key_input = ""
local key_label_input = ""
local key_input_gen = 0
local save_hint = ""
local rename_id = nil
local rename_input = ""
local rename_gen = 0
local key_provider = "pulsehack"
local key_base_url = ""

local function send_key_command(payload)
  noctalia.state.set(STATE_COMMAND, payload)
end

local function on_key_change(text)
  key_input = text or ""
  if save_hint ~= "" then
    save_hint = ""
    render()
  end
end

local function on_label_change(text)
  key_label_input = text or ""
end

local function on_base_url_change(text)
  key_base_url = text or ""
end

local function select_provider(pid)
  return function()
    key_provider = pid
    render()
  end
end

local function add_key()
  local v = shared.trim(key_input)
  if v == "" then
    save_hint = noctalia.tr("panel.key_empty")
    render()
    return
  end
  send_key_command({
    action = "add_key",
    key = v,
    label = shared.trim(key_label_input),
    provider = key_provider,
    base_url = shared.trim(key_base_url),
  })
  key_input = ""
  key_label_input = ""
  key_base_url = ""
  save_hint = ""
  key_input_gen = key_input_gen + 1
  render()
end

local function on_key_submit(text)
  key_input = text or key_input
  add_key()
end

local function select_key(id)
  return function()
    send_key_command({ action = "set_active", id = id })
  end
end

local function pin_key(id)
  return function()
    send_key_command({ action = "pin_key", id = id })
  end
end

local function remove_key(id)
  return function()
    send_key_command({ action = "remove_key", id = id })
  end
end

local function start_rename(id, label)
  return function()
    rename_id = id
    rename_input = label or ""
    rename_gen = rename_gen + 1
    render()
  end
end

local function apply_rename(id)
  local label = shared.trim(rename_input)
  if label ~= "" then
    send_key_command({ action = "rename_key", id = id, label = label })
  end
  rename_id = nil
  rename_input = ""
  render()
end

local function on_rename_change(text)
  rename_input = text or ""
end

local function on_rename_submit(text)
  rename_input = text or rename_input
  if rename_id then
    apply_rename(rename_id)
  end
end

local function build_key_row(item)
  if rename_id == item.id then
    -- Inline rename mode: input + confirm/cancel replace the row content.
    return ui.row({
      align = "center",
      gap = 8,
      fill = true,
      paddingH = 8,
      paddingV = 6,
      radius = 0,
      fill = item.active and "surface_container_high" or "surface_container",
      border = item.active and "primary/0.45" or "outline_variant/0.14",
      borderWidth = 1,
    }, {
      ui.input({
        key = "rename_input_" .. tostring(rename_gen),
        placeholder = noctalia.tr("panel.rename_placeholder"),
        value = rename_input,
        controlSize = "sm",
        flexGrow = 1,
        onChange = on_rename_change,
        onSubmit = on_rename_submit,
      }),
      ui.button({
        glyph = "check",
        tooltip = noctalia.tr("panel.key_rename_save"),
        variant = "primary",
        controlSize = "sm",
        onClick = function()
          apply_rename(item.id)
        end,
      }),
      ui.button({
        glyph = "close",
        tooltip = noctalia.tr("panel.cancel"),
        variant = "ghost",
        controlSize = "sm",
        onClick = function()
          rename_id = nil
          rename_input = ""
          render()
        end,
      }),
    })
  end

  local snap = find_snapshot(item.id)
  local title = item.label ~= "" and item.label or item.masked
  local subtitle = item.masked .. " · " .. (item.provider or "pulsehack")
  if type(snap) == "table" then
    if snap.error then
      subtitle = subtitle .. " · " .. shared.redact(snap.error)
    else
      if snap.package_name and snap.package_name ~= "" then
        subtitle = subtitle .. " · " .. snap.package_name
      end
      subtitle = subtitle .. string.format(" · %s (%s)",
        shared.fmt_amount(tonumber(snap.remain_tokens) or 0, snap.unit),
        shared.format_percent(tonumber(snap.used_pct) or 0))
    end
  elseif item.package_name and item.package_name ~= "" then
    subtitle = subtitle .. " · " .. item.package_name
  end
  local has_key_error = (item.last_error and item.last_error ~= "")
    or (type(snap) == "table" and snap.error ~= nil)
  if has_key_error and type(snap) ~= "table" then
    subtitle = subtitle .. " · " .. shared.redact(item.last_error)
  end
  local left = ui.column({ gap = 2, flexGrow = 1, align = "start" }, {
    ui.row({ gap = 6, align = "center" }, {
      ui.label({
        text = title,
        fontSize = 13,
        fontWeight = item.active and "semibold" or "medium",
        color = item.active and "primary" or "on_surface",
      }),
      item.pinned and ui.label({
        text = noctalia.tr("panel.key_pinned"),
        fontSize = 10,
        fontWeight = "semibold",
        color = "tertiary",
      }) or ui.label({ text = "", fontSize = 10 }),
      item.active and ui.label({
        text = noctalia.tr("panel.key_active"),
        fontSize = 10,
        color = "on_surface_variant",
      }) or ui.label({ text = "", fontSize = 10 }),
    }),
    ui.label({
      text = subtitle,
      fontSize = 11,
      color = has_key_error and "error" or "on_surface_variant",
    }),
  })

  local buttons = {}
  if not item.active then
    table.insert(buttons, ui.button({
      glyph = "player-play",
      tooltip = noctalia.tr("panel.key_switch"),
      variant = "ghost",
      controlSize = "sm",
      onClick = select_key(item.id),
    }))
  end
  table.insert(buttons, ui.button({
    glyph = "edit",
    tooltip = noctalia.tr("panel.key_rename"),
    variant = "ghost",
    controlSize = "sm",
    onClick = start_rename(item.id, item.label),
  }))
  table.insert(buttons, ui.button({
    glyph = item.pinned and "pin-filled" or "pin",
    tooltip = item.pinned and noctalia.tr("panel.key_unpin") or noctalia.tr("panel.key_pin"),
    variant = item.pinned and "secondary" or "ghost",
    controlSize = "sm",
    onClick = pin_key(item.id),
  }))
  table.insert(buttons, ui.button({
    glyph = "trash",
    tooltip = noctalia.tr("panel.key_remove"),
    variant = "ghost",
    controlSize = "sm",
    onClick = remove_key(item.id),
  }))

  local row = ui.row({
    align = "center",
    gap = 8,
    fill = true,
    paddingH = 8,
    paddingV = 6,
    radius = 0,
    fill = item.active and "surface_container_high" or "surface_container",
    border = item.active and "primary/0.45" or "outline_variant/0.14",
    borderWidth = 1,
  }, { left, table.unpack(buttons) })
  return row
end

local function build_key_card()
  local state = keys_state
  local items = type(state) == "table" and type(state.items) == "table" and state.items or {}
  local rows = {
    section_title(noctalia.tr("panel.keys")),
    ui.label({
      text = save_hint ~= "" and save_hint or noctalia.tr("panel.keys_hint"),
      fontSize = 11,
      color = save_hint ~= "" and "error" or "on_surface_variant",
    }),
  }
  if #items == 0 then
    table.insert(rows, ui.label({
      text = noctalia.tr("panel.keys_empty"),
      fontSize = 12,
      color = "on_surface_variant",
    }))
  else
    for _, item in ipairs(items) do
      table.insert(rows, build_key_row(item))
    end
  end
  local file_fallback = type(state) == "table" and state.has_file_fallback == true
  if file_fallback then
    table.insert(rows, ui.label({
      text = noctalia.tr("panel.key_source_file"),
      fontSize = 11,
      color = "on_surface_variant",
    }))
  end
  local provider_ids = { "pulsehack", "openrouter", "openai-billing", "litellm" }
  local provider_buttons = {}
  for _, pid in ipairs(provider_ids) do
    table.insert(provider_buttons, ui.button({
      text = noctalia.tr("panel.provider_" .. pid),
      variant = key_provider == pid and "secondary" or "ghost",
      controlSize = "sm",
      onClick = select_provider(pid),
    }))
  end
  table.insert(rows, ui.row({ gap = 6, align = "center", fill = true }, provider_buttons))
  if key_provider == "openai-billing" or key_provider == "litellm" then
    table.insert(rows, ui.input({
      key = "api_key_base_" .. tostring(key_input_gen),
      placeholder = noctalia.tr("panel.base_url_placeholder"),
      controlSize = "sm",
      fill = true,
      onChange = on_base_url_change,
      onSubmit = on_key_submit,
    }))
  end
  table.insert(rows, ui.row({ gap = 8, align = "center", fill = true }, {
    ui.input({
      key = "api_key_input_" .. tostring(key_input_gen),
      placeholder = noctalia.tr("panel.key_placeholder"),
      password = true,
      controlSize = "sm",
      flexGrow = 1,
      onChange = on_key_change,
      onSubmit = on_key_submit,
    }),
    ui.input({
      key = "api_key_label_" .. tostring(key_input_gen),
      placeholder = noctalia.tr("panel.key_label_placeholder"),
      controlSize = "sm",
      width = 120,
      onChange = on_label_change,
    }),
    ui.button({
      text = noctalia.tr("panel.save_key"),
      glyph = "key",
      variant = "primary",
      controlSize = "sm",
      enabled = shared.trim(key_input) ~= "",
      onClick = add_key,
    }),
  }))
  return ui.column(CARD, rows)
end

render = function()
  local header = {
    ui.label({
      text = noctalia.tr("panel.title"),
      fontSize = 16,
      fontWeight = "bold",
      color = "on_surface",
      flexGrow = 1,
    }),
    ui.button({
      glyph = "refresh",
      tooltip = noctalia.tr("panel.refresh_hint"),
      controlSize = "sm",
      onClick = refresh,
    }),
    ui.button({
      glyph = "close",
      tooltip = noctalia.tr("panel.close"),
      controlSize = "sm",
      onClick = close_panel,
    }),
  }

  local body = {}
  if type(data) == "table" then
    local is_tokens = data.unit ~= "usd"
    table.insert(body, build_overview())
    if is_tokens then
      table.insert(body, build_today())
      table.insert(body, build_models())
    end
    table.insert(body, build_allowed_models())
    local summary = build_summary()
    if summary then
      table.insert(body, summary)
    end
    if is_tokens then
      table.insert(body, build_recent())
    end
    local footer = noctalia.tr("panel.updated") .. " " .. shared.format_clock(data.fetched_at)
    if type(error_text) == "string" and error_text ~= "" then
      footer = footer .. " · " .. noctalia.tr("status.stale")
      if type(status) == "table" and tonumber(status.retry_in) then
        footer = footer .. " · " .. string.format(noctalia.tr("panel.retry_in"), math.floor(tonumber(status.retry_in)))
      end
    end
    table.insert(body, ui.label({
      text = footer,
      fontSize = 11,
      color = "on_surface_variant",
    }))
  else
    local msg = noctalia.tr("panel.empty")
    local color = "on_surface_variant"
    if type(error_text) == "string" and error_text ~= "" then
      msg = string.format("%s: %s", noctalia.tr("status.error"), shared.redact(error_text))
      color = "error"
    elseif type(status) == "table" and status.loading == true then
      msg = noctalia.tr("status.loading")
    end
    table.insert(body, ui.column({
      gap = 8,
      padding = 16,
      radius = 0,
      fill = "surface_container",
    }, {
      ui.label({
        text = msg,
        fontSize = 13,
        color = color,
        textAlign = "center",
      }),
    }))
  end
  table.insert(body, build_key_card())

  panel.render(ui.column({ flexGrow = 1, gap = 10 }, {
    ui.row({ align = "center", justify = "space_between", gap = 8, fill = true }, header),
    ui.scroll({ flexGrow = 1, gap = 10 }, body),
  }))
end

noctalia.state.watch(STATE_DATA, function(value)
  data = value
  if type(data) == "table" then
    error_text = nil
  end
  render()
end)

noctalia.state.watch(STATE_ERROR, function(value)
  error_text = value
  render()
end)

noctalia.state.watch(STATE_STATUS, function(value)
  status = value
  render()
end)

noctalia.state.watch(STATE_KEYS, function(value)
  keys_state = value
  render()
end)

noctalia.state.watch(STATE_ALL, function(value)
  all_state = value
  render()
end)

function onIpc(event, payload)
  if event == "refresh" then
    noctalia.state.set(STATE_COMMAND, { action = "refresh" })
  end
end

function onOpen(context)
  noctalia.state.set(STATE_COMMAND, { action = "refresh" })
  render()
end

data = noctalia.state.get(STATE_DATA)
error_text = noctalia.state.get(STATE_ERROR)
status = noctalia.state.get(STATE_STATUS)
keys_state = noctalia.state.get(STATE_KEYS)
all_state = noctalia.state.get(STATE_ALL)
render()
