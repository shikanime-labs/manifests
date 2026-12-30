-- llama.cpp answers 400 when the prompt doesn't fit its context, which the next provider may take.
function envoy_on_response(handle)
	local metadata = handle:streamInfo():dynamicMetadata():get("io.envoy.ai_gateway")
	local backend = metadata and metadata["backend_name"] or ""
	if not string.find(backend, "/nishir-mesh/route/", 1, true) or handle:headers():get(":status") ~= "400" then
		return
	end
	local body = handle:body()
	if body and string.find(body:getBytes(0, body:length()), '"exceed_context_size_error"', 1, true) then
		handle:headers():replace(":status", "503")
	end
end
