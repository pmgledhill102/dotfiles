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

Add the Ruby checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `ruby` under the job's `outputs`:

   ```sh
   changed ruby '*.rb' '*Gemfile' '*Gemfile.lock' .rubocop.yml
   ```

2. Add the job below under `jobs:`.
3. Add `ruby` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  ruby:
    name: Ruby Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.ruby != 'false' }}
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
      - name: Tests
        if: ${{ !cancelled() }}
        run: bundle exec rake test
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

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
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      bundler:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 6. Verify

Run `bundle exec rubocop` to confirm. Fix any issues with `bundle exec rubocop --auto-correct`.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project uses Rails, add `rubocop-rails` to the RuboCop config and Gemfile.
- Only include brakeman for Rails applications.
