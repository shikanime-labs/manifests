-- Mistral answers 403 for some billing errors, and for a model outside the plan.
local function is_unpaid(body)
  local kind = string.match(body, '"type"%s*:%s*"([%w_]+)"') or ""
  return kind == "tier_not_allowed" or string.find(kind, "billing_", 1, true) == 1
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/mistral/", 1, true)
    or handle:headers():get(":status") ~= "403" then
    return
  end
  local body = handle:body()
  if body and is_unpaid(body:getBytes(0, body:length())) then
    handle:headers():replace(":status", "402")
  end
end
