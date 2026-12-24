--!nonstrict
-- Small formatting and redaction helpers shared by entries.

local M = {}

function M.format_tokens(value)
  local n = tonumber(value) or 0
  local sign = ""
  if n < 0 then
    sign = "-"
    n = -n
  end
  if n >= 1000000000 then
    return string.format("%s%.2fB", sign, n / 1000000000)
  elseif n >= 1000000 then
    return string.format("%s%.1fM", sign, n / 1000000)
  elseif n >= 1000 then
    return string.format("%s%.1fk", sign, n / 1000)
  end
  return sign .. tostring(math.floor(n))
end

function M.format_int(value)
  local n = math.floor(tonumber(value) or 0)
  local s = tostring(math.abs(n))
  local out = s
  while true do
    local replaced
    out, replaced = out:gsub("^(%d+)(%d%d%d)", "%1 %2")
    if replaced == 0 then
      break
    end
  end
  if n < 0 then
    return "-" .. out
  end
  return out
end

function M.format_percent(value)
  local p = tonumber(value) or 0
  if p == math.floor(p) then
    return string.format("%d%%", math.floor(p))
  end
  return string.format("%.1f%%", p)
end

function M.format_ago(ts)
  local t = tonumber(ts)
  if not t or t <= 0 then
    return ""
  end
  local diff = os.time() - t
  if diff < 0 then
    diff = 0
  end
  if diff < 60 then
    return string.format("%ds", diff)
  elseif diff < 3600 then
    return string.format("%dm", math.floor(diff / 60))
  elseif diff < 86400 then
    return string.format("%dh", math.floor(diff / 3600))
  end
  return string.format("%dd", math.floor(diff / 86400))
end

function M.format_clock(ts)
  local t = tonumber(ts)
  if not t or t <= 0 then
    return ""
  end
  return os.date("%H:%M:%S", t)
end

function M.format_money(value)
  local n = tonumber(value) or 0
  if math.abs(n) >= 100 then
    return string.format("$%.0f", n)
  end
  return string.format("$%.2f", n)
end

function M.fmt_amount(value, unit)
  if unit == "usd" then
    return M.format_money(value)
  end
  return M.format_tokens(value)
end

function M.redact(text)
  if type(text) ~= "string" then
    return ""
  end
  local out = text
  out = out:gsub("sk%-[%w_%-]+", "sk-***")
  out = out:gsub("Bearer%s+[%w%._%-]+", "Bearer ***")
  out = out:gsub("%f[%w]key%s*=%s*[^%s,;\"}]+", "key=***")
  if #out > 200 then
    out = out:sub(1, 200) .. "…"
  end
  return out
end

function M.trim(s)
  if type(s) ~= "string" then
    return ""
  end
  return noctalia.string.trim(s)
end

return M
