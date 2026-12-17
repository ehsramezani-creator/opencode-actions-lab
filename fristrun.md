# First-Run Repository Preflight

Use this checklist once after obtaining a fresh clone of the `mini` branch. It verifies that the repository and local tools are ready for a later, separately approved workflow. It does not execute OpenCode or create GitHub requests.

Follow the steps in order. If a required check fails, stop at that step, resolve the issue, and repeat only that check.

### One-Time Setup vs. Checks on Later Runs

This document is the initial setup procedure for a fresh clone on a computer. Complete the setup once. Do not repeat installation, authentication, or configuration steps when they have already passed; repeat them only if the computer, account, repository clone, or relevant configuration changes, or if a check later fails.

Some checks are intentionally repeated for safety:

- Before every actual model run, verify the exact CLI/model and the current provider availability, pricing, quota, and data terms. These service conditions can change; a first-run result is not a permanent guarantee.
- Runner automatically invokes the security guard before request review, again after the exact `SEND` approval and request revalidation, and immediately before starting OpenCode. These are runtime enforcement checks, not repeated setup tasks. Do not bypass them.
- The guard checks for newly persisted project-level approvals each time. If one appears, stop and review that specific record using the procedure in Step 6; do not silently remove it.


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
    "opencode.jsonc",
    "config\opencode-security.json",
    "local-agent\Test-OpenCodeSecurity.ps1",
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
$PowerShellFiles = @(
    Get-Item ".\Apply-Runner-Secret-Redaction.ps1"
) + @(
    Get-ChildItem ".\local-agent" -Filter "*.ps1" -File
)
foreach ($File in $PowerShellFiles) {
    $Tokens = $null
    $Errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $File.FullName, [ref]$Tokens, [ref]$Errors
    )
    if ($Errors.Count) {
        $ParseFailures += [pscustomobject]@{
            File = $File.FullName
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

## Step 6 — Verify the Effective OpenCode Security Policy

A fresh clone does not reproduce machine-specific OpenCode settings. This branch now includes a native, versioned opencode.jsonc and a fail-closed Runner guard. Do not infer safety from the project file alone.

Run the guard from the repository root:

    $OpenCodeCli = Join-Path $env:APPDATA "ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe"
    & .\local-agent\Test-OpenCodeSecurity.ps1 -RepoPath (Get-Location).Path -OpenCodeCli $OpenCodeCli

Pass only when the command completes and prints:

    SECURITY_PREFLIGHT=PASS

The guard checks all of the following without making a model request or GitHub issue/comment write:

- Exact OpenCode CLI version 2.5.1.
- No OPENCODE_CONFIG, OPENCODE_CONFIG_DIR, OPENCODE_CONFIG_CONTENT, or XDG_CONFIG_HOME environment override.
- No active Windows managed registry configuration or higher-priority system configuration.
- No unreviewed parent/project OpenCode configuration, instruction files, or global Agent/plugin/skill/command files.
- Exact versioned native rules and matching security manifest.
- The global config directory reported by opencode --standalone debug paths.
- Effective build Agent permissions from opencode --standalone debug agents, plus the loaded project configuration and absence of higher-priority policy, permission, Agent, plugin, skill, command, or instruction overrides from opencode --standalone debug config.
- No persisted project-scoped saved permission approvals, checked read-only through `opencode --standalone api permission.saved.list`. This API check briefly starts a private standalone server and the CLI closes it when the request finishes; no model is invoked.

The effective policy permits workspace file reading/editing and code search, denies external-directory access and sensitive .env files (except read-only .env.example), asks before shell commands, and denies Git/GitHub CLI commands, common direct network commands, subagents, web tools, browser, Code Mode, MCP, plugins, and skills. If a shell prompt is needed, approve only that invocation with Allow once; never select Allow always.

If the guard reports saved project approvals, inspect them before deciding what to do. Do not delete them automatically or remove all records as a batch. From the repository root, list the records read-only:

```powershell
$RepoPath = (Get-Location).Path
$SavedOutput = & $OpenCodeCli --standalone api `
    --param "location[directory]=$RepoPath" `
    permission.saved.list 2>&1
if ($LASTEXITCODE -ne 0) { throw "Could not inspect saved OpenCode permissions." }
$SavedResponse = ($SavedOutput | Out-String) | ConvertFrom-Json
$SavedResponse.data | Format-Table id, action, resource, time -AutoSize
```

Review each record's action and resource. A broad saved shell approval (for example, a resource such as `pwsh *`) defeats the intended per-invocation approval boundary. If a record is not clearly understood, stop and investigate; do not remove it merely to make the guard pass.

Only after you have identified a specific unwanted record and explicitly decided to remove that exact record, run the following targeted procedure. Replace the ID with the exact ID from the reviewed output:

```powershell
$ApprovalId = "PASTE-EXACT-REVIEWED-ID-HERE"
$Selected = @($SavedResponse.data | Where-Object { $_.id -ceq $ApprovalId })
if ($Selected.Count -ne 1) { throw "The selected approval ID was not found uniquely." }

$Selected | Format-List id, action, resource, time
$Confirmation = Read-Host "Type REMOVE to delete only this exact saved approval"
if ($Confirmation -cne "REMOVE") { throw "Removal cancelled." }

& $OpenCodeCli --standalone api --param "id=$ApprovalId" permission.saved.remove
if ($LASTEXITCODE -ne 0) { throw "Could not remove the selected saved approval." }

$VerifyOutput = & $OpenCodeCli --standalone api `
    --param "location[directory]=$RepoPath" `
    permission.saved.list 2>&1
if ($LASTEXITCODE -ne 0) { throw "Could not verify saved approvals after removal." }
$VerifyResponse = ($VerifyOutput | Out-String) | ConvertFrom-Json
if (@($VerifyResponse.data | Where-Object { $_.id -ceq $ApprovalId }).Count -ne 0) {
    throw "The selected saved approval still exists."
}
"SAVED_APPROVAL_REMOVAL=VERIFIED"
```

Then rerun the security guard. It must print `SECURITY_PREFLIGHT=PASS`. If other saved approvals remain, review them individually; do not bulk-delete them or weaken the project policy.

The initial setup above is not a recurring manual setup task. Once the clone and local environment pass this checklist, do not repeat installation, authentication, or cleanup steps unless the relevant tool, account, machine configuration, or clone changes. The Runner still performs its own fail-closed security checks automatically before approval and immediately before model execution; those runtime checks are intentional and must not be disabled.

If the guard fails, record NO-GO. Do not bypass the check, remove a deny rule, or substitute another configuration source. A configured global MCP server may still appear in the local configuration; the project policy must block its use. Existing saved approvals are not deleted; if any are found, the guard stops and requires manual review.

Security limitation: this is OpenCode policy enforcement, not an operating-system sandbox. Shell runs with the Windows user's authority and command scanning is best-effort. Shell-bypass resistance remains NOT VERIFIED. The guard is a configuration/preflight check, not a model execution test.

This step does not authorize SEND, start Runner, or execute a model.

### Handling Persistent Project-Level Saved Approvals

The guard checks saved OpenCode permissions for this project. This is intentional: an old `Allow always` decision can survive a configuration change and weaken the reviewed policy.

Inspect saved approvals read-only:

```powershell
$SavedPermissions = & $OpenCodeCli --standalone api `
    --param "location[directory]=$((Get-Location).Path)" `
    permission.saved.list 2>&1

$SavedPermissions
```

Review every returned record, including its `id`, `action`, `resource`, and project association. Do not assume that every record is safe or obsolete. Do not remove approvals automatically or in bulk.

If a record is not acceptable for this project, decide explicitly whether it should be removed. Only after that decision, remove the specific reviewed ID:

```powershell
$ApprovalId = "PASTE_THE_REVIEWED_ID_HERE"

& $OpenCodeCli --standalone api --param "id=$ApprovalId" permission.saved.remove
if ($LASTEXITCODE -ne 0) {
    throw "Could not remove the specified saved approval."
}

$Remaining = & $OpenCodeCli --standalone api `
    --param "location[directory]=$((Get-Location).Path)" `
    permission.saved.list 2>&1

$Result = ($Remaining | Out-String | ConvertFrom-Json)
if (@($Result.data | Where-Object { $_.id -eq $ApprovalId }).Count -ne 0) {
    throw "The saved approval still exists."
}
"Saved approval removal verified."
```

Replace the placeholder only with the ID you reviewed and decided to remove. If you do not authorize removal, stop and keep the preflight at NO-GO. Never remove a record merely to make the guard pass. After reviewing/removing the specific record, rerun Step 6. A clean result is an empty `data` array and then `SECURITY_PREFLIGHT=PASS`.

## Step 7 — Record the Preflight Decision

Mark this preflight **GO** only if every required step above passes:

- [ ] Fresh clone is on `mini`, has the correct origin, and is clean.
- [ ] PowerShell 7+, Git, GitHub CLI, authentication, and repository access pass.
- [ ] The exact configured OpenCode executable exists and runs.
- [ ] The exact configured model is listed and the required CLI options are available.
- [ ] Current provider access, pricing, quota, and data terms have been checked.
- [ ] Required repository files are present and all Local Agent PowerShell files parse.
- [ ] Versioned opencode.jsonc, the security manifest, and the Runner guard are present and parse successfully.
- [ ] The no-model security guard prints SECURITY_PREFLIGHT=PASS for the effective OpenCode 2.5.1 configuration.

If any required item fails or cannot be verified, record **NO-GO** and do not start Runner. The security preflight is not a SEND approval and does not authorize model execution. Passing this checklist is only an initial environment check; it is not a model execution test or authorization to execute a request.

For the controlled operating procedure, continue to [Practical Operating Guide](doc/PRACTICAL-GUIDE.md). For architecture and security details, see [Technical Overview](doc/TOOL-OVERVIEW.md).
