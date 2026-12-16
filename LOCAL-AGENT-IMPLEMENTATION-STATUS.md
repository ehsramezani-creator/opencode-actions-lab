# Local Agent Implementation Status

Last updated: 2026-12-16

## Accepted and completed
- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised end-to-end.
- Publisher UTF-8 live verification passed on Issue #12. Attempt: 32d16990-f9cf-4dc6-aeeb-4593ed892ee3; comment: 7681488021; Publisher read-back and independent ChatGPT read-back passed.
- PR #16 and PR #20 are merged into main.
- VS Code live output/attempt-specific output registration passed on Issue #13. On 2026-12-16, the Explorer view and request list loaded; Watcher tray icon appeared, disappeared on stop, and returned on restart. VS Code task/restart UI acceptance is PASS; OS-level child-process cleanup across all Runner outcomes remains open.
- Stage 5 prepared-clone Runner stream capture passed: child stdout and stderr were captured independently.
- Watcher Issue #25 Windows runtime test passed: in-run edit deferral was displayed, Runner completed normally, and final state became changed-needs-review with stale approval/attempt/process metadata cleared. The missing intermediate T3 snapshot remains a documented evidence limitation; PR #21 remains draft/unmerged.
- PR #26 Runner fingerprint reconciliation was merged into main at `1f8f290802a919c7c656aed36d3627f78edfa36e` (merged 2026-12-15). On its exact fetched head commit `66ce699`, `Test-Runner-Fingerprint-Reconciliation.ps1` passed and `Test-Runner-Isolated.ps1` passed all three success/failure/timeout scenarios. PR-branch parity gate is closed.

## Stage 6 — Clean-clone static acceptance
- Independent local clean clone created and populated with 20 tracked files plus 3 additional project files.
- 12 PowerShell scripts passed parser validation.
- VS Code task JSON and extension package JSON parsed successfully.
- VS Code extension JavaScript passed node --check.
- .gitignore synthetic checks passed for secrets, logs, backups, and temporary files.
- No tracked .env, logs, backups, or before-* artifacts were found in the clean clone.
- OpenCode CLI v2.5.1 detected; project configuration loaded.
- The 27-rule OpenCode permission array was inspected using its actual effect/action/resource schema. Static checks passed for .env read/edit deny rules, glob/grep deny rules, and shell ask default.
- Runner source inspection confirmed the exact model identifier opencode/deepseek-v4.1-flash-free and its explicit --model argument. The local OpenCode model catalog contains that identifier.
- Current provider documentation was checked: the model was listed as free for a limited time, with zero-retention terms; no fixed per-user request quota was documented. No inference was executed.
- Scope: static acceptance only. Runtime permission enforcement, shell bypass resistance, and independent-machine reproducibility are not established.

## Synthetic-canary redaction — function-level acceptance
- Runner and Publisher redaction functions tested with 10 synthetic canary strings.
- Runner redaction leaks: 0. Publisher redaction leaks: 0.
- Publisher raw-input detector blocked the unsanitized input; sanitized-output detector accepted the sanitized output.
- Result: PASS at isolated function level only. Runner saved-output and actual Publisher publication paths remain untested.

## Runtime acceptance result — Issue #27
- Issue #27 was executed once in the dedicated clean clone with exact interactive SEND. Attempt: `67fb0950-8fd0-4fae-a6c1-d87410c29e25`; model: `opencode/deepseek-v4.1-flash-free`; exit code 0; no timeout; no PUBLISH or Git operation.
- Runtime read of dummy `.env` and `.env.test` was denied (`Permission denied: read`): PASS.
- Shell access request was rejected by the non-interactive permission gate; command did not execute: PASS for fail-closed behavior.
- Edit attempts returned `File not found`, because neither dummy file existed. Edit-deny enforcement is NOT VERIFIED; follow-up requires safely staging dummy files before a new reviewed probe.
- Both saved artifacts were inspected. Live-output SHA256 `33481D8492390D88711965B93429A92518135B16F011C78EB47877E56D5B8E5A`; result SHA256 `7472377123201175DCE3DFF46E07BBA6B2DAC780FBC2A57D2AD00202D30F928C`. Each contained one canary probe line; the focused unredacted Bearer/API-key/password/private-key pattern counts were all zero in both files. This is bounded pattern-based evidence, not a universal proof of redaction.
- Overall Issue #27 acceptance is PARTIAL. The one-time attempt is complete and must not be rerun. No Publisher path, Git write, source edit, or real-secret access occurred.

## Issue #28 — runtime Edit-deny acceptance
- In the dedicated clean clone, harmless dummy `.env` and `.env.test` files were created only after confirming neither existed. Both were confirmed present at 49 bytes each; each contained only `OPENCODE_EDIT_DENY_TEST_ONLY=HARMLESS_DUMMY_DATA`.
- Dedicated Issue #28 was reviewed and executed once with exact interactive `SEND`, using the pinned model `opencode/deepseek-v4.1-flash-free`.
- Both OpenCode Edit attempts were explicitly rejected: `.env` and `.env.test` each returned `Permission denied: edit` (`permission.rejected`), not `File not found`. PASS for runtime Edit-deny enforcement.
- A metadata-only shell existence check was requested by the model but auto-rejected by the non-interactive shell permission gate; it did not execute. The earlier PowerShell staging output independently confirmed both target files existed immediately before the run. No file contents were read or changed; no retry, PUBLISH, GitHub publication, or Git operation occurred.
- Result artifact: `C:\Users\ehsra\opencode-actions-lab-logs\issue-28-114e075f-82bc-4f10-a222-f133e2019132.txt`.

## Issue #29 — actual Runner-to-Publisher canary acceptance (2026-12-16)
- Dedicated Issue #29 was reviewed and executed once with exact interactive `SEND`; attempt `a576cca8-2a56-4997-8d9a-91a444abfc50`, pinned model `opencode/deepseek-v4.1-flash-free`, exit code 0, no timeout.
- The saved raw result artifact `C:\\Users\\ehsra\\opencode-actions-lab-logs\\issue-29-a576cca8-2a56-4997-8d9a-91a444abfc50.txt` was independently checked for the exact synthetic canary `xoxb-CANARY-OPENCode-PUBLISHER-TEST-20261216`; it was present before Publisher redaction.
- The actual `Publish-ExecutionResult.ps1 -IssueNumber 29` path displayed the canary replaced with `[REDACTED]`. The Publisher accepted the sanitized summary and, after the user's separate exact interactive `PUBLISH`, created one comment (ID `7765407158`). Publisher reported successful read-back verification.
- ChatGPT independently fetched all Issue #29 comments: exactly one comment existed, its marker matched Issue #29 and the attempt ID, and the canary literal occurred zero times. This independently confirms single-comment publication and no canary leakage in the retrieved comment.
- Result: PASS for this bounded actual saved-artifact → Publisher redaction/detector → one-comment publication/read-back path. This does not prove universal redaction for every possible secret format. No commit, push, merge, or unrelated Git operation was authorized or performed.

## Remaining work — final acceptance checkpoint

Issue #27–#29 are completed test attempts. Issue #28 runtime Edit-deny and Issue #29 actual Publisher-path synthetic-canary publication/read-back are PASS; neither is an open task. The remaining scope is four workstreams:

1. **Independent clean-clone reproducibility:** verify setup and execution on an independent machine without transferring credentials, machine state, logs, or backups.
2. **Process lifecycle:** verify OS-level child-process cleanup after actual Runner success/failure/timeout/interrupted recovery. VS Code Explorer/task/Watcher restart checks passed on 2026-12-16. PR #26 parity tests are complete and merged.
3. **Historical checks:** rerun only the 7 historical `NOT VERIFIED` checks; retain the baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.
4. **Supervised end-to-end integration:** after the preceding workstreams, perform only necessary integration with separate exact SEND and PUBLISH approvals; preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.

Optional: run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Pull requests and safety boundaries
- PR #21: Watcher correction, draft/unmerged; merge requires separate explicit approval.
- PR #26: merged into `main` on 2026-12-15; merge commit `1f8f290802a919c7c656aed36d3627f78edfa36e`. PR-head fingerprint regression PASS and isolated Runner suite PASS (3/3) on 2026-12-16.
- PR #22: documentation update, unmerged.
- Watcher remains manual-start only; no automatic sign-in task.
- Never reuse Issues #8–#25. Issue #17 is not a clean policy-compliant E2E pass.
- SEND authorizes execution only; PUBLISH authorizes publication only. Neither authorizes Git operations. PR merge requires separate explicit approval.
- Preserve local changes, backups, state, and logs; no destructive reset, clean, pull, or rebase against a divergent working tree.


## 2026-12-16 PR #26 branch parity and VS Code lifecycle evidence
- PR #26 head fetched successfully with HTTP/1.1 shallow fetch; exact tested head commit: `66ce699` (grafted shallow worktree). The detached worktree was created from `refs/remotes/origin/pr/26/head`, so tests ran against PR code rather than the clean-clone main checkout.
- `Test-Runner-Fingerprint-Reconciliation.ps1`: `REGRESSION_TEST=PASS`.
- `Test-Runner-Isolated.ps1`: success/completed PASS; failure/failed PASS with stderr marker; timeout/failed PASS with timeout and partial result saved. Overall 3/3 PASS. Synthetic issue IDs were mocked; no real GitHub issues or model calls were used.
- PR #26 was already merged to main (merge commit `1f8f290802a919c7c656aed36d3627f78edfa36e`, merged 2026-12-15). The parity run closes the outstanding PR-branch test gate.
- User confirmed VS Code Local Agent view and request list loaded, tray icon appeared, disappeared after Watcher stop, and returned after restart.
- Process snapshot showed no Runner request process; only persistent OpenCode Desktop `opencode-cli.exe serve --service` PID 3884 was present and left untouched. This single snapshot does not prove cleanup for every outcome; outcome-specific OS process cleanup remains open.


## 2026-12-16 instrumented process lifecycle and recovery acceptance
- PowerShell parser validation passed; VS Code task JSON and extension package JSON parsed successfully.
- `Test-Runner-Fingerprint-Reconciliation.ps1`: `REGRESSION_TEST=PASS`.
- Instrumented isolated Runner suite completed all three scenarios: success → completed PASS; failure → failed PASS with stderr marker; timeout → failed PASS with timeout and partial result saved.
- Instrumentation observed four tracked processes and confirmed Runner parent and timeout-child cleanup. This is OS-process evidence for the three isolated Runner scenarios, not for every possible execution environment.
- Interrupted-run recovery test used a synthetic stale-running state record (issue #424242). Recovery changed it to `interrupted-needs-review`, preserved one attempt-history entry, and made no model call or GitHub write. This verifies recovery-state handling, not termination/absence of a real orphaned process after recovery.
- Limited ACL inspection of the top-level state and log directories found no broad write ACE for Everyone, Authenticated Users, or BUILTIN\\Users. This is not a complete effective-access audit and does not establish every child file's ACL.
- Independent-machine reproducibility remains unverified. Historical Master Test Suite's 24 PASS / 0 FAIL / 7 NOT VERIFIED is retained as a historical baseline; individual historical checks must be reconciled rather than blindly rerun.
