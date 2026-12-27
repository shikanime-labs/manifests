-- Envoy AI Gateway 1.3.0 writes the arguments of past tool calls in random key
-- order when it converts Anthropic requests, which breaks Gufo's prompt cache.
-- Arguments are JSON inside a JSON string: quotes read \" and backslashes \\.
local QUOTE, BACKSLASH = 34, 92
local parse

local function string_end(s, i)
  if s:sub(i, i + 1) ~= '\\"' then error("not a string") end
  i = i + 2
  while true do
    i = assert(s:find("\\", i, true))
    local c = s:byte(i + 1)
    if c == QUOTE then return i + 2 end
    i = i + 2
    if c == BACKSLASH then i = i + (s:byte(i) == BACKSLASH and 2 or 1) end
  end
end

local function skip(s, i) return s:find("%S", i) or error("unexpected end") end

local function members(s, i, close, keyed)
  local items = {}
  i = skip(s, i + 1)
  if s:sub(i, i) == close then return items, i + 1 end
  while true do
    local key = ""
    if keyed then
      local e = string_end(s, i)
      key = s:sub(i, e - 1)
      i = skip(s, e)
      if s:sub(i, i) ~= ":" then error("no colon") end
      i = skip(s, i + 1)
    end
    local value
    value, i = parse(s, i)
    items[#items + 1] = { key = key, value = value }
    i = skip(s, i)
    local c = s:sub(i, i)
    if c == close then return items, i + 1 end
    if c ~= "," then error("no comma") end
    i = skip(s, i + 1)
  end
end

function parse(s, i)
  local c = s:sub(i, i)
  if c == "{" or c == "[" then
    local keyed = c == "{"
    local items, e = members(s, i, keyed and "}" or "]", keyed)
    if keyed then table.sort(items, function(a, b) return a.key < b.key end) end
    local out = {}
    for n, item in ipairs(items) do
      out[n] = keyed and item.key .. ":" .. item.value or item.value
    end
    return c .. table.concat(out, ",") .. (keyed and "}" or "]"), e
  end
  local e = c == "\\" and string_end(s, i) or s:find("[,}%]%s]", i) or #s + 1
  if e == i then error("no value") end
  return s:sub(i, e - 1), e
end

local function sorted(args)
  local ok, out, e = pcall(parse, args, 1)
  if ok and e == #args + 1 then return out end
  return args
end

function sort_arguments(body)
  local out, from, open = {}, 1, '"arguments":"'
  while true do
    local _, start = body:find(open, from, true)
    if not start then break end
    local e = start + 1
    while true do
      e = body:find('["\\]', e)
      if not e then return body end
      if body:byte(e) == QUOTE then break end
      e = e + 2
    end
    out[#out + 1] = body:sub(from, start)
    out[#out + 1] = sorted(body:sub(start + 1, e - 1))
    from = e
  end
  out[#out + 1] = body:sub(from)
  return table.concat(out)
end

function envoy_on_request(handle)
  if not handle:headers():get("anthropic-version") then return end
  local body = handle:body()
  if not body then return end
  handle:headers():replace("content-length", tostring(body:setBytes(sort_arguments(body:getBytes(0, body:length())))))
end
