# ADR-0031: Project instructions are composed here, for the coordinator

- **Status**: Accepted (2026-12-26 by Paul, ratified via the PR that adds
  this file)
- **Date**: 2026-12-26
- **Tags**: context, projects, coordinator, claude-code
- **Scope**: user (applies to every Claude Code Project the owner runs)
- **Extends**: [ADR-0018](0018-composing-agent-context-per-surface.md), with
  the Projects coordinator as a surface
- **Issue**: [#1028](https://github.com/pmgledhill102/agentic-coding-config/issues/1028)

## Context

A Claude Code Project has two kinds of session. The **coordinator** talks to
the owner and starts **threads**, which do the work. Both read the project's
instructions, a text field in the project's settings.

Measured on 2026-12-26: a thread's container runs the environment's setup
script, so it has the composed policy, the skills and the project's
repositories. A coordinator's does not. It has none of them, and its `gh` is
refused by every repository. The project instructions are the only text of ours
that a coordinator reads.

Those instructions were typed into each project by hand, with no source, no
review and no way to tell which version a project held.

## Decision

1. **The source is this repository.** `context/projects/project-core.md` is
   shared by every project, and `context/projects/<project>.md` belongs to one.
   The `projects` block of `context/manifest.json` composes them, and
   `tests/compose-context.py` fails on a stale or hand-edited output.
2. **The core carries the coordinator's essentials and nothing else**: what each
   kind of session has, how to start, brief and check a thread, how to report,
   how a retro runs, and which repository owns what. A thread already loads the
   policy, so a rule that only a thread needs stays in `context/fragments/`.
3. **The map of repositories lives only in the project instructions**, not in
   the policy. Choosing where work goes is the coordinator's job.
4. **Each output is at most 80 lines.** Every session of the project reads it on
   every turn.
5. **Outputs are written to `project-instructions/`, not `profiles/`.** Everything
   under `profiles/` is published, and these texts name private repositories. A
   new top-level directory is not published unless the path allowlist names it,
   and a test looks for the text in the built tree.
6. **The first lines carry a revision**, a hash of the text below them. A file
   cannot contain the commit that adds it. A coordinator can quote its revision,
   and the owner can compare it with the file.
7. **Delivery is a request to the project's coordinator**, which can replace its
   own project's instructions when the owner asks. Pasting the file into the
   project's settings is the fallback, and works the same. The first route is
   what the coordinator's own tool describes, and had not been used when this
   was written. A change reaches threads started after it.

## Consequences

- A change to the core is one pull request, and then one delivery per project.
  Nothing delivers it automatically, so a project can hold an old revision. The
  revision line is how that shows.
- A coordinator cannot run a skill, so the core sends that work to a thread.
- If the platform starts running the setup script for a coordinator, most of the
  core becomes a duplicate and should go. `env-conformance` has a check for it.

## Alternatives considered

- **Leave the text in each project's settings.** No review, and every shared
  line is corrected once per project.
- **Put the whole policy in the instructions.** Threads would read it twice, and
  it is several times the size of the budget.
- **Keep the source with the owner's personal context.** This is agent
  configuration, and changes to that are reviewed here.
