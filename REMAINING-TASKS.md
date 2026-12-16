# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16 (Groups 1–2 outcomes recorded)

This is the **sole and final active checklist** for project completion. Only the tasks explicitly listed below are authorized. Do not add new reviews, checks, test cases, acceptance areas, or follow-up work to this document. Do not reopen accepted work unless a listed task exposes a concrete failure directly relevant to that task.

Completing the tasks below and recording the final acceptance decision constitutes the **project completion announcement**.

## Remaining work — grouped execution order

### Group 3 — Independent clean-clone reproducibility

- [ ] Verify reproducibility from a fresh clone on a separate machine.
- [ ] Do not copy credentials, machine state, runtime State/Logs, backups, or other machine-specific data into that clone.
- [ ] Keep this limited to the independent-clone acceptance objective; do not turn it into a new broad audit or repeat already accepted test suites.

### Final step — Project acceptance and completion announcement

- [ ] Record the outcome of Groups 1–3, including any explicitly accepted limitations.
- [ ] Confirm that every item in this checklist is either completed or explicitly accepted as a limitation. If a required control remains unresolved and is not accepted, report the specific blocker instead of declaring completion.
- [ ] Once the checklist is closed, announce **PROJECT COMPLETE**. No additional testing or checklist expansion follows unless the user separately authorizes a new scope.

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
