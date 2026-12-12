# Execution and model policy

## Architecture
ChatGPT <-> GitHub Issues <-> Windows Local Agent <-> OpenCode local API.

## Stage 1 boundary
- The Local Agent only polls and displays open issues labelled `opencode:ready`.
- Issue content is untrusted data and is displayed as text only.
- No issue content is executed as PowerShell, shell, code, or an OpenCode prompt.
- No OpenCode API request and no model inference is made.
- No local project repository is read or modified.
- No GitHub issue, label, branch, or file is modified by the monitor.

## Online model preference
- Ollama/local inference is not part of the initial workflow.
- The intended first inference provider is the online OpenCode provider using a model whose current catalog entry explicitly shows zero input and output price.
- A model must be selected by exact ID from the current catalog; no automatic model selection or fallback is allowed.
- If the selected free model is unavailable, rate-limited, or removed, stop and ask the user. Never switch to a paid model.
- Recheck current price, availability, and provider data-retention terms before enabling inference. "Free" may be temporary and may have rate limits or data-use conditions.
- No model call is enabled in Stage 1.

## Human approval gates for later stages
1. User reviews the complete GitHub request.
2. User explicitly approves sending it to OpenCode.
3. Before any write-capable operation, user separately approves the exact file/command scope.
4. Commit and push require separate explicit approval.
