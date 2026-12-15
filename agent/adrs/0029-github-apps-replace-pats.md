# ADR-0029: GitHub Apps and a token broker, not personal access tokens, for automation

- **Status**: Accepted (2026-12-15 by Paul, ratified via the PR that adds
  this file)
- **Date**: 2026-12-15
- **Tags**: github, credentials, automation, security
- **Scope**: user (applies to all personal repos and agent surfaces)
- **Amends**: [ADR-0017](0017-agent-identity-and-repository-guardrails.md)'s
  "a fine-grained PAT initially" for the reconciler credential, and the
  "upgrade path, recorded rather than adopted" note on `AUTOMERGE_PAT` in
  `home/standards/github-standards.md`
- **Issue**: [#826](https://github.com/pmgledhill102/agentic-coding-config/issues/826)

The owner's private decision record,
`paul-context/decisions/2026-12-13-github-apps-replace-pats.md`, holds what
this ADR cannot: the inventory of tokens, which repositories and jobs use
each, and the per-token migration. This ADR is the public, agent-binding half:
the rule, the pattern, and what the estate standards say as a result.

## Context

Automation in the estate that needs more than the workflow's own
`GITHUB_TOKEN` has authenticated with fine-grained personal access tokens. A
new one has been arriving most weeks. Every one is a bearer credential that
acts as the owner, from anywhere, for as long as it lives.

`AUTOMERGE_PAT` shows what that costs in practice, and none of it is about
auto-merge:

- GitHub does not keep the token's value, so adding one repository means
  regenerating the token and redistributing it to every repository's two
  secret stores (#598, #599).
- A repository missing from the token's list fails with a bare 404, because a
  fine-grained token's repository list cannot be read from outside it (#618,
  and the "coverage cannot be audited" rule in `github-standards.md`).
- Rotation puts the value through a shell, where it can reach `argv` and
  history (#375).

Apps were twice set aside for "setup weight". That no longer holds: the
estate already runs two of them, the publish App of
[ADR-0028](0028-private-sources-one-public-output.md) and a self-hosted
runner App, and creating one turned out easier than expected.

## What an App changes, and what it does not

- **The credential lasts an hour.** An installation token is minted per run
  and can be **down-scoped per request** to fewer repositories and
  permissions than the App holds. GitHub enforces the narrowing.
- **Its reach is auditable.** `GET /installation/repositories` lists what an
  App can touch, so coverage is a sweep line instead of a run-time 404.
- **It lifts the two `GITHUB_TOKEN` limits the PATs work around.** A push,
  merge, tag or release made with an App token raises workflow events, and an
  App may approve a pull request. An App can also be a ruleset **bypass
  actor**, which a token cannot.
- **It has its own rate limit**, per installation, instead of every PAT
  sharing the owner's 5,000 requests an hour.
- **It does not remove the long-lived secret; it moves it.** An App's
  private key mints tokens for every repository the App is installed on,
  indefinitely. Store that key as a repository secret and `AUTOMERGE_PAT` has
  been rebuilt with extra steps. So the decision is mostly about where the key
  lives and who may use it.

## Decision

### 1. No new personal access token for automation

Any automated caller that needs more than its own `GITHUB_TOKEN` gets a
**short-lived GitHub App installation token**. A fine-grained PAT is not an
acceptable answer for new automation, and each existing one is retired on the
migration list below.

`GITHUB_TOKEN` stays the answer wherever it is enough: same-repository reads
and writes that need neither to trigger another workflow nor to approve a pull
request. A workflow keeps the narrowest `permissions:` block it can, as now.

### 2. Tokens come from a broker; App keys live in Cloud KMS

Tokens are minted by a self-hosted [octo-sts](https://github.com/octo-sts/app)
broker on Cloud Run. A caller presents an OIDC token it already has: GitHub
Actions' own, or a Cloud Run job's Google identity token. The broker checks
it against a trust policy and returns an installation token carrying only the
permissions that policy names.

- **App private keys are imported into Cloud KMS and exist nowhere else.**
  The PEM GitHub generates is wrapped with a KMS import job, imported as a
  signing key version, and deleted from the workstation the same minute. Only
  the broker's service account may sign with it, and nobody can read it back.
  Rotation is a second key in GitHub, a new key version, and deleting the old
  key; no consumer changes.
- **No App key is stored as a GitHub secret** for automation covered by this
  ADR. That is the whole point of the broker: the common
  `actions/create-github-app-token` pattern puts the key in every consuming
  repository, which is as many copies as there are consumers.
- **Trust policies are files in git.** Each lives in the target repository
  at `.github/chainguard/<identity>.sts.yaml` and is read from the default
  branch, so changing one is a reviewed, merged pull request. A policy pins
  the issuer, the subject and, for Actions, the `job_workflow_ref` of the one
  workflow on `main` that may use it.
- **An owner-level issuer allowlist** limits federation to GitHub Actions and
  Google, the two issuers in use.

Why a broker, and why this one: the alternative of extending the estate's
existing credential broker was rejected because that broker grants GCP access
to agent sessions after a human approves, while this is unattended CI with a
different trust model. octo-sts already does exactly this, its policy matching
has been reviewed in public, and its own Terraform deploys to Cloud Run with a
KMS key. It is built from a pinned commit into the estate's own registry, and
Dependabot watches the pin.

### 3. Apps are split by what a stolen key could do

One App holding every permission would make one KMS key the key to
everything. Trust policies narrow each token, but an installation's repository
list, a ruleset bypass and a compromised broker all act at App level, so:

| App | Permissions | Installed on | A stolen key could |
| --- | --- | --- | --- |
| **reader** | read only | every repository | read the estate, nothing else |
| **merger** | Contents, Pull requests, Workflows write | the `automerge` tier only | push branches and merge pull requests that pass CI. The ruleset bounds it, as it bounds `AUTOMERGE_PAT` today |
| **release** | Contents, Pull requests, Issues write | the repositories that cut releases | create release tags. It is the **only** bypass actor on a release-tag ruleset |

A new purpose gets a new App when its blast radius differs from every
existing one; otherwise it gets a new trust policy on an existing App. "One
App per workflow" is not the rule: the trust policy already gives per-workflow
scope.

The ADR-0028 publish App and the runner App are not PATs and stay as they
are. Both may move behind the broker later.

### 4. A device that acts as the owner uses the device flow

An app that acts **as the owner on a device**, not as automation, uses an
App's **user access token** through the device flow: an 8-hour token that
refreshes itself, no client secret in the app, and reach bounded by the App's
permissions and installation. This is optional and done when such an app is
next worked on.

### 5. What the standards say

- **`github-standards.md` describes how, not only what not to do.** A
  workflow that needs more than `GITHUB_TOKEN` adds a trust policy and an
  `octo-sts/action` step, with the snippet, so the quick path is the right
  one. A pull request that adds a `secrets.*` read for a GitHub credential is
  `review: diff`.
- **The `automerge` tier changes credential.** Once the merger App is in
  place, the tier's definition, `github-repo.json`'s `automerge` block and the
  two `setup-common` workflows move from `AUTOMERGE_PAT` to the merger App, and
  the PAT's distribution procedure is deleted rather than kept beside it.
- **The estate sweep checks it.** Secret names are default-deny against an
  allowlist, so a new `*_TOKEN` or `*_PAT` is drift; each App's installation
  list is compared with the tier it serves, both ways.

### 6. The open question that decides the auto-merge shape

The Dependabot auto-merge workflow runs on Dependabot's own pull request
event, which GitHub treats like a fork. Whether `id-token: write` is honoured
in that run is not documented. It is the first spike:

- **If it is**, the workflow asks the broker for a merger token like any
  other consumer, and both secret stores go empty.
- **If it is not**, one scheduled Cloud Run job federates as the merger App,
  finds open Dependabot pull requests across the installation, and approves
  and arms the patch and minor ones under the same rules the workflow applies
  today. It replaces the per-repository workflow and costs up to 15 minutes of
  latency.

The branch-update workflow runs in the repository's own context, so it gets
OIDC either way.

## Migration

Each step ends by **revoking the PAT and deleting its secret**, verified by a
run that succeeds without it. A PAT left alive "just in case" is the failure
this decision exists to stop.

1. **Spikes** in a sandbox project and a scratch repository: octo-sts on
   Cloud Run with a KMS-imported key; owner-wide scope on a user account;
   `id-token: write` in a Dependabot-triggered run; an App approval and
   auto-merge starting the push workflows; an App as a tag-ruleset bypass
   actor.
2. **The broker and the reader App**, first used by a cross-repository read
   whose failure costs nothing.
3. **The estate's scheduled readers** that run outside Actions.
4. **The release App**, one repository at a time.
5. **The merger App and `AUTOMERGE_PAT`**, through the standards and
   `setup-common` here, rolled out across the `automerge` tier, then the PAT
   revoked tier-wide.
6. **The one cross-owner read**, once its installation choice is made. If an
   App cannot be installed there, its read-only, single-repository token is
   the one accepted exception, with an expiry.
7. **Device-flow sign-in** for the owner's own apps (section 4).

A personal account cannot forbid PATs: that is an organisation policy. The
controls are therefore on the consumer side, in section 5. Moving to an
organisation would add the hard control, and is a point for that decision's
own revisit clause, not a reason to move now.

## Alternatives considered

- **Keep fine-grained PATs and automate their rotation.** Fixes none of the
  three costs in the context: the value is still a bearer credential in every
  store, its reach still cannot be read, and rotation still handles the value.
  Rejected.
- **An App per consumer, with the key in the consumer's secrets.** Short-lived
  tokens, but the private key is the long-lived secret now, copied into as many
  stores as before. Rejected.
- **One App for the estate.** Simplest to set up, but a ruleset bypass or an
  installation granted for one purpose is then granted for all. Rejected in
  favour of the split in section 3.
- **Build a token broker into the existing GCP credential broker.** Different
  trust model and own code to maintain, for no gain over octo-sts. Rejected.

## Consequences

### Positive

- No GitHub credential is stored in GitHub, and nothing needs rotating on a
  calendar. Every token lives an hour at most.
- Permissions are per workflow and reviewed in git, and every App's reach is
  readable, so coverage is checked rather than discovered.
- Adding a repository to the `automerge` tier is an installation change,
  with no secret to redistribute.

### Negative / trade-offs

- One more Cloud Run service sits on the path of releases and auto-merge. It
  scales to zero, and if it is down those runs fail loudly rather than do
  something wrong.
- The broker is third-party code holding the signing permission for every
  App. It is pinned, built in-estate and watched by Dependabot, but it is a
  supply-chain dependency the PATs did not have.
- KMS-only keys mean a lost KMS key ring is a new App key, not a restore.
  That is cheap, because no consumer holds the key.

## Follow-up work

- `home/standards/github-standards.md`: the "how" text, the snippet and the
  `review: diff` rule from section 5; then, after the spike, the `automerge`
  tier moved to the merger App.
- `home/skills/setup-common/SKILL.md` and `home/standards/github-repo.json`:
  the two auto-merge workflows and their declared properties moved off
  `AUTOMERGE_PAT`, in the shape the spike picks.
- The broker, the Apps, the estate sweep checks and each token's migration,
  in the repositories that own them, per the owner's decision record.

## References

- [ADR-0017](0017-agent-identity-and-repository-guardrails.md): agent
  identity; a GitHub App was already the named upgrade for automation
  credentials.
- [ADR-0028](0028-private-sources-one-public-output.md): the publish App,
  the first App in the estate.
- [octo-sts](https://github.com/octo-sts/app): the token broker.
