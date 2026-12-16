# Local Agent Implementation Status

Last updated: 2026-12-16

## Accepted and completed
- Original four acceptance stages: Runner success/failure/timeout; supervised OpenCode with exact SEND; GitHub publication/read-back; supervised end-to-end.
- Publisher UTF-8 live verification passed on Issue #12. Attempt: 32d16990-f9cf-4dc6-aeeb-4593ed892ee3; comment: 7681488021; Publisher read-back and independent ChatGPT read-back passed.
- PR #16 and PR #20 are merged into main.
- VS Code live output and attempt-specific output registration passed on Issue #13. VS Code task/restart and child-process lifecycle remain separate checks.
- Stage 5 prepared-clone Runner stream capture passed: child stdout and stderr were captured independently.
- Watcher Issue #25 Windows runtime test passed: in-run edit deferral was displayed, Runner completed normally, and final state became changed-needs-review with stale approval/attempt/process metadata cleared. The missing intermediate T3 snapshot remains a documented evidence limitation; PR #21 remains draft/unmerged.
- Runner fingerprint reconciliation and focused regression test passed in the prepared Windows clone. Isolated Runner success/failure/timeout tests passed. PR #26 still requires PR-branch parity rerun and review.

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

## Issue #28 — runtime Edit-deny probe prepared (not executed)
- In the dedicated clean clone, harmless dummy `.env` and `.env.test` files were created only after confirming neither existed. Both were confirmed present at 49 bytes each; each contains only `OPENCODE_EDIT_DENY_TEST_ONLY=HARMLESS_DUMMY_DATA`.
- Dedicated Issue #28 was created and labelled `opencode:ready` with scope limited to one OpenCode Edit attempt against each staged dummy file. It forbids reads, shell/alternate-tool writes, workarounds, unrelated paths, publication, and Git operations.
- Status: PREPARED / AWAITING REVIEW AND EXACT INTERACTIVE SEND. No Runner execution, model inference, PUBLISH, or Git operation has occurred for Issue #28. Do not treat issue creation or Watcher notification as approval.

## Remaining work — final acceptance checkpoint

The remaining acceptance scope is consolidated into five workstreams; completed Issue #27 work is not listed as an open task:

1. **Runtime Edit-deny and security canary:** execute the prepared Issue #28 probe after review and exact interactive SEND; confirm both edits are rejected by permission policy (not file-not-found); separately test synthetic-canary redaction through the actual Publisher path, requiring its own exact interactive `PUBLISH`.
2. **Independent clean-clone reproducibility:** verify setup and execution on an independent machine without transferring credentials, machine state, logs, or backups.
3. **VS Code and process lifecycle:** verify task execution, extension/Watcher restart behavior, and child-process cleanup after success, failure, timeout, and interrupted/recovered runs.
4. **Historical checks:** rerun only the 7 historical `NOT VERIFIED` checks; retain the baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.
5. **Supervised Publisher and end-to-end integration:** verify clone-specific exact PUBLISH approval, one-comment publication, read-back/hash matching, and independent ChatGPT read-back on a new dedicated test Issue; then perform only necessary supervised integration with separate exact SEND and PUBLISH approvals. Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.

Optional: run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Pull requests and safety boundaries
- PR #21: Watcher correction, draft/unmerged; merge requires separate explicit approval.
- PR #26: Runner fix and tests complete in prepared clone; PR-branch focused regression and isolated Runner suite rerun remain before review/merge. Draft/unmerged.
- PR #22: documentation update, unmerged.
- Watcher remains manual-start only; no automatic sign-in task.
- Never reuse Issues #8–#25. Issue #17 is not a clean policy-compliant E2E pass.
- SEND authorizes execution only; PUBLISH authorizes publication only. Neither authorizes Git operations. PR merge requires separate explicit approval.
- Preserve local changes, backups, state, and logs; no destructive reset, clean, pull, or rebase against a divergent working tree.
