-- DeepSeek charges double at these hours (UTC), Monday to Friday.
-- Models ending in ":premium" accept that price.
local PEAK_HOURS = { [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [9] = true }

local function is_peak()
  local now = os.date("!*t")
  return PEAK_HOURS[now.hour] == true and now.wday > 1 and now.wday < 7
end

-- Envoy never retries a response made by a filter, only one from the provider.
-- So send a GET, which runs no model, and turn its refusal into a rate limit.
-- The next attempt keeps the changed method, so it is put back first.
function envoy_on_request(handle)
  local headers = handle:headers()
  local metadata = handle:streamInfo():dynamicMetadata()
  local previous = metadata:get("shikanime.deepseek")
  if previous and previous["refused"] then
    headers:replace(":method", "POST")
  end
  local backend = headers:get("x-backend-name") or ""
  local premium = string.match(headers:get("x-ai-eg-model") or "", ":premium$") ~= nil
  local refused = string.find(backend, "/deepseek/route/", 1, true) ~= nil and not premium and is_peak()
  if refused then
    headers:replace(":method", "GET")
  end
  metadata:set("shikanime.deepseek", "refused", refused)
end

function envoy_on_response(handle)
  if handle:streamInfo():dynamicMetadata():get("shikanime.deepseek")["refused"] then
    handle:headers():replace(":status", "429")
  end
end
