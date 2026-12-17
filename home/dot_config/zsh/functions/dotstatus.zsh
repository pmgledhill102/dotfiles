#!/bin/zsh
# shellcheck shell=bash
# Show dotfiles status: machine type, last applied, pending changes

# Read one value from the record run_after_zz-record-applied.sh writes at the
# end of every successful apply. Pure shell: the stale notice calls this at
# shell start. Prints nothing and returns 1 when there is no record or no key.
_dotfiles_applied() {
  local file="$HOME/.local/state/dotfiles/applied"
  local key val
  [ -r "$file" ] || return 1
  while IFS='=' read -r key val; do
    if [ "$key" = "$1" ]; then
      printf '%s\n' "$val"
      return 0
    fi
  done < "$file"
  return 1
}

# Seconds since the epoch, without a process where zsh can supply it.
_dotfiles_now() {
  zmodload zsh/datetime 2>/dev/null
  if [ -n "${EPOCHSECONDS:-}" ]; then
    printf '%s\n' "$EPOCHSECONDS"
  else
    date +%s
  fi
}

# One line when this machine has not applied its dotfiles for a while, at most
# once a day. Returns 0 only when it printed, so the caller can skip the tip.
# DOTFILES_STALE_DAYS (default 5) sets the threshold; 0 turns the notice off.
_dotfiles_stale_notice() {
  local dir="$HOME/.local/state/dotfiles"
  local limit="${DOTFILES_STALE_DAYS:-5}"
  local applied now days today shown=""

  [ "$limit" -gt 0 ] 2>/dev/null || return 1
  applied="$(_dotfiles_applied applied)" || return 1
  case "$applied" in '' | *[!0-9]*) return 1 ;; esac

  now="$(_dotfiles_now)"
  days=$(((now - applied) / 86400))
  [ "$days" -ge "$limit" ] || return 1

  today=$((now / 86400))
  [ -r "$dir/stale-shown" ] && IFS= read -r shown < "$dir/stale-shown"
  [ "$shown" = "$today" ] && return 1
  printf '%s\n' "$today" 2>/dev/null > "$dir/stale-shown" || return 1

  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    printf '\033[33mdotfiles\033[0m  last updated %s days ago  \033[2m(dotup)\033[0m\n' "$days"
  else
    printf 'dotfiles  last updated %s days ago  (dotup)\n' "$days"
  fi
}

dotstatus() {
  echo "Machine type: $(chezmoi data | grep machine_type | head -1 | sed 's/.*: *"\(.*\)".*/\1/')"
  echo "Source path:  $(chezmoi source-path)"

  local applied when commit days
  if applied="$(_dotfiles_applied applied)"; then
    when="$(_dotfiles_applied date)"
    commit="$(_dotfiles_applied commit)"
    days=$((($(_dotfiles_now) - applied) / 86400))
    echo "Last applied: ${when:-unknown} (${days} days ago), commit ${commit:0:7}"
  else
    echo "Last applied: unknown (no record yet; run 'chezmoi apply')"
  fi

  echo ""
  echo "Pending changes:"
  chezmoi status || echo "  (none)"
}
