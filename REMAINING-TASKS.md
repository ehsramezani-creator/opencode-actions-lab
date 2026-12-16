# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Completed in the 2026-12-16 acceptance session
- Issue #28 runtime Edit-deny: PASS. Both staged harmless dummy files received explicit `Permission denied: edit`.
- Issue #29 actual Runner-to-Publisher synthetic-canary path: PASS. Separate exact SEND and PUBLISH; one comment; independent read-back; canary absent from published comment.
- VS Code monitor: PASS. Local Agent Explorer view and request list loaded; Watcher tray icon appeared, disappeared on stop, and returned on restart.
- PR #26 fingerprint reconciliation: merged into `main` via merge commit `1f8f290802a919c7c656aed36d3627f78edfa36e`. On PR head commit `66ce699`, focused regression test PASS and isolated Runner success/failure/timeout suite PASS (3/3).
- Current process snapshot showed no Runner/OpenCode request process. The only matching process was the persistent OpenCode Desktop `serve --service` process (PID 3884); it was correctly left running.
- Existing acceptance items from Issues #13 and #25 remain accepted; do not repeat them.

## Remaining work — priority order

1. **Independent clean-clone reproducibility**
   - [ ] Verify setup and execution on an independent machine without copying credentials, machine state, logs, or backups.

2. **Process lifecycle**
   - [ ] Verify no orphaned child processes after actual Runner success, failure, timeout, and interrupted/recovered runs. The isolated suite passed all three state/result scenarios, but does not by itself prove OS process cleanup for every scenario.
   - [ ] Preserve the persistent OpenCode Desktop service; it is not a Runner child to terminate.

3. **Historical NOT VERIFIED checks**
   - [ ] Resolve only the 7 historical checks still marked NOT VERIFIED; preserve the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.

4. **Supervised end-to-end integration**
   - [ ] After the preceding workstreams, perform only necessary integration with separate exact SEND and PUBLISH approvals.
   - [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.

## Optional
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Pull requests and operating boundaries
- PR #26 is merged; do not repeat its focused regression or isolated Runner suite unless a source change invalidates the evidence.
- PR #21 Watcher non-interrupting correction remains draft/unmerged; review and merge require separate explicit approval.
- PR #22 documentation update status must be checked independently before any merge.
- Watcher remains manual-start only; no automatic Windows sign-in task.
- Notifications are informational, never approval.
- Exact SEND authorizes execution only; exact PUBLISH authorizes publication only. Neither authorizes Git operations.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Issue #17 is not a clean policy-compliant E2E pass. Do not reuse historical test Issues #8–#25.
