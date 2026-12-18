# OpenCode Actions Lab

An isolated Windows Local Agent experiment connecting ChatGPT, GitHub Issues, a supervised local OpenCode run, and separately approved GitHub result publication.

This is **not** a GitHub Actions bridge to the Windows machine. The agent and OpenCode execute locally on Windows. GitHub Actions is used only for the separate manual CLI-install check.

## Start here

- [LOCAL-AGENT-USER-GUIDE.md](docs/LOCAL-AGENT-USER-GUIDE.md) — operating instructions and approval sequence.
- [LOCAL-AGENT-POLICY.md](docs/LOCAL-AGENT-POLICY.md) — security boundaries and model policy.
- [LOCAL-AGENT-IMPLEMENTATION-STATUS.md](docs/LOCAL-AGENT-IMPLEMENTATION-STATUS.md) — verified implementation evidence and current acceptance state.
- [REMAINING-TASKS.md](docs/REMAINING-TASKS.md) — the **only authoritative active checklist**.
- [ISSUE-43-MCP-RECOVERY.md](docs/ISSUE-43-MCP-RECOVERY.md) — diagnosis, local MCP configuration change, read-only tool-availability evidence, and controlled next-step boundary for Issue #43.

## Architecture

`ChatGPT → GitHub Issue → Windows Local Agent → OpenCode → local result artifact/state → separately approved Publisher → GitHub Issue comment → ChatGPT read-back`

Issue text is untrusted input. The Runner requires exact interactive `SEND` before submitting a reviewed task to OpenCode. The Publisher separately requires exact interactive `PUBLISH`. Git operations require their own explicit approval.

## Safety and operating boundaries

- Keep this lab separate from production repositories.
- Do not use paid models, paid fallback, or automatic model substitution. Before any future inference, verify current availability, price, limits, and data-retention terms; stop if the exact selected model is unavailable or not explicitly free.
- Watcher is started manually; automatic Windows sign-in startup and the removed Scheduled Task remain out of scope. Watcher is stateful (shared lock, persistent request state, notification-suppression flags) but does not invoke OpenCode or publish GitHub comments.
- The Watcher correction in PR #21 is merged into `main`. Issue #25 exercised the actual Windows Watcher: it deferred review while the Runner was active, the Runner completed normally, and the final state became `changed-needs-review`. An intermediate T3 snapshot immediately after the edit was not captured; that evidence limitation remains documented.
- `SEND` approves only the reviewed OpenCode task. It does not approve publication or Git operations.
- `PUBLISH` approves one reviewed result comment only. It does not approve commit/push.
- If a comment was created but read-back verification fails, preserve it. Never retry or post a duplicate automatically.
- Preserve local changes, credentials, backups, runtime state, and logs. A fresh clone does not automatically contain machine-specific files or credentials.

## Original four-stage acceptance

The four original acceptance stages were completed and confirmed:

| Stage | Acceptance scope | Status |
|---|---|---|
| 1 | Runner success, failure, and timeout outcomes | PASS |
| 2 | Workspace access and supervised real OpenCode execution with exact `SEND` | PASS |
| 3 | Publish an execution result to GitHub and retrieve/read it in ChatGPT | PASS |
| 4 | Complete supervised end-to-end cycle | PASS |

These original stages remain closed. Later hardening and reproducibility work is recorded separately in the implementation-status document. Do not reopen accepted stages without an actual source change and explicit scope.

## Publisher UTF-8 correction — live verified

A real encoding defect was isolated at the PowerShell/native `gh.exe` process boundary. The corrected Publisher sets both:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

This configures native stdout decoding and PowerShell pipeline input for the Publisher process.

Evidence:
- Isolated Publisher suite: **8/8 PASS**, including Unicode UTF-8 round-trip.
- Corrected Publisher source committed to `main` in `e62ca00179e1549f84af56f4d7342b5f67f96691`.
- Issue #12 completed a real local execution and publication after exact `PUBLISH`; Publisher reported **Published and verified** and ChatGPT independently confirmed the single comment.
- Issue #12 comment: `7681488021`; attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`.

Preserve historical comments; do not rerun or repost to Issues #8–#12. Issue #11 was diagnostic-only; Issue #12 is the successful live Publisher verification.

## Repository and merge status

The following PRs are merged into `main`: #16, #21, #22, #26, and #30. In particular:
- PR #21 contains the Watcher in-run edit-deferral correction.
- PR #26 contains Runner fingerprint reconciliation.
- PR #30 contains the Runner saved-output redaction implementation that passed the focused synthetic regression 10/10 before merge.

Any older text elsewhere in repository documentation describing these PRs as draft or unmerged is superseded by this current merge record. PR status and active acceptance work are not inferred from old snapshots.

## Historical evidence and limitations

- Stage 5 prepared-clone Runner acceptance used one-time Issue #19 and exact `SEND`; direct OpenCode probe and Runner-mediated execution passed, with stdout/stderr markers captured separately. The Master Test Suite result at that time was 24 PASS, 0 FAIL, 7 NOT VERIFIED. This is a historical baseline, not a current test count.
- Issue #13 verified VS Code live output and attempt-specific output registration.
- Issue #25 verified the actual Windows Watcher in-run deferral and post-completion review transition; the missing intermediate T3 snapshot is an evidence limitation.
- Issue #29 verified a bounded real Runner artifact → Publisher redaction/detector → separate exact `PUBLISH` → one comment → Publisher and independent ChatGPT read-back path; the published comment contained zero synthetic-canary occurrences.
- Issues #27/#28 provided bounded runtime .env read/edit-denial evidence and a tested non-interactive shell approval rejection.
- Recovery is intentionally fail-closed: it rejects recovery while the registered original process is active and does not itself terminate that process tree. A separate controlled process-tree helper test does not prove that Recovery terminates an active process.
- Shell-bypass resistance and OpenCode/provider-internal model fallback remain **NOT VERIFIED** and are explicitly accepted limitations for sign-off; they are not PASS claims.

## Current authoritative acceptance status — 2026-12-16

| Group | Status |
|---|---|
| Group 1 — Security and release closure | **CLOSED** |
| Group 2 — VS Code task/runtime | **CLOSED — scoped PASS** |
| Group 3 — Independent clean-clone reproducibility on a separate physical computer | **DEFERRED / NOT VERIFIED** |
| Final acceptance | **BLOCKED** pending Group 3 |

The only remaining work is the separate-physical-computer clean-clone reproducibility check listed in [REMAINING-TASKS.md](REMAINING-TASKS.md). Group 1 and Group 2 are closed and must not be reintroduced. The shell-bypass and provider-internal fallback limitations remain explicitly accepted as `NOT VERIFIED`, not passed. No additional tests, reviews, checks, or acceptance categories are authorized. Do not announce `PROJECT COMPLETE` unless Group 3 is completed or the user explicitly accepts it as a sign-off limitation.

The Watcher remains manual-start only. Automatic startup is out of scope.
