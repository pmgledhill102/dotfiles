---
name: setup-terraform
description: Set up Terraform formatting, linting and security scanning for a project — terraform fmt and validate, tflint, tfsec and checkov, wired into pre-commit and CI.
---

# Set up Terraform tooling

## What to install and configure

### 1. Terraform version

The estate declares two values in the spec's `terraform` block, and this repo
takes both from there rather than choosing its own. Read them from the local
copy, which every surface carries:

```sh
SPEC="${CLAUDE_STANDARDS_SPEC:-$HOME/.claude/standards/github-repo.json}"
python3 -c 'import json, sys; t = json.load(open(sys.argv[1]))["terraform"]; print("floor", t["floor"]); print("pin", t["pin"])' "$SPEC"
```

- **`floor`** is what every root and module declares, as a bare lower bound
  — no `~>`, no `<`:

  ```hcl
  terraform {
    required_version = ">= <floor>"
  }
  ```

  Declare an *older* floor only if the configuration is known to run on it,
  and a newer one only when it uses a feature that needs it. Never raise it
  to match the pin.
- **`pin`** is the exact version CI installs: it goes in the workflow's
  `terraform_version` (step 5), or the `terraform-version` input if the repo
  calls the shared reusable workflow. The cloud sandbox runs the same version.

If an existing repo's floor is above the pin, or its CI runs another version,
stop and report it rather than editing either: moving the pin is one change
across the estate, because state written by a newer Terraform cannot be read
by an older one. The rationale is [github-standards.md, Terraform
versions](../../standards/github-standards.md#terraform-versions).

### 2. tflint

Create `.tflint.hcl` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```hcl
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.31.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
```

Adjust the cloud provider plugin based on what the project uses (AWS, Azure, GCP). Remove the AWS plugin if not applicable and add the relevant one. If unsure, ask the user.

### 3. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Terraform
.terraform/
*.tfstate
*.tfstate.backup
crash.log
override.tf
override.tf.json
*_override.tf
*_override.tf.json

# Saved plans. `*.tfplan` alone does not match `tf.plan`, which is the name
# every `-out=` example produces, so a plan can sit untracked-but-not-ignored
# until a `git add -A` sweeps it in. A plan file is a zip of resource
# attributes, so it is the wrong thing to publish by accident.
*.tfplan
tf.plan
*.plan

# Lock files: commit a ROOT's, ignore a MODULE's.
#
# A root lock pins the provider version a plan and apply actually use, so
# HashiCorp recommends committing it -- and it is what gives Dependabot a
# pinned version to raise a pull request against. A blanket ignore leaves a
# repo with no lock and therefore nothing to watch.
#
# A child module inherits the calling root's provider selection, so a lock
# there pins nothing that reaches a plan, and it records a hash per platform,
# so the next `init` on another machine rewrites it and the pre-commit hook
# fails the push.
modules/*/.terraform.lock.hcl
```

**Generate root locks for every platform that runs `init`**, not just the one
that happened to run it:

```sh
terraform -chdir=<root> providers lock \
  -platform=linux_amd64 -platform=darwin_amd64 -platform=darwin_arm64
```

A single-hash lock rewrites itself on the next machine, which surfaces as the
pre-commit hook failing a push with `files were modified by this hook`.

### 4. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: <latest tag>
    hooks:
      - id: terraform_fmt
      - id: terraform_validate
      - id: terraform_tflint
        args:
          - --args=--config=__GIT_WORKING_DIR__/.tflint.hcl
      - id: terraform_trivy
        args:
          - --args=--ignorefile=__GIT_WORKING_DIR__/.trivyignore
      - id: terraform_checkov
        args:
          - --args=--config-file=__GIT_WORKING_DIR__/.checkov.yaml
```

Look up the latest release tag and use it for the `rev:` value.

Keep those `args:` even though the bare hook ids look correct and test clean:
each of these three hooks runs once per scanned directory and resolves a
relative config path against *that* directory, so a repo-root `.tflint.hcl`,
`.trivyignore` or `.checkov.yaml` is picked up under `pre-commit run
--all-files` — where the run starts at the root — and silently ignored on an
ordinary commit that touches only a subdirectory. `__GIT_WORKING_DIR__` is
pre-commit-terraform's placeholder for the repository root, so the explicit
path makes both runs read the same config.

### 5. GitHub Actions workflow

Add the Terraform checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `terraform` under the job's `outputs`:

   ```sh
   changed terraform '*.tf' '*.tfvars' '*.terraform.lock.hcl' .tflint.hcl
   ```

2. Add the job below under `jobs:`.
3. Add `terraform` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  terraform:
    name: Terraform Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.terraform != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    env:
      CHECKOV_VERSION: <checkov version>
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: hashicorp/setup-terraform@<full-sha> # <version>
        with:
          terraform_version: <pin>  # the spec's terraform.pin, never unset
      - uses: terraform-linters/setup-tflint@<full-sha> # <version>
        with:
          tflint_version: v0.53.0  # unset installs the newest

      - name: Terraform fmt
        run: terraform fmt -check -recursive

      # A root module is a directory with a committed lock file (step 3);
      # a child module is validated through the roots that call it.
      - name: Terraform validate
        if: ${{ !cancelled() }}
        run: |
          roots=$(git ls-files '*.terraform.lock.hcl' | xargs -r -n1 dirname | sort -u)
          [ -n "$roots" ] || roots=.
          failed=0
          for root in $roots; do
            echo "::group::$root"
            if ! { terraform -chdir="$root" init -backend=false -input=false &&
                   terraform -chdir="$root" validate; }; then
              echo "::error::terraform validate failed in $root"
              failed=1
            fi
            echo "::endgroup::"
          done
          exit "$failed"

      - name: TFLint
        if: ${{ !cancelled() }}
        run: |
          tflint --init
          # --recursive reads a config per directory. Without --config the
          # root .tflint.hcl is ignored below the root, provider rules included.
          tflint --recursive --config="$GITHUB_WORKSPACE/.tflint.hcl"

      - name: Trivy
        if: ${{ !cancelled() }}
        uses: aquasecurity/trivy-action@<full-sha> # <version>
        with:
          scan-type: config
          scan-ref: .
          exit-code: '1'

      - name: Checkov
        if: ${{ !cancelled() }}
        run: |
          pipx install --quiet "checkov==${CHECKOV_VERSION}"
          checkov --directory . --framework terraform
```

The validate loop keeps going after a failing root so that every broken root shows in one run, and fails the step at the end if any did. A repo with no lock file yet validates the repository root alone. If a repo's roots are laid out some other way (no committed locks, or roots under a fixed directory such as `envs/*`), change the `roots=` line to list them, rather than validating every directory with a `.tf` file in it: a child module validated on its own fails on the provider configuration its caller supplies.

Trivy's config scan exits 0 on findings unless it is given `exit-code: '1'`, so without that line the step is decorative.

Checkov is installed with `pipx` rather than through `bridgecrewio/checkov-action`, which is a Docker container action and so needs a Docker daemon: the native step can run on any runner `RUNNER` names. It scans the same directory and framework, and fails on findings as the action did. The `terraform_checkov` hook runs whatever `checkov` is on `PATH`, so there is no hook `rev:` to follow: take `CHECKOV_VERSION` from the latest checkov release on PyPI, which never replaces a published version's files, as `setup-common` does for semgrep. It is not a Dependabot ecosystem, so bump it by hand.

To prove each step of `Terraform Lint` can still fail, plant one violation per step (unformatted code, an invalid reference, a tflint finding, a misconfigured resource for Trivy and Checkov) on a **separate throwaway branch** cut from the PR branch, and open a do-not-merge draft PR from it. Never push them to the real PR branch, not even as a commit to drop or revert later: the PR's history keeps them, and the sandbox refuses the force-push that would remove them. Record which step failed for which planted reason from the job logs, close the throwaway PR, and list its branch for the owner to delete, because the sandbox cannot delete a remote branch. The standard's [Proving a check can fail](../../standards/github-standards.md#proving-a-check-can-fail) carries the rule.

Don't duplicate if Terraform lint jobs already exist; if the repo has separate `TFLint` or `Security Scan` jobs, fold them into this one, and update the ruleset if it required them. Look up latest action versions. Keep `tflint_version` at the `tflint` pin in `home/standards/tools.json`, which the cloud sandbox installs.

### 6. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `terraform` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "terraform"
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
      terraform:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 7. Verify

Run `pre-commit run --all-files` to confirm hooks work. Fix any lint or formatting issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- Ask the user which cloud provider(s) the project targets before configuring tflint plugins.
