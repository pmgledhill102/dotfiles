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

Add the Rust checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `rust` under the job's `outputs`:

   ```sh
   changed rust '*.rs' '*Cargo.toml' '*Cargo.lock' deny.toml
   ```

2. Add the job below under `jobs:`.
3. Add `rust` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  rust:
    name: Rust Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.rust != 'false' }}
    runs-on: ubuntu-latest # holds a write permission, so never on RUNNER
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
          toolchain: <rust version>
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
      - name: Tests
        if: ${{ !cancelled() }}
        run: cargo test --all-features
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

Pin `dtolnay/rust-toolchain` to a commit on its `master` branch and name the toolchain in the input. Its `@stable` form is a moving branch, which fails the zizmor check (`unpinned-uses`). Name a version, not `stable`, which installs the newest Rust: with `-D warnings`, a new Clippy lint then fails every pull request. Use the version in `rust-toolchain.toml` if there is one, and bump it by hand.

cargo-deny is installed from its release tarball rather than through `EmbarkStudios/cargo-deny-action`, which is a Docker container action and so needs a Docker daemon: the native step needs none. Its flags are the ones the action passed by default. Take `CARGO_DENY_VERSION` from the latest cargo-deny release and `CARGO_DENY_SHA256` from that release's `.sha256` asset for the tarball. It is not a Dependabot ecosystem, so bump both by hand.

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
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      cargo:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 8. Verify

Run `cargo fmt --all --check` and `cargo clippy --all-targets --all-features -- -D warnings` to confirm. Fix any issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project is a workspace, ensure clippy and fmt run across all workspace members.
