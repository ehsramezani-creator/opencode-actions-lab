# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16 (Groups 1–2 outcomes recorded)

This is the **sole and final active checklist** for project completion. Only the tasks explicitly listed below are authorized. Do not add new reviews, checks, test cases, acceptance areas, or follow-up work to this document. Do not reopen accepted work unless a listed task exposes a concrete failure directly relevant to that task.

Completing the tasks below and recording the final acceptance decision constitutes the **project completion announcement**.

## Remaining work — grouped execution order

### Group 1 — Security and release closure (highest priority)

Complete this group as one coordinated security/release phase. Keep its distinct actions and approval boundaries separate.

- [x] **Integrate and merge the saved-output redaction fix**
  - PR #30 merged into `main` after separate explicit user approval.
  - Merge commit: `5f87b78c3ad1ed4288218f047a75ab7f7222c109`; merged change is limited to `local-agent/Invoke-ApprovedRequest.ps1`.
  - The exact integrated `ConvertTo-SafeLogText` implementation is the one already verified locally with 10/10 synthetic cases; no repeat regression was needed.

- [x] **Close the two documented security-control questions — limitations explicitly accepted**
  - On 2026-12-16, the user explicitly accepted both limitations:
    - Shell-bypass resistance remains `NOT VERIFIED`. Existing evidence establishes static permission configuration and rejection of the tested non-interactive shell request, but does not establish resistance to shell-based bypasses. No additional bypass probe was run.
    - OpenCode/provider-internal model fallback remains `NOT VERIFIED` independently. Runner-level selection is pinned to `opencode/deepseek-v4.1-flash-free`, and the inspected Runner path contains no automatic alternate-model selection (`PASS` for Runner-level selection).
  - These are accepted limitations, not passing security claims. No additional bypass probe or model invocation was performed.
  - Group 1 is closed; proceed to Group 2 under the existing scope freeze.

- [x] **Review documented model conditions; no inference performed**
  - Official model/provider documentation was checked on 2026-12-16: the configured model was listed as free for a limited time with zero-retention terms; no fixed per-user request quota was documented. Absence of a published quota is not evidence of unlimited availability.
  - Live account availability and an actual account-specific quota were not established. No model invocation was required or performed; therefore no inference was run. If a remaining task later genuinely requires inference, recheck availability, price, limits, and retention immediately beforehand.

### Group 2 — VS Code task/runtime completion

- [x] Complete the VS Code task entry-point/restart behavior required by the existing acceptance target.
  - In the clean clone, VS Code `Tasks: Run Task` → `Local Agent: Start Watcher` launched `Watch-Requests.ps1`; the task terminal displayed the GitHub CLI authenticated account and `PERSISTENT READ-ONLY MONITOR` with the no-model/no-execution/no-GitHub-write boundary.
  - The extension was then opened with `--extensionDevelopmentPath` pointing to `vscode-extension`; `Local Agent` appeared in Explorer. After `Developer: Restart Extension Host`, the view remained available and `Developer: Show Running Extensions` listed `Local Agent Monitor`.
  - Bounded result: VS Code task entry point and extension-host restart/re-activation PASS. No Runner, Publisher, model call, or GitHub write was performed.
- [ ] Do not repeat already accepted Recovery task, Explorer/request list, live output registration, or Watcher tray stop/restart UI checks.
- [ ] Do not invoke Runner or Publisher in a way that causes execution or publication without separate exact `SEND` or `PUBLISH` approval, respectively.

### Group 2 — VS Code task/runtime completion

- [x] Complete only the still-unverified VS Code task entry-point/restart behavior required by the existing acceptance target.
- [x] Do not repeat already accepted Recovery task, Explorer/request list, live output registration, or Watcher tray stop/restart UI checks; these remained excluded and were not repeated.
- [x] Do not invoke Runner or Publisher in a way that causes execution or publication without separate exact `SEND` or `PUBLISH` approval, respectively; neither was invoked.

### Group 3 — Independent clean-clone reproducibility

- [ ] Verify reproducibility from a fresh clone on a separate machine.
- [ ] Do not copy credentials, machine state, runtime State/Logs, backups, or other machine-specific data into that clone.
- [ ] Keep this limited to the independent-clone acceptance objective; do not turn it into a new broad audit or repeat already accepted test suites.

### Final step — Project acceptance and completion announcement

- [ ] Record the outcome of Groups 1–3, including any explicitly accepted limitations.
- [ ] Confirm that every item in this checklist is either completed or explicitly accepted as a limitation. If a required control remains unresolved and is not accepted, report the specific blocker instead of declaring completion.
- [ ] Once the checklist is closed, announce **PROJECT COMPLETE**. No additional testing or checklist expansion follows unless the user separately authorizes a new scope.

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

- **Scope freeze:** this document is closed to additional checks, tests, reviews, and task categories. Work is restricted to the remaining checklist above.
- Watcher remains manual-start only; automatic sign-in startup is out of scope.
- Recovery intentionally rejects an active registered process; it does not itself terminate that process tree. The separate process-tree helper test is not evidence that Recovery kills active processes.
- Exact SEND authorizes execution only. Exact PUBLISH authorizes publication only. Neither authorizes Git operations or the other approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Do not reuse historical test Issues #8–#29. Issue #17 was not a clean policy-compliant E2E pass.
- Optional manual GitHub Actions CLI-install workflow is out of scope unless separately requested.
