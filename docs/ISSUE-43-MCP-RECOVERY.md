# Issue #43 — MCP Tool Availability Recovery

Last updated: 2026-12-19

## Purpose

Record the diagnosis and the narrowly scoped local configuration change made while preparing the supervised Issue #43 end-to-end attempt. This document is operational evidence, not a claim that the end-to-end path has passed.

## Observed failure

Two supervised Local Agent attempts for Issue #43 stopped before dispatch because the OpenCode child agent reported that the required `actions-runner` MCP tools were unavailable.

- Attempt 1: `77401f21-a811-4d6f-ac1f-e56065bd8b30`
- Attempt 2: `53219c4f-dba1-41c0-b7e4-9ec228bf8c9c`

Both attempts reported that the required MCP tools were unavailable. Neither dispatched a Python task; neither produced a task ID or workflow run. No GitHub result comment was published. The Publisher was exited with `q`, and no `PUBLISH` approval or GitHub write occurred.

## Configuration inspected

The project-level `opencode.jsonc` in the `opencode-actions-lab-run` worktree contains explicit allow rules for:

- `actions-runner_dispatch_python_task`
- `actions-runner_get_python_task_result`

It also allows `mcp.use` for the `actions-runner` server while denying other MCP servers. The two tool-specific allow rules and server allow rule were present during diagnosis.

The user's global OpenCode configuration at:

```text
%USERPROFILE%\.config\opencode\opencode.json
```

defines `actions-runner` as a local MCP server using:

```text
%LOCALAPPDATA%\OpenCode\actions-runner-mcp.cmd
```

with working directory:

```text
%USERPROFILE%\Documents\GitHub\opencode-actions-runner
```

The wrapper environment identifies repository `ehsramezani-creator/opencode-actions-runner` and state file `.opencode-actions-state.json`. The server timeout is 30000 ms.

## Local configuration change

On 2026-12-19, the global `actions-runner` server configuration was changed to explicitly set:

```json
"codemode": false
```

A pre-change backup was created alongside the global configuration:

```text
%USERPROFILE%\.config\opencode\opencode.json.before-codemode-fix
```

This is a machine-local configuration change. It is not part of this repository and is not automatically applied to another computer or a fresh clone.

## Diagnostic evidence after the change

A read-only diagnostic was run from the `opencode-actions-lab-run` worktree using the same pinned CLI, model, and `build` agent mode as the Local Agent invocation:

```powershell
& $opencode run --standalone --agent build --model "opencode/deepseek-v4.1-flash-free" "<read-only MCP tool availability diagnostic>"
```

The child OpenCode run reported both exact tools as available:

- `actions-runner_dispatch_python_task` — available
- `actions-runner_get_python_task_result` — available

The diagnostic explicitly did not call either tool. It did not dispatch a task, use shell, access secrets, or modify files.

## What this establishes — and what it does not

Established:

- The global MCP server configuration parses and includes `codemode: false`.
- A standalone OpenCode CLI run with the `build` agent can now see both required MCP tools in its toolset.
- The project policy contains explicit allow rules for those two tools and for the `actions-runner` MCP server.

Not yet established:

- That the Local Agent-launched child process receives and uses the same effective configuration in its actual execution context.
- That an MCP dispatch succeeds.
- That a GitHub Actions workflow completes and its result is retrieved.
- That the full Issue #43 end-to-end path passes.

Therefore, the codemode change is a promising diagnostic correction, not yet a verified Local Agent or end-to-end fix.

## Next controlled step — Issue #43

Only after reviewing the current Issue #43 body and the Local Agent's displayed request fingerprint, the user may provide a fresh exact `SEND` approval for one new attempt.

The Issue #43 task boundary remains:

1. Call `dispatch_python_task` exactly once with the issue-specified repository, ref, profile, and working directory.
2. Record the returned task ID.
3. Poll `get_python_task_result` using that same task ID until a valid terminal result is available.
4. Never dispatch a second task, retry dispatch, or substitute another task ID.
5. If either required MCP tool is unavailable, stop without dispatch.
6. Do not modify repositories, branches, files, install packages, use shell, or access secrets.
7. Do not publish a GitHub comment. `SEND` authorizes only the bounded dispatch-and-result retrieval task; publication requires a separate exact `PUBLISH` approval.

Capture the exact task ID, workflow run ID and URL, conclusion, result status, exit code, test output, and artifact metadata if the workflow actually runs. If dispatch does not occur, record that fact and stop.

## Approval and publication boundary

The two earlier attempts are consumed historical attempts and must not be reused. A new attempt requires a new interactive `SEND`. No `PUBLISH` approval has been given for this recovery work. Documentation updates and a pull request do not authorize execution or publication.
