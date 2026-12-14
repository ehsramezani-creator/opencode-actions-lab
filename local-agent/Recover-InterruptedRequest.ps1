param(
    [Parameter(Mandatory)]
    [int]$IssueNumber
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "Request-State.ps1")

Enter-AgentLock | Out-Null
try {
    $State = Read-AgentState
    $Records = @($State.requests)
    $Record = $Records | Where-Object {
        $_.issueNumber -eq $IssueNumber
    } | Select-Object -First 1

    if (!$Record -or $Record.state -ne "running") {
        throw "Running attempt not found."
    }

    $AttemptId = [string]$Record.attemptId
    $ProcessId = [int]$Record.processId
    $ExpectedStartText = [string]$Record.processStartTimeUtc
    $ExpectedPath = [string]$Record.processPath
}
finally { Exit-AgentLock }

if (!$AttemptId -or $ProcessId -le 0 -or !$ExpectedStartText -or !$ExpectedPath) {
    throw "Incomplete process identity. Manual investigation required."
}

$ExpectedStart = [DateTime]::Parse(
    $ExpectedStartText,
    [Globalization.CultureInfo]::InvariantCulture
).ToUniversalTime()

function Test-OriginalProcess {
    try {
        $Live = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
        if (!$Live) { return $false }

        if (!$Live.Path -or !$Live.StartTime) {
            throw "Cannot verify process identity."
        }

        $PathMatches = [string]::Equals(
            [IO.Path]::GetFullPath($Live.Path),
            [IO.Path]::GetFullPath($ExpectedPath),
            [StringComparison]::OrdinalIgnoreCase
        )

        $ActualStart = $Live.StartTime.ToUniversalTime()
        $TimeMatches = ($ActualStart.Ticks -eq $ExpectedStart.Ticks)

        return ($PathMatches -and $TimeMatches)
    }
    catch {
        throw "Process identity verification failed: $($_.Exception.Message)"
    }
}

if (Test-OriginalProcess) {
    throw "Original OpenCode process is still active."
}

$Confirmation = Read-Host "Type exact RECOVER to continue"
if ($Confirmation -cne "RECOVER") {
    throw "Recovery cancelled."
}

Enter-AgentLock | Out-Null
try {
    $State = Read-AgentState
    $Records = @($State.requests)
    $Record = $Records | Where-Object {
        $_.issueNumber -eq $IssueNumber
    } | Select-Object -First 1

    if (!$Record -or $Record.state -ne "running" -or
        $Record.attemptId -ne $AttemptId) {
        throw "Attempt changed. Recovery refused."
    }

    if (Test-OriginalProcess) {
        throw "Original OpenCode process is still active."
    }

    if ($null -eq $Record.attemptHistory) {
        $Record | Add-Member -NotePropertyName attemptHistory -NotePropertyValue @() -Force
    }

    $Record.attemptHistory = @($Record.attemptHistory) + @(
        [pscustomobject]@{
            attemptId = $AttemptId
            previousState = "running"
            processId = $ProcessId
            processStartTimeUtc = $ExpectedStartText
            interruptedAtUtc = [DateTime]::UtcNow.ToString("o")
        }
    )

    $Record.state = "interrupted-needs-review"
    $Record | Add-Member -NotePropertyName recoveryAtUtc `
        -NotePropertyValue ([DateTime]::UtcNow.ToString("o")) -Force

    Save-AgentState -State ([pscustomobject]@{ requests = @($Records) })
}
finally { Exit-AgentLock }

Write-Host "RECOVERY: PASS" -ForegroundColor Green
Write-Host "State: interrupted-needs-review"
Write-Host "MODEL CALL: NONE"
Write-Host "GITHUB WRITE: NONE"
