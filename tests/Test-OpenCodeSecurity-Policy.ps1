$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$ConfigPath = Join-Path $Root "opencode.jsonc"
$ManifestPath = Join-Path $Root "config\opencode-security.json"
$RunnerPath = Join-Path $Root "local-agent\Invoke-ApprovedRequest.ps1"
$GuardPath = Join-Path $Root "local-agent\Test-OpenCodeSecurity.ps1"

foreach ($Path in @($ConfigPath, $ManifestPath, $RunnerPath, $GuardPath)) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Required security file missing: $Path"
    }
}

$Config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json -Depth 50
$Manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json -Depth 30
$RunnerText = Get-Content -LiteralPath $RunnerPath -Raw
$GuardText = Get-Content -LiteralPath $GuardPath -Raw

$ExpectedPermissions = @(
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
    @{ action = "opencode_read_mcp_resource"; resource = "*"; effect = "deny" }
)

$ActualPermissions = @($Config.agents.build.permissions)
if ($ActualPermissions.Count -ne $ExpectedPermissions.Count) {
    throw "Native build-agent permission count mismatch."
}
for ($i = 0; $i -lt $ExpectedPermissions.Count; $i++) {
    foreach ($Field in @("action", "resource", "effect")) {
        if ([string]$ActualPermissions[$i].$Field -cne [string]$ExpectedPermissions[$i][$Field]) {
            throw "Native build-agent permission mismatch at rule $($i + 1)."
        }
    }
}

$RequiredPolicies = @(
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
    @{ action = "skill.use"; resource = "*"; effect = "deny" },
    @{ action = "plugin.use"; resource = "*"; effect = "deny" },
    @{ action = "websearch.use"; resource = "*"; effect = "deny" }
)

$ActualPolicies = @($Config.policies)
if ($ActualPolicies.Count -ne $RequiredPolicies.Count) {
    throw "Native policy count mismatch."
}
for ($i = 0; $i -lt $RequiredPolicies.Count; $i++) {
    foreach ($Field in @("action", "resource", "effect")) {
        if ([string]$ActualPolicies[$i].$Field -cne [string]$RequiredPolicies[$i][$Field]) {
            throw "Native policy mismatch at statement $($i + 1)."
        }
    }
}

if ($Manifest.status -cne "runner-enforced-pending-local-verification" -or
    $Manifest.enforcement.required -ne $true -or
    $Manifest.enforcement.failureMode -cne "deny" -or
    $Manifest.enforcement.nativeConfig -cne "opencode.jsonc" -or
    $Manifest.enforcement.runnerGuard -cne "local-agent/Test-OpenCodeSecurity.ps1") {
    throw "Security manifest does not describe the implemented Runner enforcement."
}

$GuardCalls = [regex]::Matches($RunnerText, '(?m)^\s*&\s*\$SecurityCheck\s+-RepoPath\s+\$RepoPath\s+-OpenCodeCli\s+\$OpenCodeCli\s*$')
if ($GuardCalls.Count -ne 3) {
    throw "Runner must invoke the security guard three times."
}
$FirstStart = $RunnerText.IndexOf('$Process.Start()')
if ($FirstStart -lt 0) { throw "Runner process start was not found." }
$CallsBeforeStart = @($GuardCalls | Where-Object { $_.Index -lt $FirstStart })
if ($CallsBeforeStart.Count -ne 3) {
    throw "All three security checks must occur before the OpenCode process starts."
}
if ($RunnerText.IndexOf('$FreshFingerprint') -lt 0 -or
    $RunnerText.LastIndexOf('& $SecurityCheck') -lt $RunnerText.IndexOf('$FreshFingerprint')) {
    throw "The post-approval security check must follow issue fingerprint revalidation."
}

$ExpectedEffectiveRuleFragments = @(
    '@{ action = "*"; resource = "*"; effect = "allow" }',
    '@{ action = "read"; resource = "*.env"; effect = "ask" }',
    '@{ action = "read"; resource = "*.env.*"; effect = "ask" }',
    '@{ action = "read"; resource = "*.env.example"; effect = "allow" }',
    '@{ action = "question"; resource = "*"; effect = "allow" }',
    '@{ action = "browser"; resource = "*"; effect = "deny" }',
    '@{ action = "skill"; resource = "browser"; effect = "deny" }',
    '$ExpectedEffectiveAgentRules = @($ExpectedEffectiveAgentPrefix) +',
    'Complete effective build-agent permissions'
)
foreach ($ExpectedFragment in $ExpectedEffectiveRuleFragments) {
    if ($GuardText -notmatch [regex]::Escape($ExpectedFragment)) {
        throw "Security guard is missing an exact effective permission rule: $ExpectedFragment"
    }
}
if ($GuardText -match [regex]::Escape('Select-Object -Last $ExpectedAgentRules.Count')) {
    throw "Security guard still uses unsafe permission-suffix matching."
}

foreach ($RequiredGuardPattern in @(
    'OPENCODE_CONFIG',
    'OPENCODE_CONFIG_DIR',
    'OPENCODE_CONFIG_CONTENT',
    'XDG_CONFIG_HOME',
    'debug paths',
    'HKLM:\SOFTWARE\Policies\opencode',
    'ProgramData',
    'debug',
    'agents',
    'config',
    'SECURITY_PREFLIGHT=PASS',
    'permission.saved.list',
    'location[directory]',
    'persistent project-level saved approvals',
    '--standalone'
)) {
    if ($GuardText -notmatch [regex]::Escape($RequiredGuardPattern)) {
        throw "Security guard is missing required check: $RequiredGuardPattern"
    }
}

Write-Host "SECURITY_POLICY_STATIC_TEST=PASS" -ForegroundColor Green
Write-Host "Model calls: 0 | GitHub writes: 0"
