# Dotfiles

Personal dotfiles managed by [chezmoi](https://www.chezmoi.io/). Provides a
consistent dev environment across macOS, Linux, WSL, and Windows.

> **This repository is public by design** — the bootstrap is a single `curl` on
> a fresh machine, before any credential exists. Nothing here may reference a
> private repository; tooling that operates on one reads it from untracked
> machine config. See
> [ADR-0014](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/adrs/0014-public-repo-no-private-references.md).

## What You Get

One curl command on a fresh machine and you walk away with a tuned shell, a
modern CLI toolkit, your editors and Git already configured, secrets
decrypted, and a Claude Code setup that knows how to scaffold any new
language project — all kept in sync across every machine you own with two
short commands.

### One install, four platforms

Works on **macOS, Ubuntu Linux, WSL, and Windows** from the same
source of truth. Pick a tier at install time (`personal` / `work` /
`minimal`) so a work laptop doesn't get Steam and a minimal VM doesn't get
the full kitchen sink.

### A polished terminal

Zsh + Oh My Zsh with quality-of-life add-ons:

- **`zsh-autosuggestions`** — fish-style as-you-type history suggestions
- **`zsh-syntax-highlighting`** — commands turn green/red before you press
  Enter
- **`colored-man-pages`**, **`extract`** (one command for any archive),
  **`copypath`**, **`copyfile`**. Not `command-not-found`: it made every
  mistyped command wait on a package lookup (about 2s with Homebrew). Run
  `whichpkg <command>` to do that lookup when you want it
- **Starship prompt** with transient-prompt collapse so scrollback stays
  clean
- **fzf** wired for `Ctrl-R` history search and fuzzy file pickers
- **zoxide** so `z proj` jumps to your most-used folder without typing the
  path
- Bitwarden SSH agent auto-wired (on WSL via a relay to the Windows agent,
  [#451](https://github.com/pmgledhill102/dotfiles/issues/451)), telemetry opted out, `~/.zshrc.local`
  escape hatch for per-machine tweaks

### A modern CLI toolkit installed for you

- **Better core tools** — `bat`, `fd`, `ripgrep`, `git-delta`, `jq`/`yq`,
  `fzf`, `zoxide`
- **Git + dev** — `gh`, `lazygit`, `pre-commit`, `gitleaks`, `zizmor`
- **Languages** — Go, .NET, Node and Java through `mise` (ADR-0021), `uv` (Python), Rust
- **Cloud / infra** — `gcloud`, `awscli`, `azure-cli`, `tenv` + `tflint`,
  `checkov`, `trivy`, Docker (Colima on macOS)
- **Personal-tier GUI apps** — VS Code, Ghostty, Bitwarden, Rectangle Pro,
  Chrome, JetBrains Mono Nerd Font, Claude Desktop, and more

### Short, memorable maintenance commands

You don't need to remember chezmoi or brew incantations, or a list of
commands: they are all subcommands of `dot`.

- **`dot`** (or `dot help`) — the dotfiles version applied here, then every
  command and script these dotfiles install, each with its one-line
  description. `dot help <command>` shows one command's options, and
  `dot --version` prints only the version
- **`dot up`** — pull latest dotfiles, update Oh My Zsh + plugins, refresh
  nano syntax, update Starship (Linux without Homebrew), then reload aliases/functions in
  the current shell. `dot up --candidate` takes the newest publish before the
  install test has passed it; the next plain `dot up` goes back to `main`.
  `dot up --all` then runs `dot brew`; a plain `dot up` never touches packages
- **`dot brew`** — macOS and personal Linux: `brew update` + install everything in your Brewfile +
  `brew upgrade` + `rustup update`, in one step. Casks that update
  themselves (`auto_updates`, e.g. Discord, VS Code, Chrome) are left
  alone, so the run never stops on a sudo prompt — set
  `BREWUP_UPGRADE_SELF_UPDATING=1` to upgrade them anyway
- **`cq <question>`** — ask Claude a quick question and get the answer
  rendered through `mdc`, with no quotes needed (`?` and `*` aren't globbed).
  Piped input goes along with it (`git diff | cq review this`), `cq -c`
  follows up the last conversation in this directory and `-m haiku` picks a
  model. Redirected, it writes plain Markdown. Wraps `claude -p`, so it uses
  your Claude subscription; defined only where Claude Code is installed
- **`dot claude`** — interactive Claude Code MCP server setup (GitHub MCP
  wired to your `gh` auth token, Google Developer Knowledge keyed from
  Bitwarden)
- **`dot xcode`** — macOS only: install/update the latest Xcode via
  `xcodes`, point the toolchain at it, and download the iOS platform
  (simulator runtime). Interactive — Apple sign-in can't be automated
- **`dot status`** — the dotfiles version applied here (`v52`: the count
  of published releases, the same on every machine), its commit and when
  it was applied, the latest on GitHub and how many versions behind this
  machine is, a release still in the install test, whether this shell
  started before the last apply, the machine type, the source path, and any
  pending changes. `--offline` skips the fetch. Every successful apply
  records itself in `~/.local/state/dotfiles/applied`; a machine that has
  gone 5 days without one says so once a day when a terminal opens. Set
  `DOTFILES_STALE_DAYS` in `~/.zshrc.local` to change the threshold, or to
  `0` to turn the reminder off
- **`dot guide`** — macOS only: open the shortcut guide for this machine's
  profile in the browser; `dot guide md` shows the Markdown version in the
  terminal, `dot guide git push` (any words) searches it and puts the command
  you pick on the prompt, and `dot guide tip` prints one of its Daily rows.
  The same tip appears above the first prompt of every new terminal, tab and
  split; set `DOTFILES_NO_TIP=1` in `~/.zshrc.local` to turn that off
- **`whichpkg <command>`** — which Homebrew formula or apt package provides
  a command you don't have
- **`gcx use`** — pick the gcloud configuration for **this terminal only**
  (fzf picker, or pass a name); `gcx use --clear` clears it. A terminal
  starts with none, and so does `AWS_PROFILE`; the prompt shows either once
  set, and anything with "prod" in its name gets a red badge. `~/.aws/config`
  is not managed, so no account details are in this repository; keep it
  free of a `[default]` profile so a command in the wrong tab fails
  instead of reaching an account
- **`gcx`** — GCP access on this machine: bare `gcx` shows status and help;
  `gcx login`, `gcx project` (fzf picker, or pass an ID), `gcx use`,
  `gcx admin [MINUTES]`, `gcx logout`
- **`awx`** — AWS access on this machine: `awx admin [MINUTES]` opens a
  break-glass admin shell that signs itself out at the time limit (default 30
  minutes). `gcx admin` inside it, or the other way round, adds the other login
  to the same shell, with one timer. `awx everyday` signs in to Identity Center,
  read-only, and opens a browser only when signed out; `awx drop everyday`
  signs out. `awx sandbox` signs in to the capped project, and `awx use`
  switches this terminal to a profile (fzf picker, or pass a name; `--clear`
  goes back to none). `awx drop` signs out of a profile or `--all`. `awx status`
  shows who this terminal is and what is signed in, and `awx account` lists your
  profiles. Bare `awx` shows the overview
- **Graphviz** — its program is also called `dot`. If it is installed, a
  call shaped like one of its own (`dot -Tsvg graph.dot`, a file name, or a
  graph piped in) passes straight through to it, and programs and scripts
  never see the shell function at all

### Quick-capture project notes

- **`note "anything"`** (alias **`n`**) — append a timestamped bullet to
  `~/notes/<project>.md`, where project is the git repo basename (or cwd
  basename outside a repo). No args → print the current project's notes.
- **`note -e`** — open the current project's notes file in `$EDITOR`
- **`notes`** — list all note files across projects
- **`notes grep <pattern>`** (or just `notes <pattern>`) —
  case-insensitive search across every project's notes

### Rendered markdown in the terminal

`bat` is a syntax highlighter, not a renderer — it prints markdown bytes as
they arrive, so a table piped out of a CLI tool stays ragged. `mdcat` computes
column widths at render time and aligns the table whatever the source looks
like.

- **`mytool | mdc`** — the main use: render whatever a tool just printed
- **`mdc file.md`** — same function, with a filename
- **`mdcp file.md`** — through a pager, for long documents (inline images
  degrade to plain ANSI, since pagers swallow the graphics escapes)

Wrapping follows the window when a terminal is attached, and is disabled
entirely when redirected, so `mdc file.md > out.txt` doesn't bake the current
width into the file. Static preferences live in `~/.config/mdcat/config.toml`;
`bat` stays the default for source inspection and everything non-markdown.

### A centralised Claude Code setup that follows you everywhere

Every machine gets the same `~/.claude/` config — written in a separate
repo,
[`agentic-coding-config`](https://github.com/pmgledhill102/agentic-coding-config),
published to this repository's `agent/` directory, and mounted into
`~/.claude/` via [chezmoi externals][chezmoi-externals]. One `dot up` pulls
the dotfiles and the agent config and applies both.

- Curated permission allowlist so common dev/build/lint/GitHub commands
  don't prompt every time, but destructive things still do
- Slash commands to bootstrap any project — `/setup-python`, `/setup-go`,
  `/setup-rust`, `/setup-node`, `/setup-typescript`, `/setup-java`,
  `/setup-ruby`, `/setup-php`, `/setup-dotnet`, `/setup-shell`,
  `/setup-markdown`, `/setup-docker`, `/setup-terraform` — each wires
  formatter + linter + type checks + pre-commit hooks consistently
- Repo helpers — `/setup-repo` (branch protection, Dependabot auto-merge),
  `/setup-common` (pre-commit + gitleaks)
- Session helpers — `/end-session`, `/retrospective`
- Auto-fix hooks — Terraform formatted on save, pre-commit enforced before
  `git push`

[chezmoi-externals]: https://www.chezmoi.io/reference/special-files-and-directories/chezmoiexternal-format/

### Secrets handled safely

Secrets live in Bitwarden, never in the repo. A personal machine fetches
what it needs at apply time; nothing encrypted is committed.

### Confidence it works

Every change is installed from scratch on macOS, Ubuntu and Windows before
this repository's `main` moves: it is published to a `candidate` branch
first, and promoted only when every install passes. A broken bootstrap is
caught before it hits your laptop.
`validate-installation.sh` (and `.ps1` for Windows) sanity-checks a fresh
install.

## Quick Start

### macOS / Linux / WSL

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/pmgledhill102/dotfiles/main/install.sh)"
```

### Windows (PowerShell as Administrator)

```powershell
winget install --id twpayne.chezmoi

chezmoi init --apply pmgledhill102
```

This installs chezmoi, packages (Homebrew/apt/winget), shell config (Zsh +
Oh My Zsh or PowerShell), Starship prompt, git-delta, lazygit, VS Code
extensions, JetBrains Mono Nerd Font, and platform-specific defaults.

On Windows the PowerShell profile lives at
`~\.config\powershell\Microsoft.PowerShell_profile.ps1`, as on macOS and
Linux. Windows reads its profiles from `Documents`, so apply appends a short
loader to both `$PROFILE` files: PowerShell 7 and Windows PowerShell 5.1.
Open a new window afterwards to get `dot up` and the other functions. If 5.1
reports that running scripts is disabled, run
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

## First-run extras (optional)

A few one-time bootstrap steps that aren't auto-run on first apply because
they're heavy or workflow-specific.

### Containers (Docker, no Docker Desktop)

The real `docker` CLI with Compose v2 and buildx, on personal and work
machines; minimal gets none
([ADR-0018](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/adrs/0018-docker-via-colima-and-docker-engine.md)).

- **macOS** — the Brewfile installs Colima, which runs the Docker engine in a
  headless VM. It is **off until you start it**, so it costs nothing while you
  are not using Docker:

  ```bash
  colima start    # when you need docker (defaults: 2 CPU, 2 GiB RAM)
  colima stop     # give the memory back
  colima status
  ```

  For a bigger VM, `colima start --cpu 4 --memory 6`; the size persists for
  later starts. On Apple Silicon, `--vm-type vz --vz-rosetta` runs x86 images
  fast.
- **Ubuntu / WSL** — Docker Engine from Docker's apt repo, native, no VM. The
  install adds you to the `docker` group; log out and back in to use `docker`
  without sudo.

```bash
docker run --rm hello-world   # verify
docker compose version
```

### Self-hosted CI runner VM (macOS only)

Self-hosted GitHub Actions runners for macOS builds live in a
[Tart](https://tart.run) VM rather than on your own user account, so CI never
runs as you with your keychain and session. `tart` comes from the Brewfile. Set
`CI_VM_REPO` in `~/.config/ci-vm.conf` (untracked — this repo is public), then
build the VM once:

```bash
ci-vm-build     # ~66 GB image pull, then registers the runner. Idempotent.
```

Day to day it's two commands:

```bash
ci-vm-up        # before opening a PR or shipping — jobs queue while it's down
ci-vm-down      # when done; refuses while a job is running
```

`ci-vm-destroy` deregisters the runner and deletes the VM. Full detail,
configuration and troubleshooting in
[docs/ci-runner-vm.md](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/ci-runner-vm.md).

## Per-Platform Reference

| | macOS | Linux / WSL | Windows |
| --- | --- | --- | --- |
| Shell | Zsh + Oh My Zsh | Zsh + Oh My Zsh | PowerShell Core |
| Terminal | Ghostty | (host terminal) | Windows Terminal |
| Package source | `Brewfile` | `apt` package list | `winget` JSON |
| Platform tweaks | Developer defaults | — | Long Paths + Developer Mode |

## Machine Types

During `chezmoi init` you choose a machine type that controls which packages
are installed:

| Type | Brew formulas | Brew casks | Description |
| --- | --- | --- | --- |
| `personal` | Full (cloud CLIs, runtimes, build tools) | All GUI apps | Full dev workstation |
| `work` | Core CLI + key runtimes | Font, Ghostty, Rectangle Pro | Work essentials |
| `minimal` | Core CLI only | None | Headless / CI server |

The Claude Code config mounted at `~/.claude/` is **`personal` only** — it
carries a personal GitHub workflow that doesn't belong on a work machine, and
the Claude binaries are personal-tier anyway. A machine switched away from
`personal` has that config removed on the next apply.

To change later, edit `machine_type` in `~/.config/chezmoi/chezmoi.toml` and
run `chezmoi apply`.

## Usage

### Daily helpers

```bash
dot                   # Version, then every command and script, with descriptions
dot up                # Pull latest dotfiles + update OMZ, plugins, Starship
dot up --candidate    # The same, from the publish still in the install test
dot up --all          # dot up, then dot brew
dot brew              # brew update + install Brewfile + brew upgrade + rustup update
dot claude            # Interactive Claude Code MCP server setup
dot xcode             # macOS: install/select latest Xcode via xcodes
dot status            # Version, latest on GitHub, machine, last applied, pending changes
dot guide             # macOS: open the shortcut guide (dot guide md: in the terminal)
dot guide git push    # macOS: search the guide; a command you pick lands on the prompt
dot guide tip         # macOS: one Daily shortcut, as shown when a terminal opens
cq what is a bloom filter?  # Quick Claude question, answer rendered (-c follows up)
whichpkg htop         # Which brew formula / apt package provides a command
```

### Quick-capture notes

```bash
note "fixed the auth bug"   # Append a timestamped bullet to ~/notes/<project>.md
n "another shorthand"        # 'n' is an alias for 'note'
note                          # Print the current project's notes
note -e                       # Open the current project's notes in $EDITOR
notes                         # List all note files
notes grep <pattern>          # Search across every project's notes
notes <pattern>               # Shorthand for 'notes grep'
```

### Rendered markdown

```bash
mytool | mdc                  # Render piped markdown, tables aligned to the window
mdc file.md                   # Same, from a file
mdc file.md > out.txt         # Redirected: wrapping disabled entirely
mdcp file.md                  # Render through a pager (no inline images)
```

### Machine-local overrides

`~/.zshrc.local` is sourced last by `.zshrc` and isn't managed by chezmoi,
so per-machine tweaks go there. For example, to put a red badge at the
start of the prompt on a server:

```sh
export MACHINE_LABEL="BUILD SERVER"
```

With `MACHINE_LABEL` unset, the prompt is unchanged. PowerShell reads the
same `starship.toml`, so `$env:MACHINE_LABEL = "BUILD SERVER"` in your
profile does the same there.

### Direct chezmoi commands

```bash
chezmoi diff          # Preview pending changes
chezmoi apply -v      # Apply changes
chezmoi edit ~/.zshrc # Edit a managed file
chezmoi add ~/.foo    # Start managing a new file
```

### Package management

```bash
# macOS — packages auto-install when Brewfile changes
brew bundle

# Linux — apt packages live under [data.packages.apt] in
# home/.chezmoi.toml.tmpl; the rendered ~/.config/ubuntu_pkglist
# regenerates from it, and changes auto-install on the next apply.
chezmoi init --apply

# npm CLIs — declared under [data.packages.npm] in
# home/.chezmoi.toml.tmpl. They render into ~/.config/mise/config.toml as
# "npm:" tools, and run_onchange_after_install-mise-tools runs
# `mise install` whenever the list or the config changes (ADR-0021).
```

### Release-age cooldown

mise, npm and uv skip any version published in the last **7 days**, so a
malicious release that is caught and pulled within a week never reaches
these machines. It applies when a tool asks for "latest" or a range; an
exact version or a lockfile entry is installed as written. Homebrew has no
equivalent, so brew-installed tools are not covered.

To take an urgent fix sooner, lift it for one command:

```bash
MISE_MINIMUM_RELEASE_AGE=0s mise upgrade node
npm install --min-release-age=0 some-package
env -u UV_EXCLUDE_NEWER uv tool upgrade some-tool
```

## Secret Management

Bitwarden is the only secret store. Nothing secret is committed here, in
plaintext or encrypted.

On a personal machine, the first interactive `chezmoi apply` offers to fetch
development secrets: it unlocks the Bitwarden CLI and writes the notes of the
item named `dotfiles-secrets` to `~/.secrets` at mode 0600. The file is never
managed by chezmoi. Work and minimal machines skip this.

To add or rotate a value, edit that item in Bitwarden, then delete
`~/.secrets` and run `chezmoi state delete-bucket --bucket=scriptState`
followed by `chezmoi apply`, or edit `~/.secrets` by hand to match.

### Claude Code telemetry (personal machines)

Each personal workstation can hold its own telemetry write key. On apply,
`run_after_setup-claude-telemetry.sh` looks for a Bitwarden Login item named
`claude-telemetry workstation-<host>`, where `<host>` is the Mac's
`scutil --get LocalHostName` (elsewhere `hostname -s`), lowercased with
anything outside `a-z0-9-` replaced by `-`, plus `-wsl` on WSL so it never
shares a key with Windows on the same PC. Its password is the key and its first URI is the ingest's base URL; the script writes them to
`~/.config/claude/telemetry/{key,url}` at mode 0600, and `~/.config/shell/env.sh` then exports
`CLAUDE_CODE_ENABLE_TELEMETRY` and `OTEL_EXPORTER_OTLP_ENDPOINT`. It fetches
only from an interactive `chezmoi apply`, and only until the files exist. A
machine without the item is simply not enrolled.

## Platform Support

Every supported surface gets a tier, so "does this work on X" has an answer
with a commitment attached rather than a yes/no. The matrix these tiers come
from is under discussion in
[agentic-coding-config#353](https://github.com/pmgledhill102/agentic-coding-config/issues/353);
this table is the current state of play, and the link becomes an ADR reference
once that lands.

| Surface | Tier | What this repo delivers | Agent config |
| --- | --- | --- | --- |
| macOS (Sonoma+), personal | **primary** | everything — Brewfile, defaults, Ghostty, dot xcode | full |
| macOS, work | supported | `work` tier | none |
| Ubuntu 22.04+ / WSL | supported | packages and shell; no GUI applications. Personal tier runs Homebrew and the Brewfile ([ADR-0017](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/adrs/0017-homebrew-on-personal-linux.md)); work and minimal use apt | pending the OS/persistence split upstream |
| Cloud sandbox (Ubuntu, ephemeral) | supported | `minimal`, scriptable without chezmoi | via agentic-coding-config's bootstrap |
| Windows 10/11 (PowerShell) | **best-effort** | WinGet packages, PowerShell profile, Windows Terminal | pending an `env-windows` profile ([a-c-c#417](https://github.com/pmgledhill102/agentic-coding-config/issues/417)) |

- **primary** — fixed now, from wherever the user is; every new capability
  lands here first
- **supported** — CI-tested; defects queued alongside primary work; narrower
  scope by design
- **best-effort** — install stays CI-tested so it does not rot; defects fixed
  opportunistically at that machine, with no queue position. Issues carry
  `surface: windows-desktop`

Note on the Windows row: the machine currently receives the macOS agent
profile, which is a composition gap upstream rather than a delivery bug here.
Gating the external off Windows was considered and rejected — it would strip
20 skills, 12 `bin/` scripts and the hook wiring from a machine that uses them
daily.

## Documentation

- [CONTRIBUTING.md](https://github.com/pmgledhill102/dotfiles-private/blob/main/CONTRIBUTING.md) — development workflow and code style
- [docs/TESTING.md](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/TESTING.md) — CI pipeline and validation scripts
- [docs/ci-runner-vm.md](https://github.com/pmgledhill102/dotfiles-private/blob/main/docs/ci-runner-vm.md) — self-hosted Actions runner in a Tart VM
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — common issues and fixes

## License

Personal configuration. Feel free to fork and adapt for your own use.
