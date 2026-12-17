# GitHub Actions — Python Tests

## Purpose

This manually triggered workflow runs Python unit tests on a GitHub-hosted Linux runner instead of the Windows Local Agent computer.

## Workflow

- File: `.github/workflows/python-tests.yml`
- Trigger: manual only (`workflow_dispatch`).
- Runner: GitHub-hosted `ubuntu-latest`.
- Python: 3.14.
- Test framework: Python standard-library `unittest`.
- Discovery directory: `tests/python/`.
- Test filename pattern: `test_*.py`.
- Timeout: 10 minutes.

## Security boundaries

- The workflow has `contents: read` permission only.
- It does not receive repository secrets.
- It does not write to the repository, create commits, push branches, modify Issues, or publish execution results.
- It does not connect to or execute code on the Windows computer.
- It executes test code from the selected Git ref. Run it only against code and tests you trust.
- The workflow fails explicitly if `tests/python/` or matching test files are missing; an empty test suite is not reported as a successful test run.

## How to run

After this change is merged into the default branch, open **Actions → Python tests → Run workflow**, select the branch containing the code and tests, and start it manually. Inspect the job logs and test output.

A successful run means the discovered unit tests passed. It does not prove that every behavior is correct or that untested code is safe.

## Relationship to the Local Agent

This workflow is a separate test stage. It does not start OpenCode or the Local Agent and does not change the existing manual `SEND` and `PUBLISH` approvals. Python source files and tests must be committed to the selected Git ref before the hosted runner can test them.
