-- Runs after the provider scripts, which set the status that the error really means.
-- Callers get a neutral message; the provider's own goes to Envoy's log.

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

-- Strings, numbers and literals stay raw JSON tokens.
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

-- Clients such as Hermes choose their recovery by the words in these messages.
local MESSAGES = {
  ["401"] = "You don't have access to this model.",
  ["402"] = "There are no credits left for this model.",
  ["403"] = "You don't have access to this model.",
  ["404"] = "We couldn't find this model or endpoint.",
  ["408"] = "The model took too long to answer. Please try again.",
  ["413"] = "This request is too large.",
  ["429"] = "You have reached the rate limit for this model. Please try again later."
}
local INVALID = "This model can't accept the request because part of it isn't valid."
local UNAVAILABLE = "This model is temporarily unavailable. Please try again later."

local TYPES = {
  ["401"] = "authentication_error",
  ["402"] = "insufficient_quota",
  ["403"] = "permission_error",
  ["404"] = "not_found_error",
  ["429"] = "rate_limit_error"
}
local CODES = { ["402"] = "insufficient_quota", ["429"] = "rate_limit_exceeded" }

-- Lua patterns, matched in this order against the provider's lowercase error.
local KNOWN = {
  {
    message = "This request was blocked by the content filter.",
    code = "content_filter",
    "content_filter", "content policy", "content exists risk", "due to safety",
    "flagged", "unsafe or sensitive", "usage policies"
  },
  {
    message = "The signature of a thinking block isn't valid.",
    "thinking.*signature", "signature.*thinking", "thinking.*cannot be modified"
  },
  {
    message = "This model doesn't support ",
    code = "unsupported_parameter",
    "extra inputs are not permitted", "unknown name", "unknown.parameter",
    "unrecognized request argument", "unsupported.parameter"
  },
  {
    message = "For this model, tool message content must be a string.",
    "expected string, got array", "expected string, got list", "text is not set",
    "tool content must be a string", "tool message content must be a string",
    "tool message must be a string"
  },
  {
    message = "This image is too large for the model.",
    code = "image_too_large",
    "image dimensions exceed", "image exceeds", "image size exceeds", "image.too.large"
  },
  {
    message = "We couldn't find a version of this model that supports tools.",
    code = "model_not_found",
    "support tool use"
  },
  {
    message = "We couldn't find this model.",
    code = "model_not_found",
    "model.not.found", "model.*does not exist", "no such model", "not a valid model",
    "unknown model", "unsupported model"
  },
  {
    message = "There are no endpoints available matching your data policy for this model.",
    "matching your data policy", "matching your guardrail"
  }
}

local LIMITS = {
  "maximum context length is (%d+)", "(%d+) maximum context length",
  "context is (%d+)", "context size %((%d+)", "context length of (%d+)",
  "context window of (%d+)", "max_model_len[^%d]*(%d+)", "tokens allowed %((%d+)",
  "tokens > (%d+) maximum"
}
local PROMPTS = {
  "(%d+) in the messages", "at least (%d+) input tokens", "(%d+) input tokens",
  "prompt has (%d+) tokens", "prompt contains (%d+) tokens", "token count %((%d+)",
  "request %((%d+) tokens", "requested about (%d+) tokens", "requested (%d+) tokens",
  "too long: (%d+) tokens"
}
local OVERFLOWS = {
  "context_length_exceeded", "context length", "context size", "context window",
  "input is too long", "maximum number of tokens", "max tokens allowed",
  "prompt exceeds max length", "prompt has %d+ tokens but", "prompt is too long", "too many tokens"
}

local function first(patterns, s)
  for _, pattern in ipairs(patterns) do
    local found = string.match(s, pattern)
    if found then
      return found
    end
  end
  return nil
end

-- Claude Code compacts the conversation when it reads "prompt is too long".
local function overflow_message(s)
  local limit, prompt = tonumber(first(LIMITS, s)), tonumber(first(PROMPTS, s))
  local input, tools = string.match(s, "(%d+) of text input, (%d+) of tool input")
  input = input or string.match(s, "(%d+) of text input")
  if input then
    prompt = tonumber(input) + (tonumber(tools) or 0)
  end
  if not limit then
    return "The prompt is too long for this model's maximum context length."
  end
  local message = string.format("this model's maximum context length is %d tokens", limit)
  if not prompt then
    return "The prompt is too long: " .. message .. "."
  elseif prompt < limit then
    return string.format("The max_tokens value is too large: %s and the prompt uses %d (available_tokens: %d).",
      message, prompt, limit - prompt)
  end
  return string.format("The prompt is too long: it has %d tokens, but %s.", prompt, message)
end

local function text(value)
  if type(value) == "string" and string.sub(value, 1, 1) == '"' then
    return string.sub(value, 2, -2)
  end
end

-- Returns the provider's words, and the request field that they are about.
local function parse_error(body)
  if type(body[1]) == "table" then
    body = body[1]
  end
  local detail = body.detail
  if type(detail) == "table" and type(detail[1]) == "table" then
    local loc = detail[1].loc
    return { text(detail[1].type), text(detail[1].msg) },
      type(loc) == "table" and text(loc[#loc]) or nil
  end
  local err = type(body.error) == "table" and body.error or body
  local raw = type(err.metadata) == "table" and text(err.metadata.raw)
  local words = {}
  for _, value in ipairs({
    text(err.code) or "", text(err.type) or text(err.status) or "",
    text(err.message) or text(body.error) or text(detail) or "", raw or "", text(err.param) or ""
  }) do
    if value ~= "" then
      words[#words + 1] = value
    end
  end
  return words, text(err.param)
end

local function describe(status, said, param)
  local s = string.lower(said)
  if status == "429" then
    if string.find(s, "overloaded") or string.find(s, "at capacity") then
      return "This model is overloaded right now. Please try again later."
    end
    local reset = string.match(s, "resets? at %d[%d:%-t ]*%d") or string.match(s, "resets? in %d+%.?%d* ?%a+")
    return MESSAGES[status] .. (reset and " It " .. string.gsub(reset, "^resets?", "resets") .. "." or "")
  elseif status == "401" or status == "402" then
    return MESSAGES[status]
  end
  for _, known in ipairs(KNOWN) do
    if first(known, s) then
      if known.code ~= "unsupported_parameter" then
        return known.message, known.code
      end
      param = param or string.match(said, "['\"`]([%w_%.]+)\\?['\"`]")
      return known.message .. (param and "the '" .. param .. "' parameter." or "one of the parameters in this request."), known.code
    end
  end
  if first(OVERFLOWS, s) then
    return overflow_message(s), "context_length_exceeded"
  end
  local cap = string.match(s, "max_[%a_]*tokens.-less than or equal to (%d+)")
    or string.match(s, "max_[%a_]*tokens.-%[%d+, ?(%d+)%]")
  if cap then
    return "max_tokens is too large for this model. It can be at most " .. cap .. "."
  elseif MESSAGES[status] then
    return MESSAGES[status]
  elseif tonumber(status) >= 500 then
    return UNAVAILABLE
  end
  return INVALID .. (param and " Please check '" .. param .. "'." or "")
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
  local content = body:getBytes(0, body:length())
  local ok, decoded = pcall(decode, content, 1)
  local said, param = content, nil
  if ok and type(decoded) == "table" then
    if decoded.jsonrpc then
      return
    end
    local words
    words, param = parse_error(decoded)
    said = table.concat(words, " ")
  end
  if param and not string.find(param, "^[%w_%.%[%]-]+$") then
    param = nil
  end
  said = string.gsub(string.sub(said, 1, 4000), "%s+", " ")
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  handle:logWarn(string.format("provider error: backend=%s status=%s %s",
    metadata and metadata["backend_name"] or "?", status, string.sub(said, 1, 1000)))
  local message, code = describe(status, said, param)
  local out = string.format('{"error":{"message":"%s","type":"%s","param":%s,"code":"%s"}}',
    message,
    TYPES[status] or tonumber(status) >= 500 and "server_error" or "invalid_request_error",
    param and '"' .. param .. '"' or "null",
    code or CODES[status] or status)
  body:setBytes(out)
  -- Reading the body yields, which invalidates any headers object fetched before.
  local headers = handle:headers()
  headers:replace("content-type", "application/json")
  headers:replace("content-length", tostring(#out))
end
