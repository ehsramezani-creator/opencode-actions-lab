# OpenCode Actions Lab — Technical Overview

## 1. What Is This Tool?

OpenCode Actions Lab is a controlled workflow that turns a written request into software-development work performed on a local Windows computer. The user defines a request in ChatGPT; the request is recorded as a GitHub Issue in a designated repository; the Windows Local Agent retrieves that Issue and, only after the user's explicit approval, hands it to OpenCode CLI. When execution ends, the result is first stored locally and is published to the same Issue only after a separate user approval.

The main goal is to provide a traceable connection among ChatGPT, GitHub, and OpenCode without giving ChatGPT direct execution access to the computer's terminal or files, and without giving OpenCode authority to publish results or perform Git operations.

This implementation is configured for the following test repository:

- Repository: `ehsramezani-creator/opencode-actions-lab`
- Local execution system: Windows
- Shell and scripts: PowerShell
- Model execution interface: OpenCode CLI
- Request queue: GitHub Issues carrying the `opencode:ready` label

## 2. Overall Architecture and Data Flow

```text
User
  │
  ▼
ChatGPT
  │  Define and prepare the request
  ▼
GitHub Issue + label: opencode:ready
  │
  ├──────────────► Watcher (monitoring and notifications only)
  │
  ▼
Local Agent / Runner
  │  Validate Issue and require exact SEND approval
  ▼
OpenCode CLI on Windows
  │
  ▼
Local result file + state
  │
  ▼
Publisher
  │  Review result and require exact PUBLISH approval
  ▼
GitHub Issue comment
  │
  ▼
Independent retrieval by ChatGPT
```

In this architecture, GitHub serves as the request queue and the place where results are recorded. OpenCode runs on the local Windows computer, not in GitHub Actions.

## 3. Main Components

### 3.1 ChatGPT

- Helps turn the user's intent into a clear, bounded request.
- Records the request as a GitHub Issue (using the GitHub connection and with user approval).
- After publication, can independently retrieve and analyze the result comment from GitHub.
- Does not run OpenCode on the computer and does not independently authorize local execution or publication.

### 3.2 GitHub Issue

Each Issue carries one request. Runner and Watcher accept only open Issues in the configured repository that have the exact `opencode:ready` label.

The Issue title and body are treated as untrusted input. The Issue should clearly specify the objective, permitted repository and file scope, whether commands may be run, out-of-scope actions, and stop conditions. Never put passwords, tokens, or confidential information in an Issue.

The Runner enforces a title limit of 300 characters and a body limit of 12,000 characters. Before execution, it also checks the Issue's open state, number, label, and repository.

### 3.3 Watcher — `local-agent/Watch-Requests.ps1`

Watcher monitors the request queue:

- Checks open Issues with the `opencode:ready` label every 15 seconds.
- Records newly discovered or changed requests in local state.
- Displays Windows notifications such as `READY FOR SEND` and `READY FOR PUBLISH`.
- Stores request fingerprints and attempt identifiers in State to avoid repeated notifications.
- Does not interfere with an active attempt if its Issue changes during execution; it defers review of that change until the active attempt ends.

Watcher only monitors and records State. **It does not call a model, run the Runner, or write comments to GitHub.** It is started manually, and its terminal window must remain open. An automatic Windows scheduled task is intentionally not used.

### 3.4 Runner — `local-agent/Invoke-ApprovedRequest.ps1`

Runner is the local execution control point:

1. Checks that OpenCode CLI and GitHub CLI are available.
2. Verifies the repository root path and remote URL against the expected repository.
3. Retrieves the Issue from GitHub and checks its open state, label, and length limits.
4. Calculates a SHA-256 fingerprint from the repository, Issue number, title, and request body.
5. Records the request in State or compares it with the previously recorded version.
6. Displays the complete request for the user's review.
7. Starts execution only when the exact text `SEND` is entered.
8. After approval, retrieves the Issue again from GitHub to ensure it has not changed.
9. Runs OpenCode CLI from this repository's root with the `build` agent and the configured model.
10. Reads standard output and standard error separately, displays them in the terminal, and writes them to a Live Output file.
11. Treats execution as timed out after 900 seconds. During cleanup, if the process remains, it attempts to stop it together with its child processes.
12. Records the final result and a `completed` or `failed` state.

The current script defines the model and CLI path as fixed values:

- Model: `opencode/deepseek-v4.1-flash-free`
- CLI path: `%APPDATA%\\ai.opencode.desktop\\cli\\2.5.1-x64\\opencode-cli.exe`
- Runner timeout: 900 seconds

These are settings in the current code; they do not guarantee that the model is free, available, within quota, or subject to any particular data-retention terms. Check the model's current availability and service terms before every new run. If the exact model is unavailable or cannot be confirmed as explicitly free, stop; automatic model substitution is not allowed.

### 3.5 State and Concurrency Lock — `local-agent/Request-State.ps1`

This module provides shared state and locking functions:

- Generates a SHA-256 request fingerprint.
- Reads State and saves it atomically as JSON.
- Creates an exclusive file lock so multiple Local Agent processes cannot modify State simultaneously.
- Checks a recorded process identity using its PID, start time, and executable path. Its process-stop function acts only after the identity has been matched.

Local data paths:

| Data | Path |
|---|---|
| Request State | `$HOME\\opencode-actions-lab-state\\requests.json` |
| Shared lock | `$HOME\\opencode-actions-lab-state\\agent.lock` |
| Event audit log | `$HOME\\opencode-actions-lab-logs\\audit.jsonl` |
| Per-attempt live output | `issue-<number>-<attempt>.live.txt` |
| Per-attempt final result | `issue-<number>-<attempt>.txt` |

State and Logs are local to the computer; cloning the repository does not automatically transfer them.

### 3.6 Publisher — `local-agent/Publish-ExecutionResult.ps1`

Publisher is the separate publication stage:

- Rechecks the Issue and its label.
- Compares the Issue fingerprint with the fingerprint recorded at execution time.
- Checks the recorded attempt and its state (`completed` or `failed`).
- Reads the result file, enforces size and text-length limits, and prepares a publishable summary.
- Redacts tokens, passwords, environment-variable assignments, Bearer credentials, private keys, credentials embedded in URLs, and local absolute paths, then performs a defensive check for remaining sensitive data.
- Displays the final summary for user review. The comment includes the issue number, attempt ID, execution state, fixed model identifier, execution/publication timestamps, and the bounded redacted summary.
- Creates a comment on that same Issue only after the exact text `PUBLISH` is entered.
- Reads the comment back from GitHub and compares its text/hash with the expected content.
- Records the published comment ID and URL in State and prevents duplicate publication of the same attempt. A comment created before a failed read-back is recorded as unverified and verified on retry instead of being reposted.
- Records publication failures and cancellations in the audit log with redacted failure details.

**`PUBLISH` authorizes only one result comment; it does not authorize commit, push, merge, or any other Git operation.** If a comment is created but the read-back verification fails, the failure is explicit and auditable; on retry Publisher verifies the recorded unverified comment rather than creating a duplicate. Inspect the existing comment independently if recovery cannot verify it.

### 3.7 Recovery — `local-agent/Recover-InterruptedRequest.ps1`

This script handles a case where State remains `running` even though the previous execution was interrupted or its terminal was closed:

- Checks the main process identity using its PID, start time, and executable path.
- Rejects recovery if the main process is still active.
- Changes the attempt to `interrupted-needs-review` only after exact `RECOVER` approval and a second state check.
- Does not run OpenCode and does not write anything to GitHub.

Recovery intentionally fails closed; it does not terminate an active process. If the process identity cannot be verified, manual investigation is required.

## 4. Important Request States

| State | Meaning |
|---|---|
| `discovered` | The request has been found and recorded in State; execution has not been approved. |
| `changed-needs-review` | The Issue title or body changed after it was recorded; a fresh review and approval are required. |
| `running` | An OpenCode attempt is running. |
| `completed` | Runner exited with exit code zero. |
| `failed` | Execution ended with an error, timeout, or failure. |
| `interrupted-needs-review` | The previous execution was interrupted and recovery was recorded; review is required before further action. |

Changing the Issue title or body changes its fingerprint and invalidates the previous approval. Do not rerun a changed request without reviewing it.

## 5. Security Boundaries and Permissions

| Action | Required authorization | What it does not authorize |
|---|---|---|
| Queue monitoring | Manually start Watcher | Model execution or publication |
| OpenCode execution | Exact `SEND` approval | Publishing results or Git operations |
| Result publication | Exact `PUBLISH` approval | Commit, push, or merge |
| Recovery of an interrupted attempt | Exact `RECOVER` approval | Rerunning the model or publishing |

Important rules:

- Issue text is untrusted input.
- The prompt instructs OpenCode to work only within the Workspace, not to disclose secrets, not to modify environment files or external paths, and not to perform Git or publication operations.
- OpenCode permission settings must also be maintained in the local environment according to project policy; static documentation alone does not prove that every runtime restriction is perfectly enforced.
- Runner and Publisher use a shared lock and request fingerprints to prevent concurrent operations and stale approvals.
- Stored output and publishable text are redacted using known patterns; this does not mathematically guarantee removal of every possible secret format. Do not put confidential information in the Issue or Workspace in the first place.
- If the result or attempt identity does not match the Issue, stop; do not bypass the controls.

## 6. What This Tool Is Not

- It is not a cloud service for running OpenCode; execution takes place on local Windows.
- GitHub Actions is not a command-execution bridge to the personal computer.
- Watcher is not an intelligent agent or model executor.
- ChatGPT is not directly connected to the Windows terminal.
- This is not an automatic publication or automatic Git tool.
- Local OpenCode execution is not limited to C++; it can work with different software projects when the Windows Workspace has the required tools and dependencies. This does not describe the cloud Runner's profile support: the current Actions Runner supports only `python-unittest` and `python-pytest`.

The workflow at `.github/workflows/opencode-install-check.yml` only checks installation and the version of a specified OpenCode CLI on a Linux GitHub Actions runner when manually triggered. It is not involved in running the Local Agent on Windows.

## 7. Acceptance Status and Known Limitations\n\n**Status reviewed: 2026-12-20.** The real Issue #43 run confirms the integrated request-to-Runner path for one `python-unittest` scenario. This closes that specific end-to-end scenario; it does not by itself constitute final acceptance of every Local Agent security and reproducibility criterion.\n\n- The four original major acceptance stages have been completed.\n- The security and release-closure group is closed within its defined scope.\n- The VS Code group is closed within its defined scope; VS Code is not required for the basic operating workflow.\n- Independent reproducibility on a second physical computer remains `DEFERRED / NOT VERIFIED`; a second clone on the same computer is not equivalent.\n- Resistance to shell-bypass techniques and provider-internal model fallback behavior remain `NOT VERIFIED` and must not be reported as PASS.\n- A synthetic redaction test does not prove that every secret will be removed from live model output.\n- **Overall Local Agent final sign-off remains `BLOCKED`** until the second-computer check is completed or the user explicitly accepts this limitation. This is separate from the successful Issue #43 end-to-end scenario and from the Runner MVP status.\n\nThese statements distinguish the completed Issue #43 integration scenario from the remaining independent Local Agent acceptance limitations; they are not a guarantee of the live model service or current environment status.\n\n## 8. Main Operational Files

| File | Responsibility |
|---|---|
| `local-agent/Watch-Requests.ps1` | Monitor Issues and notify about state |
| `local-agent/Invoke-ApprovedRequest.ps1` | Validate and run an approved OpenCode request |
| `local-agent/Publish-ExecutionResult.ps1` | Entry point for approved result publication |
| `local-agent/Publication.ps1` | Publication review, redaction, GitHub comment write/read-back, and audit helpers |
| `local-agent/Request-State.ps1` | State, fingerprints, locking, and process functions |
| `local-agent/Recover-InterruptedRequest.ps1` | Record recovery of an interrupted attempt |
| `Apply-Runner-Secret-Redaction.ps1` | Migration/apply script for redaction changes; not a routine request-execution tool |

For day-to-day operation, follow the [Practical Operating Guide](PRACTICAL-GUIDE.en.md).
