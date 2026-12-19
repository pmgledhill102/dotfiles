---
name: gcp-sandbox
description: 'Work in a GCP sandbox project from this estate: what differs from a vanilla GCP project (org policies, allowed locations, quota and spend caps, shared access), and the per-product guide and setup script to use before the first call to a product. Use before using a GCP product in a sandbox for the first time in a session, or when a GCP call fails with an org-policy or permission error that the grant should allow.'
---

# GCP sandbox kit

A sandbox is a GCP project the credential broker made for one repository. It
is not a vanilla project: organisation policies refuse things a tutorial takes
for granted, and the first call to a product fails in a way that reads like a
missing permission. This kit says what differs and sets each product up with a
script, so a session does not rediscover the fix by failing.

Getting the grant, the shared-sandbox warning, propagation after a project is
created, and the token rules are the `gcp-credentials` skill's. Read that
first; nothing here repeats it.

## How to use it

1. Find the product in the [index](#products) below.
2. Read its guide, the file named there, beside this one.
3. Run its script: `gcp-sandbox <product> <args>`. It is safe to re-run, so
   run it even when an earlier session may already have. Where it is not on
   PATH, it is `~/.claude/bin/gcp-sandbox`.
4. Use the names and flags the script printed. Do not rebuild them by hand.

**Anything that changes the project's setup is the script's job.** The guides
carry no mutating command to copy, on purpose: a script is the same every time
and is tested; a paraphrase of one is neither. If a product has no entry yet,
or the script lacks a step a session needed, see
[When the kit is missing something](#when-the-kit-is-missing-something).

## What differs here

Each fact was read from the organisation's policy source on 2026-11-28 and
will change. The check beside each is what to believe over this text.

- **Resources may only be created in allowed locations**
  (`gcp.resourceLocations`). Read the list from the project rather than from
  here:

  ```sh
  gcloud resource-manager org-policies describe gcp.resourceLocations --project <project> --effective
  ```

  The effective list comes back with value groups expanded to plain region
  and zone names. At the time of writing it covers about a dozen European
  regions, their zones, and the `eu` multi-region. Anything that defaults to `us` (a staging bucket, a
  multi-region dataset) fails with a 412 naming the constraint.
- **Default service accounts hold no roles**
  (`iam.automaticIamGrantsForDefaultServiceAccounts`). Anything that runs as
  the Compute default service account, which includes a plain
  `gcloud builds submit`, is denied until it runs as a dedicated account.
  The product scripts make that account.
- **No service account keys** (`iam.disableServiceAccountKeyCreation`). Use
  the grant, impersonation or workload identity, never a JSON key.
- **No default network** (`compute.skipDefaultNetworkCreation`). The sandbox
  has one named `sandbox-vpc`: `gcloud compute networks subnets list --network sandbox-vpc`.
- **Nested virtualisation is off** (`compute.disableNestedVirtualization`).
- **API keys must be restricted** to named APIs (a custom constraint). An
  unrestricted key is refused at creation.
- **Caps.** BigQuery on-demand bytes per day; Compute at 8 vCPUs per region,
  16 in all, and no GPUs; a spend cap per service; a £25 monthly budget with a
  kill switch; the project is deleted after 7 days unless extended. Check the
  Compute numbers with `gcloud compute regions describe <region> --project <project>`
  (per region) and `gcloud compute project-info describe --project <project>`
  (in all).
- **The agent holds `roles/owner`.** A denial on a call that owner should
  allow is an org policy, a cap, or propagation. It is never a reason to grant
  more: read the error for a constraint name, then wait a minute and retry
  once.

## Reading from gcloud and Google's docs

- **Filter at the server, not in the pipe.** Give every `list` a `--filter`,
  a `--format` naming only the fields needed, or a `--limit`, rather than
  piping the whole output through `grep` or `awk`:

  ```sh
  gcloud compute disks list --project <project> --filter="-users:*" --format="table(name, zone, sizeGb)"
  ```

  When the field names are unknown, read one resource first with
  `--limit=1 --format=json`. The syntax is in `gcloud topic filters` and
  `gcloud topic formats`.
- **A Developer Knowledge lookup can fail without an error.** A 401, a 403,
  `PERMISSION_DENIED` or an empty result is a failed lookup: say so rather
  than answering from memory as if it had worked. A 429 from `answer_query`
  is its own quota running out, so search with `search_documents` and a few
  keywords instead. Flags and syntax still come from `gcloud help <command>`.

## Products

| Product | Guide | Script |
| --- | --- | --- |
| Cloud Build: build and push a container image | `cloud-build.md` | `gcp-sandbox cloud-build <region>` |
| Cloud Run: deploy a service | `cloud-run.md` | `gcp-sandbox cloud-build <region>`, then deploy |
| Cloud Monitoring: alert to Pub/Sub, or grant its service agent anything | `monitoring.md` | `gcp-sandbox monitoring` |

## When the kit is missing something

A trap this kit does not cover, or a setup step a session had to script for
itself, belongs here and not in the repo the session ran in. The retrospective
routes it: an Issue against `agentic-coding-config` naming the `gcp-sandbox`
kit and the product, with the error text and what fixed it. Keep the fix in
the session's repo only as long as it takes the kit to ship it.
