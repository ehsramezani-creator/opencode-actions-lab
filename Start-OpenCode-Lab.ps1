$ErrorActionPreference = "Stop"
$ExpectedRepo = "ehsramezani-creator/opencode-actions-lab"
$RepoPath = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd("\")
$GitRoot = git -C $RepoPath rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0 -or [IO.Path]::GetFullPath($GitRoot.Trim()).TrimEnd("\") -ine $RepoPath) { throw "This launcher must be located in the root of the opencode-actions-lab clone." }
$Origin = (git -C $RepoPath remote get-url origin).Trim()
if ($LASTEXITCODE -ne 0 -or $Origin -notin @("https://github.com/$ExpectedRepo.git","https://github.com/$ExpectedRepo","git@github.com:$ExpectedRepo.git")) { throw "This folder is not the expected GitHub repository." }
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
    "pwsh", "-NoProfile", "-NoExit", "-File", $PublishLoopScript
)
Write-Host "Opening three Windows Terminal tabs for: $RepoPath" -ForegroundColor Cyan
& $WindowsTerminal.Source @Arguments
if ($LASTEXITCODE -ne 0) { throw "Windows Terminal could not create the three tabs." }
