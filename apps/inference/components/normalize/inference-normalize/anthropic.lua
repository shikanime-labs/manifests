-- Anthropic answers 400 or 429 when a spend limit is reached, and 529 when it is
-- overloaded, which Envoy doesn't retry.
local function is_unpaid(body)
  return string.find(body, "enforced_spend_limit_reached", 1, true)
    or string.find(body, "You have reached your[%w ]* API usage limits")
    or string.find(body, "credit balance is too low", 1, true)
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  local status = handle:headers():get(":status")
  if not string.find(backend, "/anthropic/", 1, true) then
    return
  end
  if status == "529" then
    handle:headers():replace(":status", "503")
  elseif status == "400" or status == "429" then
    local body = handle:body()
    if body and is_unpaid(body:getBytes(0, body:length())) then
      handle:headers():replace(":status", "402")
    end
  end
end
