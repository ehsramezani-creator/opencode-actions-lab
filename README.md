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
- `SEND` authorizes only the specifically reviewed OpenCode task. It does not authorize GitHub publication.
- GitHub publication requires a separate exact `PUBLISH` approval.

## Current repository status

1. The manual-only workflow is at `.github/workflows/opencode-install-check.yml`.
2. That GitHub-hosted workflow installs and checks `@opencode/cli@2.2.6`. This is the workflow's pinned test version, not the current Windows installation version.
3. The read-only Windows queue monitor is `local-agent/Watch-Requests.ps1`. It polls open issues labelled `opencode:ready` and displays them.
4. The monitor has in-memory duplicate suppression only; a restart can display an issue again.
5. The GitHub copy of the complete Windows Local Agent implementation has not yet been reconciled with the local working tree. Do not infer that local Publisher or handoff changes are present in this branch.
6. No GitHub Actions model request or inference has been made by this repository.

## Four-stage workflow acceptance status

The four agreed acceptance stages have already been completed and confirmed:

| Stage | Acceptance scope | Status |
|---|---|---|
| 1 | Runner success, failure, and timeout outcomes | PASS |
| 2 | Workspace access and supervised real OpenCode execution with exact `SEND` | PASS |
| 3 | Publish an execution result to GitHub and retrieve/read it in ChatGPT | PASS — previously demonstrated |
| 4 | Complete supervised end-to-end cycle | PASS — previously confirmed |

**Do not reopen or rerun Stage 3 or Stage 4 solely because of the later Publisher correction work.** The original acceptance evidence remains valid.

## Separate corrected-Publisher follow-up

A later defect was found in the Publisher's read-back comparison: ANSI escape sequences and caret-escaped representations could produce a mismatch after GitHub comment publication. This is a follow-up hardening/verification task, not an outstanding item in the four-stage acceptance checklist.

- The local Publisher was updated to strip actual ANSI escape sequences and caret-escaped representations before publication.
- Local syntax validation, direct normalization checks, a real execution-log normalization check, and the isolated Publisher test suite passed.
- The isolated suite covered success, failed attempt, API failure, redaction, idempotency, leak blocking, and read-back mismatch handling. These are isolated/mock tests, not live GitHub publication evidence.
- Issue #8 already contains comment ID `7679344393`. Preserve it; do not repost or retry publication to Issue #8.
- Issue #9 was used for the dedicated controlled verification. OpenCode completed the no-code-change task with exit code 0 after exact `SEND`; it reported `CORRECTED-PUBLISHER-LIVE-READBACK-TEST`.
- The corrected Publisher was then run once with exact `PUBLISH`. GitHub created comment `7680712268`, but the Publisher's read-back hash verification failed with `content mismatch`. ChatGPT independently fetched Issue #9 and confirmed exactly one comment exists with the expected issue/attempt marker and result string. This is a created publication with failed integrity verification; it is not a successful corrected-Publisher verification.
- Issue #10 (two-number PowerShell program) was published once after exact `PUBLISH`. GitHub created comment `7681111549` for attempt `7ec636e4-4eba-4588-a370-d262067d032c`. ChatGPT independently fetched the complete comment and confirmed exactly one comment exists. The Publisher reported a read-back mismatch: expected length 4580, actual length 4674, first differing UTF-16 code-unit index 502 (expected decimal 915 / U+0393, actual decimal 9580 / U+256C). The retrieved body contains visibly garbled character sequences in the execution log, consistent with an encoding/serialization problem; the precise root cause is not yet proven.
- Do not rerun the Publisher, repost, or create another comment on Issues #9 or #10. Preserve the existing comments. Diagnose the encoding/serialization comparison path offline before any further publication test. This optional follow-up does not reopen the four completed acceptance stages.

## Local Agent implementation status

The following local test results were reported by the user. They do not prove that the corresponding local code has been committed or pushed to this GitHub branch.

- [x] Runner success/failure/timeout tests.
- [x] Supervised OpenCode handoff using exact `SEND` for Issue #8.
- [x] Publisher isolated test suite after ANSI normalization.
- [x] Four-stage acceptance, including the previously confirmed end-to-end cycle.
- [ ] Reconcile the local implementation and tests with this GitHub branch before claiming the complete Local Agent implementation is available from this repository.

## Windows local environment (last user-confirmed state)

- OpenCode CLI: v2.5.1.
- GitHub CLI: v2.96.0; authentication was confirmed.
- The OpenCode provider/model previously selected locally was DeepSeek V4.1 Flash Free. Its current availability and zero-cost status must be rechecked immediately before any new inference; no paid fallback is allowed.

## GitHub Actions install-check workflow

- [x] Repository visibility confirmed as public.
- [ ] Run the install/version-only workflow (no model call).
- [ ] Verify the workflow run reports the pinned CLI version v2.2.6.

## Historical local test evidence (user-reported, 2026-12-12/13)

The following tests were reported from the Windows working copy; they have not been rerun from this GitHub checkout:

- The local `local-agent/Invoke-ApprovedRequest.ps1` passed a PowerShell parser check.
- The exact interactive `SEND` gate was exercised; cancellation prevented a request from being sent.
- OpenCode CLI v2.5.1 returned successful responses from the then-selected model `opencode/deepseek-v4.1-flash-free`. This is historical availability evidence only; it does not prove current free availability or billing status.
- A secret-file read attempt was explicitly denied.
- In temporary ASK-mode tests, Shell and Edit requests were rejected automatically in non-interactive runs; the original deny configuration was restored. Interactive approval behavior and OS-level sandboxing were not proven.
- The last recorded local Git state had a modified `LOCAL-AGENT-POLICY.md` and untracked `Invoke-ApprovedRequest.ps1`, `opencode.json`, and backups. No commit/push was reported.

These local files must be reconciled before changes are made. Their absence from this GitHub branch does not mean they are absent from the user's PC.
