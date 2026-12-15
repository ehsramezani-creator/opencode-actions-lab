# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Open tasks

### 1. Runner/Watcher lifecycle hardening and documentation alignment — highest priority
- [ ] Fix the Runner's changed-fingerprint reconciliation path so it clears stale `processId`, `processStartTimeUtc`, `processPath`, and `processRegisteredAtUtc` together with `approvalAtUtc` and `attemptId`.
- [ ] Add a focused regression test proving all stale approval/attempt/process identity fields are cleared when changed content is reconciled before a new execution.
- [ ] Update the five operator documents to describe the Watcher accurately as a stateful, persistent monitor: it writes `requests.json`, uses the shared lock, and persists notification-suppression flags, while never invoking OpenCode or publishing GitHub comments.
- [ ] Correct the User Guide Watcher command path and replace the obsolete "in-memory duplicate suppression" description with persistent-state behavior.
- [ ] Run the combined PowerShell parser, focused state-transition tests, and existing relevant isolated tests against the prepared Windows clone.

**Completed Issue #25 runtime evidence:** The initial T3 snapshot showed state `running`, attempt `ebb0ba84-760d-4499-ac87-3c8fc7a4dce1`, PID `16284`, and fingerprint `217d2ba8dc468cb642e9cfd85b0317d859d9a88264a4db09297173a62b968859`; the child was `opencode-cli`. After the title edit, the actual T1 Watcher printed `ISSUE CHANGED WHILE RUNNING — review after completion.` twice, then `CHANGED REQUEST #25 — REVIEW REQUIRED`. T2 completed normally and saved the result artifact. Final T3 showed `changed-needs-review` with `approvalAtUtc`, `attemptId`, and `processId` cleared. This confirms the live Watcher deferred the edit and did not interrupt the Runner. A separate T3 snapshot immediately after the edit was not captured, so unchanged PID/fingerprint values during that exact interval were not independently sampled.

PR #21: https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21  
Branch: `fix/watcher-noninterrupting`  
PR #21 remains a draft and unmerged. Review/merge requires separate explicit approval.

### 2. Fresh-clone Stage 6 security and reproducibility
- [ ] Verify runtime permission allow/deny enforcement.
- [ ] Verify exact model pinning and no automatic fallback.
- [ ] Verify saved-output and Publisher redaction with synthetic canary strings only.
- [ ] Check current model availability, price, limits, and retention terms before any new inference.
- [ ] Verify safe configuration and reproducibility without copying credentials, machine state, logs, or backups.
- [ ] Resolve only the previously unverified checks; preserve the historical 24 PASS / 0 FAIL / 7 NOT VERIFIED report.

### 3. VS Code and child-process lifecycle acceptance
- [ ] Verify task execution and extension/Watcher restart behavior.
- [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
- Live output display and attempt-specific output registration passed on Issue #13; do not repeat that test.

### 4. Clone-specific Publisher and supervised integration
- [ ] Verify the clone's separate exact `PUBLISH` gate, one-comment behavior, read-back/hash check, and independent ChatGPT read-back on a new dedicated test Issue.
- [ ] After tasks 1–3, run only necessary final integration checks with separate exact `SEND` and `PUBLISH` approvals.
- [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.
- [ ] Never reuse Issues #17–#19 or repeat accepted Issues #8–#12 Publisher checks.

### 5. Optional repository workflow
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Operating constraints

- Watcher remains manual-start only; automatic Windows sign-in startup is intentionally out of scope.
- Notifications are informational, never approval.
- `SEND` authorizes only the reviewed execution. `PUBLISH` authorizes only the reviewed result publication. Neither authorizes Git commit/push. PR merge requires separate explicit approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against the user's divergent working tree.
- Issue #17 contains a publication-policy contradiction; preserve its evidence and do not count it as a clean policy-compliant E2E pass.
- Issues #23–#25 are completed one-time runtime tests; do not reuse them.
