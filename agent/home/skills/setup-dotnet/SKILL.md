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
    <!-- Restore fails on a high or critical advisory, in transitive packages
         too. The lower two stay warnings. -->
    <NuGetAuditMode>all</NuGetAuditMode>
    <WarningsAsErrors>$(WarningsAsErrors);NU1903;NU1904</WarningsAsErrors>
    <WarningsNotAsErrors>$(WarningsNotAsErrors);NU1901;NU1902</WarningsNotAsErrors>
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

Add the .NET checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `dotnet` under the job's `outputs`:

   ```sh
   changed dotnet '*.cs' '*.csproj' '*.sln' '*Directory.Build.props'
   ```

2. Add the job below under `jobs:`.
3. Add `dotnet` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  dotnet:
    name: Build & Lint
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.dotnet != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-dotnet@<full-sha> # <version>
        with:
          dotnet-version: '10.0.x'
      - name: Restore and audit dependencies
        run: dotnet restore
      - name: Build
        run: dotnet build --no-restore /p:TreatWarningsAsErrors=true
      - name: Format
        if: ${{ !cancelled() }}
        run: dotnet format --verify-no-changes --verbosity minimal
      - name: Tests
        if: ${{ !cancelled() }}
        run: dotnet test --no-build
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

NuGet's own audit runs during `dotnet restore`, and the properties in step 2 make it fail on a known vulnerability. Do not add a check that fails on a package being out of date: every pull request would go red on the day of a release, while Dependabot waits seven days on purpose.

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
    open-pull-requests-limit: 5
    cooldown:
      default-days: 7
    groups:
      nuget:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 7. Verify

Run `dotnet build` to confirm analysers are active and no warnings are emitted. Run `dotnet format --verify-no-changes` to confirm formatting.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- If the project uses a `.sln` file, ensure `dotnet format` targets the solution.
- Adjust the .NET SDK version in CI to match the project's target framework.
