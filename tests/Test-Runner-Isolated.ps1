$RepoRoot = Split-Path -Parent $PSScriptRoot
$ErrorActionPreference = "Stop"

$Root = Join-Path $env:TEMP ("LocalAgent-Test-" + [guid]::NewGuid())
$Repo = Join-Path $Root "repo"
$Agent = Join-Path $Root "agent"
$StateDir = Join-Path $Root "state"
$Logs = Join-Path $Root "logs"
$Results = @()

New-Item -ItemType Directory -Force -Path $Repo,$Agent,$StateDir,$Logs | Out-Null

try {
    $SourceFile = Join-Path $RepoRoot "local-agent\Invoke-ApprovedRequest.ps1"
    $StateFile = Join-Path $RepoRoot "local-agent\Request-State.ps1"

    if (!(Test-Path $SourceFile) -or !(Test-Path $StateFile)) {
        throw "Source files missing."
    }

    $Runner = Get-Content -LiteralPath $SourceFile -Raw
    $StateCode = Get-Content -LiteralPath $StateFile -Raw

    $StateCode = $StateCode.Replace(
        '$StateDirectory = Join-Path $HOME "opencode-actions-lab-state"',
        ('$StateDirectory = "' + $StateDir + '"')
    )

    $Runner = $Runner.Replace(
        '. "$Root\Request-State.ps1"',
        ('. "' + (Join-Path $Agent "Request-State.ps1") + '"')
    )

    $Runner = [regex]::Replace(
        $Runner,
        '(?m)^\$RepoPath = .*$',
        ('$RepoPath = "' + $Repo + '"')
    )

    $Runner = [regex]::Replace(
        $Runner,
        '(?m)^\$OpenCodeCli = .*$',
        '$OpenCodeCli = $env:ComSpec'
    )

    $Runner = [regex]::Replace(
        $Runner,
        '(?m)^\$LogDir = .*$',
        ('$LogDir = "' + $Logs + '"')
    )

    $Runner = $Runner.Replace('$TimeoutSeconds = 900', '$TimeoutSeconds = 2')

    $Start = $Runner.IndexOf('    foreach ($Argument in @(')
    $End = $Runner.IndexOf('    $Process = [System.Diagnostics.Process]::new()', $Start)

    if ($Start -lt 0 -or $End -le $Start) {
        throw "Process block boundaries not found."
    }

    $Replacement = @(
        '    $StartInfo.ArgumentList.Add("/c")'
        '    $StartInfo.ArgumentList.Add($env:LOCAL_AGENT_TEST_COMMAND)'
        ''
    ) -join "`r`n"

    $Runner = $Runner.Substring(0, $Start) + $Replacement + $Runner.Substring($End)

    Set-Content -LiteralPath (Join-Path $Agent "Request-State.ps1") -Value $StateCode -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $Agent "Invoke-ApprovedRequest.ps1") -Value $Runner -Encoding UTF8

    $SecurityStub = @'
param([string]$RepoPath, [string]$OpenCodeCli)
Write-Output "SECURITY_PREFLIGHT=PASS (isolated test stub)"
'@
    Set-Content -LiteralPath (Join-Path $Agent "Test-OpenCodeSecurity.ps1") -Value $SecurityStub -Encoding UTF8

    git -C $Repo init -q
    if ($LASTEXITCODE -ne 0) { throw "Temporary git init failed." }

    git -C $Repo remote add origin "https://github.com/ehsramezani-creator/opencode-actions-lab.git"
    if ($LASTEXITCODE -ne 0) { throw "Temporary git remote setup failed." }

    function global:gh {
        $global:LASTEXITCODE = 0
        return $global:MockIssueJson
    }

    function global:Read-Host {
        param([string]$Prompt)
        return "SEND"
    }

    foreach ($Mode in @("success","failure","timeout")) {
        $IssueNumber = Get-Random -Minimum 900000 -Maximum 999999

        $global:MockIssueJson = [ordered]@{
            number = $IssueNumber
            title = "Isolated runner test"
            body = "Synthetic test only."
            url = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$IssueNumber"
            state = "OPEN"
            labels = @(@{ name = "opencode:ready" })
        } | ConvertTo-Json -Depth 5 -Compress

        $env:LOCAL_AGENT_TEST_COMMAND = switch ($Mode) {
            "success" { "echo TEST-OUTPUT & exit /b 0" }
            "failure" { "echo TEST-ERROR 1>&2 & exit /b 7" }
            "timeout" { "ping -n 15 127.0.0.1 > nul" }
        }

        $Outcome = "no-state"

        try {
            & (Join-Path $Agent "Invoke-ApprovedRequest.ps1") -IssueNumber $IssueNumber
        }
        catch {
            Write-Host "$Mode exception: $($_.Exception.Message)"
        }

        $StatePath = Join-Path $StateDir "requests.json"

        if (Test-Path $StatePath) {
            $Data = Get-Content $StatePath -Raw | ConvertFrom-Json
            $Record = $Data.requests | Where-Object { $_.issueNumber -eq $IssueNumber }
            if ($Record) { $Outcome = $Record.state }
        }

        $Expected = if ($Mode -eq "success") { "completed" } else { "failed" }

        $Results += [pscustomobject]@{
            Test = $Mode
            Expected = $Expected
            Actual = $Outcome
            Result = if ($Outcome -eq $Expected) { "PASS" } else { "FAIL" }
        }
    }

    $Results | Format-Table -AutoSize

    if (@($Results | Where-Object Result -ne "PASS").Count -gt 0) {
        throw "ISOLATED RUNNER TEST FAILED"
    }

    Write-Host "ALL THREE TESTS PASSED" -ForegroundColor Green
}
finally {
    Remove-Item Function:\gh,Function:\Read-Host -ErrorAction SilentlyContinue
    Remove-Item Env:LOCAL_AGENT_TEST_COMMAND -ErrorAction SilentlyContinue
    Remove-Item $Root -Recurse -Force -ErrorAction SilentlyContinue
}

