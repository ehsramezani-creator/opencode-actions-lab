# Local Agent Execution and Model Policy

## Repository baseline

The current source baseline for the Local Agent implementation is the GitHub branch `publish/remaining-local-agent` in `ehsramezani-creator/opencode-actions-lab`.

The following eight files were compared between the local working copy and that branch using Git object hashes. All eight matched at branch commit `67369acbcfa55e22ba32f8ef096ee1415b583f0e`:

- `local-agent/Invoke-ApprovedRequest.ps1`
- `local-agent/Request-State.ps1`
- `local-agent/Recover-InterruptedRequest.ps1`
- `local-agent/Watch-Requests.ps1`
- `local-agent/Publish-ExecutionResult.ps1`
- `vscode-extension/package.json`
- `vscode-extension/extension.js`
- `.vscode/tasks.json`

This is a content-match result for these paths only, not a claim that all local files, backups, logs, or untracked artifacts are synchronized. These eight paths were absent from the inspected `main` branch at the time of verification. Do not silently substitute `main` for the verified working branch or claim that a fresh clone of `main` contains the complete Local Agent implementation.

## Architecture

`ChatGPT ↔ GitHub Issues ↔ Windows Local Agent ↔ OpenCode`

The Local Agent executes on the user's Windows machine. GitHub Actions does not provide remote access to that machine. GitHub Issues transport requests and execution-result comments.

## Trust boundaries

- GitHub issue titles and bodies are untrusted data.
- The queue monitor retrieves and displays open issues labelled `opencode:ready`.
- The monitor is read-only: it does not execute issue text, call OpenCode, modify files, or publish comments.
- A separate supervised handoff script presents a request and obtains interactive approval before OpenCode is called.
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
8. Commit/push, if requested, requires a new and separate explicit approval.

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

## Live-output and child-process diagnostic record — Issue #15

Verified on the Windows Local Agent:

- The VS Code Local Agent Monitor displayed OpenCode output live.
- The runner captured OpenCode process output and wrote it to the attempt's live-output file with `[STDOUT]` / `[STDERR]` labels.
- Issue #15 executed one inline child PowerShell command without reading an external file.
- Both child markers appeared: `CHILD_STDOUT_MARKER` and `CHILD_STDERR_MARKER`.
- The command ended with explicit exit 0 and OpenCode reported successful invocation. The child exit code was not independently queried by the parent process.
- Historical Issue #15 exposed child output as one combined capture, so that diagnostic alone did not verify independent stream routing. The later Stage 5 prepared-clone Runner acceptance captured child stdout and stderr independently without cross-contamination; that Runner stream-separation acceptance is complete.

Issues #13 and #14 are failed/incomplete diagnostic attempts, not evidence of child execution: #13 was blocked by shell permission prompting; #14 was blocked by external-directory permission denial. Issue #15 is the successful child-execution test.

No Publisher was run and no GitHub comment was created for Issues #13–#15. Diagnostic `SEND` approval does not imply `PUBLISH` approval. A Local Agent state of `completed` means the OpenCode CLI exited successfully; it does not by itself prove every task assertion passed.

## Git operations and publication boundary

- No automatic commit, push, branch promotion, or merge is permitted.
- Any Git write requires the user's explicit approval for that specific operation.
- Keep the verified working branch as the current Local Agent source baseline until a separately approved promotion is performed.
- Preserve local untracked backups, logs, and state. Do not run destructive cleanup, hard reset, or blind rebase/pull against a divergent working copy.
