-- Google answers 429 without credit, and gives a rate limit's delay in the body only.
function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/google/", 1, true)
    or handle:headers():get(":status") ~= "429" then
    return
  end
  local body = handle:body()
  if body == nil then
    return
  end
  local content = body:getBytes(0, body:length())
  local headers = handle:headers()
  if string.find(content, '"message"%s*:%s*"[^"]*prepayment credits are depleted') then
    headers:replace(":status", "402")
    return
  end
  local delay = tonumber(string.match(content, '"retryDelay"%s*:%s*"([%d.]+)s"'))
  if delay and not headers:get("retry-after") then
    headers:replace("retry-after", tostring(math.ceil(delay)))
  end
end
