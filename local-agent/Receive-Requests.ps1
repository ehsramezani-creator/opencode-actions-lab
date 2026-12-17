$ErrorActionPreference = "Stop"
$RunnerScript = Join-Path $PSScriptRoot "Invoke-ApprovedRequest.ps1"
if (!(Test-Path -LiteralPath $RunnerScript -PathType Leaf)) { throw "Runner script missing: $RunnerScript" }
Write-Host ""; Write-Host "=== TERMINAL 2 — RECEIVE ===" -ForegroundColor Green
Write-Host "Issue details are shown only in Terminal 1 — Watcher."
Write-Host "Enter an Issue number when ready. Type Q to stop this receiver."
while ($true) {
    $InputNumber = Read-Host "Issue number to SEND (Q to quit)"
    if ($InputNumber -match '^(?i:q|quit)$') { Write-Host "Receive loop stopped."; break }
    $IssueNumber = 0
    if (![int]::TryParse($InputNumber, [ref]$IssueNumber) -or $IssueNumber -le 0) { Write-Warning "Enter a positive numeric GitHub Issue number, or Q to quit."; continue }
    Write-Host "Starting Runner for Issue #$IssueNumber. Review its details in Terminal 1 before entering SEND." -ForegroundColor Cyan
    try {
        & $RunnerScript -IssueNumber $IssueNumber -HideIssueDetails
        Write-Host "Runner returned for Issue #$IssueNumber. Receiver is ready for another number." -ForegroundColor Green
    }
    catch {
        Write-Error -ErrorAction Continue "Runner failed for Issue #${IssueNumber}: $($_.Exception.Message)"
        Write-Host "Receiver remains active. Investigate the error before submitting another Issue." -ForegroundColor Yellow
    }
}
