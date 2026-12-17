$ErrorActionPreference = "Stop"
$PublisherScript = Join-Path $PSScriptRoot "Publish-ExecutionResult.ps1"
if (!(Test-Path -LiteralPath $PublisherScript -PathType Leaf)) { throw "Publisher script missing: $PublisherScript" }
Write-Host ""; Write-Host "=== TERMINAL 3 — PUBLISH ===" -ForegroundColor Green
Write-Host "Enter only an Issue number whose execution result is ready and has been reviewed."
Write-Host "The Publisher shows its redacted publication summary and requests exact PUBLISH approval."
Write-Host "Type Q to stop this publisher receiver."
while ($true) {
    $InputNumber = Read-Host "Completed Issue number to PUBLISH (Q to quit)"
    if ($InputNumber -match '^(?i:q|quit)$') { Write-Host "Publish loop stopped. No GitHub write was made by this action."; break }
    $IssueNumber = 0
    if (![int]::TryParse($InputNumber, [ref]$IssueNumber) -or $IssueNumber -le 0) { Write-Warning "Enter a positive numeric GitHub Issue number, or Q to quit."; continue }
    Write-Host "Starting Publisher for Issue #$IssueNumber." -ForegroundColor Cyan
    try {
        & $PublisherScript -IssueNumber $IssueNumber
        Write-Host "Publisher returned for Issue #$IssueNumber. Waiting for another number." -ForegroundColor Green
    }
    catch {
        Write-Error -ErrorAction Continue "Publisher failed for Issue #${IssueNumber}: $($_.Exception.Message)"
        Write-Warning "Stopping Terminal 3 after a Publisher error. Investigate first to prevent an accidental duplicate comment."
        break
    }
}
