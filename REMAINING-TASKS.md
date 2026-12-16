# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

## Remaining work — priority order

1. **Integrate the verified Runner redaction fix — highest priority**
   - [ ] Transfer the locally tested `ConvertTo-SafeLogText` fix into the intended project branch and confirm the exact function diff.
   - [ ] Run the focused 10-case regression and temporary live/result artifact checks only if the integrated source differs from the already-tested local source.
   - Scope: no model call, real secret, GitHub write, SEND, or PUBLISH is needed. Issue #29's actual Publisher path and read-back are already accepted; do not repeat them.

2. **Close the recovery lifecycle boundary**
   - [ ] Decide whether recovery should remain fail-closed when the registered process is still active, or whether a separately approved cleanup action is required. Current evidence: the process-tree stop helper successfully stopped a controlled parent and child; the VS Code Recovery task successfully changed a stale synthetic request to `interrupted-needs-review` with no model call or GitHub write. The Recovery script itself rejects an active original process and does not invoke the stop helper. Do not describe these separate tests as proof that Recovery terminates an orphaned process tree.

3. **Complete VS Code task-runtime coverage**
   - [ ] Exercise only the remaining required VS Code tasks (Watcher, approved Runner, Publisher, and any required restart behavior) under their existing manual approval gates. The Recovery task was executed successfully from VS Code. Explorer/request-list and Watcher tray UI restart are already accepted; do not repeat those UI checks. Do not authorize SEND or PUBLISH unless a specific test is separately approved.

4. **Independent clean-clone reproducibility**
   - [ ] Verify setup and execution on an independent machine without copying credentials, machine state, logs, backups, or other machine-specific runtime data.

5. **Historical NOT VERIFIED reconciliation**
   - [ ] Reconcile the historical seven NOT VERIFIED items against current evidence; do not rerun completed checks. The historical 24 PASS / 0 FAIL / 7 NOT VERIFIED result is a historical snapshot, not a current test count.
   - Existing evidence closes runtime .env read/edit denial (Issues #27/#28), the shell ask-gate behavior, and the bounded Publisher approval/read-back path (Issue #29). Remaining documented limitations include shell-bypass resistance, full no-model-fallback control-flow evidence, integration of the locally verified Runner redaction fix, current model terms before any future inference, and remaining VS Code task runtime.

6. **Final acceptance sign-off**
   - [ ] Sign off after items 1–5 are verified or explicitly accepted as documented limitations. Do not repeat Issue #29 or any other accepted test without a source change.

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
