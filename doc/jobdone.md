# Job Done — OpenCode Actions Lab

**Repository:** `ehsramezani-creator/opencode-actions-lab`  
**Branch tested:** `run`  
**Date:** 2026-12-20

This document records completed work supported by execution evidence. It does not expand the MVP scope or authorize future execution.

## 1. End-to-End acceptance through Local Agent and Actions Runner — 2026-12-20

- [x] GitHub Issue `#43` was used as the request entry point.
- [x] The Windows Local Agent security preflight passed with `SECURITY_PREFLIGHT=PASS`.
- [x] After the user's exact `SEND` approval, `Invoke-ApprovedRequest.ps1` revalidated the Issue and started OpenCode CLI 2.5.1 using `opencode/deepseek-v4.1-flash-free`.
- [x] OpenCode invoked `actions-runner_dispatch_python_task` exactly once. Task ID: `d3908d31-64ea-4f6f-a74c-8c6bdd8266e2`.
- [x] The dispatched task targeted `ehsramezani-creator/opencode-actions-lab`, ref `run`, profile `python-unittest`, working directory `.`.
- [x] OpenCode polled the same task using `actions-runner_get_python_task_result` seven times; no second task was dispatched.
- [x] The corresponding GitHub Actions workflow Run `50543864595` completed successfully. GitHub API readback confirms the hosted workflow came from Runner branch `main`, head SHA `eaa0e63a583050a09fa311869081d386339bd702`. The `run-task` job and its relevant checkout, setup, validation, execution, and artifact-upload steps succeeded.
- [x] The acceptance test output was one test run, `OK`, exit code 0.
- [x] The matching artifact was independently verified in the Runner repository: artifact ID `17332131619`, name `task-result-50543864595`, size 421 bytes, not expired, SHA-256 `41f7b705469565add4b981bc7a874654e1f688b0b3e282e46c13ec8ed41398e8`.
- [x] The execution result was first retained locally. No Issue publication occurred under the `SEND` approval.
- [x] After a separate explicit user authorization and exact `PUBLISH` confirmation, `Publish-ExecutionResult.ps1` published the result to Issue `#43`.
- [x] The resulting GitHub comment ID `7875328477` was verified by the publisher's readback and independently fetched from GitHub. Its marker tied it to Issue `43` and the same Attempt/Task ID.
- [x] The run did not push or publish source-code changes to the Lab repository.

**Acceptance result:** The real chain from Issue intake through Local Agent, OpenCode, MCP dispatch, GitHub Actions execution, result/artifact retrieval, and separately authorized publication to the original Issue succeeded.

**Scope limitation:** This is evidence for one real `python-unittest` scenario. It does not prove arbitrary-language support, arbitrary command execution, or automatic SEND/PUBLISH. Those approval boundaries remain separate.\n\n**Branch scope:** This run verifies the Local Agent/OpenCode-to-MCP integration against the Runner workflow deployed from `main`. It does not independently validate workflow/schema changes present only on Runner `dev`; those differences are tracked in the Runner repository's `doc/MVP.md`.\n