---
name: setup-java
description: Set up Java formatting, linting and dependency auditing for a project — spotless or google-java-format, checkstyle, SpotBugs, PMD and OWASP dependency-check, wired into pre-commit and CI.
---

# Set up Java tooling

## What to install and configure

### 1. google-java-format / spotless

If the project uses **Gradle**, add the Spotless plugin to `build.gradle` or `build.gradle.kts`:

```kotlin
plugins {
    id("com.diffplug.spotless") version "<latest>"
}

spotless {
    java {
        googleJavaFormat()
        removeUnusedImports()
        trimTrailingWhitespace()
        endWithNewline()
    }
}
```

If the project uses **Maven**, add the Spotless plugin to `pom.xml`:

```xml
<plugin>
    <groupId>com.diffplug.spotless</groupId>
    <artifactId>spotless-maven-plugin</artifactId>
    <version>LATEST</version>
    <configuration>
        <java>
            <googleJavaFormat/>
            <removeUnusedImports/>
            <trimTrailingWhitespace/>
            <endWithNewline/>
        </java>
    </configuration>
</plugin>
```

Look up the latest stable version of the Spotless plugin.

### 2. Checkstyle

Create `checkstyle.xml` in the project root (if it doesn't already exist) or use Google's published config:

```xml
<!DOCTYPE module PUBLIC
    "-//Checkstyle//DTD Checkstyle Configuration 1.3//EN"
    "https://checkstyle.org/dtds/configuration_1_3.dtd">
<module name="Checker">
    <module name="TreeWalker">
        <module name="GoogleStyle"/>
    </module>
</module>
```

For most projects, using the Google style checkstyle config via Spotless is sufficient. Only add standalone checkstyle if the project has custom rules.

### 3. SpotBugs / PMD

If the project uses Gradle, add:

```kotlin
plugins {
    id("com.github.spotbugs") version "<latest>"
    id("pmd")
}

pmd {
    isConsoleOutput = true
    ruleSetFiles = files("pmd-ruleset.xml")
}
```

If these are too noisy for an existing codebase, start with Spotless formatting only and add linters incrementally.

### 4. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Java
*.class
*.jar
*.war
*.ear
target/
build/
.gradle/
out/
*.iml
.idea/
```

### 5. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: local
    hooks:
      - id: spotless-check
        name: spotless check
        entry: ./gradlew spotlessCheck
        language: system
        types: [java]
        pass_filenames: false
```

For Maven projects, use `mvn spotless:check` as the entry instead.

### 6. GitHub Actions workflow

Add the Java checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with these lines, and list `java` and `dependency-check` under the job's `outputs`:

   ```sh
   changed java '*.java' '*build.gradle*' '*pom.xml' '*settings.gradle*'
   changed dependency-check '*.java' '*build.gradle*' '*pom.xml' '*settings.gradle*' '*.jar'
   ```

2. Add the jobs below under `jobs:`.
3. Add `java` and `dependency-check` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

These stay **two jobs**, the exception the standard allows: OWASP Dependency Check downloads the vulnerability database and runs for minutes, so it is real work, and running it beside the build saves wall-clock time. The short checks share the build's job, as named steps. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  java:
    name: Spotless & Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.java != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-java@<full-sha> # <version>
        with:
          distribution: 'temurin'
          java-version: '21'
      - name: Spotless
        run: ./gradlew spotlessCheck
      - name: Gradle check
        if: ${{ !cancelled() }}
        run: ./gradlew check

  dependency-check:
    name: OWASP Dependency Check
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.dependency-check != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    env:
      DEPENDENCY_CHECK_VERSION: <dependency-check version, no leading v>
      DEPENDENCY_CHECK_SHA256: <sha256 of dependency-check-<version>-release.zip>
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-java@<full-sha> # <version>
        with:
          distribution: 'temurin'
          java-version: '21'
      - name: ISO week
        id: week
        run: echo "week=$(date -u +%G-%V)" >> "$GITHUB_OUTPUT"
      - uses: actions/cache@<full-sha> # <version>
        with:
          path: ${{ runner.temp }}/dependency-check-data
          key: dependency-check-${{ env.DEPENDENCY_CHECK_VERSION }}-${{ steps.week.outputs.week }}
          restore-keys: dependency-check-${{ env.DEPENDENCY_CHECK_VERSION }}-
      - name: Dependency Check
        env:
          NVD_API_KEY: ${{ secrets.NVD_API_KEY }}
        run: |
          zip="dependency-check-${DEPENDENCY_CHECK_VERSION}-release.zip"
          curl -fsSL -o "$RUNNER_TEMP/$zip" \
            "https://github.com/dependency-check/DependencyCheck/releases/download/v${DEPENDENCY_CHECK_VERSION}/$zip"
          echo "$DEPENDENCY_CHECK_SHA256  $RUNNER_TEMP/$zip" | sha256sum -c -
          unzip -q "$RUNNER_TEMP/$zip" -d "$RUNNER_TEMP"
          # The key goes in a properties file, never on the command line.
          props="$RUNNER_TEMP/dependency-check.properties"
          printf 'nvd.api.key=%s\n' "$NVD_API_KEY" > "$props"
          "$RUNNER_TEMP/dependency-check/bin/dependency-check.sh" \
            --project "$GITHUB_REPOSITORY" --scan . --format HTML --out reports \
            --data "$RUNNER_TEMP/dependency-check-data" --propertyfile "$props" \
            --failOnCVSS 7
```

Dependency-Check is installed from its release zip rather than through `dependency-check/Dependency-Check_Action`, which is a Docker container action and so needs a Docker daemon: the native job can run on any runner `RUNNER` names. Three things differ from the action, and each is load-bearing:

- **It keeps its own vulnerability data.** The action ran `--noupdate` against a database baked into its nightly image. Natively, Dependency-Check downloads the NVD data into `--data` and updates it on each run. The cache keeps that download to one a week: a run restores the newest copy, updates it incrementally, and the first run of a new ISO week saves the result. GitHub scopes a cache saved on a PR branch to that PR, so a weekly run on `main` is what saves a copy every PR can restore; without it each new PR downloads the whole database. The key carries the version, because a new release can change the database format.
- **It needs an NVD API key.** Request one free from the NVD and store it as the repository secret `NVD_API_KEY`. Without one the download is rate-limited hard: the first run takes far longer and can fail part-way. The step writes the key to a properties file because a key passed as `--nvdApiKey` lands in any log line that echoes the command.
- **It fails on findings.** Dependency-Check exits 0 whatever it finds unless it is given `--failOnCVSS`, and the action passed none, so that step was decorative. `7` fails the job on a High or Critical CVSS score; lower it to fail on more. A false positive is suppressed in a `--suppression` file, not by raising the threshold.

Add that weekly run to `ci.yml`'s triggers. It runs every job, because anything that is not a pull request answers `true` in the detection step:

```yaml
on:
  pull_request:
  # Weekly on main, so the vulnerability data cache is saved where every PR can restore it.
  schedule:
    - cron: '<minute> <hour> * * 1'
  workflow_dispatch:
```

Take `DEPENDENCY_CHECK_VERSION` from the latest Dependency-Check release. The release publishes a GPG signature (`.asc`) rather than a checksum file: verify the zip against it at setup time where you can, then pin its `sha256sum` as `DEPENDENCY_CHECK_SHA256`, so later runs prove they got the same bytes. It is not a Dependabot ecosystem, so bump both by hand. The weekly Dependency Check run on `main` also catches a CVE published against a dependency that has not changed.

To prove the Dependency Check step can still fail, commit a jar with a known Critical CVE (for example `commons-collections-3.2.1.jar`, CVE-2015-7501) on a **separate throwaway branch** and open a do-not-merge draft PR from it, as the standard's [Proving a check can fail](../../standards/github-standards.md#proving-a-check-can-fail) describes.

Adjust for Maven if the project uses `pom.xml` instead of Gradle. Don't duplicate if Java lint jobs already exist. Look up latest action versions.

### 7. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `gradle` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "gradle"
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
      gradle:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

If the project uses Maven instead of Gradle, use `maven` as the `package-ecosystem` value.

### 8. Verify

Run `./gradlew spotlessCheck` (or `mvn spotless:check`) to confirm formatting. Fix any issues with `./gradlew spotlessApply`.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- Ask the user whether the project uses Gradle or Maven before configuring.
- Adjust the Java version in CI to match the project's target.
