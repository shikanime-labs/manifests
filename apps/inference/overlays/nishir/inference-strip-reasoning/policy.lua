local cjson = require "cjson.safe"

local REASONING_KEYS = { "reasoning_content", "reasoning", "reasoning_details" }

-- providers whose chains reach strict schema upstreams
local function scoped(model, prefixes)
  for prefix, _ in pairs(prefixes) do
    if string.sub(model, 1, #prefix) == prefix then
      return true
    end
  end
  return false
end

-- clear the reasoning trace from one assistant message
local function strip_reasoning(message)
  if type(message) ~= "table" or message.role ~= "assistant" then
    return false
  end
  local dirty = false
  for _, key in ipairs(REASONING_KEYS) do
    if message[key] ~= nil then
      message[key] = nil
      dirty = true
    end
  end
  return dirty
end

local function handle_chat_request(handle)
  local body = handle:body()
  if body == nil then
    return
  end
  local req = cjson.decode(body:getBytes(0, body:length()))
  if type(req) ~= "table" or type(req.messages) ~= "table" then
    return
  end
  local ctx = handle:filterContext()
  local prefixes = type(ctx) == "table" and ctx.prefixes or {}
  if type(prefixes) ~= "table" or not scoped(req.model or "", prefixes) then
    return
  end
  local dirty = false
  for _, message in ipairs(req.messages) do
    if strip_reasoning(message) then
      dirty = true
    end
  end
  if dirty then
    local out = cjson.encode(req)
    body:setBytes(out)
    handle:headers():replace("content-length", tostring(#out))
  end
end

function envoy_on_request(handle)
  local path = handle:headers():get(":path") or ""
  if string.find(path, "/v1/chat/completions") then
    handle_chat_request(handle)
  end
end
