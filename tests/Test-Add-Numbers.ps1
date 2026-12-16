$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$Script = Join-Path $Root "examples\Add-Numbers.ps1"
$Results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param(
        [string]$Test,
        [ValidateSet("PASS", "FAIL")][string]$Result,
        [string]$Detail
    )
    $Results.Add([pscustomobject]@{
        Test = $Test
        Result = $Result
        Detail = $Detail
    })
}

function Invoke-Program {
    param(
        [string[]]$InputLines = @()
    )

    $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $StartInfo.FileName = (Get-Process -Id $PID).Path
    $StartInfo.ArgumentList.Add("-NoProfile")
    $StartInfo.ArgumentList.Add("-File")
    $StartInfo.ArgumentList.Add($Script)
    $StartInfo.RedirectStandardInput = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true
    $StartInfo.UseShellExecute = $false
    $StartInfo.CreateNoWindow = $true

    $Process = [System.Diagnostics.Process]::new()
    $Process.StartInfo = $StartInfo
    [void]$Process.Start()

    foreach ($Line in $InputLines) {
        $Process.StandardInput.WriteLine($Line)
    }
    $Process.StandardInput.Close()

    $StdErrTask = $Process.StandardError.ReadToEndAsync()
    $StdOut = $Process.StandardOutput.ReadToEnd()
    $Process.WaitForExit()
    $StdErr = $StdErrTask.GetAwaiter().GetResult()
    $ExitCode = $Process.ExitCode
    $Process.Dispose()

    return [pscustomobject]@{
        ExitCode = $ExitCode
        StdOut = $StdOut
        StdErr = $StdErr
    }
}

try {
    $Run = Invoke-Program -InputLines @("1.5", "2.25")
    $Ok = $Run.ExitCode -eq 0 -and $Run.StdOut.Contains("Sum: 3.75")
    Add-Result "Adds decimal numbers" `
        $(if ($Ok) { "PASS" } else { "FAIL" }) `
        "exit=$($Run.ExitCode); stdout=$($Run.StdOut.Trim()); stderr=$($Run.StdErr.Trim())"
}
catch {
    Add-Result "Adds decimal numbers" "FAIL" $_.Exception.Message
}

try {
    $Run = Invoke-Program -InputLines @("7", "8")
    $Ok = $Run.ExitCode -eq 0 -and $Run.StdOut.Contains("Sum: 15")
    Add-Result "Adds whole numbers" `
        $(if ($Ok) { "PASS" } else { "FAIL" }) `
        "exit=$($Run.ExitCode); stdout=$($Run.StdOut.Trim()); stderr=$($Run.StdErr.Trim())"
}
catch {
    Add-Result "Adds whole numbers" "FAIL" $_.Exception.Message
}

try {
    $Run = Invoke-Program -InputLines @("not-a-number", "2.5", "0.5")
    $Ok = $Run.ExitCode -eq 0 -and
        $Run.StdOut.Contains("Sum: 3") -and
        $Run.StdOut.Contains("not a valid number")
    Add-Result "Rejects invalid input and retries" `
        $(if ($Ok) { "PASS" } else { "FAIL" }) `
        "exit=$($Run.ExitCode); stdout=$($Run.StdOut.Trim()); stderr=$($Run.StdErr.Trim())"
}
catch {
    Add-Result "Rejects invalid input and retries" "FAIL" $_.Exception.Message
}

$Results | Format-Table Test, Result, Detail -Wrap -AutoSize

if (@($Results | Where-Object Result -ne "PASS").Count -gt 0) {
    throw "ADD-NUMBERS TEST FAILED"
}

Write-Host "ALL ADD-NUMBERS TESTS PASSED" -ForegroundColor Green
