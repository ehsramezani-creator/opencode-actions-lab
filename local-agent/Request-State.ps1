$ErrorActionPreference = "Stop"

$StateDirectory = Join-Path $HOME "opencode-actions-lab-state"
$StateFile = Join-Path $StateDirectory "requests.json"
$LockFile = Join-Path $StateDirectory "agent.lock"

function Get-RequestFingerprint {
    param(
        [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body
    )

    $Data = "$Repository`n$IssueNumber`n$Title`n$Body"
    $Bytes = [Text.Encoding]::UTF8.GetBytes($Data)
    $Hash = [Security.Cryptography.SHA256]::HashData($Bytes)
    return [Convert]::ToHexString($Hash).ToLowerInvariant()
}

function Enter-AgentLock {
    New-Item -ItemType Directory -Path $StateDirectory -Force | Out-Null

    try {
        $script:AgentLock = [IO.File]::Open(
            $LockFile,
            [IO.FileMode]::OpenOrCreate,
            [IO.FileAccess]::ReadWrite,
            [IO.FileShare]::None
        )
        return $true
    }
    catch {
        throw "Another Local Agent process is active. Execution stopped."
    }
}

function Exit-AgentLock {
    if ($script:AgentLock) {
        $script:AgentLock.Dispose()
        $script:AgentLock = $null
    }
}

function Stop-RegisteredRequestProcess {
    param(
        [Parameter(Mandatory)]$Record
    )

    if ($null -eq $Record.processId) {
        return "NotRegistered"
    }

    $ProcessId = [int]$Record.processId

    if ($ProcessId -le 0 -or
        [string]::IsNullOrWhiteSpace([string]$Record.processStartTimeUtc) -or
        [string]::IsNullOrWhiteSpace([string]$Record.processPath)) {
        throw "Incomplete process identity. Refusing to terminate any process."
    }

    $Process = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue

    if ($null -eq $Process) {
        return "AlreadyExited"
    }

    try {
        $ActualStart = $Process.StartTime.ToUniversalTime()
        $ExpectedStart = [DateTime]::Parse(
            [string]$Record.processStartTimeUtc
        ).ToUniversalTime()

        if ($ActualStart.Ticks -ne $ExpectedStart.Ticks) {
            throw "PID identity mismatch. Refusing to terminate process."
        }

        $ActualPath = [IO.Path]::GetFullPath([string]$Process.Path)
        $ExpectedPath = [IO.Path]::GetFullPath([string]$Record.processPath)

        if (![string]::Equals(
            $ActualPath,
            $ExpectedPath,
            [StringComparison]::OrdinalIgnoreCase
        )) {
            throw "Process executable path mismatch. Refusing to terminate process."
        }

        if (!$Process.HasExited) {
            $Process.Kill($true)

            if (!$Process.WaitForExit(10000)) {
                throw "Registered process did not exit within 10 seconds."
            }
        }

        return "Stopped"
    }
    finally {
        $Process.Dispose()
    }
}
function Read-AgentState {
    if (-not (Test-Path $StateFile)) {
        return [pscustomobject]@{ requests = @() }
    }

    $State = Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json

    if ($null -eq $State.requests) {
        throw "Invalid persistent request state."
    }

    return $State
}

function Save-AgentState {
    param([Parameter(Mandatory)]$State)

    New-Item -ItemType Directory -Path $StateDirectory -Force | Out-Null
    $TempFile = "$StateFile.tmp"

    $Json = $State | ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText(
        $TempFile,
        $Json,
        [Text.UTF8Encoding]::new($false)
    )

    Move-Item -LiteralPath $TempFile -Destination $StateFile -Force
}

