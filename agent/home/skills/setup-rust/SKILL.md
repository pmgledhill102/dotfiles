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
vulnerability = "deny"
unmaintained = "warn"
yanked = "warn"

[licenses]
unlicensed = "deny"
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

jobs:
  lint:
    name: Rust Lint
    runs-on: ubuntu-latest # cargo-deny-action is a Docker container action
    steps:
      - uses: actions/checkout@<full-sha> # <version>
      - uses: dtolnay/rust-toolchain@stable
        with:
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
        uses: EmbarkStudios/cargo-deny-action@<full-sha> # <version>
```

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
