# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Completed work — removed from the open checklist
- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised end-to-end.
- PR #16 source transfer and clone-path corrections; PR #20 documentation alignment.
- Publisher UTF-8 live verification on Issue #12, including Publisher read-back and independent ChatGPT read-back.
- VS Code live-output display and attempt-specific output registration on Issue #13. Do not repeat.
- Watcher actual Windows issue-edit runtime test on Issue #25: in-run deferral was observed, Runner completed normally, and final state became changed-needs-review with stale approval/attempt/process metadata cleared. The missing intermediate T3 snapshot remains a documented evidence limitation.
- Stage 5 prepared-clone Runner stream test: child stdout/stderr markers were captured independently without cross-contamination.
- Prepared-clone Runner regression test: fingerprint reconciliation cleared stale approval, attempt, and four process identity fields; dedicated regression test PASS; isolated success/failure/timeout tests PASS.

## Remaining work

### Priority 1 — Fresh-clone security and reproducibility
- [ ] Verify runtime permission allow/deny enforcement using a controlled, non-destructive probe.
- [ ] Verify exact model pinning and absence of automatic/paid fallback; confirm current availability, price, limits, and retention before any inference.
- [ ] Verify Runner saved-output and Publisher redaction with synthetic canary strings only.
- [ ] Verify clean-clone configuration/reproducibility without copying credentials, machine state, logs, or backups.
- [ ] Re-run only the historical NOT VERIFIED checks; preserve the 24 PASS / 0 FAIL / 7 NOT VERIFIED baseline as historical evidence.

### Priority 2 — VS Code and child-process lifecycle
- [ ] Verify VS Code task execution and extension/Watcher restart behavior.
- [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
- Issue #13 live output display/attempt-specific output registration is accepted and closed; do not repeat it.

### Priority 3 — Clone Publisher and supervised integration
- [ ] Verify clone-specific exact PUBLISH gate, single-comment behavior, read-back/hash check, and independent ChatGPT read-back on a new dedicated test Issue.
- [ ] After priorities 1–2, run only necessary supervised integration with separate exact SEND and PUBLISH approvals.
- [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.
- [ ] Never reuse Issues #8–#12 or #17–#25.

### Priority 4 — Optional repository workflow
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Open pull requests and boundaries
- PR #21 Watcher non-interrupting correction: actual Issue #25 Windows runtime test passed; PR remains draft and unmerged. Review/merge requires separate explicit approval.
- PR #26 Runner fingerprint reconciliation: implementation and focused/isolated tests are complete in the prepared Windows clone. Only PR-branch parity rerun and review/merge remain; do not list the completed implementation/tests as open work. PR remains draft and unmerged.
- PR #22 contains this documentation update and remains unmerged.

## Operating constraints
- Watcher is manual-start only; automatic Windows sign-in startup is intentionally out of scope.
- Notifications are informational, never approval.
- Exact SEND authorizes only reviewed execution. Exact PUBLISH authorizes only reviewed publication. Neither authorizes Git commit/push. PR merge requires separate explicit approval.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Issue #17 contains a publication-policy contradiction; do not count it as a clean policy-compliant E2E pass.
- Do not reuse historical test Issues #8–#25.
