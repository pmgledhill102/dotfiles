---
name: setup-common
description: Set up the baseline development tooling for a project — pre-commit framework, gitleaks secret scanning, spell checking, Dependabot and the shared CI workflow. Run this first; the language-specific setup skills build on it.
---

# Set up common project tooling

## What to install and configure

### 1. EditorConfig

Create `.editorconfig` in the project root (if it doesn't already exist). If one exists, review it and suggest additions for any missing settings.

```ini
root = true

[*]
end_of_line = lf
insert_final_newline = true
trim_trailing_whitespace = true
charset = utf-8
indent_style = space
indent_size = 2

# Go and Python both indent by 4, but they cannot share a section: gofmt emits
# tabs and has no option not to, so a Go file left on the `[*]` default of
# `space` puts the editor and the formatter in a fight from the moment this
# file is stamped.
[*.go]
indent_style = tab
indent_size = 4

[*.py]
indent_size = 4

[Makefile]
indent_style = tab
```

### 2. pre-commit framework

Create `.pre-commit-config.yaml` in the project root (if it doesn't already exist). If one exists, review it and suggest adding any missing hooks from below.

```yaml
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v6.0.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-added-large-files
      - id: check-merge-conflict

  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.30.1
    hooks:
      # The v8.30.1 manifest lacks pass_filenames: false, and `gitleaks git`
      # takes no file arguments, so pre-commit's appended filenames fail every run.
      - id: gitleaks-system
        pass_filenames: false
```

Use the `rev:` shown, not the latest tag. It is the estate pin from agentic-coding-config's `cloud/precommit-warm.yaml`, which the cloud bootstrap pre-builds, so a new repo's first commit in a sandbox needs no hook build. Bumps go through that file.

Use `gitleaks-system`, not `gitleaks`. The plain id is `language: golang`, so pre-commit compiles gitleaks from source the first time it runs in a container, which takes about 30 seconds. The `-system` id runs the `gitleaks` binary on `PATH`; the workstation Brewfile and the cloud bootstrap both install it. It needs gitleaks 8.19 or later.

Keep `pass_filenames: false` on the hook. Without it, pre-commit appends the staged filenames to the command and `gitleaks git`, which takes at most one `[repo]` argument, exits 1 with `accepts at most 1 arg(s), received N` on every run that touches more than one file. This was reproduced on v8.30.1, the version the claim is verified for. If a later release's manifest sets it itself the line is redundant but harmless.

This hook is one of three gitleaks layers. Keep all three. On a personal account, GitHub's secret scanning and push protection are not available on private repos, so gitleaks is the only secret control those repos have:

- **The hook gives fast feedback.** It stops a secret before it becomes a commit, which is the only point where removing it is free. It only runs where pre-commit runs, though. A web edit on github.com, a fresh clone, or a `--no-verify` commit never meets it.
- **The CI step (step 7) is the layer that can't be skipped.** It runs on the server for every PR, and the ruleset sends every change to `main` through one, whatever the committer's machine had installed. It scans only the PR's commits, though.
- **The scheduled history scan (step 7) covers what both of those miss.** A secret committed before the hook existed, or one that got past both layers and was later deleted, is in history but not in any diff. So the diff-shaped layers report the repo as clean.

Do **not** run `pre-commit install` — nothing should write to `.git/hooks`. The config file is the source of truth, and it is enforced from two directions: a global pre-tool hook runs pre-commit on every `git commit`/`git push` the agent makes, and CI runs the same scanners as steps of its `Checks` job on every PR (step 7). CI does not run pre-commit itself, so a `-system` hook needs nothing installed on the runner. Manual terminal commits are CI-backed. Mention this model in the closing summary so the user knows why no git hook was installed.

If `pre-commit` is not installed, tell the user to install it (`brew install pre-commit`) and stop.

When adding hooks for a tool that is already a project or system dependency (prettier, eslint, golangci-lint, …), prefer a `repo: local` hook invoking the project's own binary over a `pre-commit/mirrors-*` repo — the mirrors pin their own copy of the tool, so the hook and the project can silently run different versions (and several mirrors are archived).

### 3. cspell (spell checking)

Create `cspell.json` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```json
{
  "version": "0.2",
  "language": "en-GB",
  "files": "\\.(md|txt|rst|yaml|yml)$",
  "ignorePaths": [
    "node_modules",
    "go.sum",
    "*.lock",
    ".git"
  ],
  "words": [
    "actionlint",
    "aquasecurity",
    "bandit",
    "brakeman",
    "bridgecrewio",
    "checkov",
    "chezmoi",
    "chezmoiexternal",
    "cleanups",
    "clippy",
    "coreutils",
    "cspell",
    "dependabot",
    "dotnet",
    "editorconfig",
    "endgroup",
    "errcheck",
    "eslint",
    "footgun",
    "frontmatter",
    "gitleaks",
    "godoc",
    "gofmt",
    "gofumpt",
    "goimports",
    "golangci",
    "gomod",
    "gosec",
    "gotchas",
    "govet",
    "govulncheck",
    "hadolint",
    "handoff",
    "hashicorp",
    "ineffassign",
    "jsdoc",
    "linters",
    "lockfiles",
    "markdownlint",
    "mkdocs",
    "mypy",
    "nuget",
    "phpdoc",
    "phpstan",
    "pipx",
    "pkill",
    "pytest",
    "pyupgrade",
    "rhysd",
    "rubocop",
    "ruff",
    "rustdoc",
    "rustfmt",
    "rustsec",
    "semgrep",
    "shellcheck",
    "shfmt",
    "shivammathur",
    "siloed",
    "speedup",
    "staticcheck",
    "streetsidesoftware",
    "subdirs",
    "temurin",
    "tflint",
    "tradeoffs",
    "trivy",
    "tseslint",
    "typecheck",
    "worktree",
    "zizmor",
    "zizmorcore"
  ],
  "dictionaries": ["en_GB", "softwareTerms", "companies", "misc"]
}
```

The `files` pattern limits cspell to prose-heavy file types — markdown, plain text, reStructuredText, and YAML. This avoids noise from code identifiers.

The seeded `words` list is deliberate, not decoration: it covers the names of every tool these setup skills install and the config identifiers their own templates write (the YAML samples above are spell-checked too, since `.yml` matches the `files` pattern), plus recurring dev jargon the base dictionaries miss. Without the seed, the very first `pre-commit run --all-files` flags dozens of words the skill itself just wrote. Do **not** seed user- or project-specific proper nouns (personal handles, repo names) — leave those for the consumer to add as they surface — and never add a word that is actually a typo.

Add a cspell pre-commit hook to `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/streetsidesoftware/cspell-cli
    rev: v10.3.0
    hooks:
      - id: cspell
        types_or: [markdown, plain-text, yaml]
```

Use the `rev:` shown, not the latest tag. It is the estate pin from agentic-coding-config's `cloud/precommit-warm.yaml`, which the cloud bootstrap pre-builds, so a new repo's first commit in a sandbox needs no hook build. Bumps go through that file.

The `words` array is the project-specific dictionary. As cspell flags legitimate words during the verify step, add them here.

### 4. actionlint (GitHub Actions linting)

Add an actionlint pre-commit hook to `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/rhysd/actionlint
    rev: v1.7.12
    hooks:
      - id: actionlint-system
```

Use the `rev:` shown, not the latest tag. It is the estate pin from agentic-coding-config's `cloud/precommit-warm.yaml`, which the cloud bootstrap pre-builds, so a new repo's first commit in a sandbox needs no hook build. Bumps go through that file. Use `actionlint-system` rather than `actionlint`, for the same reason as `gitleaks-system`: the plain id compiles from source, and the binary is already installed in both environments.

### 5. zizmor (GitHub Actions security)

Add a zizmor pre-commit hook to `.pre-commit-config.yaml`, as a `repo: local` system hook:

```yaml
  - repo: local
    hooks:
      - id: zizmor
        name: zizmor
        language: system
        entry: zizmor --offline --no-progress --min-severity low .
        files: ^(\.github/|\.pre-commit-config\.yaml$|(.*/)?action\.ya?ml$)
        pass_filenames: false
```

zizmor audits workflows, local actions, `dependabot.yml` and the pre-commit config for what actionlint does not look at: unpinned actions, missing `permissions:`, script injection, dangerous triggers, credentials left behind by checkout, and a missing Dependabot cooldown. It says nothing about application code. That is the language skills' job: gosec in golangci-lint for Go, bandit's rules for Python, and so on.

- `--offline`: some audits call the GitHub API. The hook must not need a network or a token, so it runs without them, and the CI step (step 7) runs the full set.
- `--min-severity low` drops only the informational findings. zizmor exits non-zero on anything left, so no extra flag is needed to make it fail.
- `pass_filenames: false`, with `.` as the input: the audits need the whole repository's configuration, not just the staged files. `files:` is what stops the hook running on a commit that touches none of its inputs, and zizmor treats a repository with nothing to audit as an error.

Use the system binary, as with gitleaks and actionlint: the cloud bootstrap and the workstation Brewfile both install it. With no `zizmor` on PATH the hook fails with "Executable `zizmor` not found", which is loud rather than a silent pass.

**Fix a finding rather than suppressing it.** Where the flagged shape is deliberate, suppress that one line with `# zizmor: ignore[<audit>] -- <reason>`; the two workflows in step 8 show it. Repo-wide settings go in `.github/zizmor.yml`, which the hook and CI both read. Do not add that file unless a rule needs it.

### 6. .gitignore

Create `.gitignore` if it doesn't exist, or append missing entries. Ensure it includes at least:

```gitignore
# OS
.DS_Store
Thumbs.db

# Editors
*.swp
*.swo
*~
.vscode/
.idea/

# Environment
.env
.env.local
.env.*.local
```

Read any existing `.gitignore` first and only add lines that are missing.

### 7. GitHub Actions workflows

Create or update CI workflows. Every check here takes seconds, so they run as named steps of **one `Checks` job** rather than a job each: GitHub bills every job in whole minutes, so a job per check bills several minutes for one minute's work. The standard's [Job shape and when checks run](../../standards/github-standards.md#job-shape-and-when-checks-run) carries the rules this file follows. Gitleaks and cspell scan all files, and actionlint and zizmor are cheap enough to run on every PR, so nothing in the job is filtered and `Checks` is the repo's one required check.

**This is the repo's only pull request workflow.** The language skills add steps to `Checks` or jobs beside it, never a workflow of their own. With the first job beyond `Checks`, add the detection step and the `Gate` job from the standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate), and require `Gate` in place of `Checks`.

Add to `.github/workflows/ci.yml` (or create if needed). The trigger below is part of the snippet, not a placeholder. Three things about it are load-bearing:

- **No `branches:` under `pull_request`.** A branch filter there gives a stacked PR (one whose base is another feature branch) no run at all, while GitHub still reports every check passing (the standard's Checks and CI section carries the rule). If the repo's existing `ci.yml` carries one, drop it.
- **No `push` trigger.** The PR's last run already tested the tree that lands on `main`, because the standard ruleset requires branches to be up to date and allows only merge commits. `workflow_dispatch` gives a full run by hand. This holds only while the ruleset is strict: if the repo's ruleset does not require branches to be up to date, add `push: branches: [main]` back, because there the run on `main` is the only test of the merged tree.
- **The `concurrency` block cancels a superseded PR run and never a run outside a PR.** Do not change its fallback to `github.ref`: that puts every run on `main` in one group, and a newer run cancels a pending one even with `cancel-in-progress: false`.

```yaml
name: CI

on:
  pull_request:
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions:
  contents: read

jobs:
  checks:
    name: Checks
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    permissions:
      contents: read
      pull-requests: read
    env:
      ACTIONLINT_VERSION: <actionlint version, no leading v>
      ACTIONLINT_SHA256: <sha256 of actionlint_<version>_linux_amd64.tar.gz>
      SHELLCHECK_VERSION: <shellcheck version, no leading v>
      SHELLCHECK_SHA256: <sha256 of shellcheck-v<version>.linux.x86_64.tar.xz>
      ZIZMOR_VERSION: <zizmor version, no leading v>
      ZIZMOR_SHA256: <sha256 of zizmor-x86_64-unknown-linux-gnu.tar.gz>
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          fetch-depth: 0
          persist-credentials: false

      # Every step after the first runs whatever failed before it, so one
      # run shows every failing check, and the job still fails.
      - name: Gitleaks
        uses: gitleaks/gitleaks-action@<full-sha> # <version>
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          # Same value as gitleaks-history.yml, whose canary vouches for it.
          GITLEAKS_VERSION: <gitleaks version, no leading v>

      - name: Spell Check
        if: ${{ !cancelled() }}
        uses: streetsidesoftware/cspell-action@<full-sha> # <version>
        with:
          files: '**/*.{md,txt,rst,yaml,yml}'
          incremental_files_only: false  # the default reads changed files only

      - name: Actionlint
        if: ${{ !cancelled() }}
        run: |
          file="actionlint_${ACTIONLINT_VERSION}_linux_amd64.tar.gz"
          curl -fsSL -o "$RUNNER_TEMP/$file" \
            "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/$file"
          echo "$ACTIONLINT_SHA256  $RUNNER_TEMP/$file" | sha256sum -c -
          tar -xzf "$RUNNER_TEMP/$file" -C "$RUNNER_TEMP" actionlint
          # actionlint runs ShellCheck on every run: block, and would use
          # whichever version the runner image has.
          file="shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz"
          curl -fsSL -o "$RUNNER_TEMP/$file" \
            "https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/$file"
          echo "$SHELLCHECK_SHA256  $RUNNER_TEMP/$file" | sha256sum -c -
          tar -xJf "$RUNNER_TEMP/$file" -C "$RUNNER_TEMP"
          "$RUNNER_TEMP/actionlint" -color \
            -shellcheck "$RUNNER_TEMP/shellcheck-v${SHELLCHECK_VERSION}/shellcheck"

      # Online, with this job's read-only token, so the audits that ask GitHub
      # (known-vulnerable actions, impostor commits) run too.
      - name: Zizmor
        if: ${{ !cancelled() }}
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          tarball="$RUNNER_TEMP/zizmor.tar.gz"
          curl -fsSL -o "$tarball" \
            "https://github.com/zizmorcore/zizmor/releases/download/v${ZIZMOR_VERSION}/zizmor-x86_64-unknown-linux-gnu.tar.gz"
          echo "$ZIZMOR_SHA256  $tarball" | sha256sum -c -
          tar -xzf "$tarball" -C "$RUNNER_TEMP" zizmor
          "$RUNNER_TEMP/zizmor" --no-progress --min-severity low --format github .
```

**Nothing in this job is skipped on a text-only pull request**, because every step takes seconds. A repo that adds an expensive step or job to its required checks follows the standard's [Skipping work on text-only pull requests](../../standards/github-standards.md#skipping-work-on-text-only-pull-requests).

**`runs-on` is `${{ vars.RUNNER || 'ubuntu-latest' }}`** in every job that holds only read permissions, so the job runs on GitHub-hosted until the owner sets the repository variable `RUNNER`, and returns to hosted when it is cleared. Never write a self-hosted label in its place, and never set `RUNNER` in a public repository. The rules for when a job may move are the standard's [Which runner a job uses](../../standards/github-standards.md#which-runner-a-job-uses). A job with a write permission, `id-token` included, stays on a GitHub-hosted runner. Every `setup-*` skill follows both rules, and none stamps a Docker container action: a tool such an action wraps is installed natively at a pinned version instead, so the job can run on a runner with no Docker daemon. A job that must keep one stays on `ubuntu-latest`, with a comment on `runs-on` saying why (the standard's [Tools wrapped in Docker](../../standards/github-standards.md#tools-wrapped-in-docker)).

The job's `permissions:` block is required: the default `GITHUB_TOKEN` no longer grants `pull-requests: read`, and `gitleaks-action` needs it in PR context to fetch the PR's commit list. Without it, the first PR run fails with `403 Resource not accessible by integration`. Job-level rather than workflow-level keeps any job added later least-privilege.

`if: ${{ !cancelled() }}` on every step after the first is what keeps the fold from costing visibility. A step's default condition is `success()`, so without it the first red check would hide every check after it. With it, each check reports, and the job fails if any did.

**Proving the steps can fail.** To show each step still goes red, plant one violation per step (a fake token, a misspelling, a broken workflow, an action pinned to a tag) on a **separate throwaway branch** cut from the PR branch, and open a do-not-merge draft PR from it. Never push them to the real PR branch, not even as a commit to drop or revert later: Gitleaks scans every commit in the PR, so a planted token keeps the PR red after a revert, and only a force-push clears it. Record which step failed for which planted reason from the job logs, and close the throwaway PR. Do not list its branch for the owner: a weekly job deletes a `claude/*` branch 7 days after its PR closes. The standard's [Proving a check can fail](../../standards/github-standards.md#proving-a-check-can-fail) carries the rule.

Pin the three tools that are not actions at setup time. Take `ACTIONLINT_VERSION` from the actionlint hook's `rev:` in step 4 and `ACTIONLINT_SHA256` from that release's `actionlint_<version>_checksums.txt`. A checksum fetched from the same release in the same run only checks that the download completed. Take `ZIZMOR_VERSION` from the `zizmor` entry in [`tools.json`](../../standards/tools.json), the version the hook runs in a sandbox, and `ZIZMOR_SHA256` from the digest GitHub shows beside that asset on the release page: the release publishes no checksums file. Take `SHELLCHECK_VERSION` from the `shellcheck` entry in the same `tools.json`, and `SHELLCHECK_SHA256` from the asset's digest in the same way. None of them is a Dependabot ecosystem here, so bump them by hand.

**Migrating an existing repo.** If it already has separate `Gitleaks`, `Spell Check` or `Semgrep` jobs, or its own `.github/workflows/actionlint.yml`, replace them with the job above rather than adding it alongside, and delete `actionlint.yml`. Semgrep is no longer part of the standard: remove its hook and its CI step, with the classify step if nothing else reads it. **First check that a language linter covers the application code**, such as gosec enabled in `.golangci.yml` for every Go module. Where none does, Semgrep is that code's only security analysis, so add the linter before removing it. If the ruleset requires any of the old job names, change its contexts to `Checks` in the same change: a required context that no longer reports blocks every PR (`/setup-repo` step 5).

The Gitleaks step scans only the PR's commits; `fetch-depth: 0` gives it the history but does not make it scan that history. Create `.github/workflows/gitleaks-history.yml` to scan every ref's full history once a week. Before the scan, the workflow runs a canary to prove the scanner can still find a secret. A scanner that has stopped matching, because of a rule change, a config that allowlists too much, or a broken install, reports a repo with secrets in it as clean. The canary is what tells those two results apart:

```yaml
name: Gitleaks history
# Scheduled, not on pull_request: never add this context to the ruleset's
# required checks — a PR would block on a Pending check forever.
on:
  schedule:
    - cron: '<minute> <hour> * * <weekday>'
  workflow_dispatch:

permissions:
  contents: read

env:
  GITLEAKS_VERSION: <gitleaks version, no leading v>
  GITLEAKS_SHA256: <sha256 of gitleaks_<version>_linux_x64.tar.gz>

jobs:
  history:
    name: Gitleaks history
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          fetch-depth: 0
          persist-credentials: false

      - name: Install gitleaks
        run: |
          tarball="gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz"
          mkdir -p "$RUNNER_TEMP/bin"
          curl -fsSL -o "$RUNNER_TEMP/$tarball" \
            "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/$tarball"
          echo "$GITLEAKS_SHA256  $RUNNER_TEMP/$tarball" | sha256sum -c -
          tar -xzf "$RUNNER_TEMP/$tarball" -C "$RUNNER_TEMP/bin" gitleaks
          echo "$RUNNER_TEMP/bin" >> "$GITHUB_PATH"
          # The canary scans a different directory, so the repo's config has
          # to be passed explicitly for it to judge the same rules.
          if [ -f .gitleaks.toml ]; then
            echo "GITLEAKS_CONFIG=$PWD/.gitleaks.toml" >> "$GITHUB_ENV"
          fi

      - name: Canary — a history-only secret must be found
        run: |
          canary="$RUNNER_TEMP/canary"
          git init -q "$canary"
          # Random per run: a fixed or low-entropy token is suppressed by the
          # rule's entropy floor, and a committed one would trip the scan.
          printf 'token = "ghp_%s"\n' "$(openssl rand -hex 18)" > "$canary/leak.txt"
          git -C "$canary" add leak.txt
          git -C "$canary" -c user.name=canary -c user.email=canary@example.invalid commit -qm plant
          git -C "$canary" rm -q leak.txt
          git -C "$canary" -c user.name=canary -c user.email=canary@example.invalid commit -qm remove
          # --exit-code 0 so a gitleaks error (also exit 1) can't pass as a find.
          gitleaks git --redact --no-banner --exit-code 0 \
            --report-format json --report-path "$RUNNER_TEMP/canary.json" "$canary"
          found=$(jq '[.[] | select(.RuleID == "github-pat")] | length' "$RUNNER_TEMP/canary.json")
          if [ "$found" -lt 1 ]; then
            echo "::error::gitleaks missed the canary secret, so a clean history scan would prove nothing"
            exit 1
          fi

      - name: Scan full history
        run: gitleaks git --redact --no-banner --verbose --log-opts="--all" .
```

Use the same `GITLEAKS_VERSION` in both workflows. The canary then also vouches for the binary the PR job runs. Pin `GITLEAKS_SHA256` from the release's `gitleaks_<version>_checksums.txt` at setup time, not at run time: a checksum fetched from the same release in the same run only checks that the download completed. Pick a cron minute and hour other than `0`, because scheduled runs on the hour are delayed the most.

The canary has to be a **history-only**, **high-entropy** secret. It is history-only because history is what this workflow is for: a canary that sat in `HEAD` would pass even if history scanning had broken. It is high-entropy because gitleaks' rules have an entropy floor, so an obviously fake key like `ghp_aaaa…` is suppressed. A canary built from one comes back clean and proves the opposite of what it looks like.

A finding from this workflow is a secret already in history. The fix is to rotate the secret, not to rewrite history: once a secret has been pushed, it has been exposed. Add an entry to `.gitleaksignore` only after the secret has been rotated. GitHub notifies whoever last edited the `cron` line when a scheduled run fails. On a public repo, it also disables scheduled workflows after 60 days with no activity, so re-enable this one if a quiet repo goes silent.

Don't duplicate if any of these checks already exist. Every checkout sets `persist-credentials: false`, so the job's token is not left in `.git/config` for later steps to read (zizmor's `artipacked`); leave it out only in a job that pushes with that token. Every `uses:` reference must be pinned to a full commit SHA with a version comment — look up the latest release of each action and substitute the real SHA for `<full-sha>`, e.g.:

```yaml
- uses: actions/checkout@de0fac2e4500dabe0009e67214ff5f5447ce83dd # v6.0.2
  with:
    persist-credentials: false
```

A floating tag (`@v4`) or branch (`@main`) is a mutable reference — it fails the zizmor gate installed above (`unpinned-uses`), so samples committed with floating tags fail their own repo's CI.

### 8. Dependabot

The normative standard is [`home/standards/github-standards.md`](https://github.com/pmgledhill102/dotfiles/blob/main/agent/home/standards/github-standards.md) — read it rather than treating the samples below as the source of truth. The estate's private infrastructure repository is the reference implementation; its two files carry inline rationale worth reading before copying.

**Dependabot has two halves and each is invisible from the other.** Repo *settings* (dependency graph, alerts, security updates) raise the alarm when an advisory lands; repo *files* decide how routine bumps arrive. Weekly bump PRs prove only the file half — a repo shipped them for months, on schedule, correctly labelled, while alerts were off. Steps 8a and 8b are not optional halves of each other.

#### 8a. Settings (every repo — two API calls, never wrong)

```sh
gh api -X PUT "repos/{owner}/{repo}/vulnerability-alerts"
gh api -X PUT "repos/{owner}/{repo}/automated-security-fixes"
```

Dependency graph must be on (private repos need it enabled explicitly; nothing below works without it), plus grouped security updates. Those sit under `security_and_analysis` on `PATCH /repos/{owner}/{repo}`, a surface that has changed shape more than once — **don't assume a scripted write took**: `GET` the repo back and read `security_and_analysis`. For a handful of repos the UI (Settings → Advanced Security) is the reliable path.

#### 8b. `.github/dependabot.yml` (every repo)

```yaml
version: 2
updates:
  - package-ecosystem: "github-actions"
    directories:
      - "/"
    schedule:
      interval: weekly
      day: monday
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      actions:
        patterns: ["*"]
        update-types: [minor, patch]
      actions-major:
        patterns: ["*"]
        update-types: [major]
    commit-message:
      prefix: "ci"
    assignees:
      - "<the repo owner>"
```

If the file already exists, read it first and add only the missing ecosystem entry. Five things about this shape are load-bearing:

- **`cooldown` is not a lint nit.** This skill also installs auto-merge, so without it a freshly published malicious or broken version lands on the default branch with nobody looking. zizmor's `dependabot-cooldown` audit fails a file with no cooldown, or one under 7 days. **But cooldown is not universally effective** — the docker ecosystem provides no publication date, so docker PRs carry *"Cooldown could not be applied"* and merge with no delay. For docker, required status checks are the only gate.
- **Per-severity cooldown keys (`semver-patch-days` and friends) are accepted by some ecosystems only** — `gomod` takes them, `github-actions` and `terraform` reject them. A rejected key **invalidates the entire file**, silently stopping every update stream in the repo, not just that setting. Add one to a new ecosystem only after checking it is accepted.
- **Group across directories, not per directory.** Use `directories:` (plural) with a list; the same dependency bumped in N directories otherwise arrives as N near-identical PRs that put each other behind under a strict up-to-date rule, each needing its own CI cycle.
- **Only name labels that already exist.** Dependabot does not create labels it is told to use, and naming an absent one risks it applying **none**. Check first, or omit the key.
- **`assignees` is what makes the pull request visible at all**, and the key is not the obvious one. Dependabot PRs are authored by `app/dependabot`, and the GitHub mobile app's filters are *Created by me / Assigned to me / Mentions me / Review requested / Involved* — a Dependabot PR matches **none** of them. Without an assignee the only way to see one is typing `is:open is:pr author:app/dependabot` into search, which the app does not save. One such pull request, in a private repository, was a **patch** bump on an `automerge`-tier repo, open from 2026-04-06 to 2026-09-05, with nothing surfacing it. Note that `reviewers` would be the more natural key and **no longer exists** — GitHub removed it from the Dependabot options reference (verified 2026-09-05, zero occurrences). `assignees` remains, and is documented for both version *and* security updates, which matters for a repo whose only Dependabot activity is security-driven. **It does not gate auto-merge**: on the pilot, a pull request was created, assigned and auto-merged within the same minute.

#### 8c. Auto-merge (only repos whose CI proves something)

A repo without a check worth requiring does not get auto-merge — see the never-combination at the end of this section.

```yaml
name: Dependabot Auto-merge

# pull_request_target, not pull_request: the broker's trust policy accepts
# only main's copy of this file, and on pull_request the run is the PR's own
# head. Under pull_request_target this job holds a write token, so it must
# never check out or run the PR's code.
on: pull_request_target # zizmor: ignore[dangerous-triggers] -- see above; nothing here checks out or runs the PR's code

# GITHUB_TOKEN stays read-only: fetch-metadata only reads, and both writes use
# the merger App token from the broker. Raising these grants nothing, and
# GitHub would still refuse an Actions-token approval. id-token: write is
# granted to the merge job alone, below: OIDC is per job, not per step, so in
# this job any step, the third-party action included, could ask the broker.
permissions:
  contents: read
  pull-requests: read

jobs:
  evaluate:
    if: github.event.pull_request.user.login == 'dependabot[bot]' && github.repository == '<owner>/<repo>'
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 5
    outputs:
      eligible: ${{ steps.decide.outputs.eligible }}
    steps:
      # A grouped bump whose commit message exceeds 64 KiB loses its metadata
      # block to truncation, and fetch-metadata fails. continue-on-error makes
      # that a clean skip rather than a red check on a healthy PR; every later
      # step is gated on the step's outcome, so nothing approves or merges
      # without metadata, whatever made the fetch fail.
      - name: Fetch update metadata
        id: metadata
        continue-on-error: true
        uses: dependabot/fetch-metadata@<full-sha> # <version>
        with:
          github-token: ${{ secrets.GITHUB_TOKEN }}

      - name: Leave PRs without metadata for a human
        if: steps.metadata.outcome == 'failure'
        run: echo "::notice::No Dependabot metadata on this PR (commit message likely truncated past 64 KiB). Deliberately not auto-merged -- merge by hand."

      # Below 1.0.0 the MINOR position is the breaking one: semver promises
      # nothing there, and the convention is that 0.x shifts every position up.
      # fetch-metadata compares positions literally with no 0.x case, so its
      # major branch is unreachable below 1.0.0 and `0.21.4 -> 0.33.0` reports
      # semver-minor. Refuse that; keep auto-merging a 0.x bump that moves only
      # the patch position, which is the 0.x equivalent of a patch.
      #
      # Scan updated-dependencies-json, NOT previous-version: update-type is
      # the largest jump across a group, but previous-version is
      # updatedDependencies[0] alone, so reading it passes a 0.x dependency
      # whenever a 1.x one sorts first.
      - name: Check for breaking pre-1.0 bumps
        id: pre_release
        if: steps.metadata.outcome == 'success'
        env:
          DEPS_JSON: ${{ steps.metadata.outputs.updated-dependencies-json }}
        run: |
          names="$(printf '%s' "$DEPS_JSON" | jq -r '
            [ .[]
              | . as $d
              | (($d.prevVersion // "") | ltrimstr("v") | split(".")) as $p
              | (($d.newVersion  // "") | ltrimstr("v") | split(".")) as $n
              | select($p[0] == "0" and ($p[0] != $n[0] or $p[1] != $n[1]))
              | "\($d.dependencyName) \($d.prevVersion) -> \($d.newVersion)"
            ] | join("; ")')"
          if [ -n "$names" ]; then
            echo "::notice::Pre-1.0 dependency whose minor position moved. Below 1.0.0 that is the breaking position, even though update-type reports it as a minor. Left for a human: $names"
            echo "blocked=true" >> "$GITHUB_OUTPUT"
          else
            echo "blocked=false" >> "$GITHUB_OUTPUT"
          fi

      # For a grouped PR, update-type is the LARGEST jump in the group, so a
      # group containing one major is treated as a major and skipped.
      - name: Decide (patch/minor)
        id: decide
        if: steps.metadata.outcome == 'success' && steps.pre_release.outputs.blocked == 'false' && (steps.metadata.outputs.update-type == 'version-update:semver-patch' || steps.metadata.outputs.update-type == 'version-update:semver-minor')
        run: echo "eligible=true" >> "$GITHUB_OUTPUT"

      - name: Leave majors for a human
        if: steps.metadata.outputs.update-type == 'version-update:semver-major'
        run: echo "Major update -- deliberately not auto-merged."

      # The broker's policy issues a merger token only to a run Dependabot
      # caused. Anyone else's push re-runs this workflow (the branch-update
      # workflow's merge of main, a human's commit), and approval and
      # auto-merge were already set on the run Dependabot caused, so there is
      # nothing to do, and asking would only fail red.
      - name: Leave runs Dependabot did not cause
        if: github.actor != 'dependabot[bot]'
        env:
          ACTOR: ${{ github.actor }}
        run: echo "::notice::This run was caused by ${ACTOR}, not Dependabot. The merger token is issued only to a run Dependabot caused, and approval and auto-merge were set on that run, so nothing is done here."

  merge:
    needs: evaluate
    if: needs.evaluate.outputs.eligible == 'true' && github.actor == 'dependabot[bot]' # zizmor: ignore[bot-conditions] -- the evaluate job also checks the PR's author
    # Holds id-token: write, so never on RUNNER.
    runs-on: ubuntu-slim
    timeout-minutes: 5
    # GITHUB_TOKEN gets nothing; id-token: write lets this job ask the broker.
    permissions:
      id-token: write
    steps:
      - name: Approve and enable auto-merge
        env:
          BROKER_DOMAIN: <broker-host>
          OWNER: ${{ github.repository_owner }}
          R: ${{ github.repository }}
          PR_URL: ${{ github.event.pull_request.html_url }}
        run: |
          set -eu
          # Trade this job's OIDC token for a merger App token from the
          # owner's token broker. Neither token is ever an argument: curl
          # reads its headers from stdin, and printf is a shell builtin.
          if [ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ]; then
            echo "::error::No OIDC token for this job: it needs permissions id-token: write."
            exit 1
          fi
          oidc="$(printf 'header = "Authorization: Bearer %s"\n' "${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" |
            curl -sS --fail-with-body -K - "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=${BROKER_DOMAIN}" |
            jq -r '.value // empty')" || true
          if [ -z "${oidc}" ]; then
            echo "::error::GitHub issued no OIDC token for this job."
            exit 1
          fi
          echo "::add-mask::${oidc}"
          body="$(printf 'header = "Authorization: Bearer %s"\n' "${oidc}" |
            curl -sS -K - -X POST "https://${BROKER_DOMAIN}/sts/exchange" \
              --data-urlencode "scope=${OWNER}" --data-urlencode identity=automerge)" || true
          GH_TOKEN="$(printf '%s' "${body}" | jq -r '.token // empty' 2>/dev/null || true)"
          if [ -z "${GH_TOKEN}" ]; then
            reason="$(printf '%s' "${body}" | jq -r '.message // empty' 2>/dev/null || printf '%.200s' "${body}")"
            echo "::error::The token broker refused a merger token: ${reason}. Refusing to fall back to GITHUB_TOKEN, because Actions may not approve pull requests, and a GITHUB_TOKEN merge starts no workflow that runs on push to the default branch. Likely causes: ${R} was created before 2026-07-15 and still sends the old OIDC subject (opt it in: read GET repos/${R}/actions/oidc/customization/sub, then PUT it back with use_immutable_subject=true; use_default is required, and true keeps the default template); this run is not main's copy of .github/workflows/dependabot-auto-merge.yaml on pull_request_target, triggered by Dependabot, which the trust policy requires; or the merger App is not installed on ${R}."
            exit 1
          fi
          echo "::add-mask::${GH_TOKEN}"
          export GH_TOKEN
          gh pr review --approve "$PR_URL"
          gh pr merge --auto --merge "$PR_URL"
```

**What makes this workflow work is declared, not described here.** The properties — a merger App token from the broker rather than `GITHUB_TOKEN` for both calls, asked for from main's copy on `pull_request_target`, the gate on the PR *author* rather than the actor, the `update-type` gate that leaves majors alone, the pre-1.0 gate that catches the breaking `0.x` bumps `update-type` reports as minors, `--merge` rather than `--squash`, the loud failure, naming the likely causes, when the broker refuses, and the clean skip that leaves a PR without Dependabot metadata for a human — live in [`home/standards/github-repo.json`](../../standards/github-repo.json) under the `automerge` tier's `files` block, each with the reason it is there. The sample above satisfies all of them, and `tests/github-repo-standard.py` proves it, along with this repository's own copy. `paul-context`'s `tools/repo-spec-diff.py` checks every `automerge` repo against that block, so a change made here and not there — or there and not here — is reported on the next sweep rather than discovered five days later.

Restating those reasons here is what produced the failure the spec exists to end: prose cannot be diffed, so four of five `automerge` repos ran a superseded copy of this workflow while reporting zero settings drift. **The half of the loop the sweep cannot close is this one** — a property added to the spec does not propagate into the sample above. Change both in the same PR; the test fails until you do.

If the repo has a `cspell.json`, add `ltrimstr` and `urlencode` to its `words` list in the same change. The sample text above uses it and is byte-compared, so do not reword it.

#### 8d. The merger token — check this when installing 8c and 8e

**Neither workflow reads a secret.** Each trades the job's OIDC token for a short-lived token from the owner's merger GitHub App, through the owner's token broker ([ADR-0029](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0029-github-apps-replace-pats.md)). Nothing is stored in the repo, so there is no secret to set in either store, and nothing to rotate. Fill in `<broker-host>` from agentic-coding-config's own copies of the two workflows, in its `.github/workflows/`: it is the broker's Cloud Run host, the same for every repo.

There is usually nothing to do per repo, but three things must hold, and each workflow's error names all three when the broker refuses:

1. **The merger App is installed on the repository.** In this estate it is installed on every repository, so a new repo needs no step.
2. **The broker holds trust policies for the two workflows.** They are owner-wide, not per repo: `automerge` accepts main's copy of `.github/workflows/dependabot-auto-merge.yaml` on `pull_request_target` with Dependabot as the actor, and `update-auto-merge-prs` accepts main's copy of `.github/workflows/update-auto-merge-prs.yaml` on a push to main, a dispatch or `pull_request_target`. Both scope the token to the calling repository. **Keep the file names exactly**, or the exchange is refused.
3. **The repository sends the immutable OIDC subject.** A repo created before 2026-07-15 sends the old form until it is opted in, and the policies match only the new one. Read the repo's current setting first, because the call that opts in also sets the template: `use_default` is required, and `true` replaces any custom template with the default. Anything else that matches on this repo's subject, such as a cloud workload identity provider, must accept the new form first.

```sh
gh api "repos/<owner>/<repo>/actions/oidc/customization/sub"   # use_default true, and no use_immutable_subject: opt in
gh api -X PUT "repos/<owner>/<repo>/actions/oidc/customization/sub" -F use_default=true -F use_immutable_subject=true
```

A repo with a custom template (`use_default` false) cannot use the owner-wide policies, which match only the default immutable subject.

**A public repository also needs two Actions policies.** GitHub blocks `pull_request_target` in public repositories by default ([GitHub's note](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target#default-policy-for-pull_request_target)), and a blocked run ends as a startup failure with no jobs, before either workflow can print its error. Private repositories are not affected. Under Settings → Actions → **Policies**, add:

- one targeting `.github/workflows/dependabot-auto-merge.yaml`, restricting events to `pull_request_target` and actors to `dependabot[bot]`;
- one targeting `.github/workflows/update-auto-merge-prs.yaml`, restricting events to `pull_request_target`, `push`, `workflow_run` and `workflow_dispatch`, with no actor rule, because the run that arms auto-merge is the merger App's, not Dependabot's.

Every other workflow in the repo keeps the default block. The actor rule leaves a run that ends in `startup_failure` on every PR Dependabot did not open; it is not a check and blocks nothing, and dropping the rule to quiet it is safe, because the merge job and the broker both refuse any other actor. A blocked run already on a PR is not cleared by a re-run, which the actor rule refuses: comment `@dependabot recreate` for a fresh Dependabot event.

The App's permissions are Contents, Pull requests and Workflows (all read/write), and no more. Contents write is the floor, not an over-grant: the merge writes to the base branch, and GitHub has no narrower "may merge but not push" permission. Workflows write is needed because 8e pushes a merge commit into the PR head, and GitHub refuses any push touching `.github/workflows/` without it, which covers every Dependabot `github-actions` bump.

**Both workflows run on `pull_request_target`, so neither may ever check out the PR's code.** On `pull_request` the run is the PR's own head, which the trust policy refuses; on `pull_request_target` it is main's copy, holding a write token. They read the PR only through the API, and the spec fails a copy that adds `actions/checkout`. **8c's OIDC permission sits on its merge job alone**, never at the top of the file: OIDC is granted per job, not per step, so a workflow-wide grant would let `fetch-metadata`, or any step before the gates, ask the broker. The merge job runs only when the evaluation says the update is eligible **and** Dependabot caused the run, which the trust policy requires; a run anyone else caused, such as 8e's merge of main into the PR, skips it with a notice, since approval and auto-merge were set on Dependabot's own run.

Also enable **Allow auto-merge** in Settings → General (`/setup-repo` does this).

> **The combination that must never exist: auto-merge enabled with no required status checks on the default branch.** Without required checks `gh pr merge --auto` merges *immediately* — the "wait for CI" everyone assumes comes from the ruleset, not the flag. If a repo has no check worth requiring, it does not get 8c.

#### 8e. Keep armed PRs up to date (every repo that gets 8c)

The standard ruleset requires branches to be up to date before merging, so every open PR goes stale the moment another merges, and arming auto-merge does not update a branch. This workflow merges the default branch into the armed PR that is next to merge, one at a time, so parallel PRs land in turn without anyone clicking **Update branch**. Install it as `.github/workflows/update-auto-merge-prs.yaml`:

```yaml
# Keeps auto-merge-armed PRs up to date with main, so the strict
# required-checks rule never needs a manual "Update branch" click.
#
# It brings ONE armed PR level at a time, the next to merge, with the
# update-branch API, which merges main into the PR head with a merge commit.
# Levelling them all would re-run every PR's CI after every merge, and only
# the first of those runs counts. The order: while an armed PR is level and
# its required checks have not failed, wait for it. Otherwise take the lowest
# PR number, and a PR whose checks have already failed only when no other is
# left. A failed run on an armed PR starts this again, so it cannot hold up
# the rest.
#
# Only an armed PR from this repo is touched. Arming is the approval: an agent
# arms its own title- and description-depth PRs, and the owner arms diff
# depth (ADR-0025). This workflow never arms or merges anything itself.
#
# It authenticates with a merger App token from the owner's token broker,
# not GITHUB_TOKEN: a push made with GITHUB_TOKEN does not trigger
# pull_request workflows, so the required checks would never run on the
# updated head and auto-merge would stall. A refused token fails the run
# rather than falling back.
# On the Cloud Run runners the token request goes through the runner's
# egress proxy, so the broker's host must be on that image's allowlist.
#
# pull_request_target, not pull_request: the broker's trust policy accepts
# only main's copy of this file, and on pull_request the run is the PR's own
# head. This job holds a write token, so it must never check out PR code.
#
# Required on every automerge-tier repo. agentic-coding-config declares its
# properties in home/standards/github-repo.json, keeps the installable copy in
# setup-common's SKILL.md, and gives the reasoning in github-standards.md
# ("Keeping armed PRs current"). Change them together.
name: Update auto-merge PRs

on:
  push:
    branches: [main]
  pull_request_target: # zizmor: ignore[dangerous-triggers] -- see above; nothing here checks out the PR's code
    branches: [main]
    types: [auto_merge_enabled, auto_merge_disabled]
  # The pull request workflow, by its name. This event too runs main's copy.
  workflow_run: # zizmor: ignore[dangerous-triggers] -- as above; the job only dispatches this workflow
    workflows: [CI]
    types: [completed]
  workflow_dispatch: {}

permissions: {}

# Runs are serialised, not cancelled: two concurrent runs would both update
# the same PR, and the second would fail on its stale expected_head_sha.
concurrency:
  group: "${{ github.workflow }}"
  cancel-in-progress: false

jobs:
  # The broker refuses a workflow_run, so this job asks for a dispatch, which
  # it accepts. A dispatch is one of the few events GITHUB_TOKEN can start.
  requeue:
    name: Move past a failed armed PR
    if: >-
      github.event_name == 'workflow_run' && github.event.workflow_run.event == 'pull_request' &&
      github.event.workflow_run.head_repository.full_name == github.repository &&
      contains(fromJSON('["failure", "timed_out", "startup_failure"]'), github.event.workflow_run.conclusion)
    runs-on: ubuntu-slim
    timeout-minutes: 5
    permissions:
      actions: write
      pull-requests: read
    steps:
      - name: Dispatch the update
        shell: sh
        env:
          GH_TOKEN: ${{ github.token }}
          OWNER: ${{ github.repository_owner }}
          R: ${{ github.repository }}
          HEAD: ${{ github.event.workflow_run.head_branch }}
        run: |
          set -eu
          armed="$(gh api -X GET "repos/${R}/pulls" -f state=open -f base=main -f "head=${OWNER}:${HEAD}" \
            --jq 'any(.[]; .auto_merge != null)')"
          if [ "${armed}" = "true" ]; then
            gh api -X POST "repos/${R}/actions/workflows/update-auto-merge-prs.yaml/dispatches" -f ref=main
          else
            echo "The failed run is not on an armed PR: nothing to move past"
          fi

  update:
    name: Update the next armed PR
    # A fork's branch is its author's to update, so a fork PR is skipped.
    if: >-
      github.event_name != 'workflow_run' &&
      (github.event_name != 'pull_request_target' || github.event.pull_request.head.repo.full_name == github.repository)
    # Holds id-token: write, so never on RUNNER.
    runs-on: ubuntu-slim
    timeout-minutes: 5
    # id-token: write lets the job ask the broker. GITHUB_TOKEN only reads
    # check results, which the merger App has no permission for.
    permissions:
      checks: read
      id-token: write
    steps:
      - name: Update the next branch
        shell: sh
        env:
          BROKER_DOMAIN: <broker-host>
          CHECKS_TOKEN: ${{ github.token }}
          OWNER: ${{ github.repository_owner }}
          R: ${{ github.repository }}
        run: |
          set -eu
          # Trade this job's OIDC token for a merger App token from the
          # owner's token broker. Neither token is ever an argument: curl
          # reads its headers from stdin, and printf is a shell builtin.
          if [ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ]; then
            echo "::error::No OIDC token for this job: it needs permissions id-token: write."
            exit 1
          fi
          oidc="$(printf 'header = "Authorization: Bearer %s"\n' "${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" |
            curl -sS --fail-with-body -K - "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=${BROKER_DOMAIN}" |
            jq -r '.value // empty')" || true
          if [ -z "${oidc}" ]; then
            echo "::error::GitHub issued no OIDC token for this job."
            exit 1
          fi
          echo "::add-mask::${oidc}"
          body="$(printf 'header = "Authorization: Bearer %s"\n' "${oidc}" |
            curl -sS -K - -X POST "https://${BROKER_DOMAIN}/sts/exchange" \
              --data-urlencode "scope=${OWNER}" --data-urlencode identity=update-auto-merge-prs)" || true
          GH_TOKEN="$(printf '%s' "${body}" | jq -r '.token // empty' 2>/dev/null || true)"
          if [ -z "${GH_TOKEN}" ]; then
            reason="$(printf '%s' "${body}" | jq -r '.message // empty' 2>/dev/null || printf '%.200s' "${body}")"
            echo "::error::The token broker refused a merger token: ${reason}. Refusing to fall back to GITHUB_TOKEN, whose pushes would not trigger CI. Likely causes: ${R} was created before 2026-07-15 and still sends the old OIDC subject (opt it in: read GET repos/${R}/actions/oidc/customization/sub, then PUT it back with use_immutable_subject=true; use_default is required, and true keeps the default template); this run is not main's copy of .github/workflows/update-auto-merge-prs.yaml on push to main, workflow_dispatch or pull_request_target, which the trust policy requires; or the merger App is not installed on ${R}."
            exit 1
          fi
          echo "::add-mask::${GH_TOKEN}"
          export GH_TOKEN

          prs="${RUNNER_TEMP}/prs.tsv"
          required="${RUNNER_TEMP}/required.txt"
          healthy="${RUNNER_TEMP}/healthy.tsv"
          red="${RUNNER_TEMP}/red.tsv"
          : > "${healthy}"
          : > "${red}"
          # number, head repo ("-" when the fork is gone), armed, head branch.
          # No empty fields: tab is IFS whitespace, so read would collapse them.
          if ! gh api --paginate "repos/${R}/pulls?state=open&base=main&sort=created&direction=asc&per_page=100" \
            --jq '.[] | [.number, (.head.repo.full_name // "-"), (.auto_merge != null), .head.ref] | @tsv' \
            > "${prs}"; then
            echo "::error::Could not list pull requests with the merger token. The most likely cause is that the merger App's installation does not include ${R}."
            exit 1
          fi
          if ! gh api "repos/${R}/rules/branches/main" \
            --jq '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context' \
            > "${required}"; then
            echo "::error::Could not read main's required checks"
            exit 1
          fi

          # head_of REF: the branch's own head. The PR's head record can lag it, even
          # after an update this workflow made itself.
          head_of() {
            gh api "repos/${R}/git/ref/heads/$1" --jq '.object.sha' 2>/dev/null
          }

          # has_failed SHA: true when a required check's newest run there failed. A
          # check that is missing or still running has not. Cancelled counts: it
          # blocks the merge until someone re-runs it.
          has_failed() {
            while IFS= read -r context; do
              verdict="$(GH_TOKEN="${CHECKS_TOKEN}" gh api -X GET "repos/${R}/commits/$1/check-runs" \
                -f "check_name=${context}" -f per_page=100 \
                --jq '.check_runs | max_by(.started_at) | .conclusion // "none"')" || verdict=unreadable
              case "${verdict}" in
                failure | timed_out | cancelled | action_required | startup_failure | stale) return 0 ;;
                unreadable) echo "::warning::could not read '${context}' at $1; taken as not failed" ;;
              esac
            done < "${required}"
            return 1
          }

          # update N SHA: merge main into PR N's head, asserting it is at SHA.
          # Prints the API's error output, and returns non-zero, on failure.
          update() {
            { gh api -X PUT "repos/${R}/pulls/$1/update-branch" -f "expected_head_sha=$2" >/dev/null; } 2>&1
          }

          failed=0
          waiting=""
          while IFS="$(printf '\t')" read -r n head_repo armed ref; do
            if [ "${head_repo}" != "${R}" ]; then
              echo "#${n}: skipped (head is not in ${R})"
              continue
            fi
            if [ "${armed}" != "true" ]; then
              echo "#${n}: skipped (auto-merge not armed)"
              continue
            fi
            if ! sha="$(head_of "${ref}")"; then
              echo "#${n}: skipped (its branch is gone: just merged, or closed)"
              continue
            fi
            # compare/BASE...HEAD: behind_by counts main's commits the head lacks.
            if ! behind="$(gh api "repos/${R}/compare/main...${sha}" --jq '.behind_by')"; then
              echo "::error::#${n}: could not compare ${sha} with main"
              failed=$((failed + 1))
              continue
            fi
            if has_failed "${sha}"; then
              if [ "${behind}" -eq 0 ]; then
                echo "#${n}: level with main, but a required check failed: it needs a fix, so the queue moves past it"
              else
                printf '%s\t%s\t%s\t%s\n' "${n}" "${sha}" "${behind}" "${ref}" >> "${red}"
              fi
            elif [ "${behind}" -eq 0 ]; then
              waiting="${n}"
              break
            else
              printf '%s\t%s\t%s\t%s\n' "${n}" "${sha}" "${behind}" "${ref}" >> "${healthy}"
            fi
          done < "${prs}"

          if [ -n "${waiting}" ]; then
            echo "#${waiting}: level with main and next to merge, so no other PR is updated"
          else
            # The first PR that takes the update is the only one updated. A PR that
            # refuses it cannot merge next, so the one after it is tried.
            cat "${healthy}" "${red}" > "${prs}"
            while IFS="$(printf '\t')" read -r n sha behind ref; do
              if err="$(update "${n}" "${sha}")"; then
                echo "#${n}: updated (was ${behind} behind main)"
                break
              fi
              # A push since the head was read makes GitHub refuse it with 422
              # "expected head sha didn't match". Re-read the branch and retry once.
              # Only that message is retried: a conflicted PR is also a 422 ("merge
              # conflict between base and head") and must stay red. The match stops
              # before "didn't", whose apostrophe GitHub sends as U+2019.
              case "${err}" in
                *"expected head sha"*)
                  cur="$(head_of "${ref}" || true)"
                  if [ -n "${cur}" ] && [ "${cur}" != "${sha}" ] && update "${n}" "${cur}" >/dev/null; then
                    echo "#${n}: updated from its new head ${cur}"
                    break
                  fi
                  echo "::warning::#${n}: update-branch refused the head ${sha} (branch is at ${cur:-an unreadable head}); skipped"
                  ;;
                *)
                  echo "::error::#${n}: update-branch failed (was ${behind} behind main at ${sha}): ${err} (a 403/404 here can also mean the merger App's installation does not include ${R}, or the token lacks Workflows write when the PR touches .github/workflows/)"
                  failed=$((failed + 1))
                  ;;
              esac
            done < "${prs}"
          fi

          if [ "${failed}" -gt 0 ]; then
            echo "::error::${failed} PR(s) could not be updated"
            exit 1
          fi
```

If the repo has a `cspell.json`, add `agentic` and `urlencode` to its `words` list in the same change. The sample text uses it and is byte-compared, so do not reword it.

It needs the merger token from 8d, and `id-token: write`, which the job grants itself. It uses only the runner's preinstalled `gh`, so there is no action to pin. If the repo's pull request workflow is not named `CI`, put its name in `workflows:`, or a failed PR holds up the ones behind it. If the repo's default branch is not `main`, change the two `branches:` filters, the two `base` queries, the `rules/branches/` path, the `compare/` base and the dispatch's `ref`. The comments and log messages say `main` too, but changing them is cosmetic.

**Arming auto-merge is the approval** on a repo with this workflow: the ruleset requires no review, so an armed PR merges once its checks pass. An agent arms its own PR only at title or description depth, never at diff depth, and never in a repo whose `AGENTS.md` says `Merge: owner only`.

The reasons behind each property are in the [standard's rationale](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-standards-rationale.md#keeping-armed-prs-current), and the properties themselves are declared in [`home/standards/github-repo.json`](../../standards/github-repo.json) under the `automerge` tier's `files` block, the same arrangement as 8c. Change the sample above and the spec in the same PR.

### 9. Agent permissions for cloud sessions

A cloud session reads the project repo's `.claude/` and **nothing** from
`~/.claude/`, so anything it needs has to arrive by a route the repo or the
environment controls.

Do **not** stamp a marketplace or `enabledPlugins` declaration here. This
estate published its config as a Claude Code plugin for a while; that channel
was withdrawn, and a repo enabling it now would point at a marketplace that no
longer exists. Agent config reaches a sandbox through the environment's setup
script running `cloud/bootstrap.sh`, which is a property of the environment
rather than of any one repo — see `cloud/README.md`.

What *does* belong in the repo's `.claude/settings.json` is the **permission
allowlist**: it is the only place a cloud session reads permissions from, and
no delivery channel can carry it. Stamping a core allowlist is a reasonable
follow-on, deliberately not done automatically here — permissions are the one
thing worth deciding per repo rather than by template.

Whatever you put there, commit it; it is meant to be shared, not gitignored,
and if the repo already has `.claude/settings.json`, merge alongside whatever
is there rather than replacing it.

### 10. Repo-level agent instructions

One file. **`AGENTS.md` holds the instructions, and Claude Code reads it
directly when the repo has no `CLAUDE.md`** —
[ADR-0019](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0019-agents-md-is-the-repo-instruction-source.md)
for `AGENTS.md` as the source,
[ADR-0023](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0023-claude-code-reads-agents-md-as-a-fallback.md)
for dropping the pointer file.

If the repo already has an `AGENTS.md`, leave its content alone. If it has
instructions in `CLAUDE.md` and no `AGENTS.md`, **move** the content across
rather than copying it, and delete `CLAUDE.md` unless something
Claude-specific is left over (below). Do not generate a `CLAUDE.md` otherwise.

`AGENTS.md`:

```markdown
# Project Instructions for AI Agents

## Build & Test

<the commands, and anything non-obvious about running them>

## Architecture Overview

## Conventions & Patterns
```

**Only if the repo has Claude-specific guidance**, add a `CLAUDE.md` that
imports `AGENTS.md` and adds to it:

```markdown
# Claude Code

@AGENTS.md

<Claude-specific guidance, as an addition to AGENTS.md rather than a copy of it>
```

The import is not optional. Claude Code reads `AGENTS.md` only as a fallback
for a repo with no `CLAUDE.md`: once a `CLAUDE.md` exists, `AGENTS.md` is
dropped unless `CLAUDE.md` imports it, and nothing reports the loss. Through
the import it is loaded once, not twice. Never write the shared instructions
into `CLAUDE.md` itself, where they become a second copy that drifts.

### 11. Verify

Run `pre-commit run --all-files` to confirm everything works. Fix any issues that come up.

### 12. Closing summary

End the closing summary with this reminder (verbatim or close to it):

```text
Local baseline applied. Run /setup-repo next to apply the GitHub-side
settings (branch ruleset, merge methods, secret scanning, labels).
```

The two commands are a pair that is easy to half-apply: this one writes local files, `setup-repo` configures the remote (different preconditions, different blast radius — the split is deliberate). Naming what `setup-repo` adds is the load-bearing part of the reminder; skip it only if `setup-repo` was already run this session.

## Important

- Do NOT blindly overwrite existing config files. Read them first and merge.
