# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Completed — do not repeat without a source change

- Issue #28 runtime Edit-deny: PASS. Both harmless staged dummy files received explicit Permission denied: edit.
- Issue #29 actual Runner-artifact → Publisher redaction → separately approved PUBLISH → one comment → Publisher read-back and independent ChatGPT read-back: PASS. The synthetic canary was absent from the published comment.
- Issue #13 VS Code live-output display and attempt-specific output registration: PASS.
- VS Code Local Agent Explorer/request list and Watcher tray stop/restart UI check: PASS. This does not prove VS Code task execution.
- Issue #25 actual Windows Watcher in-run edit deferral and post-completion review transition: PASS, with the documented missing intermediate T3 snapshot. PR #21 remains draft/unmerged.
- Runner stdout/stderr separation and isolated success/failure/timeout outcomes: PASS.
- Instrumented isolated Runner process lifecycle: Runner parent and timeout-child cleanup confirmed across success/failure/timeout scenarios.
- Recovery state handling: synthetic stale-running record transitioned to interrupted-needs-review; attempt history preserved.
- Recovery process-identity checks: exact active PID/path/start-time match PASS; identity-mismatch rejection PASS; exited-process recovery-state transition PASS.
- Limited top-level state/log ACL inspection: PASS for absence of broad write ACEs for Everyone, Authenticated Users, and BUILTIN\Users only. This is not a full effective-access or descendant-file ACL audit.
- PR #26 fingerprint reconciliation: merged into main at 1f8f290802a919c7c656aed36d3627f78edfa36e; focused regression and isolated Runner suite passed. Do not repeat.
- Original four acceptance stages, Issue #12 Publisher UTF-8 live verification, and accepted Issues #13/#25 remain closed.
- Runner redaction fix and focused synthetic persistence regression: 10/10 canaries PASS in the local clean clone; URL credentials and replacement-group defects corrected. The tested source change is not yet confirmed on the GitHub `main` branch, so integration remains open.

## Remaining work — priority order

1. **Integrate the verified Runner redaction fix — highest priority**
   - [ ] Transfer the locally tested `ConvertTo-SafeLogText` fix into the intended project branch and confirm the exact function diff; do not repeat the already-passed 10/10 synthetic test unless the integrated source differs.
   - [ ] Run only the focused redaction regression against the integrated source and confirm the sanitized temporary live/result artifacts. No model call, real secret, GitHub write, SEND, or PUBLISH is needed.
   - Scope: Issue #29's actual Publisher path and its approval/read-back test already passed; do not repeat them.

2. **Interrupted-recovery process lifecycle**
   - [ ] Verify OS-level absence/cleanup of a controlled Runner-like process tree after interrupted recovery. Existing recovery tests verified identity matching and state transition, not cleanup of a real orphaned process tree.
   - Preserve the persistent OpenCode Desktop serve --service process; it is not a Runner child and must not be terminated.

3. **VS Code task runtime**
   - [ ] Exercise only the required VS Code tasks and confirm their expected execution/restart behavior. Explorer/request-list and Watcher tray UI restart are already accepted; do not repeat those UI checks.

4. **Independent clean-clone reproducibility**
   - [ ] Verify setup and execution on an independent machine without copying credentials, machine state, logs, backups, or other machine-specific runtime data.

5. **Historical NOT VERIFIED reconciliation**
   - [ ] Reconcile the historical seven NOT VERIFIED items against current evidence; do not rerun completed checks. The historical 24 PASS / 0 FAIL / 7 NOT VERIFIED result remains a historical snapshot, not a current test count.
   - Runtime .env read/edit denial and shell ask-gate behavior have evidence from Issues #27/#28. Issue #29 closes the bounded Publisher approval/read-back path. Remaining limitations include shell-bypass resistance, full no-model-fallback control-flow evidence, integration of the locally verified Runner redaction fix, current model terms before any future inference, and VS Code task runtime.

6. **Final acceptance sign-off**
   - [ ] Sign off only after items 1–5 are either verified or explicitly accepted as documented limitations. The Issue #29 supervised Runner-to-Publisher path is already accepted; do not repeat it.

## Optional
- [ ] Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Pull requests and operating boundaries

- PR #26 is merged; do not repeat its tests unless a source change invalidates the evidence.
- PR #21 Watcher non-interrupting correction remains draft/unmerged; review and merge require separate explicit approval.
- PR #22 documentation update remains a separate PR; this direct documentation refresh does not imply that PR was merged.
- Watcher remains manual-start only; no automatic Windows sign-in task.
- Notifications are informational, never approval.
- Exact SEND authorizes execution only; exact PUBLISH authorizes publication only. Neither authorizes Git operations.
- Preserve local changes, backups, credentials, state, and logs. No destructive reset/clean/pull/rebase against a divergent working tree.
- Issue #17 is not a clean policy-compliant E2E pass. Do not reuse historical test Issues #8–#25.
