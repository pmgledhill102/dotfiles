# GitHub estate standards

The normative standard for every repository under `pmgledhill102`. This
document says what a repo's GitHub-side configuration should be and why;
it deliberately does not say what any repo's configuration currently is.
Audits, per-repo tier assignments and the archive list are private and live
in `paul-context` (`registry/`, `tools/repo-audit.sh`) — the split is:
**standard public, evidence private**, one instance of the rule in
[ADR-0022](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0022-public-artefact-content.md) for what each public
artefact may say.

**Where to read this.** A local copy is delivered to
`$HOME/.claude/standards/github-standards.md` on every surface — by chezmoi on
a workstation, by `cloud/bootstrap.sh` in a sandbox. Prefer it to the URL:
fetching at read time fails exactly when the standard is needed, and a failed
fetch cannot be told apart from a standard that says nothing. The machine-
readable half is `github-repo.json` beside it.

Status: accepted 2026-08-29. The one required check per repo was decided on
2026-12-23: see [Checks and CI](#checks-and-ci).

How this document relates to the rest of the estate:

- **The values live in [`home/standards/github-repo.json`](../home/standards/github-repo.json).**
  This document is the rationale; the spec is what `/setup-repo` applies
  and the estate audit diffs against, in the GitHub API's own field names.
  A value stated here and not there is not standard — change both in the
  same PR.
- **Skills in this repo apply it.** `/setup-repo` sets the remote half,
  `/setup-common` the in-repo half. Where a skill's instructions and this
  document disagree, this document wins and the skill has a bug.
- **Verification lives in `paul-context`.** `tools/repo-audit.sh` reads the
  live estate and compares it against this standard. Settings are not
  behaviour (see [Verification](#verification-settings-are-not-behaviour)),
  so the audit is a standing capability, not scaffolding.
- **A repo may deviate, but only explicitly**, per
  [ADR-0015](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0015-tiered-adrs.md):
  a repo-tier ADR naming what it deviates from and why. Silent divergence is
  the failure this document exists to prevent.

## Account context

The estate is a **personal GitHub Pro account**, not an organisation. Both
halves of that matter.

**Pro is load-bearing.** Rulesets and branch protection on **private**
repositories require a paid plan; on Free they are limited to public repos.
Most of this estate is private, so nearly every rule below works *because*
of the Pro subscription. If the plan ever lapses, enforcement silently
stops on private repos — the rules remain visible in settings but stop
applying, which is exactly the "looks configured, isn't" failure mode this
document is written against.

**Personal means per-repo, always.** Organisation-level rulesets, org
security defaults, and org-wide required workflows are unavailable. Every
standard here is applied N times by script and verified by audit, never
defined once and inherited. Two consequences:

- The apply mechanism is a scripted `gh` sweep plus re-runs of the setup
  skills — decided in `paul-context`
  `decisions/2026-08-18-repo-standards-mechanism.md` (not Terraform, not a
  `.github` defaults repo).
- Verification is first-class, because nothing converges automatically.

If the estate ever moves into an organisation, revisit this whole document:
org rulesets change the arithmetic completely.

**Two account-level settings are load-bearing for post-merge failure
alerts, and no repo declares either.** GitHub's Actions notification
setting must stay on *"Only notify for failed workflows"*, and the Gmail
filter that labels those notifications `auto/github/ci-failure` must stay
in place. If either changes, the Discord relay described under
[Post-merge failure visibility](#post-merge-failure-visibility) goes silent
with nothing to notice — it is the only part of that pipeline that lives
in no repository.

## Merge methods

The standard repository signature:

| Setting | Value |
| --- | --- |
| Allow merge commits | **on** |
| Allow squash merging | **off** |
| Allow rebase merging | **off** |
| Automatically delete head branches | on |
| Allow auto-merge | on where CI gates exist (the `automerge` tier) |

Merge-commit is the only enabled method; squash and rebase are both
disabled at the repository, not merely discouraged. The composed agent policy
(`context/fragments/core.md`, Git Workflow) carries the rule in one line; the
reasoning is here.

**Why disabled, and not just a stated preference.** GitHub has no
default-merge-method field. The only levers are the three booleans above, so
a preference that leaves all three on is enforced by nothing: every merge is
a button click that lands on whatever was clicked last.

**Squash has two costs, paid every time.**

- **It replaces a branch's commits with a new SHA.** Anything built on that
  branch still carries the originals, so it re-applies work `main` already
  has and produces conflicts that are resolved against a change that already
  landed. Rebase-merge has the same defect for the same reason.
- **It drops commit-message trailers.** A `Closes #N` in a commit message
  silently fails to close its issue. That is the audit trail quietly ceasing
  to work, and it is the worse of the two because nothing announces it; a
  stacked branch at least fails loudly.

**Squash's benefit is usually nothing here.** It exists to collapse WIP
noise, and agentic pull requests arrive as one or two already-written
commits. Where a branch genuinely carries WIP or fixup commits, tidy it with
`git rebase -i` before merging — that keeps the cleanup where its author can
see it, rather than making every repo permanently able to lose trailers for
an occasional convenience.

**The known trade-off.** With merge commits, `git bisect` can descend into a
commit that never passed CI on its own. Use `git bisect --first-parent`, and
`git log --first-parent` for the PR-level view.

Two operational facts, both learned the hard way on 2026-08-29
(agentic-coding-config#348 carries the evidence):

- **The merge dropdown is sticky per user per repository.** GitHub
  pre-selects whatever method was last used on that repo, not the "best"
  enabled one. Re-enabling merge commits on a repo that has been
  squash-only does not change what the button does next time; the first
  merge after a settings fix must change the dropdown by hand, once.
- **Never require linear history** (a ruleset/protection rule, not a
  repo setting). It forbids merge commits on the branch regardless of the
  repo-level toggles, and the failure appears at merge time on an approved,
  green PR — far from the setting that caused it. A repo can carry
  `allow_merge_commit: true` and still be unable to merge; only the branch
  rules reveal it.

Commit-message format, for the one method that is enabled:

- Merge commits: title `PR_TITLE`, body `PR_BODY` (API-only; `gh repo edit`
  has no flag for this pair)

No squash message format is set, and setting one is not an omission to
correct: `gh` gates `--squash-merge-commit-message` on `--enable-squash-merge`
being present in the same invocation, so specifying the format re-enables the
button the standard just turned off.

### Keeping armed PRs current

Decided 2026-10-14 under agentic-coding-config#568, after the #588 trial.
The ruleset keeps `strict_required_status_checks_policy: true`, so CI always
runs against what will actually land, and the cost that rule imposes is
paid by a workflow rather than by a person: on an `automerge`-tier repo,
`.github/workflows/update-auto-merge-prs.yaml` merges the default branch
into every open PR that has auto-merge armed and is behind it. Parallel PRs
then land one after another with nobody clicking **Update branch**.

- **Arming auto-merge is the approval.** The ruleset requires no approving
  review, so an armed PR merges as soon as its checks pass. An agent arms
  its own pull request at title and description depth, where CI is the gate;
  at diff depth, or in a repo whose `AGENTS.md` says `Merge: owner only`, the
  owner arms or merges it
  ([ADR-0025](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0025-review-depth-sets-the-workflow.md) section 4).
  Dependabot's patch and minor bumps are armed by their own workflow under
  the gates in [Dependabot](#dependabot).
- **It pushes with a merger App token, never `GITHUB_TOKEN`.** A push made
  with `GITHUB_TOKEN` starts no `pull_request` workflow, so the required
  checks would never run on the updated head and the PR would wait forever.
  The token comes from the broker ([The merger token](#the-merger-token)),
  and a refused exchange fails the run rather than falling back.
- **It merges, never rebases**: `PUT /pulls/{n}/update-branch` with
  `expected_head_sha`, so a push between the comparison and the update fails
  the update rather than being merged over. It touches only armed PRs whose
  head is in the same repository, and its runs are serialised rather than
  cancelled.
- **It survives a stale PR head record.** GitHub's record of a PR's head can
  lag its branch, even after this workflow's own update, and the update is
  then refused with 422 `expected head sha didn't match current head ref`.
  On that message alone it re-reads the branch and retries once from the
  branch's real head; if the branch really is at the recorded head it warns
  and skips. Without this, one stale record fails every run until the PR is
  closed by hand (agentic-coding-config#719).
- **It cannot resolve a conflict.** A conflicted PR fails its update and
  turns the run red, which is the signal to fix it by hand. A conflict is
  also a 422 (`merge conflict between base and head`), so the retry above
  matches the head-mismatch message, never the status. GitHub computes
  no merge ref for a conflicted PR, so arming one starts no run either; the
  next push to the default branch still reports it.
- **The CI cost is unchanged, only the clicking goes.** A PR with *k*
  merges ahead of it is updated and re-tested *k* times, the same as
  clicking the button *k* times. Relaxing strict checks would remove that
  cost and the guarantee with it; a merge queue would batch it, and is not
  available to a personal account.

The workflow's load-bearing properties are declared in the spec, under the
`automerge` tier's `files` block, and the sweep checks every repo in the tier
against them. `/setup-common` installs it.

## Branch rules: rulesets, not classic protection

**Rulesets are the standard. Classic branch protection is legacy** —
migrate on touch, don't build anything new on it.

Why rulesets, concretely:

- **One addressable object.** A ruleset is created and updated as a single
  JSON document; classic protection can only be changed by `PUT`ing the
  entire protection object, whose request shape differs from the `GET`
  response shape, so scripting it across the estate risks silently dropping
  rules. For a per-repo estate applied by sweep, this difference is
  decisive.
- **One place to look.** Classic rules and rulesets can both apply to the
  same branch, most-restrictive-wins — which means a blocking rule can hide
  in either layer. Standardising on one collapses the search space
  (the 2026-08-29 linear-history hunt was this exact cost).
- **Bypass is an actor list with an audit log**, not an all-or-nothing
  admin checkbox.
- **Dry-run exists**: a ruleset can be created in *evaluate* mode to see
  what it would have blocked before enforcing it.

GitHub ships a one-click migration
([changelog, 2026-08-11](https://github.blog/changelog/2026-08-11-automatically-migrate-branch-protection-rules-to-repository-rulesets/)):
repo Settings → Branches → the classic rule → **Convert to ruleset**.

### The standard ruleset (default branch)

One ruleset per repo, targeting the default branch:

| Rule | Setting |
| --- | --- |
| Require a pull request before merging | on; required approvals **0** |
| Require status checks to pass | on; contexts are per-repo (see Checks) |
| Block force pushes | on |
| Restrict deletions | on |
| Require linear history | **off — prohibited**, see Merge methods |
| Bypass list | empty by default; add the narrowest actor only when something breaks without it |

Required approvals is 0 because this is a single-human estate: requiring an
approval the same human must give adds a click, not a control. The PR
itself (and its CI) is the control. Revisit per-repo if a repo ever gains a
second maintainer.

### Migration order and its hazards

Do not sweep-convert the estate blind. Three known hazards sit exactly
where this estate lives (Dependabot auto-merge on rulesets), and a fourth
strikes with no migration at all:

1. Reports of **auto-merge never firing after a ruleset migration**
   ([community discussion](https://github.com/orgs/community/discussions/162623))
   — enabled, checks green, merge doesn't happen.
2. A **2026-03 behaviour change**: enabling auto-merge now fails (HTTP 422)
   until all PR requirements are already met
   ([community discussion](https://github.com/orgs/community/discussions/190610))
   — and the Dependabot workflow enables auto-merge at PR-open time, before
   checks finish.
3. **A single required status check can be dropped entirely by the
   conversion.** Observed on four of seven repos in this estate: all four
   had exactly one required context (`gate`) and came out with none, while
   every repo with a multi-context list kept it. The pull-request, deletion
   and force-push rules survive, so the repo looks protected in the UI and
   in a casual API read — and with zero required checks a Dependabot PR
   merges *more* smoothly, so the end-to-end test below reads green
   precisely when the control is gone.
4. **A required context also goes stale when the job that reports it
   leaves the repository.** Moving a job to another repo (a repo split
   especially), deleting the workflow that defines it, or putting it behind
   a `paths:` filter all have the same effect as renaming it: the name stays
   required, nothing ever reports it, and every PR blocks with no failing
   check to point at. Whenever CI jobs move or are removed, re-derive the
   required contexts from a completed run and assert the list — in the
   *source* repo of a move as well as the destination.

So the protocol is: **convert one repo that runs the full Dependabot
auto-merge apparatus, let one real Dependabot PR through end-to-end
(approve → auto-merge arms → checks pass → merge commit lands), and only
then convert the rest.** If hazard 2 bites, the workflow needs a
wait-for-checks step before `gh pr merge --auto`; fix that in the reference
repo first so the sweep propagates the working shape.

That test does not exercise hazard 3, so after converting each repo, and
before moving to the next, assert that the required contexts survived:

```sh
ID=$(gh api "repos/pmgledhill102/$REPO/rulesets" --jq '.[0].id')
gh api "repos/pmgledhill102/$REPO/rulesets/$ID" \
  --jq '[.rules[]|select(.type=="required_status_checks")
         |.parameters.required_status_checks[].context]'
# Must list the same contexts the classic rule required. An empty list
# means the conversion dropped them.
```

## Pull request templates

Every active repo carries `.github/pull_request_template.md`. The template
is a layout for describing the change, not a form to satisfy:

- Sections: summary, type of change, checklist of the repo's own quality
  gates, anything the repo specifically needs (e.g. a Terraform repo asks
  for the plan output).
- Keep the checklist honest: list only gates that exist and can be run.
  A checklist item nobody can execute trains readers to tick boxes.
- N/A answers are answers — "no Terraform in this change, so there is no
  plan" beats a deleted section, because it shows the question was asked.

## Dependabot

The full standard — including why each piece exists and the per-repo tier
assignments — is `paul-context/registry/dependabot-standard.md` (private,
because the tier list names private repos). The normative summary:

**The system has two halves, and each is invisible from the other.** Repo
*settings* (dependency graph, alerts, security updates) are what raise an
alarm when an advisory lands; repo *files* (`dependabot.yml`, the
auto-merge workflow) are how routine bumps arrive. Weekly bump PRs prove
only the file half. A repo shipped bump PRs for months, on schedule,
correctly labelled, while alerts — the half that reports a compromised
dependency — were off.

Settings half (every active repo, and cheap enough for dormant ones):

- Dependency graph **on** (private repos: must be enabled explicitly;
  nothing else works without it)
- Dependabot alerts **on**; security updates **on**; grouped security
  updates **on**

File half (repos with CI worth trusting):

- `dependabot.yml`: weekly schedule; patch+minor grouped per ecosystem;
  majors arrive alone (they are the ones worth reading); **cooldown on
  every ecosystem entry** — auto-merge without a cooldown ships a
  compromised release the moment CI goes green. Caveat: the per-severity
  cooldown keys are accepted by some ecosystems only, and a rejected key
  invalidates the **entire file**, silently stopping every update stream in
  the repo — add keys to a new ecosystem only after checking they are
  accepted.
- Auto-merge workflow: approves and auto-merges **patch/minor only**;
  majors always wait for a human. Both the approval and the merge use a
  merger App token, not `GITHUB_TOKEN` (Actions may not approve PRs, and a
  `GITHUB_TOKEN` merge does not trigger the workflows that run on push to
  the default branch — deploy pipelines silently stop firing). The token
  comes from the broker, so no secret is stored in either store
  ([The merger token](#the-merger-token)). The workflow fails loudly when
  the broker refuses rather than falling back.
- Merge flag: `--merge`, per the merge-methods standard.

### The merger token

Decided in [ADR-0029](https://github.com/pmgledhill102/dotfiles/blob/main/agent/adrs/0029-github-apps-replace-pats.md),
which replaced the shared `AUTOMERGE_PAT`. Both auto-merge workflows take a
token from the owner's **merger** GitHub App, minted per run by the owner's
token broker (self-hosted octo-sts), in exchange for the job's own OIDC
token. No secret is stored, in either store, and nothing expires or rotates.

- **Permissions: Contents, Pull requests and Workflows, all read/write, and
  the forced Metadata read. Nothing else.** This is the floor, not an
  over-grant: the approval needs the pull-requests half, and the merge itself
  writes commits to the base branch — GitHub has no narrower "may merge but
  not push" permission, so Contents write cannot be trimmed away. Workflows
  write is needed because the branch-update workflow pushes a merge commit
  into the PR head, and GitHub refuses any push that touches
  `.github/workflows/` from a token without it, which covers every
  Dependabot `github-actions` bump.
- **The Dependabot policy checks the actor, the workflow the author.** Any
  push re-runs the workflow, including the branch-update workflow's merge of
  main, and the broker refuses a run Dependabot did not cause. Approval and
  auto-merge were set on Dependabot's own run, so such a run skips the token
  job with a notice rather than failing on a refused exchange.
- **The trust policies are owner-wide and pinned to the workflow, not the
  repo.** `automerge` accepts only main's copy of
  `.github/workflows/dependabot-auto-merge.yaml`, on `pull_request_target`,
  with Dependabot as the actor; `update-auto-merge-prs` accepts only main's
  copy of `.github/workflows/update-auto-merge-prs.yaml`, on a push to main,
  a dispatch or `pull_request_target`. Each scopes the token to the calling
  repository, so a run can approve, merge or push only in its own repo, and a
  repo joining the tier adds no policy. The file names are load-bearing.
- **Both workflows run on `pull_request_target`, and never check out PR
  code.** On `pull_request` the run's workflow ref is the PR's own merge ref,
  which the policy refuses; on `pull_request_target` it is main's copy. That
  copy holds a write token, so it reads the PR only through the API.
  GitHub blocks that trigger in **public** repositories by default, so a
  public repo in the tier carries two Actions policies allowing it for these
  two files alone, the Dependabot one for `dependabot[bot]` only
  ([GitHub's note](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target#default-policy-for-pull_request_target); `/setup-common` 8d has the settings).
- **The exchange is a short `curl` step, not a third-party action.** The job
  asks GitHub for an OIDC token with the broker's host as its audience, then
  posts it to the broker's `/sts/exchange` with the owner as `scope` and the
  policy's name as `identity`. Neither token is ever an argument: `curl`
  reads its `Authorization` header from stdin through `-K -`, and both are
  masked as soon as they exist. The token lives in that one step's shell, so
  no other step, action included, can read it. **`id-token: write` goes on
  the job that makes the exchange, never at the top of the file**: OIDC is
  granted per job, not per step, so any step in a job holding it could ask
  the broker itself. The Dependabot workflow therefore evaluates in a job
  without it and exchanges in a second job that needs the first. `/setup-common` 8c and 8e carry
  the step; any other workflow that needs more than `GITHUB_TOKEN` copies it
  with its own policy.
- **A refused exchange fails loudly and names three causes**: the repository
  predates GitHub's immutable OIDC subject (repos created before 2026-07-15)
  and has not been opted in, which the owner-wide policies require (read
  `GET /repos/{owner}/{repo}/actions/oidc/customization/sub` first: the
  `PUT` that opts in requires `use_default` and also sets the template); the run
  is not main's copy of the named file on an allowed event; or the App is not
  installed on the repository. Never fall back to `GITHUB_TOKEN`.
- **What bounds a leaked key is the ruleset, not the App.** The standard
  ruleset requires a pull request and passing checks on the default branch,
  with an empty bypass list — so even a stolen merger token cannot land
  anything on a default branch without real CI going green first, and cannot
  push to it directly at all. A repo the App can reach but that lacks the
  ruleset has none of that protection, which is why the App's installation
  and the ruleset rollout are reviewed together.
- **Coverage is readable**, unlike a fine-grained PAT's repository list: an
  App's installation can be listed, so a sweep can prove which repos the App
  reaches instead of discovering a gap at run time.

This posture matches GitHub's own 2026 guidance
([grouping, cooldown, security-fast](https://github.blog/security/supply-chain-security/tame-dependabot-group-your-updates-slow-the-cadence-keep-security-fast/));
the estate's 7-day cooldown is stricter than the platform's 3-day default,
deliberately.

**The combination that must never exist: auto-merge enabled with no
required status checks on the default branch.** Without required checks,
`gh pr merge --auto` merges *immediately* — the "wait for CI" everyone
assumes is supplied by the ruleset, not by the flag.

## Checks and CI

Decided by the owner on 2026-12-23: **every check that applies to a pull
request can block its merge.** A repo has one pull request workflow with one
required check, and the workflow itself decides which jobs a pull request
needs. The pattern is in
[One workflow, one gate](#one-workflow-one-gate).

`/setup-common` writes that workflow with one `Checks` job, which runs
gitleaks, cspell, actionlint and zizmor as steps. Each language skill adds a
step or a job to the same file, never a workflow of its own. GitHub Actions
are pinned to commit SHAs. How jobs are shaped, cancelled and triggered is in
[Job shape and when checks run](#job-shape-and-when-checks-run); which
runner a job uses is in [Which runner a job uses](#which-runner-a-job-uses);
and how an expensive required job skips a text-only PR is in
[Skipping work on text-only pull requests](#skipping-work-on-text-only-pull-requests).

Two rules are estate-wide **now**, because they are safety invariants
rather than conventions:

- **A repo with auto-merge enabled must require at least one status
  check.** Without one, `gh pr merge --auto` merges immediately — see the
  Dependabot section's never-combination. If a repo has no check worth
  requiring, it does not get auto-merge.
- **A required status check's workflow must not be path-filtered at the
  trigger.** GitHub's
  [troubleshooting table](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks)
  states the failure and the fix: a workflow skipped by path filtering,
  branch filtering or a commit message leaves its checks **Pending** and
  blocks merging, whereas a job skipped by a conditional reports
  **Success** — so "avoid requiring workflows that can be skipped", and
  filter at the job or step level when a build needs it. Leaving the
  filtered workflow out of the required checks is not a fix: its checks can
  then fail and the PR still merges. So a check workflow has no `paths:` or
  `paths-ignore:` on `pull_request` at all, required or not. Two
  gotchas for anyone checking this:
  contexts key on the job's `name:` when set, otherwise the job id; and
  `on: [push, pull_request]` is unfiltered and fine, so a checker that
  looks only for a `pull_request:` mapping raises a false positive on it.
- **A CI workflow's `pull_request` trigger must not be branch-filtered.**
  Same family as the rule above, different failure: a path filter makes a
  *required* check pend forever, while `branches: [main]` on
  `pull_request` makes a stacked PR, whose base is another feature
  branch, silently skip *every* check in that workflow. The PR then shows
  all checks passing, which is true of what ran and says nothing about
  what did not. Agent sessions stack PRs often, so the extra Actions
  minutes (a push to a branch that is also another PR's base runs
  twice) are the accepted price. A `branches:` filter on **`push`** is
  fine: it limits post-merge runs and affects no PR. The rule covers CI
  and check workflows only, and `setup-common`'s "Update auto-merge PRs"
  workflow is exempt by design: its `pull_request: branches: [main],
  types: [auto_merge_enabled]` trigger acts only on PRs armed to merge
  into `main`, and it is not a check, so a sweep must not "fix" it. The
  spec in `github-repo.json` does not assert this rule, because a
  per-file pattern cannot tell a check workflow from that exemption;
  detection lives in the estate sweep, and each repo drops the filter in
  its own PR.

### One workflow, one gate

GitHub has no setting for "require this check only when it is relevant". A
required check that never starts blocks the merge, and a check that is not
required never blocks one. The way through is that a job skipped by an `if:`
counts as passed, so the choice of what to run belongs inside one workflow
that always starts:

1. **The workflow runs on every pull request**, with no `paths:` filter.
2. **Its first job works out what changed.** That is `Checks`, which runs on
   every pull request anyway, so detection costs a few seconds rather than a
   billed job.
3. **A job needed only for some files has an `if:` on that answer.**
4. **A last job, `Gate`, always runs and is the one required check.** It
   fails if any job failed, was cancelled, or was skipped when its files had
   changed.

**A repo whose checks all fit in `Checks` stops there.** That job is the gate,
and the steps below are not needed. Add them with the first job beyond it.

**The detection step** goes in `Checks`, straight after the checkout, which
needs a `fetch-depth` of 2 or more (0 is fine):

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

List every file the job's result depends on, not only its source files: test
fixtures, embedded files and the tool's own config count too. In a git
pathspec `*` crosses directories, so `'*.go'` matches at any depth. A change
to a workflow file runs everything.

**Each job that depends on the answer** has the same id as its output:

```yaml
  go:
    name: Go
    needs: checks
    if: ${{ !cancelled() && needs.checks.outputs.go != 'false' }}
```

`!cancelled()` lets the job run when `Checks` failed, so one push shows every
failure. Comparing with `'false'` means a missing answer runs the job.

**The gate** lists every other job in the file under `needs`:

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

- **`always()`, not `!cancelled()`.** A gate skipped by a cancelled run counts
  as passed.
- **It never changes when a job is added**, apart from `needs`. That line is
  the one to remember: a job missing from it cannot block a merge.
- A job with a second reason to skip, such as one that needs a secret a fork
  cannot read, needs that case added to `$want`.
- The gate is a billed job of a few seconds, which is why a repo with only
  `Checks` does not have one.

**Moving a repo with several workflows.** A large repo can keep a file per
service and call it from the one workflow, as CPython does: the file's
`pull_request` trigger becomes `workflow_call`, and the calling job is
`uses: ./.github/workflows/<file>` with the `needs` and `if` above. Three
things change for the called file:

- **Remove its `concurrency` block.** `github.workflow` is the caller's name
  there, so the group is the caller's own, and the two cancel each other.
- **Grant its permissions on the calling job.** A called workflow can lower
  the token's permissions and never raise them.
- **Its checks are renamed** to `<calling job> / <job>`. Change the ruleset
  in the same pull request if it required the old names.

Work that is not a check (deploys, scheduled scans, the auto-merge
workflows) keeps its own file and triggers.

**Existing repos move when their CI is next worked on**, and the ruleset
changes to `Gate` with the move. A repo whose gate has another name keeps it.
A check left advisory on purpose has a comment on its trigger saying why.

### Job shape and when checks run

GitHub bills every hosted job in whole minutes, so a check that takes ten
seconds in a job of its own costs a minute. A template that writes one job
per check bills each repo built from it several times its real CI time, and
every new repo adds another. Five rules, which the `setup-*` templates
follow:

**Fold sub-minute checks into one job, with one named step per check.**
Put the setup that every check needs first, and give every step after the
first check `if: ${{ !cancelled() }}`, combined with that check's own
condition where it has one. The default for a step is
`success()`, which skips everything after the first red step, so without it
a PR with three failures learns of them one push at a time. With it the job
still fails, and every failing check shows in the one run. A failed setup
step (an install, `npm ci`) then fails most of the checks after it too:
read the first red step, not the last. A check earns a job of its own only when it:

- does real work, roughly a minute or more;
- needs a different runner, or a job-level `container:`; or
- must run in parallel with the rest for wall-clock reasons.

A short check that shares setup with a long one rides along in the long
one's job, where it costs seconds rather than a minute.

**Every job sets `timeout-minutes`.** GitHub's default is 360 minutes, so
a job that hangs, on a network call or a test waiting on a server that
never starts, bills six hours before it is cancelled. One such job billed
361 minutes in a week in which no other job billed more than 62. Set about
twice the job's usual time, and at least 5. A job that can run on the
Cloud Run runners keeps it at 45 or less, the limit their runbook sets.

**Cancel superseded PR runs, never `main` runs.** Every check workflow
carries:

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
```

A fixup pushed to a PR then cancels the run it made stale. Outside a PR the
group is the run's own id, so nothing shares it. The common `|| github.ref`
fallback is wrong: it puts every run on `main` in one group, and a
concurrency group cancels a *pending* run whenever a newer one joins, even
with `cancel-in-progress: false`, so one run on `main` can cancel another
and that state is never tested. This block is for check workflows only; a
workflow that acts on `main`, such as a deploy or `setup-common`'s "Update
auto-merge PRs", keeps its own serialised group.

**Require a single gate job**, as
[One workflow, one gate](#one-workflow-one-gate) sets out. The jobs behind
it can be merged, split or renamed without a ruleset change, which is the
rename trap [`/setup-repo`](../skills/setup-repo/SKILL.md) warns about.

**Checks that ran on the PR are not re-run on `main`.** Decided by the owner
on 2026-12-01, and it holds only under a precondition: **the ruleset
requires branches to be up to date before merging**
(`strict_required_status_checks_policy: true`, which the spec's
`protected` ruleset sets). Merge commits are already the only method
allowed. Together they mean a PR merges only when its head contains the tip
of `main`, so the merge commit's tree is the tree the PR's last run tested,
and a second run on `main` tests nothing new. Check workflows therefore have
no `push` trigger. They take `pull_request` and `workflow_dispatch`, so a
full run on `main` is one click when one is wanted. Four exceptions keep
running on `main`:

- **Anything that acts on `main` rather than checking it**: deploys,
  `terraform apply`, publishing, releases, and "Update auto-merge PRs".
- **Scheduled runs**, such as the weekly gitleaks history scan. They test
  what a PR run cannot: the same tree against a newer rule set or advisory
  database.
- **A repo whose ruleset is not strict.** There a PR can merge with a run
  that predates the latest `main`, and the run on `main` is the only test
  of the merged tree.
- **Cache seeding.** A workflow whose PR runs restore a cache keyed on the
  tree (setup-go, golangci-lint-action) may also run on `push` to `main`,
  with `paths` that match its detection step and every job
  that does not save that cache guarded by
  `if: github.event_name == 'pull_request'`. Where the check workflow has a
  gate, put this run in a file of its own instead. A PR can restore its base
  branch's caches but never another PR's, so without a run on `main` every
  PR's first run is cold. The run is there for the cache, not to re-test
  the tree. A path in the detection step alone leaves its PRs cold again,
  silently. Declare the workflow as a deviation so the estate sweep reads
  it as decided.

**A repo that relaxes "require branches to be up to date" restores the
`push: branches: [main]` trigger to its check workflows in the same
change.** Otherwise it merges trees that nothing has tested. One
consequence for
[post-merge failure visibility](#post-merge-failure-visibility): with check
workflows off `main`, the failure relay sees only runs that act on `main`
and scheduled runs, which are the ones that fail with no PR open to show
it.

The spec in `github-repo.json` asserts none of these rules, for the same
reason as the branch-filter rule: a per-file pattern cannot tell a check
workflow from a deploy. Detection lives in the estate sweep.

### Which runner a job uses

Adopted by the owner on 2026-11-05, with thresholds from timing work
finished on 2026-11-06. Apply the rules in order. The first match wins.

1. **Public repository:** GitHub-hosted. Minutes are free there, and
   self-hosted runners are not used on public repositories. A public repo
   that carries the rule-6 expression below meets this by never setting
   `RUNNER`.
2. **Job needs a Docker daemon or `sudo`, and no native route exists:**
   `ubuntu-latest`.
3. **Job builds for iOS or macOS, in a private repository:**
   `[self-hosted, macOS]`, the virtual machine on the owner's Mac. It is the
   one self-hosted label written out in a workflow, because there is no
   hosted fallback worth paying for by default.
4. **Job holds a write permission, `id-token: write` included, signs in to a
   cloud, or mints an App token:** GitHub-hosted, in every repository (the
   owner's decision of 2026-12-23). A job on our own runners runs third-party
   tools beside its token, and the egress allowlist does not stop a token
   leaving through an allowed host. `ubuntu-slim` fits a job that is only
   shell, `curl`, `jq` and `gh`; otherwise `ubuntu-latest`. It costs 0.2 to
   0.6 cents a run.
5. **Short jobs, in a private repository:** fold them first (the owner's
   decision of 2026-12-21, replacing a 60 s threshold for `ubuntu-slim`). A check under
   about a minute rides in the job beside it, as
   [Job shape and when checks run](#job-shape-and-when-checks-run) says, and
   a `needs:` chain of short jobs becomes one job. What is still short after
   that, gate jobs included, takes rule 6 like any other job. The reason is
   start-up, and one minute as the least a job can bill on every runner but
   `cloudrun-2s`:

   | Runner | Starts in (median) | Per minute | Limits |
   | --- | --- | --- | --- |
   | `ubuntu-latest` | 7 s | $0.006 | none here |
   | `ubuntu-slim` | 3 s | $0.002 | 1 vCPU, 5 GB, no Docker, 15 minutes a job |
   | `cloudrun-2` (a job) | 32 s | $0.00312 | no Docker, no `sudo` |
   | `cloudrun-2s` (a service) | 9 s | about 10% more per job than `cloudrun-2`, less for a job under about 45 s | the same, and 20 jobs at once |

   A chain pays the wait at every link, which is why folding comes first.
   `ubuntu-slim` is both cheaper and quicker than `cloudrun-2` for a job of
   under a minute, so in a repository whose `RUNNER` is `cloudrun-2` it may
   take a short shell job, with a comment on `runs-on` saying why.
6. **Every other job in a private repository:**
   `${{ vars.RUNNER || 'ubuntu-latest' }}`, provided it passes the speed
   test. A job limited by CPU and too slow on 2 vCPU takes
   `${{ vars.RUNNER_LARGE || vars.RUNNER || 'ubuntu-latest' }}`, which falls
   back where no larger runner is set.
7. **Fails the speed test:** fix the cause, or leave it on `ubuntu-latest`.

Every job but rule 3's has a hosted route back: a repository returns to hosted by
clearing one variable. **No other self-hosted label is hard-coded.**
The `setup-*` skills write the rule-6 expression for every job they stamp,
except where rule 2, 3 or 4 or an exception applies, so a new repository is
compliant from the start and stays on hosted until its owner sets `RUNNER`.

#### Tools wrapped in Docker

Where Docker only wraps a tool, install the tool natively at a pinned
version instead. Keep its flags and exclusions unchanged, and keep the
version in step with `.pre-commit-config.yaml`. Before adopting it, prove
the check can still fail on a deliberately bad input in a throwaway commit
(see [Proving a check can fail](#proving-a-check-can-fail)). A scanner that
cannot fail looks the same as a clean one.

#### The speed test

Compare the median duration of successful runs of the same job:

- at least 10 runs on each runner, excluding runs from the branch that made
  the move;
- self-hosted time includes startup, from GitHub creating the job to the
  job starting;
- **warm caches on both sides.** A job's first runs on a new runner kind can
  be far slower while caches build (540 s cold against 354 s warm in one
  case), and a cache key that changes between runner kinds leaves the new
  kind with nothing to restore. Both medians must come from runs whose
  caches restored: a job log without `Cache restored from key:` is a cold
  run.

| Job | Allowed |
| --- | --- |
| Blocks a PR | up to 1.5× hosted, or hosted + 60 s, whichever is larger |
| Does not block a PR | up to 2× hosted |

#### The cost test

A self-hosted job must also be justified on cost, by whichever applies:

- **While cloud credits fund it:** cost is not cash. The test is whether
  the credit budget set aside for CI holds.
- **Once it is paid in cash:** the job must take under about 1.9× its
  billed hosted minutes, including startup. That is the break-even for a
  2 vCPU, 8 GiB Cloud Run job: $0.00312 a minute against $0.006, at list
  prices.

#### Exceptions

A job that departs from these rules carries a one-line comment on
`runs-on` saying why. The estate scan treats that comment as an accepted
exception.

#### What this does not require

This is a default for new repositories and a guide for busy ones. A
repository that stays well inside the plan's included minutes need not be
changed. Per-repository assignments and measurements are evidence, so they
live with the rest of the audit, not here. How to tune a job once it is
routed (caching, toolchains, Docker-free tools, the egress allowlist) is
documented beside the runner platform itself, because it changes when that
platform does.

### Skipping work on text-only pull requests

Decided by the owner on 2026-11-24. **A required job whose result cannot
change on a text-only pull request skips its work from inside the job.**
The rule applies to every repository, but it costs work only where there is
something to skip. A repo whose CI is all cheap, every job well under a
minute, meets it with no change, and adds no machinery for the pattern.
Only a repo with an expensive required job (a build, a test suite,
a matrix, a Docker build) takes one of the two shapes below, and only where
[per-job detection](#one-workflow-one-gate) does not already cover it: a job
that runs only for `*.go` files skips a text-only PR without this.

The obvious way to skip, a `paths:` filter on the trigger, is the one the
rule above forbids for a required check: it leaves the check **Pending**
forever on a PR that does not match. So the skip lives inside the workflow,
where a skipped job or step reports **Success**.

**Always runs, text-only or not:**

- **Gitleaks.** A secret lands in Markdown as easily as in code.
- **Markdown lint and cspell.** They are the whole point of a docs PR.
- **Actionlint and zizmor**, as steps of `setup-common`'s `Checks`: each
  takes seconds.

**How the classification works**, the same in both shapes:

1. **Classify from the pull request's merge commit:**
   `git diff --name-only --no-renames 'HEAD^1' HEAD`, with a checkout of at
   least depth 2. `--no-renames` lists a moved file under both paths, so a
   move out of a code directory counts as touching it.
2. **Say what text means for the repository, as an allowlist** written once,
   inside the workflow, next to the classify step. Everything not on it is
   code.
3. **Fall back to running** whenever the answer is uncertain: any event that
   is not `pull_request` (a push, a manual run), a commit that is not a merge
   commit, an empty or unreadable diff, or a file name git had to quote.
4. **Name the output `text_only`**, with the value `true` or `false`, in both
   shapes. The fixed name is what makes the rule checkable: the estate
   comparison line-scans for it, reading the name and the expensive-step
   markers from the `text_only` block of `github-repo.json`.
5. **Say what the skip gives up**, in a comment beside the classify step.
   For a scanner whose generic rules also read Markdown, those rules no
   longer run on a text-only change.

The classify step, with an allowlist of every `*.md` file and anything
under `docs/` or `adrs/`. A name git quotes starts with `"` and so matches
nothing on the list, which counts it as code:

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

**Shape 1: one expensive step or job.** Put the classify step inside the
job, and an `if:` on the expensive step. The job reports success, and no
extra job is billed:

```yaml
      # Skipped on a text-only PR: the image is not rebuilt, so a base image
      # that has gone missing is not noticed until the next code change.
      - name: Build the image
        if: ${{ !cancelled() && steps.classify.outputs.text_only != 'true' }}
        run: docker build .
```

**Shape 2: several expensive jobs.** Use
[One workflow, one gate](#one-workflow-one-gate), with a job-level `if:` on
each expensive job. Where a job depends on nearly everything, so that listing
its files is impractical, put the classify step in `Checks`, publish
`text_only` as an output, and use `needs.checks.outputs.text_only != 'true'`.
The gate then expects that job to be skipped when `text_only` is `true`: add
the case to `$want`.

Any run that is not for a pull request, a manual or scheduled one,
classifies as code and runs everything, so the saving is on pull requests.

### Proving a check can fail

A folded job that is green says only that nothing it noticed was wrong.
Proving each step can still go red ("failure proof") means planting a
violation per step and watching the job fail for that reason. **The
violations go on a throwaway branch, never on the PR branch:**

1. Cut a separate branch from the PR branch, plant the violations there,
   and open a **draft PR marked do-not-merge** from it. Never push a
   planted violation to the real PR branch, not even as a commit to drop
   or revert afterwards.
2. From the job logs, record which step failed for which planted reason,
   and put that record in the real PR's description. Then close the
   throwaway PR.
3. List the throwaway branches for the owner to delete. The sandbox git
   proxy refuses remote ref deletion, so an agent session cannot delete
   them itself.

The PR branch is off limits because a revert does not undo a push.
Gitleaks scans every commit in the PR, so a fake token pushed there keeps
the `Gitleaks` step red after it is reverted. Only rewriting the branch
clears it, and the sandbox refuses force-pushes, so the PR is stuck until
the owner rewrites it by hand.

### Post-merge failure visibility

**Pre-merge gates are not the whole story.** A workflow that runs on push
to the default branch produces no PR check (the PR already merged, green),
no comment (nothing is open to comment on) and no signal at all beyond the
Actions tab, which nobody opens unless they already suspect something.
One such run, in a private repository, sat red for two days that way, and
was found by accident.

**The estate's backstop is a Discord `#github-main-failures` channel**, fed
by GitHub's failed-workflow notification emails. It is global — every repo,
including ones created later, with nothing to configure per repo — which is
its whole value. Three things about it are worth knowing before leaning on
it:

- **It is a reviewed service, not a mail rule.** GitHub sends its
  failed-workflow notification from `notifications@github.com`; a Gmail
  filter applies the label
  `auto/github/ci-failure`; `automate-inbox` (`internal/handlers/github`,
  Go with tests) parses the subject and posts to a Discord webhook; the
  service and the webhook secret are Terraform in `automate-inbox-infra`.
  Relevance filtering sits in that Go code deliberately rather than in the
  Gmail filter, so the label means "this is a CI failure" and not "one I
  care about today" — which also means changing what is watched is a
  reviewed commit in another repo, not a filter tweak.
- **It covers `main` and `master` only, by design.** A failure on any other
  branch is not forwarded, on the reasoning that it is the author's
  business and already visible in the PR.
- **It rests on two account-level settings that no repo declares** — see
  [Account context](#account-context).

So treat it as a safety net rather than as a repo's own signal, for a
sharper reason than "it is unreviewed": it is `main`/`master`-only,
account-dependent, and owned by a different repository than the one whose
failure it reports.

**A repo that applies infrastructure or deploys on merge should also
announce its own failures.** The relay names the workflow and cannot name
the job, and "Terraform Apply failed" sends someone to a page with
seventeen jobs on it. The pattern, implemented in the private
infrastructure repository (`.github/workflows/notify-failed-run.yaml` plus the `notify-discord`
composite action):

- **Trigger on `workflow_run`, not a `notify` job with `needs:`.**
  `workflow_run` fires on the *workflow's* conclusion, so a job added later
  is covered with no edit — a `needs:` list of sixteen layer jobs is a
  second copy that falls behind.
- **Filter on explicit conclusions** (`failure`, `cancelled`,
  `timed_out`), never `!= 'success'`. A run whose jobs all skipped
  concludes `skipped`, which is routine where jobs are path-filtered, and
  paging on it trains everyone to ignore the channel.
- **Name the failing job**, not just the workflow. This is the one thing
  the relay structurally cannot do.
- **`workflow_run` matches a workflow's `name:`, not its filename.**
  Renaming a watched workflow silently unhooks it, and there is no
  path-based form.

The two are not interchangeable in the other direction either: an in-repo
notifier fires on whatever ref its watched workflow ran on, so a
`workflow_dispatch` against a test branch alerts, where the relay would
correctly have ignored it.

#### Three ways a failure notifier fails silently

All three shipped broken in code written to end silence, which is the
argument for recording them where they will be read before the code is
written rather than after:

- **An alert step gated on `failure()` after a step that captures its own
  exit code never fires.** The capturing step succeeds, so the job is never
  in a failure state.
- **jq object values must be parenthesised.** `{content: "a" + "b"}` parses
  on jq 1.8 and is a syntax error on the older jq GitHub runners carry
  (`syntax error, unexpected '+', expecting '}'`). This shipped reviewed,
  `actionlint`-clean and passing local tests; every call to the action
  failed. It generalises: **local tool versions are not runner tool
  versions**, and `actionlint` does not catch it.
- **A parser that is lazy where it should be greedy discards what it fails
  to match.** The relay splits its subject on the *last* `" - "`, because a
  git ref cannot contain a space but a workflow name can; splitting on the
  first yields a branch that matches no watched branch, and the failure is
  dropped in silence. Guarded by a test there.

And the matching rule for anything that retries: **retry what is transient,
accept what is simply not yours.** Returning an error for a message the
handler has nothing to say about retries it forever; swallowing the failure
of a webhook that is down loses the alert.

## Terraform versions

Applies to every repo whose tree contains a `.tf` file, whatever its tier.
The values are the spec's top-level `terraform` block; this is why they are
shaped the way they are.

> Terraform repos declare `required_version = ">= <floor>"`, where the floor
> is the oldest version whose features the configuration needs. CI and the
> cloud sandbox both run the estate **pin**, which is on the **current minor
> line**. Revisit when a new minor opens: HashiCorp publishes no support
> policy, and in practice the previous line stops receiving patches once the
> next one ships.

**The floor is not the pin.** They are independent values with two
invariants between them, not one value with two derivations:

| Value | Where it lives | What it says |
| --- | --- | --- |
| **floor** | each repo's `required_version` | the oldest Terraform the configuration can run on |
| **pin** | the spec's `terraform.pin` | the one version CI and the sandbox run |
| **new-repo floor** | the spec's `terraform.floor` | what `/setup-terraform` declares when nothing older is known to be needed |

- **`pin >= floor`**, for the spec and for every repo. A repo whose floor is
  above the pin cannot `init` in CI or the sandbox.
- **sandbox == CI == pin.** A sandbox behind CI fails `terraform_validate` in
  every root, so the pre-push hook cannot pass for any push touching a `.tf`
  file; a sandbox ahead of CI can write state CI cannot read.
- **Raising a floor to track the pin is wrong.** It locks out an older local
  binary for no benefit and adds a second value to keep in step. Raise a
  floor only when the configuration starts using a feature that needs it.
- **The constraint is a bare `>=`.** No `~>` and no `<`: an upper bound turns
  every pin move into a sweep of `required_version` edits. Provider
  constraints are a separate axis and may carry ranges.

**Why "current minor line", and why that and not "a supported line".** The
honest intent is *a line still receiving patches*, but that is not
observable. HashiCorp's `.github/SUPPORT.md` makes no version statement, and
`CONTRIBUTING.md` says only that a fix *can* be backported to "one or two
previous minor versions" when someone labels that PR for it — discretionary
per fix, with no window to look up. Observed, patches stop when the next line
opens: 1.15's last was 2026-08-19 and 1.16 opened 2026-08-26; 1.14's last was
2026-04-20 and 1.15 opened 2026-04-29. Nothing announces that a line has gone
quiet, so a rule keyed on it fires only in retrospect, which is the unwatched
condition this section exists to remove. *Is there a newer stable minor?* is
one request against `releases.hashicorp.com`, and it turns the trigger into an
event. Without that check the other two invariants hold indefinitely with the
whole estate frozen on an old line.

**When the trigger fires, wait for the first patches.** A new minor is
adopted once it has had its first patch releases, about two to three weeks
after its `.0`, not on day one: the owner's decision of 2026-10-25
(paul-context#414). Move to that line's newest patch at the time, read off
the index rather than copied from an issue. 1.16 was adopted at 1.16.3, and
1.17 at 1.17.3.

**The pin is declared once.** `cloud/bootstrap.sh` carries `TF_VER` because it
runs before anything can parse JSON, and `tests/github-repo-standard.py`
fails CI when the two differ. A workflow's `terraform_version` is a copy the
sweep compares against the pin. Neither copy is an authority: "CI moves up to
meet the sandbox" would have let a sandbox pin set by accident drag every
repo's CI with it, backwards included.

**Rollout order, because state upgrades are one-way.** Once a newer Terraform
writes state, older versions cannot read it back. So a pin move is one change
to CI and the sandbox together, and a floor rises only where it would
otherwise be violated. The cost of a move is dominated by state-format
migration rather than configuration breakage: five repos jumped nine minor
versions, 1.7.0 to 1.16.3, and every root applied `0 added, 0 changed, 0
destroyed`. That result is evidence for that move only. For 1.16.3 to 1.17.3
the changelog lists no state-format change and nothing that touches the GCS
backend or existing configuration; each repo's own bump PR, planned in CI on
1.17.3, is what verifies that its roots plan clean.

**Read the workflow, not the state.** Terraform rewrites a state object's
`terraform_version` only when it persists state, so a no-op apply leaves the
old label and an intentionally empty root reads its first version forever. A
sweep that reads state reports drift that is not there. And list repos and
read their files: GitHub code search returned one hit across nine Terraform
repos when this was measured, the same eventual-consistency trap as issue
search.

## Verification: settings are not behaviour

The recurring failure across the estate is a system that *looks* configured:
settings that were never applied, applied then contradicted by another
layer, or applied but with their effect quietly blocked. Three instances,
one month:

- a repo bumped dependencies weekly while advisory alerts were off;
- a repo carried `allow_merge_commit: true` while a linear-history rule
  made merge commits impossible;
- repos carried `allow_auto_merge: true` with no required checks, making
  "auto-merge when green" actually "merge now".

So the standard includes its own verification discipline:

- **Declared state**: `paul-context/tools/repo-audit.sh` sweeps the estate
  and diffs it against the spec, `home/standards/github-repo.json`. Run it
  after any sweep, and occasionally between. Until the audit's cut-over to
  reading the spec lands (tracked in `paul-context`), it carries its own
  copy of the expected values — the drift the spec exists to end.
- **Declared file contents**: settings compliance is not evidence that the
  apparatus works. A repo has reached zero settings drift — correct merge
  methods, correct ruleset, the auto-merge secret present — while carrying an
  auto-merge workflow that gated on `github.actor` and authenticated with
  `GITHUB_TOKEN`, which GitHub does not permit to approve a pull request;
  its Dependabot PRs skipped silently. So the spec's `automerge` tier
  declares the properties that workflow must have, and the sweep diffs
  against them. **Blob-SHA comparison does not substitute**: it answers
  *"are these copies the same"*, never *"is any of them right"* — five
  repos sharing one broken workflow read as perfectly consistent. The
  spec's top-level `prohibited` list is the mirror image, and closes the
  gap left by a standard that only ever said what a tier must *have*:
  auto-merge apparatus is a safety control, and a repo below the
  `automerge` tier has none of the gates that make it safe.
- **Observed behaviour**: after remediating a repo, watch the first PR
  through — the merge commit exists (`git log --merges --since=<fix date>`;
  date-bound it, or early history satisfies the check vacuously), the
  Dependabot PR actually merged itself, the deploy workflow actually fired.
  A settings read alone has signed off on broken repos three times; the
  behavioural check is the one that counts.

## Tiers

Not every repo earns the full apparatus, and the axis is **consequence**:
what happens if a dependency in the repo turns out to be compromised. Not
how active the repo is, not whether it is public. Three tiers, each
extending the last, defined in the spec:

| Tier | Applies to | Adds |
| --- | --- | --- |
| `baseline` | every repo | dependency graph, alerts, security updates |
| `protected` | deployed or reachable | the merge-methods signature, the standard ruleset |
| `automerge` | protected, and CI proves something | auto-merge, a required-checks rule, the declared properties of the Dependabot auto-merge and branch-update workflows, which take a merger App token from the broker |

Which repo sits in which tier is private, in `paul-context`: the spec
carries the tiers, the private registry carries the assignments. The
Dependabot tiers in that registry are the *file* half of the same idea;
these are the settings half, and its Tier 0 is `baseline`, its Tier 2
`automerge`.

## Applying this standard

- **New repo**: run `/setup-repo` and `/setup-common` at creation. Both
  must land the repo on this document's values; where they don't, the skill
  has a bug — fix the skill, don't hand-patch the repo.
- **Existing repos**: scripted sweep + audit, per the mechanism decision in
  `paul-context`. Archive first; sweep the smaller estate.
- **Changing this standard**: one PR against this file **and the spec**
  (`tests/github-repo-standard.py` keeps the spec self-consistent), then a
  sweep to apply it and an audit run to confirm — a standard changed
  without a sweep is just a wish.
