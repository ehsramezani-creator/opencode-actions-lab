# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

Checkpoint: Issue #28 runtime Edit-deny and Issue #29 actual Publisher-path synthetic-canary acceptance are PASS on 2026-12-16. Issue #29 used separate exact `SEND` and `PUBLISH` approvals; one comment was independently retrieved with no canary leakage.

## Final acceptance checkpoint — four remaining workstreams

1. **Runtime Edit-deny and security canary — COMPLETE**
   - [x] Stage harmless dummy `.env` and `.env.test` files in the dedicated clean clone (both confirmed present, 49 bytes each; 2026-12-16).
   - [x] Issue #28 runtime Edit-deny: both `.env` and `.env.test` Edit attempts were explicitly rejected (`Permission denied: edit` / `permission.rejected`), not `File not found`. Both files had been independently confirmed present immediately before the run (49 bytes each). The optional metadata-only existence check during the run was itself rejected by the shell permission gate and did not execute. One attempt only; no retry, read, file modification, publication, or Git operation. Result artifact: `C:\Users\ehsra\opencode-actions-lab-logs\issue-28-114e075f-82bc-4f10-a222-f133e2019132.txt`.
   - [x] Issue #29 actual Publisher-path synthetic-canary test: raw artifact contained the canary; Publisher preview replaced it with `[REDACTED]`; sanitized summary passed the detector; exact separate `PUBLISH` created one comment; Publisher read-back and independent ChatGPT retrieval confirmed exactly one matching comment and zero canary occurrences. Bounded PASS; not a universal redaction guarantee.

2. **Independent clean-clone reproducibility**
   - [ ] Verify clean-clone setup and execution on an independent machine without copying credentials, machine state, logs, or backups.

3. **VS Code and process lifecycle**
   - [ ] Verify VS Code task execution and extension/Watcher restart behavior.
   - [ ] Verify child-process cleanup after success, failure, timeout, and interrupted/recovered runs.

4. **Historical NOT VERIFIED checks**
   - [ ] Re-run only the 7 historical checks still marked NOT VERIFIED; preserve the historical baseline of 24 PASS / 0 FAIL / 7 NOT VERIFIED.

5. **Supervised Publisher and end-to-end integration**
   - [x] Issue #29 verified clone-specific exact PUBLISH approval, one-comment publication, Publisher read-back, and independent ChatGPT read-back.
   - [ ] Complete any remaining broader end-to-end integration only after the independent-clone, lifecycle, and historical checks, using separate exact SEND and PUBLISH approvals.
   - [ ] After the relevant security, reproducibility, and lifecycle checks, perform only necessary supervised integration using separate exact SEND and PUBLISH approvals.
   - [ ] Preserve attempt ID, exit code, result artifact, comment ID, and independent read-back evidence.



## Issue #29 — actual Runner-to-Publisher canary acceptance (2026-12-16)
- Dedicated Issue #29 was reviewed and executed once with exact interactive `SEND`; attempt `a576cca8-2a56-4997-8d9a-91a444abfc50`, pinned model `opencode/deepseek-v4.1-flash-free`, exit code 0, no timeout.
- The saved raw result artifact `C:\\Users\\ehsra\\opencode-actions-lab-logs\\issue-29-a576cca8-2a56-4997-8d9a-91a444abfc50.txt` was independently checked for the exact synthetic canary `xoxb-CANARY-OPENCode-PUBLISHER-TEST-20261216`; it was present before Publisher redaction.
- The actual `Publish-ExecutionResult.ps1 -IssueNumber 29` path displayed the canary replaced with `[REDACTED]`. The Publisher accepted the sanitized summary and, after the user's separate exact interactive `PUBLISH`, created one comment (ID `7765407158`). Publisher reported successful read-back verification.
- ChatGPT independently fetched all Issue #29 comments: exactly one comment existed, its marker matched Issue #29 and the attempt ID, and the canary literal occurred zero times. This independently confirms single-comment publication and no canary leakage in the retrieved comment.
- Result: PASS for this bounded actual saved-artifact → Publisher redaction/detector → one-comment publication/read-back path. This does not prove universal redaction for every possible secret format. No commit, push, merge, or unrelated Git operation was authorized or performed.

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
