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

function Show-AgentNotification {
    param(
        [string]$Title,
        [string]$Message
    )

    try {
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


if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "GitHub CLI missing."
}

gh auth status | Out-Host
if ($LASTEXITCODE -ne 0) { throw "GitHub authentication failed." }

Write-Host "`nPERSISTENT READ-ONLY MONITOR" -ForegroundColor Cyan
Write-Host "No model calls. No execution. No GitHub writes."
Write-Host "Press Ctrl+C to stop."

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

                    Write-Host "`nNEW REQUEST #$($issue.number)" -ForegroundColor Yellow
                    Write-Host $issue.title
                    Write-Host $issue.url
                    Write-Host ([string]$issue.body)
                }
                else {
                    $Record.lastSeenAtUtc = [DateTime]::UtcNow.ToString("o")

                    if ($Record.contentFingerprint -ne $Fingerprint) {

                        # Watcher is observational: leave running attempts untouched.
                        # Do not invalidate the active attempt while its process is running.
                        if ($Record.state -eq "running") {
                            Write-Host "ISSUE CHANGED WHILE RUNNING — review after completion." -ForegroundColor Yellow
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

                        Write-Host "`nCHANGED REQUEST #$($issue.number) — REVIEW REQUIRED" -ForegroundColor Red
                        Write-Host $issue.title
                        Write-Host $issue.url
                        Write-Host ([string]$issue.body)
                    }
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
        }
        finally {
            Exit-AgentLock
        }
    }
    catch {
        Write-Warning $_.Exception.Message
        Exit-AgentLock
    }

    Start-Sleep -Seconds $pollSeconds
}

