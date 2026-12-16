# Windows Local Agent — User Guide

This guide records the practical operating sequence demonstrated in the Windows environment. Read it before creating or processing a new request.

## 1. What the tools do

| Component | Purpose | Important boundary |
|---|---|---|
| ChatGPT | Drafts/reviews requests and independently reads GitHub results | Does not execute commands on the Windows PC |
| GitHub Issue | Carries the task and `opencode:ready` queue label | Issue text is untrusted input |
| `Watch-Requests.ps1` | Polls issues and maintains persistent request/notification state | Stateful local monitor; does not invoke OpenCode or publish |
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

Before any future model task:
1. Confirm `gh auth status` succeeds.
2. Confirm `opencode --version` and the local CLI are available.
3. Check the current model catalog for the exact model ID, zero input/output price, availability, rate limits, and data-retention terms.
4. Do not use a paid fallback. If the selected model is unavailable or no longer explicitly free, stop.

The above versions and model are historical user-confirmed values, not a guarantee that they remain current. The documentation review on 2026-12-16 did not execute inference and did not establish live account availability or quota.

## 3. Repository synchronization and Watcher behavior

PR #16 transferred the Local Agent source implementation to GitHub `main`. PR #21's Watcher in-run edit-deferral correction is also merged into `main`; it is not an outstanding draft.

The Watcher is stateful: it acquires the shared lock, updates persistent `requests.json`, and stores notification-suppression flags. It does not invoke OpenCode or publish GitHub comments. Issue #25 exercised the actual Windows Watcher: after an issue title edit, the expected in-run deferral message appeared twice; the Runner completed normally; and the final state became `changed-needs-review` with stale approval/attempt/process metadata cleared. A separate T3 snapshot immediately after the edit was not captured, so PID/fingerprint invariance during that exact interval was not independently sampled. This is a documented evidence limitation, not an open task.

The Watcher is started manually. Automatic sign-in startup is intentionally disabled; do not recreate the removed Scheduled Task. The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data are not guaranteed to exist in a fresh clone. Preserve local changes; do not run destructive reset/clean/pull/rebase commands against a dirty or divergent working tree.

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

### Step B — Monitor the queue (display/notification only)

From the repository root, run:

```powershell
.\local-agent\Watch-Requests.ps1
```

It polls open issues labelled `opencode:ready`, maintains persistent request state in `requests.json` under the shared lock, and persists notification-suppression flags. It does not submit work to OpenCode or publish comments. Displaying an issue does not approve execution. Watcher remains manual-start only.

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

Only then is the reviewed task submitted to the selected OpenCode model. Any other input should cancel. `SEND` does not authorize publication, additional unrelated work, or Git operations.

The Local Agent records an attempt and saves a result artifact under the configured local logs directory. The exact attempt GUID and file path are printed by the local runner; use those exact values rather than assuming a path.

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

Do not publish if the result is missing, mismatched, incomplete, or outside scope. A nonzero exit code is a failed attempt; inspect it carefully before deciding whether publication is appropriate.

### Step E — Publish separately (exact PUBLISH)

Only after the result is reviewed, run:

```powershell
Set-Location "C:\Users\ehsra\opencode-actions-lab"
.\local-agent\Publish-ExecutionResult.ps1 -IssueNumber <ISSUE_NUMBER>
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

The corrected Publisher includes:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

Why both settings matter:
- `[Console]::OutputEncoding` makes PowerShell decode UTF-8 text emitted by native `gh.exe`.
- `$OutputEncoding` makes PowerShell encode text sent through a pipeline to a native process as UTF-8.

Keep both settings in the Publisher process. The live test on Issue #12 proved that the corrected Publisher can POST and read back a Unicode-containing execution summary exactly.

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

## 9. Current acceptance status and remaining work

The current authoritative status is:

| Group | Status |
|---|---|
| Group 1 — Security and release closure | **CLOSED** |
| Group 2 — VS Code task/runtime | **CLOSED — scoped PASS** |
| Group 3 — Independent clean-clone reproducibility on a separate physical computer | **DEFERRED / NOT VERIFIED** |
| Final acceptance | **BLOCKED** pending Group 3, unless the user explicitly accepts it as a sign-off limitation |

The only active checklist is [REMAINING-TASKS.md](REMAINING-TASKS.md). It contains exactly two groups:
1. Work possible now: the user's explicit final-acceptance decision about accepting Group 3 as a sign-off limitation.
2. Work requiring another physical computer: independent clean-clone reproducibility without copying credentials, machine-specific state, runtime State/Logs, backups, or other device-specific data.

No other tasks, tests, reviews, or acceptance categories are open or authorized. Completed items must not be reintroduced or repeated. In particular:
- PR #21, #22, #26, and #30 are merged into `main`.
- Issue #13 live output/attempt-specific registration and the scoped VS Code Explorer/task/Extension Host restart acceptance are closed.
- Issue #25 Watcher in-run deferral and post-completion transition are closed, with the documented missing intermediate T3 snapshot limitation.
- Issue #29 bounded Runner artifact → redacted Publisher → exact PUBLISH → one-comment/read-back path is closed.
- The original four acceptance stages are closed.

Shell-bypass resistance and OpenCode/provider-internal model fallback remain explicitly accepted **NOT VERIFIED** limitations; do not describe them as passed or initiate new probes under the current scope. Group 3 remains unverified until a separate physical computer is available or the user explicitly accepts that limitation for sign-off. Do not announce `PROJECT COMPLETE` before one of those conditions is met.

## 10. Historical prepared-clone evidence

The Stage 5 prepared-clone test used one-time Issue #19 and exact `SEND`. The direct OpenCode probe and Runner-mediated execution passed; stdout/stderr markers were captured separately. The Master Test Suite result at that time was 24 PASS, 0 FAIL, 7 NOT VERIFIED. This is a historical baseline, not a current test count.

The clone was prepared rather than a fully pristine zero-configuration installation: it contained local-only Runner/State changes, local `opencode.json`, and runtime files. It therefore does not prove independent-machine reproducibility. Do not reuse Issues #17, #18, or #19.
