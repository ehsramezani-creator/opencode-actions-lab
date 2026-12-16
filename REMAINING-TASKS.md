# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16 (Groups 1–2 closed; Group 3 deferred; final acceptance status recorded)

This is the **sole and final active checklist** for project completion. Only the tasks explicitly listed below are authorized. Do not add new reviews, checks, test cases, acceptance areas, or follow-up work to this document. Do not reopen accepted work unless a listed task exposes a concrete failure directly relevant to that task.

Completing the tasks below and recording the final acceptance decision constitutes the **project completion announcement**.

## Remaining work — grouped execution order

### Group 3 — Independent clean-clone reproducibility

- [ ] **DEFERRED — NOT VERIFIED:** Verify reproducibility from a fresh clone on a separate physical computer. The user currently has no access to a second computer, so this item cannot be performed now.
- [ ] When a second computer becomes available, do not copy credentials, machine state, runtime State/Logs, backups, or other machine-specific data into that clone.
- [ ] Keep this limited to the independent-clone acceptance objective; do not turn it into a new broad audit or repeat already accepted test suites.
- [ ] A second clone/folder on the current computer does not satisfy the separate-machine requirement.

### Final step — Project acceptance and completion announcement

- [x] Record Groups 1 and 2 as closed, including the two explicitly accepted Group 1 limitations (NOT VERIFIED).
- [x] Record Group 3 as deferred / NOT VERIFIED because no second computer is currently available.
- [ ] Final checklist closure and **PROJECT COMPLETE** announcement remain blocked until Group 3 is completed or the user explicitly accepts it as a sign-off limitation.
- [ ] If Group 3 remains unresolved and is not explicitly accepted, report it as the sole blocker; do not declare completion. No additional testing or checklist expansion follows unless the user separately authorizes a new scope.

## Completed — excluded from remaining work

- **Group 1 — Security and release closure (2026-12-16):** PR #30 redaction fix merged (commit `5f87b78c3ad1ed4288218f047a75ab7f7222c109`); the two security limitations (shell-bypass resistance and provider-internal model fallback) explicitly accepted as `NOT VERIFIED`; model/provider terms reviewed without making an inference. Group 1 is closed.
- **Group 2 — VS Code task/runtime completion (2026-12-16):** `Local Agent: Start Watcher` task launched the Watcher in the clean clone; the extension was launched using `--extensionDevelopmentPath`; after `Developer: Restart Extension Host`, `Local Agent` returned in Explorer and `Developer: Show Running Extensions` listed `Local Agent Monitor`. PASS for the scoped task entry-point/restart target. No Runner, Publisher, model call, or GitHub write occurred.
- Four original acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised end-to-end.
- Publisher UTF-8 live verification on Issue #12, including Publisher and independent ChatGPT read-back.
- Issue #29 actual saved-artifact redaction/detector path, separate exact PUBLISH, one-comment behavior, Publisher read-back, and independent read-back; zero canary occurrences in the published comment.
- Runtime .env read-deny and edit-deny evidence on Issues #27 and #28, including rejection by the non-interactive shell approval gate in the tested scenario.
- Runner stdout/stderr separation; isolated success/failure/timeout outcomes; parent/timeout-child cleanup in those isolated scenarios.
- Runner fingerprint reconciliation and focused regression (PR #26 merged).
- Watcher in-run issue-edit deferral and post-completion review transition on Issue #25. The missing intermediate T3 snapshot remains an evidence limitation, not an open runtime test.
- VS Code live output and attempt-specific output registration (Issue #13); Explorer/request-list; Watcher tray stop/restart UI.
- Recovery process identity checks and fail-closed active-process behavior; controlled parent/child process-tree helper test; actual VS Code Recovery task using exact RECOVER; synthetic record cleanup; unchanged real records; and preserved State ACL/SDDL.
- Latest clean-clone local integration batch (2026-12-16): Runner redaction regression 10/10; all five active Local Agent PowerShell scripts parsed; OpenCode, VS Code tasks, and extension package JSON parsed; all four actual VS Code task labels found; extension JavaScript passed `node --check`. Overall local integration checks: PASS.
- Clean-clone static acceptance and recorded prepared-clone acceptance evidence.
- PR #21 Watcher correction, PR #22 documentation update, and PR #26 Runner fingerprint reconciliation are merged into main.

## Operating boundaries

- **Scope freeze:** this document is closed to additional checks, tests, reviews, and task categories. Work is restricted to the remaining checklist above.
- Watcher remains manual-start only; automatic sign-in startup is out of scope.
- Recovery intentionally rejects an active registered process; it does not itself terminate that process tree. The separate process-tree helper test is not evidence that Recovery kills active processes.
- Exact SEND authorizes execution only. Exact PUBLISH authorizes publication only. Neither authorizes Git operations or the other approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Do not reuse historical test Issues #8–#29. Issue #17 was not a clean policy-compliant E2E pass.
- Optional manual GitHub Actions CLI-install workflow is out of scope unless separately requested.


## Current execution split — 2026-12-16 (authoritative)

**Closed groups**
- Group 1 — Security and release closure: CLOSED. Shell-bypass resistance and provider-internal model fallback remain explicitly accepted limitations marked `NOT VERIFIED`; they are not PASS claims.
- Group 2 — VS Code task/runtime: CLOSED — PASS for the scoped Watcher task launch and Extension Host restart/re-activation behavior. No Runner, Publisher, model call, or GitHub write occurred.

**Group 3**
- Deferred / NOT VERIFIED. The user confirmed no second computer is currently available.
- No substitute same-machine clone is authorized as equivalent evidence.

**What can be done on the current computer now**
- Record and review the already-established outcomes of Groups 1 and 2.
- Record Group 3 as deferred / NOT VERIFIED and identify it as the sole outstanding blocker.
- Record the current final-acceptance decision as **BLOCKED — Group 3 pending**.

**What must wait**
- The Group 3 fresh-clone reproducibility acceptance on a separate computer.
- PROJECT COMPLETE, unless the user explicitly accepts Group 3 as a limitation for sign-off.

No tests, reviews, checks, or work items have been added. This grouping only classifies the existing checklist items.
