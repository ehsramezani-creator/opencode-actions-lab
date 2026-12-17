param(
    [Parameter(Mandatory)]
    [ValidateRange(1,2147483647)]
    [int]$IssueNumber
)

$ErrorActionPreference = "Stop"

# gh.exe is a native process. Force UTF-8 for both its stdout decoding and
# PowerShell pipeline input so Unicode JSON survives the native boundary.
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
$ExpectedRepo = "ehsramezani-creator/opencode-actions-lab"
$RequiredLabel = "opencode:ready"
$MaxTitleLength = 300
$MaxBodyLength = 12000
$MaxSummaryLength = 5000
$MaxCommentLength = 12000
$MaxResultFileBytes = 2 * 1024 * 1024
$LogDir = "$HOME\opencode-actions-lab-logs"
$LogFile = Join-Path $LogDir "audit.jsonl"

. "$PSScriptRoot\Request-State.ps1"
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null

function ConvertTo-SafeResultText([AllowNull()][string]$Text) {
    if ($null -eq $Text) { return "" }

    # Remove ANSI escape sequences and caret-escaped representations.
    $Text = [regex]::Replace(
        $Text,
        '\x1B(?:\[[0-?]*[ -/]*[@-~]|[@-_])',
        ''
    )
    $Text = [regex]::Replace(
        $Text,
        '\^\[\[(?:[0-?]*[ -/]*[@-~])',
        ''
    )

    # Common credential formats: named secrets, bearer auth, provider tokens,
    # URL credentials, chat tokens, and PEM private-key blocks.
    $CapturePatterns = @(
        '(?i)(\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|secret|credential)\b\s*["'']?\s*[:=]\s*["'']?)[^,\s"'']+',
        '(?i)(\bAuthorization\s*:\s*Bearer\s+)[A-Za-z0-9._~+/=-]+',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@'
    )
    $PlainPatterns = @(
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\bAKIA[0-9A-Z]{16}\b',
        '\bxox[baprs]-[A-Za-z0-9-]{10,}\b'
    )

    foreach ($Pattern in $CapturePatterns) {
        $Text = [regex]::Replace($Text, $Pattern, '$1[REDACTED]')
    }
    foreach ($Pattern in $PlainPatterns) {
        $Text = [regex]::Replace($Text, $Pattern, '[REDACTED]')
    }
    $Text = [regex]::Replace(
        $Text,
        '(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----.*?-----END (?:RSA |EC |OPENSSH )?PRIVATE KEY-----',
        '[REDACTED PRIVATE KEY]'
    )
    return $Text
}

function Test-ContainsSensitiveData([AllowNull()][string]$Text) {
    if ($null -eq $Text) { return $false }

    # Defense in depth: block publication if anything still resembles a
    # credential, even when a less common format was not redacted above.
    $Patterns = @(
        '(?i)\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|secret|credential)\b\s+[A-Za-z0-9._~+/=-]{8,}',
        '(?i)(\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|secret|credential)\b\s*["'']?\s*[:=]\s*["'']?)[A-Za-z0-9._~+/=-]{8,}',
        '(?i)\bAuthorization\s*:\s*Bearer\s+[A-Za-z0-9._~+/=-]+',
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\bAKIA[0-9A-Z]{16}\b',
        '\bxox[baprs]-[A-Za-z0-9-]{10,}\b',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@',
        '(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----'
    )

    foreach ($Pattern in $Patterns) {
        if ([regex]::IsMatch($Text, $Pattern)) { return $true }
    }
    return $false
}

function Get-TextHash([AllowNull()][string]$Text) {
    if ($null -eq $Text) { $Text = "" }
    $Normalized = $Text.Replace("`r`n", "`n").Replace("`r", "`n")
    $Bytes = [Text.Encoding]::UTF8.GetBytes($Normalized)
    return [Convert]::ToHexString(
        [Security.Cryptography.SHA256]::HashData($Bytes)
    ).ToLowerInvariant()
}

function Write-Audit([string]$Event, [string]$Result) {
    $Entry = [ordered]@{
        timestamp = [DateTime]::UtcNow.ToString("o")
        issue = $IssueNumber
        event = $Event
        result = $Result
    }
    $AuditJson = $Entry | ConvertTo-Json -Compress
    try {
        [IO.File]::AppendAllText(
            $LogFile,
            $AuditJson + [Environment]::NewLine,
            [Text.UTF8Encoding]::new($false)
        )
    } catch {
        $FallbackLog = Join-Path $StateDirectory 'audit-fallback.jsonl'
        [IO.File]::AppendAllText(
            $FallbackLog,
            $AuditJson + [Environment]::NewLine,
            [Text.UTF8Encoding]::new($false)
        )
        Write-Warning "Primary audit log failed; event saved to $FallbackLog"
    }
}

function Get-IssueSnapshot {
    $Json = gh issue view $IssueNumber --repo $ExpectedRepo `
        --json number,title,body,url,state,labels | Out-String
    if ($LASTEXITCODE -ne 0) { throw "GitHub issue retrieval failed." }
    try {
        return ($Json | ConvertFrom-Json)
    }
    catch {
        throw "GitHub issue response was not valid JSON."
    }
}

function Assert-IssueSnapshot {
    param(
        $Issue,
        [AllowNull()][string]$ExpectedFingerprint
    )

    if ($null -eq $Issue) { throw "GitHub issue response was empty." }
    if ([string]$Issue.state -ne "OPEN" -or [int]$Issue.number -ne $IssueNumber) {
        throw "Issue is not open or number mismatch."
    }

    $Title = [string]$Issue.title
    $Body = [string]$Issue.body
    if ($Title.Length -gt $MaxTitleLength -or $Body.Length -gt $MaxBodyLength) {
        throw "Issue exceeds permitted size."
    }

    $ActualFingerprint = Get-RequestFingerprint -Repository $ExpectedRepo `
        -IssueNumber $IssueNumber -Title $Title -Body $Body

    if ($ExpectedFingerprint -and $ActualFingerprint -ne $ExpectedFingerprint) {
        throw "Issue fingerprint changed. Publication rejected."
    }

    if (@($Issue.labels | Where-Object { $_.name -ceq $RequiredLabel }).Count -eq 0) {
        throw "Required label missing."
    }

    return $ActualFingerprint
}

function Get-AgentRecord {
    $State = Read-AgentState
    $Records = @($State.requests)
    $Record = $Records | Where-Object {
        [int]$_.issueNumber -eq $IssueNumber
    } | Select-Object -First 1

    return [pscustomobject]@{
        State = $State
        Records = $Records
        Record = $Record
    }
}

function Get-CommentById {
    param([long]$CommentId)

    if ($CommentId -le 0) { throw "Invalid comment ID." }

    $Json = gh api "repos/$ExpectedRepo/issues/comments/$CommentId" | Out-String
    if ($LASTEXITCODE -ne 0) { throw "GitHub comment read-back failed." }

    try {
        $Comment = $Json | ConvertFrom-Json
    }
    catch {
        throw "Comment read-back response was not valid JSON."
    }

    if ($null -eq $Comment.id -or [long]$Comment.id -ne $CommentId) {
        throw "Comment read-back identity mismatch."
    }
    return $Comment
}

function Publish-Comment {
    param([string]$Body)

    $Payload = @{ body = $Body } | ConvertTo-Json -Compress
    $Json = $Payload | gh api --method POST `
        "repos/$ExpectedRepo/issues/$IssueNumber/comments" `
        --input - | Out-String
    if ($LASTEXITCODE -ne 0) { throw "GitHub comment creation failed." }

    try {
        $Comment = $Json | ConvertFrom-Json
    }
    catch {
        throw "Comment creation response was not valid JSON."
    }

    if ($null -eq $Comment.id -or [long]$Comment.id -le 0) {
        throw "GitHub did not return a comment ID."
    }
    return $Comment
}

function Assert-PublishedBody {
    param([string]$Body, $Comment)

    $Expected = $Body.Replace("`r`n", "`n").Replace("`r", "`n")
    $Actual = ([string]$Comment.body).Replace("`r`n", "`n").Replace("`r", "`n")

    $ExpectedHash = Get-TextHash $Expected
    $ActualHash = Get-TextHash $Actual

    if ($ActualHash -ne $ExpectedHash) {
        $Limit = [Math]::Min($Expected.Length, $Actual.Length)
        $FirstDifference = 0

        while (
            $FirstDifference -lt $Limit -and
            $Expected[$FirstDifference] -ceq $Actual[$FirstDifference]
        ) {
            $FirstDifference++
        }

        $ExpectedCode = if ($FirstDifference -lt $Expected.Length) {
            [int][char]$Expected[$FirstDifference]
        } else { -1 }

        $ActualCode = if ($FirstDifference -lt $Actual.Length) {
            [int][char]$Actual[$FirstDifference]
        } else { -1 }

        throw (
            "Comment content mismatch. " +
            "ExpectedLength=$($Expected.Length); " +
            "ActualLength=$($Actual.Length); " +
            "FirstDifferenceIndex=$FirstDifference; " +
            "ExpectedCharCode=$ExpectedCode; " +
            "ActualCharCode=$ActualCode; " +
            "ExpectedSHA256=$ExpectedHash; " +
            "ActualSHA256=$ActualHash"
        )
    }

    return $true
}
function Test-ExistingPublication {
    param($Record)

    $CommentId = [long]$Record.publishedCommentId
    $Comment = Get-CommentById -CommentId $CommentId
    $StoredHash = [string]$Record.publishedBodySha256

    if ($StoredHash) {
        $ActualHash = Get-TextHash ([string]$Comment.body)
        if ($ActualHash -ne $StoredHash) {
            throw "Existing published comment no longer matches the recorded result. Refusing to repost."
        }
    }
    elseif ([string]$Comment.body -notmatch [regex]::Escape("attempt=$AttemptId")) {
        throw "Existing published comment could not be verified. Refusing to repost."
    }

    return $Comment
}

function Get-ResultArtifactText {
    param(
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$AttemptState
    )

    $ResultFile = Join-Path $LogDir "issue-$IssueNumber-$AttemptId.txt"
    if (!(Test-Path -LiteralPath $ResultFile -PathType Leaf)) {
        if ($AttemptState -eq "failed") {
            return [pscustomobject]@{
                Path = $ResultFile
                Text = "No result artifact was recorded for this failed attempt."
            }
        }
        throw "Completed attempt result artifact is missing."
    }

    $Info = Get-Item -LiteralPath $ResultFile
    if ($Info.Length -gt $MaxResultFileBytes) {
        $Text = "Result artifact exceeded the permitted size and was omitted. Bytes: $($Info.Length)"
    }
    else {
        $Text = Get-Content -LiteralPath $ResultFile -Raw
    }
    if ($null -eq $Text) { $Text = "" }

    return [pscustomobject]@{
        Path = $ResultFile
        Text = [string]$Text
    }
}

function Get-BoundedSummary([AllowNull()][string]$Text) {
    $Safe = ConvertTo-SafeResultText $Text
    if ($null -eq $Safe) { $Safe = "" }
    if ($Safe.Length -gt $MaxSummaryLength) {
        $Safe = $Safe.Substring(0, $MaxSummaryLength) + "`n[SUMMARY TRUNCATED]"
    }
    return $Safe
}

function New-PublicationBody {
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$State,
        [Parameter(Mandatory)][string]$Summary,
        [Parameter(Mandatory)][string]$PublishedAtUtc,
        [Parameter(Mandatory)][string]$Marker
    )

    $Lines = @(
        $Marker
        '### OpenCode execution result'
        ''
        "- Issue: #$IssueNumber"
        "- Attempt: $AttemptId"
        "- State: $State"
        "- Model selection: OpenCode configuration (not pinned by Local Agent)"
        "- Published: $PublishedAtUtc"
        ''
        '<details>'
        '<summary>Bounded redacted execution summary</summary>'
        ''
        '```'
        $Summary
        '```'
        ''
        '</details>'
    )
    return ($Lines -join "`n")
}

if (!(Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "GitHub CLI missing."
}

try {
    $Issue = Get-IssueSnapshot
    $Fingerprint = Assert-IssueSnapshot -Issue $Issue -ExpectedFingerprint $null

    Enter-AgentLock | Out-Null
    try {
        $Snapshot = Get-AgentRecord
        $Record = $Snapshot.Record

        if ($null -eq $Record) { throw "Request state record not found." }

        $AttemptId = [string]$Record.attemptId
        $AttemptState = [string]$Record.state
        $RecordFingerprint = [string]$Record.contentFingerprint

        if ([string]::IsNullOrWhiteSpace($AttemptId)) {
            throw "Request has no recorded attempt."
        }
        if ($RecordFingerprint -ne $Fingerprint) {
            throw "Request fingerprint does not match the GitHub issue. Publication rejected."
        }
        if ($AttemptState -notin @("completed", "failed")) {
            throw "Attempt state '$AttemptState' is not publishable."
        }

        $ParsedAttemptId = [guid]::Empty
        if (![guid]::TryParse($AttemptId, [ref]$ParsedAttemptId)) {
            throw "Recorded attempt ID is invalid."
        }

        if ([string]$Record.publishedAttemptId -eq $AttemptId -and
            [string]$Record.publishedCommentId) {
            $ExistingComment = Test-ExistingPublication -Record $Record
            Write-Host "Already published: $($ExistingComment.html_url)" -ForegroundColor Green
            Write-Audit "publish" "already-published"
            return
        }
    }
    finally {
        Exit-AgentLock
    }

    $Artifact = Get-ResultArtifactText -AttemptId $AttemptId -AttemptState $AttemptState
    $Summary = Get-BoundedSummary -Text $Artifact.Text

    if (Test-ContainsSensitiveData -Text $Summary) {
        throw "Sensitive data remained after redaction. Publication blocked."
    }

    $PublishedAtUtc = [DateTime]::UtcNow.ToString("o")
    $Marker = "<!-- opencode-agent-result issue=$IssueNumber attempt=$AttemptId -->"
    $Body = New-PublicationBody -IssueNumber $IssueNumber -AttemptId $AttemptId `
        -State $AttemptState -Summary $Summary -PublishedAtUtc $PublishedAtUtc `
        -Marker $Marker

    if ($Body.Length -gt $MaxCommentLength) {
        throw "Publication body exceeds permitted size."
    }
    if (Test-ContainsSensitiveData -Text $Body) {
        throw "Sensitive data detected in the publication body. Publication blocked."
    }

    Write-Host "`n=== PUBLICATION REVIEW ===" -ForegroundColor Cyan
    Write-Host "Repository: $ExpectedRepo"
    Write-Host "Issue: #$IssueNumber"
    Write-Host "Attempt: $AttemptId"
    Write-Host "State: $AttemptState"
    Write-Host "Result: $($Artifact.Path)"
    Write-Host "`n--- BEGIN REDACTED SUMMARY (UNTRUSTED) ---"
    Write-Host $Summary
    Write-Host "--- END REDACTED SUMMARY ---"

    $Approval = Read-Host "`nType exact PUBLISH to post this comment"
    if ($Approval -cne "PUBLISH") {
        Write-Audit "publish" "cancelled"
        Write-Host "Cancelled. No GitHub write."
        return
    }

    # Re-fetch from GitHub after approval; reject any content change.
    $FreshIssue = Get-IssueSnapshot
    $FreshFingerprint = Assert-IssueSnapshot -Issue $FreshIssue `
        -ExpectedFingerprint $Fingerprint
    if ($FreshFingerprint -ne $Fingerprint) {
        throw "Issue changed after review. Publication rejected."
    }

    $Comment = $null
    $CreatedNow = $false

    # Hold the shared lock across the write and read-back so two publisher
    # processes cannot both create a comment for the same attempt.
    Enter-AgentLock | Out-Null
    try {
        $Snapshot = Get-AgentRecord
        $Record = $Snapshot.Record

        if ($null -eq $Record) {
            throw "Request state record disappeared. Publication rejected."
        }
        if ([string]$Record.attemptId -ne $AttemptId -or
            [string]$Record.contentFingerprint -ne $Fingerprint -or
            [string]$Record.state -ne $AttemptState) {
            throw "Persistent state changed after approval. Publication rejected."
        }

        if ([string]$Record.publishedAttemptId -eq $AttemptId -and
            [string]$Record.publishedCommentId) {
            $Comment = Test-ExistingPublication -Record $Record
        }
        else {
            $Created = Publish-Comment -Body $Body
            $CreatedNow = $true

            try {
                $Comment = Get-CommentById -CommentId ([long]$Created.id)
                Assert-PublishedBody -Body $Body -Comment $Comment | Out-Null
            }
            catch {
                throw "Comment was created but read-back verification failed. Do not repost. Comment: $($Created.html_url) Error: $($_.Exception.Message)"
            }

            $Record | Add-Member -NotePropertyName publishedAtUtc `
                -NotePropertyValue $PublishedAtUtc -Force
            $Record | Add-Member -NotePropertyName publishedAttemptId `
                -NotePropertyValue $AttemptId -Force
            $Record | Add-Member -NotePropertyName publishedCommentId `
                -NotePropertyValue ([long]$Created.id) -Force
            $Record | Add-Member -NotePropertyName publishedCommentUrl `
                -NotePropertyValue ([string]$Comment.html_url) -Force
            $Record | Add-Member -NotePropertyName publishedBodySha256 `
                -NotePropertyValue (Get-TextHash $Body) -Force

            Save-AgentState -State ([pscustomobject]@{
                requests = @($Snapshot.Records)
            })
        }
    }
    finally {
        Exit-AgentLock
    }

    if ($CreatedNow) {
        Write-Host "Published and verified: $($Comment.html_url)" -ForegroundColor Green
        Write-Audit "publish" "completed"
    }
    else {
        Write-Host "Already published: $($Comment.html_url)" -ForegroundColor Green
        Write-Audit "publish" "already-published"
    }
}
catch {
    try { Write-Audit "publish" "failed" } catch { Write-Warning "Audit write failed." }
    throw
}
