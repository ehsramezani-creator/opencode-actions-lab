# OpenCode Actions Lab - Local request monitor
# Stage 1: read-only GitHub issue polling. This script NEVER runs issue content,
# invokes OpenCode, calls an AI model, or modifies local project files.

$ErrorActionPreference = "Stop"
$repo = "ehsramezani-creator/opencode-actions-lab"
$label = "opencode:ready"
$pollSeconds = 15

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "GitHub CLI (gh) is not installed or not on PATH."
}

gh auth status | Out-Host
if ($LASTEXITCODE -ne 0) {
    throw "GitHub CLI is not authenticated. Run: gh auth login"
}

Write-Host ""
Write-Host "OpenCode Local Agent - READ-ONLY MONITOR" -ForegroundColor Cyan
Write-Host "Repository : $repo"
Write-Host "Queue label: $label"
Write-Host "Polling    : every $pollSeconds seconds"
Write-Host "No model calls. No OpenCode calls. No file writes."
Write-Host "Press Ctrl+C to stop."
Write-Host ""

$seen = @{}
while ($true) {
    try {
        $json = gh issue list --repo $repo --state open --label $label --limit 50 --json number,title,body,url,labels
        if ($LASTEXITCODE -ne 0) { throw "gh issue list failed." }
        $issues = @($json | ConvertFrom-Json)

        foreach ($issue in $issues) {
            $key = [string]$issue.number
            if (-not $seen.ContainsKey($key)) {
                $seen[$key] = $true
                Write-Host ""
                Write-Host "============================================" -ForegroundColor DarkCyan
                Write-Host "REQUEST #$($issue.number): $($issue.title)" -ForegroundColor Yellow
                Write-Host $issue.url
                Write-Host "--------------------------------------------"
                Write-Host ([string]$issue.body)
                Write-Host "============================================"
                Write-Host "Displayed only. Nothing has been approved or executed." -ForegroundColor Green
            }
        }
    }
    catch {
        Write-Warning $_.Exception.Message
    }

    Start-Sleep -Seconds $pollSeconds
}
