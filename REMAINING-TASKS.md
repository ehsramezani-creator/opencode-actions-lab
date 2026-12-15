# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-15

## Open tasks

### 1. Live Watcher process-safety acceptance — highest priority
- [ ] On Windows, run the actual Watcher and a supervised request on a new dedicated test Issue.
- [ ] Edit the Issue during the registered run; verify the child process, attempt ID, process ID, and active fingerprint remain unchanged.
- [ ] After completion, verify the Issue becomes `changed-needs-review` and prior approval/attempt/process metadata is cleared.
- [ ] Review PR #21; merge only after runtime evidence and separate explicit approval.

PR #21: https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21  
Branch: `fix/watcher-noninterrupting`

Issue #23 was executed successfully with exact `SEND` while the Watcher was running, but its title was not changed before the Runner completed. Therefore it provides Runner execution evidence only—not evidence that the Watcher preserves a live child process or transitions the edited Issue after completion. Do not reuse Issue #23 or its approval.

**Approval boundary:** Creating a new GitHub test Issue and changing its title/body are external writes; obtain explicit approval before each new test cycle. Do not reuse prior approvals.

### 2. Fresh-clone Stage 6 security and reproducibility
- [ ] Verify runtime permission allow/deny enforcement.
- [ ] Verify exact model pinning and no automatic fallback.
- [ ] Verify saved-output and Publisher redaction with synthetic canary strings only.
- [ ] Check current model availability, price, limits, and retention terms before any new inference.
- [ ] Verify safe configuration and reproducibility from the intended source without copying credentials, machine state, logs, or backups.
- [ ] Re-run only the previously unverified checks; preserve the original 24 PASS / 0 FAIL / 7 NOT VERIFIED report as historical evidence.

### 3. Remaining VS Code and process lifecycle acceptance
- [ ] Verify task execution and extension/Watcher restart behavior.
- [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
- Live output display and attempt-specific output registration are already PASS; do not repeat Issue #13.

### 4. Clone-specific Publisher and supervised integration
- [ ] Verify the clone's separate exact `PUBLISH` gate, one-comment behavior, read-back/hash check, and independent ChatGPT read-back on a new dedicated test Issue.
- [ ] After tasks 1–3, run only necessary final integration checks with separate exact `SEND` and `PUBLISH` approvals.
- [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.
- [ ] Never reuse Issues #17–#19 or repeat the accepted Issues #8–#12 Publisher checks.

### 5. Optional repository workflow
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Operating constraints

- Watcher remains manual-start only; automatic Windows sign-in startup is intentionally out of scope.
- Notifications are informational, never approval.
- `SEND` authorizes only the reviewed execution. `PUBLISH` authorizes only the reviewed result publication. Neither authorizes Git commit/push. PR merge requires separate explicit approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against the user's divergent working tree.
- Issue #17 contains a publication-policy contradiction; preserve its evidence and do not count it as a clean policy-compliant E2E pass.
