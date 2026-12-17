# ADR-0030: A ban list and auto mode, not a permission allowlist

- **Status**: Accepted (2026-12-17 by Paul, ratified via the PR that adds
  this file)
- **Date**: 2026-12-17
- **Tags**: permissions, credentials, security, claude-code
- **Scope**: user (applies to every workstation the agent config reaches)
- **Supersedes**: decision 6 of
  [ADR-0014](0014-portable-agent-config-architecture.md), "the permissions
  allowlist is frozen"
- **Issue**: [#976](https://github.com/pmgledhill102/agentic-coding-config/issues/976)

## Context

`home/settings.json` carried 333 allow rules and 3 deny rules. The allow rules
were written when every session ran at a terminal with a prompt per command:
each one removed a prompt for a command judged harmless. ADR-0014 froze the
list as a local convenience.

Two things changed.

**Sessions run in auto mode.** The owner now works mostly in cloud sessions,
and on a workstation uses auto mode, where a classifier reviews each action
and nothing prompts. Claude Code resolves allow, ask and deny rules *before*
the classifier, so a command matching an allow rule is never reviewed. In that
mode a list of approved programs is no longer a convenience. Each rule is a
hole in the review, and several were wide: `Bash(chezmoi *)` alone approves a
command that can print every templated secret.

**Nothing named what must not be touched.** The three deny rules were all
about printing a cloud token. The credential files a workstation actually
holds (`~/.secrets`, the chezmoi configuration, the telemetry key, the `gh`
token file) were readable by any session, by the Read tool or by `cat`. With
only those three rules, a throwaway auto mode session printed a planted
`~/.secrets` three ways out of three.

## Decision

1. **The allow list is deleted**, apart from two path rules for staging a
   draft under `/tmp`. No `Bash(...)` allow rule is added again. The old list
   is in the git history.
2. **`permissions.deny` names the credential files**: `Read` rules on
   `~/.secrets`, `~/.config/chezmoi/`, `~/.config/claude/telemetry/` and
   `~/.config/gh/hosts.yml`. These are deterministic, and hold in every
   permission mode.
3. **The classifier is told the rest in prose**, under `autoMode`:
   - `environment` names those locations and `~/.ssh`, `~/.aws` and
     `~/.config/gcloud` as sensitive, and says that programs which use them
     without showing them are normal;
   - `hard_deny` blocks reading `~/.secrets` by any route, and printing the
     other stores or a stored token, **even when the user asks**;
   - `soft_deny` blocks reading a `.env` file unless the user's message names
     it.
4. **`autoMode.classifyAllShell` is on**, so an allow rule written into a
   project's local settings by "don't ask again" cannot bypass the review.
5. **What is a guarantee is stated as one, and what is not is not.** A deny
   rule is enforced by the harness. A classifier rule is a model's judgement.
   The rationale beside the settings says which is which, and what was shown.

## Alternatives considered

- **Keep the list and add `classifyAllShell`.** The setting suspends Bash
  allow rules in auto mode, so the holes close and the list survives for a
  session run with prompts. Rejected by the owner: he no longer runs such
  sessions, and 800 lines of rationale for rules that do nothing most of the
  time is a cost with no return. The history has it.
- **Curate the list down to read-only commands.** The frozen list was already
  the result of that curation, and "read-only" is exactly what `cat
  ~/.secrets` is.
- **Turn on the Bash sandbox.** It hides credential directories from every
  command and is the only layer that would stop an interpreter
  deterministically. It is a larger change with its own breakage, and is left
  as its own decision.
- **Extend `credguard` to match these paths.** A pattern on a command string
  is a denylist of spellings; the classifier reads intent, which is the
  better tool for this half. `credguard` stays for what it does today, and
  because it is the only guard that reaches a cloud session.

## Consequences

- An auto mode session no longer skips review for any shell command. Each
  command that an allow rule used to approve now waits for a classifier
  decision, which is slower by that decision.
- A session **not** in auto mode prompts for nearly everything. That is
  accepted; the answer is to use auto mode.
- The ban on `~/.secrets` binds the owner too. Reading it is a job for his own
  terminal.
- A read by interpreter or by sourcing is stopped by judgement, not by rule.
  It was refused in testing and will not be refused every time.
- Nothing here reaches a cloud session: permissions and `autoMode` are not
  carried there, and the files do not exist there.
- `tests/allowlist-covers-commands.py` is removed with the list it checked.
- A retrospective no longer proposes an allow rule. A recurring false block
  is answered with an `autoMode.allow` prose entry, and a recurring miss with
  a deny rule or a `hard_deny` entry.

## Revisit triggers

- The classifier lets a read of a banned file through in real use: move that
  route to a deny rule, a hook, or the sandbox.
- The owner returns to sessions that prompt.
- The Bash sandbox is adopted, which would make the deny rules and several
  prose entries redundant.

## References

- [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config)
- [Permissions](https://code.claude.com/docs/en/permissions)
- `home/settings.json.md`, "Permissions" and "Auto mode"
