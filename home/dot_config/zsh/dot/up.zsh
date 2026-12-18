#!/bin/zsh
# shellcheck shell=bash disable=SC2154 # c_* and _dot_colour_names: theme.zsh
# dot up: update the dotfiles and plugins; --all then runs dot brew

_dot_cmd_up() {
  local candidate=0 all=0 arg
  for arg in "$@"; do
    case "$arg" in
      --candidate) candidate=1 ;;
      --all) all=1 ;;
      -h | --help)
        echo "usage: dot up [--candidate] [--all]"
        echo "Pulls and applies the dotfiles, then updates Oh My Zsh and plugins."
        echo "--candidate installs the newest published version before the install"
        echo "test has passed it. The next plain dot up goes back to main."
        echo "--all then runs dot brew, where Homebrew is installed. A plain dot up"
        echo "never installs or upgrades packages."
        return 0
        ;;
      *)
        echo "dot up: unknown option: $arg (try dot help up)" >&2
        return 2
        ;;
    esac
  done

  _dotup_banner
  _dot_step "Updating dotfiles..."

  # Which branch the source clone follows. chezmoi update pulls whatever
  # branch is checked out, so choosing the branch here is all --candidate
  # needs; the pull and apply below are the same either way.
  local src
  src="$(chezmoi source-path 2>/dev/null)"
  if [ "$candidate" -eq 1 ]; then
    _dotup_follow_candidate "$src" || return 1
  else
    _dotup_follow_main "$src" || return 1
  fi
  # --init regenerates ~/.config/chezmoi/chezmoi.toml from .chezmoi.toml.tmpl
  # before applying, so a pull that changes the config template (a new
  # [data.*] key, a package-list edit) applies once, with the fresh config.
  # It is non-interactive: promptChoiceOnce reuses the stored machine_type.
  # This replaces a detect-the-warning-then-re-apply recovery, which ran every
  # changed script twice and gave a failed run_once a second, surprising go
  # (#461).
  # --refresh-externals forces chezmoi externals (e.g. agentic-coding-config
  # mounted at ~/.claude/) to re-fetch, bypassing their refreshPeriod. Cheap
  # for small repos and the user is always online during dot up, so the
  # always-latest semantics are worth the extra ~1s.
  # No -v: verbose mode prints the full unified diff of every changed file,
  # which buries the run in noise on each dot up. Without it, chezmoi applies
  # quietly and git's own pull summary still reports what came in.
  # The commit applied before this run, from the record the last apply left
  # (see status.zsh), so the run can end by saying what came in.
  local before="" after=""
  typeset -f _dotfiles_applied >/dev/null && before="$(_dotfiles_applied commit)"

  # chezmoi's external-download progress bar, and its terminal-background
  # query, switch the terminal to raw mode and, when the download wins a race
  # with the bar's start-up, exit without switching back. Everything printed
  # after that staircases: a bare newline no longer returns to column 0. So
  # save the terminal settings first and put them back afterwards, whatever
  # chezmoi did. Only when stdin is a terminal: stty fails on a pipe.
  local tty_state=""
  [ -t 0 ] && tty_state="$(stty -g 2>/dev/null)"

  local applied_rc=0
  # shellcheck disable=SC2209  # PAGER=cat is an env prefix, not an assignment
  PAGER=cat chezmoi update --init --refresh-externals || applied_rc=$?

  [ -n "$tty_state" ] && stty "$tty_state" 2>/dev/null
  # The same early exit leaves the cursor hidden: the bar hides it while it
  # draws. That lives in the terminal, not the tty, so stty cannot bring it
  # back. Show it again; harmless when it is already showing.
  [ -t 1 ] && printf '\033[?25h'

  typeset -f _dotfiles_applied >/dev/null && after="$(_dotfiles_applied commit)"
  typeset -f _dotversion_number >/dev/null || after=""
  case "$before$after" in
    *unknown* | "") ;;
    *)
      if [ -n "$before" ] && [ -n "$after" ] && [ "$before" != "$after" ]; then
        # Every published commit says "Publish dotfiles", so a log says
        # nothing; the version numbers and a compare link do (status.zsh).
        local url label=""
        [ "$(git -C "$src" symbolic-ref --quiet --short HEAD 2>/dev/null)" = candidate ] \
          && label=" (candidate, not yet through the install test)"
        echo
        _dot_step "dotfiles $(_dotversion_number "$src" "$before") -> $(_dotversion_number "$src" "$after")$label"
        local "${_dot_colour_names[@]}"
        _dot_colour
        url="$(_dotversion_url "$src")" \
          && printf "    %s%s/compare/%s...%s%s\n" "$c_dim" "$url" "${before:0:12}" "${after:0:12}" "$c_reset"
      fi
      ;;
  esac

  if [ -d "$ZSH" ]; then
    echo
    _dot_step "Updating Oh My Zsh..."
    # -v silent: skip OMZ's ASCII-art banner and social-media plugs on success.
    # Errors still surface; our own ==> header announces the section.
    "$ZSH/tools/upgrade.sh" -v silent
  fi

  local plugin_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"
  for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    if [ -d "$plugin_dir/$plugin/.git" ]; then
      echo
      _dot_step "Updating $plugin..."
      git -C "$plugin_dir/$plugin" pull
    fi
  done

  if [ -d "$HOME/.nano/.git" ]; then
    echo
    _dot_step "Updating nano syntax highlighting..."
    git -C "$HOME/.nano" pull
  fi

  if [ "$(uname -s)" = "Linux" ] && ! command -v brew >/dev/null 2>&1 \
     && command -v starship >/dev/null 2>&1; then
    echo
    _dot_step "Updating Starship..."
    # Always target ~/.local/bin: the installer's default /usr/local/bin
    # needs sudo (#446). ~/.local/bin precedes /usr/local/bin on PATH, so
    # this shadows a copy left by an older bootstrap. The sed stops at the
    # installer's per-shell setup instructions, which dot_zshrc already covers.
    mkdir -p "$HOME/.local/bin"
    curl -sS https://starship.rs/install.sh \
      | sh -s -- -y -b "$HOME/.local/bin" \
      | sed '/Please follow the steps/,$d'
    if [ -x /usr/local/bin/starship ]; then
      _dot_note "stale /usr/local/bin/starship is shadowed by ~/.local/bin;"
      echo "      remove it with: sudo rm /usr/local/bin/starship"
    fi
  fi

  echo
  _dot_step "Reloading shell aliases and functions..."
  # shellcheck source=/dev/null
  [ -f "$HOME/.config/zsh/theme.zsh" ] && source "$HOME/.config/zsh/theme.zsh"
  # shellcheck source=/dev/null
  [ -f "$HOME/.config/zsh/aliases.zsh" ] && source "$HOME/.config/zsh/aliases.zsh"
  if [ -d "$HOME/.config/zsh/functions" ]; then
    for f in "$HOME/.config/zsh/functions"/*.zsh; do
      # shellcheck source=/dev/null
      [ -f "$f" ] && source "$f"
    done
  fi

  # --all: packages too, with the Brewfile just pulled. Only after the
  # dotfiles applied, so a failed pull never bundles a stale Brewfile.
  if [ "$all" -eq 1 ]; then
    echo
    if [ "$applied_rc" -ne 0 ]; then
      _dot_warn "The dotfiles did not apply, so dot brew was skipped."
    elif typeset -f _dot_cmd_brew >/dev/null && command -v brew >/dev/null 2>&1; then
      _dot_cmd_brew
    else
      _dot_note "No Homebrew on this machine, so there are no packages to update."
    fi
  fi

  echo
  if [ "$applied_rc" -eq 0 ]; then
    _dot_done "All updates complete."
  else
    _dot_warn "Finished, but chezmoi update failed (exit $applied_rc)."
  fi

  # What there is to run, as plain dot shows it.
  echo
  typeset -f dot >/dev/null && dot
  return "$applied_rc"
}

# The public repository's candidate branch holds the latest publish while the
# install matrix tests it; main moves to it only when every leg passes
# (ADR-0023). Following it skips that wait. Its history only ever
# fast-forwards (a superseded candidate becomes the next one's second parent),
# so the local branch can pull it like main. Its first parent is main, so the
# version number reads as main's next one.
_dotup_git() {
  GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=10 \
    git -C "$_dotup_src" "$@"
}

# _dotup_follow_candidate SRC: check out the candidate in the source clone.
# Returns non-zero, having said why, when it cannot. When main already has the
# candidate, says so and follows main instead.
_dotup_follow_candidate() {
  local _dotup_src="$1" candidate main
  if [ -z "$_dotup_src" ] || ! git -C "$_dotup_src" rev-parse --git-dir >/dev/null 2>&1; then
    echo "dot up: cannot find the chezmoi source clone, so cannot follow the candidate" >&2
    return 1
  fi
  # Explicit refspecs, so a single-branch clone can follow it too.
  if ! _dotup_git fetch --quiet --no-tags origin \
    '+refs/heads/main:refs/remotes/origin/main' \
    '+refs/heads/candidate:refs/remotes/origin/candidate' 2>/dev/null; then
    if _dotup_git fetch --quiet --no-tags origin \
      '+refs/heads/main:refs/remotes/origin/main' 2>/dev/null; then
      echo "No candidate is waiting: main has the latest publish. Following main."
      _dotup_follow_main "$_dotup_src"
      return
    fi
    echo "dot up: could not reach GitHub to fetch the candidate" >&2
    return 1
  fi
  candidate="$(_dotup_git rev-parse --verify --quiet refs/remotes/origin/candidate)"
  main="$(_dotup_git rev-parse --verify --quiet refs/remotes/origin/main)"
  if [ -n "$main" ] && _dotup_git merge-base --is-ancestor "$candidate" "$main" 2>/dev/null; then
    echo "No candidate is waiting: main already has it. Following main."
    _dotup_follow_main "$_dotup_src"
    return
  fi

  # -C moves a local candidate branch left by an earlier run; nothing is ever
  # committed on it. The upstream is set by hand because --track refuses a
  # ref outside a single-branch clone's fetch refspec.
  _dotup_git switch --quiet -C candidate "$candidate" || {
    echo "dot up: could not check out the candidate in $_dotup_src" >&2
    return 1
  }
  _dotup_git config branch.candidate.remote origin
  _dotup_git config branch.candidate.merge refs/heads/candidate

  local published age
  published="$(_dotup_git log -1 --format=%ct "$candidate" 2>/dev/null)"
  age=$(( ($(date +%s) - ${published:-0}) / 60 ))
  printf 'Following the candidate %s, published %s min ago.\n' "${candidate:0:7}" "$age"
  echo "It has not passed the install test yet. The next plain dot up goes back to main."
}

# _dotup_follow_main SRC: leave the candidate for main, if a dot up --candidate
# left the clone there. Any other branch, such as one install.sh was given,
# is left alone.
_dotup_follow_main() {
  local _dotup_src="$1"
  [ -n "$_dotup_src" ] || return 0
  [ "$(git -C "$_dotup_src" symbolic-ref --quiet --short HEAD 2>/dev/null)" = candidate ] || return 0
  git -C "$_dotup_src" switch --quiet main || {
    echo "dot up: could not switch $_dotup_src from the candidate back to main" >&2
    return 1
  }
  echo "Left the candidate: following main again."
}

# Helper: the opening banner, shaded top to bottom from cyan to magenta. Plain
# when theme.zsh's palette is (stdout not a terminal, or NO_COLOR set).
_dotup_banner() {
  local line reset=""
  local colour=1
  local "${_dot_colour_names[@]}"
  set -- 51 45 39 63 99 135 171
  _dot_colour
  [ -n "$c_reset" ] && colour=0 && reset="$c_reset"

  echo
  while IFS= read -r line; do
    if [ "$colour" -eq 0 ]; then
      printf '\033[1;38;5;%sm%s%s\n' "$1" "$line" "$reset"
      shift
    else
      printf '%s\n' "$line"
    fi
  done <<'EOF'
       _       _
    __| | ___ | |_ _   _ _ __
   / _` |/ _ \| __| | | | '_ \
  | (_| | (_) | |_| |_| | |_) |
   \__,_|\___/ \__|\__,_| .__/
                        |_|
EOF
  if [ "$colour" -eq 0 ]; then
    printf '%s%s%s\n\n' "$c_dim" "  dotfiles · plugins · shell" "$reset"
  else
    printf '%s\n\n' "  dotfiles · plugins · shell"
  fi
}
