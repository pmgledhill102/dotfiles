---
name: setup-go
description: Set up Go formatting, linting and vulnerability scanning for a project — gofmt, goimports, golangci-lint and govulncheck, wired into pre-commit and CI.
---

# Set up Go tooling

## What to install and configure

### 1. golangci-lint

Create `.golangci.yml` in the project root (if it doesn't already exist). If one exists, review and suggest additions — and if it's in the v1 schema (top-level `linters-settings`, no `version` key), migrate it: golangci-lint v2 rejects v1 configs outright.

```yaml
# golangci-lint v2 schema. The v1 layout (top-level linters-settings, gosimple
# as its own linter) is rejected outright by v2.
version: "2"

linters:
  enable:
    - errcheck
    - govet
    - staticcheck
    - unused
    - ineffassign
    - revive
    - misspell
    - gosec
  settings:
    revive:
      rules:
        - name: exported
          severity: warning

formatters:
  enable:
    - gofmt
    - goimports
  settings:
    goimports:
      local-prefixes:
        - <module path>  # set to the module path from go.mod

issues:
  max-issues-per-linter: 0
  max-same-issues: 0

run:
  timeout: 5m
```

Replace `<module path>` with the module path from `go.mod`. v2 schema gotchas, in case you are adapting an existing config:

- `gosimple` was merged into `staticcheck` and `typecheck` was never a real enableable linter — neither may appear in `enable:`.
- Formatting tools (`gofmt`, `goimports`, `gofumpt`) live in the top-level `formatters:` block, not `linters:`.
- A settings key that is present but empty parses as `null` and fails `golangci-lint config verify` — even though `golangci-lint run` tolerates it. Omit the key entirely rather than leaving it blank. (`run` is generally more permissive than `config verify`, and CI runs `config verify` first — so a config can pass locally and still fail CI.)
- v1's `issues.exclude-use-default` is gone; exclusions are configured under `linters.exclusions`.

After writing the config, run `golangci-lint config verify` to confirm it parses — not just `golangci-lint run`.

### 2. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Go
bin/
dist/
*.exe
*.test
*.out
coverage.out
coverage.html
vendor/
```

### 3. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/golangci/golangci-lint
    rev: <latest tag>
    hooks:
      - id: golangci-lint-config-verify
      - id: golangci-lint
      - id: golangci-lint-fmt
```

Look up the latest release tag and use it for the `rev:` value. All three hooks come from the one binary, so hook and CI can never run different versions:

- `golangci-lint-config-verify` catches the run/verify strictness gap locally instead of in CI (it only fires when `.golangci.yml` changes).
- `golangci-lint-fmt` runs the `formatters:` block (`gofmt`/`goimports`), replacing any separate formatting hook — do not add `tekwizely/pre-commit-golang` alongside it.

### 4. GitHub Actions workflow

Add the Go checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `go` under the job's `outputs`:

   ```sh
   changed go '*.go' '*go.mod' '*go.sum' .golangci.yml
   ```

2. Add the job below under `jobs:`.
3. Add `go` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  go:
    name: Go Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.go != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-go@<full-sha> # <version>
        with:
          go-version-file: go.mod
      - name: golangci-lint
        uses: golangci/golangci-lint-action@<full-sha> # <version>
        with:
          version: v2.14.0
          # The Cloud Run runner image carries this version on PATH, so a
          # job there skips the download; hosted runners fetch the binary.
          install-mode: ${{ vars.RUNNER && 'none' || 'binary' }}
      - name: Tests
        if: ${{ !cancelled() }}
        run: go test -race ./...
      # Switches the job to the newest toolchain for govulncheck; see below.
      - name: Set up Go stable
        if: ${{ !cancelled() }}
        uses: actions/setup-go@<full-sha> # <version>
        with:
          go-version: stable
          cache: false
      - name: Govulncheck
        if: ${{ !cancelled() }}
        run: |
          # The Cloud Run runner image carries govulncheck, rebuilt weekly;
          # elsewhere it is built from source, which takes most of the step.
          command -v govulncheck >/dev/null || go install golang.org/x/vuln/cmd/govulncheck@latest
          govulncheck ./...
```

**Give govulncheck a job of its own if the repo's `RUNNER` is a Cloud Run runner.** In one repo, this combined job was killed there (exit 137, most likely out of memory) when a `go.mod` change left the caches cold, and it passed with warm caches. Add the job in the same way as `go`, with the same `changed` paths.

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

The two checks deliberately select the toolchain differently, so keep the
steps in this order: golangci-lint and the tests run under the first `setup-go`, and the
second one switches the job to `stable` for govulncheck. Its `cache: false`
leaves the module cache to the first. Lint asks "does this code hold up under the version the module claims
to support?", which is `go-version-file: go.mod` — the module's compatibility
floor. Govulncheck asks "is anything here known-vulnerable today?", and it
scans the standard library of whatever toolchain it runs under: pointed at the
floor it reports every stdlib fix released since that version, which is a large
count of findings that the module cannot act on, so it gets `go-version:
stable`.

Don't duplicate if Go lint jobs already exist. Look up latest action versions. Keep `version:` at the `golangci-lint` pin in `home/standards/tools.json`: the runner image installs that version, and with `install-mode: none` the action runs whatever is on PATH.

### 5. govulncheck (local)

Check if `govulncheck` is installed (`go install golang.org/x/vuln/cmd/govulncheck@latest`). If not, tell the user to install it. It's run manually or in CI (above), not as a pre-commit hook (too slow).

### 6. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `gomod` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "gomod"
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
      gomod:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 7. Verify

Run `pre-commit run --all-files` to confirm hooks work. Fix any lint issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If there's no `go.mod`, warn the user — Go tooling requires a module.
