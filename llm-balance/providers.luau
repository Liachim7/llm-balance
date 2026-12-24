-- LLM Balance providers: adapters for balance/quota APIs.
-- Adapter contract:
--   id, unit ("tokens"|"usd"), default_base_url, needs_base_url,
--   build(key, base_url, api_url) -> steps {[{url, method, headers, body}]} | nil, err
--   parse(decoded_steps) -> fields table | nil, err
-- Service does HTTP + JSON decoding; parse receives decoded response tables.

local M = {}

local function num(v)
  return tonumber(v) or 0
end

local function clean_models(list)
  local out = {}
  if type(list) == "table" then
    for _, m in ipairs(list) do
      local s = tostring(m or "")
      if s ~= "" then table.insert(out, s) end
    end
  end
  return out
end

-- Fill defaults so UI never sees missing fields.
M.normalize = function(fields, unit)
  local f = type(fields) == "table" and fields or {}
  local by_model = {}
  if type(f.by_model) == "table" then
    for _, m in ipairs(f.by_model) do
      if type(m) == "table" then
        table.insert(by_model, {
          model = tostring(m.model or "?"),
          requests = num(m.requests),
          prompt_tokens = num(m.prompt_tokens),
          completion_tokens = num(m.completion_tokens),
          tokens = num(m.tokens),
        })
      end
    end
  end
  return {
    unit = f.unit or unit or "tokens",
    name = tostring(f.name or ""),
    package_name = tostring(f.package_name or ""),
    key_masked = tostring(f.key_masked or ""),
    status = tostring(f.status or ""),
    label = f.label,
    remain_tokens = tonumber(f.remain_tokens) or 0,
    used_tokens = tonumber(f.used_tokens) or 0,
    total_tokens = tonumber(f.total_tokens) or 0,
    used_pct = tonumber(f.used_pct) or 0,
    unlimited = f.unlimited == true,
    allowed_models = clean_models(f.allowed_models),
    requests = num(f.requests),
    requests_24h = num(f.requests_24h),
    tokens_24h = num(f.tokens_24h),
    prompt_tokens = num(f.prompt_tokens),
    completion_tokens = num(f.completion_tokens),
    billed_tokens = num(f.billed_tokens),
    expired_time = f.expired_time ~= nil and tonumber(f.expired_time) or -1,
    by_model = by_model,
    recent_logs = type(f.recent_logs) == "table" and f.recent_logs or {},
  }
end

-- pulsehack: POST /panel-api/key/check, club_ui payload ----------------------
local pulsehack = {
  id = "pulsehack",
  unit = "tokens",
  default_base_url = "https://pulsehack.ru",
  needs_base_url = false,
}

pulsehack.build = function(key, base_url, api_url)
  local url = api_url
  if url == nil or url == "" then
    local base = (base_url ~= nil and base_url ~= "") and base_url or pulsehack.default_base_url
    url = base .. "/panel-api/key/check"
  end
  return {
    {
      url = url,
      method = "POST",
      headers = { "Content-Type: application/json", "Accept: application/json" },
      body = { key = key, club_ui = true },
    },
  }
end

pulsehack.parse = function(decoded_steps)
  local decoded = decoded_steps[1]
  if type(decoded) ~= "table" then return nil, "invalid response" end
  if decoded.success ~= true then
    local msg = decoded.error or decoded.message
    if type(msg) == "table" then msg = msg.message end
    return nil, tostring(msg or "API error")
  end
  local data = decoded.data
  if type(data) ~= "table" then return nil, "empty data" end
  local stats = type(data.stats) == "table" and data.stats or {}
  local by_model = {}
  if type(stats.by_model) == "table" then
    for _, m in ipairs(stats.by_model) do
      if type(m) == "table" then
        table.insert(by_model, {
          model = tostring(m.model or "?"),
          requests = num(m.requests),
          prompt_tokens = num(m.prompt_tokens),
          completion_tokens = num(m.completion_tokens),
          tokens = num(m.tokens),
        })
      end
    end
  end
  local recent = {}
  if type(data.recent_logs) == "table" then
    for _, r in ipairs(data.recent_logs) do
      if type(r) == "table" then
        table.insert(recent, {
          created_at = num(r.created_at),
          model = tostring(r.model or "?"),
          prompt_tokens = num(r.prompt_tokens),
          completion_tokens = num(r.completion_tokens),
          tokens = num(r.tokens),
          use_time = num(r.use_time),
        })
      end
    end
  end
  local total = tonumber(data.total_tokens) or 0
  local used = tonumber(data.used_tokens) or 0
  local remain = tonumber(data.remain_tokens) or 0
  local pct = tonumber(data.used_pct)
  if pct == nil and total > 0 then pct = used / total * 100 end
  return {
    unit = "tokens",
    name = tostring(data.name or ""),
    package_name = tostring(data.package_name or ""),
    key_masked = tostring(data.key_masked or ""),
    status = tostring(data.status or ""),
    remain_tokens = remain,
    used_tokens = used,
    total_tokens = total,
    used_pct = pct or 0,
    unlimited = data.unlimited == true,
    allowed_models = clean_models(data.allowed_models),
    requests = num(stats.requests),
    requests_24h = num(stats.requests_24h),
    tokens_24h = num(stats.tokens_24h),
    prompt_tokens = num(stats.prompt_tokens),
    completion_tokens = num(stats.completion_tokens),
    billed_tokens = num(stats.billed_tokens),
    expired_time = tonumber(data.expired_time) or -1,
    by_model = by_model,
    recent_logs = recent,
  }
end

-- openrouter: GET /api/v1/key -------------------------------------------------
local openrouter = {
  id = "openrouter",
  unit = "usd",
  default_base_url = "https://openrouter.ai",
  needs_base_url = false,
}

openrouter.build = function(key, base_url)
  local base = (base_url ~= nil and base_url ~= "") and base_url or openrouter.default_base_url
  return {
    {
      url = base .. "/api/v1/key",
      method = "GET",
      headers = { "Authorization: Bearer " .. key, "Accept: application/json" },
    },
  }
end

openrouter.parse = function(decoded_steps)
  local decoded = decoded_steps[1]
  if type(decoded) ~= "table" then return nil, "invalid response" end
  local data = decoded.data
  if type(data) ~= "table" then return nil, "empty data" end
  local used = tonumber(data.usage) or 0
  local total = tonumber(data.limit) or 0
  local unlimited = total <= 0
  local remain = tonumber(data.limit_remaining)
  if remain == nil and total > 0 then remain = total - used end
  local pct = 0
  if total > 0 then pct = used / total * 100 end
  return {
    unit = "usd",
    name = tostring(data.label or ""),
    package_name = "",
    status = data.is_free_tier == true and "free" or "active",
    remain_tokens = remain or 0,
    used_tokens = used,
    total_tokens = total,
    used_pct = pct,
    unlimited = unlimited,
  }
end

-- openai-billing: one-api/new-api style dashboard endpoints ------------------
local openai_billing = {
  id = "openai-billing",
  unit = "usd",
  default_base_url = nil,
  needs_base_url = true,
}

openai_billing.build = function(key, base_url)
  if base_url == nil or base_url == "" then return nil, "base URL required" end
  local headers = { "Authorization: Bearer " .. key, "Accept: application/json" }
  return {
    { url = base_url .. "/v1/dashboard/billing/subscription", method = "GET", headers = headers },
    { url = base_url .. "/v1/dashboard/billing/usage", method = "GET", headers = headers },
  }
end

openai_billing.parse = function(decoded_steps)
  local sub = decoded_steps[1]
  local usage = decoded_steps[2]
  if type(sub) ~= "table" then return nil, "invalid response" end
  local total = tonumber(sub.hard_limit_usd) or 0
  local used = 0
  if type(usage) == "table" then
    used = (tonumber(usage.total_usage) or 0) / 100
  end
  local remain = total > 0 and (total - used) or 0
  local pct = total > 0 and (used / total * 100) or 0
  return {
    unit = "usd",
    name = tostring(sub.plan and sub.plan.title or ""),
    package_name = "",
    status = tostring(sub.status or ""),
    remain_tokens = remain,
    used_tokens = used,
    total_tokens = total,
    used_pct = pct,
    unlimited = total <= 0,
  }
end

-- litellm: GET /key/info ------------------------------------------------------
local litellm = {
  id = "litellm",
  unit = "usd",
  default_base_url = nil,
  needs_base_url = true,
}

litellm.build = function(key, base_url)
  if base_url == nil or base_url == "" then return nil, "base URL required" end
  return {
    {
      url = base_url .. "/key/info?key=" .. key,
      method = "GET",
      headers = { "Authorization: Bearer " .. key, "Accept: application/json" },
    },
  }
end

litellm.parse = function(decoded_steps)
  local decoded = decoded_steps[1]
  if type(decoded) ~= "table" then return nil, "invalid response" end
  local info = decoded.key_info or decoded.data or decoded
  if type(info) ~= "table" then return nil, "empty data" end
  local used = tonumber(info.spend) or 0
  local total = tonumber(info.max_budget) or 0
  local remain = total > 0 and (total - used) or 0
  local pct = total > 0 and (used / total * 100) or 0
  return {
    unit = "usd",
    name = "",
    package_name = "",
    status = "active",
    remain_tokens = remain,
    used_tokens = used,
    total_tokens = total,
    used_pct = pct,
    unlimited = total <= 0,
    allowed_models = type(info.models) == "table" and info.models or {},
  }
end

M.order = { "pulsehack", "openrouter", "openai-billing", "litellm" }
M.adapters = {
  pulsehack = pulsehack,
  openrouter = openrouter,
  ["openai-billing"] = openai_billing,
  litellm = litellm,
}

M.exists = function(id)
  return type(id) == "string" and M.adapters[id] ~= nil
end

M.get = function(id)
  return M.adapters[id] or M.adapters.pulsehack
end

return M
