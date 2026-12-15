# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Priority 1 — Fresh-clone security and reproducibility
- [x] Issue #27 one-time supervised clean-clone run executed (attempt `67fb0950-8fd0-4fae-a6c1-d87410c29e25`, exit 0; exact model `opencode/deepseek-v4.1-flash-free`). Read denies for `.env`/`.env.test` and non-interactive shell approval rejection passed. Edit probes were inconclusive because the dummy files were absent. Both saved Runner artifacts were inspected: 0 matches for unredacted Bearer/API-key/password/private-key patterns; canary probe line present in each artifact. This is bounded pattern-based evidence, not proof against every possible secret format. Issue #27 is no longer queued and must not be rerun.
- [ ] Follow-up: create harmless dummy `.env` and `.env.test` files before a separately reviewed runtime edit-deny probe; confirm `permission.rejected` (not file-not-found).
- [ ] Test synthetic-canary redaction through the actual Publisher path; this requires a separate exact PUBLISH approval and must not be bundled into SEND.
- [ ] Verify clean-clone reproducibility without copying credentials, machine state, logs, or backups; independent-machine reproducibility remains separate from Issue #27.
- [ ] Re-run only the 7 historical NOT VERIFIED checks; retain the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.

## Priority 2 — VS Code and process lifecycle
- [ ] Verify VS Code task execution and extension/Watcher restart behavior.
- [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.

## Priority 3 — Publisher and supervised integration
- [ ] Verify clone-specific exact PUBLISH approval, single-comment publication, read-back/hash matching, and independent ChatGPT read-back on a new dedicated test Issue.
- [ ] After priorities 1–2, perform only necessary supervised integration with separate exact SEND and PUBLISH approvals.
- [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.

## Priority 4 — Optional
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Open pull requests and operating boundaries
- PR #21 and PR #26 remain draft/unmerged; review and merge require separate explicit approval.
- PR #26 still requires its PR-branch focused regression and isolated Runner suite rerun.
- PR #22 remains unmerged.
- Watcher is manual-start only; no automatic Windows sign-in task.
- Notifications are informational, never approval.
- Exact SEND authorizes execution only; exact PUBLISH authorizes publication only. Neither authorizes Git operations.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Issue #17 is not a clean policy-compliant E2E pass. Do not reuse historical test Issues #8–#25.
