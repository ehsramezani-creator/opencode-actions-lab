$ErrorActionPreference = "Stop"
$ExpectedRepo = "ehsramezani-creator/opencode-actions-lab"
$CandidateRoots = @(
    $PSScriptRoot,
    (Get-Location).Path,
    (Join-Path $HOME "Documents\GitHub\opencode-actions-lab"),
    (Join-Path $HOME "opencode-actions-lab"),
    (Join-Path $HOME "source\repos\opencode-actions-lab")
) | Select-Object -Unique

$ValidRoots = [Collections.Generic.List[string]]::new()
foreach ($Candidate in $CandidateRoots) {
    if (!(Test-Path -LiteralPath $Candidate -PathType Container)) { continue }
    $GitRoot = git -C $Candidate rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -ne 0) { continue }
    $ResolvedRoot = [IO.Path]::GetFullPath($GitRoot.Trim()).TrimEnd("\")
    $Origin = (git -C $ResolvedRoot remote get-url origin 2>$null).Trim()
    if ($LASTEXITCODE -eq 0 -and $Origin -in @(
        "https://github.com/$ExpectedRepo.git",
        "https://github.com/$ExpectedRepo",
        "git@github.com:$ExpectedRepo.git"
    )) {
        if ($ResolvedRoot -notin $ValidRoots) { $ValidRoots.Add($ResolvedRoot) }
    }
}

if ($ValidRoots.Count -eq 0) {
    throw "Could not locate the expected opencode-actions-lab clone. Checked the launcher's folder, current folder, and common clone locations."
}
if ($ValidRoots.Count -gt 1) {
    throw "Multiple matching opencode-actions-lab clones were found. Run the launcher from the intended clone to disambiguate."
}
$RepoPath = $ValidRoots[0]
$WatcherScript = Join-Path $RepoPath "local-agent\Watch-Requests.ps1"
$ReceiveScript = Join-Path $RepoPath "local-agent\Receive-Requests.ps1"
$PublishLoopScript = Join-Path $RepoPath "local-agent\Publish-Requests.ps1"
foreach ($Path in @($WatcherScript, $ReceiveScript, $PublishLoopScript)) { if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Required script missing: $Path" } }
$WindowsTerminal = Get-Command "wt.exe" -ErrorAction SilentlyContinue
if (!$WindowsTerminal) { throw "Windows Terminal (wt.exe) was not found. Install or enable Windows Terminal, then retry." }
$Arguments = @(
    "-w", "OpenCode-Actions-Lab",
    "new-tab", "--title", "Terminal 1 — Watcher", "--suppressApplicationTitle", "--startingDirectory", $RepoPath,
    "pwsh", "-NoProfile", "-NoExit", "-File", $WatcherScript,
    ";",
    "new-tab", "--title", "Terminal 2 — Receive", "--suppressApplicationTitle", "--startingDirectory", $RepoPath,
    "pwsh", "-NoProfile", "-NoExit", "-File", $ReceiveScript,
    ";",
    "new-tab", "--title", "Terminal 3 — Publish", "--suppressApplicationTitle", "--startingDirectory", $RepoPath,
    "pwsh", "-NoProfile", "-NoExit", "-File", $PublishLoopScript,
    ";",
    "focus-tab", "-t", "0"
)
Write-Host "Opening three Windows Terminal tabs for: $RepoPath" -ForegroundColor Cyan
& $WindowsTerminal.Source @Arguments
if ($LASTEXITCODE -ne 0) { throw "Windows Terminal could not create the three tabs." }
