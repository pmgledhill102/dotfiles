#!/bin/zsh
# shellcheck shell=bash
# dot brew: update Homebrew + Brewfile, then any non-brew package managers (rustup)

# Homebrew has no env var to silence these: they're printed unconditionally
# via opoo (stderr) for anyone not in HOMEBREW_DEVELOPER mode, and upstream
# taps (e.g. cirruslabs/homebrew-cli) own the fix, not us. Drop the specific
# warning paragraphs (up to the next blank line); everything else, including
# real errors, passes through untouched. BREWUP_SHOW_WARNINGS=1 disables this.
_brewup_filter_noise() {
  if [ "$BREWUP_SHOW_WARNINGS" = "1" ]; then
    cat
    return
  fi
  awk '
    /^Warning: Calling `.*`.*(is deprecated|is disabled)!/ { skip = 1; next }
    /^Warning: Formulae dependency graph sorting found a circular dependency:/ { skip = 1; next }
    skip && NF == 0 { skip = 0; next }
    skip { next }
    { print }
  '
}

# Casks that ship their own updater declare `auto_updates` upstream, and their
# uninstall stanza names the launchd service that does it — Squirrel's
# "<bundle-id>.ShipIt" for discord, visual-studio-code, chatgpt and friends.
# Homebrew tears that service down as part of an upgrade, probing both the user
# AND the root launchd domain, and the root probe runs under sudo. So the very
# thing that makes these apps self-updating is what makes `brew upgrade --cask`
# stop dead on a password prompt, which defeats the point of dot brew.
#
# Homebrew 6 compares the on-disk app bundle version for these casks, so one
# that has already self-updated is skipped silently; it's the ones you haven't
# launched in a while that hit the sudo path. Upgrading those is redundant as
# well as blocking — the app updates itself next time it starts. Leave them be.
# BREWUP_UPGRADE_SELF_UPDATING=1 upgrades them anyway.
_brewup_upgrade_casks() {
  local outdated wanted skipped cask
  # Errors are suppressed rather than handled: --cask is a no-op on Linux.
  outdated=$(brew outdated --cask --quiet 2>/dev/null)
  [ -n "$outdated" ] || return 0

  wanted=""
  skipped=""
  while IFS= read -r cask; do
    [ -n "$cask" ] || continue
    if [ "$BREWUP_UPGRADE_SELF_UPDATING" != "1" ] &&
      brew info --cask --json=v2 "$cask" 2>/dev/null |
      grep -qE '"auto_updates":[[:space:]]*true'; then
      skipped="${skipped:+$skipped }$cask"
    else
      wanted="${wanted:+$wanted }$cask"
    fi
  done <<<"$outdated"

  if [ -n "$skipped" ]; then
    echo "Self-updating casks left to their own updaters: $skipped"
  fi

  # xargs, not an unquoted splat: zsh doesn't word-split unquoted parameters,
  # and ${=wanted} would be zsh-only syntax in a shellcheck-as-bash file. Cask
  # tokens never contain whitespace, so splitting on it is safe. Guarded on
  # non-empty because bare `xargs brew upgrade --cask` would upgrade the lot.
  if [ -n "$wanted" ]; then
    printf '%s\n' "$wanted" |
      HOMEBREW_NO_ASK=1 xargs brew upgrade --cask 2> >(_brewup_filter_noise >&2)
  fi
}

_dot_cmd_brew() {
  case "${1:-}" in
    -h | --help)
      echo "usage: dot brew"
      echo "brew update, install what the Brewfile lists, then upgrade, then rustup update."
      echo "Casks that update themselves are left alone; BREWUP_UPGRADE_SELF_UPDATING=1"
      echo "upgrades them too. BREWUP_SKIP_RUST=1 skips rustup."
      return 0
      ;;
    "") ;;
    *)
      echo "dot brew: unknown option: $1 (try dot help brew)" >&2
      return 2
      ;;
  esac
  if ! command -v brew >/dev/null 2>&1; then
    _dot_error "Homebrew is not installed."
    return 1
  fi

  _dot_step "Updating Homebrew..."
  brew update 2> >(_brewup_filter_noise >&2)

  local brewfile="$HOME/Brewfile"
  if [ -f "$brewfile" ]; then
    # Homebrew 6 refuses non-official-tap formulae/casks unless trusted via
    # 'brew trust'. Taps declared in the Brewfile are trusted by definition.
    # Guarded for older brews without the 'trust' command.
    if brew trust --help >/dev/null 2>&1; then
      grep '^tap "' "$brewfile" | awk -F'"' '{print $2}' | while read -r tap_name; do
        brew trust --tap "$tap_name" || true
      done
    fi
    echo
    _dot_step "Installing packages from Brewfile..."
    # HOMEBREW_NO_ASK=1: Homebrew 6 defaults to ask-mode confirmation prompts;
    # dot brew's whole point is unattended install/upgrade.
    # No HOMEBREW_BUNDLE_JOBS here: Homebrew removed the parallel bundle
    # installer in Homebrew/brew#23659 (6.0.18–6.0.22), so the lock races that
    # forced the sequential pin (dotfiles#368) can't happen; the variable is
    # ignored and download parallelism is now HOMEBREW_DOWNLOAD_CONCURRENCY.
    # --no-upgrade: this pass installs what's missing, nothing more. Upgrades
    # all happen below, where casks can be filtered — see dotfiles#393.
    HOMEBREW_NO_ASK=1 brew bundle install --no-upgrade --file "$brewfile" 2> >(_brewup_filter_noise >&2)
  else
    _dot_warn "Brewfile not found at $brewfile"
  fi

  echo
  _dot_step "Upgrading installed packages..."
  HOMEBREW_NO_ASK=1 brew upgrade --formula 2> >(_brewup_filter_noise >&2)
  _brewup_upgrade_casks

  # Rust isn't in the Brewfile (rustup manages its own toolchain channel),
  # but it IS a package-manager update, which is dot brew's remit. Belongs
  # here, not in dot up.
  if command -v rustup >/dev/null 2>&1; then
    if [ "$BREWUP_SKIP_RUST" = "1" ]; then
      echo
      _dot_step "Skipping Rust toolchain update (BREWUP_SKIP_RUST=1)"
    else
      echo
      _dot_step "Updating Rust toolchain..."
      # Pre-clean rustup's scratch dirs to avoid hours-long per-file cleanup
      # walks on EDR/AV-scanned machines. rustup recreates them as needed.
      rm -rf "$HOME/.rustup/tmp" "$HOME/.rustup/downloads"
      rustup update
    fi
  fi

  echo
  _dot_done "Packages up to date."
}
