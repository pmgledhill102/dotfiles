---
name: pr-review-guide
description: 'Write a reading guide for one pull request: sort every changed line into read, skim or skip, prove each skip, and give each part worth reading a place and one question, published as a private page. Use when asked for a review guide, a reading guide or a reading order for a PR, or how to review a PR too large to read line by line.'
---

# PR review guide

A `review: diff` pull request opens with an unticked `I read the diff`. That
is honest for 300 lines and not for 28,000. This skill writes the page that
makes it honest again: which lines to read closely, which to skim, which to
skip and why, and for each part worth reading, the one thing to decide.

It reads and publishes a page. It writes nothing to any repository, never
comments on the PR, and never ticks `I read the diff`: the verdicts are
advice, and the owner still does the reading.

**Input:** a PR number, and optionally `owner/repo`. Without one, use the
origin remote of the current checkout.

## The rules that hold throughout

- **Every figure comes from a command run in this session.** Line counts,
  file counts, line ranges, "identical": print it only if a command printed
  it. Never add numbers in your head, and never round a figure the page then
  adds up. A hand-built version of this page had three figures corrected
  after publishing.
- **No proof, no skip.** A file is skipped only with a proof the reader could
  re-run. "Looks generated" is not a proof; a generated banner is.
- **A question, not a summary.** The owner will read the code at each stop.
  Tell them what to decide while reading it, after you have read it yourself:
  a question the code already answers is noise.
- **Never restate the PR body as verified.** "Tests pass" is checked when a
  CI run at the head SHA says so, not when the description says so.
- **Private stays private.** The page is published private and never shared
  by you. Quote no code beyond short identifiers and file paths.

## 1. Measure

```sh
~/.claude/bin/pr-review-measure <number> [owner/repo]
```

Where it is not on PATH or at that path, it is `home/bin/pr-review-measure`
in `agentic-coding-config`. It uses `gh api` (REST only) and `jq`. A non-zero
exit means GitHub refused something: say what, and stop. Do not fall back to
estimating.

It prints four sections:

- `===summary===`: the PR, its **head SHA**, totals checked against the
  pull's own counts (`totals-match`), the lines with a proven skip, and the
  remainder. If `totals-match` is `NO`, or `files-capped` is `yes`, or
  `base-tree-truncated` is `true`, the page says so in its facts line: the
  sort is incomplete, and the page must not look complete
- `===by-kind===` and `===by-dir===`: files, added and removed per kind
  (code, tests, docs, config, templates, styles, lock, binary) and per
  top-level directory
- `===files===`: one TSV row per file with its `skip` proof, if any, and its
  `flags`

The head SHA is fixed from here on. Every link and line number on the page
refers to it, and the page says so. If the PR moves while you work, start
again from this step.

## 2. Scale to the PR

- **Under 400 changed lines in all** (added plus removed): reply in one
  sentence that the whole diff should be read. Publish nothing.
- **Under 400 lines once the proven skips are out**: reply with the skips and
  their proofs in a short list, and say to read the rest. Publish nothing.
- Otherwise, carry on and build the page.

## 3. Sort every line

Every file gets one verdict: **skip**, **skim** or **read**. Each has a
reason, and the lines across the three add up to the PR's total. Use the
measure output's counts, never your own.

**Skip** is what the script proved, and nothing else:

| Proof | What it means |
| --- | --- |
| `identical: same blob as <path> at base` | Byte-identical to a file already in the repo: a git blob SHA is a hash of the bytes |
| `identical: ... in this PR` | A second copy of a file the PR adds; read the first one only |
| `rename` | Moved with no line changed |
| `lock` | Written by a package manager; its manifest is what to read |
| `generated` | Carries a generated banner, quoted. Find what generates it and read that instead, if the PR changes it |
| `binary` | No text diff exists; say where to look at it instead |

You may add a skip the script could not see, such as a test fixture copied
from upstream, only with a proof you ran and can show in one line (`cmp`, a
`git` command, a checksum). With no local checkout, say that the skip is
unproven and leave it in skim.

**Read** comes from the repo's own sense of risk first, then from the flags:

1. Read the repo's `AGENTS.md` or `CLAUDE.md`, and its `adrs/` if it names a
   risk. What the repo says must be read wins over anything below.
2. Then, in this order, anything that:
   - decides who may see or do what (`access`, `auth`)
   - writes, deletes or migrates data (`data`)
   - touches IAM, secrets or deploy scripts (`access`, `secrets`, `deploy`,
     `iac`)
   - changes CI (`ci`)
   - handles input or sets security headers (`input`)
   - adds a dependency (`deps`: read the manifest's added lines)
   - suppresses a linter or scanner (`suppress`: find the line and why)
   - removes a file (`deleted`: what stops working without it?)
   - the PR body calls risky, untested or a workaround
   - changed after a review finding (read the PR's review comments and the
     commits after them)
3. A flag is a prompt to open the file, not a verdict. Read it and decide:
   a path containing `token` may be a design-token stylesheet.
4. A file with `no-patch` has a diff too large for GitHub to show. It cannot
   be skimmed from the API: fetch the file at the head SHA and read its
   critical part, or name it under what reading cannot tell you.

**Skim** is the rest. Pick **one representative path** through it, such as
one handler, its template and its test, so the owner sees the pattern once
and can trust the copies. Name the path; do not list every file.

## 4. Read the stops and write the questions

For each part in **read**, open the file at the head SHA and read it before
writing anything. Then write a numbered stop:

- **The place**: a link to the file at the head SHA, with a line range:
  `https://github.com/<owner>/<repo>/blob/<head-sha>/<path>#L<a>-L<b>`. Take
  the range from the file you fetched, never from memory of the patch
- **The size**: the line count the measure output gives
- **What it is for**: two or three short bullets, in plain words
- **The question**: one thing to decide. "Is allowing inline style attributes
  acceptable here?" is a question. "This file configures the CSP" is not

Order the stops as the owner should read them: the riskiest first, and a
definition before the code that depends on it. Fewer stops, chosen well,
beat a stop per file.

## 5. Say what reading cannot show, and what is already checked

**What reading the diff cannot tell you**: how it looks, how it behaves when
run, other browsers or platforms, real data, scale. For each, say where to
check it instead: a preview URL, a command, a staging environment, a person.

**What has already been checked**: only from evidence in the PR, its CI runs
at the head SHA and its commits. Name each check and where it ran:

```sh
gh api "repos/<owner>/<repo>/commits/<head-sha>/check-runs?per_page=100" \
  --jq '.check_runs[] | [.name, .conclusion] | @tsv'
```

A check that did not run at the head SHA did not check this head.

**Decisions made for you**: choices the PR makes that the owner might have
made differently (a library, a layout, a default), each in one line, so they
are seen rather than inherited.

## 6. Publish

Read the artifact tool's guide for pages and for design before the first
publish in a session, and this estate's style guide (`docs/style-guide.md`
in `agentic-coding-config`): plain words, no praise, light and dark.

The page, top to bottom:

1. **One line on what the PR is**, then four or five facts: files, lines
   added and removed, tests, the head SHA (linked), and any caveat from
   step 1
2. **A proportional strip** of read, skim and skip by lines, and a table:
   what, lines, verdict, why. The rows add up to the total in the facts line
3. **Read closely**: the numbered stops from step 4
4. **Skim**: the one representative path
5. **What reading the diff cannot tell you**, **What has already been
   checked**, **Decisions made for you**

Title it `Review guide: <owner>/<repo>#<number>`. Before publishing, look for
an artifact with that title. If there is one, publish a new version of it,
so a second run after a push updates the same page and its head SHA. If not,
create it. It is private when created; do not share it.

Without an artifact tool, write the page as one HTML file and give its path.

Reply with the link, the head SHA it describes, and the split in one line:
"Read 1,904 lines closely, skim 3,120, skip 23,387 (proofs on the page)."
