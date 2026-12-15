# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-15

## Open tasks

### 1. Live Watcher process-preservation acceptance — highest priority
- [ ] On Windows, run the actual Watcher with a new dedicated supervised request that remains active long enough for at least one Watcher poll after the Issue title is edited.
- [ ] While Runner is confirmed `running`, record the attempt ID, PID, and active fingerprint; edit the Issue title; verify the Watcher reports that it deferred the edit and that the child process and all three identifiers remain unchanged.
- [ ] After Runner completion, verify `changed-needs-review` and cleared approval, attempt, and process metadata.
- [ ] Review PR #21; merge only after runtime evidence and separate explicit approval.

PR #21: https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21  
Branch: `fix/watcher-noninterrupting`

**Latest test evidence:** On Issue #24, the Runner live artifact recorded state `running`, attempt `0daa013f-d425-46ed-960e-096297e89bed`, and PID `2036`. The Issue title was edited at 20:08:16 and the Runner completed at 20:08:17. The Watcher later displayed `CHANGED REQUEST #24 — REVIEW REQUIRED`; the final persistent record was `changed-needs-review` with approval, attempt, PID, and process identity fields cleared. This verifies the post-completion review transition. It does **not** verify preservation during an active run: the expected `ISSUE CHANGED WHILE RUNNING — review after completion.` message was not observed, and the one-second edit-to-completion window was too short to establish that the Watcher polled while the process was active. Do not reuse Issue #24.

### 2. Fresh-clone Stage 6 security and reproducibility
- [ ] Verify runtime permission allow/deny enforcement.
- [ ] Verify exact model pinning and no automatic fallback.
- [ ] Verify saved-output and Publisher redaction with synthetic canary strings only.
- [ ] Check current model availability, price, limits, and retention terms before any new inference.
- [ ] Verify safe configuration and reproducibility without copying credentials, machine state, logs, or backups.
- [ ] Re-run only previously unverified checks; preserve the historical 24 PASS / 0 FAIL / 7 NOT VERIFIED report.

### 3. Remaining VS Code and process lifecycle acceptance
- [ ] Verify task execution and extension/Watcher restart behavior.
- [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
- Live output display and attempt-specific output registration were verified on Issue #13; do not repeat that test.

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
