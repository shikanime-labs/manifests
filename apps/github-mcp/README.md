# github-mcp

GitHub's MCP server, read-only. The inference gateway serves it at
`https://inference.i.shikanime.studio/mcp/github`.

It holds no GitHub token. A client sends its own in the
`X-GitHub-Authorization` header, as `Bearer <token>`, next to the gateway's API
key. The gateway passes it on as `Authorization`.
