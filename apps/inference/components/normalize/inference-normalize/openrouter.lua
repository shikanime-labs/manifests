-- OpenRouter answers 403 when an organization's budget is spent, and 400 when a
-- model that always reasons gets a request with reasoning turned off.
function envoy_on_response(handle)
	local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
	local backend = metadata and metadata["backend_name"] or ""
	local status = handle:headers():get(":status")
	if not string.find(backend, "/openrouter/", 1, true) or (status ~= "400" and status ~= "403") then
		return
	end
	local body = handle:body()
	if not body then
		return
	end
	local text = body:getBytes(0, body:length())
	if status == "403" and string.find(text, '"message"%s*:%s*"[^"]*[Bb]udget limit exceeded') then
		handle:headers():replace(":status", "402")
	elseif status == "400" and string.find(text, "Reasoning is mandatory", 1, true) then
		-- 503 is retried, so the request moves on to the next provider.
		handle:headers():replace(":status", "503")
	end
end
