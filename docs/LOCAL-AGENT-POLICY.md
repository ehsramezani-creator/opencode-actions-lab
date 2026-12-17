# Local Agent Execution and Model Policy

Last updated: 2026-12-16

## Architecture

`ChatGPT ↔ GitHub Issues ↔ Windows Local Agent ↔ OpenCode`

The Local Agent executes on the user's Windows machine. GitHub Issues transport requests and execution-result comments; GitHub Actions does not provide remote access to that machine.

## Trust boundaries and operating model

- GitHub issue titles and bodies are untrusted input.
- The Watcher retrieves and displays open issues labelled `opencode:ready`. It is a read-only monitor with respect to model execution and GitHub publication: it makes no model calls, runs no requests, and creates no GitHub comments. It maintains local request/notification state and uses the shared lock.
- Watcher is started manually. Automatic sign-in startup and the removed Scheduled Task are out of scope.
- The supervised Runner is a separate operation. It validates the issue and approval state before invoking OpenCode.
- The Publisher is a separate operation and must obtain its own interactive approval.
- GitHub comment publication, commit, and push are distinct external writes. Each requires its own explicit approval.
- Preserve local changes, backups, credentials, runtime state, and logs. Do not perform destructive reset/clean/pull/rebase against a divergent working tree.

## OpenCode permissions — evidence limits

- The prepared clean clone's 27-rule OpenCode permission array was inspected using its `effect`, `action`, and `resource` schema. Static checks covered .env read/edit deny rules, glob/grep deny rules, and the shell ask default.
- Static inspection and successful parsing establish configuration contents only. They do not prove universal runtime enforcement, shell-bypass resistance, or path handling by every tool.
- Bounded runtime evidence: Issue #27 read attempts against harmless dummy `.env` and `.env.test` files were denied; the non-interactive shell approval request was rejected. Issue #28, with the dummy files confirmed present, returned explicit `Permission denied: edit` for both Edit attempts.
- Additional non-interactive shell probe on 2026-12-16: the configured `Write-Output` probe ran; `Get-Date`, `cmd.exe /c echo ...`, and nested `powershell.exe ...` each requested permission and were auto-rejected in non-interactive mode. Because rejection occurred through the non-interactive approval path, this is not conclusive proof of shell-bypass resistance.
- Do not broaden permissions merely to make a probe pass. If enforcement is ambiguous or a restriction is bypassed, stop.
- Shell-bypass resistance remains **NOT VERIFIED** and was explicitly accepted by the user as a sign-off limitation. Do not initiate further probes under the current project scope.

## OpenCode native security policy and Runner enforcement — 2026-12-17

- The repository now versions a native V2 `opencode.jsonc` for the exact `build` agent selected by Runner. It uses a deny-first permission list, then explicitly allows workspace read/edit, glob/grep, and questions; `.env` variants are denied for reads/edits except read-only `.env.example`.
- `external_directory:*` is hard-denied. Shell commands ask by default; direct Git, GitHub CLI, and common direct network commands are hard-denied. Subagents, web tools, browser, Code Mode, MCP servers, skills, and plugins are denied.
- `config/opencode-security.json` remains a human-readable policy manifest; it is not itself an OpenCode config file. `local-agent/Test-OpenCodeSecurity.ps1` validates the manifest, exact native rules, pinned CLI version, effective `build` permission suffix, loaded project config source, and absence of unreviewed higher-priority policy/agent/instruction sources.
- Runner invokes that guard once before request review and again after exact `SEND` plus issue-fingerprint revalidation, immediately before claiming execution. Any mismatch stops execution before the OpenCode process starts.
- The preflight uses only `opencode --version`, `opencode --standalone debug paths`, `opencode --standalone debug agents`, `opencode --standalone debug config`, and the read-only `opencode --standalone api permission.saved.list`; it also rejects XDG/global-config path overrides and any persistent project-scoped `Allow always` records. It makes no model request and no GitHub write.
- A global MCP server may remain configured in the user's local config; the project policy denies `mcp.use`, so configuration presence is not treated as permission to use it. OpenCode's project-scoped saved `Allow always` records are also enumerated through the read-only API; any record blocks Runner rather than silently weakening a shell `ask` rule. When a shell prompt is legitimately needed, choose `Allow once`; do not choose `Allow always`.
- This is policy enforcement inside OpenCode, not an OS sandbox. OpenCode shell scanning is best-effort and shell runs with the host user's filesystem/process/network authority. The shell approval default and direct-command denials reduce exposure but do not prove resistance to every indirect command or arbitrary executable.
- The source implementation is committed, but local effective-config preflight on the target Windows machine is still pending. Do not mark runtime enforcement PASS until the guard prints `SECURITY_PREFLIGHT=PASS`. No model call is required for that verification.

## Saved-output redaction and publication evidence

- PR #30 merged into `main` at `5f87b78c3ad1ed4288218f047a75ab7f7222c109`. It integrates the exact Runner `ConvertTo-SafeLogText` implementation that passed 10/10 focused synthetic redaction cases before merge.
- Issue #29 verified a bounded real saved-result artifact → Publisher redaction/detector → separately approved exact PUBLISH → one GitHub comment → Publisher read-back and independent ChatGPT read-back path. The published comment contained zero occurrences of the synthetic canary.
- This evidence does not prove universal redaction for every possible secret format or execution path.

## Model/provider policy

- Use only the exact model identifier selected by the user. The Runner pins `opencode/deepseek-v4.1-flash-free` and passes it explicitly through `--model`.
- The inspected Runner path does not automatically select an alternate model. This is PASS for that code path only.
- On 2026-12-16, the inspected OpenCode session database recorded `model.id=deepseek-v4.1-flash-free` and `model.providerID=opencode` on all five assistant messages in the tested session (variant `default`). This confirms the session's recorded model/provider metadata, not the ultimate backend model served by the provider.
- OpenCode/provider-internal model fallback remains **NOT VERIFIED** and was explicitly accepted by the user as a sign-off limitation. Do not describe it as passed or initiate additional probes under the current scope.
- Before any future inference, verify current model availability, pricing, limits, and provider data-retention terms. The 2026-12-16 documentation review is historical and does not establish current account availability or quota.
- No paid model, paid fallback, or automatic model selection is allowed. If the selected model is unavailable, rate-limited, or no longer explicitly free, stop and ask. Never silently substitute another model.
- The Watcher makes no model calls.

## Required approval sequence

1. Retrieve the issue and review its complete title/body, repository, issue number, and intended scope.
2. Display the request as untrusted text.
3. Only exact interactive `SEND` authorizes that reviewed task to run through OpenCode. SEND does not authorize publication.
4. Inspect the result artifact and execution state: attempt ID, issue number, exit code, and scope match.
5. Run the Publisher separately. It validates the issue, required label, request fingerprint, persistent attempt state, and result artifact; it redacts sensitive material and displays the proposed bounded summary.
6. Only exact interactive `PUBLISH` authorizes creation of one GitHub comment.
7. The Publisher reads the created comment back and compares normalized text/hash. Independently retrieve issue comments when validating publication.
8. Commit or push requires a new, separate explicit approval.

Never treat SEND as PUBLISH. Never treat PUBLISH as commit/push approval. No approval is implied by documentation changes.

## Publisher UTF-8 requirement

The Publisher must force UTF-8 at the native `gh.exe` boundary:

```powershell
$Utf8NoBom = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $Utf8NoBom
$OutputEncoding = $Utf8NoBom
```

- `[Console]::OutputEncoding` controls decoding of native process stdout in PowerShell.
- `$OutputEncoding` controls encoding of PowerShell pipeline text sent to native processes.
- Keep this setting inside the Publisher process; do not rely on an interactive shell's prior encoding state.
- Corrected Publisher live verification passed on Issue #12 after exact PUBLISH; comment ID `7681488021`; Publisher and independent ChatGPT read-back passed.
- Publisher idempotency uses persistent attempt state and the recorded comment ID. If a comment was created but read-back/hash verification fails, preserve it, independently fetch it, diagnose without another POST, and do not retry publication.
- Never run Publisher on diagnostic-only issues or without a valid matching completed/failed attempt record. Preserve historical comments.

## Runtime and recovery boundaries

- Runner captures stdout/stderr separately, uses persistent request/attempt state, and records live/result artifacts in the configured local logs directory.
- Recovery validates registered process identity and intentionally rejects recovery while the registered original process is active. It does not itself terminate that process tree.
- The separate controlled process-tree helper test is evidence for that helper only; it is not evidence that Recovery kills an active process.
- Watcher remains manual-start only.

## Current acceptance record

| Group | Status | Notes |
|---|---|---|
| Group 1 — Security and release closure | **REOPENED — SOURCE IMPLEMENTED / LOCAL PREFLIGHT PENDING** | Prior acceptance evidence remains; new fail-closed OpenCode security guard is committed but has not yet passed the target-machine no-model preflight. Shell-bypass resistance and provider-internal model fallback remain NOT VERIFIED. |
| Group 2 — VS Code task/runtime | **CLOSED — scoped PASS** | Watcher task entry-point and Extension Host restart/re-activation observed; no Runner, Publisher, model call, or GitHub write. |
| Group 3 — Independent clean-clone reproducibility | **DEFERRED / NOT VERIFIED** | Requires a separate physical computer, currently unavailable. A same-machine clone is not equivalent. |
| Final acceptance | **BLOCKED** | Local security-preflight activation and Group 3 independent clean-clone reproducibility remain outstanding. |

The sole active checklist is [REMAINING-TASKS.md](REMAINING-TASKS.md). Do not add tests, reviews, checks, or acceptance categories. Do not repeat closed work. Do not announce PROJECT COMPLETE until the local security preflight passes and Group 3 is completed or explicitly accepted as a limitation for sign-off.