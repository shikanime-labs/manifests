-- Nous answers 404 for a paid model without credit, and once a free period is over.
local function is_unpaid(body)
  return string.find(body, '"insufficient_credits_for_paid_model"', 1, true)
    or string.find(body, '"message"%s*:%s*"[^"]*requires available credits')
    or string.find(body, '"message"%s*:%s*"[^"]*[Ff]ree period[^"]*ended')
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/nous/", 1, true)
    or handle:headers():get(":status") ~= "404" then
    return
  end
  local body = handle:body()
  if body and is_unpaid(body:getBytes(0, body:length())) then
    handle:headers():replace(":status", "402")
  end
end
