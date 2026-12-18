$ErrorActionPreference = "Stop"

$ExpectedRepo = "ehsramezani-creator/opencode-actions-lab"
$RequiredLabel = "opencode:ready"
$Model = "opencode/deepseek-v4.1-flash-free"
$MaxTitleLength = 300
$MaxBodyLength = 12000
$MaxSummaryLength = 5000
$MaxCommentLength = 12000
$MaxResultFileBytes = 2 * 1024 * 1024
$AuditDetailLimit = 800

. "$PSScriptRoot\Request-State.ps1"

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

    # Never publish environment-variable assignments or variable dumps.
    $Text = [regex]::Replace(
        $Text,
        '(?im)^[ \t]*\$env:[A-Za-z_][A-Za-z0-9_]*[ \t]*=[ \t]*[^\r\n]*',
        '[REDACTED ENV]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?im)^[ \t]*[A-Z][A-Z0-9_]{2,}[ \t]*=[ \t]*[^\r\n]*',
        '[REDACTED ENV]'
    )

    # Common credential formats: named secrets, bearer auth, provider tokens,
    # URL credentials, chat tokens, and PEM private-key blocks.
    $CapturePatterns = @(
        '(?i)(\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|private[_-]?key|password|passwd|secret|credential|token)\b\s*["'']?\s*[:=]\s*["'']?)[^,\s"'']+',
        '(?i)(\bAuthorization\s*:\s*Bearer\s+)[A-Za-z0-9._~+/=-]+',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@'
    )
    $PlainPatterns = @(
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\b(?:AKIA|ASIA)[0-9A-Z]{16}\b',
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

    # Remove local absolute paths and user-profile path expressions.
    $Text = [regex]::Replace(
        $Text,
        '(?i)(?<![A-Za-z0-9])\\\\\?\\[A-Z]:[^\r\n]*',
        '[LOCAL_PATH]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?i)(?<![A-Za-z0-9])[A-Z]:[\\/][^\r\n]*',
        '[LOCAL_PATH]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?i)(?<![A-Za-z0-9])\\\\[A-Za-z0-9._$-]+\\[^\r\n]*',
        '[LOCAL_PATH]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?i)\bfile:/[^\s"'']*',
        '[LOCAL_PATH]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?i)(?<![A-Za-z0-9_./-])/(?:home|Users|root|tmp|var|opt|mnt|srv)/[^\s"'']*',
        '[LOCAL_PATH]'
    )
    $Text = [regex]::Replace(
        $Text,
        '(?i)(?<![A-Za-z0-9_])(?:%USERPROFILE%|\$env:USERPROFILE|\$HOME)(?:[\\/][^\s"'']*)?',
        '[LOCAL_PATH]'
    )

    return $Text
}

function Test-ContainsSensitiveData([AllowNull()][string]$Text) {
    if ($null -eq $Text) { return $false }

    # Defense in depth: block publication if anything still resembles a
    # credential, environment assignment, or local absolute path.
    $Patterns = @(
        '(?im)^[ \t]*\$env:[A-Za-z_][A-Za-z0-9_]*[ \t]*=[ \t]*[^\r\n]+',
        '(?im)^[ \t]*[A-Z][A-Z0-9_]{2,}[ \t]*=[ \t]*[^\r\n]+',
        '(?i)\b(?:api[_-]?key|access[_-]?token|refresh[_-]?token|auth[_-]?token|client[_-]?secret|private[_-]?key|password|passwd|secret|credential|token)\b\s*["'']?\s*[:=]\s*["'']?[A-Za-z0-9._~+/=-]{8,}',
        '(?i)\bAuthorization\s*:\s*Bearer\s+[A-Za-z0-9._~+/=-]+',
        '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]+',
        '\bgh[pousr]_[A-Za-z0-9]{20,}\b',
        '\bgithub_pat_[A-Za-z0-9_]{20,}\b',
        '\bsk-[A-Za-z0-9_-]{20,}\b',
        '\b(?:AKIA|ASIA)[0-9A-Z]{16}\b',
        '\bxox[baprs]-[A-Za-z0-9-]{10,}\b',
        '(?i)(https?://)[^/\s:@]+:[^/\s@]+@',
        '(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----',
        '(?i)(?<![A-Za-z0-9])[A-Z]:[\\/]',
        '(?i)(?<![A-Za-z0-9])\\\\[A-Za-z0-9._$-]+\\',
        '(?i)(?<![A-Za-z0-9_./-])/(?:home|Users|root|tmp|var|opt|mnt|srv)/',
        '(?i)\bfile:/',
        '(?i)(?<![A-Za-z0-9_])(?:%USERPROFILE%|\$env:USERPROFILE|\$HOME)(?:[\\/]|\b)'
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

function Format-PublicationTimestamp([AllowNull()][string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return "not-recorded" }
    try {
        $Parsed = [DateTimeOffset]::Parse(
            [string]$Value,
            [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::AssumeUniversal -bor
                [Globalization.DateTimeStyles]::AdjustToUniversal
        )
        return $Parsed.UtcDateTime.ToString(
            "o",
            [Globalization.CultureInfo]::InvariantCulture
        )
    }
    catch {
        return "not-recorded"
    }
}

function Write-PublicationAudit {
    param(
        [Parameter(Mandatory)][string]$LogFile,
        [Parameter(Mandatory)][string]$StateDirectory,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Event,
        [Parameter(Mandatory)][string]$Result,
        [AllowNull()][string]$Detail,
        [long]$CommentId = 0,
        [AllowNull()][string]$CommentUrl
    )

    $Entry = [ordered]@{
        timestamp = [DateTime]::UtcNow.ToString("o")
        issue = $IssueNumber
        event = $Event
        result = $Result
    }
    if ($CommentId -gt 0) { $Entry.commentId = $CommentId }
    if (![string]::IsNullOrWhiteSpace($CommentUrl)) {
        $Entry.commentUrl = $CommentUrl
    }
    if (![string]::IsNullOrWhiteSpace($Detail)) {
        $SafeDetail = ConvertTo-SafeResultText $Detail
        if ($SafeDetail.Length -gt $AuditDetailLimit) {
            $SafeDetail = $SafeDetail.Substring(0, $AuditDetailLimit) + "..."
        }
        $Entry.detail = $SafeDetail
    }

    $AuditJson = $Entry | ConvertTo-Json -Compress
    try {
        [IO.File]::AppendAllText(
            $LogFile,
            $AuditJson + [Environment]::NewLine,
            [Text.UTF8Encoding]::new($false)
        )
    }
    catch {
        New-Item -ItemType Directory -Path $StateDirectory -Force | Out-Null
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
    param(
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Repository
    )
    $Json = gh issue view $IssueNumber --repo $Repository `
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
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Repository,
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

    $ActualFingerprint = Get-RequestFingerprint -Repository $Repository `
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
    param([Parameter(Mandatory)][int]$IssueNumber)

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
    param(
        [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][long]$CommentId
    )

    if ($CommentId -le 0) { throw "Invalid comment ID." }

    $Json = gh api "repos/$Repository/issues/comments/$CommentId" | Out-String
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
    param(
        [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$Body
    )

    $Payload = @{ body = $Body } | ConvertTo-Json -Compress
    $Json = $Payload | gh api --method POST `
        "repos/$Repository/issues/$IssueNumber/comments" `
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
    param(
        $Record,
        [Parameter(Mandatory)][string]$Repository
    )

    $CommentId = [long]$Record.publishedCommentId
    $Comment = Get-CommentById -Repository $Repository -CommentId $CommentId
    $StoredHash = [string]$Record.publishedBodySha256
    $AttemptId = [string]$Record.attemptId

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

function Test-UnverifiedPublication {
    param(
        $Record,
        [Parameter(Mandatory)][string]$Repository
    )

    $CommentId = [long]$Record.unverifiedCommentId
    $StoredHash = [string]$Record.unverifiedBodySha256
    if ([string]::IsNullOrWhiteSpace($StoredHash)) {
        throw "Unverified publication has no recorded body hash. Refusing to repost."
    }

    $Comment = Get-CommentById -Repository $Repository -CommentId $CommentId
    $ActualHash = Get-TextHash ([string]$Comment.body)
    if ($ActualHash -ne $StoredHash) {
        throw "Previously created comment does not match the recorded result. Refusing to repost."
    }

    return $Comment
}

function Clear-UnverifiedRecordFields {
    param($Record)
    foreach ($PropertyName in @(
        "unverifiedAttemptId",
        "unverifiedCommentId",
        "unverifiedCommentUrl",
        "unverifiedBodySha256",
        "unverifiedPublishedAtUtc"
    )) {
        $Property = $Record.PSObject.Properties[$PropertyName]
        if ($null -ne $Property) {
            $Record.PSObject.Properties.Remove($PropertyName)
        }
    }
}

function Set-PublishedRecordFields {
    param(
        $Record,
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$PublishedAtUtc,
        $Comment,
        [Parameter(Mandatory)][string]$BodyHash
    )

    $Record | Add-Member -NotePropertyName publishedAtUtc `
        -NotePropertyValue $PublishedAtUtc -Force
    $Record | Add-Member -NotePropertyName publishedAttemptId `
        -NotePropertyValue $AttemptId -Force
    $Record | Add-Member -NotePropertyName publishedCommentId `
        -NotePropertyValue ([long]$Comment.id) -Force
    $Record | Add-Member -NotePropertyName publishedCommentUrl `
        -NotePropertyValue ([string]$Comment.html_url) -Force
    $Record | Add-Member -NotePropertyName publishedBodySha256 `
        -NotePropertyValue $BodyHash -Force
    Clear-UnverifiedRecordFields -Record $Record
}

function Get-ResultArtifactText {
    param(
        [Parameter(Mandatory)][string]$LogDirectory,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$AttemptId,
        [Parameter(Mandatory)][string]$AttemptState
    )

    $ResultFile = Join-Path $LogDirectory "issue-$IssueNumber-$AttemptId.txt"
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
        $Text = [IO.File]::ReadAllText($ResultFile)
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
    $Safe = [regex]::Replace($Safe, '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '')
    $Safe = $Safe.Replace('```', '[CODE FENCE]')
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
        [Parameter(Mandatory)][string]$StartedAtUtc,
        [Parameter(Mandatory)][string]$CompletedAtUtc,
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
        "- Model: $Model"
        "- Execution started: $StartedAtUtc"
        "- Execution completed: $CompletedAtUtc"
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

function Invoke-Publication {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$StateDirectory,
        [Parameter(Mandatory)][string]$LogDirectory
    )

    $ResolvedStateDirectory = [IO.Path]::GetFullPath($StateDirectory)
    $ResolvedLogDirectory = [IO.Path]::GetFullPath($LogDirectory)
    $script:StateDirectory = $ResolvedStateDirectory
    $script:StateFile = Join-Path $ResolvedStateDirectory "requests.json"
    $script:LockFile = Join-Path $ResolvedStateDirectory "agent.lock"

    New-Item -ItemType Directory -Path $ResolvedLogDirectory -Force | Out-Null
    $LogFile = Join-Path $ResolvedLogDirectory "audit.jsonl"

    $CreatedComment = $null
    $CommentCreatedNow = $false

    try {
        if (!(Get-Command gh -ErrorAction SilentlyContinue)) {
            throw "GitHub CLI missing."
        }

        $Issue = Get-IssueSnapshot -IssueNumber $IssueNumber -Repository $ExpectedRepo
        $Fingerprint = Assert-IssueSnapshot -Issue $Issue -IssueNumber $IssueNumber `
            -Repository $ExpectedRepo -ExpectedFingerprint $null

        $AlreadyPublished = $false
        $RecoveredUnverified = $false
        $VerifiedComment = $null

        Enter-AgentLock | Out-Null
        try {
            $Snapshot = Get-AgentRecord -IssueNumber $IssueNumber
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

            $StartedAtUtc = Format-PublicationTimestamp ([string]$Record.approvalAtUtc)
            $CompletedAtUtc = Format-PublicationTimestamp ([string]$Record.completedAtUtc)

            if ([string]$Record.publishedAttemptId -eq $AttemptId -and
                [string]$Record.publishedCommentId) {
                $VerifiedComment = Test-ExistingPublication -Record $Record `
                    -Repository $ExpectedRepo
                $AlreadyPublished = $true
            }
            elseif ([string]$Record.unverifiedAttemptId -eq $AttemptId -and
                [string]$Record.unverifiedCommentId) {
                $VerifiedComment = Test-UnverifiedPublication -Record $Record `
                    -Repository $ExpectedRepo

                $RecoveredPublishedAtUtc = Format-PublicationTimestamp `
                    ([string]$Record.unverifiedPublishedAtUtc)
                if ($RecoveredPublishedAtUtc -eq "not-recorded") {
                    $RecoveredPublishedAtUtc = [DateTime]::UtcNow.ToString("o")
                }
                $RecoveredHash = [string]$Record.unverifiedBodySha256
                Set-PublishedRecordFields -Record $Record -AttemptId $AttemptId `
                    -PublishedAtUtc $RecoveredPublishedAtUtc -Comment $VerifiedComment `
                    -BodyHash $RecoveredHash
                Save-AgentState -State ([pscustomobject]@{
                    requests = @($Snapshot.Records)
                })
                $RecoveredUnverified = $true
            }
        }
        finally {
            Exit-AgentLock
        }

        if ($AlreadyPublished) {
            Write-Host "Already published: $($VerifiedComment.html_url)" -ForegroundColor Green
            Write-PublicationAudit -LogFile $LogFile -StateDirectory $ResolvedStateDirectory `
                -IssueNumber $IssueNumber -Event "publish" -Result "already-published" `
                -CommentId ([long]$VerifiedComment.id) `
                -CommentUrl ([string]$VerifiedComment.html_url)
            return
        }
        if ($RecoveredUnverified) {
            Write-Host "Published and verified: $($VerifiedComment.html_url)" -ForegroundColor Green
            Write-PublicationAudit -LogFile $LogFile -StateDirectory $ResolvedStateDirectory `
                -IssueNumber $IssueNumber -Event "publish" -Result "completed" `
                -Detail "Verified previously created unverified comment." `
                -CommentId ([long]$VerifiedComment.id) `
                -CommentUrl ([string]$VerifiedComment.html_url)
            return
        }

        $Artifact = Get-ResultArtifactText -LogDirectory $ResolvedLogDirectory `
            -IssueNumber $IssueNumber -AttemptId $AttemptId -AttemptState $AttemptState
        $Summary = Get-BoundedSummary -Text $Artifact.Text

        if (Test-ContainsSensitiveData -Text $Summary) {
            throw "Sensitive data remained after redaction. Publication blocked."
        }

        $PublishedAtUtc = [DateTime]::UtcNow.ToString("o")
        $Marker = "<!-- opencode-agent-result issue=$IssueNumber attempt=$AttemptId -->"
        $Body = New-PublicationBody -IssueNumber $IssueNumber -AttemptId $AttemptId `
            -State $AttemptState -Summary $Summary -StartedAtUtc $StartedAtUtc `
            -CompletedAtUtc $CompletedAtUtc -PublishedAtUtc $PublishedAtUtc `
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

        $ApprovalText = [string](Read-Host "`nType exact PUBLISH to post this comment")
        if ($ApprovalText -cne "PUBLISH") {
            Write-PublicationAudit -LogFile $LogFile `
                -StateDirectory $ResolvedStateDirectory -IssueNumber $IssueNumber `
                -Event "publish" -Result "cancelled"
            Write-Host "Cancelled. No GitHub write."
            return
        }

        # Re-fetch from GitHub after approval; reject any content change.
        $FreshIssue = Get-IssueSnapshot -IssueNumber $IssueNumber `
            -Repository $ExpectedRepo
        $FreshFingerprint = Assert-IssueSnapshot -Issue $FreshIssue `
            -IssueNumber $IssueNumber -Repository $ExpectedRepo `
            -ExpectedFingerprint $Fingerprint
        if ($FreshFingerprint -ne $Fingerprint) {
            throw "Issue changed after review. Publication rejected."
        }

        $Comment = $null
        $CreatedNow = $false
        $VerifiedRecoveredInLock = $false

        # Hold the shared lock across the write and read-back so two publisher
        # processes cannot both create a comment for the same attempt.
        Enter-AgentLock | Out-Null
        try {
            $Snapshot = Get-AgentRecord -IssueNumber $IssueNumber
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
                $Comment = Test-ExistingPublication -Record $Record `
                    -Repository $ExpectedRepo
            }
            elseif ([string]$Record.unverifiedAttemptId -eq $AttemptId -and
                [string]$Record.unverifiedCommentId) {
                $RecoveredHash = [string]$Record.unverifiedBodySha256
                $Comment = Test-UnverifiedPublication -Record $Record `
                    -Repository $ExpectedRepo
                Set-PublishedRecordFields -Record $Record -AttemptId $AttemptId `
                    -PublishedAtUtc $PublishedAtUtc -Comment $Comment `
                    -BodyHash $RecoveredHash
                Save-AgentState -State ([pscustomobject]@{
                    requests = @($Snapshot.Records)
                })
                $VerifiedRecoveredInLock = $true
            }
            else {
                $Created = Publish-Comment -Repository $ExpectedRepo `
                    -IssueNumber $IssueNumber -Body $Body
                $CommentCreatedNow = $true
                $CreatedComment = $Created

                # Record the created comment before read-back so a failed
                # verification can never trigger an unintended duplicate post.
                $BodyHash = Get-TextHash $Body
                $Record | Add-Member -NotePropertyName unverifiedAttemptId `
                    -NotePropertyValue $AttemptId -Force
                $Record | Add-Member -NotePropertyName unverifiedCommentId `
                    -NotePropertyValue ([long]$Created.id) -Force
                $Record | Add-Member -NotePropertyName unverifiedCommentUrl `
                    -NotePropertyValue ([string]$Created.html_url) -Force
                $Record | Add-Member -NotePropertyName unverifiedBodySha256 `
                    -NotePropertyValue $BodyHash -Force
                $Record | Add-Member -NotePropertyName unverifiedPublishedAtUtc `
                    -NotePropertyValue $PublishedAtUtc -Force
                Save-AgentState -State ([pscustomobject]@{
                    requests = @($Snapshot.Records)
                })

                try {
                    $Comment = Get-CommentById -Repository $ExpectedRepo `
                        -CommentId ([long]$Created.id)
                    Assert-PublishedBody -Body $Body -Comment $Comment | Out-Null
                }
                catch {
                    $CreatedId = [long]$Created.id
                    $CreatedUrl = [string]$Created.html_url
                    throw (
                        "Comment was created but read-back verification failed. " +
                        "Do not repost. CommentId=$CreatedId; CommentUrl=$CreatedUrl; " +
                        "Error: $($_.Exception.Message)"
                    )
                }

                Set-PublishedRecordFields -Record $Record -AttemptId $AttemptId `
                    -PublishedAtUtc $PublishedAtUtc -Comment $Comment `
                    -BodyHash $BodyHash
                Save-AgentState -State ([pscustomobject]@{
                    requests = @($Snapshot.Records)
                })
                $CreatedNow = $true
            }
        }
        finally {
            Exit-AgentLock
        }

        if ($CreatedNow) {
            Write-Host "Published and verified: $($Comment.html_url)" -ForegroundColor Green
            Write-PublicationAudit -LogFile $LogFile `
                -StateDirectory $ResolvedStateDirectory -IssueNumber $IssueNumber `
                -Event "publish" -Result "completed" `
                -CommentId ([long]$Comment.id) -CommentUrl ([string]$Comment.html_url)
        }
        elseif ($VerifiedRecoveredInLock) {
            Write-Host "Published and verified: $($Comment.html_url)" -ForegroundColor Green
            Write-PublicationAudit -LogFile $LogFile `
                -StateDirectory $ResolvedStateDirectory -IssueNumber $IssueNumber `
                -Event "publish" -Result "completed" `
                -Detail "Verified previously created unverified comment." `
                -CommentId ([long]$Comment.id) -CommentUrl ([string]$Comment.html_url)
        }
        else {
            Write-Host "Already published: $($Comment.html_url)" -ForegroundColor Green
            Write-PublicationAudit -LogFile $LogFile `
                -StateDirectory $ResolvedStateDirectory -IssueNumber $IssueNumber `
                -Event "publish" -Result "already-published" `
                -CommentId ([long]$Comment.id) -CommentUrl ([string]$Comment.html_url)
        }
    }
    catch {
        $SafeDetail = ConvertTo-SafeResultText ([string]$_.Exception.Message)
        if ($SafeDetail.Length -gt $AuditDetailLimit) {
            $SafeDetail = $SafeDetail.Substring(0, $AuditDetailLimit) + "..."
        }
        $FailureResult = if ($CommentCreatedNow) {
            "failed-after-create"
        } else {
            "failed"
        }

        $CreatedCommentId = 0
        $CreatedCommentUrl = $null
        if ($null -ne $CreatedComment) {
            if ($null -ne $CreatedComment.id) {
                $CreatedCommentId = [long]$CreatedComment.id
            }
            $CreatedCommentUrl = [string]$CreatedComment.html_url
        }

        try {
            Write-PublicationAudit -LogFile $LogFile `
                -StateDirectory $ResolvedStateDirectory -IssueNumber $IssueNumber `
                -Event "publish" -Result $FailureResult -Detail $SafeDetail `
                -CommentId $CreatedCommentId -CommentUrl $CreatedCommentUrl
        }
        catch {
            Write-Warning "Audit write failed."
        }
        throw
    }
}
