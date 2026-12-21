local REASONING_KEYS = {
  ["reasoning_content"] = true,
  ["reasoning"] = true,
  ["reasoning_details"] = true
}

-- Pure-Lua JSON field removal: keeps strict validator happy (no require/cjson)
-- and preserves the original byte layout of everything else.

local function skip_ws(s, i)
  local n = #s
  while i <= n do
    local c = string.sub(s, i, i)
    if c == " " or c == "\t" or c == "\n" or c == "\r" then
      i = i + 1
    else
      break
    end
  end
  return i
end

-- s[i] must be '"'; returns the index just past the closing quote
local function scan_string(s, i)
  local n = #s
  local j = i + 1
  while j <= n do
    local c = string.sub(s, j, j)
    if c == "\\" then
      j = j + 2
    elseif c == '"' then
      return j + 1
    else
      j = j + 1
    end
  end
  return n + 1
end

local function decode_string_token(token)
  local inner = string.sub(token, 2, #token - 1)
  return (string.gsub(inner, "\\(.)", function(c)
    if c == "n" then return "\n" end
    if c == "t" then return "\t" end
    if c == "r" then return "\r" end
    return c
  end))
end

-- returns the index just past the JSON value starting at or after i
local function scan_value(s, i)
  local n = #s
  i = skip_ws(s, i)
  if i > n then return n + 1 end
  local c = string.sub(s, i, i)
  if c == '"' then
    return scan_string(s, i)
  end
  if c == "{" or c == "[" then
    local stack = { c }
    local j = i + 1
    while j <= n and #stack > 0 do
      local ch = string.sub(s, j, j)
      if ch == '"' then
        j = scan_string(s, j)
      else
        if ch == "{" or ch == "[" then
          table.insert(stack, ch)
        elseif ch == "}" or ch == "]" then
          table.remove(stack)
        end
        j = j + 1
      end
    end
    return j
  end
  local j = i
  while j <= n do
    local ch = string.sub(s, j, j)
    if ch == "," or ch == "}" or ch == "]" or ch == " " or ch == "\t" or ch == "\n" or ch == "\r" then
      break
    end
    j = j + 1
  end
  return j
end

-- single pass: capture the top-level "model" string and drop reasoning keys
local function process(s)
  local out = {}
  local out_len = 0
  local function emit(str)
    out_len = out_len + 1
    out[out_len] = str
  end
  local model
  local dirty = false
  local i, n = 1, #s
  local depth = 0
  while i <= n do
    local c = string.sub(s, i, i)
    if c == '"' then
      local j = scan_string(s, i)
      local token = string.sub(s, i, j - 1)
      local k = skip_ws(s, j)
      if string.sub(s, k, k) == ":" then
        local key = decode_string_token(token)
        if key == "model" and depth == 1 then
          local v = skip_ws(s, k + 1)
          if string.sub(s, v, v) == '"' then
            local ve = scan_string(s, v)
            model = decode_string_token(string.sub(s, v, ve - 1))
          end
          emit(token)
          i = j
        elseif REASONING_KEYS[key] then
          local v_end = scan_value(s, k + 1)
          local nxt = skip_ws(s, v_end)
          if string.sub(s, nxt, nxt) == "," then
            i = nxt + 1
          else
            local last = string.gsub(out[out_len] or "", "%s*$", "")
            if string.sub(last, -1) == "," then
              out[out_len] = string.sub(last, 1, -2)
            end
            i = v_end
          end
          dirty = true
        else
          emit(token)
          i = j
        end
      else
        emit(token)
        i = j
      end
    elseif c == "{" or c == "[" then
      depth = depth + 1
      emit(c)
      i = i + 1
    elseif c == "}" or c == "]" then
      depth = depth - 1
      emit(c)
      i = i + 1
    else
      local j = i
      while j <= n do
        local ch = string.sub(s, j, j)
        if ch == '"' or ch == "{" or ch == "[" or ch == "}" or ch == "]" then
          break
        end
        j = j + 1
      end
      emit(string.sub(s, i, j - 1))
      i = j
    end
  end
  return table.concat(out), dirty, model
end

-- providers whose chains reach strict schema upstreams
-- prefixes is the filterContext YAML map like { ["albert/"] = true }
local function scoped(model, prefixes)
  for prefix, _ in pairs(prefixes) do
    if string.sub(model, 1, #prefix) == prefix then
      return true
    end
  end
  return false
end

local function handle_chat_request(handle)
  local body = handle:body()
  if body == nil then
    return
  end
  local raw = body:getBytes(0, body:length())
  local stripped, dirty, model = process(raw)
  if not dirty then
    return
  end
  local ctx = handle:filterContext()
  if type(ctx) ~= "table" or type(ctx.prefixes) ~= "table" or not scoped(model or "", ctx.prefixes) then
    return
  end
  body:setBytes(stripped)
  handle:headers():replace("content-length", tostring(#stripped))
end

-- normalize provider-specific out-of-credit responses to 402
local CREDIT_SIGNATURES = {
  "exhausted credit", "insufficient balance", "prepayment credits are depleted",
  "resource package"
}

local function credit_exhausted(text)
  local lower = string.lower(text)
  for _, sig in ipairs(CREDIT_SIGNATURES) do
    if string.find(lower, sig, 1, true) then
      return true
    end
  end
  return false
end

function envoy_on_response(handle)
  local path = handle:headers():get(":path") or ""
  if not string.find(path, "/v1/") then
    return
  end
  local status = tonumber(handle:headers():get(":status") or "")
  if status == nil or status < 400 or status == 402 then
    return
  end
  local body = handle:body()
  if body == nil then
    return
  end
  if credit_exhausted(body:getBytes(0, body:length())) then
    handle:headers():replace(":status", "402")
  end
end

function envoy_on_request(handle)
  local path = handle:headers():get(":path") or ""
  if string.find(path, "/v1/chat/completions") then
    -- temporary diagnostic for #4051: what does this filter actually see
    local dbg_body = handle:body()
    local dbg_ctx = handle:filterContext()
    handle:logWarn("inference-normalize diag path=" .. path ..
      " body=" .. (dbg_body and "yes len=" .. dbg_body:length() or "nil") ..
      " ctx=" .. type(dbg_ctx) ..
      " ctx_prefixes=" .. (type(dbg_ctx) == "table" and type(dbg_ctx.prefixes) or "n/a"))
    handle_chat_request(handle)
  end
end
