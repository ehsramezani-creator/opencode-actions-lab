# Local Agent Implementation Status

Last updated: 2026-12-16

## Current project status

| Group | Status | Closure record |
|---|---|---|
| Group 1 — Security and release closure | **CLOSED** | PR #30 merged; exact saved-output redaction implementation passed focused synthetic regression 10/10 before merge. Runner model pinning passed at the inspected code path. Shell-bypass resistance and provider-internal fallback remain accepted `NOT VERIFIED` limitations, not PASS claims. |
| Group 2 — VS Code task/runtime | **CLOSED — scoped PASS** | Watcher task entry-point and Extension Host restart/re-activation behavior observed in VS Code. |
| Group 3 — Independent clean-clone reproducibility | **DEFERRED / NOT VERIFIED** | Requires a separate physical computer; none is currently available. |
| Final acceptance | **BLOCKED** | Group 3 is the sole outstanding item unless explicitly accepted by the user as a sign-off limitation. |

The only authoritative active checklist is [REMAINING-TASKS.md](REMAINING-TASKS.md). No additional tests, reviews, checks, or acceptance categories are authorized.

## Group 1 — Security and release closure

- PR #30 merged into `main`; merge commit: `5f87b78c3ad1ed4288218f047a75ab7f7222c109`.
- The merged `ConvertTo-SafeLogText` implementation is the exact implementation that passed the focused 10/10 synthetic redaction regression. No repeat regression was needed after merge.
- Runner-level explicit model pinning to `opencode/deepseek-v4.1-flash-free` and no automatic alternate-model selection in the inspected Runner path: **PASS for that code path**.
- Additional session-database evidence collected on 2026-12-16: for the inspected session, all five assistant messages recorded `model.id=deepseek-v4.1-flash-free` and `model.providerID=opencode` (variant `default`). This confirms consistent model/provider metadata in those assistant message records; it does not prove which backend model the provider ultimately served.
- A bounded non-interactive shell probe allowed the configured `Write-Output` probe. `Get-Date`, `cmd.exe /c ...`, and nested `powershell.exe ...` each triggered permission requests and were auto-rejected because the run was non-interactive. This is limited supporting evidence only; it does **not** establish shell-bypass resistance.
- The user explicitly accepted these two limitations for sign-off: shell-bypass resistance — `NOT VERIFIED`; OpenCode/provider-internal model fallback — `NOT VERIFIED`. Neither is a PASS claim; neither is to be probed again under the current scope.
- Model/provider documentation was reviewed on 2026-12-16. No inference was executed during that documentation review; live account availability and account-specific quota were not established.

## Group 2 — VS Code task/runtime

- The VS Code task `Local Agent: Start Watcher` launched the Watcher in the clean clone and displayed its persistent read-only monitor banner and GitHub CLI authentication status.
- The extension was launched using `--extensionDevelopmentPath`; its `Local Agent` Explorer view appeared.
- After `Developer: Restart Extension Host`, the Explorer view reappeared and `Developer: Show Running Extensions` listed `Local Agent Monitor`.
- Result: **PASS for the scoped task entry-point and Extension Host restart/re-activation behavior**.
- No Runner, Publisher, model call, or GitHub write occurred during this Group 2 acceptance.
- Group 2 is closed. Do not repeat or reopen its accepted checks.

## Group 3 — Independent clean-clone reproducibility

- Status: **DEFERRED / NOT VERIFIED**.
- The required evidence is a fresh clone on a separate physical computer. The user confirmed that no second computer is currently available.
- A second clone/folder on the current computer is not equivalent evidence.
- When that computer becomes available, do not transfer credentials, machine state, runtime State/Logs, backups, or other machine-specific data.
- This is the sole outstanding checklist item.

## Recorded completed implementation and acceptance evidence

The following work is closed and must not be reintroduced as remaining work:

- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode execution with exact SEND; GitHub publication/read-back; supervised end-to-end.
- Publisher UTF-8 live verification on Issue #12; Publisher read-back and independent ChatGPT read-back passed. Comment ID: `7681488021`.
- Issue #29 bounded real Runner artifact → Publisher redaction/detector → separate exact PUBLISH → exactly one comment → Publisher read-back and independent ChatGPT read-back. Comment ID: `7765407158`; published comment contained zero canary occurrences.
- Issues #27/#28 bounded runtime .env read-deny/edit-deny evidence and tested non-interactive shell approval rejection. No real-secret access occurred.
- Runner stdout/stderr separation; isolated success/failure/timeout outcomes; parent and timeout-child cleanup in those isolated scenarios.
- Runner fingerprint reconciliation and focused regression; PR #26 merged at `1f8f290802a919c7c656aed36d3627f78edfa36e`.
- Issue #25 actual Windows Watcher in-run edit deferral and post-completion `changed-needs-review` transition. The intermediate T3 snapshot was not captured; this remains an evidence limitation, not an open task.
- Issue #13 VS Code live output and attempt-specific output registration; Explorer/request-list; Watcher tray stop/restart UI.
- Recovery exact process-identity checks and fail-closed behavior; separate controlled parent/child process-tree helper test; actual VS Code Recovery task with exact RECOVER; synthetic record cleanup; unchanged non-test records; preserved State ACL/SDDL.
- Clean-clone static acceptance and prepared-clone acceptance evidence.
- 2026-12-16 local integration batch: Runner redaction regression 10/10; all five active Local Agent PowerShell scripts parsed; `opencode.json`, `.vscode/tasks.json`, and `vscode-extension/package.json` parsed; all four actual VS Code task labels were present; `vscode-extension/extension.js` passed `node --check`.
- PR #21 Watcher correction, PR #22 documentation update, PR #26 fingerprint reconciliation, and PR #30 redaction correction are merged into `main`.

## Recovery behavior boundary

`Recover-InterruptedRequest.ps1` intentionally rejects recovery while the registered original process is active; it does not call `Stop-RegisteredRequestProcess`. The separate process-tree helper test demonstrated termination of a controlled PowerShell parent/child tree, but does not establish that Recovery itself terminates an active process tree. This fail-closed behavior is intentional and is not an outstanding task.

## Final acceptance decision

**BLOCKED — Group 3 pending.**

Groups 1 and 2 are closed. The two Group 1 security/model limitations are explicitly accepted as `NOT VERIFIED`, not represented as passed. Group 3 remains deferred because a separate physical computer is unavailable. Do not announce `PROJECT COMPLETE` unless Group 3 is completed or the user explicitly accepts it as a limitation for sign-off.