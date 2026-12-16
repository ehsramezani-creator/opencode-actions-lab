# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

Checkpoint: harmless dummy `.env` and `.env.test` staging is complete. Dedicated Issue #28 is open and labelled `opencode:ready`; it is awaiting user review and exact interactive `SEND`. No execution or publication has occurred.

## Final acceptance checkpoint — five remaining workstreams

1. **Runtime Edit-deny and security canary**
   - [x] Stage harmless dummy `.env` and `.env.test` files in the dedicated clean clone (both confirmed present, 49 bytes each; 2026-12-16).
   - [ ] Run the separately reviewed Issue #28 edit-deny probe; confirm both Edit operations return explicit policy rejection (`permission.rejected`), not `File not found`. No SEND has been given; execution remains pending.
   - [ ] Test synthetic-canary redaction through the actual Publisher path. This requires a separate exact interactive `PUBLISH` approval; it must not be bundled into `SEND`.

2. **Independent clean-clone reproducibility**
   - [ ] Verify clean-clone setup and execution on an independent machine without copying credentials, machine state, logs, or backups.

3. **VS Code and process lifecycle**
   - [ ] Verify VS Code task execution and extension/Watcher restart behavior.
   - [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.

4. **Historical NOT VERIFIED checks**
   - [ ] Re-run only the 7 historical checks still marked NOT VERIFIED; preserve the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.

5. **Supervised Publisher and end-to-end integration**
   - [ ] Verify clone-specific exact PUBLISH approval, single-comment publication, read-back/hash matching, and independent ChatGPT read-back on a new dedicated test Issue.
   - [ ] After the relevant security, reproducibility, and lifecycle checks, perform only necessary supervised integration using separate exact SEND and PUBLISH approvals.
   - [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.

## Optional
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
