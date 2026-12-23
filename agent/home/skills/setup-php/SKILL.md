---
name: setup-php
description: Set up PHP formatting, static analysis and dependency auditing for a project — PHP-CS-Fixer, PHPStan or Psalm, and composer audit, wired into pre-commit and CI.
---

# Set up PHP tooling

## What to install and configure

### 1. PHP-CS-Fixer (formatting)

Create `.php-cs-fixer.dist.php` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```php
<?php

$finder = PhpCsFixer\Finder::create()
    ->in(__DIR__)
    ->exclude('vendor');

return (new PhpCsFixer\Config())
    ->setRules([
        '@PSR12' => true,
        'array_syntax' => ['syntax' => 'short'],
        'ordered_imports' => ['sort_algorithm' => 'alpha'],
        'no_unused_imports' => true,
        'trailing_comma_in_multiline' => true,
        'single_quote' => true,
    ])
    ->setFinder($finder);
```

### 2. PHPStan (static analysis)

Create `phpstan.neon` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```neon
parameters:
    level: 6
    paths:
        - src
    excludePaths:
        - vendor
```

Adjust `paths` and `level` to match the project. Level 6 is a good starting point; level 9 is maximum strictness. For existing codebases, start lower and increase incrementally.

### 3. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# PHP
vendor/
composer.lock
.phpunit.result.cache
.php-cs-fixer.cache
phpstan-baseline.neon
```

Note: `composer.lock` should be committed for applications but may be ignored for libraries. Ask the user which type this project is and adjust accordingly.

### 4. Add pre-commit hooks

Append these repos to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: local
    hooks:
      - id: php-cs-fixer
        name: php-cs-fixer
        entry: vendor/bin/php-cs-fixer fix --dry-run --diff
        language: system
        types: [php]
        pass_filenames: false
      - id: phpstan
        name: phpstan
        entry: vendor/bin/phpstan analyse
        language: system
        types: [php]
        pass_filenames: false
```

### 5. GitHub Actions workflow

Add the PHP checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `php` under the job's `outputs`:

   ```sh
   changed php '*.php' '*composer.json' '*composer.lock' phpstan.neon
   ```

2. Add the job below under `jobs:`.
3. Add `php` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  php:
    name: PHP Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.php != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: shivammathur/setup-php@<full-sha> # <version>
        with:
          php-version: '8.3'
      - run: composer install --no-progress
      - name: PHP-CS-Fixer
        run: vendor/bin/php-cs-fixer fix --dry-run --diff
      - name: PHPStan
        if: ${{ !cancelled() }}
        run: vendor/bin/phpstan analyse
      - name: Composer Audit
        if: ${{ !cancelled() }}
        run: composer audit
      - name: Tests
        if: ${{ !cancelled() }}
        run: vendor/bin/phpunit
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

Adjust `php-version` to match the project. Don't duplicate if PHP lint jobs already exist. Look up latest action versions.

### 6. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `composer` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "composer"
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
      composer:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 7. Verify

Run `vendor/bin/php-cs-fixer fix --dry-run --diff` and `vendor/bin/phpstan analyse` to confirm. Fix any issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project uses Psalm instead of PHPStan, substitute accordingly.
- Adjust the PHP version in CI to match the project's minimum supported version.
