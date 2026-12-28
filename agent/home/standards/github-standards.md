# GitHub estate standards

The rules for every repository under `pmgledhill102`. The reasons are in the
[rationale](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-standards-rationale.md)
and, for CI, the
[Actions guide](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-actions-guide.md).

- **Read the local copy**, `$HOME/.claude/standards/github-standards.md`,
  rather than fetching this page. The values are in `github-repo.json` beside
  it.
- **A value changes in both files, in one PR.** `/setup-repo` applies the spec
  and the estate audit compares repos with it.
- **Where a skill disagrees with this document, the skill has a bug.**
- **A repo may deviate only explicitly**, in a repo ADR that names the rule and
  why ([ADR-0015](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0015-tiered-adrs.md)).
- **This document never says what a repo's settings are today.** Audits, tier
  assignments and the archive list are private, in `paul-context`
  ([ADR-0022](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0022-public-artefact-content.md)).

## Account context

The estate is a **personal GitHub Pro account**.

- **Pro is needed.** On Free, rulesets on private repos stay visible in the
  settings and stop applying.
- **Nothing is inherited.** There are no organisation-wide rulesets or
  defaults, so each repo is set by script and checked by audit.
- **Two account settings keep the failure alerts working**, and no repo
  declares them: GitHub's Actions notifications on *"Only notify for failed
  workflows"*, and the Gmail filter that applies `auto/github/ci-failure`.

## Merge methods

| Setting | Value |
| --- | --- |
| Allow merge commits | **on** |
| Allow squash merging | **off** |
| Allow rebase merging | **off** |
| Automatically delete head branches | on |
| Allow auto-merge | on where CI gates exist (the `automerge` tier) |
| Merge commit message | title `PR_TITLE`, body `PR_BODY` (API only) |

- **Squash and rebase are off, not just discouraged.** Both give commits new
  SHAs, which breaks any branch stacked on them, and squash can drop a
  `Closes #N` trailer. Clean up fixup commits with `git rebase -i` before
  merging.
- **Never require linear history.** It blocks merge commits whatever the repo
  settings say, and shows up only when a green PR refuses to merge.
- **Set no squash message format.** `gh` turns squash back on to set it.
- **Read history with `--first-parent`**, in `git log` and `git bisect`: a
  commit inside a branch may never have passed CI.
- **After re-enabling merge commits, pick the method by hand once.** The merge
  button remembers the last one used.

### Keeping armed PRs current

The ruleset requires branches to be up to date. On an `automerge`-tier repo,
`update-auto-merge-prs.yaml` merges the default branch into the next armed PR to
merge, one at a time. `/setup-common` installs it, and the spec declares the
properties it must have.

- **Arming auto-merge is the approval.** Who may arm is set by review depth
  ([ADR-0025](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0025-review-depth-sets-the-workflow.md)).
  Dependabot's patch and minor updates are armed by their own workflow.
- **It pushes with a [merger App token](#the-merger-token), never
  `GITHUB_TOKEN`**, whose pushes start no `pull_request` run, so the checks
  would never report.
- **It merges and never rebases**, only armed PRs from the same repository, and
  its runs queue rather than cancel.
- **It sends `expected_head_sha`.** On a 422 whose message is
  `expected head sha didn't match current head ref`, it re-reads the branch
  and retries once. Match the message, not the status: a conflict is a 422
  too.
- **It cannot resolve a conflict.** The run goes red, and someone fixes it by
  hand.
- **One PR is level at a time**, so five armed at once cost about five runs, not
  15. While an armed PR is level and its required checks have not failed, the
  rest wait. Otherwise the lowest number goes next, and a PR whose checks
  already failed goes last.
- **A failed run moves the queue on.** The workflow also triggers on the pull
  request workflow's `workflow_run`, by name (`CI`); a repo whose workflow has
  another name changes that line. That run only dispatches the update, because
  the broker accepts a dispatch and not a `workflow_run`.

## Branch rules: rulesets, not classic protection

**Use rulesets.** Move a repo off classic branch protection when you next touch
it, and build nothing new on it.

### The standard ruleset (default branch)

One ruleset per repo:

| Rule | Setting |
| --- | --- |
| Require a pull request before merging | on; required approvals **0** |
| Require status checks to pass | on, with branches up to date; the contexts are per repo (`protected` tier and up) |
| Block force pushes | on |
| Restrict deletions | on |
| Require linear history | **off, prohibited** |
| Bypass list | empty; an exception is a declared deviation |

- **No direct push to the default branch, in any repo.** The pull request,
  force-push and deletion rules are in the `baseline` tier, so every repo has
  them, deployed or not. They stop a stolen write token as well as a careless
  push.
- **A repo that needs a direct push declares a deviation** on
  `ruleset.bypass_actors` in `paul-context/registry/repo-tiers.json`, naming
  the actor and why. The narrowest actor that works is Repository admin:

  ```json
  {"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}
  ```

- **Never put an App or the GitHub Actions integration on the bypass list.**
  Anything that can push a workflow to a branch could then use that workflow's
  `GITHUB_TOKEN` to push to the default branch.

### Migration order and its hazards

- **Convert one repo with the full Dependabot auto-merge setup first**, and see
  one real Dependabot PR go all the way through before converting others.
- **After each conversion, check that the required contexts survived.** A
  conversion can drop a single required check, and the repo still looks
  protected:

  ```sh
  ID=$(gh api "repos/pmgledhill102/$REPO/rulesets" --jq '.[0].id')
  gh api "repos/pmgledhill102/$REPO/rulesets/$ID" \
    --jq '[.rules[]|select(.type=="required_status_checks")
           |.parameters.required_status_checks[].context]'
  # Must list the contexts the classic rule required. Empty means dropped.
  ```

- **When a CI job is moved, renamed or removed, update the required contexts in
  the same change**, in both repos if it moved between two. A required name
  that nothing reports blocks every PR.

### Handing the owner a settings change

A cloud sandbox is refused writes to settings, rulesets and variables, so the
owner makes them.

- **Give a `gh` command to paste, and the read that checks it.** The link to the
  settings page comes second. A secret follows its own rule: never put its
  value in a command.
- **Run the read half first**, against the real repo, and say that the write
  half is untested. When the owner says it is done, run the read again.
- **Send a ruleset back whole.** A `PUT` with `rules` replaces the full list, so
  any rule left out is removed. Read the live rules, change one part, and send
  them all:

  ```sh
  # Stop requiring one check. The output lists the checks still required.
  RS=repos/<owner>/<repo>/rulesets/<id>
  gh api "$RS" --jq '{rules: (.rules | map(
      if .type == "required_status_checks"
      then .parameters.required_status_checks |= map(select(.context != "<old check>"))
      else . end))}' |
    gh api -X PUT "$RS" --input - --jq '.rules[]
      | select(.type == "required_status_checks")
      | .parameters.required_status_checks[].context'
  ```

  To swap a name, replace the `select(...)` with
  `if .context == "<old check>" then .context = "<new check>" else . end`.

## Pull request templates

Every active repo has `.github/pull_request_template.md`, with a summary, the
type of change, the repo's own quality gates, and anything the repo needs,
such as Terraform plan output.

- List only gates that exist and can be run.
- Answer "not applicable" with the reason, rather than deleting the section.

## Dependabot

**It has two halves, and neither shows that the other is missing.**

**Settings**, on every active repo: dependency graph, alerts, security updates
and grouped security updates, all on. On a private repo the graph has to be
turned on by hand, and nothing else works without it.

**Files**, on repos whose CI is worth trusting:

- **`dependabot.yml`**: weekly, patch and minor updates grouped per ecosystem,
  majors on their own, and a 7-day cooldown on **every** entry.
- **Check that an ecosystem accepts the per-severity cooldown keys** before
  adding them. One rejected key silently disables the whole file.
- **The auto-merge workflow** approves and merges **patch and minor only**, with
  `--merge`. A major waits for a human.

**Never enable auto-merge without a required status check.**
`gh pr merge --auto` then merges immediately, because the wait comes from the
ruleset.

Which repo gets what is in `paul-context/registry/dependabot-standard.md`.

### The merger token

Both auto-merge workflows get a short-lived token from the owner's **merger**
GitHub App, through the owner's token broker, in exchange for the job's OIDC
token ([ADR-0029](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0029-github-apps-replace-pats.md)).
No secret is stored. `/setup-common` 8c to 8e have the step to copy.

- **App permissions:** Contents, Pull requests and Workflows, read and write,
  plus the forced Metadata read. Nothing else, and none can be trimmed.
- **Install the App only on repos that have the standard ruleset.** The ruleset
  is what stops a stolen token reaching a default branch.
- **The two file names are fixed**: the broker accepts only `main`'s copy of
  `dependabot-auto-merge.yaml` and `update-auto-merge-prs.yaml`.
- **Both run on `pull_request_target` and never check out PR code**, because
  that run holds a write token. The branch updater also runs on a push to
  `main` and by hand. A public repo needs two Actions policies
  that allow the trigger for these files (`/setup-common` 8d).
- **The Dependabot workflow skips the token job, with a notice, on a run
  Dependabot did not cause.** The broker would refuse it.
- **`id-token: write` goes on the job that exchanges the token**, never at the
  top of the file. The Dependabot workflow evaluates in a separate job without
  it.
- **The exchange is a `curl` step, not a third-party action.** Neither token is
  ever an argument (`curl` reads the header through `-K -`), both are masked,
  and the merger token stays in that step's shell.
- **A refused exchange fails the run.** Never fall back to `GITHUB_TOKEN`. The
  three causes: a repo created before 2026-07-15 has not opted in to GitHub's
  immutable OIDC subject; the run is not `main`'s copy of the file on an
  allowed event; or the App is not installed on the repo. Before opting in,
  read `GET /repos/{owner}/{repo}/actions/oidc/customization/sub`: the `PUT`
  requires `use_default` and also sets the template.
- **Any other workflow that needs more than `GITHUB_TOKEN`** copies the step
  with a policy of its own.

## Checks and CI

**Every check that applies to a pull request can block its merge.** The
reasons, and a picture of the whole, are in the
[Actions guide](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-actions-guide.md).

For every check workflow:

- **One pull request workflow per repo, with one required check.** A new
  check is a step or a job in it, never a workflow of its own.
- **No `paths:`, `paths-ignore:` or `branches:` on `pull_request`.** A
  path-filtered workflow leaves its check Pending forever if required, and
  unable to block if not. A branch filter makes a stacked PR run nothing and
  look green. The one exemption is "Update auto-merge PRs", which is not a
  check.
- **Auto-merge needs at least one required check.** Without one,
  `gh pr merge --auto` merges immediately.
- **Actions are pinned to a full commit SHA**, and the workflow has
  `permissions: contents: read`.

### One workflow, one gate

GitHub counts a job skipped by an `if:` as passed, so the workflow always
starts and its jobs decide whether to run.

**Where every check fits in one `Checks` job, that job is the required check**
and nothing below is needed. With a second job, add all three parts.

**1. Detection**, in `Checks`, straight after a checkout with `fetch-depth: 2`
or more:

```yaml
  checks:
    name: Checks
    outputs:
      go: ${{ steps.changed.outputs.go }}
    steps:
      # The checkout.
      - name: What changed
        id: changed
        env:
          EVENT: ${{ github.event_name }}
        run: |
          # changed <job id> <git pathspec>...
          # Only a clean "no difference" answers false. Any other event, a
          # commit that is not a merge, or a git error answers true.
          changed() {
            job=$1; shift
            answer=true
            if [ "$EVENT" = pull_request ] &&
               git rev-parse -q --verify 'HEAD^2' >/dev/null &&
               git diff --quiet --no-renames 'HEAD^1' HEAD -- "$@" .github/workflows; then
              answer=false
            fi
            echo "$job=$answer" | tee -a "$GITHUB_OUTPUT"
          }
          changed go '*.go' '*go.mod' '*go.sum' .golangci.yml
```

List every file the job's result depends on, test fixtures and tool config
included. `*` crosses directories. A change to a workflow runs everything.
For a job that reads nearly everything, list what it does not read:
`changed e2e . ':(exclude)docs' ':(exclude)*.md'`.

**2. Each further job** has the same id as its output:

```yaml
  go:
    name: Go
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.go != 'false' }}
```

**3. The gate**, which is the one required check:

```yaml
  gate:
    name: Gate
    needs: [checks, go]
    if: always()
    runs-on: ${{ vars.RUNNER || 'ubuntu-latest' }}
    timeout-minutes: 5
    steps:
      - name: Every job passed, or was not needed
        env:
          NEEDS: ${{ toJSON(needs) }}
        run: |
          wrong=$(jq -rn 'env.NEEDS | fromjson | .checks.outputs as $changed
            | to_entries[]
            | (if $changed[.key] == "false" then "skipped" else "success" end) as $want
            | select(.value.result != $want)
            | "\(.key): \(.value.result), expected \($want)"')
          if [ -n "$wrong" ]; then
            echo "$wrong"
            exit 1
          fi
```

- **Add every new job to the gate's `needs`.** One that is missing cannot
  block a merge.
- **Keep `always()`.** A gate skipped by a cancelled run counts as passed.
- **A job that needs an Actions secret cannot pass on a run Dependabot
  starts**, and behind the gate it would stop auto-merge. Have detection answer
  `false` when `github.actor` is `dependabot[bot]`, and leave a scheduled run to
  cover what that skips. An identity token is not withheld, so a job that needs
  only that still runs. Read the job's past Dependabot runs before skipping it.
  Any other second reason to skip works the same way.
- **Swap the ruleset to the gate's name just before the merge.** The pull
  request that adds the gate no longer reports the old names, so it is blocked
  until then. The owner makes the change, from
  [a command you hand over](#handing-the-owner-a-settings-change). No swap
  is needed if the ruleset requires one name only and the gate takes it. The
  ruleset must also require up-to-date branches: where it required no check
  before, turn both on together.
- **Keep `Checks` quick, because every other job waits for it.** A slow check
  that always runs can be a job with no `needs` and no output, beside `Checks`.
  The gate then expects it to pass.
- **Pin every tool behind the gate**, to the version its pre-commit hook uses
  where it has one. An action that installs the newest release can fail every
  pull request on code nobody changed.
- Where cspell runs, the snippets need `# cspell:ignore fromjson pathspec`.

**A repo with a workflow file per service** can keep the files. Each one's
`pull_request` trigger becomes `workflow_call`, and the one workflow calls it
from a job with the `needs` and `if` above. In the called file, remove the
`concurrency` block, or it cancels its caller. Grant its permissions on the
calling job. Its checks are renamed `<calling job> / <job>`, so any the ruleset
required are part of the swap above. Where one file's jobs
depend on different paths, give it a string input for each and start the job
with `if: inputs.<name> != 'false'`, so a scheduled run, which sets none, runs
them all.

**A called file sees its caller's event.** A deploy job in it that tests
`github.event_name == 'workflow_dispatch'` also runs when someone starts the one
workflow by hand. Test a boolean input that the caller passes instead, or call
no file that deploys.

What went wrong when repos moved, and the fixes, are in the
[guide](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-actions-guide.md#moving-a-repo-to-the-gate).

**A Terraform repo's plans** are called from the same workflow. Keep the applies
in the called file, on push to `main`, so a plan and an apply share one
definition. If that push lists the file's own path, merging a change to it
applies: read the plans first. Plan on exactly the paths the applies use, not on
every workflow change. A plan that takes the state lock fails when another pull
request is planning, so two action updates would block each other.

Existing repos move when their CI is next worked on. A gate with another name
keeps it. A check left advisory on purpose has a comment on its trigger saying
why.

### Job shape and when checks run

- **Fold checks of under about a minute into one job**, a named step each.
  GitHub bills every job as a whole minute. A check gets its own job when it
  does a minute or more of real work, needs a different runner or container, or
  must run in parallel. A chain of short jobs joined by `needs:` becomes one job.
- **Every step after the first check has `if: ${{ !cancelled() }}`**, so one run
  shows every failure.
- **Every job sets `timeout-minutes`**: about twice its usual time, at least 5,
  and at most 45 if it can run on our own runners. GitHub's default is six
  hours.
- **Every check workflow cancels superseded PR runs.** Do not fall back to
  `github.ref`: that lets one run on `main` cancel another. The one exception is
  a workflow whose plan takes a Terraform state lock, which a cancelled run can
  leave behind: it sets `cancel-in-progress: false` and says why.

  ```yaml
  concurrency:
    group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
    cancel-in-progress: ${{ github.event_name == 'pull_request' }}
  ```

- **Check workflows run on `pull_request` and `workflow_dispatch`, not on push
  to `main`.** This relies on the ruleset requiring up-to-date branches. A
  repo that relaxes that restores `push: branches: [main]` in the same change.

What still runs on `main`: anything that acts on it (deploys, applies,
publishing, "Update auto-merge PRs"), scheduled scans, and a cache-seeding run.
A cache-seeding run takes the same paths as the job's detection step, skips
every job that does not save the cache, and in a repo with a gate has a file
of its own. Declare it as a deviation.

The estate sweep checks these rules. `github-repo.json` cannot, because a
per-file pattern cannot tell a check from a deploy.

### Which runner a job uses

The first row that matches wins.

| The job | `runs-on` |
| --- | --- |
| Is in a public repo | GitHub-hosted. Never set `RUNNER` there |
| Needs a Docker daemon or `sudo`, with no native route | `ubuntu-latest` |
| Builds for iOS or macOS, in a private repo | `[self-hosted, macOS]` |
| Holds a write permission (`id-token` included), signs in to a cloud, or mints an App token | `ubuntu-slim` if it is only shell, `curl`, `jq` and `gh`; otherwise `ubuntu-latest` |
| Is limited by CPU and too slow on 2 vCPU | `${{ vars.RUNNER_LARGE \|\| vars.RUNNER \|\| 'ubuntu-latest' }}` |
| Is anything else in a private repo | `${{ vars.RUNNER \|\| 'ubuntu-latest' }}` |

- **Write no other self-hosted label.** Clearing the variable is the way back
  to hosted.
- **A job that departs from the table says why** in a one-line comment on
  `runs-on`. A short shell job may take `ubuntu-slim` this way in a repo whose
  `RUNNER` is `cloudrun-2`, which is slower to start.
- What each runner costs, and its limits, are in the
  [guide](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-actions-guide.md#what-each-runner-is).

#### Tools wrapped in Docker

Where Docker only wraps a tool, install the tool natively at a pinned version.
Keep its flags and exclusions, keep the version in step with
`.pre-commit-config.yaml`, and [prove it can still fail](#proving-a-check-can-fail).

#### The speed test

A job stays on our runners only if it passes this. Otherwise fix the cause or
use `ubuntu-latest`. Compare median times of at least 10 successful runs on
each, start-up included, with caches restored on both sides, leaving out the
branch that made the move.

| Job | Allowed |
| --- | --- |
| Blocks a PR | up to 1.5× hosted, or hosted + 60 s, whichever is larger |
| Does not block a PR | up to 2× hosted |

#### The cost test

While cloud credits pay for it, the credit budget for CI must hold. Once it is
paid in cash, a `cloudrun-2` job must take under about 1.9× its billed hosted
minutes, start-up included. A repo well inside its included minutes need not
move.

### Skipping work on text-only pull requests

**A slow required job does nothing on a pull request that only changes text.**
Detection already covers a job with its own file list. This is for a slow step
in a one-job repo, or a job that depends on nearly everything. gitleaks,
markdownlint, cspell, actionlint and zizmor always run.

```yaml
      - name: Classify the changed files
        id: classify
        env:
          EVENT: ${{ github.event_name }}
        # Text: any *.md file, and anything under docs/ or adrs/. Everything
        # else is code. Anything uncertain leaves text_only false.
        run: |
          text_only=false
          if [ "$EVENT" = pull_request ] && git rev-parse -q --verify 'HEAD^2' >/dev/null; then
            files=$(git diff --name-only --no-renames 'HEAD^1' HEAD) || files=
            # No -q: grep reads all its input, so printf never hits a broken
            # pipe, which pipefail would turn into a wrong answer.
            code=$(printf '%s\n' "$files" | grep -vE '^(docs|adrs)/|\.md$' || true)
            if [ -n "$files" ] && [ -z "$code" ]; then
              text_only=true
            fi
          fi
          echo "text_only=$text_only" | tee -a "$GITHUB_OUTPUT"
```

- **The list says what text is**, and everything else is code. A repo adjusts
  the list, and says in a comment what the skip gives up.
- **The output is always named `text_only`**: the estate sweep looks for it.
- With a gate, the step goes in `Checks`, `text_only` becomes an output of that
  job, the slow job's `if:` tests it, and `$want` expects the skip.

In a one-job repo, the slow step takes the `if:`:

```yaml
      # Skipped on a text-only PR: a base image that has gone missing is not
      # noticed until the next code change.
      - name: Build the image
        if: ${{ !cancelled() && steps.classify.outputs.text_only != 'true' }}
        run: docker build .
```

### Proving a check can fail

A scanner that is set up wrongly looks the same as a clean repo. For each new
or moved check, plant a violation and see the job fail for that reason:

Read a moved check first, because it may never have been able to fail. Read its
last result too: a check that was advisory may already fail on `main`. The
[guide](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/github-actions-guide.md#checks-that-look-like-they-work)
lists the tools that pass by default, and what to plant for each.

1. Plant it on a **throwaway branch** cut from the PR branch, in a draft PR
   marked do-not-merge. Never on the PR branch: gitleaks reads every commit, so
   a revert does not clear it. Base the draft PR on the PR branch, not `main`:
   its diff then holds no workflow change, so the jobs that should skip do.
2. Record which step failed, and why, in the real PR's description. Close the
   throwaway PR.
3. Leave the throwaway branch, named `claude/...`, and do not list it for the
   owner: a weekly job deletes it 7 days after its PR closes.
4. If the repo deploys pull requests to staging, the throwaway one did too:
   re-run the real PR's CI to put staging back.

The commit hook refuses a violation that its own checks catch. Do not bypass it:
plant what only CI catches, and name in the description the checks left
unproven.

### Post-merge failure visibility

A run on `main` has no open pull request to show its failure. Failures on
`main` and `master` in every repo reach the Discord channel
`#github-main-failures`, which names the workflow but not the job.

**A repo that deploys or applies on merge also announces its own failures.**
Trigger on `workflow_run`, filter on `failure`, `cancelled` and `timed_out`,
and name the failing job. How the channel works, and the ways such a notifier
fails silently, are in
[`ci-failure-alerts.md`](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/ci-failure-alerts.md).

## Terraform versions

For every repo with a `.tf` file. The values are in the spec's `terraform`
block.

| Value | Where it lives | What it says |
| --- | --- | --- |
| **floor** | each repo's `required_version` | the oldest Terraform the configuration can run on |
| **pin** | the spec's `terraform.pin` | the one version CI and the sandbox run |
| **new-repo floor** | the spec's `terraform.floor` | what `/setup-terraform` declares when nothing older is known to be needed |

- **`required_version` is a bare `>=` on the floor.** No `~>` and no `<`.
  Provider constraints may carry ranges.
- **The pin is at or above every floor.**
- **The sandbox, CI and the pin are the same version.** A move changes them
  together, because state written by a newer Terraform cannot be read by an
  older one. `TF_VER` in `cloud/bootstrap.sh` and each workflow's
  `terraform_version` are copies of the spec's pin.
- **Raise a floor only when the configuration needs a newer feature**, never to
  track the pin.
- **The pin is on the current minor line.** When a new one opens, wait for its
  first patches, about two to three weeks, then take its newest patch from
  `releases.hashicorp.com`.
- **To check versions, read the workflow files, not the state.** A no-op apply
  leaves the old version in the state. List repos rather than using code
  search, which misses some.

## Verification: settings are not behaviour

A repo can look configured and not be. After changing one:

- **Settings:** run `paul-context/tools/repo-audit.sh`, which compares the
  estate with the spec.
- **File contents:** the audit also checks the properties the `automerge` tier
  declares and the spec's `prohibited` list. Copies being identical does not
  show that they are right.
- **Behaviour:** watch the first PR go through. Check that the merge commit
  exists (`git log --merges --since=<fix date>`), the Dependabot PR merged
  itself, and the deploy ran. This is the check that counts.

## Tiers

A repo's tier follows from **what happens if one of its dependencies is
compromised**, not from how active or public it is. Each tier extends the last:

| Tier | Applies to | Adds |
| --- | --- | --- |
| `baseline` | every repo | the merge-methods settings, the standard ruleset without status checks, dependency graph, alerts, security updates |
| `protected` | deployed or reachable | required status checks, where CI exists |
| `automerge` | protected, and CI proves something | auto-merge, a required check, the Dependabot auto-merge and branch-update workflows |

Which repo is in which tier is private, in `paul-context`. Tiers 0 and 2 there
are `baseline` and `automerge` here.

## Applying this standard

- **New repo:** run `/setup-repo` and `/setup-common`. If the result differs
  from this document, fix the skill, not the repo.
- **The first session to work in a new repo checks it has the `baseline`
  settings**, because a repo made by hand has none of them. If one is missing,
  ask the owner to run `/setup-repo` before other work:

  ```sh
  R=repos/<owner>/<repo>
  gh api "$R" --jq '{delete_branch_on_merge, allow_merge_commit, allow_squash_merge, allow_rebase_merge}'
  gh api "$R/rulesets" --jq '.[] | [.name, .enforcement] | @tsv'   # empty: no ruleset
  ```

- **Existing repos:** a scripted sweep, then an audit.
- **Changing this standard:** one PR for this file and the spec, then a sweep to
  apply it and an audit to confirm.
