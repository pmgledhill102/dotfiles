---
name: setup-rust
description: Set up Rust formatting, linting and dependency auditing for a project — rustfmt, clippy, cargo-audit and cargo-deny, wired into pre-commit and CI.
---

# Set up Rust tooling

## What to install and configure

### 1. rustfmt

Create `rustfmt.toml` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```toml
edition = "2021"
max_width = 100
use_field_init_shorthand = true
use_try_shorthand = true
```

Adjust `edition` to match `Cargo.toml`.

### 2. clippy

Create `clippy.toml` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```toml
too-many-arguments-threshold = 7
```

Add clippy configuration to `Cargo.toml` or `.cargo/config.toml`:

```toml
[lints.clippy]
pedantic = { level = "warn", priority = -1 }
nursery = { level = "warn", priority = -1 }
unwrap_used = "warn"
expect_used = "warn"
```

If `pedantic` is too aggressive for an existing codebase, start with the default clippy lints and add selectively.

### 3. deny.toml (cargo-deny)

Create `deny.toml` in the project root (if it doesn't already exist):

```toml
[advisories]
unmaintained = "workspace"
yanked = "warn"

[licenses]
allow = [
    "MIT",
    "Apache-2.0",
    "BSD-2-Clause",
    "BSD-3-Clause",
    "ISC",
    "Unicode-DFS-2016",
]

[bans]
multiple-versions = "warn"
wildcards = "deny"

[sources]
unknown-registry = "warn"
unknown-git = "warn"
```

This is cargo-deny's version 2 format, the only one current releases read. A known vulnerability and a crate with no license are always errors in it, so the old `vulnerability = "deny"` and `unlicensed = "deny"` keys are gone; a file that still carries them, or `unmaintained = "warn"`, fails to load and fails every run. `unmaintained = "workspace"` errors on an unmaintained crate the workspace depends on directly and leaves transitive ones alone.

### 4. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Rust
target/
Cargo.lock
```

Note: `Cargo.lock` should be committed for binary crates but ignored for library crates. Ask the user which type this project is and adjust accordingly.

### 5. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: local
    hooks:
      - id: cargo-fmt
        name: cargo fmt
        entry: cargo fmt --all --
        language: system
        types: [rust]
      - id: cargo-clippy
        name: cargo clippy
        entry: cargo clippy --all-targets --all-features -- -D warnings
        language: system
        types: [rust]
        pass_filenames: false
```

### 6. GitHub Actions workflow

Create or update the CI workflow to include Rust linting, formatting, and security scanning checks, as one job that only runs when Rust files change. Use a separate workflow file (e.g., `.github/workflows/rust.yml`) with path filters, or add the job to an existing workflow.

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. There is no `push` trigger: under the standard's strict ruleset the PR's last run tested the tree that lands on `main`, and `workflow_dispatch` gives a full run by hand. The rules, and the precondition that a repo whose ruleset is not strict restores `push: branches: [main]`, are in the standard's [Job shape and when checks run](../../standards/github-standards.md#job-shape-and-when-checks-run). If the repo already runs these checks as separate jobs, fold them into this one.

```yaml
name: Rust
on:
  pull_request:
    paths: ['**/*.rs', 'Cargo.toml', 'Cargo.lock']
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions:
  contents: read

jobs:
  lint:
    name: Rust Lint
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    permissions:
      contents: read
      checks: write # audit-check publishes its result as a check
    env:
      CARGO_DENY_VERSION: <cargo-deny version, no leading v>
      CARGO_DENY_SHA256: <sha256 of cargo-deny-<version>-x86_64-unknown-linux-musl.tar.gz>
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: dtolnay/rust-toolchain@<full-sha> # master
        with:
          toolchain: stable
          components: rustfmt, clippy
      - name: Rustfmt
        run: cargo fmt --all --check
      - name: Clippy
        if: ${{ !cancelled() }}
        run: cargo clippy --all-targets --all-features -- -D warnings
      - name: Security Audit
        if: ${{ !cancelled() }}
        uses: rustsec/audit-check@<full-sha> # <version>
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      - name: Cargo Deny
        if: ${{ !cancelled() }}
        run: |
          name="cargo-deny-${CARGO_DENY_VERSION}-x86_64-unknown-linux-musl"
          curl -fsSL -o "$RUNNER_TEMP/$name.tar.gz" \
            "https://github.com/EmbarkStudios/cargo-deny/releases/download/${CARGO_DENY_VERSION}/$name.tar.gz"
          echo "$CARGO_DENY_SHA256  $RUNNER_TEMP/$name.tar.gz" | sha256sum -c -
          tar -xzf "$RUNNER_TEMP/$name.tar.gz" -C "$RUNNER_TEMP" --strip-components=1 "$name/cargo-deny"
          "$RUNNER_TEMP/cargo-deny" --log-level warn --manifest-path ./Cargo.toml --all-features check
```

Pin `dtolnay/rust-toolchain` to a commit on its `master` branch and name the toolchain in the input. Its `@stable` form is a moving branch, which fails the zizmor check (`unpinned-uses`).

cargo-deny is installed from its release tarball rather than through `EmbarkStudios/cargo-deny-action`, which is a Docker container action and so needs a Docker daemon: the native step can run on any runner `RUNNER` names. Its flags are the ones the action passed by default. Take `CARGO_DENY_VERSION` from the latest cargo-deny release and `CARGO_DENY_SHA256` from that release's `.sha256` asset for the tarball. It is not a Dependabot ecosystem, so bump both by hand.

To prove the Cargo Deny step can still fail, plant a `*` version requirement in `Cargo.toml` (the `bans` check fails on `wildcards = "deny"`) on a **separate throwaway branch** and open a do-not-merge draft PR from it, as the standard's [Proving a check can fail](../../standards/github-standards.md#proving-a-check-can-fail) describes.

Don't duplicate if Rust lint jobs already exist. Look up latest action versions.

### 7. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `cargo` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "cargo"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
    commit-message:
      prefix: "deps"
      include: "scope"
    labels:
      - "dependencies"
      - "rust"
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
```

### 8. Verify

Run `cargo fmt --all --check` and `cargo clippy --all-targets --all-features -- -D warnings` to confirm. Fix any issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project is a workspace, ensure clippy and fmt run across all workspace members.
