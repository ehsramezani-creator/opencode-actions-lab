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

### PowerShell Terminal Layout and Initial Preparation

Use exactly two separate **PowerShell 7** windows for the complete local workflow. Give them these fixed names and roles:

- **Terminal 1 — Watcher:** dedicated to running `Watch-Requests.ps1`. Keep it open and do not use it for Runner or Publisher commands.
- **Terminal 2 — Runner / Publisher:** used for repository checks, Runner, reviewing execution output, Publisher, and recovery when needed. OpenCode is launched by Runner; it does not require a third terminal.

At the beginning of each **work session/day** (which may contain many practical requests), open both PowerShell 7 windows. Keep these same two windows available for all requests during that session. In both windows, enter the repository clone. For this setup, the local clone path is:

```powershell
Set-Location "C:\Users\ehsra\Documents\GitHub\opencode-actions-lab"
```

Then, immediately start Watcher in **Terminal 1 — Watcher**:

```powershell
pwsh -NoProfile -File .\local-agent\Watch-Requests.ps1
```

Keep Terminal 1 running and leave it open while processing multiple requests during the work session. Use **Terminal 2 — Runner / Publisher** for all remaining commands. Start Watcher once at the beginning of the work session, not once per Issue. If it stops, restart it before continuing. Do not configure automatic Windows sign-in startup or a Scheduled Task. If the clone is moved, update the path in both terminals to its actual location.

## 2. Work-Session Startup Checks (Once Per Day)

Run these checks in **Terminal 2 — Runner / Publisher** once at the beginning of the work session/day, before the first Issue. Do not repeat them for every request during the same session.

The repository location was already set in Terminal 2 during Stage 1. Do not repeat `Set-Location` here.

```powershell
git branch --show-current
git remote get-url origin
git status --short
```

Confirm that the clone is the intended repository, the branch is `mini`, and the origin is `https://github.com/ehsramezani-creator/opencode-actions-lab.git`. Review and preserve any existing local changes. Record the initial status as the day's baseline.

Also verify the fixed OpenCode CLI and inspect the available OpenCode models once at the beginning of the work session/day:

```powershell
$OpenCodeCli = Join-Path $env:APPDATA "ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe"
& $OpenCodeCli models
```

Confirm that the exact configured model `opencode/deepseek-v4.1-flash-free` is listed. This listing is a local availability/catalog check; it does **not** prove that the account can currently run the model, that quota remains, or that pricing and data-retention terms are unchanged.

Do not repeat the branch, remote, status, CLI-path, or model-listing checks for each Issue during the same work session. Repeat only the relevant check if the computer/account, clone, branch, remote, CLI installation/version, provider configuration, or model configuration changes, or if a related runtime error occurs. Check `git status --short` again when you need to audit changes made during the session, before treating the worktree as unchanged, or before a Git operation.

**Before the first actual model execution of each work session/day:** verify current account/model access, input/output pricing, available quota/rate limits, and data-retention terms. Do not assume a previous day's verification or stored credentials guarantee current access or free service. During the day, recheck quota/access when a rate-limit, quota, billing, or authentication warning occurs, or when provider/account/model conditions change. Do not substitute another model; stop if the required current conditions cannot be verified.

Runner's automatic Security Guard checks remain required for every request at their designated runtime checkpoints; these are not replaced by the once-per-day startup checks.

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
> 5. Instruct me to start **Terminal 1 — Watcher** and wait for my confirmation that it is running.
> 6. Only after I confirm that **Terminal 1 — Watcher** is running, provide the Runner command for **Terminal 2 — Runner / Publisher**, using the actual Issue number returned by GitHub. Do not provide or run the command before the Issue number is known and reported to me. Then guide me through reviewing the Issue and entering `SEND` manually.
> 7. Wait for my separate `PUBLISH` approval before publishing the result to GitHub.
> 8. After publication, retrieve and analyze the result from GitHub.
> 9. Check whether the files and changes match the original request.
> 10. If errors are found, prepare a corrective request.
>
> **Success criterion:** ChatGPT independently retrieves, reads, and reviews the actual result of the OpenCode execution.
>
> Do not perform any step without my manual approval.

This is the standard conversation-starting and workflow-initiation draft. Describe the program’s technical requirements and acceptance criteria precisely in the program description. `SEND` and `PUBLISH` remain separate approvals; neither may be performed automatically.

## 4. Start Watcher (Required Before Runner)

Watcher must have been started in **Stage 1 — Prerequisites and One-Time Setup** for the current work session. It may monitor multiple Issues during that session. Before the first Runner execution, ChatGPT must wait for the user to confirm that **Terminal 1 — Watcher** is running. For later requests in the same session, confirm that the existing Watcher is still running; do not start a second instance.

Keep **Terminal 1 — Watcher** open throughout the request workflow, including execution and publication review. Watcher checks the queue every 15 seconds and may display these notifications:

- `READY FOR SEND`: a new or changed request is ready for user review.
- `READY FOR PUBLISH`: an attempt has ended and its result is ready for publication review.

Watcher only monitors; it neither runs the model nor publishes anything to GitHub. Its console output is intentionally concise: authentication is checked silently (credentials and token scopes are not printed), and each new or changed request shows only its Issue number, title, URL, and review status. The full Issue body is displayed by Runner in Terminal 2, where the user reviews it before entering `SEND`. READY FOR SEND and READY FOR PUBLISH tray notifications remain enabled. A transient GitHub query/network error may still appear as a warning; the Watcher retries on the next polling cycle. If Watcher cannot be started or stops unexpectedly, do not proceed with Runner until it is running again. Press `Ctrl+C` in **Terminal 1 — Watcher** to stop it after the workflow is finished. Automatic startup at Windows sign-in or a Scheduled Task is not part of this project's operating procedure.

## 5. Review the Request and Run Runner with SEND

The repository location was already set in **Terminal 2 — Runner / Publisher** during Stage 1. Do not repeat `Set-Location` here. First, ChatGPT must report the actual Issue number returned by GitHub after creating and verifying the Issue. Only then, in **Terminal 2 — Runner / Publisher**, run the command with that exact number (the example below uses `123`; replace it with the reported Issue number):

```powershell
pwsh -NoProfile -File .\\local-agent\\Invoke-ApprovedRequest.ps1 -IssueNumber 123
```

Runner first executes the Security Preflight. **If the preflight fails, stop immediately:** do not enter `SEND`, do not retry Runner, and do not start OpenCode. Preserve the complete error output and investigate the policy/configuration mismatch before another attempt. Do not weaken or bypass the Security Guard, and do not modify `opencode.jsonc` merely to make the count check pass; any policy change must be reviewed and explicitly authorized first.

Only after the Security Preflight passes does Runner display:

- Repository and Issue number
- Request fingerprint
- Issue title and URL
- Full Issue body, marked as untrusted input

Read everything carefully. In particular, verify the Issue number, repository, objective, change scope, and prohibited actions.

If the request is wrong or ambiguous, do not enter the approval phrase. To start execution, type this exact text:

```text
SEND
```

Any other input cancels execution. After approval, Runner retrieves the Issue from GitHub again. If its title, body, state, or label has changed, approval is rejected.

**SEND authorizes execution of that reviewed request only. It does not authorize result publication or commit/push/merge.**

## 6. Monitor OpenCode and Inspect Output Files

During execution:

- Standard output and standard error are displayed in **Terminal 2 — Runner / Publisher** with the labels `STDOUT` and `STDERR`.
- The Live Output file is written incrementally.
- State records the Issue number, attempt ID, PID, and live-output path.
- Runner waits for at most 900 seconds and then attempts to clean up the OpenCode process and its child processes.

Default data paths:

```text
State:
%USERPROFILE%\\opencode-actions-lab-state\\requests.json

Audit:
%USERPROFILE%\\opencode-actions-lab-logs\\audit.jsonl

Live output:
%USERPROFILE%\\opencode-actions-lab-logs\\issue-<ISSUE>-<ATTEMPT>.live.txt

Final result:
%USERPROFILE%\\opencode-actions-lab-logs\\issue-<ISSUE>-<ATTEMPT>.txt
```

The exact result-file path is displayed by Runner. Use that path; do not guess the attempt identifier.

When execution ends, the state should be `completed` or `failed`. `completed` means the process exited with code zero; it does not by itself guarantee that the content is correct. Inspect the result file:

```powershell
Get-Content "<EXACT_RESULT_FILE_PATH>" -Raw
```

Check that:

1. The Issue number and Attempt ID are correct.
2. The exit code is zero, if success was expected.
3. The output matches the request objective.
4. Any errors in Standard Error have been reviewed.
5. No out-of-scope changes or prohibited operations occurred.

If the result file is incomplete, inconsistent, or missing, do not publish it. If execution failed, investigate the cause first. Publisher can also summarize a failed attempt, but publishing a failure still requires separate approval.

## 7. Review and Publish the Result with PUBLISH

Only after reviewing the result file, run Publisher for the same Issue number in **Terminal 2 — Runner / Publisher**:

```powershell
pwsh -NoProfile -File .\\local-agent\\Publish-ExecutionResult.ps1 -IssueNumber 123
```

Publisher checks the request, fingerprint, attempt, and result file, then displays a redacted summary. Read the proposed text in full and ensure that it contains no confidential information or out-of-scope content.

To publish, type this exact text:

```text
PUBLISH
```

Any other input cancels publication. After approval, Publisher rechecks the Issue, creates one comment, and reads that comment back from GitHub to verify its content. The expected success message is:

```text
Published and verified: <GitHub comment URL>
```

If that attempt has already been published, Publisher should report `Already published` rather than creating a duplicate comment.

**PUBLISH authorizes one result comment on the same Issue only; it does not authorize commit, push, merge, or publication of project files.**

## 8. Independently Retrieve the Result in ChatGPT

After receiving `Published and verified`, provide the Issue number or URL to ChatGPT and ask it to retrieve the Issue comments from GitHub.

Check that:

- Exactly one result comment exists for the intended attempt.
- The comment marker, Issue number, and Attempt ID are correct.
- The status and result summary match the local result file and Publisher output.
- The comment ID and URL match Publisher's success message.

Publisher's read-back verification and ChatGPT's independent retrieval are two separate checks.

## 9. If the Request Changes

If the Issue title or body changes after it has been recorded in State, its SHA-256 fingerprint changes and its state becomes `changed-needs-review`. In that case:

1. Read the new Issue text in GitHub.
2. Confirm that the change was intentional and is approved by you.
3. Run Runner again so it displays the updated request.
4. Only after reviewing it fully, enter `SEND` for that new version.

Approval for the previous version is not valid for the changed request. While an attempt is active, Watcher does not interfere with it; it defers review of the change until the attempt ends.

## 10. Recover an Interrupted Execution

If **Terminal 2 — Runner / Publisher** was closed or execution was interrupted and State remains `running`, first investigate the process status. Run the recovery command in Terminal 2 after reopening it and entering the repository clone. To record recovery:

```powershell
Set-Location "$HOME\\opencode-actions-lab"
pwsh -NoProfile -File .\\local-agent\\Recover-InterruptedRequest.ps1 -IssueNumber 123
```

If the main process is still active, the recovery script rejects the operation. It also stops if process identity cannot be verified. Only after confirming that the main process is no longer active will it request this exact text:

```text
RECOVER
```

After recovery, the state becomes `interrupted-needs-review`. This script neither reruns the model nor writes anything to GitHub. It does not terminate an active process.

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

The workflow below:

```text
.github/workflows/opencode-install-check.yml
```

is only a manually triggered check that installs and verifies a specified OpenCode CLI version on a Linux GitHub Actions runner. This workflow:

- Does not connect to the Windows computer.
- Does not run the Local Agent.
- Does not forward an Issue to local OpenCode.
- Does not publish the result of a local execution.

The actual workflow described in this guide is performed by manually running the PowerShell scripts on the Windows computer.

## 14. Work-Session Startup and Per-Request Checklists

### Once at the beginning of each work session/day

- [ ] The intended clone, `mini` branch, origin URL, and initial local changes have been checked.
- [ ] The fixed OpenCode CLI path and exact model listing have been checked.
- [ ] Current exact-model/account access, pricing, available quota/rate limits, and data-retention terms have been checked before the first model execution.

### For each Issue/request

- [ ] Watcher is running (reuse the same instance during the work session).
- [ ] Runner's automatic runtime security checks passed.
- [ ] The Issue is open and has the `opencode:ready` label.
- [ ] The Issue text, scope, and stop conditions are precise and contain no secrets.
- [ ] Runner displayed the Issue details and the user explicitly entered `SEND`.
- [ ] OpenCode execution ended and the result file was reviewed.
- [ ] The Publisher summary was reviewed and the user separately entered `PUBLISH`.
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
