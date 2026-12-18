#!/bin/zsh
# shellcheck shell=bash disable=SC2154 # c_* and _dot_colour_names: theme.zsh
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

  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%sdotfiles%s  last updated %s days ago  %s(dotup)%s\n' \
    "$c_warn" "$c_reset" "$days" "$c_dim" "$c_reset"
}

dotstatus() {
  local "${_dot_colour_names[@]}"
  _dot_colour

  local machine src
  machine="$(chezmoi data | grep machine_type | head -1 | sed 's/.*: *"\(.*\)".*/\1/')"
  src="$(chezmoi source-path)"
  printf '%sMachine type%s: %s\n' "$c_label" "$c_reset" "$machine"
  printf '%sSource path%s:  %s%s%s\n' "$c_label" "$c_reset" "$c_dim" "$src" "$c_reset"

  # The days go yellow at the same threshold as the stale notice at shell start.
  local applied when commit days age_colour=""
  if applied="$(_dotfiles_applied applied)"; then
    when="$(_dotfiles_applied date)"
    commit="$(_dotfiles_applied commit)"
    days=$((($(_dotfiles_now) - applied) / 86400))
    [ "${DOTFILES_STALE_DAYS:-5}" -gt 0 ] 2>/dev/null && [ "$days" -ge "${DOTFILES_STALE_DAYS:-5}" ] \
      && age_colour="$c_warn"
    printf '%sLast applied%s: %s %s(%s days ago)%s, commit %s%s%s\n' "$c_label" "$c_reset" \
      "${when:-unknown}" "$age_colour" "$days" "$c_reset" "$c_dim" "${commit:0:7}" "$c_reset"
  else
    printf "%sLast applied%s: %sunknown (no record yet; run 'chezmoi apply')%s\n" \
      "$c_label" "$c_reset" "$c_warn" "$c_reset"
  fi

  echo ""
  printf '%sPending changes:%s\n' "$c_head" "$c_reset"
  # chezmoi status prints nothing, and succeeds, when there is nothing pending.
  local pending
  pending="$(chezmoi status)"
  if [ -n "$pending" ]; then
    printf '%s\n' "$pending"
  else
    printf '  %s(none)%s\n' "$c_dim" "$c_reset"
  fi
}
