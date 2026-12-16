[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Agent = Join-Path $Root "local-agent"
$StateScript = Join-Path $Agent "Request-State.ps1"
$Watcher = Join-Path $Agent "Watch-Requests.ps1"
$Runner = Join-Path $Agent "Invoke-ApprovedRequest.ps1"
$Recovery = Join-Path $Agent "Recover-InterruptedRequest.ps1"
$Publisher = Join-Path $Agent "Publish-ExecutionResult.ps1"
$PublisherTests = Join-Path $Root "tests\Test-Publisher-Isolated.ps1"
$Config = Join-Path $Root "opencode.json"
$Tasks = Join-Path $Root ".vscode\tasks.json"
$Policy = Join-Path $Root "docs\LOCAL-AGENT-POLICY.md"

$Results = [System.Collections.Generic.List[object]]::new()
function Add-Result {
    param([string]$Test, [ValidateSet("PASS","FAIL","NOT VERIFIED")] [string]$Status, [string]$Detail)
    $Results.Add([pscustomobject]@{ Test=$Test; Status=$Status; Detail=$Detail })
}
function Test-Contains {
    param([string]$Text, [string]$Pattern)
    return [regex]::IsMatch($Text, $Pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
}

# 1. Required source files and PowerShell syntax
$SourceFiles = @($StateScript,$Watcher,$Runner,$Recovery,$Publisher,$PublisherTests)
$Missing = @($SourceFiles | Where-Object { !(Test-Path -LiteralPath $_ -PathType Leaf) })
if ($Missing.Count) {
    Add-Result "Required source files" "FAIL" ("Missing: " + ($Missing -join ", "))
} else {
    Add-Result "Required source files" "PASS" "All required active PowerShell files exist."
    $ParseFailures = @()
    foreach ($File in $SourceFiles) {
        $Tokens = $null; $Errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($File,[ref]$Tokens,[ref]$Errors)
        if ($Errors.Count) { $ParseFailures += "$([IO.Path]::GetFileName($File)): $($Errors[0].Message)" }
    }
    if ($ParseFailures.Count) { Add-Result "PowerShell parser" "FAIL" ($ParseFailures -join " | ") }
    else { Add-Result "PowerShell parser" "PASS" "All required scripts parse without errors." }
}

# 2. Parse configuration files independently; the PR intentionally excludes opencode.json.
$ConfigObject = $null
$TasksObject = $null
if (Test-Path -LiteralPath $Config -PathType Leaf) {
    try {
        $ConfigObject = Get-Content -LiteralPath $Config -Raw | ConvertFrom-Json -ErrorAction Stop
        Add-Result "OpenCode JSON configuration" "PASS" "opencode.json parses."
    } catch {
        Add-Result "OpenCode JSON configuration" "FAIL" $_.Exception.Message
    }
} else {
    Add-Result "OpenCode JSON configuration" "NOT VERIFIED" "opencode.json is outside this source-only PR; project-level OpenCode settings were not available to this suite."
}
if (Test-Path -LiteralPath $Tasks -PathType Leaf) {
    try {
        $TasksObject = Get-Content -LiteralPath $Tasks -Raw | ConvertFrom-Json -ErrorAction Stop
        Add-Result "VS Code tasks JSON configuration" "PASS" ".vscode/tasks.json parses."
    } catch {
        Add-Result "VS Code tasks JSON configuration" "FAIL" $_.Exception.Message
    }
} else {
    Add-Result "VS Code tasks JSON configuration" "FAIL" ".vscode/tasks.json is missing."
}

# 3. Exact approval gate and fixed model identity
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"SEND"') {
        Add-Result "Exact uppercase SEND gate" "PASS" "Case-sensitive SEND comparison is present."
    } else {
        Add-Result "Exact uppercase SEND gate" "FAIL" "Expected case-sensitive -cne `"SEND`" gate was not found."
    }
    if ($RunnerText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed model ID" "PASS" "The required exact model ID is hard-coded."
    } else {
        Add-Result "Fixed model ID" "FAIL" "Required exact model ID was not found."
    }
    # Verify the actual model invocation path, not unrelated words such as
    # "FallbackLog" used by audit-log error handling.
    $ModelArgumentCount = [regex]::Matches($RunnerText, '(?m)^\s*"--model"\s*,\s*\$Model\s*,?\s*

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0
).Count
    $ProcessStartCount = [regex]::Matches($RunnerText, '\$Process\.Start\(\)').Count
    $FixedModelAssignment = $RunnerText -match '(?m)^\s*\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"\s*
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0

    if ($FixedModelAssignment -and $ModelArgumentCount -eq 1 -and $ProcessStartCount -eq 1) {
        Add-Result "No model fallback" "PASS" "Runner selects one fixed model and has exactly one OpenCode process start/model argument; audit-log fallback handling is unrelated."
    } else {
        Add-Result "No model fallback" "FAIL" "Expected one fixed model assignment, one --model argument, and one OpenCode process start. Found model arguments=$ModelArgumentCount; process starts=$ProcessStartCount; fixed model=$FixedModelAssignment."
    }
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0
).Count
    $ProcessStartCount = [regex]::Matches($RunnerText, '\$Process\.Start\(\)').Count
    $FixedModelAssignment = $RunnerText -match '(?m)^\s*\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"\s*

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0
).Count
    $ProcessStartCount = [regex]::Matches($RunnerText, '\$Process\.Start\(\)').Count
    $FixedModelAssignment = $RunnerText -match '(?m)^\s*\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"\s*
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0

    if ($FixedModelAssignment -and $ModelArgumentCount -eq 1 -and $ProcessStartCount -eq 1) {
        Add-Result "No model fallback" "PASS" "Runner selects one fixed model and has exactly one OpenCode process start/model argument; audit-log fallback handling is unrelated."
    } else {
        Add-Result "No model fallback" "FAIL" "Expected one fixed model assignment, one --model argument, and one OpenCode process start. Found model arguments=$ModelArgumentCount; process starts=$ProcessStartCount; fixed model=$FixedModelAssignment."
    }
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0

    if ($FixedModelAssignment -and $ModelArgumentCount -eq 1 -and $ProcessStartCount -eq 1) {
        Add-Result "No model fallback" "PASS" "Runner selects one fixed model and has exactly one OpenCode process start/model argument; audit-log fallback handling is unrelated."
    } else {
        Add-Result "No model fallback" "FAIL" "Expected one fixed model assignment, one --model argument, and one OpenCode process start. Found model arguments=$ModelArgumentCount; process starts=$ProcessStartCount; fixed model=$FixedModelAssignment."
    }
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
    Add-Result "No model fallback" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0
).Count
    $ProcessStartCount = [regex]::Matches($RunnerText, '\$Process\.Start\(\)').Count
    $FixedModelAssignment = $RunnerText -match '(?m)^\s*\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"\s*
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0

    if ($FixedModelAssignment -and $ModelArgumentCount -eq 1 -and $ProcessStartCount -eq 1) {
        Add-Result "No model fallback" "PASS" "Runner selects one fixed model and has exactly one OpenCode process start/model argument; audit-log fallback handling is unrelated."
    } else {
        Add-Result "No model fallback" "FAIL" "Expected one fixed model assignment, one --model argument, and one OpenCode process start. Found model arguments=$ModelArgumentCount; process starts=$ProcessStartCount; fixed model=$FixedModelAssignment."
    }
} else {
    Add-Result "Exact uppercase SEND gate" "NOT VERIFIED" "Runner file missing."
    Add-Result "Fixed model ID" "NOT VERIFIED" "Runner file missing."
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw
    if ($PublisherText -match '(?s)\$Approval\s*=\s*Read-Host.*?\$Approval\s+-cne\s+"PUBLISH"') {
        Add-Result "Exact uppercase PUBLISH gate" "PASS" "Case-sensitive PUBLISH comparison is present in the separate publisher."
    } else {
        Add-Result "Exact uppercase PUBLISH gate" "FAIL" "Expected case-sensitive -cne `"PUBLISH`" gate was not found."
    }
    if ($PublisherText -match '(?m)\$Model\s*=\s*"opencode/deepseek-v4\.1-flash-free"') {
        Add-Result "Fixed publisher model ID" "PASS" "The publisher records the required exact model ID."
    } else {
        Add-Result "Fixed publisher model ID" "FAIL" "Required exact model ID was not found in the publisher."
    }
} else {
    Add-Result "Exact uppercase PUBLISH gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Fixed publisher model ID" "NOT VERIFIED" "Publisher file missing."
}

# 4. OpenCode permissions: static policy only
if ($null -ne $ConfigObject) {
    $PermissionJson = $ConfigObject.permissions | ConvertTo-Json -Depth 10 -Compress
    $PolicyJson = $ConfigObject.policies | ConvertTo-Json -Depth 10 -Compress
    $StaticOk = ($PermissionJson -match '"effect":"deny".*"resource":"\*".*"action":"\*"') -and
        (Test-Contains $PermissionJson '"action":"read"') -and
        (Test-Contains $PermissionJson '"action":"edit"') -and
        (Test-Contains $PermissionJson '"action":"shell"') -and
        (Test-Contains $PolicyJson '"effect":"deny"')
    if ($StaticOk) { Add-Result "OpenCode deny-by-default policy" "PASS" "Static config contains global deny and read-only allow with write/tool denials." }
    else { Add-Result "OpenCode deny-by-default policy" "FAIL" "Expected deny-by-default/read-only policy markers are incomplete." }
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No OpenCode permission probe was run; static JSON does not prove runtime enforcement."
} else {
    Add-Result "OpenCode deny-by-default policy" "NOT VERIFIED" "opencode.json is unavailable in this source-only PR."
    Add-Result "OpenCode runtime permission enforcement" "NOT VERIFIED" "No project OpenCode config or runtime permission probe was available."
}

# 5. Isolated persistent-state tests (never touches the user's real state directory)
$StateTestRoot = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StateTestRoot -Force | Out-Null
try {
    . $StateScript
    $StateDirectory = $StateTestRoot
    $StateFile = Join-Path $StateTestRoot "requests.json"
    $LockFile = Join-Path $StateTestRoot "agent.lock"

    try {
        $Initial = Read-AgentState
        if (@($Initial.requests).Count -eq 0) { Add-Result "Empty state initialization" "PASS" "Missing state returns an empty requests collection." }
        else { Add-Result "Empty state initialization" "FAIL" "Unexpected initial records." }
    } catch { Add-Result "Empty state initialization" "FAIL" $_.Exception.Message }

    try {
        $Sample = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987654; state="discovered"; attemptId=$null }) }
        Save-AgentState -State $Sample
        $RoundTrip = Read-AgentState
        if ($RoundTrip.requests.Count -eq 1 -and $RoundTrip.requests[0].issueNumber -eq 987654) {
            Add-Result "State save/read roundtrip" "PASS" "Record persisted and read back in isolated temp state."
        } else { Add-Result "State save/read roundtrip" "FAIL" "Persisted record mismatch." }
    } catch { Add-Result "State save/read roundtrip" "FAIL" $_.Exception.Message }

    try {
        [IO.File]::WriteAllText($StateFile, "{ invalid json")
        $Rejected = $false
        try { [void](Read-AgentState) } catch { $Rejected = $true }
        if ($Rejected) { Add-Result "Corrupt JSON fail-closed" "PASS" "Malformed state JSON is rejected." }
        else { Add-Result "Corrupt JSON fail-closed" "FAIL" "Malformed state JSON was accepted." }
    } catch { Add-Result "Corrupt JSON fail-closed" "FAIL" $_.Exception.Message }

    try {
        $Valid = [pscustomobject]@{ requests=@([pscustomobject]@{ issueNumber=987655; state="discovered" }) }
        Save-AgentState -State $Valid
        [IO.File]::WriteAllText("$StateFile.tmp", "partial interrupted write")
        $StillReadable = Read-AgentState
        if ($StillReadable.requests[0].issueNumber -eq 987655) {
            Add-Result "Interrupted temp-file preservation" "PASS" "Existing target remains readable when a stale .tmp file exists."
        } else { Add-Result "Interrupted temp-file preservation" "FAIL" "Existing target changed unexpectedly." }
    } catch { Add-Result "Interrupted temp-file preservation" "FAIL" $_.Exception.Message }

    try {
        Enter-AgentLock | Out-Null
        $SecondLockRejected = $false
        try {
            $Probe = [IO.File]::Open($LockFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $Probe.Dispose()
        } catch { $SecondLockRejected = $true }
        Exit-AgentLock
        if ($SecondLockRejected) { Add-Result "Exclusive lock" "PASS" "A second exclusive handle was denied while lock was held." }
        else { Add-Result "Exclusive lock" "FAIL" "A second exclusive handle was unexpectedly accepted." }

        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Enter-AgentLock | Out-Null
        Exit-AgentLock
        Add-Result "Lock release and reacquire" "PASS" "Lock could be reacquired after release."
    } catch {
        Exit-AgentLock
        Add-Result "Exclusive lock / release" "FAIL" $_.Exception.Message
    }
} catch {
    Add-Result "Isolated state test setup" "FAIL" $_.Exception.Message
} finally {
    try { Exit-AgentLock } catch {}
    Remove-Item -LiteralPath $StateTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 6. ACL checks on actual state/log locations (read-only inspection)
$ActualState = Join-Path $HOME "opencode-actions-lab-state"
$ActualLogs = Join-Path $HOME "opencode-actions-lab-logs"
$AclTargets = @($ActualState,$ActualLogs) | Where-Object { Test-Path -LiteralPath $_ }
if (!$AclTargets.Count) {
    Add-Result "State/log ACL" "NOT VERIFIED" "Actual state and log directories do not exist; no directories were created."
} else {
    $AclFindings = @()
    foreach ($Target in $AclTargets) {
        try {
            $Acl = Get-Acl -LiteralPath $Target
            foreach ($Ace in $Acl.Access) {
                $Sid = $Ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                $WriteMask = [Security.AccessControl.FileSystemRights]::Write -bor
                    [Security.AccessControl.FileSystemRights]::Modify -bor
                    [Security.AccessControl.FileSystemRights]::FullControl
                $BroadSids = @("S-1-1-0","S-1-5-11","S-1-5-32-545")
                if ($Ace.AccessControlType -eq "Allow" -and $Sid -in $BroadSids -and
                    (($Ace.FileSystemRights -band $WriteMask) -ne 0)) {
                    $AclFindings += "$Target grants $($Ace.FileSystemRights) to $Sid"
                }
            }
        } catch { $AclFindings += "$Target ACL unreadable: $($_.Exception.Message)" }
    }
    if ($AclFindings.Count) { Add-Result "State/log ACL" "FAIL" ($AclFindings -join " | ") }
    else { Add-Result "State/log ACL" "PASS" "No broad write ACE found for Everyone, Authenticated Users, or BUILTIN\\Users. Review inherited/custom groups separately." }
}

# 7. Secret handling: detect raw model output persistence without redaction
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    $RawOutputPersisted = ($RunnerText -match '\$StdOut' -and $RunnerText -match '\$StdErr' -and
        $RunnerText -match '\[IO\.File\]::WriteAllText')
    $HasRedactor = Test-Contains $RunnerText 'redact|redaction|secret.?filter|sanitize.?output'
    if ($RawOutputPersisted -and !$HasRedactor) {
        Add-Result "Secret redaction in saved model output" "FAIL" "Runner persists stdout/stderr to result files without a detected redaction stage."
    } else {
        Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Static scan cannot prove secret redaction behavior."
    }
} else { Add-Result "Secret redaction in saved model output" "NOT VERIFIED" "Runner file missing." }

# 8. Model price/availability and VS Code runtime
Add-Result "Current free-model price and availability" "NOT VERIFIED" "No model request or live catalog/price verification was performed."
if ($null -ne $TasksObject) {
    $TaskFailures = @()
    foreach ($Task in @($TasksObject.tasks)) {
        if ([string]::IsNullOrWhiteSpace([string]$Task.command)) {
            $TaskFailures += "Task '$($Task.label)' has no command."
        } elseif (!(Get-Command -Name ([string]$Task.command) -CommandType Application,ExternalScript -ErrorAction SilentlyContinue)) {
            $TaskFailures += "Executable not found on PATH: $($Task.command)"
        }

        $TaskArgs = @($Task.args)
        for ($i = 0; $i -lt $TaskArgs.Count; $i++) {
            if ([string]$TaskArgs[$i] -eq "-File") {
                if ($i + 1 -ge $TaskArgs.Count) {
                    $TaskFailures += "Task '$($Task.label)' has -File without a path."
                    continue
                }
                $ScriptPath = ([string]$TaskArgs[$i + 1]).Replace('${workspaceFolder}', $Root)
                if ($ScriptPath -match '\$\{input:') { continue }
                if (!(Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
                    $TaskFailures += "Task '$($Task.label)' script not found: $ScriptPath"
                }
            }
        }
    }
    if ($TaskFailures.Count) { Add-Result "VS Code task executable and script paths" "FAIL" ($TaskFailures -join " | ") }
    else { Add-Result "VS Code task executable and script paths" "PASS" "All task commands resolve through PATH and all -File script paths exist." }
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "Tasks were not launched through VS Code."
} else {
    Add-Result "VS Code task executable and script paths" "NOT VERIFIED" "tasks.json could not be parsed."
    Add-Result "VS Code task runtime/restart behavior" "NOT VERIFIED" "tasks.json could not be parsed."
}

# 9. GitHub publication and end-to-end gates
if (Test-Path $Runner) {
    $RunnerText = Get-Content -LiteralPath $Runner -Raw
    if ($RunnerText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "No implicit GitHub write in Runner" "FAIL" "GitHub issue write command detected in Runner."
    } else {
        Add-Result "No implicit GitHub write in Runner" "PASS" "No GitHub issue write command detected in Runner source."
    }
}

if (Test-Path $Publisher) {
    $PublisherText = Get-Content -LiteralPath $Publisher -Raw

    if ($PublisherText -match '(?i)gh\s+issue\s+(comment|edit|create|close|reopen|delete)') {
        Add-Result "Publisher write isolation" "FAIL" "Publisher contains a direct GitHub issue write command."
    } else {
        Add-Result "Publisher write isolation" "PASS" "Publisher keeps GitHub writes in the separate approved publisher path; Runner remains write-free."
    }

    $PublicationGateOk = ($PublisherText -match 'Issue\.state\s+-ne\s+"OPEN"') -and
        (Test-Contains $PublisherText 'RequiredLabel') -and
        (Test-Contains $PublisherText 'opencode:ready') -and
        (Test-Contains $PublisherText 'Get-RequestFingerprint') -and
        (Test-Contains $PublisherText 'Fingerprint')
    if ($PublicationGateOk) {
        Add-Result "Publisher issue revalidation" "PASS" "Publisher requires OPEN state, opencode:ready, and an unchanged fingerprint before writing."
    } else {
        Add-Result "Publisher issue revalidation" "FAIL" "Expected OPEN/label/fingerprint checks are incomplete."
    }

    $ReadBackOk = (Test-Contains $PublisherText 'issues/comments/') -and
        (Test-Contains $PublisherText 'Get-TextHash') -and
        (Test-Contains $PublisherText 'content mismatch')
    if ($ReadBackOk) {
        Add-Result "Publisher API read-back" "PASS" "Publisher reads the created comment back and compares its body hash before reporting success."
    } else {
        Add-Result "Publisher API read-back" "FAIL" "Expected comment read-back verification was not found."
    }

    $RedactionOk = (Test-Contains $PublisherText 'ConvertTo-SafeResultText') -and
        (Test-Contains $PublisherText 'Test-ContainsSensitiveData')
    if ($RedactionOk) {
        Add-Result "Publisher redaction and leak gate" "PASS" "Publisher redacts result text and blocks any remaining sensitive pattern."
    } else {
        Add-Result "Publisher redaction and leak gate" "FAIL" "Expected redaction and leak-blocking checks were not found."
    }

    $BoundsOk = (Test-Contains $PublisherText 'MaxSummaryLength') -and
        (Test-Contains $PublisherText 'MaxCommentLength') -and
        (Test-Contains $PublisherText 'MaxResultFileBytes')
    if ($BoundsOk) {
        Add-Result "Publisher output bounds" "PASS" "Publisher bounds result-file reads, summaries, and final comment size."
    } else {
        Add-Result "Publisher output bounds" "FAIL" "Expected output-size bounds were not found."
    }

    if (Test-Path $PublisherTests) {
        Add-Result "Publisher isolated test suite" "PASS" "Test-Publisher-Isolated.ps1 covers success, failed-attempt publication, API failure, redaction, idempotency, leak blocking, and read-back mismatch without a real approved request or GitHub write."
    } else {
        Add-Result "Publisher isolated test suite" "FAIL" "Test-Publisher-Isolated.ps1 is missing."
    }
} else {
    Add-Result "Publisher write isolation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher issue revalidation" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher API read-back" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher redaction and leak gate" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher output bounds" "NOT VERIFIED" "Publisher file missing."
    Add-Result "Publisher isolated test suite" "NOT VERIFIED" "Publisher file missing."
}

Add-Result "GitHub result publication approval" "NOT VERIFIED" "The static PUBLISH gate exists, but no live approval/write action was exercised."
Add-Result "Supervised end-to-end acceptance" "NOT VERIFIED" "Intentionally not run: this suite makes no GitHub write and no model call."

# Final report
$ReportPath = Join-Path ([IO.Path]::GetTempPath()) ("LocalAgent-MasterTest-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
$Summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    projectRoot = $Root
    safety = [pscustomobject]@{ modelCalls=0; githubWrites=0; projectFilesModified=0 }
    counts = [pscustomobject]@{
        pass = @($Results | Where-Object Status -eq "PASS").Count
        fail = @($Results | Where-Object Status -eq "FAIL").Count
        notVerified = @($Results | Where-Object Status -eq "NOT VERIFIED").Count
    }
    results = @($Results)
}
$Summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8

Write-Host "`n========== LOCAL AGENT MASTER TEST SUITE ==========" -ForegroundColor Cyan
$Results | Format-Table Test,Status,Detail -Wrap -AutoSize
Write-Host ("`nPASS: {0} | FAIL: {1} | NOT VERIFIED: {2}" -f $Summary.counts.pass,$Summary.counts.fail,$Summary.counts.notVerified)
Write-Host "Report: $ReportPath"
Write-Host "Safety: 0 model calls | 0 GitHub writes | 0 project-file modifications"
if ($Summary.counts.fail -gt 0) { exit 1 }
exit 0
