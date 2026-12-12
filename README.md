# OpenCode Actions Lab

An isolated, public test repository for validating OpenCode in GitHub Actions.

## Safety rules

- This repository is separate from all existing project repositories.
- No existing repository is modified by this lab.
- No paid model, paid fallback, or automatic model selection is allowed.
- No model/API credentials are used in the initial setup workflow.
- Workflows are manual-only until cost and billing safeguards are verified.
- This is a public repository. Standard GitHub-hosted runners for public repositories are generally free; verify GitHub's current Actions billing terms before enabling any non-standard runner or paid service.

## Current status

1. Repository created.
2. A manual-only CLI installation verification workflow is committed at `.github/workflows/opencode-install-check.yml`. It installs the official `@opencode/cli` npm package pinned to v2.2.6 (the previous draft used the obsolete `opencode-ai` package; that was corrected before execution).
3. No model request has been made.
4. No OpenCode/Zen API key or billing method is configured by this repository.
5. The model catalog and account billing controls must be verified before an inference test.

## Planned test sequence

- [x] Repository visibility confirmed as public. Standard GitHub-hosted runner workflow remains manual-only.
- [ ] Run the install/version-only workflow (no model call).
- [ ] Verify the current OpenCode free-model catalog and exact model identifier.
- [ ] Verify that Zen auto-reload is disabled and no paid fallback is configured.
- [ ] Add a repository secret only if needed and only after those checks.
- [ ] Run one small, explicitly selected free-model test.
- [ ] Verify the run used the intended model and incurred $0 model/API cost.

## Local environment

The user's Windows machine already has OpenCode CLI v2.2.6 and GitHub CLI v2.96.0 installed. GitHub CLI authentication was confirmed. No local installation changes are required.
