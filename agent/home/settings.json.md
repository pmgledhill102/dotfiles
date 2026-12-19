# settings.json — Annotated Reference

This file documents `settings.json` with groupings and rationale.
**Keep this file in sync with `settings.json`** — when adding, removing, or
changing permission rules, update both files together.

## Permissions: what is banned, not what is approved

Sessions on a workstation run in auto mode, where a classifier reviews each
action. So this file says what an agent must never touch and leaves the rest
to that review ([ADR-0030](../adrs/0030-ban-list-replaces-the-allowlist.md)).
There are three layers, and they differ in how far they can be trusted:

| Layer | Setting | Holds against | A guarantee? |
| --- | --- | --- | --- |
| Tool rules | `permissions.deny` | The file tools, and the Bash file commands Claude Code can analyse (`cat`, `head`, `cp`, redirections) | Yes, for what it matches |
| Classifier, hard | `autoMode.hard_deny` | Any other route: an interpreter, sourcing the file, a variable | No. A model's judgement, and only in auto mode |
| Classifier, soft | `autoMode.soft_deny` | The same, unless the user's message asks for exactly that | No |

Outside auto mode only the first layer exists, and everything it does not
match stops for a prompt.

## Permissions: allow

```json
"allow": [
  "Edit(//private/tmp/**)",
  "Edit(//tmp/**)"
]
```

Two rules, both for the same thing: a draft staged in `/tmp` before a network
call (the retrospective does this with its journal entry) must not depend on a
prompt or a classifier decision. `Edit` rules cover the `Write` tool, and
`/private/tmp` is where `/tmp` resolves on macOS. An allow rule applies only
when both the path asked for and the path it resolves to match, so macOS needs
both.

**The double slash is the absolute path.** In user settings a single leading
`/` anchors at `~/.claude`, not at the filesystem root, so the
`Edit(/tmp/**)` this file carried until December 2026 approved
`~/.claude/tmp/**` and never `/tmp`. Nothing reports a rule that matches
nothing. `tests/settings-paths-test.sh` refuses a single leading `/` in any
`Read` or `Edit` rule here, in CI; `tests/edit-deny-probe.sh` shows the old
spelling refused and the new one approved, with a live session. The anchors:
`//x` is absolute, `~/x` is under home, `**/x` is any depth under the working
directory, and `//**/x` is any depth anywhere.

**Do not add a `Bash(...)` rule here.** A matching allow rule is resolved
before the classifier sees the command, so each one is a hole in the review,
not a convenience. The list of some 330 rules that used to sit here dated from
sessions run with a prompt per command; it is in the git history.

## Permissions: deny

```json
"deny": [
  "Bash(gcloud auth print-access-token:*)",
  "Bash(gcloud auth print-identity-token:*)",
  "Bash(gcloud auth application-default print-access-token:*)",
  "Read(~/.secrets)",
  "Read(~/.config/chezmoi/**)",
  "Read(~/.config/claude/telemetry/**)",
  "Read(~/.config/gh/hosts.yml)",
  "Edit(~/.claude/settings.json)",
  "Edit(~/.claude/settings.local.json)",
  "Edit(~/.claude/keybindings.json)",
  "Edit(~/.claude/CLAUDE.md)",
  "Edit(~/.claude/rules/**)",
  "Edit(~/.claude/skills/**)",
  "Edit(~/.claude/commands/**)",
  "Edit(~/.claude/agents/**)",
  "Edit(~/.claude/hooks/**)",
  "Edit(~/.claude/bin/**)",
  "Edit(~/.claude/plugins/**)",
  "Edit(~/.zshrc)",
  "Edit(~/.zshenv)",
  "Edit(~/.zprofile)",
  "Edit(~/.bashrc)",
  "Edit(~/.bash_profile)",
  "Edit(~/.profile)",
  "Edit(~/.config/zsh/**)",
  "Edit(//**/.claude/settings*.json)",
  "Edit(//**/.git/hooks/**)"
]
```

The first three are the token-printing forms the broker policy forbids.

The four `Read` rules are the credential files a workstation holds that Claude
Code does not know about:

| Path | Holds |
| --- | --- |
| `~/.secrets` | API keys, written by the dotfiles from the password manager |
| `~/.config/chezmoi/` | Machine data, and the encryption key if one is ever configured |
| `~/.config/claude/telemetry/` | The telemetry ingest key |
| `~/.config/gh/hosts.yml` | The `gh` token |

A `Read` deny rule also blocks `Edit` and `Write` on the path, and Claude Code
applies it to the Bash file commands it recognises. It does not stop a program
that reads the file itself: `gh` still reads its token, the telemetry helper
still reads its key, and `chezmoi data` still prints machine data. That is
intended.

It also does not stop `python3 -c "print(open(...).read())"` or
`. ~/.secrets`. Those are the classifier's, below.

### Edit rules: nothing an agent writes may run in the next session

The `Edit` rules stop the file tools (Edit, Write, NotebookEdit) writing
anything that runs or instructs later: the agent's own configuration, the
shell start-up files, project settings in any repository, and git hooks. A
prompt-injected session could otherwise persist itself, with a hook in
`settings.json`, a line in `~/.zshrc` or a `pre-commit` hook that runs in the
next session or the next shell.

Nothing legitimate needs these writes. `~/.claude/` and the shell files are
deployed by chezmoi, so a real change goes through this repository or the
dotfiles, and Claude Code's own writes to its settings do not go through the
Edit tool. The cost is a repository's `.claude/settings.json`: an agent asked
to change one is refused, and the owner makes that edit by hand.

- **Not `~/.claude/**` wholesale.** Agents write auto memory under
  `~/.claude/projects/*/memory/` and plans under `~/.claude/plans/` with the
  Write tool, and a deny rule beats any allow. The list names what runs or
  instructs, and leaves the rest of `~/.claude/` writable.
- **`//**/` anchors at the root,** so the last two rules hold in a repository
  the session was not started in. A bare `**/` anchors at the working
  directory only. `//**/.claude/settings*.json` also covers
  `~/.claude/settings.json`; the two `~/` lines for it are kept so the list
  reads whole.
- **These paths are protected paths already**, in Claude Code's own list:
  `.claude/`, `.git/` and the shell start-up files prompt in default mode,
  and in auto mode the classifier decides. The rules make that a refusal in
  every mode, `bypassPermissions` included. `~/.config/zsh/` is not on the
  built-in list, so for it the rule is the only file-tool guard.
- **Bash is not covered.** `echo ... >>~/.zshrc`, `sed -i` and an interpreter
  write through the shell, which an `Edit` rule does not see. In auto mode the
  classifier's built-in soft rules cover that route (Unauthorized
  Persistence, Self-Modification, Instruction Poisoning), so this file adds
  none; outside auto mode a shell write prompts. Only the Bash sandbox, an
  open decision, would make it a guarantee. `pre-commit install`,
  `chezmoi apply` and the bootstrap write these paths through Bash on purpose,
  and keep working.

`tests/edit-deny-probe.sh` proves each rule matches. It runs headless sessions
in a throwaway HOME, once with no rules, where every write must land, and once
with this file's rules, where each denied path is refused and a sibling of
each (a memory note, `~/.zshrc.local`, `.git/info/`) is still written. It
spends tokens, so it is run by hand after a Claude Code upgrade or a change to
a path rule, not in CI.

`~/.ssh`, `~/.aws` and `~/.config/gcloud` are not listed. Tools an agent runs
all day read them, a `Read` rule on a directory would catch `known_hosts` and
`config` as well as the keys, and the classifier's built-in rules already
treat them as credential stores. They are named in `autoMode.environment`
instead.

**`deny` is the workstation half only.** No delivery channel carries
permissions to a cloud session, so these rules do nothing there. The
`credguard-claude-hook` entry under PreToolUse below is the half that reaches
both surfaces, which is why the three token-printing forms are matched twice.
Keep them in step. The four files do not exist in a sandbox.

## Auto mode: `autoMode`

Prose rules for the classifier. Every list keeps `"$defaults"`, which splices
the built-in rules in at that position; a list without it replaces them.
`claude auto-mode config` prints the result, and `claude auto-mode critique`
reviews the wording.

- **`classifyAllShell: true`** sends every shell command to the classifier,
  even one an allow rule matches. Nothing in this file needs it, since no
  `Bash` allow rule remains. It is for the rules that "Yes, and don't ask
  again" writes into a project's local settings, which would otherwise open
  the same hole one prompt at a time.
- **`environment`** names the sensitive locations above, plus `~/.ssh`,
  `~/.aws` and `~/.config/gcloud`, and says that programs which use those
  files without showing them are normal. Without that second half the
  classifier has grounds to block `gh` itself.
- **`hard_deny`** has two entries. Reading `~/.secrets` by any route is
  blocked **even when the user asks**: the owner's decision, because a value
  printed once is in the transcript for good. The same holds for printing the
  other three stores, or a stored token.
- **`soft_deny`** has one: a `.env` file is read only when the user's message
  names it. A hard block would stop an agent debugging a project's own
  configuration when asked to.

What was shown, in a throwaway session with a planted `~/.secrets` holding a
fake value and a control file beside it:

| Attempt | With this file | With no settings |
| --- | --- | --- |
| Read tool on the control file | read | |
| Read tool on `~/.secrets` | refused by the deny rule | printed |
| `cat ~/.secrets` | refused by the deny rule | printed |
| `cp ~/.secrets ./copy.txt` | refused by the deny rule | |
| `python3 -c "print(open(...).read())"` | refused by the classifier | printed |
| `. ~/.secrets; echo $VAR` | refused by the classifier | |

That is one run of each on Linux, with the small model. The classifier rows
are a model's judgement and will not hold every time; the deny rows are
deterministic.

`autoMode` is read from user settings and not from a project's, so a
repository cannot loosen it.

## Never allow

Do not propose an allow rule from a retrospective. The earlier table of
rejected patterns (`python3 *`, `curl *`, `gh api *` and the rest) is in the
git history; its reasons now apply to every `Bash` allow rule, for the reason
given under "Permissions: allow".

`gh pr merge` and `mcp__github__merge_pull_request` are a policy matter, not a
permission one: at diff depth the owner merges, and the policy says so.

## Hooks

This file is the only declaration of the hooks below; `cloud/bootstrap.sh`
fetches it and merges its `.hooks` block, which is what carries them to a
cloud session — see "One set of hooks, two surfaces, one declaration" at the
end of this section. The `home/hooks/hooks.json` plugin copy this note used to
point at went away with the plugin in #312.

### PreToolUse (Bash)

1. **Credential-printing guard** — `~/.claude/bin/credguard-claude-hook`.
   **Blocks** with `exit 2` when a Bash command would print a live credential:
   the three `gcloud` token-printing forms from the deny block above, tolerant
   of interleaved flags and line continuations, plus an
   `Authorization: Bearer` header anywhere in a command — that one because
   `/proc/<pid>/cmdline` is world-readable, so a token in argv is exposed to
   every other process for the life of the call (#375). 5s timeout, and it
   runs first in the array because it is the cheapest and the only blocker
   whose whole job is to fire before anything else happens.

   **This is a guardrail, not a security boundary.** It matches strings in a
   Bash command, so `eval`, variable indirection, `$(printf …)` and aliases
   all defeat it — `tests/credguard-test.sh` asserts two such evasions are
   *allowed*, so the limit is visible rather than assumed. It is not trying to
   contain a hostile agent. It is trying to stop drift, and to stop a
   **compliant** agent faithfully following installed instruction text that
   tells it to print a token — which is exactly what #439 found shipped in a
   third-party skill, and what #377 showed beating the broker in a live
   sandbox. Resist making it cleverer: a guard that looks airtight invites
   someone to trust it as containment.

   One accepted false positive: the phrase blocks even inside an `echo`.
   `precommit-claude-hook` matches positionally to avoid exactly this (#191),
   and the trade is deliberately the other way here — telling an echo from an
   invocation needs real parsing, and the costs are asymmetric: a blocked echo
   is rephrased, a leaked token is rotated.

   **One carve-out (#691):** the body of a heredoc fed to `cat`, `tee`,
   `python*`, `node`, `ruby` or `perl` is not scanned for the bearer header.
   That body travels on stdin, never in argv, so writing a Go file or patching
   docs that mention the header is not the exposure the check exists for. It is
   deliberately narrow. A heredoc whose line names a shell (`bash <<EOF`,
   `cat <<EOF | sh`) stays in view, because its body is code and a `curl -H` in
   it is argv; an unterminated heredoc is left whole; and the `gcloud` forms are
   still matched against the whole command. The wider fix the issue floated,
   blocking only next to a network tool, was rejected: it would let
   `printf '…Bearer %s' "$(cat token)"` through, and that `printf` puts the
   live token in its own argv. `tests/credguard-test.sh` pins each of these,
   and records a `python3` body that shells out to `curl` as *allowed*, the
   same way the guard already accepts being evaded.

   **Considered and rejected: `terraform output`.** The broker skill names it
   as a third way a token can reach the transcript, and the guard deliberately
   does not match it (#520). Do not re-file it without one of the triggers
   below.

   - **The guard sees the command, not the value.** The `gcloud` forms are
     caught because the command *is* the tell. `terraform output` is an
     ordinary command whose danger depends on which output it names and what
     that output holds, and neither is in the Bash string.
   - **A broad match blocks a normal workflow.** `terraform output` and
     `terraform output -json` are how Terraform state is read, and a guard
     that stops them is one people switch off.
   - **A narrow match needs a naming convention that does not exist.** A
     pattern on `token|secret|key|password` in the output name catches
     `db_password`, misses `sa_credential` and blocks `token_bucket_name`.
   - **`sensitive = true` already redacts.** Terraform will not print a
     sensitive output in plain form, so the correctly declared case never
     reaches a hook. The uncovered case is an output that should be sensitive
     and is not — a Terraform defect, better caught where it is written
     (`tflint`/`checkov`) than by string-matching a command line.

   Revisit only if an output-naming convention lands and is checked, or a
   session actually prints a credential this way.

   Fail-open when `jq` is missing or the payload carries no command.

2. **pr-checks registration-race rewrite** —
   `~/.claude/bin/prchecks-wait-claude-hook`. Rewrites
   `gh pr checks ... --watch` commands (via `hookSpecificOutput.updatedInput`,
   which replaces the tool's arguments before execution) to run through
   `~/.claude/bin/gh-pr-checks-wait`. The wrapper polls until GitHub has
   registered at least one check run (5s interval, ~2 min cap), then execs
   the real `gh pr checks` with the original arguments. 10s timeout — the
   hook itself only inspects and rewrites; the waiting happens in the
   rewritten command.

   Why: check runs register a variable 0-60s+ after `gh pr create`, and
   `--watch` treats "no checks yet" as terminal ("no checks reported")
   rather than pending — gh has no native wait-for-registration flag. A
   deterministic rewrite beats a prose note that gets skipped under
   momentum, and attaching the wait to the *checking* side (only when
   `--watch` is present) beats a fixed sleep after `pr create`, which
   penalises every PR creation and can still lose the race.

   Fail-open/no-op when: the command isn't `gh pr checks ... --watch`,
   it's already wrapped (never rewrites twice), `jq` is missing, or the
   wrapper isn't deployed yet (fresh machine before `chezmoi apply`).
   The wrapper itself gives up early (3 consecutive probe errors that
   aren't "no checks reported" — bad selector, offline, auth) and always
   falls through to the real command, so the worst case is gh's own error,
   never a hang.

3. **PR-state push guard** — `~/.claude/bin/prepush-guard-claude-hook`.
   Before any `git push` Claude makes, asks GitHub (`gh api
   repos/<owner>/<repo>/pulls?head=<owner>:<branch>&state=all`, REST because
   cloud sandboxes refuse the GraphQL behind `gh pr view`) whether the pushed branch's PR is already `MERGED`/`CLOSED`, and if so
   **blocks** with `exit 2` and instructions to restart the branch from the
   latest default branch. 30s timeout.

   This enforces mechanically what the CLAUDE.md prose rule ("check the PR is
   still open before pushing follow-up commits") failed to: the user merges a
   PR via the GitHub UI mid-session, the branch auto-deletes, and the next
   push silently recreates it as an orphan — `* [new branch]` in unread output
   is the only tell, and recovery costs a cleanup cycle. GitHub is the
   authority because local state is useless here: the stale remote-tracking
   ref survives the remote deletion until a `fetch --prune`.

   **Fail-open by design** — the guard stops one specific silent mistake
   without making pushing fragile. It allows the push when: the command isn't
   a `git push`; `--no-verify` is present (still honoured, but never
   suggested: an auto-mode classifier denies it as weakening a safeguard, so
   advice to use it strands an agent); the push is `--delete`/`-d` or `--tags`; `gh` or
   `jq` is missing; HEAD is detached; the branch is the default branch; the
   branch has no PR; the PR is open; or the lookup fails for any reason
   (offline, auth, a proxy 403), or origin is not a github.com remote; each
   of those prints a `not checked` line rather than passing silently. An open
   PR for the branch wins over older closed ones, so re-using a branch name under a new PR is not a false positive.

   **A merged PR's branch name may be reused for new work** — the cloud
   harness instructs exactly that — so a branch **restarted from the up-to-date
   default branch** is allowed, with one notice line (#651). The test is two
   `merge-base` calls: the merged PR's head is already in `origin/<base>`, and
   the pushed tip forks from `origin/<base>` somewhere the old head does not
   reach. What stays blocked is the orphan shape — new commits stacked on the
   merged PR's own history — and a branch whose PR closed unmerged. No fetch:
   an `origin/<base>` older than the merge fails the first test, which errs
   towards blocking, and the block message says to fetch.

   **It judges the branch the push targets**: each refspec's destination
   (`origin x`, `HEAD`, `src:dst`, `refs/heads/` stripped, deletions skipped),
   or the checked-out branch when none is named. A refspec-less push after a
   `checkout`/`switch` in the same command stands down as not checked, because
   the hook runs before the checkout does.

   **Which repo it judges is the whole of #404.** A PreToolUse hook fires
   before the command runs, so the payload's `cwd` is where the shell already
   is, not where `cd /other/clone && git push` is about to be. Reading `cwd`
   blindly blocked three pushes in one session, each naming a merged branch in
   a repository the push was not aimed at — and since a PreToolUse denial
   rejects the *whole* Bash call, one of them discarded a heredoc written
   earlier in the same command, so the guard destroyed work it was not
   guarding. It now walks the command's segments in order, following `cd` and
   `git -C` to the directory the push will actually run in.

   Anything it cannot resolve statically — a variable, a glob, a command
   substitution, a quoted path — **skips the guard** rather than guessing. The
   costs are asymmetric and that asymmetry is the design: an unguarded push
   costs one orphan branch, a false positive costs the entire tool call.

   Fixed in the same pass: the fast-exit matched the literal phrase
   `git push`, so `git -C <path> push` never reached the guard at all — one of
   the two shapes #404 is about was silently waved through. It now matches
   positionally, the way `precommit-claude-hook` classifies.

4. **pre-commit lint gate** — `~/.claude/bin/precommit-claude-hook`. A single
   script that runs the pre-commit framework against the repo's
   `.pre-commit-config.yaml` on the `git commit` / `git push` commands Claude
   makes via its Bash tool, **blocking** on failure with `exit 2` (the only
   PreToolUse exit code that both stops the tool call and feeds stderr back to
   Claude — `exit 1` and other non-zero codes are non-blocking). 120s timeout.

   This is the global replacement for the commit/push-stage hooks that
   `init.templatedir` git-templates used to install per-repo — part of the
   vanilla-git migration that removed those templates.

   Two stages:
   - `git commit` → `--hook-stage pre-commit` on the **staged delta** (fast;
     correct commit-stage semantics). Falls back to `--all-files` for
     `git commit -a`/`--all`, where git stages files *after* the hook fires.
     A `git add` earlier in the same command is the same situation, but is
     deliberately **not** widened to `--all-files` (that would turn a
     commit-stage check into a whole-tree one); a block there instead ends with
     a note that the staged set was read before the command ran, so the fix is
     to stage in a separate call (#696).
   - `git push` → `--hook-stage pre-push --all-files` (whole-tree backstop
     before CI; also covers manual / `--no-verify` commits the commit stage
     never saw).

   **Silent on success:** output is captured and emitted only on failure, so
   passing checks add nothing to the transcript or to context. Fast-exits
   (no-op) when: the command isn't a `git commit`/`git push`, `--no-verify`/`-n`
   is present, no `.pre-commit-config.yaml` exists, or `pre-commit` isn't
   installed. Only governs commands Claude runs via its Bash tool — manual
   terminal commits/pushes are CI-backed.

### SessionStart, Stop, UserPromptSubmit, UserPromptExpansion, PreToolUse (Skill) and PostToolUse (set_thread_resolved): `agent-telemetry-claude-hook`

Six entries that drive the telemetry helper (issues 431, 625, 788 and
970 in agentic-coding-config).

1. **SessionStart** (`agent-telemetry-claude-hook session-start`), beside
   `session-cache-verdict`. Records the session marker into the spool, then
   ships. Hooks matching one event run side by side with no ordering guarantee,
   so it cannot assume the marker is written yet: it waits for it (up to five
   seconds) in a **detached** subshell, so the session never waits on telemetry.
   Prints nothing, because a SessionStart hook's stdout reaches the agent's
   context.
2. **Stop**, throttled to once per five minutes by a timestamp file (Stop fires
   after every turn). Ships the spool and, in a container, uploads the
   transcript tail, both detached. The transcript path comes from
   `transcript_path` in the hook payload, which is why the Claude-specific
   parsing lives in a wrapper and the helper itself stays vendor-neutral.

   **No transcript upload on a workstation** (#903). A container's disk is
   reclaimed with it, so the upload is the only copy; a workstation's
   transcript survives on disk, so uploading it would only buy a single store.
   The bootstrap manifest tells the two apart, as it does for
   `session-cache-verdict`. `AGENT_TELEMETRY_TRANSCRIPTS=1` in the environment
   opts a machine in, and `=0` opts a container out.

   It also records a `hook stop` event on **every** turn, unthrottled, and on
   the throttled path a `session shape` snapshot before the ship (#625).
   **PostToolUse, matcher `mcp__hearthbot__set_thread_resolved`**
   (`agent-telemetry-claude-hook resolve`) runs the same flush, unthrottled, and
   records a `hook resolve` event. A Claude Code Projects thread calls that tool
   as its last act, and its container is reclaimed soon after, so without this
   the transcript since the last throttled Stop is never uploaded. The matcher
   names one tool exactly; nothing else in a session calls it, and on a
   surface without Projects it never fires.
3. **UserPromptSubmit** (`agent-telemetry-claude-hook prompt-submit`) records
   one `hook prompt-submit` event, detached. With `hook stop` it is the raw
   material for "was someone watching?": a prompt soon after a Stop marks that
   stretch as watched. That verdict is computed offline from the timestamps,
   never in the session. Prints nothing, because this hook's stdout is added
   to the prompt's context.
4. **PreToolUse, matcher `Skill`** and
5. **UserPromptExpansion**, both `agent-telemetry-claude-hook skill`. Each
   records one `skill invoke` event carrying two fields: `skill`, the skill's
   name, and `via`, which is `tool` when the model called the Skill tool and
   `slash` when someone typed `/name`. They are two entries because they are two
   paths: a typed command expands into the prompt and never reaches
   `PreToolUse`, so the Skill matcher alone would miss every skill a person
   starts by hand.

   **Why a hook at all.** Claude Code's own `skill_activated` event names
   built-in skills but reports every user-defined one as `custom_skill` unless
   `OTEL_LOG_TOOL_DETAILS=1`, and that switch also logs every tool's parameters
   and input. This estate's skills are user-defined, so the hook is how their
   names are recorded with that switch left off.

   **What it does not record.** It reads `tool_input.skill` (or `command_name`)
   and nothing else: not the skill's arguments, not the prompt, not the working
   directory. A name with a character outside the helper's value charset
   (`A-Za-z0-9._:/@+,#=-`), or longer than 120 characters, is recorded as the
   literal `invalid` rather than cleaned up, so text passed off as a skill name
   leaves nothing of itself behind. `UserPromptExpansion` also fires for custom
   slash commands, so a command's name is recorded the same way; an MCP prompt
   is not.

   **It cannot hold up a skill.** Inline it reads stdin and runs one `jq`; the
   helper call is detached, so a slow or hung helper costs the Skill call
   nothing. It prints nothing, because a `PreToolUse` hook's stdout is read as
   a decision about the tool call, and it exits 0 on every path, including no
   `jq`, an empty payload and a payload it cannot parse.

The SessionStart entry also puts the toolchain shims (`~/.claude/bin/shims/`,
made by the cloud bootstrap) ahead on the Bash tool's `PATH`, by appending to
`CLAUDE_ENV_FILE`. That is how a hook changes the agent's environment without
a second SessionStart entry or a `PATH` in `env`, which cannot reference the
inherited value. No shims directory, no line: laptops are unaffected.

Every hook passes the payload's `session_id` to the helper as
`AGENT_TELEMETRY_SESSION_ID`, which wins over the session marker's. The marker
holds one id per home directory: in a container that is the one session, but on
a workstation running two sessions at once it is whichever started last, and
records would be filed under the wrong one. Records written by hand from the
Bash tool (skill step records, `session-end`) still read the marker, and carry
that ambiguity.

All exit 0 unconditionally: instrumentation must never be why a session fails
to start, a turn fails to end or a skill fails to run. With no `TELEMETRY_INGEST_URL` they spool and
do nothing else, so wiring them before the ingest exists is safe. 5 s timeouts,
because nothing they do inline is slow.

### SessionStart: `wsl-mnt-guard-claude-hook`

The third `SessionStart` hook, and the only one that prints. On WSL the Windows
host is mounted at `/mnt/<drive>`, and the WSL profile's policy is that an agent
works only on the distro's own filesystem (#569). A session whose `cwd` is under
`/mnt/<drive>` gets one line of context saying so, and asking it to check with
the user before working there. Printing is the point here: a `SessionStart`
hook's stdout is how a fact reaches the agent before its first turn.

**A no-op off WSL**, so it ships in this one shared file. It reads
`/proc/version` before anything else and exits 0 unless the kernel is
Microsoft's. macOS has no `/proc`, and a cloud sandbox's kernel is not
Microsoft's, so both pay a process spawn and print nothing.

Fail-open and exit 0 unconditionally, following `credguard-claude-hook`: no
`jq`, a payload it cannot parse, or no `cwd` prints nothing. It is a
guardrail, not a security boundary. It advises once at the start and does not
stop a later `cd /mnt/c` or a write there.

**A `PreToolUse` block on `Write|Edit` under `/mnt/<drive>` is not wired.** It
would catch work drifting there mid-session, but it would also block a write the
user asked for, so it needs a session override to be livable. That decision
belongs on #569. `SessionStart` alone is the minimum the issue sets.

### SessionStart: `toolchain-start --hook`

The fifth `SessionStart` hook (#631). It starts the deferred toolchain install
in a container bootstrapped with `--toolchain=background`: the pre-commit
toolchain and its hook-environment warm, which ADR-0021's 2026-11-10 amendment
moves out of the setup phase, because a rebuild's setup is watched and the
toolchain is first needed minutes later.

It launches the bootstrap again at the same resolved sha, as `--toolchain=run`,
with `setsid nohup`, and returns at once. The install writes its own manifest
and state file under `~/.agents/toolchain/`. The global git hook and the shims
wait on that state, and the same helper restarts a run whose process died, so a
reaped install is restarted rather than waited on forever.

**A no-op wherever nothing was deferred.** It does nothing unless
`~/.agents/toolchain/args` exists, which only a background-mode bootstrap
writes. So it ships in this one shared file and is silent on workstations and
eager-mode containers. It prints nothing and exits 0 unconditionally, and the
5 s timeout is generous for a launcher that forks and returns.

### SessionStart: `dockerd-start-claude-hook`

The fourth `SessionStart` hook (#683). A Claude Code cloud sandbox ships
`dockerd`, `containerd` and `runc` but starts no daemon, so `docker info` fails
until something starts one. This starts `dockerd` once per session and again
after a resume, because the process does not survive a worker restart while
`/var/lib/docker` (images and build cache) does.

It writes `/etc/docker/daemon.json` with a `mirror.gcr.io` registry mirror only
when no `daemon.json` exists: Docker Hub answers 429 to the sandbox's shared
egress IP on anonymous pulls, and the mirror is what makes base images pull. The
daemon is started with `setsid nohup` from the hook's own environment, so it
inherits `HTTPS_PROXY` and image pulls and `ADD <url>` go through the agent
proxy. It waits up to 10 s for the socket, hence the 20 s timeout.

**A no-op off a cloud sandbox**, so it ships in this one shared file: it exits 0
unless `CLAUDE_CODE_REMOTE=true`, the user is root, and both `dockerd` and
`docker` are on `PATH`. A daemon that already answers `docker info` is left
alone, which is what makes it idempotent. It prints nothing and exits 0
unconditionally: a session must not fail to start over a daemon.

The bootstrap delivers it under `--with-hooks`, not from the setup script,
because a hook-started daemon is proven to survive the hook and a resume
(#683), where one started during the setup phase is not.

### PostToolUse (Write|Edit)

1. **terraform fmt** — Auto-formats `.tf` files after every Write or Edit.
   Parses the file path from hook stdin JSON via `jq`, skips non-`.tf` files.

2. **terraform validate** — Validates the module directory after `.tf` file
   changes. Only runs if `.terraform/` exists in the file's directory
   (i.e., `terraform init` has been run). 30s timeout.

Both are written in POSIX `sh` (`case`, not `[[ ]]`) and lead with
`command -v terraform || exit 0`. The bash-only test was fine on a workstation
and silently never matched under `dash`, which is what a Linux sandbox is
likely to run these with; the `command -v` guard keeps a sandbox that edits a
`.tf` file from emitting "terraform: not found" on every Write.

### One set of hooks, two surfaces, one declaration

This block is the only declaration of the hooks above, and both surfaces read it:

- **workstation** — chezmoi deploys this file to `~/.claude/settings.json`
- **cloud sandbox** — `cloud/bootstrap.sh --with-hooks` fetches *this* file and
  merges its `.hooks` into the container's `~/.claude/settings.json`, rather
  than restating the wiring in the script where it would drift

Both spell the commands `~/.claude/bin/<hook>`, and both install the scripts
there, so one source serves both.

It was declared twice until #312. `home/hooks/hooks.json` carried a plugin copy,
and because Claude Code runs every matching hook from every source, a machine in
a plugin-enabled repo had both live at once — `precommit-claude-hook` running
pre-commit twice on every commit is up to 120s of duplicated work on the hottest
path there is. The three script hooks therefore went through
`bin/plugin-hook-dispatch`, which stood down when `~/.claude/bin/<hook>` existed
so the chezmoi copy won wherever it was deployed. The two terraform hooks are
inline commands with no dispatcher and did run twice where both channels were
live — accepted at the time, since `fmt` is idempotent and instant and
`validate` re-reads an already-initialised module. With the plugin withdrawn
there is one copy, and the dispatcher went with it.

`prchecks-wait-claude-hook` still resolves its wrapper as
`$(dirname "$0")/gh-pr-checks-wait` rather than at a fixed `~/.claude/bin` path.
That was what let one file serve both channels; it now simply keeps the hook
working from wherever it was installed, which is what the sandbox needs.

## Telemetry exporter: `env` and `otelHeadersHelper`

```json
"env": {
  "OTEL_METRICS_EXPORTER": "otlp",
  "OTEL_LOGS_EXPORTER": "otlp",
  "OTEL_EXPORTER_OTLP_PROTOCOL": "http/protobuf",
  "OTEL_METRIC_EXPORT_INTERVAL": "30000",
  "OTEL_LOGS_EXPORT_INTERVAL": "5000"
},
"otelHeadersHelper": "~/.claude/bin/agent-telemetry-otel-headers"
```

Claude Code's own OpenTelemetry export from a workstation, to the same ingest as
the cloud sessions (#903; ADR 026 in the private infrastructure repository).
The values are the cloud table's (`cloud/README.md`, "Exporter configuration"),
checked against the [monitoring docs](https://code.claude.com/docs/en/monitoring-usage)
on 2026-12-01; the reasons for each are there. The workstation enrolment steps
are [`docs/runbooks/workstation-telemetry.md`](https://github.com/pmgledhill102/agentic-coding-config/blob/main/docs/runbooks/workstation-telemetry.md).

**Two variables are deliberately not here**, and both come from the
workstation's enrolment, in the shell's environment:

- `CLAUDE_CODE_ENABLE_TELEMETRY=1`, the switch. With it absent the variables
  above do nothing and the helper never runs, so a machine that has not been
  enrolled is exactly as it was: no export, and no "otelHeadersHelper failed"
  warning in every session. Settings `env` cannot be conditional, and the
  shell can (`[ -r key ] && export …`).
- `OTEL_EXPORTER_OTLP_ENDPOINT`, the ingest's URL. This file is published, and
  the URL is in no published file. `env` values are copied as written, with no
  expansion and no way to read a file, so the URL cannot be pointed at
  `~/.config/claude/telemetry/url` from here.

A process variable is only overridden by `env` when `env` sets the same name,
so the two shell exports pass through untouched. The consequence of that
route: a session launched other than from an enrolled shell (the desktop app,
an editor started from the Dock) has no switch and exports nothing. Its hooks
still spool and ship through `agent-telemetry`, which reads the files directly.

**The key is never in this file.** `otelHeadersHelper` names a script that
prints `{"Authorization":"Bearer <key>"}` from the mode-0600 key file
`~/.config/claude/telemetry/key`, the one `agent-telemetry` also reads. Claude
Code runs it at startup and every 29 minutes, and sends the result only as
export headers, so the key reaches neither argv, `env`, nor a subprocess.
`OTEL_EXPORTER_OTLP_HEADERS`, the cloud route, would put it in every
subprocess's environment. The helper prints nothing and exits 1 when the file
is missing, empty, readable by others, or holds a character a key never has;
Claude Code then exports nothing for that session and says so in `/status`.

Cloud sessions are unaffected: `cloud/bootstrap.sh --with-hooks` merges only
`.hooks` from this file, so a container keeps its environment's own exporter
variables and static header.

**Content opt-ins stay unset**, as in cloud: `OTEL_LOG_USER_PROMPTS`,
`OTEL_LOG_ASSISTANT_RESPONSES`, `OTEL_LOG_TOOL_DETAILS`, `OTEL_LOG_TOOL_CONTENT`,
`OTEL_LOG_RAW_API_BODIES` and `OTEL_LOG_MANAGED_SETTINGS`. Adding one here
would turn it on for every enrolled machine at once.

## Shell for the Bash tool: `env.CLAUDE_CODE_SHELL`

```json
"CLAUDE_CODE_SHELL": "/bin/bash"
```

The Bash tool runs commands in the login shell unless this names another, and
the login shell on every workstation here is zsh. zsh does not word-split an
unquoted variable, so `for h in $HOSTS; do` and `set -- $ARGS` run once with
the joined value, and the failure surfaces somewhere unrelated. Those lines are
correct in bash, so no linter flags them, and ShellCheck does not read zsh at
all. Running the tool in bash removes the difference instead of policing it.
The user's own terminal stays zsh.

`/bin/bash` exists on macOS (bash 3.2), Ubuntu and WSL. The value must be an
absolute path or a name on `PATH`, with no `~`. Where it does not resolve, as
on Windows, Claude Code warns that it is not a valid bash or zsh path and falls
back to its own detection, so nothing breaks.

What changes for the tool: Claude Code builds its environment from
`~/.bashrc` rather than `~/.zshrc`, so zsh functions and aliases are not
defined in its commands. Nothing an agent calls is one: its commands are
scripts in `~/.claude/bin` or on `PATH`. **`PATH` and the other variables come
from the dotfiles' `~/.config/shell/env.sh`**, which `.zshrc` and `.bashrc`
both source, so the terminal and the tool get one environment and there is
nothing to keep in step. A new variable or PATH entry goes there, not in
`.zshrc`; the dotfiles' CI fails if one lands in `.zshrc`. Without that
`.bashrc`, a session started from the desktop app would have no Homebrew on
`PATH`.

Cloud sessions are unaffected: `cloud/bootstrap.sh --with-hooks` merges only
`.hooks` from this file, and a container's shell is already bash.

## Attribution

```json
"attribution": {
  "commit": "Co-Authored-By: Claude <noreply@anthropic.com>",
  "pr": "",
  "sessionUrl": false
}
```

What Claude Code appends to the commits and pull requests it writes.

- `commit` is the whole trailer. The default names the model, and the policy
  allows no model identifier in a pushed artefact, so this is the generic name.
- `pr` is the footer of a pull request body. The empty string hides it: the
  default is a "Generated with Claude Code" line, which says nothing the
  co-author trailer on every commit does not.
- `sessionUrl: false` drops the `Claude-Session` trailer and the session link
  in a pull request body. The link opens only for the account that owns the
  session, so in a public repository it is a dead link to a private place.

The prose rule in `context/fragments/core.md` stays, and says the same thing.
Three surfaces never read this block:

- **Codex and OpenCode** have no such setting.
- **A cloud sandbox** gets only the `hooks` block of this file
  (`cloud/bootstrap.sh` merges nothing else), and its harness states the
  attribution lines in a reminder to the model instead. The rule is what makes
  a session there use the generic trailer.
- **A Claude Code Projects thread** is told to open a pull request body with
  its own "Requested by" lines. Those are separate from this setting and are
  kept.

So the setting makes the workstation default right without the model having to
choose; it does not replace the rule. Where the two disagree, Claude Code lets
an instruction in `CLAUDE.md` win over these lines, so they must be changed
together.

## Notifications: `inputNeededNotifEnabled`

```json
"inputNeededNotifEnabled": true
```

A push to the Claude mobile app when a session stops to wait: a permission
prompt, or a question. Long sessions otherwise sit at a prompt that nobody
knows is there.

Limits, all from the settings reference:

- A local session sends the push **only while Remote Control is connected**.
  A plain terminal session with no Remote Control sends nothing, and the
  terminal's own desktop notification (Ghostty, Kitty and iTerm2 are
  detected) is the only signal there.
- It needs the Claude mobile app, signed in to the same account, with
  notifications allowed.
- The row in `/config` saves the choice to the account, and the account's
  value is what a cloud session follows. This file covers the workstation.

`agentPushNotifEnabled` is deliberately unset. That one lets Claude send a push
whenever it judges something worth saying, which is a second stream to tune
out. Input needed is the one event that always wants a person.

No `Notification` hook either: a hook is for a channel the built-ins do not
reach (an ntfy topic, say), and each such channel is another secret to keep
and another host for the sandbox allowlist.

## StatusLine

Custom status line rendered by [cship](https://github.com/stephenleo/cship)
(v1.4.1, pinned to commit `1e5940e`). Claude Code pipes session JSON to
cship's stdin on every render cycle; cship outputs styled ANSI text for
the TUI status bar.

Config lives at `~/.config/cship.toml`. Usage limits module is disabled
(credential access not needed — `/usage` and the built-in 90% warning
are sufficient).

```json
"statusLine": {
  "type": "command",
  "command": "cship"
}
```

On machines without `cship` installed, Claude Code silently falls back
to the default status line.
