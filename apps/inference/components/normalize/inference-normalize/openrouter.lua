-- OpenRouter answers 403 when an organization's budget is spent.
function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/openrouter/", 1, true)
    or handle:headers():get(":status") ~= "403" then
    return
  end
  local body = handle:body()
  if body and string.find(body:getBytes(0, body:length()), '"message"%s*:%s*"[^"]*[Bb]udget limit exceeded') then
    handle:headers():replace(":status", "402")
  end
end
