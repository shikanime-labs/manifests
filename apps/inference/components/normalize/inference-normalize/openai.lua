-- OpenAI answers 429 without credit, as it does for a rate limit.
local PAYMENT_CODES = {
  api_key_spend_limit_exceeded = true,
  credit_balance_exhausted = true,
  insufficient_quota = true,
  organization_spend_limit_exceeded = true,
  organization_usage_limit_exceeded = true,
  project_spend_limit_exceeded = true
}

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/openai/", 1, true)
    or handle:headers():get(":status") ~= "429" then
    return
  end
  local body = handle:body()
  if body and PAYMENT_CODES[string.match(body:getBytes(0, body:length()), '"code"%s*:%s*"([%w_]+)"') or ""] then
    handle:headers():replace(":status", "402")
  end
end
