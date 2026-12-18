$ErrorActionPreference = "Stop"
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
[Console]::InputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom

$StateFile = $env:FAKE_GH_STATE_FILE
$Scenario = [string]$env:FAKE_GH_SCENARIO
if ([string]::IsNullOrWhiteSpace($StateFile) -or
    !(Test-Path -LiteralPath $StateFile -PathType Leaf)) {
    [Console]::Error.WriteLine("Fake gh state file is missing.")
    exit 2
}

$State = Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json
$ArgList = @($args | ForEach-Object { [string]$_ })
$CallText = $ArgList -join ' '
$ExistingCalls = @()
if ($null -ne $State.calls) { $ExistingCalls = @($State.calls) }
$State.calls = @($ExistingCalls) + @($CallText)

function Save-FakeState {
    [IO.File]::WriteAllText(
        $StateFile,
        ($State | ConvertTo-Json -Depth 15 -Compress),
        [Text.UTF8Encoding]::new($false)
    )
}

$InputText = ""
if ($ArgList -contains "--input") {
    $InputText = [Console]::In.ReadToEnd()
}

if ($ArgList.Count -ge 2 -and $ArgList[0] -eq "issue" -and $ArgList[1] -eq "view") {
    if ($Scenario -eq "issue-fail") {
        [Console]::Error.WriteLine("Simulated issue retrieval failure.")
        Save-FakeState
        exit 1
    }
    Save-FakeState
    Write-Output ($State.issue | ConvertTo-Json -Depth 10 -Compress)
    exit 0
}

if ($ArgList.Count -ge 2 -and $ArgList[0] -eq "api" -and
    ($ArgList -contains "POST") -and ($ArgList -contains "--input")) {
    if ($Scenario -eq "create-fail") {
        [Console]::Error.WriteLine("Simulated GitHub comment creation failure.")
        Save-FakeState
        exit 1
    }

    try {
        $Payload = $InputText | ConvertFrom-Json
    }
    catch {
        [Console]::Error.WriteLine("Simulated GitHub API rejected invalid JSON.")
        Save-FakeState
        exit 1
    }

    $Body = [string]$Payload.body
    if ([string]::IsNullOrWhiteSpace($Body)) {
        [Console]::Error.WriteLine("Simulated GitHub API rejected an empty comment body.")
        Save-FakeState
        exit 1
    }

    $NextId = 4242
    if ($null -ne $State.nextCommentId) { $NextId = [long]$State.nextCommentId }
    $IssueNumber = [int]$State.issue.number
    $Comment = [pscustomobject]@{
        id = $NextId
        body = $Body
        html_url = "https://github.com/ehsramezani-creator/opencode-actions-lab/issues/$IssueNumber#issuecomment-$NextId"
    }
    $ExistingComments = @()
    if ($null -ne $State.comments) { $ExistingComments = @($State.comments) }
    $State.comments = @($ExistingComments) + @($Comment)
    $State.nextCommentId = $NextId + 1
    Save-FakeState
    Write-Output ($Comment | ConvertTo-Json -Depth 10 -Compress)
    exit 0
}

if ($ArgList.Count -ge 2 -and $ArgList[0] -eq "api" -and
    $ArgList[1] -match '^repos/[^/]+/[^/]+/issues/comments/(\d+)$') {
    $CommentId = [long]$Matches[1]
    if ($Scenario -eq "readback-fail") {
        [Console]::Error.WriteLine("Simulated GitHub comment read-back failure.")
        Save-FakeState
        exit 1
    }
    $Found = @()
    if ($null -ne $State.comments) { $Found = @($State.comments) }
    $Comment = $Found | Where-Object {
        [long]$_.id -eq $CommentId
    } | Select-Object -First 1
    if ($null -eq $Comment) {
        [Console]::Error.WriteLine("Simulated comment not found.")
        Save-FakeState
        exit 1
    }
    Save-FakeState
    Write-Output ($Comment | ConvertTo-Json -Depth 10 -Compress)
    exit 0
}

if ($ArgList.Count -ge 2 -and $ArgList[0] -eq "api" -and
    $ArgList[1] -match '^repos/[^/]+/[^/]+/issues/\d+/comments$') {
    Save-FakeState
    $ExistingComments = @()
    if ($null -ne $State.comments) { $ExistingComments = @($State.comments) }
    if ($ExistingComments.Count -eq 0) {
        Write-Output "[]"
    }
    else {
        Write-Output ($ExistingComments | ConvertTo-Json -Depth 10 -Compress)
    }
    exit 0
}

[Console]::Error.WriteLine("Fake gh received an unexpected command: $CallText")
Save-FakeState
exit 1
