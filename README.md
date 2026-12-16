# OpenCode Actions Lab

An isolated Windows Local Agent experiment connecting ChatGPT, GitHub Issues, a supervised local OpenCode run, and a separately approved GitHub result publication.

This is **not** a GitHub Actions bridge to the Windows machine. The agent and OpenCode execute locally on Windows. GitHub Actions is used only for the separate manual CLI-install check.

## Start here

For repeatable operating instructions, read **[LOCAL-AGENT-USER-GUIDE.md](LOCAL-AGENT-USER-GUIDE.md)** first. It documents the normal request lifecycle, approval gates, commands, verification, troubleshooting, and known limitations.

Related references:
- [LOCAL-AGENT-POLICY.md](LOCAL-AGENT-POLICY.md) — security boundaries and approval rules.
- [LOCAL-AGENT-IMPLEMENTATION-STATUS.md](LOCAL-AGENT-IMPLEMENTATION-STATUS.md) — verified state and evidence.

## Architecture

`ChatGPT → GitHub Issue → Windows Local Agent → OpenCode → local result artifact/state → separately approved Publisher → GitHub Issue comment → ChatGPT read-back`

The GitHub issue is a request transport, not an execution environment. Issue text is untrusted input. The Local Agent must review the request and require an exact interactive `SEND` before submitting it to OpenCode. The Publisher separately requires exact interactive `PUBLISH`.

## Safety rules

- Keep this lab separate from production repositories.
- Do not use paid models or automatic paid fallback.
- Select an exact model ID only after checking current availability, price, limits, and data-retention terms. Historical free availability is not a guarantee of current free availability.
- Watcher is started manually; automatic Windows sign-in startup is intentionally disabled. It is a stateful monitor: it acquires the shared lock, updates persistent `requests.json`, and stores notification-suppression flags. It does not invoke OpenCode or publish GitHub comments. The version on `main` can terminate a tracked process when issue content changes; PR #21 proposes the non-interrupting correction. Issue #25's Windows runtime test observed the expected in-run deferral message twice, then the post-completion review transition, while the Runner completed normally. PR #21 remains a draft and is not part of `main`.
- `SEND` approves only the reviewed OpenCode task. It does not approve publication, file changes beyond the task, or Git operations.
- `PUBLISH` approves one reviewed result comment only. It does not approve commit/push.
- Commit and push require their own explicit approval.
- If a comment was created but read-back verification fails, preserve it. Never retry or post a duplicate automatically.

## Four-stage acceptance

The four agreed acceptance stages were completed and confirmed:

| Stage | Acceptance scope | Status |
|---|---|---|
| 1 | Runner success, failure, and timeout outcomes | PASS |
| 2 | Workspace access and supervised real OpenCode execution with exact `SEND` | PASS |
| 3 | Publish an execution result to GitHub and retrieve/read it in ChatGPT | PASS |
| 4 | Complete supervised end-to-end cycle | PASS |

Do not reopen or rerun Stage 3 or Stage 4 merely because the later Publisher UTF-8 defect was investigated. The Publisher correction was a separate hardening follow-up.

## Publisher UTF-8 correction — live verified

A real encoding defect was isolated at the PowerShell/native `gh.exe` process boundary. GitHub stored the Unicode comment correctly; PowerShell decoded the native command output incorrectly when `Console.OutputEncoding` was not UTF-8. The corrected Publisher now sets both:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

This configures native stdout decoding and PowerShell pipeline input for the Publisher process.

Verification evidence:
- Isolated Publisher suite: **8/8 PASS**, including Unicode UTF-8 round-trip.
- A real GitHub Unicode diagnostic comment on Issue #11 was independently read by ChatGPT as intact. The same native `gh` read-back became an exact match when Console.OutputEncoding was explicitly set to UTF-8.
- Corrected Publisher source was committed to `main` in commit `e62ca00179e1549f84af56f4d7342b5f67f96691` (file blob `4d5d7ea31225870e6e495e8662c08e0e178dc91a`).
- Issue #12 completed a new real local execution and publication. OpenCode exit code was 0; state was `completed`; after exact `PUBLISH`, Publisher reported **Published and verified**. ChatGPT independently fetched the sole comment and confirmed its marker, attempt ID, result, and body.
- Issue #12 comment: `7681488021`; attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`.

Preserve earlier diagnostic/publication comments:
- Issue #8 comment `7679344393`
- Issue #9 comment `7680712268`
- Issue #10 comment `7681111549`
- Issue #11 diagnostic comment `7681396460`
- Issue #12 verified comment `7681488021`

Do not rerun Publisher or repost to Issues #8–#11. Issue #11 was diagnostic-only and has no Local Agent attempt state. Issue #12 is the successful live Publisher verification.

## Repository synchronization boundary

PR #16 is merged into `main` (merge commit `d06f93530b8bb0b00962c5477f572d011b76ebe3`). It transferred the Local Agent source and the Runner/isolated-test clone-path fixes. The VS Code extension's Home-based state/log paths align with Runner and Request-State.

The Watcher currently on `main` can terminate a tracked process if its Issue changes. PR #21 proposes a non-interrupting correction on branch `fix/watcher-noninterrupting`. On 2026-12-15, Windows PowerShell parsing and isolated tests of the extracted change-detection branch passed. Issue #25 then exercised the actual Windows Watcher: T3 recorded a running attempt and live `opencode-cli` PID before the title edit; after the edit, T1 displayed `ISSUE CHANGED WHILE RUNNING — review after completion.` twice, followed by `CHANGED REQUEST #25 — REVIEW REQUIRED`; T2 completed normally and saved its result; final T3 showed `changed-needs-review` with approval, attempt, and process identity fields cleared. This confirms that the actual Watcher deferred the edit and did not interrupt the Runner. A separate T3 snapshot immediately after the edit was not captured, so unchanged PID/fingerprint values during that exact interval were not independently sampled. PR #21 remains a draft and is not part of `main`.

The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data remain local-only. Do not infer that credentials, backups, state, logs, or local configuration are available from a fresh clone.
 
## Current local environment (last user-confirmed)

- Windows PowerShell 7.7.1 was used in the Local Agent terminal.
- OpenCode CLI v2.5.1 was installed locally.
- GitHub CLI v2.96.0 was installed and authenticated.
- The previously selected model was `opencode/deepseek-v4.1-flash-free`; recheck live price and availability before every new model task.
- The Publisher's live UTF-8 read-back was verified on 2026-12-14.

## GitHub Actions install-check

`.github/workflows/opencode-install-check.yml` is a separate manual-only workflow. It installs/checks its pinned `@opencode/cli@2.2.6`; this is not the version installed on the Windows machine. It makes no model request or inference. Its workflow run remains a separate checklist item; do not confuse it with the locally verified workflow above.


## Latest acceptance update — 2026-12-15

**Stage 5 prepared-clone Runner acceptance: PASS.** A prepared clone passed the direct OpenCode probe and the supervised Runner path using one-time Issue #19 and exact `SEND`. The exact probe ran once with exit status 0; the child stdout and stderr markers were independently captured without cross-contamination. This stdout/stderr acceptance item is complete and is not part of the remaining checklist. The Master Test Suite result was 24 PASS, 0 FAIL, 7 NOT VERIFIED.

This Stage 5 test alone does not prove pristine-clone installation or clone-specific Publisher acceptance. Manual Watcher issue-change behavior was separately exercised on Windows in Issue #25, and VS Code live-output display/attempt-specific registration was separately accepted on Issue #13; those later Stage 6 results are recorded below. VS Code task/restart and child-process lifecycle remain open. Automatic Watcher startup is intentionally out of scope. The clone's Runner/State patches, local `opencode.json`, and runtime artifacts remain local-only and uncommitted. Do not infer they are present in `main`.

**Stage 6 comprehensive acceptance is in progress.** The following acceptance items have already passed and are closed: prepared-clone Runner stdout/stderr separation; actual Windows Watcher in-run edit deferral and post-completion review transition on Issue #25 (with the documented missing intermediate T3 snapshot); VS Code live output and attempt-specific output registration on Issue #13; and prepared-clone Runner fingerprint reconciliation with focused regression plus isolated success/failure/timeout tests. These completed items are not remaining tasks and must not be rerun. Remaining Stage 6 work is limited to the fresh-clone security/reproducibility checks, VS Code task/restart and child-process lifecycle, clone-specific Publisher gate/read-back and necessary supervised integration, plus the optional manual CLI-install workflow only if required. Watcher remains manual-start only; automatic startup is out of scope.

Issues #17, #18, and #19 were one-time requests; never rerun or republish against them. PR #16 is merged. PR #20 documentation reconciliation is merged. PR #22 contains the current remaining-task and Stage 6 documentation refresh; it is a documentation-only change and remains separate from source changes.


## Stage 6 progress — 2026-12-16

The prepared-clone Runner test remains bounded to its recorded evidence. A separate live VS Code monitor test on Issue #13 passed: the attempt-specific live-output file was created, its path was recorded in persistent request state, and the user confirmed that output appeared live in the Local Agent Monitor. This closes live output display/registration only; VS Code task/restart and child-process lifecycle acceptance remain open.

The Watcher correction in PR #21 passed PowerShell parsing and isolated branch tests. Issue #25 completed the actual Windows Watcher runtime test: the expected in-run deferral message appeared twice, the Runner completed normally, and the final state became `changed-needs-review` with stale approval/attempt/process metadata cleared. The test did not capture a second T3 snapshot immediately after the title edit, so unchanged PID/fingerprint values during that exact interval were not independently sampled. Do not reuse Issues #23–#25. PR #21 remains a draft and unmerged; merging still requires separate explicit approval.


## Stage 6 remaining work — 2026-12-16

The following Stage 6 items are complete and excluded from the remaining checklist: prepared-clone Runner stdout/stderr separation; Issue #13 VS Code live output and attempt-specific output registration; Issue #25 actual Windows Watcher in-run deferral and post-completion review transition (with the documented intermediate-snapshot evidence limitation); and prepared-clone Runner fingerprint reconciliation with focused regression and isolated success/failure/timeout tests. Their evidence is retained in this document and `LOCAL-AGENT-IMPLEMENTATION-STATUS.md`.

Open work is limited to: (1) fresh-clone security/reproducibility (runtime permission enforcement, exact model/no fallback, synthetic-canary redaction, current model terms, and safe configuration); (2) VS Code task/restart and child-process lifecycle; (3) clone Publisher approval/read-back and only the necessary supervised integration with separate exact SEND and PUBLISH; and (4) optional manual GitHub Actions CLI-install workflow only if required. PR #21 and PR #26 remain draft/unmerged; their PR review/integration gates are separate from the completed runtime tests. Do not repeat accepted tests or reuse Issues #8–#25. Watcher remains manual-start only.


## Authoritative consolidated status — 2026-12-16

This section supersedes older checklist/status snapshots elsewhere in this README. Completed items are closed and must not be reintroduced as remaining work:
- All four original acceptance stages.
- Publisher UTF-8 live verification (Issue #12) and bounded actual Runner-artifact → Publisher redaction → exact PUBLISH → one-comment/read-back verification (Issue #29).
- Runtime .env read/edit denial evidence (Issues #27/#28) and the tested non-interactive shell approval rejection.
- Runner stdout/stderr capture, isolated success/failure/timeout handling and cleanup, fingerprint reconciliation (PR #26), and its focused regression.
- Actual Windows Watcher in-run edit deferral and post-completion review transition (Issue #25; intermediate T3 snapshot limitation retained).
- VS Code live output/attempt-specific registration (Issue #13), Explorer/request list, Watcher tray stop/restart UI, and the Recovery task.
- Recovery process identity checks, fail-closed behavior, separate process-tree helper test, synthetic recovery cleanup, unchanged real records, and preserved State ACL/SDDL.
- Clean-clone static acceptance and recorded prepared-clone acceptance evidence.
- PR #21, PR #22, and PR #26 are merged into main. Earlier statements in this README calling PR #21 or PR #22 draft/unmerged are historical and superseded.

Only these items remain open: (1) integrate the locally verified Runner saved-output redaction correction into an intended feature branch (not yet confirmed in main); (2) finish only required remaining VS Code task-runtime/restart coverage; (3) independent-machine clean-clone reproducibility; (4) decide whether shell-bypass resistance and full no-model-fallback control-flow evidence are required, and recheck current model terms before future inference; and (5) final sign-off. See REMAINING-TASKS.md for the sole active checklist.

Recovery remains intentionally fail-closed: it rejects an active registered process and does not itself terminate the process tree. The separate process-tree helper test passed and does not change that boundary. Watcher remains manual-start only. SEND, PUBLISH, and Git operations retain separate approval boundaries.