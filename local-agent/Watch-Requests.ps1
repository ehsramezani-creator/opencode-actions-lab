$ErrorActionPreference = "Stop"

# Decode native GitHub CLI output as UTF-8 before parsing JSON.
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom

$repo = "ehsramezani-creator/opencode-actions-lab"
$label = "opencode:ready"
$pollSeconds = 15

. "$PSScriptRoot\Request-State.ps1"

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
$script:LastReviewSnapshotSignature = $null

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
                }
                else {
                    $Record.lastSeenAtUtc = [DateTime]::UtcNow.ToString("o")

                    if ($Record.contentFingerprint -ne $Fingerprint) {

                        # Watcher is observational: leave running attempts untouched.
                        # Do not invalidate the active attempt while its process is running.
                        if ($Record.state -eq "running") {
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
                    }
                }
            }

            if ($Changed -or !(Test-Path $StateFile)) {
                Save-AgentState -State ([pscustomobject]@{ requests = @($Records) })
            }

            # Build a current review-only snapshot. Running/completed/failed/
            # published Issues stay monitored but never remain in this display.
            $PendingDisplay = @(
                foreach ($PendingIssue in $issues) {
                    $PendingRecord = $Records |
                        Where-Object { $_.issueNumber -eq [int]$PendingIssue.number } |
                        Select-Object -First 1

                    if ($PendingRecord -and
                        $PendingRecord.state -in @("discovered", "changed-needs-review")) {
                        [pscustomobject]@{
                            Issue = $PendingIssue
                            Status = if ($PendingRecord.state -eq "discovered") {
                                "NEW REQUEST — READY FOR REVIEW"
                            }
                            else {
                                "CHANGED REQUEST — REVIEW REQUIRED"
                            }
                            Fingerprint = [string]$PendingRecord.contentFingerprint
                        }
                    }
                }
            )

            $SnapshotSignature = (@(
                $PendingDisplay | ForEach-Object {
                    "$($_.Issue.number)|$($_.Status)|$($_.Fingerprint)"
                }
            ) -join "`n")

            if ($SnapshotSignature -ne $script:LastReviewSnapshotSignature) {
                Clear-Host
                Write-Host "PERSISTENT READ-ONLY MONITOR" -ForegroundColor Cyan
                Write-Host "No model calls. No execution. No GitHub writes."
                Write-Host "CURRENT REVIEW QUEUE — only Issues awaiting SEND are shown."
                Write-Host "The display refreshes when this queue changes. Press Ctrl+C to stop."

                if ($PendingDisplay.Count -eq 0) {
                    Write-Host "`nNo Issues are currently awaiting review." -ForegroundColor DarkGray
                }
                else {
                    foreach ($PendingItem in $PendingDisplay) {
                        Show-IssueDetails -Issue $PendingItem.Issue -Status $PendingItem.Status
                    }
                }

                $script:LastReviewSnapshotSignature = $SnapshotSignature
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

