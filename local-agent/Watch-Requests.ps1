$ErrorActionPreference = "Stop"

# Decode native GitHub CLI output as UTF-8 before parsing JSON.
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom

$repo = "ehsramezani-creator/opencode-actions-lab"
$label = "opencode:ready"
$pollSeconds = 15

. "$PSScriptRoot\Request-State.ps1"

# Windows tray notifications. Informational only; no action buttons.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:NotifyIcon = [System.Windows.Forms.NotifyIcon]::new()
$script:NotifyIcon.Icon = [System.Drawing.SystemIcons]::Information
$script:NotifyIcon.Visible = $true
$script:NotifyIcon.Text = "OpenCode Local Agent"
$script:TerminalWindowName = "OpenCode-Actions-Lab"
$script:TerminalTabIndexes = @{
    "Terminal 2 — Receive" = 1
    "Terminal 3 — Publish" = 2
}
$script:NotificationTargetTabName = "Terminal 2 — Receive"

# A balloon click focuses the matching tab in the dedicated Windows Terminal window.
$script:NotifyIcon.add_BalloonTipClicked({
    try {
        $WtCommand = Get-Command "wt.exe" -ErrorAction Stop
        $WtPath = $WtCommand.Source
        $TargetIndex = [int]$script:TerminalTabIndexes[$script:NotificationTargetTabName]
        & $WtPath -w $script:TerminalWindowName focus-tab -t $TargetIndex
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Could not focus the requested Windows Terminal tab."
        }
    }
    catch {
        Write-Warning "Notification tab activation failed: $($_.Exception.Message)"
    }
})

function Show-AgentNotification {
    param(
        [string]$Title,
        [string]$Message
    )

    try {
        if ($Title -eq "READY FOR SEND") {
            $script:NotificationTargetTabName = "Terminal 2 — Receive"
        }
        elseif ($Title -eq "READY FOR PUBLISH") {
            $script:NotificationTargetTabName = "Terminal 3 — Publish"
        }

        $script:NotifyIcon.BalloonTipTitle = $Title
        $script:NotifyIcon.BalloonTipText = $Message
        $script:NotifyIcon.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Info
        $script:NotifyIcon.ShowBalloonTip(10000)
        return $true
    }
    catch {
        Write-Warning "Notification failed: $($_.Exception.Message)"
        return $false
    }
}

function Show-IssueDetails {
    param([Parameter(Mandatory)]$Issue, [Parameter(Mandatory)][string]$Status)

    $SafeTitle = [regex]::Replace([string]$Issue.title, '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '')
    $SafeBody = [regex]::Replace([string]$Issue.body, '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '')

    Write-Host "`n============================================================" -ForegroundColor Cyan
    Write-Host "$Status — ISSUE #$($Issue.number)" -ForegroundColor Yellow
    Write-Host "Title: $SafeTitle"
    Write-Host "URL: $($Issue.url)"
    Write-Host "State: $($Issue.state)"
    Write-Host "Labels: $((@($Issue.labels | ForEach-Object { $_.name }) -join ', '))"
    Write-Host "`n--- COMPLETE ISSUE BODY (UNTRUSTED) ---"
    Write-Host $SafeBody
    Write-Host "--- END ISSUE BODY ---"
    Write-Host "============================================================"
}


if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "GitHub CLI missing."
}

gh auth status *> $null
if ($LASTEXITCODE -ne 0) { throw "GitHub authentication failed." }

Write-Host "`nPERSISTENT READ-ONLY MONITOR" -ForegroundColor Cyan
Write-Host "No model calls. No execution. No GitHub writes."
Write-Host "All Issue details are displayed here. Receive and Publish terminals only accept Issue numbers."
Write-Host "Press Ctrl+C to stop."
$script:InitialSnapshotShown = $false
$script:LastDisplayedIssueStatus = @{}

while ($true) {
    try {
        $json = gh issue list --repo $repo --state open --label $label `
            --limit 50 --json number,title,body,url,labels,updatedAt

        if ($LASTEXITCODE -ne 0) { throw "GitHub query failed." }

        $issues = @($json | ConvertFrom-Json)

        # Lock only while accessing persistent state.
        Enter-AgentLock | Out-Null
        try {
            $State = Read-AgentState
            $Records = @($State.requests)
            $Changed = $false

            foreach ($issue in $issues) {
                $ShowDetails = -not $script:InitialSnapshotShown
                $DetailStatus = "CURRENT REQUEST"
                $Fingerprint = Get-RequestFingerprint `
                    -Repository $repo `
                    -IssueNumber ([int]$issue.number) `
                    -Title ([string]$issue.title) `
                    -Body ([string]$issue.body)

                $Record = $Records |
                    Where-Object { $_.issueNumber -eq [int]$issue.number } |
                    Select-Object -First 1

                if ($null -eq $Record) {
                    $Record = [pscustomobject]@{
                        issueNumber = [int]$issue.number
                        issueUrl = [string]$issue.url
                        title = [string]$issue.title
                        contentFingerprint = $Fingerprint
                        state = "discovered"
                        firstSeenAtUtc = [DateTime]::UtcNow.ToString("o")
                        lastSeenAtUtc = [DateTime]::UtcNow.ToString("o")
                        lastObservedUpdatedAtUtc = [string]$issue.updatedAt
                        approvalAtUtc = $null
                        attemptId = $null
                    }
                    $Records += $Record
                    $Changed = $true

                    $ShowDetails = $true
                    $DetailStatus = "NEW REQUEST — READY FOR REVIEW"
                }
                else {
                    $Record.lastSeenAtUtc = [DateTime]::UtcNow.ToString("o")

                    if ($Record.contentFingerprint -ne $Fingerprint) {

                        # Watcher is observational: leave running attempts untouched.
                        # Do not invalidate the active attempt while its process is running.
                        if ($Record.state -eq "running") {
                            Write-Host "ISSUE CHANGED WHILE RUNNING — review after completion." -ForegroundColor Yellow
                            Show-IssueDetails -Issue $issue -Status "ISSUE CHANGED WHILE RUNNING — REVIEW AFTER COMPLETION"
                            continue
                        }

                        $Record.contentFingerprint = $Fingerprint
                        $Record.title = [string]$issue.title
                        $Record.issueUrl = [string]$issue.url
                        $Record.lastObservedUpdatedAtUtc = [string]$issue.updatedAt
                        $Record.state = "changed-needs-review"
                        $Record.approvalAtUtc = $null
                        $Record.attemptId = $null

                        foreach ($Property in @(
                            "processId",
                            "processStartTimeUtc",
                            "processPath",
                            "processRegisteredAtUtc"
                        )) {
                            $Record | Add-Member `
                                -NotePropertyName $Property `
                                -NotePropertyValue $null `
                                -Force
                        }

                        $Changed = $true

                        $ShowDetails = $true
                        $DetailStatus = "CHANGED REQUEST — REVIEW REQUIRED"
                    }
                }
                if ($ShowDetails) {
                    Show-IssueDetails -Issue $issue -Status $DetailStatus
                }

                $DisplayStatus = if ($Record.attemptId -and
                    [string]$Record.publishedAttemptId -eq [string]$Record.attemptId) {
                    "published"
                }
                else {
                    [string]$Record.state
                }

                $StatusKey = [string]$issue.number
                if ($script:LastDisplayedIssueStatus[$StatusKey] -ne $DisplayStatus) {
                    Write-Host "ISSUE #$($issue.number) STATUS: $DisplayStatus" -ForegroundColor Cyan
                    $script:LastDisplayedIssueStatus[$StatusKey] = $DisplayStatus
                }

                # READY FOR SEND: notify once per request fingerprint.
                if ($Record.state -in @("discovered", "changed-needs-review") -and
                    $Record.sendReadyNotifiedFingerprint -ne $Record.contentFingerprint) {

                    $Message = "Issue #$($issue.number): $($issue.title)"
                    if ($Message.Length -gt 63) {
                        $Message = $Message.Substring(0, 60) + "..."
                    }

                    if (Show-AgentNotification -Title "READY FOR SEND" -Message $Message) {
                        $Record | Add-Member `
                            -NotePropertyName sendReadyNotifiedFingerprint `
                            -NotePropertyValue $Record.contentFingerprint -Force
                        $Changed = $true
                    }
                }

                # READY FOR PUBLISH: completed results need an artifact.
                # Failed attempts are eligible because Publisher supports
                # its own fallback message when an artifact is absent.
                if ($Record.state -in @("completed", "failed") -and
                    $Record.attemptId -and
                    $Record.publishedAttemptId -ne $Record.attemptId -and
                    $Record.publishReadyNotifiedAttemptId -ne $Record.attemptId) {

                    $ResultFile = Join-Path "$HOME\opencode-actions-lab-logs" `
                        "issue-$($issue.number)-$($Record.attemptId).txt"

                    $ResultReady = (
                        $Record.state -eq "failed" -or
                        (Test-Path $ResultFile -PathType Leaf)
                    )

                    if ($ResultReady) {
                        $Message = "Issue #$($issue.number): $($issue.title)"
                        if ($Message.Length -gt 63) {
                            $Message = $Message.Substring(0, 60) + "..."
                        }

                        if (Show-AgentNotification -Title "READY FOR PUBLISH" -Message $Message) {
                            $Record | Add-Member `
                                -NotePropertyName publishReadyNotifiedAttemptId `
                                -NotePropertyValue $Record.attemptId -Force
                            $Changed = $true
                        }
                    }
                }
            }

            if ($Changed -or !(Test-Path $StateFile)) {
                Save-AgentState -State ([pscustomobject]@{ requests = @($Records) })
            }
            $script:InitialSnapshotShown = $true
        }
        finally {
            Exit-AgentLock
        }
    }
    catch {
        Write-Warning $_.Exception.Message
        Exit-AgentLock
    }

    for ($Tick = 0; $Tick -lt ($pollSeconds * 10); $Tick++) {
        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 100
    }
}

