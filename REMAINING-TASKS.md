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
   - [x] Instrumented isolated Runner success, failure, and timeout scenarios: all three expected states/results passed; four tracked processes were observed and Runner parent plus timeout child cleanup was confirmed.
   - [x] Interrupted-run recovery state test: synthetic stale-running record transitioned to `interrupted-needs-review`; attempt history was preserved; no model call or GitHub write occurred.
   - [ ] Verify OS-level process cleanup for interrupted/recovered runs. The recovery test verified state transition only, not a live process tree.
   - [x] Limited state/log ACL inspection found no broad write ACE for Everyone, Authenticated Users, or BUILTIN\\Users. This is not a complete effective-access or child-file ACL audit.
   - Operating constraint: preserve the persistent OpenCode Desktop service; it is not a Runner child to terminate.

3. **Historical NOT VERIFIED checks**
   - [ ] Reconcile the remaining historical NOT VERIFIED checks against current evidence. The limited top-level ACL inspection is now PASS; do not rerun checks already covered by Issues #28/#29 or current VS Code/Runner evidence. Preserve the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED as a historical snapshot, not a current test count.

4. **Final acceptance sign-off**
   - [ ] Reconcile the remaining independent-machine and historical-check limitations before final sign-off. Issue #29 already passed the bounded real Runner → saved artifact → separately approved Publisher → single comment → Publisher and independent read-back path; do not repeat it absent a source change or a specifically identified uncovered requirement.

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
