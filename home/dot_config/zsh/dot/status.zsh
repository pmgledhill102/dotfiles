#!/bin/zsh
# shellcheck shell=bash disable=SC2154 # c_* and _dot_colour_names: theme.zsh
# dot status: the version applied here, the latest on GitHub, and pending changes

# The version number is the first-parent commit count of the published
# repository's main at a commit. Every machine clones the same history, so
# the same commit is the same number everywhere, and each promotion to main
# moves it up (main only ever fast-forwards). It is computed from the clone,
# not stored, so it needs the full history: a shallow clone reports "v?".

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
  printf '%sdotfiles%s  last updated %s days ago  %s(dot up)%s\n' \
    "$c_warn" "$c_reset" "$days" "$c_dim" "$c_reset"
}

# The commit this shell's start-up files came from: the record as it stood
# when this file was first sourced. dot up re-sources the functions but not
# .zshrc, so a value already set is kept. Read without a process, because this
# runs at every shell start.
if [ -z "${_DOTFILES_SHELL_COMMIT+set}" ]; then
  typeset -g _DOTFILES_SHELL_COMMIT=""
  if [ -r "$HOME/.local/state/dotfiles/applied" ]; then
    while IFS='=' read -r _dv_key _dv_val; do
      [ "$_dv_key" = commit ] && _DOTFILES_SHELL_COMMIT="$_dv_val" && break
    done < "$HOME/.local/state/dotfiles/applied"
    unset _dv_key _dv_val
  fi
fi

# _dotversion_number DIR REV: "v52", or "v?" when it cannot be counted.
_dotversion_number() {
  local n
  if [ "$(git -C "$1" rev-parse --is-shallow-repository 2>/dev/null)" = false ] \
     && n="$(git -C "$1" rev-list --count --first-parent "$2" 2>/dev/null)"; then
    printf 'v%s\n' "$n"
  else
    printf 'v?\n'
  fi
}

# _dotversion_url DIR: the origin remote as an https URL, without .git.
_dotversion_url() {
  local url
  url="$(git -C "$1" remote get-url origin 2>/dev/null)" || return 1
  case "$url" in
    git@*:*) url="https://$(printf '%s' "${url#git@}" | sed 's#:#/#')" ;;
    ssh://git@*) url="https://${url#ssh://git@}" ;;
  esac
  printf '%s\n' "${url%.git}"
}

# _dotversion_row LABEL DIR REV NOTE [VERSION]: one aligned line for a commit.
# VERSION, when given, replaces the one counted from REV.
_dotversion_row() {
  local when
  when="$(git -C "$2" log -1 --format='%cd' --date='format-local:%Y-%m-%d %H:%M' "$3" 2>/dev/null)"
  printf '  %s%-12s%s %-5s %s  %-16s  %s\n' "$c_label" "$1" "$c_reset" \
    "${5:-$(_dotversion_number "$2" "$3")}" "${3:0:7}" "${when:-unknown date}" "$4"
}

# _dot_source: the chezmoi source clone, or a message on stderr and 1.
_dot_source() {
  local src
  src="$(chezmoi source-path 2>/dev/null)" && [ -d "$src" ] || {
    echo "dot: cannot find the chezmoi source directory" >&2
    return 1
  }
  git -C "$src" rev-parse --git-dir >/dev/null 2>&1 || {
    echo "dot: $src is not a git clone" >&2
    return 1
  }
  printf '%s\n' "$src"
}

# _dot_mine SRC: the commit applied here, else the clone's HEAD. A record
# whose commit is not in the clone says nothing we can read.
_dot_mine() {
  local applied
  applied="$(_dotfiles_applied commit 2>/dev/null)"
  case "$applied" in unknown) applied="" ;; esac
  [ -n "$applied" ] && ! git -C "$1" cat-file -e "$applied^{commit}" 2>/dev/null && applied=""
  [ -n "$applied" ] || applied="$(git -C "$1" rev-parse HEAD 2>/dev/null)"
  printf '%s\n' "$applied"
}

# _dot_checked SRC: how long ago the clone last fetched, as " · checked 2h
# ago", or nothing when it never has. FETCH_HEAD is rewritten by every fetch.
_dot_checked() {
  local file mtime age
  local -a st
  file="$(git -C "$1" rev-parse --path-format=absolute --git-path FETCH_HEAD 2>/dev/null)"
  [ -f "$file" ] || return 0
  zmodload -F zsh/stat b:zstat 2>/dev/null || return 0
  zstat -A st +mtime "$file" 2>/dev/null || return 0
  mtime="${st[1]}"
  age=$(($(_dotfiles_now) - mtime))
  if [ "$age" -lt 3600 ]; then
    printf ' · checked %s min ago' "$((age / 60))"
  elif [ "$age" -lt 172800 ]; then
    printf ' · checked %sh ago' "$((age / 3600))"
  else
    printf ' · checked %s days ago' "$((age / 86400))"
  fi
}

# _dot_headline SRC [checked]: "dotfiles v214  (personal)  up to date", against
# the latest main this clone knows of. Reads the caller's c_* colours. With
# "checked", adds how old that knowledge is, for plain dot, which never fetches.
_dot_headline() {
  local src="$1" mine latest tier behind state=""
  mine="$(_dot_mine "$src")"
  latest="$(git -C "$src" rev-parse --verify --quiet origin/main 2>/dev/null)"
  tier="$(_dotfiles_applied tier 2>/dev/null)"

  printf '%sdotfiles %s%s' "$c_head" "$(_dotversion_number "$src" "$mine")" "$c_reset"
  [ -n "$tier" ] && printf '  %s(%s)%s' "$c_dim" "$tier" "$c_reset"
  if [ -n "$latest" ] && [ "$mine" != "$latest" ]; then
    if git -C "$src" merge-base --is-ancestor "$mine" "$latest" 2>/dev/null; then
      behind="$(git -C "$src" rev-list --count --first-parent "$mine..$latest" 2>/dev/null)"
      state="${c_warn}${behind} behind: run dot up${c_reset}"
    else
      state="${c_warn}not on main: dot up will reset it${c_reset}"
    fi
  elif [ -n "$latest" ]; then
    state="${c_ok}up to date${c_reset}"
  fi
  [ -n "$state" ] && printf '  %s' "$state"
  [ "${2:-}" = checked ] && printf '%s%s%s' "$c_dim" "$(_dot_checked "$src")" "$c_reset"
  printf '\n'
}

# _dot_version: "dotfiles v214", the bare number, for dot --version.
_dot_version() {
  local src
  src="$(_dot_source)" || return 1
  printf 'dotfiles %s\n' "$(_dotversion_number "$src" "$(_dot_mine "$src")")"
}

_dot_cmd_status() {
  local offline=0
  case "${1:-}" in
    --offline) offline=1 ;;
    -h | --help)
      echo "usage: dot status [--offline]"
      echo "Shows the dotfiles version applied here, the latest on GitHub, any"
      echo "version still waiting on the install test, this machine, and changes"
      echo "chezmoi would make. --offline skips the fetch."
      return 0
      ;;
    "") ;;
    *)
      echo "dot status: unknown option: $1 (try dot help status)" >&2
      return 2
      ;;
  esac

  local "${_dot_colour_names[@]}"
  _dot_colour
  # Row labels are bold, as in a listing; the headline is bold, not a heading.
  c_label="$c_cmd"
  c_head="$c_bold"

  local src
  src="$(_dot_source)" || return 1

  local url applied applied_date head
  url="$(_dotversion_url "$src")"
  applied="$(_dotfiles_applied commit 2>/dev/null)"
  applied_date="$(_dotfiles_applied date 2>/dev/null)"
  head="$(git -C "$src" rev-parse HEAD 2>/dev/null)"
  case "$applied" in unknown) applied="" ;; esac
  [ -n "$applied" ] && ! git -C "$src" cat-file -e "$applied^{commit}" 2>/dev/null && applied=""

  # Fetch main and candidate only. Bounded: a stalled network gives up after
  # ten seconds below 1 KB/s rather than hanging the prompt.
  local fetched=0
  if [ "$offline" -eq 0 ]; then
    if GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=10 \
       git -C "$src" fetch --quiet --no-tags origin \
         '+refs/heads/main:refs/remotes/origin/main' 2>/dev/null; then
      fetched=1
      # The candidate branch exists only while a publish is waiting on, or
      # has failed, the install test.
      GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=10 \
        git -C "$src" fetch --quiet --no-tags origin \
          '+refs/heads/candidate:refs/remotes/origin/candidate' 2>/dev/null \
        || git -C "$src" update-ref -d refs/remotes/origin/candidate 2>/dev/null
    fi
  fi

  local latest candidate=""
  latest="$(git -C "$src" rev-parse --verify --quiet origin/main 2>/dev/null)"
  candidate="$(git -C "$src" rev-parse --verify --quiet origin/candidate 2>/dev/null)"
  local mine="${applied:-$head}" note shown_src="$src"
  case "$src" in "$HOME"/*) shown_src="~${src#"$HOME"}" ;; esac

  _dot_headline "$src"
  [ "$offline" -eq 0 ] && [ "$fetched" -eq 0 ] \
    && printf '%s  could not reach GitHub: "latest" is as of the last fetch%s\n' "$c_dim" "$c_reset"
  echo

  # This shell, when it started from an older apply than the one on disk.
  if [ -n "$_DOTFILES_SHELL_COMMIT" ] && [ -n "$applied" ] \
     && [ "$_DOTFILES_SHELL_COMMIT" != "$applied" ] \
     && git -C "$src" cat-file -e "$_DOTFILES_SHELL_COMMIT^{commit}" 2>/dev/null; then
    _dotversion_row "This shell" "$src" "$_DOTFILES_SHELL_COMMIT" \
      "${c_warn}started before the last apply: exec zsh${c_reset}"
  fi

  if [ -n "$applied" ]; then
    # The age goes yellow at the same threshold as the stale notice at shell start.
    local stamp days limit="${DOTFILES_STALE_DAYS:-5}"
    note="applied ${applied_date:-at an unknown time}"
    stamp="$(_dotfiles_applied applied 2>/dev/null)"
    case "$stamp" in
      '' | *[!0-9]*) note="${c_dim}${note}${c_reset}" ;;
      *)
        days=$((($(_dotfiles_now) - stamp) / 86400))
        if [ "$limit" -gt 0 ] 2>/dev/null && [ "$days" -ge "$limit" ]; then
          note="${c_dim}${note}${c_reset}, ${c_warn}${days} days ago${c_reset}"
        else
          note="${c_dim}${note}, ${days} days ago${c_reset}"
        fi
        ;;
    esac
    _dotversion_row "Installed" "$src" "$applied" "$note"
  else
    echo "  ${c_label}Installed${c_reset}    no record yet: run 'chezmoi apply'"
  fi

  # Pulled but not applied: chezmoi update pulls, then an apply that fails
  # leaves the record on the previous commit.
  if [ -n "$applied" ] && [ -n "$head" ] && [ "$head" != "$applied" ] && [ "$head" != "$latest" ]; then
    _dotversion_row "Downloaded" "$src" "$head" "${c_warn}not applied: chezmoi apply${c_reset}"
  fi

  if [ -n "$latest" ] && [ "$latest" != "$mine" ]; then
    _dotversion_row "Latest" "$src" "$latest" "${c_dim}on main${c_reset}"
  fi

  # A candidate that main has not caught up with is waiting on the install
  # test, or failed it. The test takes about half an hour.
  local waiting=0
  if [ -n "$candidate" ] && [ -n "$latest" ] && [ "$candidate" != "$latest" ] \
     && ! git -C "$src" merge-base --is-ancestor "$candidate" "$latest" 2>/dev/null; then
    waiting=1
    local published age next
    published="$(git -C "$src" log -1 --format=%ct "$candidate" 2>/dev/null)"
    age=$(( ($(_dotfiles_now) - ${published:-0}) / 60 ))
    if [ "$age" -lt 60 ]; then
      note="${c_dim}in the install test (${age} min so far, about 30)${c_reset}"
    else
      note="${c_warn}not promoted after ${age} min: the install test may have failed${c_reset}"
    fi
    # Promotion always adds one to main's count: a fast-forward to a
    # candidate built on main, or a merge onto agent config published since.
    # Counting the candidate itself would be wrong in the second case.
    next="$(_dotversion_number "$src" "$latest")"
    [ "$next" = "v?" ] || next="v$((${next#v} + 1))"
    _dotversion_row "Next" "$src" "$candidate" "$note" "$next"
  fi

  # This machine, and what an apply would change.
  local machine os pending count
  machine="$(_dotfiles_applied tier 2>/dev/null)"
  [ -n "$machine" ] \
    || machine="$(chezmoi data 2>/dev/null | grep machine_type | head -1 | sed 's/.*: *"\(.*\)".*/\1/')"
  case "$(uname -s)" in
    Darwin) os=macOS ;;
    Linux) os=Linux ;;
    *) os="$(uname -s)" ;;
  esac
  echo
  printf '  %s%-12s%s %s\n' "$c_label" "Machine" "$c_reset" "${machine:+$machine · }$os"
  printf '  %s%-12s%s %s%s%s\n' "$c_label" "Source" "$c_reset" "$c_dim" "$shown_src" "$c_reset"
  # chezmoi status prints nothing, and succeeds, when there is nothing pending.
  pending="$(chezmoi status 2>/dev/null)"
  if [ -n "$pending" ]; then
    count="$(printf '%s\n' "$pending" | wc -l | tr -d ' ')"
    if [ "$count" -eq 1 ]; then
      printf '  %s%-12s%s %s1 file differs from the source%s\n' "$c_label" "Pending" "$c_reset" "$c_warn" "$c_reset"
    else
      printf '  %s%-12s%s %s%s files differ from the source%s\n' "$c_label" "Pending" "$c_reset" "$c_warn" "$count" "$c_reset"
    fi
    printf '%s\n' "$pending" | sed 's/^/                 /'
  else
    printf '  %s%-12s%s %snone%s\n' "$c_label" "Pending" "$c_reset" "$c_dim" "$c_reset"
  fi

  if [ -n "$url" ]; then
    echo
    [ -n "$mine" ] && echo "  ${c_dim}${url}/commit/${mine}${c_reset}"
    if [ -n "$latest" ] && [ "$latest" != "$mine" ]; then
      echo "  ${c_dim}${url}/compare/${mine:0:12}...${latest:0:12}${c_reset}"
    fi
    [ "$waiting" -eq 1 ] && echo "  ${c_dim}${url}/actions${c_reset}"
  fi
  return 0
}
