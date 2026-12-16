---
name: setup-docker
description: Set up container linting and image security scanning for a project that has a Dockerfile or Containerfile — hadolint and trivy, wired into pre-commit and CI.
---

# Set up Docker linting and scanning

This skill is about linting and scanning. To build or run images in a cloud sandbox, see `sandbox-docker`.

## What to install and configure

### 1. Hadolint

Create `.hadolint.yaml` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```yaml
ignored:
  - DL3008  # Pin versions in apt-get install
  - DL3018  # Pin versions in apk add

trustedRegistries:
  - docker.io
  - gcr.io
  - ghcr.io
```

### 2. .gitignore

No Docker-specific entries needed. Confirm `setup-common` has already created a `.gitignore` with the standard entries.

### 3. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/hadolint/hadolint
    rev: <latest tag>
    hooks:
      - id: hadolint
```

Look up the latest release tag and use it for the `rev:` value.

`id: hadolint` runs the locally installed `hadolint` binary, so it is a
prerequisite: check it is on `PATH` and, if it isn't, tell the user to install
it (`brew install hadolint`) and stop. Use it in preference to the
`hadolint-docker` variant, which runs the linter in a container: on a machine
with no working Docker daemon that hook does not skip, it aborts the entire
pre-commit run with exit 3, which blocks every commit in the repo rather than
just the Dockerfile check.

### 4. GitHub Actions workflow

Create or update the CI workflow to include Docker linting and security scanning checks, as one job that only runs when Dockerfiles change. Use a separate workflow file (e.g., `.github/workflows/docker.yml`) with path filters, or add the job to an existing workflow.

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. There is no `push` trigger: under the standard's strict ruleset the PR's last run tested the tree that lands on `main`, and `workflow_dispatch` gives a full run by hand. The rules, and the precondition that a repo whose ruleset is not strict restores `push: branches: [main]`, are in the standard's [Job shape and when checks run](../../standards/github-standards.md#job-shape-and-when-checks-run). If the repo already runs these checks as separate jobs, fold them into this one.

```yaml
name: Docker
on:
  pull_request:
    paths: ['**/Dockerfile*', '**/docker-compose*.yml']
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

jobs:
  lint:
    name: Docker Lint
    runs-on: ubuntu-latest # hadolint-action is a Docker container action
    steps:
      - uses: actions/checkout@<full-sha> # <version>
      - name: Hadolint
        uses: hadolint/hadolint-action@<full-sha> # <version>
        with:
          dockerfile: Dockerfile
      - name: Trivy
        if: ${{ !cancelled() }}
        uses: aquasecurity/trivy-action@<full-sha> # <version>
        with:
          scan-type: 'fs'
          scanners: 'misconfig'
          exit-code: '1'
```

Trivy exits 0 on findings unless it is given `exit-code: '1'`, so without that line the step is decorative.

Don't duplicate if Docker lint jobs already exist. Look up latest action versions.

If the project builds container images, suggest also adding an image scan step that runs `trivy image` after the build.

### 5. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `docker` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "docker"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
    commit-message:
      prefix: "deps"
      include: "scope"
    labels:
      - "dependencies"
      - "docker"
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
```

### 6. Verify

Run `pre-commit run --all-files` to confirm hooks work. Fix any lint issues.

Check the command's exit code, not just the per-hook lines: a hook whose
runtime is missing aborts the whole run and is reported as neither `Passed` nor
`Failed` against any hook. Exit 0 means every hook passed and exit 1 means a
hook found issues — anything else is a broken hook configuration, not a lint
failure, and must be fixed before the setup is finished.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project has multiple Dockerfiles, configure hadolint-action to scan all of them.
