# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

This is the sole active checklist. Its scope is frozen: do not add tests, reviews, checks, acceptance categories, or follow-up work. Do not reopen accepted work unless the one remaining item itself exposes a directly relevant failure.

## Sole remaining item

### Group 3 — Independent clean-clone reproducibility

- [ ] **DEFERRED — NOT VERIFIED.** Verify reproducibility from a fresh clone on a separate physical computer. The user currently has no access to a second computer.
- [ ] When available, perform only this independent-clone acceptance objective. Do not transfer credentials, machine state, runtime State/Logs, backups, or other machine-specific data.
- [ ] A second folder or clone on the current computer does not satisfy the separate-machine requirement.

## Final acceptance

- [x] Group 1 — CLOSED. PR #30 redaction correction is merged into `main` (merge commit `5f87b78c3ad1ed4288218f047a75ab7f7222c109`); its exact implementation passed the focused 10/10 synthetic regression before merge. Shell-bypass resistance and OpenCode/provider-internal model fallback remain `NOT VERIFIED`, explicitly accepted as limitations. They are not PASS claims.
- [x] Group 2 — CLOSED, scoped PASS. The `Local Agent: Start Watcher` VS Code task launched the Watcher; the extension's Explorer view appeared and returned after Extension Host restart; `Developer: Show Running Extensions` listed `Local Agent Monitor`. No Runner, Publisher, model call, or GitHub write occurred.
- [x] Group 3 is accurately recorded as deferred / NOT VERIFIED because no second computer is available.
- [ ] Final checklist closure and **PROJECT COMPLETE** remain blocked until Group 3 is completed or the user explicitly accepts it as a sign-off limitation.
- [ ] If it remains unresolved and unaccepted, report it as the sole blocker. Do not declare completion.

## Completed work — closed; not remaining tasks

- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised end-to-end.
- Publisher UTF-8 live verification on Issue #12, including Publisher and independent ChatGPT read-back.
- Issue #29 bounded real saved-artifact redaction/detector path, separate exact PUBLISH, one-comment publication, Publisher read-back and independent read-back; no canary in the published comment.
- Issues #27/#28 bounded runtime .env read-deny/edit-deny evidence and tested non-interactive shell approval rejection.
- Runner stdout/stderr separation; isolated success/failure/timeout outcomes; parent and timeout-child cleanup in those isolated scenarios.
- Runner fingerprint reconciliation and focused regression (PR #26 merged).
- Watcher Issue #25 in-run issue-edit deferral and post-completion review transition; the intermediate T3 snapshot is a documented evidence limitation, not an open test.
- VS Code live output and attempt-specific output registration (Issue #13); Explorer/request-list; Watcher tray stop/restart UI.
- Recovery process-identity checks and fail-closed behavior; separate controlled process-tree helper test; actual VS Code Recovery task using exact RECOVER; synthetic record cleanup; unchanged real records; preserved State ACL/SDDL.
- 2026-12-16 clean-clone local integration batch: Runner redaction regression 10/10; five active Local Agent PowerShell scripts parsed; OpenCode, VS Code tasks, and extension package JSON parsed; four actual VS Code task labels found; extension JavaScript passed `node --check`.
- Clean-clone static acceptance and prepared-clone acceptance evidence.
- PR #21 Watcher correction, PR #22 documentation update, PR #26 fingerprint reconciliation, and PR #30 redaction correction are merged into `main`.

## Operating boundaries

- Watcher is manual-start only; automatic sign-in startup is out of scope.
- Recovery rejects an active registered process; it does not itself terminate that process tree. The separate process-tree helper test is not evidence that Recovery kills active processes.
- Exact SEND authorizes execution only. Exact PUBLISH authorizes publication only. Neither authorizes Git operations or the other approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Do not reuse historical test Issues #8–#29. Issue #17 was not a clean policy-compliant E2E pass.
- Optional manual GitHub Actions CLI-install workflow is out of scope unless separately requested.

## Current execution split

**Possible on the current computer:** No further acceptance work is authorized or needed from the current checklist. The already-established Group 1 and Group 2 outcomes are closed and recorded.

**Must wait:** Group 3 requires a separate physical computer. Final sign-off remains **BLOCKED — Group 3 pending**, unless the user explicitly accepts that limitation.

No new tests, reviews, checks, or work items are introduced by this document.
