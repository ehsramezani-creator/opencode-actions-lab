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

. "$PSScriptRoot\Publication.ps1"

Invoke-Publication -IssueNumber $IssueNumber `
    -StateDirectory (Join-Path $HOME "opencode-actions-lab-state") `
    -LogDirectory (Join-Path $HOME "opencode-actions-lab-logs")
