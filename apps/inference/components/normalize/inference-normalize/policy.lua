local CREDIT_SIGNATURES = {
  "exhausted credit", "insufficient balance", "prepayment credits are depleted",
  "resource package", "requires available credits"
}

local decode

local function skip_ws(s, i)
  return string.find(s, "%S", i) or #s + 1
end

local function decode_string(s, i)
  local j = i + 1
  while true do
    j = string.find(s, '["\\]', j) or error("unterminated string")
    if string.sub(s, j, j) == '"' then
      return string.sub(s, i, j), j + 1
    end
    j = j + 2
  end
end

local function decode_container(s, i, close)
  local out, n = {}, 0
  i = skip_ws(s, i + 1)
  while string.sub(s, i, i) ~= close do
    local key
    if close == "}" then
      key, i = decode_string(s, i)
      key = string.sub(key, 2, -2)
      i = skip_ws(s, i) + 1
    else
      n = n + 1
      key = n
    end
    out[key], i = decode(s, i)
    i = skip_ws(s, i)
    if string.sub(s, i, i) == "," then
      i = skip_ws(s, i + 1)
    end
  end
  return out, i + 1
end

-- Strings, numbers and literals stay raw JSON tokens, ready to be written back.
decode = function(s, i)
  i = skip_ws(s, i)
  local c = string.sub(s, i, i)
  if c == "{" then
    return decode_container(s, i, "}")
  elseif c == "[" then
    return decode_container(s, i, "]")
  elseif c == '"' then
    return decode_string(s, i)
  end
  local token = string.match(s, "^[%w.+-]+", i) or error("invalid value")
  return token, i + #token
end

local function text(value)
  if type(value) == "string" and string.sub(value, 1, 1) == '"' then
    return value
  end
end

-- Returns the error's fields, and whether the body already has OpenAI's shape.
local function parse_error(body)
  local wrapped = type(body[1]) == "table"
  if wrapped then
    body = body[1]
  end
  local err = body.error
  if type(err) == "table" then
    return {
      message = text(err.message),
      type = text(err.type) or text(err.status),
      param = text(err.param),
      code = err.code
    }, not wrapped
  end
  local detail = body.detail
  if type(detail) == "table" and type(detail[1]) == "table" then
    local loc = detail[1].loc
    return {
      message = text(detail[1].msg),
      type = text(detail[1].type),
      param = type(loc) == "table" and text(loc[#loc]) or nil
    }, false
  end
  return {
    message = text(body.message) or text(detail) or text(err),
    type = text(body.type),
    param = text(body.param),
    code = body.code
  }, false
end

local function credit_exhausted(message)
  local lower = string.lower(message)
  for _, signature in ipairs(CREDIT_SIGNATURES) do
    if string.find(lower, signature, 1, true) then
      return true
    end
  end
  return false
end

local function encode_error(err, status)
  local code = err.code
  if type(code) ~= "string" or code == "null" then
    code = status
  end
  return '{"error":{"message":' .. err.message
    .. ',"type":' .. (err.type or '"upstream_error"')
    .. ',"param":' .. (err.param or "null")
    .. ',"code":' .. (text(code) or '"' .. code .. '"') .. "}}"
end

function envoy_on_response(handle)
  local status = handle:headers():get(":status") or ""
  if (tonumber(status) or 0) < 400 then
    return
  end
  local body = handle:body()
  if body == nil then
    return
  end
  local ok, decoded = pcall(decode, body:getBytes(0, body:length()), 1)
  if not ok or type(decoded) ~= "table" then
    return
  end
  local err, standard = parse_error(decoded)
  if err.message == nil then
    return
  end
  -- Reading the body yields, which invalidates any headers object fetched before.
  local headers = handle:headers()
  if credit_exhausted(err.message) then
    status = "402"
    headers:replace(":status", status)
  end
  if not standard then
    local out = encode_error(err, status)
    body:setBytes(out)
    headers:replace("content-type", "application/json")
    headers:replace("content-length", tostring(#out))
  end
end
