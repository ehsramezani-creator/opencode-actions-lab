# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-15

## Current status at a glance

- Four original acceptance stages: **PASS — already accepted; do not repeat without a specific failure or invalidating change.**
- Static review of PR #16: the required source files and Request-State dependency are present; fixed model/no-fallback logic, SEND/PUBLISH gates, fingerprint checks, Publisher idempotency, process cleanup, Recovery validation, locking, and redaction were confirmed in code.
- PR #16: **MERGED** into `main` on 2026-12-15. Runner and isolated-test clone paths were corrected; VS Code State/Log paths were confirmed aligned with Runner/Request-State. Watcher issue-change behavior remains unresolved. Full final code review was not evidenced before merge.
- Documentation PR #20 remains open; its four project documents have now been corrected on the PR branch. Merge remains pending separate approval.
- Watcher: **manual start is the chosen operating mode**. Automatic Windows sign-in startup is intentionally not required; do not recreate the removed Scheduled Task unless the user changes this decision.
- Fresh-clone acceptance: **partial**. Latest recorded Master Test Suite result is 24 PASS, 0 FAIL, 7 NOT VERIFIED. NOT VERIFIED items are not passes.
- VS Code live monitor: core display was exercised earlier, but final clone-integrated runtime acceptance remains open.
- Issue #17: execution evidence exists, but its issue body prohibited Publisher/publication while a result comment was nevertheless created. This is a policy/evidence contradiction; do not count Issue #17 as a clean policy-compliant E2E pass and do not rerun it.

## Remaining checklist

### 1. Resolve PR #16 blockers, then merge Local Agent source into `main` — PARTIALLY COMPLETE
- [x] Make Runner repository/workspace path clone-compatible; `Invoke-ApprovedRequest.ps1` now derives the repository root from `$PSScriptRoot`.
- [x] Make `Test-Runner-Isolated.ps1` load the Runner source from the current clone using `$PSScriptRoot`.
- [ ] Resolve Watcher policy: `Watch-Requests.ps1` can terminate an existing process when Issue content changes. The user chose to defer this correction; keep it open and do not claim the Watcher is strictly read-only.
- [x] Confirm VS Code extension State/Log paths align with Runner and Request-State. They intentionally use `$HOME\opencode-actions-lab-state` and `$HOME\opencode-actions-lab-logs`; no clone-local path change was required.
- [ ] Complete/document a full final code review of PR #16. The PR was merged, but the attempted `gh pr diff 16 --stat` command was unsupported and the full diff review was not evidenced.
- [x] Merge PR #16 into `main` after the user's exact `MERGE` approval.
- [x] Verify the resulting `main` commit and record the merge commit SHA: `d06f93530b8bb0b00962c5477f572d011b76ebe3`.
- Evidence: PR #16 is `MERGED`; merge commit `d06f93530b8bb0b00962c5477f572d011b76ebe3`; merged at `2026-12-15T19:08:39Z`. The user ran the checks in clone `C:\Users\ehsra\AppData\Local\Temp\opencode-actions-lab-stage6-20261215-222635`. The isolated Runner test was simulated (mock CLI), not a real OpenCode runtime test.

### 2. Reconcile documentation into `main` — OPEN
- [x] Review PR #20 against the latest verified facts in this checklist.
- [x] Correct stale/conflicting statements in README, policy, user guide, and implementation status: manual-only Watcher, actual process-termination behavior on issue changes, corrected Watcher command, and PR #16 static review blockers/path decision.
- [ ] Re-read the updated PR branch and merge the documentation update only after the checklist and root documentation agree; merge requires separate user approval.
- Evidence: PR #20 is open, base `main`, head `docs/stage5-clone-acceptance-stage6`; its head advanced through documentation commits `66c26b7c6e706c08cf883cf08bf39625e1fde489`, `9657101716387bf302f9cc9b05951147e50caeb7`, `78bb27ff5044a752de63075c1e8c5589c0f9b9fd`, and `157b984201c429c32d1038016a43e22f2e8fbcc2`. Verify current PR metadata before merging.

### 3. Finish fresh-clone installation/runtime acceptance — IN PROGRESS
- [x] Created a clean temporary clone from `sync/local-agent-source-only`, commit `a955edb0dfe860726c967b1ec8706b527b1ab45f`.
- [x] Confirmed required Runner/state/recovery/Publisher/Watcher/test files were present in that clone.
- [x] PowerShell 7, Git, GitHub CLI authentication, and OpenCode CLI v2.5.1 were detected.
- [x] Master Test Suite latest recorded result: **24 PASS, 0 FAIL, 7 NOT VERIFIED**.
- [ ] Resolve the seven NOT VERIFIED checks using the actual suite report as the authority; do not convert them to PASS without evidence.
- [ ] Provide and validate the required safe OpenCode project configuration in the clone; do not copy secrets or blindly import local-only configuration.
- [ ] Verify deny-by-default/runtime permission enforcement, fixed model/no fallback, saved-output redaction, current model availability/cost, and clone-local paths.
- [ ] Verify Watcher and VS Code tasks/extensions in the clone without depending on files from the original working copy.
- [ ] Re-run only the failed or NOT VERIFIED clone-specific checks, not the four previously accepted stages.

### 4. Complete VS Code live-monitor acceptance — OPEN
- [ ] Reload the final clone extension version and verify that it follows the agreed clone-local state/log paths.
- [ ] Verify real live output and request-state updates from an actual supervised run; do not use simulated output.
- [ ] Confirm stdout/stderr capture behavior and cleanup/no leftover child process as part of this focused runtime test.
- No SEND, PUBLISH, commit, or push is implied by this checklist item.

### 5. Final clone-based supervised integration — OPEN, LIMITED SCOPE
- [ ] After tasks 1–4 are complete, perform one controlled integration test in the prepared clone only where required.
- [ ] Obtain exact interactive `SEND` approval before any OpenCode execution.
- [ ] Obtain separate exact interactive `PUBLISH` approval before any GitHub result comment.
- [ ] Preserve the issue, attempt, exit code, result artifact, publication comment ID, and independent read-back evidence.
- [ ] Do not repeat Issues #8–#12 or #17. Issue #12 remains the successful corrected-Publisher live verification; Issue #17 has the policy contradiction described above.
- The four original acceptance stages are already accepted; this item is only for the remaining clone-specific integration gaps.

## Explicitly out of scope unless the user changes the decision

- Automatic Windows sign-in startup for Watcher. The Scheduled Task was removed by user choice; start Watcher manually when using the chain.
- Automatic SEND approval, automatic OpenCode execution, automatic PUBLISH approval, or automatic GitHub publication.
- Any commit/push or PR merge not covered by the user's explicit instruction.

## Verified evidence to preserve

- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised E2E — all previously accepted PASS. Do not rerun without a concrete reason.
- Corrected Publisher live verification: Issue #12, attempt `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`, comment `7681488021`; Publisher reported `Published and verified`, and ChatGPT independently read back the same comment.
- Notification runtime checks: READY FOR SEND on Issue #1 and READY FOR PUBLISH on Issue #2.
- Fresh-clone baseline: `C:\Users\ehsra\AppData\Local\Temp\opencode-actions-lab-stage5-20261215-143519`, branch `sync/local-agent-source-only`, HEAD `a955edb0dfe860726c967b1ec8706b527b1ab45f`.
- Latest Master Test Suite record: 24 PASS / 0 FAIL / 7 NOT VERIFIED. Keep the report and do not overstate the result.
- Issue #17 attempt `8673b5f1-7082-43a9-a6ac-8c61bbedd962`; comment `7732604585`. The issue body explicitly prohibited Publisher/publication, while a comment was created. Preserve the evidence, do not repeat the issue, and do not call it a clean policy-compliant E2E pass.

## Safety and execution rules

- Exact `SEND` authorizes only the reviewed execution. It does not authorize publication or Git operations.
- Exact `PUBLISH` authorizes only the reviewed result publication. It does not authorize commit/push.
- Notifications are informational only and never constitute approval.
- Preserve local changes/backups. No destructive reset, clean, pull, or rebase against the user's divergent working copy without a safe plan and explicit approval.
- Distinguish source-code synchronization from execution-result publication.
- Mark a task complete only when its own evidence exists.
