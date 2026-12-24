---
name: setup-shell
description: Set up shell script linting and formatting for a project — shellcheck and shfmt, wired into pre-commit and CI.
---

# Set up shell script linting

## What to install and configure

### 1. ShellCheck

Create `.shellcheckrc` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```ini
# Allow sourcing from paths that can't be followed
external-sources=true

# Disable specific rules if needed (keep this minimal)
# disable=SC1091
```

**Do not set `shell=` here.** A `shell=` key in `.shellcheckrc` overrides every script's shebang, so a `#!/bin/sh` script is checked as bash and POSIX-only findings (for example SC3010, `[[ ]]` in a POSIX script) are never reported. Let the dialect come from each script's shebang instead. A bash script must say so itself, either with a `#!/usr/bin/env bash` shebang or a `# shellcheck shell=bash` directive. If an existing `.shellcheckrc` already has a `shell=` key, suggest removing it and fixing whatever it was hiding.

### 2. shfmt

shfmt reads its config from `.editorconfig` (indent_style and indent_size). Confirm `.editorconfig` exists and has sane defaults for shell files. If not, add:

```ini
[*.sh]
indent_style = space
indent_size = 2
binary_next_line = true
switch_case_indent = true
```

### 3. .gitignore

No shell-specific entries needed. Confirm `setup-common` has already created a `.gitignore` with the standard entries (OS files, editor files, `.env`).

### 4. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/shellcheck-py/shellcheck-py
    rev: v0.11.0.1
    hooks:
      - id: shellcheck
        args: ["--severity=warning"]

  - repo: https://github.com/scop/pre-commit-shfmt
    rev: v3.14.1-1
    hooks:
      - id: shfmt
```

Use the `rev:` shown, not the latest tag. It is the estate pin from agentic-coding-config's `cloud/precommit-warm.yaml`, which the cloud bootstrap pre-builds, so a new repo's first commit in a sandbox needs no hook build. Bumps go through that file.

### 5. GitHub Actions workflow

ShellCheck takes seconds, so add it as a step of the `Checks` job in `.github/workflows/ci.yml`, which `setup-common` creates, rather than a job or a workflow of its own: GitHub bills every job in whole minutes, and a workflow with a `paths:` filter cannot block a merge (the standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate)). It runs on every pull request.

```yaml
      - name: ShellCheck
        if: ${{ !cancelled() }}
        uses: ludeeus/action-shellcheck@<full-sha> # <version>
        with:
          scandir: '.'
          version: v0.11.0
```

Keep `version:` in step with the pre-commit hook's `rev:`. Without it the action installs the newest ShellCheck, so a new release's warnings fail every pull request on scripts nobody changed.

If the repo has a separate ShellCheck job or workflow, replace it with this step, delete the old file, and take the old name out of the ruleset if it was required. Look up the latest pinned commit SHA for `ludeeus/action-shellcheck`. Its tags have no `v`, so the comment is `# 2.0.0`: `# v2.0.0` passes the offline zizmor hook and fails the online run in CI.

### 6. Verify

**Before formatting, find anything that reads shell source as text.** shfmt rewrites layout, redirects included (`> /dev/null 2>&1` becomes `>/dev/null 2>&1`), and a test or workflow step that greps shell source, or runs sed over it, for the original spelling then fails or, worse, silently matches nothing. Search the repo's tests, CI workflows and scripts for such matchers (for example `grep -rn "sed .*\.sh\|grep .*\.sh" tests .github scripts`, and any test that asserts on command text), and list what you find.

Then run `pre-commit run --all-files` to confirm hooks work. Fix any lint or formatting issues.

**After formatting, re-run every matcher you listed and prove it can still fail**: feed it input that should be rejected and check that it is. A matcher that now finds nothing has not passed, it has stopped working. Fix the matcher's pattern to the formatted spelling (for example `>/dev/null`), not the script.

## Important

- shfmt selects files by shebang as well as extension, so it also rewrites generated wrappers with no `.sh` extension (for example `gradlew`). Exclude those from the hook (`exclude:`) rather than reformatting them.
- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project has `.bash` or other non-`.sh` extensions, add `types_or: [bash, sh]` to the shellcheck hook.
