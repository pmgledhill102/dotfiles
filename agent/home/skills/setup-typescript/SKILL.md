---
name: setup-typescript
description: Set up TypeScript formatting, linting, type checking and dependency auditing for a project — prettier, eslint with typescript-eslint, tsc --noEmit and npm audit, wired into pre-commit and CI.
---

# Set up TypeScript tooling

## What to install and configure

### 1. Prettier (formatting)

Create `.prettierrc` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```json
{
  "semi": true,
  "singleQuote": true,
  "trailingComma": "all",
  "printWidth": 100,
  "tabWidth": 2
}
```

Create `.prettierignore` if it doesn't exist:

```text
node_modules/
dist/
build/
coverage/
```

### 2. ESLint with typescript-eslint

Create `eslint.config.ts` in the project root (if it doesn't already exist). If one exists, review and suggest additions.

```ts
import eslint from '@eslint/js';
import tseslint from 'typescript-eslint';

export default tseslint.config(
  eslint.configs.recommended,
  ...tseslint.configs.recommendedTypeChecked,
  {
    languageOptions: {
      parserOptions: {
        projectService: true,
        tsconfigRootDir: import.meta.dirname,
      },
    },
    rules: {
      '@typescript-eslint/no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
      '@typescript-eslint/no-explicit-any': 'warn',
      '@typescript-eslint/explicit-function-return-type': 'off',
      'no-console': 'warn',
    },
  },
  {
    ignores: ['node_modules/', 'dist/', 'build/', 'coverage/'],
  },
);
```

If type-checked rules are too slow or noisy for the project, use `tseslint.configs.recommended` instead of `recommendedTypeChecked`.

### 3. TypeScript strict mode

Review `tsconfig.json` and suggest enabling strict mode if not already set:

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitOverride": true,
    "forceConsistentCasingInFileNames": true
  }
}
```

Do not overwrite existing `tsconfig.json`. Only suggest additions for missing strict options.

### 4. .gitignore

Append these lines to `.gitignore` if they aren't already present:

```gitignore
# Node.js / TypeScript
node_modules/
dist/
build/
coverage/
*.tgz
.npm
.eslintcache
*.tsbuildinfo
```

### 5. Add pre-commit hooks

Append this repo to the existing `.pre-commit-config.yaml`. Use `repo: local` hooks running the project's own binaries — not the `pre-commit/mirrors-*` repos: `mirrors-prettier` is archived and no longer receives releases, and both mirrors pin their own copy of the tool, so the hook and `package.json` can silently run different versions.

```yaml
  - repo: local
    hooks:
      - id: prettier
        name: prettier
        entry: npx --no-install prettier --write
        language: system
        types_or: [ts, tsx, javascript, jsx, json, css, markdown]
      - id: eslint
        name: eslint
        entry: npx --no-install eslint
        language: system
        types_or: [ts, tsx]
```

`--no-install` matters: without it, a missing `node_modules` makes npx silently download some other version instead of failing. Both tools must be devDependencies — `npm install -D prettier eslint typescript typescript-eslint @eslint/js` if they aren't already.

### 6. GitHub Actions workflow

Add the TypeScript checks to the repo's one pull request workflow, `.github/workflows/ci.yml`, which `setup-common` creates. **Do not give them a workflow of their own with a `paths:` filter**: GitHub cannot require a check that may never start, so a failure there would not block a merge. The standard's [One workflow, one gate](../../standards/github-standards.md#one-workflow-one-gate) has the pattern and its reasons. In that file:

1. Add the "What changed" step to `Checks` if it is not there, with this line, and list `typescript` under the job's `outputs`:

   ```sh
   changed typescript '*.ts' '*.tsx' '*package.json' '*package-lock.json' '*tsconfig*.json' .node-version
   ```

2. Add the job below under `jobs:`.
3. Add `typescript` to the `needs` of `Gate`. If this is the first job beyond `Checks`, add `Gate` from the standard and change the ruleset's required check from `Checks` to `Gate` (`/setup-repo` step 5).

The checks run as named steps of **one job**, not a job each: GitHub bills every job in whole minutes, so a job per short check bills a minute for seconds of work. Every step after the first check carries `if: ${{ !cancelled() }}`, so one run shows every failing check and the job still fails. If the repo already runs these checks as separate jobs or in a workflow of their own, move them into this shape and delete the old file.

```yaml
  typescript:
    name: Lint & Type Check
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.typescript != 'false' }}
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<full-sha> # <version>
        with:
          persist-credentials: false
      - uses: actions/setup-node@<full-sha> # <version>
        with:
          node-version-file: '.node-version'
          cache: 'npm'
      - run: npm ci
      - name: Prettier
        run: npx prettier --check .
      - name: ESLint
        if: ${{ !cancelled() }}
        run: npx eslint .
      - name: Type Check
        if: ${{ !cancelled() }}
        run: npx tsc --noEmit
      - name: npm Audit
        if: ${{ !cancelled() }}
        run: npm audit --audit-level=high
      - name: Tests
        if: ${{ !cancelled() }}
        run: npm test
```

**Tests belong in this job** while the suite takes under about a minute, and in a job of their own, added in the same way, once it takes longer. Match the command to the project's test runner. Leave the step out only while the project has no tests, and add it with the first one.

If the project doesn't have `.node-version`, use a fixed `node-version: '22'` (or whatever the project uses). Don't duplicate if TypeScript lint jobs already exist. Look up latest action versions.

### 7. Dependabot ecosystem

If the `npm` ecosystem is already configured in `.github/dependabot.yml` (e.g. from `setup-node`), skip this step. Otherwise, read `.github/dependabot.yml` and add the `npm` ecosystem entry:

```yaml
  - package-ecosystem: "npm"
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
      npm:
        patterns: ["*"]
        update-types: [minor, patch]
    assignees:
      - "<the repo owner>"
```

Minor and patch updates share one pull request, and each major arrives alone. `/setup-common` step 8b says why `cooldown` and `assignees` are there, and why the entry names no `labels`.

### 8. Verify

Run `npx tsc --noEmit`, `npx prettier --check .`, and `npx eslint .` to confirm. Fix any issues.

## Important

- Do NOT overwrite existing configs. Read first and merge.
- If `.pre-commit-config.yaml` doesn't exist, tell the user to run `setup-common` first.
- Use ESLint flat config format. If the project has an existing `.eslintrc.*`, don't migrate unless asked.
- If the project uses yarn or pnpm instead of npm, adjust commands and CI accordingly.
- If the project is a monorepo, adjust `tsconfig.json` paths and ESLint config accordingly.
