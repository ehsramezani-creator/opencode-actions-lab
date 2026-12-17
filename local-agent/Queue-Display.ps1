param(
    [Parameter(Mandatory)][ValidateSet("Receive", "Publish")][string]$Queue,
    [Parameter(Mandatory)][string]$PromptText
)
$ErrorActionPreference = "Stop"
$StateFile = Join-Path (Join-Path $HOME "opencode-actions-lab-state") "requests.json"
$LogDirectory = Join-Path $HOME "opencode-actions-lab-logs"
$RefreshSeconds = 60

function Get-QueueItems {
    if (!(Test-Path -LiteralPath $StateFile -PathType Leaf)) { return @() }
    $State = $null
    for ($Attempt = 0; $Attempt -lt 3; $Attempt++) {
        try {
            $Raw = [IO.File]::ReadAllText($StateFile)
            $State = $Raw | ConvertFrom-Json
            break
        }
        catch {
            if ($Attempt -eq 2) { throw }
            Start-Sleep -Milliseconds 100
        }
    }
    $Items = @()
    foreach ($Record in @($State.requests)) {
        $IssueNumber = 0
        if (![int]::TryParse([string]$Record.issueNumber, [ref]$IssueNumber) -or $IssueNumber -le 0) { continue }
        $RecordState = [string]$Record.state
        $AttemptId = [string]$Record.attemptId
        if ($Queue -eq "Receive") {
            if ($RecordState -notin @("discovered", "changed-needs-review")) { continue }
        }
        else {
            if ($RecordState -notin @("completed", "failed") -or [string]::IsNullOrWhiteSpace($AttemptId) -or [string]$Record.publishedAttemptId -eq $AttemptId) { continue }
            $ResultFile = Join-Path $LogDirectory "issue-$IssueNumber-$AttemptId.txt"
            if ($RecordState -eq "completed" -and !(Test-Path -LiteralPath $ResultFile -PathType Leaf)) { continue }
        }
        $Title = [regex]::Replace([string]$Record.title, '[\x00-\x1F\x7F]', ' ')
        if ($Title.Length -gt 72) { $Title = $Title.Substring(0, 69) + "..." }
        $Items += [pscustomobject]@{ IssueNumber = $IssueNumber; State = $RecordState; Title = $Title }
    }
    return @($Items | Sort-Object IssueNumber -Unique)
}

function Show-QueueScreen {
    param([string]$TypedText)
    Clear-Host
    if ($Queue -eq "Receive") {
        Write-Host "=== TERMINAL 2 — RECEIVE ===" -ForegroundColor Green
        Write-Host "Ready for review / Runner:"
    }
    else {
        Write-Host "=== TERMINAL 3 — PUBLISH ===" -ForegroundColor Green
        Write-Host "Completed results awaiting publication:"
    }
    try {
        $Items = @(Get-QueueItems)
        if ($Items.Count -eq 0) { Write-Host "  (none)" }
        else {
            foreach ($Item in $Items) { Write-Host ("  #{0} [{1}] {2}" -f $Item.IssueNumber, $Item.State, $Item.Title) }
        }
    }
    catch { Write-Host "  Queue could not be read: $($_.Exception.Message)" -ForegroundColor Yellow }
    Write-Host ""
    Write-Host ("Last refreshed: {0}" -f (Get-Date -Format "HH:mm:ss")) -ForegroundColor DarkGray
    Write-Host "Type an Issue number, or Q to quit."
    Write-Host -NoNewline ($PromptText + " " + $TypedText)
}

function Wait-ForQueueRefresh {
    Write-Host ""
    Write-Host "Runner/Publisher output is preserved. Press N to refresh the queue, or Q to quit." -ForegroundColor Cyan
    while ($true) {
        $Key = [Console]::ReadKey($true)
        if ($Key.KeyChar -match '^(?i:n)
    param([Parameter(Mandatory)][string]$PromptText)
    $Buffer = ""
    $LastRefresh = [DateTime]::UtcNow
    Show-QueueScreen -TypedText $Buffer
    while ($true) {
        if ([Console]::KeyAvailable) {
            $Key = [Console]::ReadKey($true)
            if ($Key.Key -eq [ConsoleKey]::Enter) { Write-Host ""; return $Buffer }
            elseif ($Key.Key -eq [ConsoleKey]::Backspace) {
                if ($Buffer.Length -gt 0) {
                    $Buffer = $Buffer.Substring(0, $Buffer.Length - 1)
                    Write-Host ([char]8 + " " + [char]8) -NoNewline
                }
            }
            elseif (-not [char]::IsControl($Key.KeyChar)) {
                $Buffer += $Key.KeyChar
                Write-Host $Key.KeyChar -NoNewline
            }
        }
        if (([DateTime]::UtcNow - $LastRefresh).TotalSeconds -ge $RefreshSeconds) {
            Show-QueueScreen -TypedText $Buffer
            $LastRefresh = [DateTime]::UtcNow
        }
        Start-Sleep -Milliseconds 100
    }
}
) {
            Write-Host "N"
            return $true
        }
        if ($Key.KeyChar -match '^(?i:q)
    param([Parameter(Mandatory)][string]$PromptText)
    $Buffer = ""
    $LastRefresh = [DateTime]::UtcNow
    Show-QueueScreen -TypedText $Buffer
    while ($true) {
        if ([Console]::KeyAvailable) {
            $Key = [Console]::ReadKey($true)
            if ($Key.Key -eq [ConsoleKey]::Enter) { Write-Host ""; return $Buffer }
            elseif ($Key.Key -eq [ConsoleKey]::Backspace) {
                if ($Buffer.Length -gt 0) {
                    $Buffer = $Buffer.Substring(0, $Buffer.Length - 1)
                    Write-Host ([char]8 + " " + [char]8) -NoNewline
                }
            }
            elseif (-not [char]::IsControl($Key.KeyChar)) {
                $Buffer += $Key.KeyChar
                Write-Host $Key.KeyChar -NoNewline
            }
        }
        if (([DateTime]::UtcNow - $LastRefresh).TotalSeconds -ge $RefreshSeconds) {
            Show-QueueScreen -TypedText $Buffer
            $LastRefresh = [DateTime]::UtcNow
        }
        Start-Sleep -Milliseconds 100
    }
}
) {
            Write-Host "Q"
            return $false
        }
    }
}

function Read-QueueInput {
    param([Parameter(Mandatory)][string]$PromptText)
    $Buffer = ""
    $LastRefresh = [DateTime]::UtcNow
    Show-QueueScreen -TypedText $Buffer
    while ($true) {
        if ([Console]::KeyAvailable) {
            $Key = [Console]::ReadKey($true)
            if ($Key.Key -eq [ConsoleKey]::Enter) { Write-Host ""; return $Buffer }
            elseif ($Key.Key -eq [ConsoleKey]::Backspace) {
                if ($Buffer.Length -gt 0) {
                    $Buffer = $Buffer.Substring(0, $Buffer.Length - 1)
                    Write-Host ([char]8 + " " + [char]8) -NoNewline
                }
            }
            elseif (-not [char]::IsControl($Key.KeyChar)) {
                $Buffer += $Key.KeyChar
                Write-Host $Key.KeyChar -NoNewline
            }
        }
        if (([DateTime]::UtcNow - $LastRefresh).TotalSeconds -ge $RefreshSeconds) {
            Show-QueueScreen -TypedText $Buffer
            $LastRefresh = [DateTime]::UtcNow
        }
        Start-Sleep -Milliseconds 100
    }
}
