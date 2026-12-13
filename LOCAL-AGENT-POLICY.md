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

## Human approval gates

1. The user reviews the complete GitHub request.
2. The exact string `SEND` authorizes only the reviewed task to be sent to OpenCode.
3. Before any write-capable operation, the user separately approves the exact file/command scope.
4. GitHub publication requires a separate exact `PUBLISH` approval. `SEND` never implies `PUBLISH`.
5. Commit and push require separate explicit approval.
6. If publication creates a comment but read-back verification fails, preserve that comment and do not retry or post a duplicate.

## Acceptance record

The four-stage acceptance workflow is already complete:
- Stage 1: Runner success/failure/timeout — PASS.
- Stage 2: Workspace access and supervised OpenCode execution with exact `SEND` — PASS.
- Stage 3: GitHub publication and ChatGPT read-back — PASS, previously demonstrated.
- Stage 4: supervised end-to-end cycle — PASS, previously confirmed.

The corrected-Publisher live read-back check tracked through Issue #9 is separate, optional follow-up validation. It does not change the completed acceptance status above.

## Corrected-Publisher attempt record (2026-12-14)

- Issue #9 received one publication attempt after exact `PUBLISH` approval. GitHub created comment ID `7680712268`; independent ChatGPT read-back confirmed exactly one comment with the expected Issue #9 / attempt marker. The Publisher reported `content mismatch`.
- Issue #10 received one publication attempt after exact `PUBLISH` approval. GitHub created comment ID `7681111549` for attempt `7ec636e4-4eba-4588-a370-d262067d032c`; independent ChatGPT read-back retrieved the complete comment and confirmed exactly one comment exists. The Publisher reported `content mismatch`: expected length 4580, actual length 4674, first differing index 502 (expected U+0393, actual U+256C). The retrieved execution log contains garbled character sequences. Encoding/serialization is a likely investigation area, not yet a proven root cause.
- Preserve both existing comments. Do not retry, repost, or create duplicates on Issues #9 or #10. Diagnose the serialization/encoding and hash comparison offline before any future publication test.
- These follow-up failures do not invalidate the previously completed four-stage acceptance record.
