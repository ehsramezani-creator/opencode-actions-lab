# Windows Local Agent — User Guide

This guide records the practical operating sequence demonstrated in the Windows environment. Read it before creating or processing a new request.

## 1. What the tools do

| Component | Purpose | Important boundary |
|---|---|---|
| ChatGPT | Drafts/reviews requests and independently reads GitHub results | Does not execute commands on the Windows PC |
| GitHub Issue | Carries the task and `opencode:ready` queue label | Issue text is untrusted input |
| `Watch-Requests.ps1` | Polls issues and maintains persistent request/notification state | Stateful: writes `requests.json` under the shared lock; does not invoke OpenCode or publish; the version on `main` can terminate a tracked process if issue content changes |
| `Invoke-ApprovedRequest.ps1` | Local supervised handoff from an issue to OpenCode | Requires exact interactive `SEND` |
| OpenCode CLI | Performs the approved local task | Uses the selected model; verify current pricing/availability first |
| Result artifact + persistent state | Records attempt, issue, state, and execution output | Required by Publisher |
| `Publish-ExecutionResult.ps1` | Redacts and publishes one bounded result comment | Requires a separate exact `PUBLISH` and verifies read-back |
| GitHub connector in ChatGPT | Independently retrieves the issue comment | Read-only verification after publication |

**Architecture:** ChatGPT → GitHub Issue → Windows Local Agent → OpenCode → result/state → Publisher → GitHub comment → ChatGPT read-back.

GitHub Actions is not the Windows execution agent. The repository's manual workflow only checks installation of its pinned CLI version.

## 2. Prerequisites and environment

Last user-confirmed Windows setup:
- Terminal: PowerShell 7.7.1.
- GitHub CLI: `gh` v2.96.0, authenticated.
- OpenCode CLI: v2.5.1.
- Previously selected model: `opencode/deepseek-v4.1-flash-free`.

Before each new model task:
1. Confirm `gh auth status` succeeds.
2. Confirm `opencode --version` and the local CLI are available.
3. Check the current model catalog for the exact model ID, zero input/output price, availability, rate limits, and data-retention terms.
4. Do not use a paid fallback. If the selected model is unavailable or no longer explicitly free, stop.

The above versions and model are historical user-confirmed values, not a guarantee that they remain current.

## 3. Repository synchronization warning

PR #16 is merged into GitHub `main` (merge commit `d06f93530b8bb0b00962c5477f572d011b76ebe3`) and transferred the Local Agent source implementation, including the supervised handoff, state/recovery, Watcher, Publisher, tests, and VS Code extension. Runner and isolated-test clone paths were corrected; the extension's Home-based state/log paths align with Runner and Request-State.

The Watcher is stateful: it acquires the shared lock, updates persistent `requests.json`, and stores notification-suppression flags. It does not invoke OpenCode or publish GitHub comments. The Watcher on `main` can terminate a tracked process if the related Issue changes. PR #21 proposes to defer that review until the running attempt ends. PowerShell parsing and isolated branch tests passed. Issue #25 exercised the actual Windows Watcher: after the title edit, the expected in-run deferral message appeared twice; the Runner completed normally; and the final state became `changed-needs-review` with stale approval/attempt/process metadata cleared. A separate T3 snapshot immediately after the edit was not captured, so PID/fingerprint invariance during that exact interval was not independently sampled. PR #21 is still a draft and its change is not in `main`.

The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data remain local-only. Do not assume a fresh clone contains these files. Preserve local changes; do not run destructive reset/clean/pull/rebase commands against a dirty or divergent working tree.


## 4. Normal request lifecycle

### Step A — Create/review the GitHub request

Create an open issue in `ehsramezani-creator/opencode-actions-lab` with label:

`opencode:ready`

The issue should specify:
- The exact requested outcome.
- The repository/workspace scope.
- Whether file changes are allowed.
- Whether commands or tests are allowed.
- Explicit exclusions (secrets, credentials, unrelated files, network actions, Git operations, etc.).
- A clear stop condition.
- That OpenCode must not publish the result itself.

Keep the task narrow. Never put secrets in an issue.

### Step B — Monitor the queue (display only)

From the repository root, the monitor script is:

```powershell
.\local-agent\Watch-Requests.ps1
```

It polls open issues labelled `opencode:ready`, maintains persistent request state in `requests.json` under the shared lock, and persists notification-suppression flags. It does not submit work to OpenCode or publish comments. The Watcher version currently on `main` can terminate a tracked process when issue content changes; PR #21 proposes the non-interrupting correction. Duplicate-notification suppression is persisted in request state, not only in memory. Displaying an issue does not approve execution. Automatic sign-in startup is intentionally disabled; do not recreate the removed Scheduled Task.

### Step C — Submit to OpenCode (exact SEND)

From the existing local repository working copy:

```powershell
Set-Location "C:\Users\ehsra\opencode-actions-lab"
.\local-agent\Invoke-ApprovedRequest.ps1 -IssueNumber <ISSUE_NUMBER>
```

Replace `<ISSUE_NUMBER>` with the actual issue number.

The script displays the repository, issue number, request fingerprint, title, and untrusted issue body. Review all of it. Type exactly:

```text
SEND
```

Only then is the reviewed task submitted to the selected OpenCode model. Any other input should cancel. `SEND` does not authorize publication.

The Local Agent records an attempt and saves a result artifact under:

```text
C:\Users\ehsra\opencode-actions-lab-logs\issue-<ISSUE_NUMBER>-<ATTEMPT_GUID>.txt
```

The exact attempt GUID and file path are printed by the local runner.

### Step D — Inspect the result before publication

Use the exact result path printed by the runner:

```powershell
Get-Content "<EXACT_RESULT_FILE_PATH>" -Raw
```

Check:
- Attempt GUID and issue number match the request.
- Exit code is 0 for a successful task.
- Standard output reports the requested result.
- No unapproved file, command, network, or Git operation occurred.
- The task stopped at the issue's specified boundary.

Do not publish if the result is missing, mismatched, incomplete, or outside scope. A nonzero exit code is a failed attempt; the Publisher can represent a recorded failed attempt, but inspect it carefully before deciding whether publication is appropriate.

### Step E — Publish separately (exact PUBLISH)

Only after the result is reviewed, run:

```powershell
Set-Location "C:\Users\ehsra\opencode-actions-lab"
.local-agent\Publish-ExecutionResult.ps1 -IssueNumber <ISSUE_NUMBER>
```

The Publisher checks the GitHub issue, open state, required label, request fingerprint, persistent attempt record, attempt state, and result artifact. It builds a bounded redacted summary and displays it for review.

Read the entire review. If it is correct and publication is intended, type exactly:

```text
PUBLISH
```

Any other input cancels without a GitHub write. The Publisher then refreshes the issue, rechecks state under its lock, creates one comment, reads that comment back, and compares normalized content/hash. A successful run prints:

```text
Published and verified: <GitHub comment URL>
```

Do not run the Publisher on an issue that has no matching attempt record. Do not run it on a diagnostic-only issue.

### Step F — Independent GitHub read-back

After Publisher success, independently retrieve all comments for that issue using ChatGPT's GitHub connection. Confirm:
- Exactly one new result comment exists for the attempt.
- Its marker identifies the correct issue and attempt.
- Its state is correct.
- The model and bounded result summary are correct.
- Its comment ID and URL match the Publisher output.

Publisher read-back and ChatGPT independent read-back are separate checks. Both passed in the live Issue #12 verification.

## 5. UTF-8 requirement — do not remove

The corrected Publisher includes this near the beginning of the script:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

Why both settings matter:
- `[Console]::OutputEncoding` makes PowerShell decode UTF-8 text emitted by native `gh.exe`.
- `$OutputEncoding` makes PowerShell encode text sent through a pipeline to a native process as UTF-8.

The root cause was the PowerShell/native-process boundary, not GitHub comment storage. Keep both settings in the Publisher process. The live test on Issue #12 proved that the corrected Publisher can POST and read back a Unicode-containing execution summary exactly.

## 6. Failure handling — critical

### If SEND is cancelled
No OpenCode request should be submitted. Review the runner output and do not publish.

### If OpenCode fails or times out
Inspect the artifact and state. Do not claim success. Do not publish without reviewing the failed attempt and the exact summary the Publisher proposes.

### If Publisher fails before creating a comment
Read the error. Correct the underlying issue before a new controlled attempt. Do not bypass its fingerprint, state, redaction, or approval checks.

### If Publisher creates a comment but read-back/hash verification fails
**Stop. Do not rerun Publisher. Do not POST another comment.**
1. Preserve the created comment.
2. Record its comment ID and URL.
3. Independently fetch the GitHub issue comments.
4. Compare the actual body and the recorded attempt marker.
5. Diagnose the failure offline before any future publication test.

A mismatch after comment creation is not permission to retry. The no-duplicate rule is mandatory.

## 7. Proven live example — Issue #12

This is the reference example for a successful complete Publisher run after the UTF-8 fix.

- Issue: #12 — `Live verification: Publisher UTF-8 read-back after e62ca00`
- Attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`
- OpenCode exit code: 0.
- Result: `PUBLISHER-UTF8-LIVE-READBACK-VERIFICATION`
- Persistent state: `completed`.
- User approved exact `PUBLISH`.
- Publisher output: `Published and verified`.
- Comment ID: `7681488021`.
- Comment: https://github.com/ehsramezani-creator/opencode-actions-lab/issues/12#issuecomment-7681488021
- ChatGPT independently fetched Issue #12 and found exactly one comment with the expected marker, attempt, result, and full body.

The Publisher source fix was committed to `main` in `e62ca00179e1549f84af56f4d7342b5f67f96691`.

## 8. Historical issue handling

Preserve these comments; never rerun Publisher or repost to these issues:

| Issue | Comment ID | Notes |
|---|---:|---|
| #8 | `7679344393` | Earlier publication; preserve |
| #9 | `7680712268` | Earlier read-back mismatch; preserve |
| #10 | `7681111549` | Earlier read-back mismatch; preserve |
| #11 | `7681396460` | UTF-8 diagnostic only; no Local Agent attempt state |
| #12 | `7681488021` | Successful live Publisher verification; do not repost |

## 9. Remaining acceptance work

Completed and closed: Issue #28 runtime Edit-deny; Issue #29 actual Runner-artifact → Publisher redaction → separately approved PUBLISH → one-comment/read-back path; Issue #13 VS Code live output; Issue #25 Watcher in-run edit deferral; Runner stdout/stderr capture and isolated success/failure/timeout process cleanup; PR #26 fingerprint reconciliation; and recovery process-identity match/mismatch checks. Do not repeat these without a source change.

Open work is limited to: (1) fixing the Runner saved-output redaction regression and verifying synthetic canaries in temporary artifacts; (2) OS-level process-tree cleanup after interrupted recovery; (3) actual VS Code task execution/restart behavior (Explorer/tray UI restart is already accepted); (4) independent-machine clean-clone reproducibility; and (5) reconciliation of historical NOT VERIFIED items without repeating accepted tests. Issue #29 already closes the bounded Publisher approval/read-back and supervised Runner-to-Publisher path. Optional manual GitHub Actions CLI-install workflow is required only if separately desired. PR #21 remains draft/unmerged; PR #26 is merged.


## 10. Stage 5 fresh-clone result (2026-12-15)

A prepared clone was tested at:

```text
C:\Users\ehsra\AppData\Local\Temp\opencode-actions-lab-stage5-20261215-143519
```

Verified:
- Master Test Suite: 24 PASS, 0 FAIL, 7 NOT VERIFIED.
- Direct OpenCode execution of the restricted probe: PASS.
- Runner-mediated execution using fresh Issue #19 and exact `SEND`: PASS.
- Exact probe executed once; child exit code 0; stdout/stderr markers were independently captured without cross-contamination.
- Runner log: `.stage5-runtime\logs\issue-19-b62e8b59-7448-4d0a-8cb0-7a5586db4a1e.txt`.

Do not reuse Issues #17, #18, or #19. Each was a one-time execution request.

Important limitation: this was a prepared clone, not a fully pristine zero-configuration installation. The clone had local-only Runner/State changes, local `opencode.json`, and runtime files; those were not committed or pushed. This Stage 5 test alone does not prove manual Watcher issue-change behavior, VS Code live UI, or Publisher acceptance in that clone. Those first two items were separately accepted later: Watcher issue-edit deferral on Windows in Issue #25, and VS Code live-output display/attempt-specific registration on Issue #13. Clone-specific Publisher acceptance and VS Code task/restart plus child-process lifecycle remain open. Watcher auto-start is intentionally out of scope.

## 11. Stage 6 — comprehensive acceptance

Stage 6 is in progress. Completed acceptance items are closed: prepared-clone Runner stdout/stderr separation; actual Windows Watcher issue-edit deferral and post-completion transition on Issue #25 (with the documented intermediate-snapshot limitation); VS Code live output and attempt-specific output registration on Issue #13; and Runner fingerprint reconciliation with focused regression plus isolated success/failure/timeout tests in the prepared clone. Do not repeat these tests.

Remaining required work:
1. Fresh-clone security/reproducibility: runtime permission allow/deny, exact model/no fallback, synthetic-canary redaction, current availability/price/limits/retention, and safe configuration without credentials or machine state.
2. VS Code task execution and extension/Watcher restart behavior; child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
3. Clone-specific Publisher exact PUBLISH gate, single-comment behavior, read-back/hash check, and independent ChatGPT read-back on a new dedicated test Issue.
4. Only after the preceding checks, necessary supervised integration with separate exact SEND and PUBLISH approvals.
5. Optional manual GitHub Actions CLI-install workflow only if that separate CI check is required.

Do not claim Stage 6 complete until the remaining items have evidence. Do not reuse Issues #8–#25. No automatic publication, paid fallback, or implicit Git writes.


## Stage 6 current remaining priorities

1. Runner saved-output redaction regression: the Runner function is connected to the stdout/stderr persistence path, but the latest synthetic tests found a URL-credentials failure and malformed replacements for patterns without capture group 1. Fix and verify sanitized temporary live/result artifacts without a model call or GitHub write.
2. OS-level cleanup/absence of a controlled process tree after interrupted recovery. Recovery state and exact process-identity checks passed; orphan-process cleanup remains unverified.
3. VS Code task execution/restart behavior. Explorer/request-list and Watcher tray stop/restart UI checks already passed; do not repeat them.
4. Independent clean-clone reproducibility on a separate machine without copying credentials, machine state, logs, or backups.
5. Reconcile historical NOT VERIFIED checks against current evidence; preserve 24 PASS / 0 FAIL / 7 NOT VERIFIED as a historical baseline, not a current count.

Issue #29 already passed the bounded actual Runner artifact → separately approved Publisher → one comment → Publisher and independent read-back path. Do not repeat it. PR #21 remains draft/unmerged; PR #26 is merged. Watcher remains manually started; do not recreate automatic sign-in startup.


## Consolidated acceptance status — 2026-12-16

The following are completed and are not open tasks: the four original acceptance stages; Issue #12 Publisher UTF-8 live verification; Issue #29 actual saved-artifact → Publisher redaction → separately approved PUBLISH → one-comment/read-back path; Issues #27/#28 runtime .env read/edit denial; Runner stdout/stderr capture and isolated success/failure/timeout cleanup; PR #26 fingerprint reconciliation; Issue #25 Watcher in-run edit deferral and post-completion review transition; Issue #13 VS Code live output/attempt-specific registration; Explorer/request-list and Watcher tray stop/restart UI; Recovery identity checks, actual VS Code Recovery task, separate process-tree helper test, synthetic cleanup and State ACL preservation; and clean-clone static acceptance.

PR #21, PR #22, and PR #26 are merged into main; older references in this guide describing PR #21 as draft/unmerged are superseded. The Watcher correction's Issue #25 test retains its documented missing intermediate T3 snapshot limitation.

Only the following work remains: integrate the locally verified Runner saved-output redaction correction (not yet confirmed in main); finish required remaining VS Code task-runtime/restart coverage; verify independent-machine clean-clone reproducibility; decide whether shell-bypass resistance and full no-model-fallback control-flow evidence are required for sign-off; recheck current model terms before any future inference; and final sign-off. See REMAINING-TASKS.md for the active checklist.

Recovery intentionally rejects an active registered process; it does not itself terminate that process tree. The separate process-tree helper test passed. Do not repeat the accepted Recovery task, live-output, Explorer, or tray UI checks. Watcher remains manual-start only.