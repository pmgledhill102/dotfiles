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

Add the Docker checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `docker` under the job's `outputs`:

   ```sh
   changed docker '*Dockerfile*' '*docker-compose*.yml' .hadolint.yaml
   ```

2. Add the job below under `jobs:`.
3. Add `docker` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  docker:
    name: Docker Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.docker != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    env:
      HADOLINT_VERSION: <the hadolint hook's rev, no leading v>
      HADOLINT_SHA256: <sha256 of hadolint-linux-x86_64>
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - name: Hadolint
        run: |
          bin="$RUNNER_TEMP/hadolint"
          curl -fsSL -o "$bin" \
            "https://github.com/hadolint/hadolint/releases/download/v${HADOLINT_VERSION}/hadolint-linux-x86_64"
          echo "$HADOLINT_SHA256  $bin" | sha256sum -c -
          chmod +x "$bin"
          "$bin" Dockerfile
      - name: Trivy
        if: ${{ !cancelled() }}
        uses: aquasecurity/trivy-action@<full-sha> # <version>
        with:
          scan-type: 'fs'
          scanners: 'misconfig'
          exit-code: '1'
```

Trivy exits 0 on findings unless it is given `exit-code: '1'`, so without that line the step is decorative.

Hadolint is installed from its release binary rather than through `hadolint/hadolint-action`, which is a Docker container action and so needs a Docker daemon: the native step can run on any runner `RUNNER` names. It reads `.hadolint.yaml` from the repository root and fails on findings at `info` and above, as the action did. Take `HADOLINT_VERSION` from the hadolint hook's `rev:` in step 3, so pre-commit and CI run the same linter, and `HADOLINT_SHA256` from that release's `hadolint-linux-x86_64.sha256` asset. If the release publishes none, download the binary once at setup time and pin its `sha256sum`: later runs then prove they got the same bytes. The asset is `hadolint-linux-x86_64` from v2.14.0; earlier releases spell it `hadolint-Linux-x86_64`. It is not a Dependabot ecosystem, so bump both values by hand when the hook's `rev:` moves.

To prove the Hadolint step can still fail, plant a `FROM <image>:latest` (DL3007) on a **separate throwaway branch** and open a do-not-merge draft PR from it, as the standard's [Proving a check can fail](../../standards/github-standards.md#proving-a-check-can-fail) describes.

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
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      docker:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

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
- If the project has multiple Dockerfiles, list every one on the Hadolint step's last line (`"$bin" Dockerfile docker/worker.Dockerfile`).
