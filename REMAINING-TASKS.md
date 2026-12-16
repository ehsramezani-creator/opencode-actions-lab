# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

This is the sole active checklist. Accepted items are recorded in the project documents and must not be re-added or rerun without a relevant source change.

## Remaining work — priority order

1. **Integrate Runner saved-output redaction fix**
   - [ ] Transfer the locally verified ConvertTo-SafeLogText implementation (10/10 synthetic cases; temporary live/result artifacts contained no canary leaks; AST confirmed sanitization before persistence) into the intended feature branch and confirm the exact diff.
   - [ ] Run the focused regression only if the integrated function differs from the already-tested local implementation.
   - [ ] Submit for review and merge only with separate explicit approval. No SEND, PUBLISH, model call, real secret, or GitHub publication is needed for source integration.

2. **Finish required VS Code task-runtime coverage**
   - [ ] Complete only the still-unverified VS Code task entry-point/restart behavior required by the acceptance target. Recovery task, Explorer/request list, live output registration, and Watcher tray stop/restart UI are already accepted; do not repeat them.
   - [ ] Do not run Runner or Publisher tasks in a way that triggers execution/publication without separate exact SEND/PUBLISH approval.

3. **Independent-machine reproducibility**
   - [ ] Verify a clean clone on a separate machine without copying credentials, machine state, logs, backups, or other machine-specific runtime data.

4. **Close documented security limitations**
   - [ ] Decide whether shell-bypass resistance and full no-model-fallback control-flow evidence are required for sign-off; current evidence does not prove either universally.
   - [ ] Before any future inference, recheck exact model availability, price, limits, and retention terms. Historical provider terms are not current guarantees.

5. **Final acceptance sign-off**
   - [ ] Sign off after items 1–4 are verified or explicitly accepted as documented limitations. Do not rerun accepted tests.

## Completed — excluded from remaining work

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

- Watcher remains manual-start only; automatic sign-in startup is out of scope.
- Recovery intentionally rejects an active registered process; it does not itself terminate that process tree. The separate process-tree helper test is not evidence that Recovery kills active processes.
- Exact SEND authorizes execution only. Exact PUBLISH authorizes publication only. Neither authorizes Git operations.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Do not reuse historical test Issues #8–#29. Issue #17 was not a clean policy-compliant E2E pass.
- Optional manual GitHub Actions CLI-install workflow is out of scope unless separately requested.