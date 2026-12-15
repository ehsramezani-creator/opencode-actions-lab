# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-15

## Current status at a glance

- Four original acceptance stages: **PASS — already accepted; do not repeat without a specific failure or invalidating change.**
- READY FOR SEND / READY FOR PUBLISH notifications: **PASS in the tested Windows runtime**; latest implementation still needs to reach `main`.
- Source implementation: **not merged to `main`**; PR #16 is open.
- Documentation update: PR #20 is open; this checklist is maintained here as the current task source.
- Watcher: **manual start is the chosen operating mode**. Automatic Windows sign-in startup is intentionally not required; do not recreate the removed Scheduled Task unless the user changes this decision.
- Fresh-clone acceptance: **partial**. Latest recorded Master Test Suite result is 24 PASS, 0 FAIL, 7 NOT VERIFIED. NOT VERIFIED items are not passes.
- VS Code live monitor: code and core display have been exercised, but final clone-integrated runtime acceptance remains open.
- Issue #17: execution evidence exists, but its issue body prohibited Publisher/publication while a result comment was nevertheless created. This is a policy/evidence contradiction; do not count Issue #17 as a clean policy-compliant E2E pass and do not rerun it.

## Remaining checklist

### 1. Reconcile and merge Local Agent source into `main` — OPEN
- [ ] Review PR #16 and confirm the source files and their dependencies are complete and mutually compatible.
- [ ] Resolve any main-branch dependency gaps (including the Publisher's dependency on `Request-State.ps1`) before merging.
- [ ] Merge PR #16 only after review; no destructive changes to the user's local working tree.
- [ ] Verify the resulting `main` tree and merge commit SHA.
- Evidence: PR #16 is open, base `main`, head `sync/local-agent-source-only`, head SHA `a955edb0dfe860726c967b1ec8706b527b1ab45f`.

### 2. Reconcile documentation into `main` — OPEN
- [ ] Review PR #20 against the latest verified facts in this checklist.
- [ ] Correct stale or conflicting statements, especially the fresh-clone suite result and the intentional manual-only Watcher decision.
- [ ] Merge the documentation update only after the checklist and root documentation agree.
- Evidence: PR #20 is open, base `main`, head `docs/stage5-clone-acceptance-stage6`, head SHA `acda9f48336ba3f60eacdec688abb70e98109f18`.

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
- [x] Extension files and four VS Code tasks exist in the prepared clone.
- [x] Extension was opened and showed Local Agent requests and request detail/output information in earlier runtime testing.
- [x] Child-process test emitted both stdout and stderr markers; the Runner capture combined the streams, so independent stream separation in the Runner remains unproven.
- [ ] Reload the final clone extension version and verify that it follows the clone-local state/log paths.
- [ ] Verify real live output and request-state updates from an actual supervised run; do not use simulated output.
- [ ] Confirm cleanup/no leftover child process as part of this focused runtime test.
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
