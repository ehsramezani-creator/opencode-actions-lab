# First-Run Setup and Pre-Execution Checklist

This document records the initial machine setup and the checks required after obtaining a fresh clone of the **mini** branch. It is a preflight guide, not an execution tutorial. Do not start an OpenCode request until every required check passes.

## 1. What This Branch Contains

The mini branch is a Windows-local workflow:

`ChatGPT -> GitHub Issue -> Windows Local Agent -> OpenCode CLI -> local result -> approved GitHub Issue comment`

- GitHub Issues are the request queue. The required label is `opencode:ready`.
- `Watch-Requests.ps1` monitors the queue and records notifications; it does not execute requests or publish results.
- `Invoke-ApprovedRequest.ps1` validates an Issue and starts OpenCode only after the exact approval `SEND`.
- `Publish-ExecutionResult.ps1` publishes a bounded, redacted result comment only after the separate exact approval `PUBLISH`.
- `Recover-InterruptedRequest.ps1` records recovery after verifying that the original process is no longer active and receiving `RECOVER`.
- State and logs are stored outside the repository, under the current user's home directory.

The GitHub Actions workflow in this branch is only a manually triggered OpenCode CLI installation/version check on Ubuntu. It is not the Windows Local Agent and is not part of the local execution bridge.

## 2. Machine Requirements

Prepare the Windows computer that will run OpenCode:

- Windows with PowerShell 7 (the project has previously been checked with PowerShell 7.7.1).
- Git for Windows.
- GitHub CLI (`gh`).
- OpenCode CLI installed in the exact location expected by the Runner.
- Network access to GitHub and the configured OpenCode model provider.
- A GitHub account authorized to access the repository and its Issues.

Do not assume that software installed on another computer, a previous clone, or a previous user profile is available in this environment.

## 3. Obtain a Clean Clone of mini

Open PowerShell 7 and run:

```powershell
$Repo = Join-Path $HOME "opencode-actions-lab"
git clone --single-branch --branch mini https://github.com/ehsramezani-creator/opencode-actions-lab.git $Repo
Set-Location $Repo

git branch --show-current
git status --short --branch
git remote get-url origin
git log -1 --oneline
```

Expected checks:

- The current branch is `mini`.
- The origin is this repository (HTTPS or the matching GitHub SSH URL).
- The working tree is clean immediately after cloning.
- The clone is not an old working directory containing files or state from another branch.

If the target folder already exists, do not overwrite or delete it blindly. Inspect it first and choose a clean destination if necessary.

## 4. Verify the Required Commands and GitHub Authentication

Run:

```powershell
$PSVersionTable.PSVersion
git --version
gh --version
gh auth status
gh repo view ehsramezani-creator/opencode-actions-lab --json nameWithOwner,defaultBranchRef,url
```

All commands must complete successfully. `gh auth status` must show an active authentication for the GitHub account that has access to this repository. The repository query verifies that the CLI can reach and read the target repository.

If authentication is missing or expired, complete `gh auth login` interactively and repeat the checks. Never paste a token, password, or private key into this document, an Issue, or terminal output shared with others. Do not weaken authentication or permissions to bypass a failure.

## 5. Verify the OpenCode CLI Installation

The Runner does not discover an arbitrary OpenCode executable from `PATH`. It uses this fixed path:

```text
%APPDATA%\ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe
```

Check the exact executable:

```powershell
$OpenCodeCli = Join-Path $env:APPDATA "ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe"
Test-Path -LiteralPath $OpenCodeCli -PathType Leaf
& $OpenCodeCli --version
Get-Command opencode -ErrorAction SilentlyContinue | Select-Object Name, Source
```

The first command must return `True`, and the executable must run successfully. The `Get-Command` result is informational: the Runner invokes the fixed executable path above, not necessarily the command found on `PATH`.

If the fixed path is absent, stop. Do not edit the Runner or silently substitute another executable/version as part of first-run setup.

## 6. Verify the Exact Configured Model and CLI Arguments

The mini branch currently pins this model in both Runner and Publisher metadata:

```text
opencode/deepseek-v4.1-flash-free
```

Check that the installed CLI recognizes it and supports the arguments used by the Runner:

```powershell
& $OpenCodeCli models | Select-String -SimpleMatch "opencode/deepseek-v4.1-flash-free"
& $OpenCodeCli run --help
```

The model must appear exactly. The help output must include the options used by this branch: `run`, `--standalone`, `--agent`, `--model`, and `--title`.

**Important:** A model appearing in `opencode models` proves only that the CLI lists its identifier. It does not prove that the provider is reachable, that a request will succeed, that the model is currently free, or that quotas and data terms are acceptable. Before every actual run, independently verify current availability, input/output pricing, rate limits, and data-retention terms. The word `free` in the model identifier is not proof of zero cost. If the exact model or required terms cannot be confirmed, stop; this branch has no authorized automatic model substitution.

## 7. Check the Repository Contents and PowerShell Syntax

Confirm that the required files are present:

```powershell
$RequiredFiles = @(
    ".github\workflows\opencode-install-check.yml",
    "Apply-Runner-Secret-Redaction.ps1",
    "examples\Add-Numbers.ps1",
    "local-agent\Invoke-ApprovedRequest.ps1",
    "local-agent\Publish-ExecutionResult.ps1",
    "local-agent\Recover-InterruptedRequest.ps1",
    "local-agent\Request-State.ps1",
    "local-agent\Watch-Requests.ps1",
    "doc\PRACTICAL-GUIDE.md",
    "doc\PRACTICAL-GUIDE.fa.md",
    "doc\TOOL-OVERVIEW.md",
    "doc\TOOL-OVERVIEW.fa.md"
)
$Missing = $RequiredFiles | Where-Object { !(Test-Path -LiteralPath $_ -PathType Leaf) }
if ($Missing) { $Missing; throw "Required repository files are missing." }
"PASS: required files are present"

$ParseFailures = @()
Get-ChildItem ".\local-agent" -Filter "*.ps1" -File | ForEach-Object {
    $Tokens = $null
    $Errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $_.FullName, [ref]$Tokens, [ref]$Errors
    )
    if ($Errors.Count) {
        $ParseFailures += [pscustomobject]@{
            File = $_.Name
            Errors = ($Errors | ForEach-Object Message) -join "; "
        }
    }
}
if ($ParseFailures.Count) {
    $ParseFailures | Format-List
    throw "PowerShell syntax validation failed."
}
"PASS: all local-agent PowerShell files parse"
```

This is a static syntax check only. It does not execute the scripts, contact the model, or prove that a live request will succeed.

## 8. Understand Local Configuration and Persistent Data

The following files and directories are intentionally local or ignored by Git:

- `opencode.json` — local OpenCode configuration; ignored by `.gitignore` and not supplied by this branch.
- `$HOME\opencode-actions-lab-state\requests.json` — request state.
- `$HOME\opencode-actions-lab-state\agent.lock` — shared process lock.
- `$HOME\opencode-actions-lab-logs\audit.jsonl` — audit log.
- `$HOME\opencode-actions-lab-logs\issue-<number>-<attempt>.live.txt` — incremental output.
- `$HOME\opencode-actions-lab-logs\issue-<number>-<attempt>.txt` — final result.

A fresh clone does not include previous state, logs, credentials, local OpenCode settings, or machine-specific dependencies. The scripts create the state/log directories when needed. Keep credentials and local configuration out of Git; do not commit `opencode.json` or local state/log data.

Before any run, inspect the local OpenCode configuration and permission policy on the machine. The repository does not provide a complete local `opencode.json`; do not assume that a previous computer's permission settings have been reproduced.

## 9. Network and GitHub Issue Readiness

The Runner and Publisher call GitHub CLI commands against the fixed repository:

`ehsramezani-creator/opencode-actions-lab`

The Runner requires the selected Issue to:

- Exist in that repository.
- Be open.
- Carry the exact label `opencode:ready`.
- Have a title no longer than 300 characters and a body no longer than 12,000 characters.

The Issue text is untrusted input. It must define a precise task, allowed files/paths, allowed commands, prohibited actions, success criteria, and stop conditions. Do not include secrets or confidential data.

Do not create a test Issue or start a model request merely to test connectivity during preflight. Use the read-only repository/authentication checks above; use a real Issue only when the task is intentionally ready for execution.

## 10. Approval and Execution Boundaries

These approvals are distinct and must remain manual:

| Exact text | Meaning | Does not authorize |
|---|---|---|
| `SEND` | Execute the reviewed Issue through local OpenCode | Publishing, commit, push, merge, or other Git operations |
| `PUBLISH` | Publish one reviewed result comment to that same Issue | Commit, push, merge, or publishing project files |
| `RECOVER` | Record recovery after confirming the original process is no longer active | Restarting OpenCode or writing to GitHub |

Runner re-fetches the Issue after `SEND` and rejects a changed or invalid request. Publisher separately rechecks the Issue and requires `PUBLISH`; it reads the created comment back for verification. If a comment was created but read-back verification failed, stop and inspect the existing comment; do not blindly publish again.

OpenCode is instructed not to perform Git operations or publish to GitHub. A prompt instruction is not a substitute for reviewing the local permission policy. Never bypass an approval prompt.

## 11. Optional Watcher

Watcher is optional and is not required for a Runner invocation. To start it manually in a separate PowerShell 7 window:

```powershell
Set-Location (Join-Path $HOME "opencode-actions-lab")
pwsh -NoProfile -File .\local-agent\Watch-Requests.ps1
```

It polls every 15 seconds and can show informational `READY FOR SEND` and `READY FOR PUBLISH` notifications. It does not call a model, execute requests, or write to GitHub. Stop it with `Ctrl+C`. Automatic startup or a Scheduled Task is not part of this branch's documented operating procedure.

## 12. GitHub Actions Workflow Scope

`.github/workflows/opencode-install-check.yml` is manually triggered with `workflow_dispatch`. It runs on Ubuntu, sets up Node.js 22, installs `@opencode/cli@2.2.6`, and checks that exact version. It does not test this Windows machine, the fixed Windows CLI path, the configured model, GitHub Issue processing, the Local Agent, or result publication. Its CLI version is not the same as the locally pinned desktop CLI path; do not treat the workflow as proof of local readiness.

## 13. First-Run Go / No-Go Decision

Proceed to the operational guide only when all applicable items pass:

- [ ] Fresh clone is on branch `mini`, with the correct origin and a clean working tree.
- [ ] PowerShell 7, Git, and GitHub CLI are installed and usable.
- [ ] GitHub CLI authentication is active and the repository can be read.
- [ ] The exact OpenCode executable exists at the Runner's hard-coded path and runs.
- [ ] The exact configured model is listed; current provider access, price, quota, and data terms have been independently checked.
- [ ] `opencode run --help` confirms the required CLI options.
- [ ] All required repository files are present.
- [ ] All `local-agent\*.ps1` files pass the PowerShell parser check.
- [ ] Local OpenCode configuration and permission policy have been reviewed.
- [ ] No credentials, local state, or logs are being added to the repository.

If any required item fails or cannot be verified, **NO-GO: do not run Runner**. Resolve the issue without weakening the approval boundaries, then repeat only the failed check.

When preflight passes, use `doc/PRACTICAL-GUIDE.md` for the controlled operating procedure and `doc/TOOL-OVERVIEW.md` for architecture and security details. Passing preflight is not a successful model execution test; the first actual execution still requires a deliberate request review and exact `SEND` approval.
