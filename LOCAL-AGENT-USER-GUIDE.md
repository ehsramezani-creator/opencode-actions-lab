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

## 9. What is not yet complete

- Runner changed-fingerprint stale process-identity cleanup and regression coverage; see `REMAINING-TASKS.md`. Issue #25 has completed the actual Watcher in-run deferral and post-completion transition test. PR #21 remains a draft and requires separate explicit approval before merge.
- Remaining fresh-clone Stage 6 checks: permission enforcement, model no-fallback, redaction, reproducibility, Publisher approval/read-back, and final supervised integration.
- VS Code task/restart and child-process lifecycle acceptance. Live output display and attempt-specific output registration passed on Issue #13; do not repeat that test.
- Optional manual GitHub Actions CLI-install workflow confirmation, if that separate CI check is required.

The four original acceptance stages and corrected Publisher live verification remain accepted; do not repeat them without a concrete reason.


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

Important limitation: this was a prepared clone, not a fully pristine zero-configuration installation. The clone has local-only changes to Runner/State scripts, local `opencode.json`, and runtime files. Those were not committed or pushed. This test does not prove manual Watcher issue-change behavior, VS Code live UI, or Publisher acceptance in the clone. Watcher auto-start is intentionally out of scope.

## 11. Stage 6 — comprehensive acceptance (started)

Stage 6 is the integrated acceptance phase. Its remaining work is:

1. Run the complete Master Test Suite against the final intended source state and retain its JSON report.
2. Verify model pinning/no fallback and runtime permission allow/deny behavior.
3. Verify saved-output and Publisher redaction using synthetic canary strings only.
4. Verify stdout/stderr separation through the actual Runner.
5. Verify state persistence, duplicate prevention, locking, and recovery.
6. Test Publisher's separate exact `PUBLISH` gate, one-comment behavior, and read-back/hash verification on a new dedicated test issue.
7. Verify manual Watcher launch and document its issue-change process-termination behavior; automatic startup persistence is intentionally out of scope.
8. Verify VS Code live activity output and task/restart behavior.
9. Verify reproducibility from a pristine clone, while keeping machine-specific config, credentials, backups, logs, and state out of Git.
10. Complete one final supervised end-to-end cycle using exact `SEND`, then separately exact `PUBLISH`, followed by independent ChatGPT read-back.

Do not claim Stage 6 complete until every required item has evidence. No retries on Issues #17–#19, no automatic publication, no paid fallback, and no implicit Git writes.


## Stage 6 current remaining priorities

The Runner changed-fingerprint path now clears stale approval, attempt, and process identity metadata. The focused test `Test-Runner-Fingerprint-Reconciliation.ps1` and isolated Runner success/failure/timeout suite passed in the prepared Windows clone. PR #26 carries the source/test change and remains draft/unmerged pending rerunning those tests against its branch.

Remaining acceptance priority:
1. Fresh-clone security/reproducibility: runtime permission allow/deny, exact model/no fallback, synthetic-canary redaction, current model availability/price/limits/retention, and safe configuration without copying credentials or machine state.
2. VS Code task/restart and child-process cleanup after success/failure/timeout/recovery. Do not repeat Issue #13 live-output acceptance.
3. Clone Publisher exact PUBLISH, one-comment/read-back/hash, independent ChatGPT read-back, then necessary supervised integration with separate SEND and PUBLISH.
4. Optional manual GitHub Actions CLI-install workflow only if required.

PR #21's actual Watcher runtime test on Issue #25 passed with the documented intermediate-snapshot limitation; PR #21 remains draft/unmerged. Watcher remains manually started; do not recreate automatic sign-in startup.
