# Local Agent Implementation Status

Last updated: 2026-12-16

## Current authoritative status

### Accepted and closed
- The four original acceptance stages remain accepted: Runner success/failure/timeout; supervised OpenCode with exact `SEND`; GitHub publication/read-back; supervised end-to-end cycle.
- Corrected Publisher live verification passed on Issue #12. Attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`; comment: `7681488021`; Publisher read-back and independent ChatGPT read-back passed.
- PR #16 is merged into `main` at `d06f93530b8bb0b00962c5477f572d011b76ebe3`. Its Local Agent source transfer and Runner/isolated-test clone-path fixes are included. The VS Code extension's Home-based state/log paths align with Runner and Request-State.
- PR #20 documentation update is merged at `585bf92a10fb4fc13ec5226dabca3dbde4ec8117`.
- PR #16 source review was static, not a Windows runtime acceptance test.

### Watcher correction — isolated tests passed; live acceptance pending
- PR #21: [fix(watcher): do not interrupt running requests on issue edits](https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21)
- Branch: `fix/watcher-noninterrupting`; commit: `74acc51f1f8231ffe61cfa2076390ed6b182edd2`.
- The change leaves a running request and its process/attempt identity untouched when its Issue content changes. Once the request is no longer running, the changed Issue is marked `changed-needs-review` and old approval/attempt/process metadata is cleared.
- Windows PowerShell parser check passed.
- Isolated execution of the actual extracted change-detection branch passed for both cases: edit while running; edit after completion.
- Issue #25 exercised the actual Windows Watcher polling loop. T3 initially recorded state `running`, attempt `ebb0ba84-760d-4499-ac87-3c8fc7a4dce1`, PID `16284` (`opencode-cli`), and the active fingerprint. After the Issue title edit, T1 displayed `ISSUE CHANGED WHILE RUNNING — review after completion.` twice, then `CHANGED REQUEST #25 — REVIEW REQUIRED`. T2 completed normally and saved its result artifact. Final T3 showed `changed-needs-review` and cleared approval, attempt, and process identity fields. This confirms that the Watcher deferred the edit and did not interrupt the Runner. A separate T3 snapshot immediately after the edit was not captured, so unchanged PID/fingerprint values during that exact interval were not independently sampled. PR #21 remains a draft and is not merged into `main`.

### Stage 6 VS Code live-output result — PASS
- Issue #13 completed under exact interactive `SEND`; attempt `f6e96e7f-9b4f-43f7-a384-3b741c666151`.
- Runner recorded stdout/stderr-tagged output in the attempt-specific `.live.txt` and persisted `liveOutputFile` and `progressAtUtc`.
- The user confirmed that the Local Agent Monitor displayed output live.
- This closes live-output display/registration only. Task/restart behavior and child-process cleanup remain open.

## Remaining acceptance work
1. Fix Runner changed-fingerprint reconciliation to clear stale process identity fields and add a focused regression test; align the five documents with the Watcher's persistent state/lock/notification behavior and correct the User Guide command typo and duplicate-suppression description.
2. Review PR #21 and merge only with separate explicit user approval.
3. Complete the remaining fresh-clone Stage 6 checks: model no-fallback, runtime permission allow/deny, saved-output redaction, current model availability/cost, Publisher approval/read-back, and reproducibility.
4. Complete remaining VS Code task/restart and child-process lifecycle acceptance. Live monitor output and stream-file registration are already verified on Issue #13.
5. Perform only the necessary final supervised integration checks, with separate exact `SEND` and `PUBLISH` approvals.
6. Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Preserved constraints
- Watcher is manual-start only; automatic Windows sign-in startup is intentionally out of scope.
- The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data remain local-only.
- Never rerun Issues #17–#19. Issue #17 has a publication-policy contradiction and is not a clean policy-compliant E2E pass.
- Preserve historical Publisher comments. Issue #12 is the successful corrected-Publisher live verification and must not be reposted.
- Exact `SEND` authorizes only the reviewed execution. Exact `PUBLISH` authorizes only the reviewed result publication. Neither authorizes Git commit/push; PR merge requires separate explicit approval.
- Do not overwrite or reset the user's divergent local repository or remove untracked files/backups.
