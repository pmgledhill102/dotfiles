---
name: setup-markdown
description: Set up markdown linting and formatting for a project — markdownlint-cli2 and prettier, wired into pre-commit and CI.
---

# Set up markdown linting

## What to install and configure

### 1. markdownlint-cli2

Create `.markdownlint.yaml` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```yaml
# Default state for all rules
default: true

# MD013 - Line length
MD013: false

# MD033 - Inline HTML
MD033: false

# MD041 - First line should be a top-level heading
MD041: false
```

### 2. Prettier (markdown formatting)

Add markdown configuration to `.prettierrc` (create if needed, merge if exists):

```json
{
  "proseWrap": "always",
  "printWidth": 120,
  "tabWidth": 2
}
```

Create `.prettierignore` if it doesn't exist:

```text
CHANGELOG.md
```

### 3. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/DavidAnson/markdownlint-cli2
    rev: v0.23.2
    hooks:
      - id: markdownlint-cli2
```

Use the `rev:` shown, not the latest tag. It is the estate pin from agentic-coding-config's `cloud/precommit-warm.yaml`, which the cloud bootstrap pre-builds, so a new repo's first commit in a sandbox needs no hook build. Bumps go through that file.

For the prettier hook, do **not** use `pre-commit/mirrors-prettier` — it is archived and no longer receives releases. Use a `repo: local` hook running the project's own binary. If the project has a `package.json`, add prettier as a devDependency (`npm install -D prettier`) and use:

```yaml
  - repo: local
    hooks:
      - id: prettier
        name: prettier
        entry: npx --no-install prettier --write
        language: system
        types_or: [markdown]
```

(`--no-install` matters: without it, a missing `node_modules` makes npx silently download some other version instead of failing.)

If the project has no `package.json` (a docs-only repo), either install prettier globally (`brew install prettier`) and use `entry: prettier --write`, or skip the prettier hook — markdownlint-cli2 already covers lint-level formatting.

### 4. GitHub Actions workflow

Markdownlint takes seconds, so add it as a step of the `Checks` job in `.github/workflows/ci.yml`, which `setup-common` creates, rather than a job or a workflow of its own: GitHub bills every job in whole minutes, and a workflow with a `paths:` filter cannot block a merge (the standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate)). It runs on every pull request.

```yaml
      - name: Markdown Lint
        if: ${{ !cancelled() }}
        uses: DavidAnson/markdownlint-cli2-action@<full-sha> # <version>
        with:
          globs: '**/*.md'
```

Without `globs` the action reads only the top directory, so `docs/` is never linted.

If the repo has a separate markdownlint job or workflow, replace it with this step, delete the old file, and take the old name out of the ruleset if it was required.

### 5. Verify

Run `pre-commit run --all-files` to confirm. Fix any markdown lint issues that surface.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
