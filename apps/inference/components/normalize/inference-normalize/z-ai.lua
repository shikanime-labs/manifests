-- Z.ai answers 429 without credit, as it does for a rate limit.
local PAYMENT_CODES = {
  ["1113"] = true, -- no balance
  ["1309"] = true, -- plan expired
  ["1314"] = true -- enterprise plan expired
}

-- Z.ai counts double at these hours (UTC), Monday to Friday.
-- Models ending in ":premium" accept that price.
local PEAK_HOURS = { [6] = true, [7] = true, [8] = true, [9] = true }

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
  local previous = metadata:get("shikanime.z-ai")
  if previous and previous["refused"] then
    headers:replace(":method", "POST")
  end
  local backend = headers:get("x-backend-name") or ""
  local premium = string.match(headers:get("x-ai-eg-model") or "", ":premium$") ~= nil
  local refused = string.find(backend, "/z-ai/route/", 1, true) ~= nil and not premium and is_peak()
  if refused then
    headers:replace(":method", "GET")
  end
  metadata:set("shikanime.z-ai", "refused", refused)
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata()
  if metadata:get("shikanime.z-ai")["refused"] then
    handle:headers():replace(":status", "429")
    return
  end
  local gateway = metadata:get("io.envoy.ai_gateway")
  local backend = gateway and gateway["backend_name"] or ""
  if not string.find(backend, "/z-ai/route/", 1, true)
    or tonumber(handle:headers():get(":status")) < 400 then
    return
  end
  local body = handle:body()
  if body and PAYMENT_CODES[string.match(body:getBytes(0, body:length()), '"code"%s*:%s*"?(%d+)') or ""] then
    handle:headers():replace(":status", "402")
  end
end
