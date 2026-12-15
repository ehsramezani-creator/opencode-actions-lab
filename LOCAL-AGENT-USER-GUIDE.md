# Windows Local Agent — User Guide

This guide records the practical operating sequence demonstrated in the Windows environment. Read it before creating or processing a new request.

## 1. What the tools do

| Component | Purpose | Important boundary |
|---|---|---|
| ChatGPT | Drafts/reviews requests and independently reads GitHub results | Does not execute commands on the Windows PC |
| GitHub Issue | Carries the task and `opencode:ready` queue label | Issue text is untrusted input |
| `Watch-Requests.ps1` | Polls and displays eligible open issues | Read-only; does not execute OpenCode |
| `Invoke-ApprovedRequest.ps1` | Local supervised handoff from an issue to OpenCode | Requires exact interactive `SEND` |
| OpenCode CLI | Performs the approved local task | Uses the selected model; verify current pricing/availability first |
| Result artifact + persistent state | Records attempt, issue, state, and execution output | Required by Publisher |
| `Publish-ExecutionResult.ps1` | Redacts and publishes one bounded result comment | Requires a separate exact `PUBLISH` and verifies read-back |
| GitHub connection in ChatGPT | Independently retrieves the issue comment | Read-only verification after publication |

**Architecture:** ChatGPT → GitHub Issue → Windows Local Agent → OpenCode → result/state → Publisher → GitHub comment → ChatGPT read-back.

GitHub Actions is not the Windows execution agent. The repository's manual workflow only checks installation of its pinned CLI version.

## 2. Repository baseline and synchronization

The current Local Agent source baseline is:

- Repository: `ehsramezani-creator/opencode-actions-lab`
- Branch: `publish/remaining-local-agent`

The following eight files were compared by Git object hash between the local working copy and this branch. All eight matched at commit `67369acbcfa55e22ba32f8ef096ee1415b583f0e`:

- `local-agent/Invoke-ApprovedRequest.ps1`
- `local-agent/Request-State.ps1`
- `local-agent/Recover-InterruptedRequest.ps1`
- `local-agent/Watch-Requests.ps1`
- `local-agent/Publish-ExecutionResult.ps1`
- `vscode-extension/package.json`
- `vscode-extension/extension.js`
- `.vscode/tasks.json`

This proves exact content equality for those eight paths at the time of comparison. It does not prove every local file, backup, log, untracked file, or local documentation edit is synchronized. The eight paths were absent from the inspected `main` branch at that time. Use the named working branch as the source baseline; do not assume a fresh clone of `main` contains the full Local Agent.

Do not run `git reset --hard`, destructive cleanup, blind pull, or rebase against a dirty/diverged working tree. Preserve local changes and untracked backups/logs. Any branch promotion, merge, commit, or push requires separate explicit approval.

## 3. Prerequisites and environment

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

From the repository root, start the watcher with PowerShell 7:

```powershell
$Repo = "$HOME\opencode-actions-lab"
Set-Location $Repo
pwsh -NoProfile -File .\local-agent\Watch-Requests.ps1
```

The correct script path is `local-agent\Watch-Requests.ps1`. The previously documented `.local-agentWatch-Requests.ps1` path was incorrect.

The watcher polls open issues labelled `opencode:ready` and displays them. It is read-only: it does not execute OpenCode or publish comments. Displaying an issue does not approve execution. Start it manually when needed; do not assume a Windows logon scheduled task is installed.

### Step C — Submit to OpenCode (exact SEND)

From the existing local repository working copy:

```powershell
$Repo = "$HOME\opencode-actions-lab"
Set-Location $Repo
pwsh -NoProfile -File .\local-agent\Invoke-ApprovedRequest.ps1 -IssueNumber <ISSUE_NUMBER>
```

Replace `<ISSUE_NUMBER>` with the actual issue number.

The script displays the repository, issue number, request fingerprint, title, and untrusted issue body. Review all of it. Type exactly:

```text
SEND
```

Only then is the reviewed task submitted to the selected OpenCode model. Any other input should cancel. `SEND` does not authorize publication.

The Local Agent records an attempt and saves result/live-output artifacts under the configured Local Agent log directory. The exact attempt ID and paths are printed by the runner. Do not assume a path from an older run; use the path printed for the current attempt.

### Step D — Inspect the result before publication

Use the exact result path printed by the runner:

```powershell
Get-Content "<EXACT_RESULT_FILE_PATH>" -Raw
```

Check:
- Attempt ID and issue number match the request.
- Exit code is 0 for a successful task.
- Standard output reports the requested result.
- No unapproved file, command, network, or Git operation occurred.
- The task stopped at the issue's specified boundary.

Do not publish if the result is missing, mismatched, incomplete, or outside scope. A nonzero exit code is a failed attempt; the Publisher can represent a recorded failed attempt, but inspect it carefully before deciding whether publication is appropriate.

### Step E — Publish separately (exact PUBLISH)

Only after the result is reviewed, run:

```powershell
$Repo = "$HOME\opencode-actions-lab"
Set-Location $Repo
pwsh -NoProfile -File .\local-agent\Publish-ExecutionResult.ps1 -IssueNumber <ISSUE_NUMBER>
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
- Comment URL: https://github.com/ehsramezani-creator/opencode-actions-lab/issues/12#issuecomment-7681488021
- ChatGPT independently fetched Issue #12 and found exactly one comment with the expected marker, attempt, result, and full body.

The Publisher source fix was committed in `e62ca00179e1549f84af56f4d7342b5f67f96691`.

## 8. Historical issue handling

Preserve these comments; never rerun Publisher or repost to these issues:

| Issue | Comment ID | Notes |
|---|---:|---|
| #8 | `7679344393` | Earlier publication; preserve |
| #9 | `7680712268` | Earlier read-back mismatch; preserve |
| #10 | `7681111549` | Earlier read-back mismatch; preserve |
| #11 | `7681396460` | UTF-8 diagnostic only; no Local Agent attempt state |
| #12 | `7681488021` | Successful corrected-Publisher verification; do not repost |

## 9. Live-output verification — Issues #13–#15

The following checks were performed on the Windows machine:

- Issue #13 confirmed live display in VS Code, but OpenCode's non-interactive permission prompt prevented the child command from running.
- Issue #14 did not launch a child process because OpenCode denied access to an external temporary fixture.
- Issue #15 used an inline PowerShell command, so no external fixture was needed. The child process ran once and emitted both `CHILD_STDOUT_MARKER` and `CHILD_STDERR_MARKER`.
- The command ended with explicit exit 0; the reported child exit code is based on the explicit exit and successful invocation, not an independent parent-side exit-code query.
- The VS Code live monitor and Local Agent live-output file showed the captured output.

**Historical diagnostic limitation:** Issue #15 exposed the child's stdout and stderr as one combined OpenCode capture; that specific diagnostic did not prove independent child-stream separation. A later Stage 5 prepared-clone Runner acceptance separately captured the child stdout and stderr markers independently without cross-contamination. The Runner stream-separation acceptance is therefore complete; do not treat the earlier Issue #15 limitation as current remaining work.

No Publisher was run for Issues #13–#15. Do not publish these diagnostic issues or treat their completed state as proof that every diagnostic assertion passed. A runner state of `completed` means the OpenCode CLI exited successfully; inspect the result artifact and required markers.

## 10. Remaining work and boundaries

- The eight implementation/integration files above are content-identical between the local working copy and `publish/remaining-local-agent`; no re-transfer of those files is required based on the recorded comparison.
- A combined remaining acceptance check for the runner and VS Code monitor may be performed without repeating the completed four-stage acceptance or already-passed live-output checks.
- Stage 5 prepared-clone Runner stdout/stderr separation is complete. Remaining acceptance is limited to fresh-clone security/reproducibility, VS Code task/restart and child-process lifecycle, clone-specific Publisher approval/read-back, and necessary supervised integration with separate exact SEND and PUBLISH.
- The manual GitHub Actions install-check is separate and remains unconfirmed until a successful workflow run is recorded.
- Any commit, push, merge, or promotion to `main` requires separate explicit approval.
