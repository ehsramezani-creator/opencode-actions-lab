$ErrorActionPreference = "Stop"
$ExpectedRepo = "ehsramezani-creator/opencode-actions-lab"
$RepoPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..")).TrimEnd("\")
$RunnerScript = Join-Path $PSScriptRoot "Invoke-ApprovedRequest.ps1"
$OpenCodeCli = Join-Path $env:APPDATA "ai.opencode.desktop\cli\2.5.1-x64\opencode-cli.exe"
if (!(Test-Path -LiteralPath $RunnerScript -PathType Leaf)) { throw "Runner script missing: $RunnerScript" }
$GitRoot = git -C $RepoPath rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0 -or [IO.Path]::GetFullPath($GitRoot.Trim()).TrimEnd("\") -ine $RepoPath) { throw "Repository validation failed." }
$Branch = (git -C $RepoPath branch --show-current).Trim()
if ($LASTEXITCODE -ne 0 -or $Branch -cne "mini") { throw "Expected branch 'mini'; found '$Branch'. Stop and review the clone." }
$Origin = (git -C $RepoPath remote get-url origin).Trim()
if ($LASTEXITCODE -ne 0 -or $Origin -notin @("https://github.com/$ExpectedRepo.git","https://github.com/$ExpectedRepo","git@github.com:$ExpectedRepo.git")) { throw "Git origin validation failed." }
Write-Host ""; Write-Host "=== ONCE-PER-DAY STARTUP CHECKS ===" -ForegroundColor Cyan
Write-Host "Repository: $RepoPath"; Write-Host "Branch: $Branch"; Write-Host "Origin: $Origin"
Write-Host ""; Write-Host "Working-tree status (review and preserve all local changes):" -ForegroundColor Yellow
git -C $RepoPath status --short
if ($LASTEXITCODE -ne 0) { throw "Git status check failed." }
if (!(Test-Path -LiteralPath $OpenCodeCli -PathType Leaf)) { throw "OpenCode CLI missing: $OpenCodeCli" }
Write-Host ""; Write-Host "=== AVAILABLE OPENCODE MODELS ===" -ForegroundColor Cyan
& $OpenCodeCli models
if ($LASTEXITCODE -ne 0) { throw "OpenCode model listing failed." }
Write-Host ""; Write-Host "Confirm that opencode/deepseek-v4.1-flash-free is listed." -ForegroundColor Yellow
Write-Host "Model listing does not prove current account access, quota, pricing, or retention terms."
Write-Host "Before the first model run today, verify those conditions. No model fallback is allowed."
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
