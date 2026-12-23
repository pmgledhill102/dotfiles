---
name: setup-python
description: Set up Python formatting, linting, type checking and security scanning for a project — ruff, mypy or pyright, bandit and pip-audit, wired into pre-commit and CI.
---

# Set up Python tooling

Use `uv` for all Python package management. Never use `pip install` or `pipx` directly.

## What to install and configure

### 1. ruff (formatting + linting)

Add ruff configuration to `pyproject.toml` (create if needed, merge if exists):

```toml
[tool.ruff]
target-version = "py312"
line-length = 120

[tool.ruff.lint]
select = [
    "E",    # pycodestyle errors
    "W",    # pycodestyle warnings
    "F",    # pyflakes
    "I",    # isort
    "B",    # flake8-bugbear
    "C4",   # flake8-comprehensions
    "UP",   # pyupgrade
    "SIM",  # flake8-simplify
    "S",    # flake8-bandit (security)
    "RUF",  # ruff-specific rules
]

[tool.ruff.lint.per-file-ignores]
"tests/**/*.py" = ["S101"]  # Allow assert in tests
```

Adjust `target-version` to match the project's minimum Python version.

### 2. mypy (type checking)

Add mypy configuration to `pyproject.toml`:

```toml
[tool.mypy]
python_version = "3.12"
strict = true
warn_return_any = true
warn_unused_configs = true
```

Adjust `python_version` to match the project. If `strict = true` is too aggressive for an existing codebase, start with:

```toml
[tool.mypy]
python_version = "3.12"
check_untyped_defs = true
disallow_untyped_defs = false
```

### 3. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Python
__pycache__/
*.py[cod]
*$py.class
*.egg-info/
dist/
build/
.eggs/
*.egg
.venv/
venv/
.mypy_cache/
.ruff_cache/
.pytest_cache/
htmlcov/
coverage.xml
.coverage
```

### 4. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: <latest tag>
    hooks:
      - id: ruff
        args: [--fix]
      - id: ruff-format

  - repo: https://github.com/pre-commit/mirrors-mypy
    rev: <latest tag>
    hooks:
      - id: mypy
        additional_dependencies: []  # Add project deps that have type stubs
```

Look up the latest release tag for each repo and use those for the `rev:` values.

The `additional_dependencies` list in the mypy hook should include any packages that provide type stubs needed by the project (e.g., `types-requests`).

### 5. GitHub Actions workflow

Add the Python checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `python` under the job's `outputs`:

   ```sh
   changed python '*.py' '*pyproject.toml' '*uv.lock'
   ```

2. Add the job below under `jobs:`.
3. Add `python` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  python:
    name: Python Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.python != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: astral-sh/setup-uv@<full-sha> # <version>
      - run: uv sync
      - name: Ruff
        uses: astral-sh/ruff-action@<full-sha> # <version>
      - name: Mypy
        if: ${{ !cancelled() }}
        run: uv run mypy .
      - name: Bandit
        if: ${{ !cancelled() }}
        run: uv tool run bandit -r . -c pyproject.toml
      - name: Tests
        if: ${{ !cancelled() }}
        run: uv run pytest
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

Don't duplicate if Python lint jobs already exist. Look up latest action versions.

### 6. Bandit configuration

Add bandit configuration to `pyproject.toml`:

```toml
[tool.bandit]
exclude_dirs = ["tests", ".venv", "venv"]
skips = []
```

### 7. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `uv` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "uv"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
    commit-message:
      prefix: "deps"
      include: "scope"
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      uv:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

If `pyproject.toml` is in a subdirectory rather than the repo root, adjust `directory` accordingly.

### 8. Verify

Run `pre-commit run --all-files` to confirm hooks work. Fix any lint or type issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- Always use `uv` for Python package management, never `pip` directly.
- If the project uses `pyright` instead of `mypy`, substitute accordingly.
- Note that ruff's `S` rules overlap with bandit. Having both is intentional — ruff catches issues inline during editing, bandit provides deeper analysis in CI.
