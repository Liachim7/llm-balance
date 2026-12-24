--!nonstrict
-- LLM Balance — bar widget.
-- Left click opens the details panel, middle click asks the service to refresh.

local shared = require("./shared.luau")

local STATE_DATA = "llmbalance.data"
local STATE_ERROR = "llmbalance.error"
local STATE_STATUS = "llmbalance.status"
local STATE_ALL = "llmbalance.all"
local STATE_COMMAND = "llmbalance.command"

local PANEL_ID = "liachim/llm-balance:panel"

local data = nil
local error_text = nil
local status = nil
local all_state = nil

local function widget_key_id()
  local v = noctalia.getConfig("key_id")
  if type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

-- Resolve what this widget instance should display: the active key
-- (default) or a specific key via the per-instance `key_id` setting.
local function resolve_display()
  local key_id = widget_key_id()
  if key_id == nil then
    return data, error_text
  end
  if type(all_state) == "table" and type(all_state.items) == "table" then
    for _, item in ipairs(all_state.items) do
      if type(item) == "table" and item.id == key_id then
        if item.error and item.total_tokens == nil then
          return nil, item.error
        end
        return item, item.error or nil
      end
    end
  end
  return nil, nil
end

local function bar_mode()
  local mode = noctalia.getConfig("bar_mode")
  if type(mode) ~= "string" or mode == "" then
    return "pct"
  end
  return mode
end

local function show_glyph()
  local v = noctalia.getConfig("bar_show_glyph")
  if v == nil then
    return true
  end
  return v == true or v == "true"
end

local function primary_text(d)
  local mode = bar_mode()
  local pct = shared.format_percent(d.used_pct)
  local unit = d.unit
  if mode == "remaining" then
    return shared.fmt_amount(d.remain_tokens, unit)
  elseif mode == "used" then
    return shared.fmt_amount(d.used_tokens, unit)
  elseif mode == "both" then
    return pct .. " · " .. shared.fmt_amount(d.remain_tokens, unit)
  end
  return pct
end

local function render_bar()
  local glyph = show_glyph() and "gauge" or ""
  barWidget.setGlyph(glyph)

  local d, err = resolve_display()

  if type(d) ~= "table" then
    if type(err) == "string" and err ~= "" then
      barWidget.setText("—")
      barWidget.setColor("on_surface_variant")
      barWidget.setGlyphColor("error")
      barWidget.setTooltip({
        { key = noctalia.tr("tooltip.title"), value = noctalia.tr("status.error") },
        { key = noctalia.tr("tooltip.error"), value = shared.redact(err) },
      })
    else
      barWidget.setText("…")
      barWidget.setColor("on_surface_variant")
      barWidget.setGlyphColor("on_surface_variant")
      barWidget.setTooltip({
        { key = noctalia.tr("tooltip.title"), value = noctalia.tr("status.loading") },
      })
    end
    return
  end

  local pct = tonumber(d.used_pct) or 0
  local has_error = type(err) == "string" and err ~= ""
  barWidget.setText(primary_text(d))
  if has_error then
    -- Stale data: keep the numbers visible, flag via glyph color + tooltip.
    barWidget.setColor("on_surface")
    barWidget.setGlyphColor("error")
  elseif pct >= 90 then
    barWidget.setColor("error")
    barWidget.setGlyphColor("error")
  else
    barWidget.setColor("on_surface")
    barWidget.setGlyphColor("primary")
  end

  local rows = {
    { key = noctalia.tr("tooltip.title"), value = (d.label ~= nil and d.label ~= "") and d.label or (d.package_name or "") },
    { key = noctalia.tr("panel.used"), value = string.format("%s (%s)", shared.fmt_amount(d.used_tokens, d.unit), shared.format_percent(d.used_pct)) },
    { key = noctalia.tr("panel.remaining"), value = shared.fmt_amount(d.remain_tokens, d.unit) },
    { key = noctalia.tr("panel.total"), value = shared.fmt_amount(d.total_tokens, d.unit) },
  }
  if d.unit ~= "usd" then
    table.insert(rows, { key = noctalia.tr("panel.today"), value = string.format("%s · %d %s", shared.format_tokens(d.tokens_24h), d.requests_24h, noctalia.tr("panel.requests_short")) })
  end
  if d.fetched_at and d.fetched_at > 0 then
    table.insert(rows, { key = noctalia.tr("panel.updated"), value = shared.format_clock(d.fetched_at) })
  end
  if type(err) == "string" and err ~= "" then
    table.insert(rows, { key = noctalia.tr("tooltip.error"), value = shared.redact(err) })
  end
  barWidget.setTooltip(rows)
end

local function on_data(value)
  data = value
  if type(data) == "table" then
    error_text = nil
  end
  render_bar()
end

local function on_error(value)
  -- Keep the last good snapshot (stale data) instead of clearing it.
  error_text = value
  render_bar()
end

noctalia.state.watch(STATE_DATA, on_data)
noctalia.state.watch(STATE_ERROR, on_error)
noctalia.state.watch(STATE_ALL, function(value)
  all_state = value
  render_bar()
end)
noctalia.state.watch(STATE_STATUS, function(value)
  status = value
  if type(status) == "table" and type(data) ~= "table" and type(error_text) ~= "string" then
    render_bar()
  end
end)

function onClick()
  noctalia.togglePanel(PANEL_ID)
end

function onMiddleClick()
  noctalia.state.set(STATE_COMMAND, { action = "refresh" })
end

function onConfigChanged()
  render_bar()
end

function onIpc(event, payload)
  if event == "refresh" then
    noctalia.state.set(STATE_COMMAND, { action = "refresh" })
  end
end

function update()
  render_bar()
end

noctalia.setUpdateInterval(1000)
data = noctalia.state.get(STATE_DATA)
error_text = noctalia.state.get(STATE_ERROR)
status = noctalia.state.get(STATE_STATUS)
all_state = noctalia.state.get(STATE_ALL)
render_bar()
