$ErrorActionPreference = "Stop"
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
$PSNativeCommandUseErrorActionPreference = $false

$RepoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$ExpectedRepository = "ehsramezani-creator/opencode-actions-lab"
$ExpectedModel = "opencode/deepseek-v4.1-flash-free"

. (Join-Path $RepoRoot "local-agent\Publication.ps1")

$script:PassCount = 0
$script:FailCount = 0

function Assert-True {
    param([bool]$Condition, [Parameter(Mandatory)][string]$Message)
    if ($Condition) {
        $script:PassCount++
        Write-Host "PASS: $Message"
    }
    else {
        $script:FailCount++
        Write-Host "FAIL: $Message" -ForegroundColor Red
    }
}

function Assert-Contains {
    param(
        [AllowNull()][string]$Haystack,
        [Parameter(Mandatory)][string]$Needle,
        [Parameter(Mandatory)][string]$Message
    )
    $Present = ($null -ne $Haystack) -and $Haystack.Contains($Needle)
    Assert-True -Condition $Present -Message $Message
}

function Assert-NotContains {
    param(
        [AllowNull()][string]$Haystack,
        [Parameter(Mandatory)][string]$Needle,
        [Parameter(Mandatory)][string]$Message
    )
    $Absent = ($null -eq $Haystack) -or (-not $Haystack.Contains($Needle))
    Assert-True -Condition $Absent -Message $Message
}

$TestRoot = Join-Path ([IO.Path]::GetTempPath()) (
    "opencode-actions-lab-publisher-tests-" + [guid]::NewGuid().ToString("N")
)
$FakeBin = Join-Path $TestRoot "bin"
New-Item -ItemType Directory -Path $FakeBin -Force | Out-Null

$PwshPath = (Get-Process -Id $PID).Path
if ([string]::IsNullOrWhiteSpace($PwshPath)) {
    $PwshPath = Join-Path $PSHOME "pwsh.exe"
}
$FakeGhScript = Join-Path $PSScriptRoot "fake-gh.ps1"
$FakeGhCmdPath = Join-Path $FakeBin "gh.cmd"
$FakeGhCmd = "@echo off`r`n`"$PwshPath`" -NoProfile -File `"$FakeGhScript`" %*`r`nexit /b %ERRORLEVEL%`r`n"
[IO.File]::WriteAllText($FakeGhCmdPath, $FakeGhCmd, [Text.UTF8Encoding]::new($false))

$OriginalPath = $env:PATH
if ([string]::IsNullOrWhiteSpace($env:SystemRoot)) {
    $env:PATH = $FakeBin
}
else {
    $env:PATH = "$FakeBin;$env:SystemRoot\System32"
}

function New-PublicationTestEnvironment {
    param(
        [Parameter(Mandatory)][string]$Name,
        [string]$ResultText = "Safe local result. Tests passed: 12",
        [string]$AttemptState = "completed",
        [string]$IssueTitle = "Stage 3 publisher test issue",
        [string]$IssueBody = "Implement and verify bounded publication."
    )

    $CaseRoot = Join-Path $TestRoot $Name
    $StateDirectory = Join-Path $CaseRoot "state"
    $LogDirectory = Join-Path $CaseRoot "logs"
    New-Item -ItemType Directory -Path $StateDirectory, $LogDirectory -Force | Out-Null

    $IssueNumber = 5
    $AttemptId = [guid]::NewGuid().ToString()
    $Fingerprint = Get-RequestFingerprint -Repository $ExpectedRepository `
        -IssueNumber $IssueNumber -Title $IssueTitle -Body $IssueBody
    $Record = [pscustomobject]@{
        issueNumber = $IssueNumber
        issueUrl = "https://github.com/$ExpectedRepository/issues/$IssueNumber"
        title = $IssueTitle
        contentFingerprint = $Fingerprint
        state = $AttemptState
        firstSeenAtUtc = "2026-12-18T09:55:00.0000000Z"
        lastSeenAtUtc = "2026-12-18T09:59:00.0000000Z"
        approvalAtUtc = "2026-12-18T10:00:00.0000000Z"
        attemptId = $AttemptId
        completedAtUtc = if ($AttemptState -eq "completed") {
            "2026-12-18T10:05:00.0000000Z"
        } else {
            "2026-12-18T10:02:00.0000000Z"
        }
    }
    $StateDocument = [pscustomobject]@{ requests = @($Record) }
    $StateFilePath = Join-Path $StateDirectory "requests.json"
    [IO.File]::WriteAllText(
        $StateFilePath,
        ($StateDocument | ConvertTo-Json -Depth 10),
        [Text.UTF8Encoding]::new($false)
    )

    if ($AttemptState -eq "completed" -or $AttemptState -eq "failed") {
        $ResultFile = Join-Path $LogDirectory "issue-$IssueNumber-$AttemptId.txt"
        [IO.File]::WriteAllText(
            $ResultFile,
            $ResultText,
            [Text.UTF8Encoding]::new($false)
        )
    }

    $IssueObject = [pscustomobject]@{
        number = $IssueNumber
        title = $IssueTitle
        body = $IssueBody
        url = "https://github.com/$ExpectedRepository/issues/$IssueNumber"
        state = "OPEN"
        labels = @([pscustomobject]@{ name = "opencode:ready" })
    }
    $FakeState = [pscustomobject]@{
        issue = $IssueObject
        comments = @()
        nextCommentId = 4242
        calls = @()
    }
    $FakeStateFile = Join-Path $CaseRoot "fake-gh-state.json"
    [IO.File]::WriteAllText(
        $FakeStateFile,
        ($FakeState | ConvertTo-Json -Depth 12),
        [Text.UTF8Encoding]::new($false)
    )
    $env:FAKE_GH_STATE_FILE = $FakeStateFile
    $env:FAKE_GH_SCENARIO = "success"

    return [pscustomobject]@{
        CaseRoot = $CaseRoot
        StateDirectory = $StateDirectory
        StateFilePath = $StateFilePath
        LogDirectory = $LogDirectory
        LogFile = Join-Path $LogDirectory "audit.jsonl"
        FakeStateFile = $FakeStateFile
        IssueNumber = $IssueNumber
        AttemptId = $AttemptId
        Fingerprint = $Fingerprint
        IssueTitle = $IssueTitle
        IssueBody = $IssueBody
    }
}

function Read-FakeGhState {
    param([Parameter(Mandatory)][string]$Path)
    return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)
}

function Read-PersistentRecord {
    param([Parameter(Mandatory)][string]$StateFilePath)
    $State = Get-Content -LiteralPath $StateFilePath -Raw | ConvertFrom-Json
    $Records = @($State.requests)
    return $Records[0]
}

function Read-LastAuditEntry {
    param([Parameter(Mandatory)][string]$LogFilePath)
    $Lines = @(Get-Content -LiteralPath $LogFilePath)
    if ($Lines.Count -eq 0) { return $null }
    return ($Lines[-1] | ConvertFrom-Json)
}

$global:TestReadHostResponse = "PUBLISH"
$global:TestReadHostCalls = 0
function global:Read-Host {
    param([string]$Prompt)
    $global:TestReadHostCalls++
    return [string]$global:TestReadHostResponse
}

function Test-Redaction {
    Write-Host "`n--- Redaction tests ---"
    $SecretText = @'
api_key=S3CR3TAPIKEY123
password: hunter2pass
Authorization: Bearer abc.def.ghi123
token=ghp_123456789012345678901234567890123456
github_pat_1234567890123456789012345678901234567890
sk-123456789012345678901234567890
AKIA1234567890ABCDEF
-----BEGIN PRIVATE KEY-----
MIIEexamplekeymaterial
-----END PRIVATE KEY-----
https://user:pass123@example.com/path
$env:OPENCODE_API_KEY=super-secret-env
PLAIN_ENV=hidden-value
C:\Users\alice\Documents\secret\file.txt
D:/work/project/file.txt
\\server\share\private\file.txt
/home/alice/.ssh/id_rsa
file:///C:/Users/alice/secret.txt
$HOME\Documents\private.txt
Safe line: Tests passed: 12
'@
    $Redacted = ConvertTo-SafeResultText $SecretText

    Assert-True -Condition (Test-ContainsSensitiveData $SecretText) `
        -Message "Unredacted sensitive text is detected"
    Assert-True -Condition (-not (Test-ContainsSensitiveData $Redacted)) `
        -Message "Redacted text passes the sensitive-data check"

    $Leaks = @(
        "S3CR3TAPIKEY123",
        "hunter2pass",
        "abc.def.ghi123",
        "ghp_123456789012345678901234567890123456",
        "github_pat_1234567890123456789012345678901234567890",
        "sk-123456789012345678901234567890",
        "AKIA1234567890ABCDEF",
        "MIIEexamplekeymaterial",
        "pass123@",
        "super-secret-env",
        "hidden-value",
        "alice",
        "server\share",
        "/home/alice",
        "file:///",
        "private.txt"
    )
    foreach ($Leak in $Leaks) {
        Assert-NotContains -Haystack $Redacted -Needle $Leak `
            -Message "Redaction removes value '$Leak'"
    }

    Assert-Contains -Haystack $Redacted -Needle "[REDACTED]" `
        -Message "Redaction uses an explicit redaction marker"
    Assert-Contains -Haystack $Redacted -Needle "[LOCAL_PATH]" `
        -Message "Local absolute paths are replaced with a marker"
    Assert-Contains -Haystack $Redacted -Needle "[REDACTED ENV]" `
        -Message "Environment assignments are replaced with a marker"
    Assert-Contains -Haystack $Redacted -Needle "Safe line: Tests passed: 12" `
        -Message "Safe summary content is retained"

    $Bounded = Get-BoundedSummary -Text ("x" * 6000)
    Assert-True -Condition ($Bounded.EndsWith("[SUMMARY TRUNCATED]")) `
        -Message "Oversized summary is marked as truncated"
    Assert-True -Condition ($Bounded.Length -le 5020) `
        -Message "Bounded summary stays within the size limit"

    $Fence = Get-BoundedSummary -Text 'before ``` after'
    Assert-Contains -Haystack $Fence -Needle "[CODE FENCE]" `
        -Message "Summary code fences are neutralized"
}

function Test-SuccessfulPublication {
    Write-Host "`n--- Successful publication tests ---"
    $SensitiveResult = @'
ATTEMPT: placeholder
EXIT CODE: 0
TIMED OUT: False
api_key=S3CR3TAPIKEY123
Output saved to C:\Users\alice\Documents\GitHub\opencode-actions-lab\out.txt
Tests passed: 12
'@
    $Env = New-PublicationTestEnvironment -Name "success" -ResultText $SensitiveResult
    $Thrown = $null
    $Output = ""
    try {
        $Output = @(
            & {
                Invoke-Publication -IssueNumber $Env.IssueNumber `
                    -StateDirectory $Env.StateDirectory `
                    -LogDirectory $Env.LogDirectory
            } 6>&1
        ) -join "`n"
    }
    catch {
        $Thrown = $_
    }

    Assert-True -Condition ($null -eq $Thrown) `
        -Message "Successful publication does not throw"
    if ($null -ne $Thrown) {
        Write-Host ("Unexpected execution error: " + $Thrown.Exception.Message) `
            -ForegroundColor Red
    }

    $Fake = Read-FakeGhState -Path $Env.FakeStateFile
    $Comments = @($Fake.comments)
    Assert-True -Condition ($Comments.Count -eq 1) `
        -Message "Exactly one comment is created"
    if ($Comments.Count -eq 1) {
        $Body = [string]$Comments[0].body
        $CommentUrl = [string]$Comments[0].html_url

        Assert-Contains -Haystack $Output -Needle "Published and verified: $CommentUrl" `
            -Message "Publisher reports verified success only after read-back"
        Assert-Contains -Haystack $Body `
            -Needle "<!-- opencode-agent-result issue=$($Env.IssueNumber) attempt=$($Env.AttemptId) -->" `
            -Message "Comment contains the retrieval marker"
        Assert-Contains -Haystack $Body -Needle "- Issue: #$($Env.IssueNumber)" `
            -Message "Comment includes the issue number"
        Assert-Contains -Haystack $Body -Needle "- Attempt: $($Env.AttemptId)" `
            -Message "Comment includes the attempt ID"
        Assert-Contains -Haystack $Body -Needle "- State: completed" `
            -Message "Comment includes the execution status"
        Assert-Contains -Haystack $Body -Needle "- Model: $ExpectedModel" `
            -Message "Comment includes the fixed model identifier"
        Assert-Contains -Haystack $Body `
            -Needle "- Execution started: 2026-12-18T10:00:00.0000000Z" `
            -Message "Comment includes the execution start timestamp"
        Assert-Contains -Haystack $Body `
            -Needle "- Execution completed: 2026-12-18T10:05:00.0000000Z" `
            -Message "Comment includes the execution completion timestamp"
        Assert-Contains -Haystack $Body -Needle "- Published: " `
            -Message "Comment includes the publication timestamp"
        Assert-NotContains -Haystack $Body -Needle "S3CR3TAPIKEY123" `
            -Message "Published comment omits the secret"
        Assert-NotContains -Haystack $Body -Needle "alice" `
            -Message "Published comment omits the local absolute path"
        Assert-Contains -Haystack $Body -Needle "[REDACTED ENV]" `
            -Message "Published comment contains redaction marker"
        Assert-Contains -Haystack $Body -Needle "[LOCAL_PATH]" `
            -Message "Published comment contains local path marker"
        Assert-Contains -Haystack $Body -Needle "Tests passed: 12" `
            -Message "Published comment contains the safe result summary"
        Assert-True -Condition ($Body.Length -le 12000) `
            -Message "Published comment stays within the bounded length"

        $CallsText = (@($Fake.calls) -join "`n")
        Assert-Contains -Haystack $CallsText -Needle "issue view" `
            -Message "Publisher reads the Issue through the GitHub CLI"
        Assert-Contains -Haystack $CallsText -Needle "--method POST" `
            -Message "Publisher creates the comment through the GitHub API"
        Assert-Contains -Haystack $CallsText `
            -Needle "api repos/$ExpectedRepository/issues/comments/4242" `
            -Message "Publisher reads the comment back through the GitHub API"

        $Record = Read-PersistentRecord -StateFilePath $Env.StateFilePath
        Assert-True -Condition ([string]$Record.publishedAttemptId -eq $Env.AttemptId) `
            -Message "State records the published attempt ID"
        Assert-True -Condition ([long]$Record.publishedCommentId -eq 4242) `
            -Message "State records the published comment ID"
        Assert-True -Condition ([string]$Record.publishedCommentUrl -eq $CommentUrl) `
            -Message "State records the published comment URL"
        Assert-True -Condition ([string]$Record.publishedBodySha256 -eq (Get-TextHash $Body)) `
            -Message "State records the published body hash"
        Assert-True -Condition ($null -eq $Record.PSObject.Properties["unverifiedAttemptId"]) `
            -Message "State clears unverified publication fields after verification"

        $Audit = Read-LastAuditEntry -LogFilePath $Env.LogFile
        Assert-True -Condition ($null -ne $Audit -and $Audit.event -eq "publish" -and
            $Audit.result -eq "completed") `
            -Message "Audit records a completed publication"
        Assert-True -Condition ($Audit -and [long]$Audit.commentId -eq 4242) `
            -Message "Audit records the confirmed comment ID"
        Assert-NotContains -Haystack ([string]$Audit.detail) -Needle "alice" `
            -Message "Audit detail does not leak local paths"

        $PostCountBefore = @($Fake.calls | Where-Object { [string]$_ -match '--method POST' }).Count
        $ReadCallsBefore = $global:TestReadHostCalls
        $global:TestReadHostResponse = "__UNEXPECTED__"
        $SecondOutput = @(
            & {
                Invoke-Publication -IssueNumber $Env.IssueNumber `
                    -StateDirectory $Env.StateDirectory `
                    -LogDirectory $Env.LogDirectory
            } 6>&1
        ) -join "`n"
        $global:TestReadHostResponse = "PUBLISH"
        Assert-Contains -Haystack $SecondOutput -Needle "Already published: $CommentUrl" `
            -Message "Second Publisher run detects the existing publication"
        Assert-True -Condition ($global:TestReadHostCalls -eq $ReadCallsBefore) `
            -Message "Already-published path does not request PUBLISH approval again"

        $FakeAfter = Read-FakeGhState -Path $Env.FakeStateFile
        Assert-True -Condition (@($FakeAfter.comments).Count -eq 1) `
            -Message "Second Publisher run does not create a duplicate comment"
        $PostCountAfter = @($FakeAfter.calls | Where-Object {
            [string]$_ -match '--method POST'
        }).Count
        Assert-True -Condition ($PostCountAfter -eq $PostCountBefore) `
            -Message "Second Publisher run performs no additional POST"
    }
}

function Test-ApiFailure {
    Write-Host "`n--- API failure tests ---"
    $Env = New-PublicationTestEnvironment -Name "api-failure" `
        -ResultText "Safe local result without secrets."
    $env:FAKE_GH_SCENARIO = "create-fail"

    $Thrown = $null
    try {
        $Ignored = @(
            & {
                Invoke-Publication -IssueNumber $Env.IssueNumber `
                    -StateDirectory $Env.StateDirectory `
                    -LogDirectory $Env.LogDirectory
            } 6>&1
        )
    }
    catch {
        $Thrown = $_
    }

    Assert-True -Condition ($null -ne $Thrown) `
        -Message "API failure throws an explicit error"
    if ($null -ne $Thrown) {
        Assert-Contains -Haystack ([string]$Thrown.Exception.Message) `
            -Needle "GitHub comment creation failed" `
            -Message "API failure error identifies comment creation failure"
    }

    $Fake = Read-FakeGhState -Path $Env.FakeStateFile
    Assert-True -Condition (@($Fake.comments).Count -eq 0) `
        -Message "Failed API call creates no comment"
    Assert-True -Condition (@($Fake.calls | Where-Object {
        [string]$_ -match 'api repos/.*/issues/comments/'
    }).Count -eq 0) `
        -Message "Failed API call performs no read-back request"

    $Record = Read-PersistentRecord -StateFilePath $Env.StateFilePath
    Assert-True -Condition ($null -eq $Record.publishedAttemptId) `
        -Message "Failed API call does not record a published attempt"
    Assert-True -Condition ($null -eq $Record.PSObject.Properties["publishedCommentId"]) `
        -Message "Failed API call does not record a published comment"

    $Audit = Read-LastAuditEntry -LogFilePath $Env.LogFile
    Assert-True -Condition ($null -ne $Audit -and $Audit.event -eq "publish" -and
        $Audit.result -eq "failed") `
        -Message "Audit records the failed publication explicitly"
    Assert-Contains -Haystack ([string]$Audit.detail) `
        -Needle "GitHub comment creation failed" `
        -Message "Audit failure detail records the API error"
    Assert-True -Condition ($null -eq $Audit.commentId) `
        -Message "Audit does not claim a comment ID for a failed create"
}

function Test-ReadbackFailureRecovery {
    Write-Host "`n--- Read-back failure and recovery tests ---"
    $Env = New-PublicationTestEnvironment -Name "readback-failure" `
        -ResultText "Safe local result for read-back test."
    $env:FAKE_GH_SCENARIO = "readback-fail"

    $Thrown = $null
    try {
        $Ignored = @(
            & {
                Invoke-Publication -IssueNumber $Env.IssueNumber `
                    -StateDirectory $Env.StateDirectory `
                    -LogDirectory $Env.LogDirectory
            } 6>&1
        )
    }
    catch {
        $Thrown = $_
    }

    Assert-True -Condition ($null -ne $Thrown) `
        -Message "Read-back failure throws an explicit error"
    if ($null -ne $Thrown) {
        Assert-Contains -Haystack ([string]$Thrown.Exception.Message) `
            -Needle "Comment was created but read-back verification failed" `
            -Message "Read-back failure warns that the comment was created"
        Assert-Contains -Haystack ([string]$Thrown.Exception.Message) `
            -Needle "CommentId=4242" `
            -Message "Read-back failure exposes the created comment ID"
        Assert-Contains -Haystack ([string]$Thrown.Exception.Message) `
            -Needle "#issuecomment-4242" `
            -Message "Read-back failure exposes the created comment URL"
    }

    $Fake = Read-FakeGhState -Path $Env.FakeStateFile
    Assert-True -Condition (@($Fake.comments).Count -eq 1) `
        -Message "Read-back failure leaves the created comment intact"
    $Record = Read-PersistentRecord -StateFilePath $Env.StateFilePath
    Assert-True -Condition ([string]$Record.unverifiedAttemptId -eq $Env.AttemptId) `
        -Message "State records the unverified attempt ID"
    Assert-True -Condition ([long]$Record.unverifiedCommentId -eq 4242) `
        -Message "State records the unverified comment ID"
    Assert-True -Condition ($null -eq $Record.publishedAttemptId) `
        -Message "Unverified comment is not marked published"
    Assert-True -Condition ([string]$Record.unverifiedBodySha256 -eq
        (Get-TextHash ([string]$Fake.comments[0].body))) `
        -Message "State records the unverified comment body hash"

    $Audit = Read-LastAuditEntry -LogFilePath $Env.LogFile
    Assert-True -Condition ($null -ne $Audit -and $Audit.event -eq "publish" -and
        $Audit.result -eq "failed-after-create") `
        -Message "Audit records failure after comment creation"
    Assert-True -Condition ([long]$Audit.commentId -eq 4242) `
        -Message "Audit records the created comment ID"
    Assert-Contains -Haystack ([string]$Audit.commentUrl) `
        -Needle "#issuecomment-4242" `
        -Message "Audit records the created comment URL"

    # A retry must verify the existing comment instead of posting a duplicate.
    $env:FAKE_GH_SCENARIO = "success"
    $RecoveryOutput = ""
    $RecoveryThrown = $null
    try {
        $RecoveryOutput = @(
            & {
                Invoke-Publication -IssueNumber $Env.IssueNumber `
                    -StateDirectory $Env.StateDirectory `
                    -LogDirectory $Env.LogDirectory
            } 6>&1
        ) -join "`n"
    }
    catch {
        $RecoveryThrown = $_
    }

    Assert-True -Condition ($null -eq $RecoveryThrown) `
        -Message "Retry recovers the unverified publication without throwing"
    if ($null -ne $RecoveryThrown) {
        Write-Host ("Unexpected recovery error: " + $RecoveryThrown.Exception.Message) `
            -ForegroundColor Red
    }
    Assert-Contains -Haystack $RecoveryOutput `
        -Needle "Published and verified: https://github.com/$ExpectedRepository/issues/5#issuecomment-4242" `
        -Message "Recovery reports verified publication"

    $FakeAfter = Read-FakeGhState -Path $Env.FakeStateFile
    Assert-True -Condition (@($FakeAfter.comments).Count -eq 1) `
        -Message "Recovery does not create a duplicate comment"
    $PostCount = @($FakeAfter.calls | Where-Object {
        [string]$_ -match '--method POST'
    }).Count
    Assert-True -Condition ($PostCount -eq 1) `
        -Message "Recovery verifies the existing comment without another POST"

    $RecordAfter = Read-PersistentRecord -StateFilePath $Env.StateFilePath
    Assert-True -Condition ([string]$RecordAfter.publishedAttemptId -eq $Env.AttemptId) `
        -Message "Recovery marks the attempt as published"
    Assert-True -Condition ([long]$RecordAfter.publishedCommentId -eq 4242) `
        -Message "Recovery preserves the comment ID"
    Assert-True -Condition ($null -eq $RecordAfter.PSObject.Properties["unverifiedAttemptId"]) `
        -Message "Recovery clears unverified publication fields"

    $AuditAfter = Read-LastAuditEntry -LogFilePath $Env.LogFile
    Assert-True -Condition ($null -ne $AuditAfter -and $AuditAfter.event -eq "publish" -and
        $AuditAfter.result -eq "completed") `
        -Message "Recovery audit records a completed publication"
}

function Test-ExactPublishApprovalCancellation {
    Write-Host "`n--- Exact PUBLISH approval tests ---"
    $Env = New-PublicationTestEnvironment -Name "cancelled" `
        -ResultText "Safe result requiring exact approval."
    $global:TestReadHostResponse = "Publish"

    $Output = @(
        & {
            Invoke-Publication -IssueNumber $Env.IssueNumber `
                -StateDirectory $Env.StateDirectory `
                -LogDirectory $Env.LogDirectory
        } 6>&1
    ) -join "`n"
    $global:TestReadHostResponse = "PUBLISH"

    Assert-Contains -Haystack $Output -Needle "Cancelled. No GitHub write." `
        -Message "Non-exact PUBLISH approval cancels publication"
    $Fake = Read-FakeGhState -Path $Env.FakeStateFile
    Assert-True -Condition (@($Fake.comments).Count -eq 0) `
        -Message "Cancelled publication creates no comment"
    Assert-True -Condition (@($Fake.calls | Where-Object {
        [string]$_ -match '--method POST'
    }).Count -eq 0) `
        -Message "Cancelled publication performs no POST"
    $Audit = Read-LastAuditEntry -LogFilePath $Env.LogFile
    Assert-True -Condition ($null -ne $Audit -and $Audit.event -eq "publish" -and
        $Audit.result -eq "cancelled") `
        -Message "Cancelled publication is recorded in the audit log"
}

try {
    foreach ($TestName in @(
        "Redaction",
        "SuccessfulPublication",
        "ApiFailure",
        "ReadbackFailureRecovery",
        "ExactPublishApprovalCancellation"
    )) {
        try {
            & "Test-$TestName"
        }
        catch {
            $script:FailCount++
            Write-Host "FAIL: Test-$TestName threw: $($_.Exception.Message)" `
                -ForegroundColor Red
        }
    }
}
finally {
    $env:PATH = $OriginalPath
    Remove-Item Env:FAKE_GH_STATE_FILE -ErrorAction SilentlyContinue
    Remove-Item Env:FAKE_GH_SCENARIO -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $TestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:FailCount -gt 0) {
    Write-Host "`nFAILED: $($script:FailCount) assertion(s) failed; $($script:PassCount) passed." `
        -ForegroundColor Red
    exit 1
}
Write-Host "`nPASSED: $($script:PassCount) assertions passed." -ForegroundColor Green
exit 0
