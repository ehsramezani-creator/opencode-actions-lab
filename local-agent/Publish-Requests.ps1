$ErrorActionPreference = "Stop"
$PublisherScript = Join-Path $PSScriptRoot "Publish-ExecutionResult.ps1"
$QueueDisplay = Join-Path $PSScriptRoot "Queue-Display.ps1"
if (!(Test-Path -LiteralPath $PublisherScript -PathType Leaf)) { throw "Publisher script missing: $PublisherScript" }
if (!(Test-Path -LiteralPath $QueueDisplay -PathType Leaf)) { throw "Queue display helper missing: $QueueDisplay" }
. $QueueDisplay -Queue Publish -PromptText "Completed Issue number to PUBLISH (Q to quit):"
Write-Host ""
Write-Host "=== TERMINAL 3 — PUBLISH ===" -ForegroundColor Green
Write-Host "Only completed/failed attempts not yet published are listed."
Write-Host "Queue refreshes every 60 seconds while waiting. PUBLISH approval remains manual."
while ($true) {
    $InputNumber = Read-QueueInput -PromptText "Completed Issue number to PUBLISH (Q to quit):"
    if ($InputNumber -match '^(?i:q|quit)$') { Write-Host "Publish loop stopped. No GitHub write was made by this action."; break }
    $IssueNumber = 0
    if (![int]::TryParse($InputNumber, [ref]$IssueNumber) -or $IssueNumber -le 0) {
        Write-Warning "Enter a positive numeric GitHub Issue number, or Q to quit."
        continue
    }
    Write-Host "Starting Publisher for Issue #$IssueNumber." -ForegroundColor Cyan
    $PublisherFailed = $false
    try {
        & $PublisherScript -IssueNumber $IssueNumber
        Write-Host "Publisher returned for Issue #$IssueNumber." -ForegroundColor Green
    }
    catch {
        Write-Error -ErrorAction Continue "Publisher failed for Issue #$($IssueNumber): $($_.Exception.Message)"
        Write-Warning "Terminal 3 will stop after this pause. Investigate first to prevent an accidental duplicate comment."
        $PublisherFailed = $true
    }
    if (-not (Wait-ForQueueRefresh)) {
        Write-Host "Publish loop stopped."
        break
    }
    if ($PublisherFailed) {
        Write-Warning "Terminal 3 stopped after the Publisher error. Restart only after investigating the publication state."
        break
    }
}
