[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$RepoPath,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$OpenCodeCli
)

$ErrorActionPreference = "Stop"

$RepoPath = [IO.Path]::GetFullPath($RepoPath)
$OpenCodeCli = [IO.Path]::GetFullPath($OpenCodeCli)
$NativeConfigPath = Join-Path $RepoPath "opencode.jsonc"
$ManifestPath = Join-Path $RepoPath "config\opencode-security.json"

function Assert-ExactRules {
    param(
        [AllowNull()][object[]]$Actual,
        [Parameter(Mandatory)][object[]]$Expected,
        [Parameter(Mandatory)][string]$Name
    )

    $ActualRules = @($Actual)
    if ($ActualRules.Count -ne $Expected.Count) {
        throw "$Name rule count mismatch. Expected $($Expected.Count); found $($ActualRules.Count)."
    }

    for ($Index = 0; $Index -lt $Expected.Count; $Index++) {
        foreach ($Field in @("action", "resource", "effect")) {
            $ActualValue = [string]$ActualRules[$Index].$Field
            $ExpectedValue = [string]$Expected[$Index][$Field]
            if ($ActualValue -cne $ExpectedValue) {
                throw "$Name rule $($Index + 1) does not match the approved policy."
            }
        }
    }
}

function Test-HasItems {
    param([AllowNull()]$Value)

    if ($null -eq $Value) { return $false }
    if ($Value -is [array]) { return $Value.Count -gt 0 }
    if ($Value -is [System.Collections.IDictionary]) { return $Value.Count -gt 0 }
    if ($Value -is [pscustomobject]) { return @($Value.PSObject.Properties).Count -gt 0 }
    return $true
}

function Invoke-OpenCodeJsonDiagnostic {
    param([Parameter(Mandatory)][string[]]$Arguments)

    Push-Location -LiteralPath $RepoPath
    try {
        $Output = @(& $OpenCodeCli @Arguments 2>&1)
        $ExitCode = $LASTEXITCODE
        if ($ExitCode -ne 0) {
            throw "OpenCode diagnostic '$($Arguments -join ' ')' failed with exit code $ExitCode."
        }

        $JsonText = ($Output | ForEach-Object { [string]$_ }) -join [Environment]::NewLine
        try {
            return ConvertFrom-Json -InputObject $JsonText -Depth 100 -ErrorAction Stop
        }
        catch {
            throw "OpenCode diagnostic '$($Arguments -join ' ')' did not return clean JSON."
        }
    }
    finally {
        Pop-Location
    }
}

$ExpectedAgentRules = @(
    @{ action = "*"; resource = "*"; effect = "deny" },
    @{ action = "question"; resource = "*"; effect = "allow" },
    @{ action = "read"; resource = "*"; effect = "allow" },
    @{ action = "read"; resource = "*.env"; effect = "deny" },
    @{ action = "read"; resource = "*.env.*"; effect = "deny" },
    @{ action = "read"; resource = "*.env.example"; effect = "allow" },
    @{ action = "edit"; resource = "*"; effect = "allow" },
    @{ action = "edit"; resource = "*.env"; effect = "deny" },
    @{ action = "edit"; resource = "*.env.*"; effect = "deny" },
    @{ action = "external_directory"; resource = "*"; effect = "deny" },
    @{ action = "glob"; resource = "*"; effect = "allow" },
    @{ action = "grep"; resource = "*"; effect = "allow" },
    @{ action = "shell"; resource = "*"; effect = "ask" },
    @{ action = "shell"; resource = "git *"; effect = "deny" },
    @{ action = "shell"; resource = "gh *"; effect = "deny" },
    @{ action = "shell"; resource = "curl *"; effect = "deny" },
    @{ action = "shell"; resource = "Invoke-WebRequest *"; effect = "deny" },
    @{ action = "shell"; resource = "Invoke-RestMethod *"; effect = "deny" },
    @{ action = "shell"; resource = "Start-BitsTransfer *"; effect = "deny" },
    @{ action = "subagent"; resource = "*"; effect = "deny" },
    @{ action = "webfetch"; resource = "*"; effect = "deny" },
    @{ action = "websearch"; resource = "*"; effect = "deny" },
    @{ action = "skill"; resource = "*"; effect = "deny" },
    @{ action = "browser"; resource = "*"; effect = "deny" },
    @{ action = "execute"; resource = "*"; effect = "deny" },
    @{ action = "opencode_list_mcp_resources"; resource = "*"; effect = "deny" },
    @{ action = "opencode_read_mcp_resource"; resource = "*"; effect = "deny" },
    @{ action = "actions-runner_dispatch_python_task"; resource = "*"; effect = "allow" },
    @{ action = "actions-runner_get_python_task_result"; resource = "*"; effect = "allow" }
)

$ExpectedEffectiveAgentPrefix = @(
    @{ action = "*"; resource = "*"; effect = "allow" },
    @{ action = "read"; resource = "*.env"; effect = "ask" },
    @{ action = "read"; resource = "*.env.*"; effect = "ask" },
    @{ action = "read"; resource = "*.env.example"; effect = "allow" },
    @{ action = "question"; resource = "*"; effect = "allow" }
)

$ExpectedEffectiveAgentSuffix = @(
    @{ action = "browser"; resource = "*"; effect = "deny" },
    @{ action = "skill"; resource = "browser"; effect = "deny" }
)

$ExpectedAgentRulesWithSqrtTestAllowances = @($ExpectedAgentRules[0..12]) +
    @(
        @{ action = "shell"; resource = "python sqrt.py"; effect = "allow" },
        @{ action = "shell"; resource = "python --version"; effect = "allow" }
    ) +
    @($ExpectedAgentRules[13..($ExpectedAgentRules.Count - 1)])

$ExpectedPolicies = @(
    @{ action = "tool.use"; resource = "external_directory:*"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:git *"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:gh *"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:curl *"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:Invoke-WebRequest *"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:Invoke-RestMethod *"; effect = "deny" },
    @{ action = "tool.use"; resource = "shell:Start-BitsTransfer *"; effect = "deny" },
    @{ action = "tool.use"; resource = "subagent:*"; effect = "deny" },
    @{ action = "tool.use"; resource = "webfetch:*"; effect = "deny" },
    @{ action = "tool.use"; resource = "websearch:*"; effect = "deny" },
    @{ action = "tool.use"; resource = "browser:*"; effect = "deny" },
    @{ action = "tool.use"; resource = "execute:*"; effect = "deny" },
    @{ action = "mcp.use"; resource = "*"; effect = "deny" },
    @{ action = "mcp.use"; resource = "actions-runner"; effect = "allow" },
    @{ action = "skill.use"; resource = "*"; effect = "deny" },
    @{ action = "plugin.use"; resource = "*"; effect = "deny" },
    @{ action = "websearch.use"; resource = "*"; effect = "deny" }
)

if (!(Test-Path -LiteralPath $OpenCodeCli -PathType Leaf)) {
    throw "OpenCode security preflight failed: pinned CLI executable is missing."
}
if (!(Test-Path -LiteralPath $NativeConfigPath -PathType Leaf)) {
    throw "OpenCode security preflight failed: versioned opencode.jsonc is missing."
}
if (!(Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
    throw "OpenCode security preflight failed: security manifest is missing."
}

foreach ($VariableName in @("OPENCODE_CONFIG", "OPENCODE_CONFIG_DIR", "OPENCODE_CONFIG_CONTENT", "XDG_CONFIG_HOME")) {
    $VariableValue = [Environment]::GetEnvironmentVariable($VariableName)
    if (![string]::IsNullOrWhiteSpace($VariableValue)) {
        throw "OpenCode security preflight failed: environment override $VariableName is set."
    }
}

try {
    $ManagedKeyPath = "HKLM:\SOFTWARE\Policies\opencode"
    if (Test-Path -LiteralPath $ManagedKeyPath) {
        $ManagedSettings = Get-ItemProperty -LiteralPath $ManagedKeyPath -Name Config -ErrorAction SilentlyContinue
        if ($null -ne $ManagedSettings -and
            ![string]::IsNullOrWhiteSpace([string]$ManagedSettings.Config)) {
            throw "OpenCode security preflight failed: managed registry configuration has higher precedence."
        }
    }
}
catch {
    if ($_.Exception.Message -like "OpenCode security preflight failed:*") { throw }
    throw "OpenCode security preflight failed: managed registry settings could not be inspected."
}

if (![string]::IsNullOrWhiteSpace($env:ProgramData)) {
    $SystemConfigRoot = Join-Path $env:ProgramData "opencode"
    foreach ($InstructionName in @("AGENTS.md", "CLAUDE.md")) {
        if (Test-Path -LiteralPath (Join-Path $SystemConfigRoot $InstructionName) -PathType Leaf) {
            throw "OpenCode security preflight failed: system-level instruction file is present."
        }
    }
    $SystemConfigFiles = @(
        (Join-Path $SystemConfigRoot "opencode.json"),
        (Join-Path $SystemConfigRoot "opencode.jsonc")
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }

    if ($SystemConfigFiles.Count -gt 0) {
        throw "OpenCode security preflight failed: system-level OpenCode configuration has higher precedence."
    }

    foreach ($DirectoryName in @("agents", "agent", "plugins", "skills", "commands")) {
        $SystemDirectory = Join-Path $SystemConfigRoot $DirectoryName
        if (Test-Path -LiteralPath $SystemDirectory -PathType Container) {
            $SystemFiles = @(Get-ChildItem -LiteralPath $SystemDirectory -Recurse -File -ErrorAction Stop)
            if ($SystemFiles.Count -gt 0) {
                throw "OpenCode security preflight failed: system-level $DirectoryName content is present."
            }
        }
    }
}

$GlobalConfigRoot = Join-Path $HOME ".config\opencode"
foreach ($InstructionPath in @(
    (Join-Path $GlobalConfigRoot "AGENTS.md"),
    (Join-Path $GlobalConfigRoot "CLAUDE.md"),
    (Join-Path (Join-Path $HOME ".claude") "CLAUDE.md"),
    (Join-Path (Join-Path $HOME ".claude") "AGENTS.md")
)) {
    if (Test-Path -LiteralPath $InstructionPath -PathType Leaf) {
        throw "OpenCode security preflight failed: unreviewed global instruction file is present."
    }
}
foreach ($DirectoryName in @("agents", "agent", "plugins", "skills", "commands")) {
    $GlobalDirectory = Join-Path $GlobalConfigRoot $DirectoryName
    if (Test-Path -LiteralPath $GlobalDirectory -PathType Container) {
        $GlobalFiles = @(Get-ChildItem -LiteralPath $GlobalDirectory -Recurse -File -ErrorAction Stop)
        if ($GlobalFiles.Count -gt 0) {
            throw "OpenCode security preflight failed: unreviewed global $DirectoryName content is present."
        }
    }
}

$NestedInstructionFiles = @(Get-ChildItem -LiteralPath $RepoPath -Recurse -File -Force -ErrorAction Stop | Where-Object { $_.Name -in @("AGENTS.md", "CLAUDE.md") })
if ($NestedInstructionFiles.Count -gt 0) {
    throw "OpenCode security preflight failed: nested repository instruction files are present."
}

$CurrentDirectory = $RepoPath
while ($CurrentDirectory) {
    foreach ($Name in @("AGENTS.md", "CLAUDE.md")) {
        $InstructionFile = Join-Path $CurrentDirectory $Name
        if (Test-Path -LiteralPath $InstructionFile -PathType Leaf) {
            throw "OpenCode security preflight failed: unreviewed instruction file is present."
        }
    }

    foreach ($Name in @("opencode.json", "opencode.jsonc")) {
        $Candidate = Join-Path $CurrentDirectory $Name
        if ((Test-Path -LiteralPath $Candidate -PathType Leaf) -and
            ([IO.Path]::GetFullPath($Candidate) -ine $NativeConfigPath)) {
            throw "OpenCode security preflight failed: additional project/parent OpenCode configuration is present."
        }
    }

    $NestedConfigDirectory = Join-Path $CurrentDirectory ".opencode"
    if (Test-Path -LiteralPath $NestedConfigDirectory -PathType Container) {
        $NestedFiles = @(Get-ChildItem -LiteralPath $NestedConfigDirectory -Recurse -File -ErrorAction Stop)
        if ($NestedFiles.Count -gt 0) {
            throw "OpenCode security preflight failed: nested .opencode content is present."
        }
    }

    $ParentDirectory = Split-Path -Path $CurrentDirectory -Parent
    if ([string]::IsNullOrWhiteSpace($ParentDirectory) -or $ParentDirectory -eq $CurrentDirectory) {
        break
    }
    $CurrentDirectory = $ParentDirectory
}

$VersionOutput = (& $OpenCodeCli --version 2>&1 | Out-String).Trim()
$VersionExitCode = $LASTEXITCODE
if ($VersionExitCode -ne 0 -or $VersionOutput -cne "opencode v2.5.1") {
    throw "OpenCode security preflight failed: exact OpenCode version 2.5.1 is required."
}

$ReportedConfigRoot = (& $OpenCodeCli debug paths config 2>&1 | Out-String).Trim()
$PathsExitCode = $LASTEXITCODE
if ($PathsExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($ReportedConfigRoot)) {
    throw "OpenCode security preflight failed: global config path diagnostic did not complete."
}
if ([IO.Path]::GetFullPath($ReportedConfigRoot) -ine [IO.Path]::GetFullPath($GlobalConfigRoot)) {
    throw "OpenCode security preflight failed: OpenCode is using an unreviewed global config directory."
}

try {
    $Manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json -Depth 30 -ErrorAction Stop
    $NativeConfig = Get-Content -LiteralPath $NativeConfigPath -Raw | ConvertFrom-Json -Depth 50 -ErrorAction Stop
}
catch {
    throw "OpenCode security preflight failed: manifest or native configuration is invalid JSON."
}

if ($Manifest.policyVersion -ne 1 -or
    $Manifest.status -cne "runner-enforced-pending-local-verification" -or
    $Manifest.runtime.product -cne "OpenCode" -or
    $Manifest.runtime.testedVersion -cne "2.5.1" -or
    $Manifest.runtime.agent -cne "build" -or
    $Manifest.enforcement.required -ne $true -or
    $Manifest.enforcement.failureMode -cne "deny" -or
    $Manifest.enforcement.nativeConfig -cne "opencode.jsonc" -or
    $Manifest.enforcement.runnerGuard -cne "local-agent/Test-OpenCodeSecurity.ps1" -or
    (@($Manifest.enforcement.verification) -join "|") -cne "opencode debug paths config|opencode --standalone debug agents|opencode --standalone debug config|opencode --standalone api permission.saved.list" -or
    $Manifest.workspace.externalDirectories -cne "deny" -or
    $Manifest.workspace.sensitiveFiles.default -cne "deny" -or
    $Manifest.commands.default -cne "ask" -or
    $Manifest.capabilities.subagents -cne "deny" -or
    $Manifest.capabilities.web -cne "deny" -or
    $Manifest.capabilities.skills -cne "deny" -or
    $Manifest.capabilities.plugins -cne "deny" -or
    $Manifest.capabilities.mcp.default -cne "deny" -or
    (@($Manifest.capabilities.mcp.allowedServers) -join "|") -cne "actions-runner" -or
    (@($Manifest.capabilities.mcp.allowedTools) -join "|") -cne "actions-runner_dispatch_python_task|actions-runner_get_python_task_result" -or
    $Manifest.capabilities.codeMode -cne "deny" -or
    (@($Manifest.commands.allowExact) -join "|") -cne "python sqrt.py|python --version" -or
    (@($Manifest.commands.denyPatterns) -join "|") -cne "git *|gh *|curl *|Invoke-WebRequest *|Invoke-RestMethod *|Start-BitsTransfer *" -or
    (@($Manifest.workspace.sensitiveFiles.allowReadExamples) -join "|") -cne ".env.example" -or
    $Manifest.workspace.sensitiveFiles.editExamples -cne "deny" -or
    $Manifest.publication.githubWritesFromRunner -cne "deny" -or
    $Manifest.publication.requiresSeparatePublisher -ne $true -or
    $Manifest.publication.publisherApprovalToken -cne "PUBLISH" -or
    $Manifest.approval.executionToken -cne "SEND" -or
    $Manifest.approval.approvalMustMatchCurrentRequestFingerprint -ne $true) {
    throw "OpenCode security preflight failed: security manifest does not match the required policy."
}

$TopLevelKeys = @($NativeConfig.PSObject.Properties.Name | Sort-Object)
$ExpectedTopLevelKeys = @('$schema', 'agents', 'policies') | Sort-Object
if (Compare-Object -ReferenceObject $ExpectedTopLevelKeys -DifferenceObject $TopLevelKeys) {
    throw "OpenCode security preflight failed: unexpected native configuration sections are present."
}
if ($NativeConfig.'$schema' -cne "https://opencode.ai/config.json" -or
    $NativeConfig.agents.build.mode -cne "primary") {
    throw "OpenCode security preflight failed: native build-agent configuration is missing or invalid."
}

$NativeAgentRules = @($NativeConfig.agents.build.permissions)
if ($NativeAgentRules.Count -eq $ExpectedAgentRules.Count) {
    $ExpectedAgentRulesForConfig = $ExpectedAgentRules
}
elseif ($NativeAgentRules.Count -eq $ExpectedAgentRulesWithSqrtTestAllowances.Count) {
    $ExpectedAgentRulesForConfig = $ExpectedAgentRulesWithSqrtTestAllowances
}
else {
    throw "Native build-agent permissions rule count mismatch. Expected exactly 27 baseline rules or the same 27 rules plus the two approved sqrt-test command allowances; found $($NativeAgentRules.Count)."
}

Assert-ExactRules -Actual $NativeAgentRules -Expected $ExpectedAgentRulesForConfig -Name "Native build-agent permissions"
Assert-ExactRules -Actual $NativeConfig.policies -Expected $ExpectedPolicies -Name "Native security policies"

$ExpectedEffectiveAgentRules = @($ExpectedEffectiveAgentPrefix) +
    @($ExpectedAgentRulesForConfig) +
    @($ExpectedEffectiveAgentSuffix)

$EffectiveAgents = @(Invoke-OpenCodeJsonDiagnostic -Arguments @("--standalone", "debug", "agents"))
$BuildAgents = @($EffectiveAgents | Where-Object { $_.id -ceq "build" })
if ($BuildAgents.Count -ne 1) {
    throw "OpenCode security preflight failed: effective build agent could not be identified uniquely."
}
$EffectiveBuildRules = @($BuildAgents[0].permissions)
Assert-ExactRules -Actual $EffectiveBuildRules -Expected $ExpectedEffectiveAgentRules -Name "Complete effective build-agent permissions"

$EffectiveConfig = @(Invoke-OpenCodeJsonDiagnostic -Arguments @("--standalone", "debug", "config"))
$ConfigDocuments = @($EffectiveConfig | Where-Object { $_.type -eq "document" })
$ProjectDocuments = @(
    $ConfigDocuments | Where-Object {
        $_.path -and
        [IO.Path]::GetFullPath([string]$_.path) -ieq $NativeConfigPath
    }
)
if ($ProjectDocuments.Count -ne 1) {
    throw "OpenCode security preflight failed: project opencode.jsonc is not a unique effective configuration source."
}

Assert-ExactRules -Actual $ProjectDocuments[0].info.policies -Expected $ExpectedPolicies -Name "Loaded project policies"

$SavedPermissionResponse = Invoke-OpenCodeJsonDiagnostic -Arguments @(
    "--standalone", "api", "--param", "location[directory]=$RepoPath", "permission.saved.list"
)
if ($null -eq $SavedPermissionResponse -or
    $null -eq $SavedPermissionResponse.PSObject.Properties["data"]) {
    throw "OpenCode security preflight failed: saved project permissions could not be inspected."
}
$SavedPermissionRows = @($SavedPermissionResponse.data)
if ($SavedPermissionRows.Count -gt 0) {
    throw "OpenCode security preflight failed: persistent project-level saved approvals exist; review them before execution."
}

$SensitiveSections = @(
    "agents", "agent", "permissions", "permission",
    "policies", "instructions", "plugins", "plugin",
    "skills", "commands", "tools"
)

foreach ($Document in $ConfigDocuments) {
    $IsProjectDocument = $false
    if ($Document.path) {
        $IsProjectDocument = ([IO.Path]::GetFullPath([string]$Document.path) -ieq $NativeConfigPath)
    }

    foreach ($Section in $SensitiveSections) {
        if ($IsProjectDocument) { continue }
        $Property = $Document.info.PSObject.Properties[$Section]
        if ($null -ne $Property -and (Test-HasItems $Property.Value)) {
            throw "OpenCode security preflight failed: a higher-priority or remote configuration source defines $Section."
        }
    }

    if (!$IsProjectDocument) {
        $ExperimentalProperty = $Document.info.PSObject.Properties["experimental"]
        if ($null -ne $ExperimentalProperty -and
            $null -ne $ExperimentalProperty.Value -and
            $null -ne $ExperimentalProperty.Value.PSObject.Properties["policies"] -and
            (Test-HasItems $ExperimentalProperty.Value.policies)) {
            throw "OpenCode security preflight failed: a higher-priority source defines legacy experimental policies."
        }
    }
}

Write-Output "SECURITY_PREFLIGHT=PASS"
