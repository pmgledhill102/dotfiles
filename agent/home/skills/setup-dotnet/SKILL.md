---
name: setup-dotnet
description: Set up .NET and C# formatting, analysers, security scanning and dependency auditing for a project — dotnet format, Roslyn analysers, SecurityCodeScan, wired into pre-commit and CI.
---

# Set up .NET tooling

## What to install and configure

### 1. EditorConfig for CSharp

Append C#-specific settings to `.editorconfig` (merge with existing):

```ini
[*.cs]
indent_size = 4
csharp_new_line_before_open_brace = all
csharp_new_line_before_else = true
csharp_new_line_before_catch = true
csharp_new_line_before_finally = true
csharp_indent_case_contents = true
csharp_indent_switch_labels = true
csharp_space_after_cast = false
csharp_space_after_keywords_in_control_flow_statements = true
dotnet_sort_system_directives_first = true

# Naming conventions
dotnet_naming_style.pascal_case.capitalization = pascal_case
dotnet_naming_style.camel_case.capitalization = camel_case
dotnet_naming_style.underscore_prefix.capitalization = camel_case
dotnet_naming_style.underscore_prefix.required_prefix = _
```

### 2. Directory.Build.props (Roslyn analysers + SecurityCodeScan)

Create or update `Directory.Build.props` in the solution root:

```xml
<Project>
  <PropertyGroup>
    <TreatWarningsAsErrors>true</TreatWarningsAsErrors>
    <EnforceCodeStyleInBuild>true</EnforceCodeStyleInBuild>
    <AnalysisLevel>latest-recommended</AnalysisLevel>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="SecurityCodeScan.VS2019" Version="*">
      <PrivateAssets>all</PrivateAssets>
      <IncludeAssets>runtime; build; native; contentfiles; analyzers</IncludeAssets>
    </PackageReference>
  </ItemGroup>
</Project>
```

Look up the latest stable version of `SecurityCodeScan.VS2019` (or `SecurityCodeScan.VS2022` for .NET 8+) and pin it instead of `*`.

### 3. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# .NET
bin/
obj/
*.user
*.suo
*.userosscache
*.sln.docstates
packages/
*.nupkg
project.lock.json
```

### 4. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`:

```yaml
  - repo: https://github.com/dotnet/format
    rev: <latest tag>
    hooks:
      - id: dotnet-format
        args: ['--verbosity', 'minimal']
```

If no pre-commit hook is available for `dotnet format`, use a local hook instead:

```yaml
  - repo: local
    hooks:
      - id: dotnet-format
        name: dotnet format
        entry: dotnet format --verbosity minimal
        language: system
        types: [c#]
```

### 5. GitHub Actions workflow

Create or update the CI workflow to include .NET build, lint, and security scanning checks, as one job that only runs when C# files change. Use a separate workflow file (e.g., `.github/workflows/dotnet.yml`) with path filters, or add the job to an existing workflow.

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. There is no `push` trigger: under the standard's strict ruleset the PR's last run tested the tree that lands on `main`, and `workflow_dispatch` gives a full run by hand. The rules, and the precondition that a repo whose ruleset is not strict restores `push: branches: [main]`, are in the standard's [Job shape and when checks run](../../standards/github-standards.md#job-shape-and-when-checks-run). If the repo already runs these checks as separate jobs, fold them into this one.

```yaml
name: .NET
on:
  pull_request:
    paths: ['**/*.cs', '**/*.csproj', '**/*.sln', 'Directory.Build.props']
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions:
  contents: read

jobs:
  build-and-lint:
    name: Build & Lint
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-dotnet@<full-sha> # <version>
        with:
          dotnet-version: '8.0.x'
      - run: dotnet restore
      - name: Build
        run: dotnet build --no-restore /p:TreatWarningsAsErrors=true
      - name: Format
        if: ${{ !cancelled() }}
        run: dotnet format --verify-no-changes --verbosity minimal
      - name: Dependency Audit
        if: ${{ !cancelled() }}
        run: |
          dotnet tool install --global dotnet-outdated-tool
          dotnet outdated --fail-on-updates
```

`dotnet outdated` exits 0 whatever it finds, so without `--fail-on-updates` the audit step can never fail. If a red step on every outdated package is too noisy for a project, drop the flag and rename the step to say it only reports. Don't leave a step called an audit that can't fail.

Adjust `dotnet-version` to match the project. Don't duplicate if .NET build jobs already exist. Look up latest action versions.

### 6. Dependabot ecosystem

Read `.github/dependabot.yml` and add the `nuget` ecosystem entry if it isn't already present. Don't duplicate entries.

```yaml
  - package-ecosystem: "nuget"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
    commit-message:
      prefix: "deps"
      include: "scope"
    labels:
      - "dependencies"
      - "dotnet"
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
```

### 7. Verify

Run `dotnet build` to confirm analysers are active and no warnings are emitted. Run `dotnet format --verify-no-changes` to confirm formatting.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project uses a `.sln` file, ensure `dotnet format` targets the solution.
- Adjust the .NET SDK version in CI to match the project's target framework.
