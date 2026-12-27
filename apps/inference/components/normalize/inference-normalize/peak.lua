-- Z.ai and DeepSeek charge double at these hours (UTC), Monday to Friday.
local PEAK_HOURS = {
  ["deepseek"] = { [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [9] = true },
  ["z-ai"] = { [6] = true, [7] = true, [8] = true, [9] = true }
}

local function is_peak(backend)
  local hours = PEAK_HOURS[string.match(backend, "^[^/]+/([^/]+)/") or ""]
  local now = os.date("!*t")
  return hours ~= nil and hours[now.hour] == true and now.wday > 1 and now.wday < 7
end

-- Envoy never retries a response made by a filter, only one from the provider.
-- So send a GET, which runs no model, and turn its refusal into a rate limit.
-- Retries keep the changed method, so every attempt sets it.
function envoy_on_request(handle)
  local headers = handle:headers()
  local peak = is_peak(headers:get("x-backend-name") or "")
  headers:remove("x-backend-name")
  headers:replace(":method", peak and "GET" or "POST")
  handle:streamInfo():dynamicMetadata():set("shikanime.peak", "refused", peak)
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("shikanime.peak")
  if metadata and metadata["refused"] then
    handle:headers():replace(":status", "429")
  end
end
