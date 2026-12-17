# First-Run Repository Preflight

Use this checklist once after obtaining a fresh clone of the `mini` branch. It verifies that the repository and local tools are ready for a later, separately approved workflow. It does not execute OpenCode or create GitHub requests.

Follow the steps in order. If a required check fails, stop at that step, resolve the issue, and repeat only that check.

## Step 1 — Obtain and Identify the Clone

Open PowerShell 7 and clone the `mini` branch into a new, empty destination:

```powershell
$Repo = Join-Path (Join-Path $HOME "Documents\GitHub") "opencode-actions-lab"
git clone --single-branch --branch mini https://github.com/ehsramezani-creator/opencode-actions-lab.git $Repo
Set-Location $Repo

git branch --show-current
git status --short --branch
git remote get-url origin
git log -1 --oneline
```

**Pass when:** the current branch is `mini`, the origin identifies `ehsramezani-creator/opencode-actions-lab`, and the fresh working tree is clean.

If the destination already exists, do not delete or overwrite it blindly. Inspect it and choose a separate empty destination if needed.

## Step 2 — Verify PowerShell, Git, GitHub CLI, and Repository Access

From the repository directory, run:

```powershell
$PSVersionTable.PSVersion
git --version
gh --version
gh auth status
gh repo view ehsramezani-creator/opencode-actions-lab --json nameWithOwner,defaultBranchRef,url
```

**Pass when:** all commands succeed, PowerShell is version 7 or later, Git and GitHub CLI are usable, GitHub CLI is authenticated, and the repository query succeeds.

If authentication is missing or expired, complete `gh auth login` interactively and repeat this step. Never paste credentials into Issues, documents, or shared terminal output.

## Step 3 — Verify the Exact OpenCode CLI Installation

The Runner expects this fixed executable path; it does not select an arbitrary executable from `PATH`:

```powershell
$OpenCodeCli = Join-Path $env:APPDATA "ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe"
Test-Path -LiteralPath $OpenCodeCli -PathType Leaf
& $OpenCodeCli --version
Get-Command opencode -ErrorAction SilentlyContinue | Select-Object Name, Source
```

**Pass when:** `Test-Path` returns `True` and the executable runs successfully. The `Get-Command` output is informational only; it does not change the fixed path used by Runner.

If the expected executable is missing or cannot run, stop. Do not silently substitute another path or version.

## Step 4 — Verify the Configured Model and CLI Interface

The model identifier currently configured by this branch is:

```text
opencode/deepseek-v4.1-flash-free
```

Run:

```powershell
& $OpenCodeCli models | Select-String -SimpleMatch "opencode/deepseek-v4.1-flash-free"
& $OpenCodeCli run --help
```

**Pass when:** the exact model identifier appears and the help output confirms the CLI options used by this branch: `run`, `--standalone`, `--agent`, `--model`, and `--title`.

A listed model is not proof of provider access, successful execution, zero cost, available quota, or acceptable data terms. Confirm those current service conditions before any actual run. See [Practical Operating Guide](doc/PRACTICAL-GUIDE.md) for operational requirements. Do not substitute another model.

## Step 5 — Verify Required Files and PowerShell Syntax

From the repository root, run:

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
    "doc\TOOL-OVERVIEW.md"
)
$Missing = $RequiredFiles | Where-Object { !(Test-Path -LiteralPath $_ -PathType Leaf) }
if ($Missing) {
    $Missing
    throw "Required repository files are missing."
}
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

**Pass when:** no required file is missing and every `local-agent\*.ps1` file passes the PowerShell parser. This is a static syntax check; it does not execute scripts or test a live model request.

## Step 6 — Review Local Machine Configuration and Effective Permissions

This is a required preflight step. A fresh clone does not reproduce machine-specific OpenCode settings or permission rules. Inspect the configuration sources that can affect this OpenCode installation, including user/global, project, agent-specific, and managed settings where applicable. Review the effective configuration rather than assuming that one file contains every active rule.

Confirm these behavioral restrictions for the Local Agent workflow:

- File access and edits remain limited to the intended repository workspace; access to external directories is denied or requires explicit approval.
- Reading and editing within the workspace are permitted only as intended by the project workflow. Sensitive environment files (including .env variants) remain denied.
- Shell/command execution requires approval by default. Only narrowly scoped, non-mutating inspection commands may be pre-approved.
- Git write operations (including commit, push, and merge) are denied; OpenCode must not publish to GitHub.
- Subagents, web access, skills, plugins, and MCP tools are denied unless a specific capability is explicitly required and separately reviewed for this workflow.
- No broad allow rule, saved approval, agent override, or managed setting silently weakens these restrictions.

Use the permission terminology and configuration behavior supported by the installed OpenCode version; this checklist specifies the required behavior, not a version-specific JSON syntax. If the effective rules cannot be identified or any restriction cannot be confirmed, record **NO-GO**. A connected MCP server or an existing executable only proves that the integration is available; it does not prove that its use is permitted or appropriately restricted.

Do not copy credentials, local configuration, state, or logs into the repository. For the security model and component responsibilities, see [Technical Overview](doc/TOOL-OVERVIEW.md).

## Step 7 — Record the Preflight Decision

Mark this preflight **GO** only if every required step above passes:

- [ ] Fresh clone is on `mini`, has the correct origin, and is clean.
- [ ] PowerShell 7+, Git, GitHub CLI, authentication, and repository access pass.
- [ ] The exact configured OpenCode executable exists and runs.
- [ ] The exact configured model is listed and the required CLI options are available.
- [ ] Current provider access, pricing, quota, and data terms have been checked.
- [ ] Required repository files are present and all Local Agent PowerShell files parse.
- [ ] Effective local OpenCode configuration and permissions have been reviewed against every required restriction in Step 6.

If any required item fails or cannot be verified, record **NO-GO** and do not start Runner. Passing this checklist is only an initial environment check; it is not a model execution test or authorization to execute a request.

For the controlled operating procedure, continue to [Practical Operating Guide](doc/PRACTICAL-GUIDE.md). For architecture and security details, see [Technical Overview](doc/TOOL-OVERVIEW.md).
