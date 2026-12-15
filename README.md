# OpenCode Actions Lab

An isolated Windows Local Agent experiment connecting ChatGPT, GitHub Issues, a supervised local OpenCode run, and a separately approved GitHub result publication.

This is **not** a GitHub Actions bridge to the Windows machine. The agent and OpenCode execute locally on Windows. GitHub Actions is used only for the separate manual CLI-install check.

## Repository baseline

The working source baseline for the current Local Agent implementation and its documentation is the GitHub branch:

`publish/remaining-local-agent`

Repository: `ehsramezani-creator/opencode-actions-lab`

The eight implementation/integration files listed below were compared byte-for-byte by Git object hash between the local working copy and this branch and all eight matched at commit:

`67369acbcfa55e22ba32f8ef096ee1415b583f0e`

This verification applies to those eight files only. It does not claim that every local file, backup, log, untracked artifact, or documentation working-tree change is synchronized. The same eight paths were absent from the inspected `main` branch at the time of the check. Do not use `main` as evidence that these Local Agent files are present. Do not reset, clean, or blindly merge the user's local working copy.

Verified matching files:
- `local-agent/Invoke-ApprovedRequest.ps1`
- `local-agent/Request-State.ps1`
- `local-agent/Recover-InterruptedRequest.ps1`
- `local-agent/Watch-Requests.ps1`
- `local-agent/Publish-ExecutionResult.ps1`
- `vscode-extension/package.json`
- `vscode-extension/extension.js`
- `.vscode/tasks.json`

For operating instructions, read [LOCAL-AGENT-USER-GUIDE.md](LOCAL-AGENT-USER-GUIDE.md). Security and approval boundaries are in [LOCAL-AGENT-POLICY.md](LOCAL-AGENT-POLICY.md). Verified evidence and remaining work are tracked in [LOCAL-AGENT-IMPLEMENTATION-STATUS.md](LOCAL-AGENT-IMPLEMENTATION-STATUS.md).

## Architecture

`ChatGPT → GitHub Issue → Windows Local Agent → OpenCode → local result artifact/state → separately approved Publisher → GitHub Issue comment → ChatGPT read-back`

The GitHub issue is a request transport, not an execution environment. Issue text is untrusted input. The Local Agent must review the request and require an exact interactive `SEND` before submitting it to OpenCode. The Publisher separately requires exact interactive `PUBLISH`.

## Safety rules

- Keep this lab separate from production repositories.
- Do not use paid models or automatic paid fallback.
- Select an exact model ID only after checking current availability, price, limits, and data-retention terms. Historical free availability is not a guarantee of current free availability.
- The queue monitor is read-only: it displays issues labelled `opencode:ready`; it does not execute them or call OpenCode.
- `SEND` approves only the reviewed OpenCode task. It does not approve publication, unrelated file changes, or Git operations.
- `PUBLISH` approves one reviewed result comment only. It does not approve commit/push.
- Commit and push require their own explicit approval.
- If a comment was created but read-back verification fails, preserve it. Never retry or post a duplicate automatically.

## Four-stage acceptance

The four agreed acceptance stages were completed and confirmed:

| Stage | Acceptance scope | Status |
|---|---|---|
| 1 | Runner success, failure, and timeout outcomes | PASS |
| 2 | Workspace access and supervised real OpenCode execution with exact `SEND` | PASS |
| 3 | Publish an execution result to GitHub and retrieve/read it in ChatGPT | PASS |
| 4 | Complete supervised end-to-end cycle | PASS |

Do not reopen or rerun these stages merely because later diagnostic or documentation work is being performed. The Publisher UTF-8 correction was a separate hardening follow-up.

## Publisher UTF-8 correction — live verified

A real encoding defect was isolated at the PowerShell/native `gh.exe` process boundary. GitHub stored the Unicode comment correctly; PowerShell decoded the native command output incorrectly when `Console.OutputEncoding` was not UTF-8. The corrected Publisher sets both:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

Verification evidence:
- Isolated Publisher suite: **8/8 PASS**, including Unicode UTF-8 round-trip.
- A real GitHub Unicode diagnostic comment on Issue #11 was independently read by ChatGPT as intact.
- Corrected Publisher source was committed in `e62ca00179e1549f84af56f4d7342b5f67f96691`.
- Issue #12 completed a real local execution and publication. OpenCode exit code was 0; state was `completed`; after exact `PUBLISH`, Publisher reported **Published and verified**. ChatGPT independently fetched the sole comment and confirmed its marker, attempt ID, result, and body.
- Issue #12 comment: `7681488021`; attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`.

Preserve earlier diagnostic/publication comments:
- Issue #8 comment `7679344393`
- Issue #9 comment `7680712268`
- Issue #10 comment `7681111549`
- Issue #11 diagnostic comment `7681396460`
- Issue #12 verified comment `7681488021`

Do not rerun Publisher or repost to Issues #8–#11. Issue #11 was diagnostic-only and has no Local Agent attempt state. Issue #12 is the successful live Publisher verification.

## Local Agent live-output verification — Issues #13–#15

The Windows Local Agent live-output diagnostic was completed through Issue #15.

| Check | Result |
|---|---|
| VS Code Local Agent Monitor live display | PASS |
| OpenCode process output capture and live-file recording | PASS |
| Child PowerShell process execution | PASS — Issue #15 |
| Child stdout marker observed | PASS |
| Child stderr marker observed | PASS |
| Independent child stdout/stderr capture through the prepared-clone Runner | PASS — Stage 5 prepared-clone test captured the child stdout and stderr markers independently without cross-contamination. The earlier Issue #15 combined-capture diagnostic remains historical. |
| Child exit code | Reported as 0; not independently queried from the parent process |

Issue #13 and #14 were incomplete attempts: #13 was blocked by OpenCode permission prompting; #14 was blocked by external-directory permission. Issue #15 used an inline child command and successfully produced both markers. No Publisher action or GitHub result comment was performed for these diagnostics.

The result proves that child-process output reaches the Local Agent's live capture. It does not prove that the child's two streams remain separately identifiable after OpenCode's shell-tool capture. The runner's labels describe the outer OpenCode process streams.

## Current operating environment (last user-confirmed)

- Windows PowerShell 7.7.1.
- OpenCode CLI v2.5.1.
- GitHub CLI v2.96.0.
- Previously selected model: `opencode/deepseek-v4.1-flash-free`; recheck live price and availability before every new model task.

These are historical user-confirmed values, not a guarantee that they remain current.

## GitHub Actions install-check

`.github/workflows/opencode-install-check.yml` is a separate manual-only workflow. It installs/checks its pinned `@opencode/cli@2.2.6`; this is not the version installed on the Windows machine. It makes no model request or inference. A successful workflow run has not yet been confirmed. This is separate from the locally verified Windows workflow.

## Remaining work

- Run the remaining combined integration/acceptance check for the Local Agent runner and VS Code monitor without repeating the completed four-stage acceptance or the already-passed diagnostic checks.
- Stage 5 prepared-clone Runner stdout/stderr separation is accepted; do not repeat it. Remaining work is VS Code task/restart and child-process lifecycle, fresh-clone security/reproducibility, clone-specific Publisher acceptance, and only the necessary supervised integration with separate SEND/PUBLISH approvals.
- Run the manual GitHub Actions install-check only if/when its separate CI confirmation is required.
- Keep this branch as the source baseline for current Local Agent work. Any later promotion/merge to `main` must be a separately reviewed Git operation with explicit approval.
