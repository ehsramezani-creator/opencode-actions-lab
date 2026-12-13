# OpenCode Actions Lab

An isolated test repository for two separate experiments:
- a manual GitHub Actions CLI-install check; and
- a Windows Local Agent that reads GitHub Issues and displays requests for supervised local handling.

This repository is not a bridge to the Windows machine through GitHub Actions. The Windows Local Agent runs locally.

## Safety rules

- This repository is separate from production project repositories.
- No production repository is modified by this lab.
- No paid model, paid fallback, or automatic model selection is allowed.
- No model/API credentials are used by the CLI-install workflow.
- The CLI-install workflow is manual-only and performs no model inference.
- Issue content is untrusted input. The Local Agent monitor only displays it; it does not execute issue content or call OpenCode.
- A local interactive approval is required before any model submission or consequential local action.

## Current repository status

1. The manual-only workflow is at `.github/workflows/opencode-install-check.yml`.
2. That GitHub-hosted workflow installs and checks `@opencode/cli@2.2.6`. This is the workflow's pinned test version, not the current Windows installation version.
3. The read-only Windows queue monitor is `local-agent/Watch-Requests.ps1`. It polls open issues labelled `opencode:ready` and displays them.
4. The monitor has in-memory duplicate suppression only; a restart can display an issue again.
5. The GitHub copy of the complete Windows Local Agent implementation has not yet been reconciled with the local working tree. In particular, do not infer that local Publisher or handoff changes are present in this branch.
6. No GitHub Actions model request or inference has been made by this repository.

## Local Agent implementation status

The following status reflects the user's reported local test outputs. It is not a claim that the corresponding local code has been committed or pushed to GitHub.

- [x] Runner outcomes: success, failure, and timeout tests passed.
- [x] Supervised OpenCode handoff: the exact `SEND` approval was exercised for Issue #8; OpenCode completed with exit code 0.
- [x] Publisher isolated tests: success, failed attempt, API failure, redaction, idempotency, leak blocking, and read-back mismatch handling all passed after the ANSI-normalization change.
- [x] End-to-end acceptance test: previously completed and confirmed. This stage is not pending and should not be rerun merely because the Publisher read-back defect was subsequently investigated.
- [ ] Live publication/read-back verification using the corrected Publisher: pending. The existing Issue #8 comment (ID `7679344393`) is preserved; do not repost to that issue.
- [ ] Reconcile the local implementation and tests with the GitHub branch before claiming the implementation is available from this repository.

The ANSI-normalization change removes both actual ANSI escape sequences and caret-escaped representations from result text before publication. The local syntax check, direct normalization test, real execution-log test, and isolated Publisher suite passed. These tests do not by themselves prove a successful live publication with the corrected Publisher.

Do not mark a test complete until its actual output has been inspected and recorded. Preserve the separate human approval gates: `SEND` authorizes the approved OpenCode task only; publication requires a separate exact `PUBLISH` approval.

## Windows local environment (last user-confirmed state)

- OpenCode CLI: v2.5.1.
- GitHub CLI: v2.96.0; authentication was confirmed.
- The OpenCode provider/model previously selected locally was DeepSeek V4.1 Flash Free. Its current availability and zero-cost status must be rechecked immediately before any new inference; no paid fallback is allowed.

## GitHub Actions install-check workflow

- [x] Repository visibility confirmed as public.
- [ ] Run the install/version-only workflow (no model call).
- [ ] Verify the workflow run reports the pinned CLI version v2.2.6.

## Local Agent implementation status

- [x] Read-only monitor exists in GitHub.
- [x] Local Runner success/failure/timeout tests passed (user-reported output).
- [x] Local supervised OpenCode handoff with exact `SEND` completed successfully for Issue #8 (user-reported output).
- [x] Local Publisher isolated suite passed, including success, failed attempt, API failure, redaction, idempotency, leak blocking, and read-back mismatch handling (user-reported output).
- [x] End-to-end acceptance test was previously completed and confirmed. It is not pending.
- [ ] Verify a live publication/read-back using the corrected Publisher. Preserve the existing Issue #8 comment; do not repost it.
- [ ] Reconcile and commit/push the local implementation before claiming the complete Local Agent implementation is present in this GitHub branch.

The checked boxes above describe reported local test results, not code already committed to this repository. The ANSI-normalization fix has passed local syntax, direct normalization, real-log, and isolated Publisher tests. Live publication with the corrected Publisher remains unverified.

The separate `SEND` and `PUBLISH` approvals remain mandatory. A `SEND` approval does not authorize GitHub publication.

## Historical local test evidence (from the user's setup log, 2026-12-12/13)

The following tests were previously reported from the Windows working copy; they have not been rerun from this GitHub checkout:

- The local `local-agent/Invoke-ApprovedRequest.ps1` passed a PowerShell parser check.
- The exact interactive `SEND` gate was exercised; cancellation prevented a request from being sent.
- OpenCode CLI v2.5.1 returned successful responses from the then-selected model `opencode/deepseek-v4.1-flash-free`. This is historical availability evidence only; it does not prove current free availability or billing status.
- A secret-file read attempt was explicitly denied.
- In temporary ASK-mode tests, Shell and Edit requests were rejected automatically in non-interactive runs; the original deny configuration was restored. Interactive approval behavior and OS-level sandboxing were not proven.
- The last recorded local Git state had a modified `LOCAL-AGENT-POLICY.md` and untracked `Invoke-ApprovedRequest.ps1`, `opencode.json`, and backups. No commit/push was reported.

These local files must be reconciled before changes are made. Their absence from this GitHub branch does not mean they are absent from the user's PC.