---
name: setup-ruby
description: Set up Ruby formatting, linting and security scanning for a project — rubocop, brakeman and bundler-audit, wired into pre-commit and CI.
---

# Set up Ruby tooling

## What to install and configure

### 1. RuboCop (formatting + linting)

Create `.rubocop.yml` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```yaml
require:
  - rubocop-performance
  - rubocop-rake

AllCops:
  TargetRubyVersion: 3.3
  NewCops: enable
  SuggestExtensions: false
  Exclude:
    - 'vendor/**/*'
    - 'db/schema.rb'

Style/Documentation:
  Enabled: false

Metrics/MethodLength:
  Max: 20

Layout/LineLength:
  Max: 120
```

Adjust `TargetRubyVersion` to match the project. If the project uses Rails, add `rubocop-rails` to the require list.

### 2. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Ruby
*.gem
*.rbc
.bundle/
vendor/bundle/
coverage/
tmp/
log/
.byebug_history
```

### 3. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/rubocop/rubocop
    rev: <latest tag>
    hooks:
      - id: rubocop
        args: ['--auto-correct']
```

Look up the latest release tag and use it for the `rev:` value.

### 4. GitHub Actions workflow

Create or update the CI workflow to include Ruby linting and security scanning checks, as one job that only runs when Ruby files change. Use a separate workflow file (e.g., `.github/workflows/ruby.yml`) with path filters, or add the job to an existing workflow.

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. There is no `push` trigger: under the standard's strict ruleset the PR's last run tested the tree that lands on `main`, and `workflow_dispatch` gives a full run by hand. The rules, and the precondition that a repo whose ruleset is not strict restores `push: branches: [main]`, are in the standard's [Job shape and when checks run](../../standards/github-standards.md#job-shape-and-when-checks-run). If the repo already runs these checks as separate jobs, fold them into this one.

```yaml
name: Ruby
on:
  pull_request:
    paths: ['**/*.rb', 'Gemfile', 'Gemfile.lock', '.rubocop.yml']
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions:
  contents: read

jobs:
  lint:
    name: Ruby Lint
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: ruby/setup-ruby@<full-sha> # <version>
        with:
          bundler-cache: true
      - name: RuboCop
        run: bundle exec rubocop
      - name: Brakeman
        if: ${{ !cancelled() }}
        run: bundle exec brakeman --no-pager
      - name: Bundler Audit
        if: ${{ !cancelled() }}
        run: bundle exec bundle-audit check --update
```

Don't duplicate if Ruby lint jobs already exist. Look up latest action versions.

Add `brakeman` and `bundler-audit` to the `Gemfile`'s `development` group with `require: false`, beside `rubocop`, and commit the updated `Gemfile.lock`. Running them through `bundle exec` pins their versions; a bare `gem install` in the step runs whatever was published last, and fails the zizmor check (`adhoc-packages`).

Brakeman is only relevant for Rails applications. If the project is not a Rails app, leave out the Brakeman step.

### 5. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `bundler` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "bundler"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
    commit-message:
      prefix: "deps"
      include: "scope"
    labels:
      - "dependencies"
      - "ruby"
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
```

### 6. Verify

Run `bundle exec rubocop` to confirm. Fix any issues with `bundle exec rubocop --auto-correct`.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project uses Rails, add `rubocop-rails` to the RuboCop config and Gemfile.
- Only include brakeman for Rails applications.
