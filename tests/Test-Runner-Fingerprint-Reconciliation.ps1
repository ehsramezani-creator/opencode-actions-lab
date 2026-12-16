$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$RunnerFile = Join-Path $Root "local-agent\Invoke-ApprovedRequest.ps1"
$Tokens = $null
$Errors = $null
$Ast = [System.Management.Automation.Language.Parser]::ParseFile(
    $RunnerFile, [ref]$Tokens, [ref]$Errors
)

if ($Errors.Count) {
    throw "Runner parser error: $($Errors[0].Message)"
}

$Nodes = @($Ast.FindAll({
    param($Node)
    $Node -is [System.Management.Automation.Language.IfStatementAst] -and
    $Node.Extent.Text -match '^\s*if\s*\(\s*\$Record\.contentFingerprint\s+-ne\s+\$Fingerprint\s*\)'
}, $true))

if ($Nodes.Count -ne 1) {
    throw "Expected exactly one fingerprint reconciliation block; found $($Nodes.Count)."
}

$Record = [pscustomobject]@{
    contentFingerprint = "old-fingerprint"
    title = "Old title"
    issueUrl = "old-url"
    state = "completed"
    approvalAtUtc = "old-approval"
    attemptId = "old-attempt"
    lastSeenAtUtc = ""
    processId = 12345
    processStartTimeUtc = "old-start"
    processPath = "old-path"
    processRegisteredAtUtc = "old-registration"
}

$Issue = [pscustomobject]@{
    title = "Changed title"
    url = "new-url"
}
$Fingerprint = "new-fingerprint"
$Records = @($Record)
$script:SaveCount = 0

function Save-AgentState {
    param($State)
    $script:SaveCount++
}

$Body = [scriptblock]::Create($Nodes[0].Extent.Text)
& $Body

foreach ($Field in @(
    "processId", "processStartTimeUtc",
    "processPath", "processRegisteredAtUtc"
)) {
    if ($null -ne $Record.$Field) {
        throw "Stale process field was not cleared: $Field"
    }
}

if (
    $Record.state -ne "changed-needs-review" -or
    $Record.contentFingerprint -ne $Fingerprint -or
    $Record.title -ne $Issue.title -or
    $Record.issueUrl -ne $Issue.url -or
    $null -ne $Record.approvalAtUtc -or
    $null -ne $Record.attemptId -or
    [string]::IsNullOrWhiteSpace($Record.lastSeenAtUtc) -or
    $script:SaveCount -ne 1
) {
    throw "Fingerprint reconciliation regression test failed."
}

Write-Host "REGRESSION_TEST=PASS" -ForegroundColor Green
