$ErrorActionPreference = "Stop"
$Runner = Join-Path $HOME "opencode-actions-lab\local-agent\Invoke-ApprovedRequest.ps1"
if (!(Test-Path -LiteralPath $Runner -PathType Leaf)) { throw "Runner not found: $Runner" }

$Source = Get-Content -LiteralPath $Runner -Raw
$Marker = 'function Write-Audit([string]$Event, [string]$Result) {'
if (($Source.Split($Marker).Count - 1) -ne 1) { throw "Expected one Write-Audit insertion point; no changes made." }

$Redactor = @'
function ConvertTo-SafeLogText([AllowNull()][string]$Text) {
    if ($null -eq $Text) { return "" }

    # Common credential formats: named secrets, bearer auth, provider tokens,
    # URL credentials, and PEM private-key blocks.
    $Patterns = @(
        '(?i)(\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|secret|credential)\b\s*["'']?\s*[:=]\s*["'']?)[^,\s"'']+',
        '(?i)(\bAuthorization\s*:\s*Bearer\s+)[A-Za-z0-9._~+/=-]+',
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\bAKIA[0-9A-Z]{16}\b',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@',
        '(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----.*?-----END (?:RSA |EC |OPENSSH )?PRIVATE KEY-----'
    )

    foreach ($Pattern in $Patterns) {
        if ($Pattern.StartsWith('(?s)')) {
            $Text = [regex]::Replace($Text, $Pattern, '[REDACTED PRIVATE KEY]')
        } else {
            $Text = [regex]::Replace($Text, $Pattern, '$1[REDACTED]')
        }
    }
    return $Text
}
'@

$Source = $Source.Replace($Marker, $Redactor + "`r`n" + $Marker)

$OldTimeout = @'
        $StdOut = $StdOutTask.GetAwaiter().GetResult()
        $StdErr = $StdErrTask.GetAwaiter().GetResult()

        $ResultFile = Join-Path $LogDir "issue-$IssueNumber-$AttemptId.txt"
'@
$NewTimeout = @'
        $StdOut = $StdOutTask.GetAwaiter().GetResult()
        $StdErr = $StdErrTask.GetAwaiter().GetResult()
        $SafeStdOut = ConvertTo-SafeLogText $StdOut
        $SafeStdErr = ConvertTo-SafeLogText $StdErr

        $ResultFile = Join-Path $LogDir "issue-$IssueNumber-$AttemptId.txt"
'@
if (($Source.Split($OldTimeout).Count - 1) -ne 1) { throw "Timeout output block did not match exactly; no changes made." }
$Source = $Source.Replace($OldTimeout,$NewTimeout)

$OldNormal = @'
    $StdOut = $StdOutTask.GetAwaiter().GetResult()
    $StdErr = $StdErrTask.GetAwaiter().GetResult()

    $ResultFile = Join-Path $LogDir "issue-$IssueNumber-$AttemptId.txt"
'@
$NewNormal = @'
    $StdOut = $StdOutTask.GetAwaiter().GetResult()
    $StdErr = $StdErrTask.GetAwaiter().GetResult()
    $SafeStdOut = ConvertTo-SafeLogText $StdOut
    $SafeStdErr = ConvertTo-SafeLogText $StdErr

    $ResultFile = Join-Path $LogDir "issue-$IssueNumber-$AttemptId.txt"
'@
if (($Source.Split($OldNormal).Count - 1) -ne 1) { throw "Normal output block did not match exactly; no changes made." }
$Source = $Source.Replace($OldNormal,$NewNormal)

# Only persisted output fields change; raw values remain in memory for process handling.
# Replace only the standalone output lines inside the result here-strings.
$Source = $Source.Replace("`r`n" + '$StdOut' + "`r`n", "`r`n" + '$SafeStdOut' + "`r`n")
$Source = $Source.Replace("`r`n" + '$StdErr' + "`r`n", "`r`n" + '$SafeStdErr' + "`r`n")

$Tokens = $null; $ParseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseInput($Source,[ref]$Tokens,[ref]$ParseErrors)
if ($ParseErrors.Count) { throw "Patched Runner has syntax errors: $($ParseErrors[0].Message). Original file unchanged." }

# Validate redaction behavior before touching the project file.
function ConvertTo-SafeLogText([AllowNull()][string]$Text) {
    if ($null -eq $Text) { return "" }
    $Patterns = @(
        '(?i)(\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|secret|credential)\b\s*["'']?\s*[:=]\s*["'']?)[^,\s"'']+',
        '(?i)(\bAuthorization\s*:\s*Bearer\s+)[A-Za-z0-9._~+/=-]+',
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\bAKIA[0-9A-Z]{16}\b',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@',
        '(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----.*?-----END (?:RSA |EC |OPENSSH )?PRIVATE KEY-----'
    )
    foreach ($Pattern in $Patterns) {
        if ($Pattern.StartsWith('(?s)')) { $Text = [regex]::Replace($Text,$Pattern,'[REDACTED PRIVATE KEY]') }
        else { $Text = [regex]::Replace($Text,$Pattern,'$1[REDACTED]') }
    }
    return $Text
}
$Probe = 'api_key=SECRET123 password: hunter2 Authorization: Bearer abc.def ghp_123456789012345678901234'
$Redacted = ConvertTo-SafeLogText $Probe
if ($Redacted -match 'SECRET123|hunter2|abc\.def|ghp_123456789012345678901234') {
    throw "Redaction self-test failed; original file unchanged."
}

$Backup = "$Runner.before-secret-redaction-$(Get-Date -Format yyyyMMdd-HHmmss)"
Copy-Item -LiteralPath $Runner -Destination $Backup
[IO.File]::WriteAllText($Runner,$Source,[Text.UTF8Encoding]::new($false))

Write-Host "PASS: Runner syntax"
Write-Host "PASS: redaction probe (key/password/bearer/GitHub token)"
Write-Host "UPDATED: $Runner"
Write-Host "BACKUP:  $Backup"
Write-Host "NOTE: Pattern-based redaction is not proof against every possible secret format."
