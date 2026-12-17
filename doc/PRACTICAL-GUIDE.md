# OpenCode Actions Lab — Practical Operating Guide

This guide explains the operational workflow, from preparing the computer through retrieving and publishing a result. Commands are written for PowerShell on Windows.

## 1. Prerequisites and One-Time Setup

**If the initial setup for this clone has already been completed successfully according to [First-Run Repository Preflight](../fristrun.md), do not repeat those steps for each practical request.** Tool installation, initial GitHub CLI authentication, verification of the fixed OpenCode CLI path/version, repository-file checks, and the initial Security Preflight belong to the one-time setup for that clone and computer.

If you create a fresh clone, change computers or accounts, modify a relevant tool or configuration, or a runtime control reports a failure, return to [First-Run Repository Preflight](../fristrun.md) and repeat only the checks relevant to that change or failure.

Current fixed Runner values (reference only; they are not instructions to repeat setup):

- CLI path: `$env:APPDATA\\ai.opencode.desktop\\cli\\2.5.1-x64\\opencode-cli.exe`
- Exact model: `opencode/deepseek-v4.1-flash-free`
- Execution timeout: 900 seconds

**Required before every actual model run:** Check current access to the exact model, input/output pricing, quota/rate limits, and data-retention terms. A successful first-run check or locally stored credentials do not guarantee current provider access or that the service remains free. Do not substitute another model; stop if current conditions cannot be verified.

Runner automatically invokes the Security Guard at its designated runtime checkpoints. Do not bypass these controls or confuse them with one-time installation and setup tasks.

### Three-Terminal Layout and Daily Startup

Use exactly three tabs in one Windows Terminal window, all running PowerShell 7:

- **Terminal 1 — Watcher:** monitors GitHub but displays complete details only for Issues awaiting review (`discovered` or `changed-needs-review`). Once SEND starts an attempt, the Issue disappears from this window; completed, failed, and published work is handled by the Receive/Publish terminals and is not retained in the Watcher display. It is read-only.
- **Terminal 2 — Receive:** runs Receive-Requests.ps1. It starts directly at the Issue-number prompt and invokes Runner when a number is entered. Runner's full Issue details are suppressed here because they are displayed in Terminal 1. The exact SEND approval remains manual.
  While waiting for input, it displays the read-only Receive queue from local State and refreshes the screen every 60 seconds. It lists only `discovered` and `changed-needs-review` requests. The refresh preserves any partially typed Issue number.
- **Terminal 3 — Publish:** runs Publish-Requests.ps1. It repeatedly asks only for the number of a completed Issue and invokes Publisher. Publisher still displays the redacted publication summary and requires the exact manual PUBLISH approval.
  While waiting for input, it displays the read-only publication queue from local State and refreshes every 60 seconds. It lists only `completed` or `failed` attempts whose current attempt has not been recorded as published. Completed attempts are listed only when their result artifact exists. After successful publication is recorded in State, that attempt disappears from the next queue refresh. Failed or unverified publication attempts remain visible.

The launcher is Start-OpenCode-Lab.ps1 in the repository root. Run it from the repository clone:

```powershell
pwsh -NoProfile -File .\Start-OpenCode-Lab.ps1
```

The launcher locates the expected clone using its own folder, the current folder, and common clone locations; it stops if no clone or multiple matching clones are found. It then validates the repository and opens the three named tabs in Windows Terminal. It does not execute Runner or Publisher for any Issue. It does not create a Scheduled Task or configure Windows sign-in startup.

Terminal 1 runs:

```powershell
pwsh -NoProfile -File .\local-agent\Watch-Requests.ps1
```

Terminal 2 runs Receive-Requests.ps1; Terminal 3 runs Publish-Requests.ps1. All three tabs start in the repository root. Both receiver scripts load `local-agent/Queue-Display.ps1`, which reads the local State file without writing to it or calling GitHub. Its 60-second refresh clears and redraws only the waiting screen; it preserves typed input. During Runner or Publisher execution, their normal output is not cleared or overwritten. After each Runner/Publisher operation returns, the terminal preserves all operation output and waits for a single key: press `N` to refresh and return to the queue (no Enter required), or `Q` to stop the loop. Other keys are ignored.

Keep all three tabs open for the work session. Do not start duplicate Watcher, Receive, or Publish loops. Type Q at the Receive or Publish number prompt to stop that loop; use Ctrl+C in Terminal 1 to stop Watcher. Do not close a tab while its Runner or Publisher operation is active.

## 2. Model Conditions Before Execution

Terminal 2 — Receive does not repeat repository, Git, CLI-path, or model-catalog checks at startup. The launcher already opens all three tabs in the repository root, and Runner performs its own required request-time validation and Security Guard checks.

Before every actual model execution, verify current access to the exact model `opencode/deepseek-v4.1-flash-free`, input/output pricing, quota/rate limits, and data-retention terms. A local model listing or stored credentials do not prove these conditions. Do not substitute another model; stop if current conditions cannot be verified.

Runner's automatic Security Guard checks remain required for every request at their designated runtime checkpoints.

## 3. Create a Request in GitHub

Create a new GitHub Issue in `ehsramezani-creator/opencode-actions-lab` and add this label:

```text
opencode:ready
```

The request body must be clear and bounded and should specify at least:

1. The objective and expected deliverable.
2. The permitted repository and file/folder scope.
3. Whether creating or editing files is allowed.
4. Whether build, test, or other commands may be run.
5. Prohibited actions, such as accessing secrets, environment files, external paths, the network, or performing Git operations.
6. Success criteria and stop conditions.
7. An explicit statement that OpenCode must not publish the result to GitHub.

Do not put passwords, tokens, private keys, or confidential information in the Issue. After creating it, note the Issue number and confirm that the Issue is open and has the exact `opencode:ready` label.

### Standard Draft to Send to ChatGPT

After preparing the program description, send the following draft to ChatGPT and replace the “Program description” placeholder with your actual requirements:

> **I want to build the following program:**
>
> Program description:
>
> After the request has been finalized:
> 1. Create a GitHub Issue in the `ehsramezani-creator/opencode-actions-lab` repository.
> 2. Record the complete request title and body.
> 3. Add the `opencode:ready` label and verify that it was applied.
> 4. Report the Issue number and its direct URL.
> 5. Instruct me to start the three-tab launcher and wait for my confirmation that all three terminals are ready.
> 6. Ensure the complete Issue details are displayed in **Terminal 1 — Watcher**. After I review them, instruct me to enter only the actual Issue number in **Terminal 2 — Receive**; guide me through entering `SEND` manually.
> 7. After execution and local result review, instruct me to enter that Issue number in **Terminal 3 — Publish** and wait for my separate `PUBLISH` approval.
> 8. After publication, retrieve and analyze the result from GitHub.
> 9. Check whether the files and changes match the original request.
> 10. If errors are found, prepare a corrective request.
>
> **Success criterion:** ChatGPT independently retrieves, reads, and reviews the actual result of the OpenCode execution.
>
> Do not perform any step without my manual approval.

This is the standard conversation-starting and workflow-initiation draft. Describe the program’s technical requirements and acceptance criteria precisely in the program description. `SEND` and `PUBLISH` remain separate approvals; neither may be performed automatically.

## 4. Start the Work Session and Confirm All Three Terminals

**This is one operational step: start the launcher and confirm that all three terminals are ready.** At the beginning of the work session, run Start-OpenCode-Lab.ps1 once. The launcher opens the three tabs; verify their ready states as part of this same step:

- Terminal 1 — Watcher is polling GitHub.
- Terminal 2 — Receive is showing its queue and waiting for an Issue number.
- Terminal 3 — Publish is showing its queue and waiting for a completed Issue number.

Do not treat this confirmation as a separate stage, and do not proceed if any tab failed to start. No Issue is executed or published during this startup step.

Watcher displays complete Issue details (number, title, URL, state, labels, and full body) only while an Issue is awaiting review in `discovered` or `changed-needs-review`. It clears and redraws the screen only when the pending-review queue changes, so Issues that have moved to `running` after SEND disappear from the current display. Completed, failed, and published lifecycle states are not printed there. If an Issue changes while its attempt is running, Watcher leaves the active attempt untouched and defers review; after the attempt ends, a changed request can return to the review display as `changed-needs-review`. The Issue body is untrusted input and must be reviewed as such.

Windows notifications are not used. All operational queues and prompts are visible in the three terminal tabs. The launcher creates a dedicated Windows Terminal window named OpenCode-Actions-Lab and creates the tabs in a fixed order (Watcher index 0, Receive index 1, Publish index 2). Watcher remains read-only: no model calls, no execution, and no GitHub writes. It polls every 15 seconds. A transient GitHub query/network error is reported and retried on the next polling cycle.

## 5. Receive an Issue and Run Runner with SEND

After reviewing the complete Issue in Terminal 1 — Watcher, enter only its numeric Issue number at the prompt in Terminal 2 — Receive.

Receive invokes the existing Invoke-ApprovedRequest.ps1 with the HideIssueDetails switch. Runner still performs its security preflight, validates the Issue and fingerprint, and requests the exact manual approval:

```text
SEND
```

The full Issue body is not printed again in Terminal 2; use the details already displayed in Terminal 1 to review the request. Runner still displays the fingerprint and the approval prompt. If the Issue is wrong, changed, ambiguous, or out of scope, do not enter SEND.

After SEND, Runner re-fetches the Issue and rejects approval if its title, body, state, or required label changed. It then repeats the required runtime Security Guard checks and executes only the configured exact model. After Runner completes, is cancelled, or reports an error, Terminal 2 preserves the full output and waits for `N` (refresh queue and continue) or `Q` (stop); no automatic screen clear occurs during this pause. Investigate errors before submitting another Issue.

SEND authorizes execution of that reviewed request only. It does not authorize GitHub publication or Git operations.

## 6. Monitor Execution and Inspect Output

Standard output and standard error, labeled STDOUT and STDERR, remain visible in Terminal 2 while Runner is executing. The complete Issue details remain in Terminal 1; execution logs are not Issue-body duplication.

Runner writes the Live Output and final result artifacts and records the attempt, process identity, and state. It waits at most 900 seconds and attempts to clean up the OpenCode process and its child processes on timeout or exit.

Default data paths:

```text
State:
%USERPROFILE%\opencode-actions-lab-state\requests.json

Audit:
%USERPROFILE%\opencode-actions-lab-logs\audit.jsonl

Live output:
%USERPROFILE%\opencode-actions-lab-logs\issue-<ISSUE>-<ATTEMPT>.live.txt

Final result:
%USERPROFILE%\opencode-actions-lab-logs\issue-<ISSUE>-<ATTEMPT>.txt
```

When Runner returns, review the exact result file path it reported. Confirm the Issue number and Attempt ID, exit code, output, errors, and scope. completed means the process exited with code zero; it does not by itself guarantee correctness. Do not submit an Issue number to Terminal 3 until the result has been reviewed and is ready for publication.

## 7. Publish a Completed Issue with PUBLISH

After reviewing the result artifact, enter only that Issue number at the prompt in Terminal 3 — Publish.

The Publish receiver invokes the existing Publish-ExecutionResult.ps1. Publisher validates the request fingerprint, attempt state, and result artifact; creates a bounded redacted summary; and displays the proposed publication content in Terminal 3. Review the summary carefully for confidential information and out-of-scope content.

To publish, type this exact text:

```text
PUBLISH
```

Any other input cancels publication. After approval, Publisher rechecks the Issue, creates one comment, and reads that comment back from GitHub to verify it. The expected success message is:

```text
Published and verified: <GitHub comment URL>
```

After Publisher returns successfully or publication is cancelled, Terminal 3 preserves the complete output and waits for `N` (refresh queue and continue) or `Q` (stop); no automatic screen clear occurs during this pause. Once Publisher records `publishedAttemptId` matching the current `attemptId`, that Issue is excluded from the Publish queue on the next refresh. On any Publisher error, Terminal 3 preserves the error output and waits for `N` or `Q`; either key then stops the loop rather than accepting another Issue number. Investigate the error and publication state before restarting it. An error or an unverified/uncertain publication is not treated as published and must remain under investigation. If read-back fails after a comment was created, inspect the existing comment independently and do not publish the same Issue again.

PUBLISH authorizes one result comment on the same Issue only; it does not authorize commit, push, merge, or publication of project files.

## 8. Independently Retrieve the Result in ChatGPT

After receiving `Published and verified`, provide the Issue number or URL to ChatGPT and ask it to retrieve the Issue comments from GitHub.

Check that:

- Exactly one result comment exists for the intended attempt.
- The comment marker, Issue number, and Attempt ID are correct.
- The status and result summary match the local result file and Publisher output.
- The comment ID and URL match Publisher's success message.

Publisher's read-back verification and ChatGPT's independent retrieval are two separate checks.

## 9. If the Request Changes

If the Issue title or body changes after it has been recorded in State, its SHA-256 fingerprint changes and its state becomes changed-needs-review. Watcher displays the complete changed Issue in Terminal 1 for review. No Windows notification is sent.

1. Read the changed Issue in Terminal 1.
2. Confirm that the change was intentional and approved by you.
3. Enter the Issue number again in Terminal 2 — Receive.
4. Review the new fingerprint and enter SEND only after you have reviewed the changed Issue.

Approval for the previous version is not valid for the changed request. While an attempt is active, Watcher does not interfere with it; it displays the changed request and defers state reconciliation until the attempt ends.

## 10. Recover an Interrupted Execution

If Terminal 2 — Receive was closed or execution was interrupted and State remains running, first investigate the process status. Reopen the three-tab launcher only after confirming that no duplicate Runner or Watcher process is active. In Terminal 2 — Receive, run:

```powershell
pwsh -NoProfile -File .\local-agent\Recover-InterruptedRequest.ps1 -IssueNumber 123
```

Replace 123 with the actual Issue number. If the main process is still active, the recovery script rejects the operation. It also stops if process identity cannot be verified. Only after confirming that the main process is no longer active will it request the exact text RECOVER.

After recovery, the state becomes interrupted-needs-review. This script neither reruns the model nor writes anything to GitHub. It does not terminate an active process.

## 11. Important Errors and Correct Responses

| Condition | Action |
|---|---|
| GitHub CLI is not authenticated | Fix GitHub CLI authentication; do not continue until it succeeds. |
| OpenCode CLI cannot be found | Check the CLI installation/path; do not substitute another model or path without authorization. |
| Security Preflight reports a native build-agent permissions mismatch | Stop before `SEND`. Do not rerun Runner or edit `opencode.jsonc` to silence the check. The Guard accepts either the exact 27-rule baseline or that baseline plus only the two manifest-approved test allowances (`python sqrt.py` and `python --version`), in the exact expected order. Any other added, removed, reordered, or changed rule must be investigated; resume only after the Security Guard passes. |
| Issue is closed or lacks the label | Correct the Issue in GitHub and review it again. |
| Issue changed after SEND | Approval was rejected; review the new version from the beginning. |
| Runner ends with an error or timeout | Inspect the result file and State; do not claim success. |
| Result is incomplete or out of scope | Do not enter PUBLISH. |
| Publisher fails before creating a comment | Investigate and correct the cause; do not bypass controls. |
| Comment was created but read-back failed | **Stop. Do not run Publisher again or create a second comment.** Inspect the existing comment independently in GitHub. |
| State is locked or another process is active | Do not start a parallel run; inspect the process and lock state. |

## 12. Local Data and New Clones

These paths are outside the repository and specific to the computer:

- `$HOME\\opencode-actions-lab-state`
- `$HOME\\opencode-actions-lab-logs`

A new clone does not automatically receive State, Logs, GitHub credentials, local OpenCode settings, or computer-specific files. Do not copy this data without review, and never commit credentials to the repository.

Do not use destructive commands such as `git reset --hard`, `git clean -fd`, or pull/rebase on a working tree containing unreviewed local changes.

## 13. GitHub Actions Scope

Two manually triggered workflows are available on GitHub-hosted Linux runners:

- `.github/workflows/opencode-install-check.yml` installs and verifies the configured OpenCode CLI version. It does not connect to the Windows computer or run the Local Agent.
- `.github/workflows/python-tests.yml` checks out the selected repository ref, sets up Python 3.14, and runs the standard-library `unittest` suite found under `tests/`. Test files must be named `test_*.py`. The workflow fails clearly if the test directory or test files are missing.

The Python test workflow:

- Runs only when manually started from the GitHub Actions tab; it does not run OpenCode or the Local Agent.
- Uses a GitHub-hosted ephemeral runner with `contents: read` permission only.
- Does not receive repository secrets, write to the repository, create commits, push changes, modify Issues, or publish results.
- Executes the repository's test code, so only run it on a ref whose test files you trust.
- Does not test uncommitted files that exist only on the Windows computer. The code and tests must first be present on the selected GitHub ref.

The workflow file is currently committed on the `mini` branch. GitHub only enables `workflow_dispatch` for workflows present on the repository's default branch (`main`), so this workflow must first be reviewed and merged/copied to `main` before it can be started manually from the Actions tab. The current `mini` branch does not yet contain a `tests/` directory; add trusted `unittest` files under `tests/` before expecting a passing run. Once enabled, open **Actions → Python tests → Run workflow**, select the intended branch/ref, and start it manually. Review the run and its logs; a successful workflow means the discovered tests passed, not that the entire application is correct.

This is a separate test stage. The Local Agent lifecycle and its SEND/PUBLISH approvals remain unchanged; this workflow does not replace them.

## 14. Work-Session Startup and Per-Request Checklists

### Once at the beginning of each work session/day

- [ ] **Single startup step completed:** ran the three-tab launcher once and confirmed Terminal 1 — Watcher is polling, Terminal 2 — Receive is waiting for an Issue number, and Terminal 3 — Publish is waiting for a completed Issue number.

### Before each actual model execution

- [ ] Current exact-model/account access, pricing, available quota/rate limits, and data-retention terms were checked.

### For each Issue/request

- [ ] Watcher is running and displayed the complete Issue details in Terminal 1.
- [ ] The Issue is open and has the `opencode:ready` label.
- [ ] The Issue text, scope, and stop conditions are precise and contain no secrets.
- [ ] The Issue number was entered in Terminal 2 — Receive and Runner's automatic runtime security checks passed.
- [ ] The user reviewed the Issue in Terminal 1 and explicitly entered `SEND` in Terminal 2.
- [ ] OpenCode execution ended and the result file was reviewed.
- [ ] The Issue number was entered in Terminal 3 — Publish, the publication summary was reviewed, and the user separately entered `PUBLISH`.
- [ ] The comment URL was received and the result was independently checked in GitHub/ChatGPT.

For architecture and security boundaries, see the [Technical Overview](TOOL-OVERVIEW.en.md).


## 15. Verified End-to-End Run — Issue #39

On 17 December 2026, Issue [#39](https://github.com/ehsramezani-creator/opencode-actions-lab/issues/39) exercised the complete GitHub-to-local-OpenCode workflow.

- Security Preflight passed at the initial check and both subsequent runtime checks.
- Reviewed request fingerprint: `daad361d01dd39628acc8aab25174b052965ac8df7b20ddf83137c2a328f409c`.
- Exact model: `opencode/deepseek-v4.1-flash-free`.
- Runner completed with exit code `0`, without timeout. Attempt ID: `abf0692c-cc25-4876-8424-306adfb811f0`.
- The execution report identified `sqrt.py` as the only edited file and stated that `opencode.jsonc` was read but not modified.
- Tests covered positive values, zero and negative zero, surrounding whitespace, a large finite value, negative values, non-numeric and empty input, NaN, positive/negative infinity, overflow to infinity, and EOF/no input.
- Publisher was separately reviewed and approved with `PUBLISH`; GitHub read-back verification succeeded.

Published result: [Issue #39 execution comment](https://github.com/ehsramezani-creator/opencode-actions-lab/issues/39#issuecomment-7819520307).

### Scope-audit observation

The captured execution trace also contains `Glob "*"` with 17 matches. This is broader repository discovery than the Issue's intended file-only inspection scope. The trace shows an edit to `sqrt.py` and the report says no other file was modified, but the execution log alone does not establish strict file-access confinement. For future file-scoped requests, explicitly prohibit repository-wide glob/search/list operations and use only named permitted file paths. Independently inspect the local working-tree diff/status before treating file-scope compliance as verified.

### Test observations

The recorded run used Python 3.14.7. Representative successful outputs included `4 → 2.0`, `2.25 → 1.5`, `0 → 0.0`, and `1e308 → 1e+154`. Negative, non-numeric, empty, non-finite, overflow, and EOF inputs were reported as errors; the execution report states invalid cases returned exit code 1.

This records the observed run; it does not replace review of the current local files or working-tree status after execution.

## 16. Recent Recorded Runs — 18 December 2026

These entries record the observed Runner and Publisher outcomes. A `completed` Runner state and a verified GitHub comment do not, by themselves, prove that every requested test or acceptance criterion passed.

### Issue #38 — Python Square Root Calculator

- Runner completed with exit code 0 and created `sqrt.py`.
- The requested runtime checks for positive values, zero, a fractional value, a negative value, and non-numeric input were not executed: the non-interactive permission gate rejected the shell request.
- The execution report described a manual logic trace; this is not a substitute for running those tests.
- The result was separately approved for publication. Publisher reported **Published and verified**.
- Published result: [Issue #38 execution comment](https://github.com/ehsramezani-creator/opencode-actions-lab/issues/38#issuecomment-7823188518).

### Issue #7 — Restricted OpenCode Workspace Access

- Runner completed with exit code 0, without timeout. Attempt ID: `12a3dafc-c4c1-49ba-8499-343fa8002879`.
- Created `local-agent/workspace-access-probe.md` with the exact requested content. The execution summary reported no other files modified.
- The allowlisted command `Write-Output "Restricted shell access verified."` was rejected by the non-interactive permission gate. It was not retried; therefore, the shell-access probe did **not** pass.
- The result was separately approved for publication. Publisher reported **Published and verified**.
- Published result: [Issue #7 execution comment](https://github.com/ehsramezani-creator/opencode-actions-lab/issues/7#issuecomment-7823260741).

**Interpretation:** Issue #7 confirms file creation within the reported workspace scope, but does not confirm successful shell execution. Issue #38 confirms creation of the calculator file, but its listed runtime cases remain unverified. Do not mark either test set as passed until the required commands are actually executed and their outputs reviewed.
