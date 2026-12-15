# Local Agent Implementation Status

Last updated: 2026-12-15

## Current authoritative status

### Accepted and closed
- The four original acceptance stages remain accepted: Runner success/failure/timeout; supervised OpenCode with exact `SEND`; GitHub publication/read-back; supervised end-to-end cycle.
- Corrected Publisher live verification passed on Issue #12. Attempt: `32d16990-f9cf-4dc6-aeeb-4593ed892ee3`; comment: `7681488021`; Publisher read-back and independent ChatGPT read-back passed.
- PR #16 is merged into `main` at `d06f93530b8bb0b00962c5477f572d011b76ebe3`. Its Local Agent source transfer and Runner/isolated-test clone-path fixes are included. The VS Code extension's Home-based state/log paths align with Runner and Request-State.
- PR #20 documentation update is merged at `585bf92a10fb4fc13ec5226dabca3dbde4ec8117`.
- PR #16 source review was static, not a Windows runtime acceptance test.

### Watcher correction — isolated tests passed; live acceptance pending
- PR #21: [fix(watcher): do not interrupt running requests on issue edits](https://github.com/ehsramezani-creator/opencode-actions-lab/pull/21)
- Branch: `fix/watcher-noninterrupting`; commit: `74acc51f1f8231ffe61cfa2076390ed6b182edd2`.
- The change leaves a running request and its process/attempt identity untouched when its Issue content changes. Once the request is no longer running, the changed Issue is marked `changed-needs-review` and old approval/attempt/process metadata is cleared.
- Windows PowerShell parser check passed.
- Isolated execution of the actual extracted change-detection branch passed for both cases: edit while running; edit after completion.
- These tests did not run the actual Watcher polling loop or a real child process. PR #21 remains a draft and is not merged into `main`. Do not claim full Watcher runtime acceptance.

## Remaining acceptance work
1. Run the actual Watcher in Windows and verify Issue edits during a registered running process do not stop it or alter its active attempt; verify the edit is flagged for review after completion.
2. Review PR #21 and merge only with separate explicit user approval after runtime acceptance.
3. Complete the remaining fresh-clone Stage 6 checks: model no-fallback, runtime permission allow/deny, saved-output redaction, current model availability/cost, Publisher approval/read-back, and reproducibility.
4. Complete VS Code live-monitor/task/restart acceptance using an actual supervised run, including stream capture and process cleanup.
5. Perform only the necessary final supervised integration checks, with separate exact `SEND` and `PUBLISH` approvals.
6. Run the manual GitHub Actions CLI-install workflow only if that separate CI check is required.

## Preserved constraints
- Watcher is manual-start only; automatic Windows sign-in startup is intentionally out of scope.
- The prepared clone's `opencode.json`, runtime artifacts, and machine-specific state/log data remain local-only.
- Never rerun Issues #17–#19. Issue #17 has a publication-policy contradiction and is not a clean policy-compliant E2E pass.
- Preserve historical Publisher comments. Issue #12 is the successful corrected-Publisher live verification and must not be reposted.
- Exact `SEND` authorizes only the reviewed execution. Exact `PUBLISH` authorizes only the reviewed result publication. Neither authorizes Git commit/push; PR merge requires separate explicit approval.
- Do not overwrite or reset the user's divergent local repository or remove untracked files/backups.
