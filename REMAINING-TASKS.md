# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-15

## Open tasks

### 1. Complete Watcher runtime acceptance and PR #21
- [ ] Test the actual Watcher process in Windows while a tracked request is running.
- [ ] Edit that GitHub Issue during the run and confirm the child process and active attempt identity remain unchanged.
- [ ] After the run ends, confirm the changed Issue is marked for review and cannot reuse the previous approval.
- [ ] Review PR #21 and merge only after runtime acceptance and separate user approval.

**Evidence already obtained:** PowerShell parsing passed. Two isolated tests against the extracted change-detection branch passed: a running request remains untouched; a completed request changes to `changed-needs-review` and its previous approval/attempt/process metadata is cleared. These tests did not run the live Watcher polling loop or a real child process, so they do not complete runtime acceptance.

PR #21: https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21  
Branch: `fix/watcher-noninterrupting`

### 2. Finish fresh-clone runtime acceptance
- [ ] Resolve the seven previously reported NOT VERIFIED items using the original suite report: model no-fallback enforcement, runtime permission deny probes, saved-output secret redaction, current model price/availability, VS Code task/restart behavior, Publisher approval, and full supervised E2E.
- [ ] Verify the final intended source and safe clone configuration without copying secrets or machine-specific state.
- [ ] Re-run only checks that remain unverified or failed.

### 3. Complete VS Code live-monitor acceptance
- [ ] Verify live state/output updates from an actual supervised run in the final clone.
- [ ] Verify stdout/stderr capture, task behavior, restart behavior, and child-process cleanup.

### 4. Complete remaining supervised integration
- [ ] After tasks 1–3, run only the required clone-specific integration checks.
- [ ] Obtain exact interactive `SEND` before OpenCode execution and separate exact `PUBLISH` before any GitHub result comment.
- [ ] Preserve attempt, exit code, result artifact, publication comment ID, and independent read-back evidence.
- [ ] Never reuse Issues #17–#19 or repeat the already accepted Issues #8–#12 checks.

### 5. Optional repository workflow check
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Operating constraints

- The four original acceptance stages and corrected Publisher live verification are already accepted; do not repeat them without a specific failure or invalidating change.
- Watcher remains manual-start only. Automatic Windows sign-in startup is intentionally out of scope.
- Notifications are informational, never approval.
- `SEND` does not authorize publication or Git operations. `PUBLISH` does not authorize commit/push. PR merge requires separate explicit approval.
- Preserve local changes, backups, credentials, state, and logs. Do not perform destructive reset/clean/pull/rebase operations against the user's divergent working tree.
- Issue #17 contains a publication-policy contradiction; preserve its evidence and do not count it as a clean policy-compliant E2E pass.
