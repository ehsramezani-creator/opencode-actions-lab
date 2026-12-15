# Local Agent Execution and Model Policy

## Architecture

`ChatGPT ↔ GitHub Issues ↔ Windows Local Agent ↔ OpenCode`

The Local Agent executes on the user's Windows machine. GitHub Actions does not provide remote access to that machine. GitHub Issues transport requests and execution-result comments.

## Trust boundaries

- GitHub issue titles and bodies are untrusted data.
- The queue monitor only retrieves and displays open issues labelled `opencode:ready`.
- The monitor does not execute issue text, call OpenCode, modify files, or publish comments.
- A separate supervised handoff script is responsible for presenting a request and obtaining interactive approval before OpenCode is called.
- The Publisher is a distinct operation and must obtain its own interactive approval.
- A GitHub comment is an external write. A commit or push is a separate external write and requires its own approval.

## Model/provider policy

- Use an exact model identifier selected by the user.
- Before a new inference, verify current model availability, input/output pricing, limits, and provider data-retention terms.
- The historical model `opencode/deepseek-v4.1-flash-free` was used successfully, but historical availability does not guarantee current availability or zero cost.
- No paid model, paid fallback, or automatic model selection is allowed.
- If the selected model is unavailable, rate-limited, or no longer explicitly free, stop and ask. Do not silently substitute another model.
- No model call is made by the read-only queue monitor.

## Required approval sequence

1. Retrieve the issue and review its complete title/body, repository, issue number, and intended scope.
2. The Local Agent displays the request as untrusted text.
3. Exact interactive `SEND` approves only that reviewed task for OpenCode. It does not authorize publication.
4. Inspect the result artifact and execution state. Confirm the attempt ID, issue number, exit code, and that the result matches the requested scope.
5. Run the Publisher separately. It validates the issue, required label, request fingerprint, persistent attempt state, and result artifact; it redacts sensitive material and displays the proposed bounded summary.
6. Only exact interactive `PUBLISH` authorizes creation of one GitHub comment.
7. The Publisher reads the created comment back and compares normalized text/hash. Independently retrieve the issue comments when validating the workflow.
8. Commit/push, if ever requested, requires a new and separate explicit approval.

Never treat `SEND` as `PUBLISH`. Never treat `PUBLISH` as commit/push approval.

## Publisher UTF-8 requirement

The Publisher must force UTF-8 at the native `gh.exe` boundary:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

- `[Console]::OutputEncoding` controls decoding of native process stdout in PowerShell.
- `$OutputEncoding` controls encoding of PowerShell pipeline text sent to native processes.
- Keep this setting inside the Publisher process; do not rely on an interactive shell's prior encoding state.
- The corrected Publisher was live-verified on Issue #12 after exact `PUBLISH`: GitHub comment created, Publisher read-back passed, and ChatGPT independently fetched the single expected comment.
- Corrected Publisher commit: `e62ca00179e1549f84af56f4d7342b5f67f96691`.

## Idempotency and failed publication rules

- The Publisher must use persistent attempt state and the recorded comment ID to detect an already-published attempt.
- If the Publisher reports a comment was created but its read-back/hash check fails, do not rerun it and do not create another comment.
- Preserve the created comment. Independently fetch the GitHub comment and diagnose the failure without another POST.
- Never run Publisher on diagnostic-only issues or on an issue without a valid matching completed/failed attempt record.
- Historical comments on Issues #8–#11 must be preserved. Issue #12 is the successful live verification and must not be reposted.

## Four-stage acceptance record

The four agreed stages remain complete:
- Stage 1: Runner success/failure/timeout — PASS.
- Stage 2: workspace access and supervised OpenCode execution with exact `SEND` — PASS.
- Stage 3: GitHub publication and ChatGPT read-back — PASS.
- Stage 4: complete supervised end-to-end cycle — PASS.

The UTF-8 Publisher correction was separate follow-up hardening. Its real live POST/read-back was verified on Issue #12 and does not reopen or replace the four-stage acceptance record.

## Repository synchronization caveat

PR #16 transferred the Local Agent source implementation into GitHub `main` on 2026-12-15 (merge commit `d06f93530b8bb0b00962c5477f572d011b76ebe3`). The source-transfer task is complete. A fresh clone is still not a zero-configuration reproduction because safe project configuration and machine-specific state/log data remain local; do not copy credentials or claim pristine-clone runtime acceptance without evidence. Preserve local changes and avoid destructive synchronization.
