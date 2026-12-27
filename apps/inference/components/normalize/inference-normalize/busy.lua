-- Only on routes with Gufo, whose queue empties within minutes. When every
-- provider fails, callers get the last one's error, often about credit, and some
-- give up. Tell them to try again instead; format.lua has logged the real error.
local BUSY = '{"error":{"message":"This model is busy right now. Please try again shortly.",'
  .. '"type":"rate_limit_error","param":null,"code":"rate_limit_exceeded"}}'

function envoy_on_response(handle)
  local status = handle:headers():get(":status")
  if status ~= "402" and status ~= "429" then
    return
  end
  local body = handle:body()
  if body then
    body:setBytes(BUSY)
  end
  -- Reading the body yields, which invalidates any headers object fetched before.
  local headers = handle:headers()
  headers:replace(":status", "429")
  headers:replace("retry-after", "30")
  if body then
    headers:replace("content-type", "application/json")
    headers:replace("content-length", tostring(#BUSY))
  end
end
