-- Mistral answers 403 for some billing errors, and for a model outside the plan.
local function is_unpaid(body)
  local kind = string.match(body, '"type"%s*:%s*"([%w_]+)"') or ""
  return kind == "tier_not_allowed" or string.find(kind, "billing_", 1, true) == 1
end

-- Mistral refuses reasoning_content and some reasoning_effort levels, which the
-- other providers accept.
local function is_reasoning_refused(body)
  return string.find(body, "reasoning_effort", 1, true)
    or string.find(body, '"extra_forbidden"', 1, true)
      and string.find(body, '"reasoning_content"%s*%]')
end

function envoy_on_response(handle)
  local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
  local backend = metadata and metadata["backend_name"] or ""
  local status = handle:headers():get(":status")
  if not string.find(backend, "/mistral/", 1, true)
    or (status ~= "400" and status ~= "403" and status ~= "422") then
    return
  end
  local body = handle:body()
  if not body then
    return
  end
  local text = body:getBytes(0, body:length())
  if status == "403" and is_unpaid(text) then
    handle:headers():replace(":status", "402")
  elseif status ~= "403" and is_reasoning_refused(text) then
    -- 503 is retried, so the request moves on to the next provider.
    handle:headers():replace(":status", "503")
  end
end
