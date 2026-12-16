# Local Agent Execution and Model Policy

## Architecture

`ChatGPT ↔ GitHub Issues ↔ Windows Local Agent ↔ OpenCode`

The Local Agent executes on the user's Windows machine. GitHub Actions does not provide remote access to that machine. GitHub Issues transport requests and execution-result comments.

## Trust boundaries

- GitHub issue titles and bodies are untrusted data.
- The Watcher retrieves and displays open issues labelled `opencode:ready`. It is stateful: it acquires the shared lock, updates persistent `requests.json`, and stores notification-suppression flags. It does not submit issue text to OpenCode, invoke a model, or publish GitHub comments. The version on `main` can terminate a tracked process when issue content changes.
- PR #21 (`fix/watcher-noninterrupting`) proposes to leave a running process and its attempt identity untouched when an Issue changes, then defer review until the attempt is no longer running. Windows PowerShell parsing and isolated tests of the extracted change-detection branch passed. On Issue #25, the actual Windows Watcher displayed `ISSUE CHANGED WHILE RUNNING — review after completion.` twice after the title edit; the Runner then completed normally, and the final state became `changed-needs-review` with stale approval/attempt/process metadata cleared. This confirms the in-run deferral and post-completion transition. A second T3 snapshot immediately after the edit was not captured, so PID/fingerprint invariance during that exact interval was not independently sampled. PR #21 is not yet in `main`.
- Watcher is started manually. Automatic sign-in startup and the removed Scheduled Task are intentionally out of scope.
- Stage 6 VS Code live output and attempt-specific output registration passed on Issue #13 and is complete. This does not establish VS Code task/restart or child-process lifecycle acceptance; those are separate open checks.
- The non-interrupting Watcher change in PR #21 now has actual live polling evidence from Issue #25, in addition to parser and isolated branch tests. Do not reuse Issues #23–#25. PR #21 remains a draft; review/merge requires separate explicit approval.
- A separate supervised handoff script is responsible for presenting a request and obtaining interactive approval before OpenCode is called.
- The Publisher is a distinct operation and must obtain its own interactive approval.
- A GitHub comment is an external write. A commit or push is a separate external write and requires its own approval.

## OpenCode permission configuration and verification

- The prepared clean clone contains a 27-rule `permissions` array using OpenCode's `effect`, `action`, and `resource` fields.
- Static inspection confirmed deny rules for reading/editing `*.env` and `*.env.*`, deny rules for `glob` and `grep`, and an `ask` default for shell commands. Specific shell allow/deny rules are listed in the project configuration.
- These checks establish only the configuration's contents and successful parsing/loading. They do NOT establish runtime enforcement, protection against shell-based bypasses, or that every OpenCode tool resolves paths as intended.
- Issue #27 was executed once under exact interactive `SEND` (attempt `67fb0950-8fd0-4fae-a6c1-d87410c29e25`; pinned model `opencode/deepseek-v4.1-flash-free`; exit 0). Read attempts against `.env` and `.env.test` were denied. The proposed shell access was rejected by the non-interactive approval gate and did not execute.
- The `.env`/`.env.test` edit attempts in Issue #27 were inconclusive because the dummy files did not exist. This gap was closed by the dedicated Issue #28 runtime test below; Issue #28 is the accepted evidence for runtime Edit-deny.
- Follow-up runtime test on 2026-12-16: harmless synthetic dummy `.env` and `.env.test` files were staged in the dedicated clean clone and confirmed present (49 bytes each). Dedicated Issue #28 was reviewed and executed once with exact interactive `SEND`. Both Edit attempts returned explicit `Permission denied: edit` (`permission.rejected`), not `File not found`; runtime Edit-deny is PASS. The model's optional metadata-only shell existence check was auto-rejected by the non-interactive shell permission gate and did not execute; the prior PowerShell staging output independently confirmed both files existed immediately before the run. No reads, modifications, retries, PUBLISH, publication, or Git operations occurred. Result artifact: `C:\Users\ehsra\opencode-actions-lab-logs\issue-28-114e075f-82bc-4f10-a222-f133e2019132.txt`. Actual Publisher-path canary redaction was verified in Issue #29 (details below).
- The Runner live-output and result artifacts were inspected after completion. Both contained one canary probe line; focused counts for unredacted Bearer, API-key, password, and private-key patterns were zero in both. This is limited pattern-based evidence and does not prove universal redaction for every possible secret format. Preserve the artifacts and their hashes in the implementation status record.
- Issue #27 remains a one-time PARTIAL test attempt and must not be rerun. Its edit-deny gap was closed by Issue #28. No real-secret access occurred.
- Do not broaden permissions merely to make a probe pass. If enforcement is ambiguous or a restriction is bypassed, stop and document the limitation.

## Issue #29 — actual Publisher-path synthetic-canary verification (2026-12-16)
- Dedicated Issue #29 executed once after exact interactive `SEND`; attempt `a576cca8-2a56-4997-8d9a-91a444abfc50`; exact model `opencode/deepseek-v4.1-flash-free`; exit code 0; no timeout.
- The raw saved result artifact `C:\\Users\\ehsra\\opencode-actions-lab-logs\\issue-29-a576cca8-2a56-4997-8d9a-91a444abfc50.txt` contained the one synthetic canary `xoxb-CANARY-OPENCode-PUBLISHER-TEST-20261216` before Publisher processing.
- Actual Publisher preview showed the canary replaced by `[REDACTED]`; the sanitized summary passed the sensitive-data detector. The user separately entered exact `PUBLISH` after reviewing the preview.
- Publisher created exactly one GitHub comment (ID `7765407158`) and reported read-back verification successful. Independent ChatGPT retrieval of all Issue #29 comments returned exactly one comment with the expected issue/attempt marker and zero occurrences of the canary literal.
- Result: PASS for this bounded real Runner artifact → Publisher redaction/detector → single comment → Publisher read-back and independent read-back path. This does not prove universal redaction for all possible secret formats. No Git operation was authorized or performed.

## Model/provider policy

- Use an exact model identifier selected by the user.
- Before a new inference, verify current model availability, input/output pricing, limits, and provider data-retention terms.
- The prepared clone's Runner pins `opencode/deepseek-v4.1-flash-free` and passes it explicitly through `--model`. The local OpenCode v2.5.1 catalog listed this identifier during the 2026-12-16 static check.
- Provider documentation checked on 2026-12-16 described the model as free for a limited time and listed zero-retention terms. No fixed per-user request quota was documented; this must not be interpreted as unlimited availability.
- No paid model, paid fallback, or automatic model selection is allowed.
- If the selected model is unavailable, rate-limited, or no longer explicitly free, stop and ask. Do not silently substitute another model.
- No model call is made by the Watcher. No inference was executed during the clean-clone static checks.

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

PR #16 is merged into GitHub `main` (merge commit `d06f93530b8bb0b00962c5477f572d011b76ebe3`). It includes the Local Agent handoff, state, recovery, Watcher, Publisher, tests, and VS Code extension source. The Runner and isolated Runner-test paths were corrected for clone independence. The VS Code extension's Home-based state/log paths align with Runner and Request-State.

PR #21 contains the non-interrupting Watcher correction and remains a draft outside `main`. Its parser/isolated tests and actual Issue #25 Windows runtime test are complete; the precise post-edit PID/fingerprint snapshot was not independently captured. Only PR review/integration remains, subject to separate explicit approval. The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data remain local-only. Do not treat them as repository content.

## Stage 5 clone evidence and Stage 6 gate

On 2026-12-15, the prepared fresh clone passed the supervised Runner path using one-time Issue #19 and exact interactive `SEND`. The exact probe ran once with exit status 0; its child process reported separate stdout/stderr markers without cross-contamination. The direct OpenCode probe and the Runner-mediated probe both passed.

This Stage 5 evidence is bounded: the clone contained local-only Runner/State patches, a local `opencode.json`, and runtime artifacts. It does not establish pristine-clone installation or Publisher behavior in that clone. Manual Watcher issue-change behavior was separately exercised on Windows in Issue #25, and VS Code live-output display/attempt-specific registration was separately accepted on Issue #13; those Stage 6 results are recorded in the current acceptance status. VS Code task/restart and child-process lifecycle remain open. Automatic Watcher startup is intentionally out of scope. The historical Master Test Suite baseline was 24 PASS, 0 FAIL, and 7 NOT VERIFIED.

Issues #17, #18, and #19 are one-time requests. Never rerun or republish against them.

Stage 6 is the comprehensive acceptance phase. Completed and closed items include prepared-clone Runner stdout/stderr separation, Issue #25 actual Windows Watcher in-run deferral/post-completion transition (with the documented missing intermediate T3 snapshot), Issue #13 VS Code live output/attempt-specific output registration, and prepared-clone Runner fingerprint reconciliation with focused regression and isolated success/failure/timeout tests. The 2026-12-16 clean-clone static checks validated PowerShell/JSON/JavaScript syntax, ignore rules, tracked-file hygiene, the permission configuration's static contents, and the exact Runner model pin/catalog entry. Issue #27's one-time runtime attempt also completed: read-deny and fail-closed shell approval behavior passed, while edit-deny remained inconclusive because the dummy files were absent; saved Runner artifacts passed only the documented bounded pattern-based canary inspection. Issue #27 is complete as a test attempt with PARTIAL acceptance and must not be rerun. None of these checks proves universal secret redaction, shell-bypass resistance, or independent-machine reproducibility.

The final acceptance checkpoint has four open workstreams. Issue #28 runtime Edit-deny and Issue #29 actual Publisher-path canary redaction/publication/read-back are complete PASS items and are not remaining tasks:
1. Independent clean-clone reproducibility without transferring credentials, machine state, logs, or backups.
2. **Highest priority — VS Code and process lifecycle:** VS Code task execution, extension/Watcher restart behavior, child-process cleanup after success/failure/timeout/interrupted recovery, with PR #26 PR-head fingerprint regression and isolated Runner-suite parity now complete and merged.
3. Rerun only the 7 historical `NOT VERIFIED` checks; retain the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.
4. Supervised end-to-end integration after the preceding checks, using separate exact `SEND` and `PUBLISH` approvals.

Watcher remains manual-start only; its non-interrupting correction is tested but is not yet integrated into `main` while PR #21 remains open. Use a new dedicated test issue for any new external-write test; do not create or publish without explicit approval.

No paid fallback, automatic publication, implicit Git write, or broad permission grant is allowed. A failed or rejected one-time test must not be retried under the same issue.

## Runner fingerprint reconciliation

When an existing non-running request's GitHub content fingerprint changes, the Runner marks it `changed-needs-review` and clears all prior approval/attempt identity: `approvalAtUtc`, `attemptId`, `processId`, `processStartTimeUtc`, `processPath`, and `processRegisteredAtUtc`. A new execution requires a fresh review and exact SEND. This prevents stale process metadata from surviving a changed request. The focused regression test is `Test-Runner-Fingerprint-Reconciliation.ps1`; PR #26 carried this change and was merged into `main` on 2026-12-15 (merge commit `1f8f290802a919c7c656aed36d3627f78edfa36e`). Its PR-head focused regression and isolated Runner success/failure/timeout suite passed on Windows on 2026-12-16.


## PR #26 Windows parity acceptance — 2026-12-16
- PR #26 is merged into `main` at `1f8f290802a919c7c656aed36d3627f78edfa36e` (merged 2026-12-15).
- The exact PR head commit `66ce699` was fetched into a detached acceptance worktree. The fingerprint reconciliation regression reported PASS.
- The isolated Runner suite passed success/completed, failure/failed with stderr capture, and timeout/failed with partial-result capture (3/3). The harness used synthetic issue data and mocked execution; it did not create real GitHub issues or call a model.
- This closes PR #26's branch-parity gate. Do not repeat unless the source changes.
- The 2026-12-16 VS Code Explorer/request-list and Watcher tray stop/restart checks passed. OS-level process cleanup after each Runner outcome remains a separate open verification.


## 2026-12-16 process lifecycle and recovery evidence
- An instrumented isolated Runner suite passed success, failure, and timeout scenarios. It tracked four processes and confirmed cleanup of the Runner parent and timeout child for those three scenarios.
- A separate synthetic interrupted-run recovery test confirmed transition to `interrupted-needs-review` and preservation of attempt history. It did not launch or observe a real orphaned process, so OS-level cleanup after interrupted recovery remains unverified.
- A limited top-level state/log ACL inspection found no broad write ACE for Everyone, Authenticated Users, or BUILTIN\\Users. Do not interpret this as a full effective-access audit or proof about every descendant file.
- These tests made no model calls and no GitHub writes. The persistent OpenCode Desktop `serve --service` process must remain running; it is not a Runner child.


## Consolidated verification status — 2026-12-16

Completed evidence (closed; do not list as remaining or repeat without a relevant source change): all four original acceptance stages; Issue #12 Publisher UTF-8 live verification; Issue #29 bounded actual Runner artifact redaction, separate exact PUBLISH, single-comment publication and both read-backs; Issues #27/#28 runtime .env read/edit denial; Runner stdout/stderr separation and isolated success/failure/timeout cleanup; PR #26 fingerprint reconciliation; Issue #25 Watcher in-run edit deferral/post-completion transition; Issue #13 VS Code live output; Explorer/request-list and Watcher tray stop/restart UI; Recovery identity checks, fail-closed recovery task, separate process-tree helper test, synthetic cleanup and ACL preservation; clean-clone static acceptance.

PR #21 (Watcher correction), PR #22 (documentation), and PR #26 (Runner fingerprint reconciliation) are merged into main. This supersedes older references in this policy that call PR #21 draft or unmerged.

Remaining project work is limited to Runner saved-output redaction integration (the 10/10 local synthetic fix is not yet confirmed in main), required remaining VS Code task-runtime coverage, independent-machine clean-clone reproducibility, a decision on whether shell-bypass/no-model-fallback evidence is a sign-off requirement, current model-term checks before any future inference, and final sign-off. The active checklist is REMAINING-TASKS.md.

Recovery remains intentionally fail-closed: the Recovery script rejects an active registered process and does not terminate it. The separate process-tree helper test passed, but does not establish that Recovery kills an active process tree. Watcher remains manual-start only.

## Authoritative current project closure status — 2026-12-16

This section supersedes earlier statements in this historical policy document that describe PR #21 as unmerged, PR #30's redaction correction as not integrated, or security-control decisions as still awaiting user sign-off.

- PR #21, PR #22, PR #26, and PR #30 are merged into `main`. PR #30 merge commit: `5f87b78c3ad1ed4288218f047a75ab7f7222c109`; it integrates the saved-output redaction correction in `local-agent/Invoke-ApprovedRequest.ps1`. Its exact implementation had already passed the focused 10/10 synthetic regression before merge.
- The user explicitly accepted shell-bypass resistance and OpenCode/provider-internal model fallback as limitations for project sign-off. Both remain `NOT VERIFIED`; do not describe them as passed or run additional probes under the current scope.
- Runner-level explicit model pinning to `opencode/deepseek-v4.1-flash-free` with no automatic alternate-model selection in the inspected Runner path is PASS. Provider-internal fallback is separately unverified.
- Model/provider documentation was checked on 2026-12-16. No model invocation was performed; live account availability and account-specific quota remain unestablished.
- Groups 1 and 2 are closed. Group 2 VS Code task entry-point and Extension Host restart/re-activation behavior passed on 2026-12-16; see the Group 2 acceptance addendum below. The only remaining execution task is Group 3 independent clean-clone reproducibility on a separate machine, followed by final acceptance and PROJECT COMPLETE, as listed in `REMAINING-TASKS.md`.
- Do not execute Runner or Publisher without their separate exact interactive SEND/PUBLISH approvals. No such approval is currently given. Watcher remains manual-start only.
- Earlier historical statements about remaining tasks, open PRs, or unresolved security sign-off are superseded by this current status and `REMAINING-TASKS.md`. Scope is frozen; no extra tests, reviews, or acceptance categories may be added.

## Group 2 VS Code task/runtime acceptance — 2026-12-16 (authoritative addendum)

- The VS Code `Local Agent: Start Watcher` task launched the Watcher in the clean clone and displayed its persistent read-only monitor banner and GitHub CLI authentication status.
- The extension was launched with `--extensionDevelopmentPath`; its `Local Agent` Explorer view appeared. Following `Developer: Restart Extension Host`, the view reappeared and `Developer: Show Running Extensions` listed `Local Agent Monitor`.
- Result: PASS for the scoped VS Code task entry-point and Extension Host restart/re-activation behavior. No Runner, Publisher, model call, or GitHub write was performed.
- Group 3 independent-machine clean-clone reproducibility remains open. This evidence must not be interpreted as independent-machine acceptance.



## Current grouped project status — 2026-12-16 (authoritative addendum)

For project closure and remaining scope, this addendum supersedes older contradictory open-work statements elsewhere in this historical policy document. The sole active checklist is `REMAINING-TASKS.md`.

- **Group 1 — CLOSED:** PR #30 redaction correction is merged. Shell-bypass resistance and provider-internal model fallback remain `NOT VERIFIED` and are explicitly accepted limitations; do not describe them as passed or initiate additional probes.
- **Group 2 — CLOSED, scoped PASS:** the VS Code `Local Agent: Start Watcher` task launched the Watcher; the Extension Development Host showed the Local Agent Explorer view, and the view reappeared after Extension Host restart with `Local Agent Monitor` listed under running extensions. No Runner, Publisher, model call, or GitHub write occurred.
- **Group 3 — DEFERRED / NOT VERIFIED:** independent clean-clone reproducibility requires a fresh clone on a separate physical computer. The user currently has no second computer available. A same-machine clone is not a substitute. When available, do not transfer credentials, machine state, State/Logs, backups, or other machine-specific data.
- **Final acceptance — BLOCKED:** Group 3 is the sole outstanding checklist item. PROJECT COMPLETE must not be announced unless Group 3 is completed or the user explicitly accepts it as a limitation for sign-off.
- The only current-computer actions are recording the already-established Group 1/2 outcomes, recording Group 3 as deferred / NOT VERIFIED, and recording the final status as BLOCKED. No new tests, reviews, checks, or acceptance categories are authorized.
- Watcher remains manual-start only. Runner and Publisher still require their separate exact interactive SEND and PUBLISH approvals; none is granted by this documentation update.
