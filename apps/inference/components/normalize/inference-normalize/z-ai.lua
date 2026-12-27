-- Z.ai answers 429 without credit, as it does for a rate limit.
local PAYMENT_CODES = {
  ["1113"] = true, -- no balance
  ["1309"] = true, -- plan expired
  ["1314"] = true -- enterprise plan expired
}

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  if not string.find(backend, "/z-ai/", 1, true)
    or tonumber(handle:headers():get(":status")) < 400 then
    return
  end
  local body = handle:body()
  if body and PAYMENT_CODES[string.match(body:getBytes(0, body:length()), '"code"%s*:%s*"?(%d+)') or ""] then
    handle:headers():replace(":status", "402")
  end
end
