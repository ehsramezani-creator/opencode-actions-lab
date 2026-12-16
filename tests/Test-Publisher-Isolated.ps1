$RepoRoot = Split-Path -Parent $PSScriptRoot
$ErrorActionPreference = "Stop"

$Root = Join-Path $env:TEMP ("LocalAgent-PublisherTest-" + [guid]::NewGuid().ToString("N"))
$Agent = Join-Path $Root "agent"
$StateDir = Join-Path $Root "state"
$Logs = Join-Path $Root "logs"
$Results = [System.Collections.Generic.List[object]]::new()

New-Item -ItemType Directory -Force -Path $Agent, $StateDir, $Logs | Out-Null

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

function Get-TestFingerprint {
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body
    )

    $Data = "ehsramezani-creator/opencode-actions-lab`n$IssueNumber`n$Title`n$Body"
    $Bytes = [Text.Encoding]::UTF8.GetBytes($Data)
    $Hash = [Security.Cryptography.SHA256]::HashData($Bytes)
    return [Convert]::ToHexString($Hash).ToLowerInvariant()
}

function Reset-GhMock {
    $global:PublisherTest.Calls.Clear()
    $global:PublisherTest.Posted.Clear()
    $global:PublisherTest.BodiesById.Clear()
    $global:PublisherTest.FailCreate = $false
    $global:PublisherTest.FailReadBack = $false
    $global:PublisherTest.ReadBackBodyOverride = $null
    $global:PublisherTest.NextCommentId = 5000
    $global:PublisherTest.Approval = "PUBLISH"
    Remove-Item -LiteralPath (Join-Path $Logs "audit.jsonl") `
        -Force -ErrorAction SilentlyContinue
}

function Set-TestIssue {
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body,
        [string]$State = "OPEN",
        [string[]]$Labels = @("opencode:ready")
    )

    $global:PublisherTest.IssueNumber = $IssueNumber
    $global:PublisherTest.Issue = [ordered]@{
        number = $IssueNumber
        title = $Title
        body = $Body
        url = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$IssueNumber"
        state = $State
        labels = @($Labels | ForEach-Object { [ordered]@{ name = $_ } })
    } | ConvertTo-Json -Depth 6 -Compress
}

function Set-TestState {
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$State,
        [Parameter(Mandatory)][string]$Fingerprint,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body
    )

    $Record = [ordered]@{
        issueNumber = $IssueNumber
        issueUrl = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$IssueNumber"
        title = $Title
        contentFingerprint = $Fingerprint
        state = $State
        firstSeenAtUtc = [DateTime]::UtcNow.ToString("o")
        lastSeenAtUtc = [DateTime]::UtcNow.ToString("o")
        approvalAtUtc = [DateTime]::UtcNow.ToString("o")
        attemptId = $AttemptId
        completedAtUtc = [DateTime]::UtcNow.ToString("o")
    }

    $Json = [ordered]@{ requests = @($Record) } | ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText(
        (Join-Path $StateDir "requests.json"),
        $Json,
        [Text.UTF8Encoding]::new($false)
    )
}

function Write-TestResult {
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$Text
    )

    $Path = Join-Path $Logs "issue-$IssueNumber-$AttemptId.txt"
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
    return $Path
}

function New-TestRequest {
    param(
        [string]$ResultText,
        [string]$State = "completed"
    )

    $IssueNumber = Get-Random -Minimum 900000 -Maximum 999999
    $AttemptId = [guid]::NewGuid().ToString()
    $Title = "Publisher isolated test $IssueNumber"
    $Body = "Synthetic publisher test only."
    $Fingerprint = Get-TestFingerprint -IssueNumber $IssueNumber `
        -Title $Title -Body $Body

    Set-TestIssue -IssueNumber $IssueNumber -Title $Title -Body $Body
    Set-TestState -IssueNumber $IssueNumber -AttemptId $AttemptId `
        -State $State -Fingerprint $Fingerprint -Title $Title -Body $Body
    $ResultPath = Write-TestResult -IssueNumber $IssueNumber `
        -AttemptId $AttemptId -Text $ResultText

    return [pscustomobject]@{
        IssueNumber = $IssueNumber
        AttemptId = $AttemptId
        Fingerprint = $Fingerprint
        Title = $Title
        Body = $Body
        ResultPath = $ResultPath
    }
}

function Get-TestRecord {
    param([int]$IssueNumber)

    $Path = Join-Path $StateDir "requests.json"
    if (!(Test-Path -LiteralPath $Path)) { return $null }
    $State = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    return $State.requests | Where-Object {
        [int]$_.issueNumber -eq $IssueNumber
    } | Select-Object -First 1
}

function Get-TestAuditText {
    $Path = Join-Path $Logs "audit.jsonl"
    if (!(Test-Path -LiteralPath $Path)) { return "" }
    return Get-Content -LiteralPath $Path -Raw
}

function Invoke-Publisher {
    param([int]$IssueNumber)

    try {
        & $script:PublisherPath -IssueNumber $IssueNumber | Out-Null
        return [pscustomobject]@{ Threw = $false; Error = $null }
    }
    catch {
        return [pscustomobject]@{
            Threw = $true
            Error = $_.Exception.Message
        }
    }
}

$script:PublisherPath = Join-Path $Agent "Publish-ExecutionResult.ps1"

try {
    $PublisherSource = Get-Content -LiteralPath `
        (Join-Path $RepoRoot "local-agent\Publish-ExecutionResult.ps1") -Raw
    # Keep this isolated test self-contained; production state helpers are intentionally
    # not required because every test writes to its own temporary state directory.
    $StateSource = @'
$StateDirectory = Join-Path $HOME "opencode-actions-lab-state"

function Get-RequestFingerprint {
    param(
        [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body
    )
    $Data = [string]::Join([char]10, @($Repository, $IssueNumber, $Title, $Body))
    $Bytes = [Text.Encoding]::UTF8.GetBytes($Data)
    $Hash = [Security.Cryptography.SHA256]::HashData($Bytes)
    return [Convert]::ToHexString($Hash).ToLowerInvariant()
}

function Read-AgentState {
    $Path = Join-Path $StateDirectory "requests.json"
    if (!(Test-Path -LiteralPath $Path)) {
        return [pscustomobject]@{ requests = @() }
    }
    return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function Save-AgentState {
    param([Parameter(Mandatory)][object]$State)
    $Path = Join-Path $StateDirectory "requests.json"
    $Json = $State | ConvertTo-Json -Depth 20
    [IO.File]::WriteAllText($Path, $Json, [Text.UTF8Encoding]::new($false))
}

function Enter-AgentLock { return $true }
function Exit-AgentLock { }
'@

    if (!$PublisherSource -or !$StateSource) {
        throw "Publisher source files are missing."
    }

    $StateSource = $StateSource.Replace(
        '$StateDirectory = Join-Path $HOME "opencode-actions-lab-state"',
        ('$StateDirectory = "' + $StateDir + '"')
    )

    $PublisherSource = $PublisherSource.Replace(
        '. "$Root\Request-State.ps1"',
        ('. "' + (Join-Path $Agent "Request-State.ps1") + '"')
    )

    $PublisherSource = $PublisherSource.Replace(
        '$LogDir = "$HOME\opencode-actions-lab-logs"',
        ('$LogDir = "' + $Logs + '"')
    )

    [IO.File]::WriteAllText(
        (Join-Path $Agent "Request-State.ps1"),
        $StateSource,
        [Text.UTF8Encoding]::new($false)
    )
    [IO.File]::WriteAllText(
        $script:PublisherPath,
        $PublisherSource,
        [Text.UTF8Encoding]::new($false)
    )

    $global:PublisherTest = @{
        Issue = $null
        IssueNumber = 0
        Calls = [System.Collections.Generic.List[string]]::new()
        Posted = [System.Collections.Generic.List[string]]::new()
        BodiesById = @{}
        NextCommentId = 5000
        FailCreate = $false
        FailReadBack = $false
        ReadBackBodyOverride = $null
        Approval = "PUBLISH"
    }

    function global:gh {
        $Arguments = @($args)
        $Joined = $Arguments -join " "
        $global:PublisherTest.Calls.Add($Joined)

        if ($Arguments.Count -ge 2 -and
            $Arguments[0] -eq "issue" -and $Arguments[1] -eq "view") {
            $global:LASTEXITCODE = 0
            return $global:PublisherTest.Issue
        }

        if ($Arguments.Count -ge 3 -and
            $Arguments[0] -eq "api" -and
            $Arguments[1] -eq "--method" -and
            $Arguments[2] -eq "POST") {
            if ($global:PublisherTest.FailCreate) {
                $global:LASTEXITCODE = 1
                return ""
            }

            if ($Arguments -contains "--input" -and
                $Arguments -contains "-") {
                $InputJson = [string]::Join("", [string[]]@($input))
                try {
                    $InputPayload = $InputJson | ConvertFrom-Json
                    $BodyText = [string]$InputPayload.body
                }
                catch {
                    $global:LASTEXITCODE = 1
                    return ""
                }
            }
            else {
                $BodyArgument = @(
                    $Arguments | Where-Object { $_ -like "body=*" } |
                        Select-Object -First 1
                )
                if (!$BodyArgument) {
                    $global:LASTEXITCODE = 1
                    return ""
                }
                $BodyText = ([string]$BodyArgument).Substring(5)
            }
            $global:PublisherTest.Posted.Add($BodyText)

            $CommentId = [long]$global:PublisherTest.NextCommentId
            $global:PublisherTest.NextCommentId =
                [int]$global:PublisherTest.NextCommentId + 1
            $global:PublisherTest.BodiesById[[string]$CommentId] = $BodyText

            $global:LASTEXITCODE = 0
            return ([ordered]@{
                id = $CommentId
                body = $BodyText
                html_url = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$($global:PublisherTest.IssueNumber)#issuecomment-$CommentId"
            } | ConvertTo-Json -Depth 4 -Compress)
        }

        if ($Arguments.Count -ge 2 -and
            $Arguments[0] -eq "api" -and
            $Arguments[1] -match '^repos/.*/issues/comments/(\d+)$') {
            if ($global:PublisherTest.FailReadBack) {
                $global:LASTEXITCODE = 1
                return ""
            }

            $CommentId = [long]$Matches[1]
            $Key = [string]$CommentId
            if (!$global:PublisherTest.BodiesById.ContainsKey($Key)) {
                $global:LASTEXITCODE = 1
                return ""
            }

            $BodyText = [string]$global:PublisherTest.BodiesById[$Key]
            if ($null -ne $global:PublisherTest.ReadBackBodyOverride) {
                $BodyText = [string]$global:PublisherTest.ReadBackBodyOverride
            }

            $global:LASTEXITCODE = 0
            return ([ordered]@{
                id = $CommentId
                body = $BodyText
                html_url = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$($global:PublisherTest.IssueNumber)#issuecomment-$CommentId"
            } | ConvertTo-Json -Depth 4 -Compress)
        }

        $global:LASTEXITCODE = 1
        return ""
    }

    function global:Read-Host {
        param([string]$Prompt)
        return [string]$global:PublisherTest.Approval
    }

    # 1. Success: create one comment, read it back, and record the result.
    try {
        Reset-GhMock
        $Request = New-TestRequest -ResultText "TEST-OUTPUT: success"
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber
        $ReadBack = @(
            $global:PublisherTest.Calls |
                Where-Object { $_ -match '^api repos/.*/issues/comments/\d+$' }
        ).Count

        $Ok = !$Run.Threw -and
            $Posted.Count -eq 1 -and
            $Posted[0].Contains($Request.AttemptId) -and
            $Posted[0].Contains("TEST-OUTPUT: success") -and
            $ReadBack -ge 1 -and
            [string]$Record.publishedAttemptId -eq $Request.AttemptId -and
            [long]$Record.publishedCommentId -gt 0

        Add-Result "Publisher success" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "posted=$($Posted.Count); readBack=$ReadBack; state=$($Record.state)"
    }
    catch {
        Add-Result "Publisher success" "FAIL" $_.Exception.Message
    }

    # 2. Failed attempt: state=failed is publishable with a redacted summary.
    try {
        Reset-GhMock
        $Request = New-TestRequest -State "failed" `
            -ResultText "TEST-OUTPUT: failed attempt"
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber

        $Ok = !$Run.Threw -and
            $Posted.Count -eq 1 -and
            $Posted[0].Contains("State: failed") -and
            [string]$Record.publishedAttemptId -eq $Request.AttemptId

        Add-Result "Publisher failed attempt" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "posted=$($Posted.Count); state=$($Record.state)"
    }
    catch {
        Add-Result "Publisher failed attempt" "FAIL" $_.Exception.Message
    }

    # 3. API failure: a failed create must not be recorded as published.
    try {
        Reset-GhMock
        $Request = New-TestRequest -ResultText "TEST-OUTPUT: api failure"
        $global:PublisherTest.FailCreate = $true
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber
        $Audit = Get-TestAuditText

        $Ok = $Run.Threw -and
            $Posted.Count -eq 0 -and
            [string]::IsNullOrWhiteSpace([string]$Record.publishedAttemptId) -and
            $Audit -match '"event":"publish","result":"failed"'

        Add-Result "Publisher API failure" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "threw=$($Run.Threw); posted=$($Posted.Count); published=$($Record.publishedAttemptId)"
    }
    catch {
        Add-Result "Publisher API failure" "FAIL" $_.Exception.Message
    }

    # 4. Redaction: common credentials must never reach the posted body.
    try {
        Reset-GhMock
        $SecretText = @'
TEST-OUTPUT: redaction
api_key=SECRET123
password: hunter2
Authorization: Bearer abc.def.ghi
ghp_123456789012345678901234
'@
        $Request = New-TestRequest -ResultText $SecretText
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)

        $Leaked = $false
        foreach ($Secret in @(
            "SECRET123",
            "hunter2",
            "abc.def.ghi",
            "ghp_123456789012345678901234"
        )) {
            if ($Posted.Count -gt 0 -and $Posted[0].Contains($Secret)) {
                $Leaked = $true
            }
        }

        $BadPlaceholder = $Posted.Count -gt 0 -and
            $Posted[0].Contains('$1[REDACTED]')

        $Ok = !$Run.Threw -and
            $Posted.Count -eq 1 -and
            !$Leaked -and
            !$BadPlaceholder -and
            $Posted[0].Contains("[REDACTED]")

        Add-Result "Publisher redaction" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "posted=$($Posted.Count); leaked=$Leaked; badPlaceholder=$BadPlaceholder"
    }
    catch {
        Add-Result "Publisher redaction" "FAIL" $_.Exception.Message
    }

    # 5. Idempotency: rerunning the same attempt must not create a duplicate.
    try {
        Reset-GhMock
        $Request = New-TestRequest -ResultText "TEST-OUTPUT: idempotent"
        $Run1 = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $CountAfterFirst = @($global:PublisherTest.Posted).Count
        $Run2 = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $CountAfterSecond = @($global:PublisherTest.Posted).Count
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber
        $Audit = Get-TestAuditText

        $Ok = !$Run1.Threw -and
            !$Run2.Threw -and
            $CountAfterFirst -eq 1 -and
            $CountAfterSecond -eq 1 -and
            [string]$Record.publishedAttemptId -eq $Request.AttemptId -and
            $Audit -match '"result":"already-published"'

        Add-Result "Publisher idempotency" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "first=$CountAfterFirst; second=$CountAfterSecond"
    }
    catch {
        Add-Result "Publisher idempotency" "FAIL" $_.Exception.Message
    }

    # 6. Leak blocking: a secret the redactor did not normalize must block.
    try {
        Reset-GhMock
        $Request = New-TestRequest `
            -ResultText "TEST-OUTPUT: leak`napi_key SUPER-SECRET-VALUE-1234567890"
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber
        $Audit = Get-TestAuditText

        $Ok = $Run.Threw -and
            $Run.Error -match "Sensitive data" -and
            $Posted.Count -eq 0 -and
            [string]::IsNullOrWhiteSpace([string]$Record.publishedAttemptId) -and
            $Audit -match '"event":"publish","result":"failed"'

        Add-Result "Publisher leak blocking" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "threw=$($Run.Threw); posted=$($Posted.Count); error=$($Run.Error)"
    }
    catch {
        Add-Result "Publisher leak blocking" "FAIL" $_.Exception.Message
    }

    # 7. Read-back mismatch must fail closed without a second post.
    try {
        Reset-GhMock
        $Request = New-TestRequest -ResultText "TEST-OUTPUT: read-back mismatch"
        $global:PublisherTest.ReadBackBodyOverride = "TAMPERED"
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $Record = Get-TestRecord -IssueNumber $Request.IssueNumber

        $Ok = $Run.Threw -and
            $Posted.Count -eq 1 -and
            [string]::IsNullOrWhiteSpace([string]$Record.publishedAttemptId)

        Add-Result "Publisher read-back mismatch" `
            $(if ($Ok) { "PASS" } else { "FAIL" }) `
            "threw=$($Run.Threw); posted=$($Posted.Count); error=$($Run.Error)"
    }
    catch {
        Add-Result "Publisher read-back mismatch" "FAIL" $_.Exception.Message
    }

    # 8. Unicode: preserve multilingual text through file, JSON, POST, and read-back.
    try {
        Reset-GhMock
        $UnicodeSummary = "UTF-8 round-trip: فارسی | Ελληνικά | naïve café | Καλημέρα | ✓ → — • 😀"
        $Request = New-TestRequest -ResultText $UnicodeSummary
        $Run = Invoke-Publisher -IssueNumber $Request.IssueNumber
        $Posted = @($global:PublisherTest.Posted)
        $ReadBack = @(
            $global:PublisherTest.Calls |
                Where-Object {
                    $_.StartsWith("api repos/") -and
                    $_.Contains("/issues/comments/")
                }
        ).Count

        $UnicodePreserved = $Posted.Count -eq 1 -and
            $Posted[0].Contains($UnicodeSummary)

        $JsonRoundTripExact = $false
        if ($Posted.Count -eq 1) {
            $PayloadJson = @{ body = $Posted[0] } | ConvertTo-Json -Compress
            $PayloadBytes = [Text.Encoding]::UTF8.GetBytes($PayloadJson)
            $DecodedJson = [Text.Encoding]::UTF8.GetString($PayloadBytes)
            $DecodedBody = [string](($DecodedJson | ConvertFrom-Json).body)
            $JsonRoundTripExact = [string]::Equals(
                $Posted[0],
                $DecodedBody,
                [StringComparison]::Ordinal
            )
        }

        $Ok = !$Run.Threw -and
            $Posted.Count -eq 1 -and
            $ReadBack -ge 1 -and
            $UnicodePreserved -and
            $JsonRoundTripExact

        Add-Result "Publisher Unicode UTF-8 round-trip" $(if ($Ok) { "PASS" } else { "FAIL" }) "posted=$($Posted.Count); readBack=$ReadBack; unicodePreserved=$UnicodePreserved; jsonRoundTrip=$JsonRoundTripExact"
    }
    catch {
        Add-Result "Publisher Unicode UTF-8 round-trip" "FAIL" $_.Exception.Message
    }

    $Results | Format-Table Test, Result, Detail -Wrap -AutoSize

    if (@($Results | Where-Object Result -ne "PASS").Count -gt 0) {
        throw "ISOLATED PUBLISHER TEST FAILED"
    }

    Write-Host "ALL PUBLISHER TESTS PASSED" -ForegroundColor Green
}
finally {
    Remove-Item Function:\gh -ErrorAction SilentlyContinue
    Remove-Item Function:\Read-Host -ErrorAction SilentlyContinue
    Remove-Variable PublisherTest -Scope Global -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $Root -Recurse -Force -ErrorAction SilentlyContinue
}
