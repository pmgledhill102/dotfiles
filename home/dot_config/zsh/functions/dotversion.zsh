#!/bin/zsh
# shellcheck shell=bash
# Show the dotfiles version on this machine, and the latest one on GitHub

# The version number is the first-parent commit count of the published
# repository's main at a commit. Every machine clones the same history, so
# the same commit is the same number everywhere, and each promotion to main
# moves it up (main only ever fast-forwards). It is computed from the clone,
# not stored, so it needs the full history: a shallow clone reports "v?".

# The commit this shell's start-up files came from: the record as it stood
# when this file was first sourced. dotup re-sources the functions but not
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

dotversion() {
  local offline=0
  case "${1:-}" in
    --offline) offline=1 ;;
    -h | --help)
      echo "usage: dotversion [--offline]"
      echo "Shows the dotfiles version applied here, the latest on GitHub, and"
      echo "any version still waiting on the install test. --offline skips the fetch."
      return 0
      ;;
    "") ;;
    *)
      echo "dotversion: unknown option: $1 (try --help)" >&2
      return 2
      ;;
  esac

  local c_label="" c_head="" c_warn="" c_ok="" c_dim="" c_reset=""
  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    c_label=$(printf '\033[1;36m')
    c_head=$(printf '\033[1m')
    c_warn=$(printf '\033[33m')
    c_ok=$(printf '\033[32m')
    c_dim=$(printf '\033[2m')
    c_reset=$(printf '\033[0m')
  fi

  local src
  src="$(chezmoi source-path 2>/dev/null)" && [ -d "$src" ] || {
    echo "dotversion: cannot find the chezmoi source directory" >&2
    return 1
  }
  git -C "$src" rev-parse --git-dir >/dev/null 2>&1 || {
    echo "dotversion: $src is not a git clone" >&2
    return 1
  }

  local url applied applied_date tier head
  url="$(_dotversion_url "$src")"
  applied="$(_dotfiles_applied commit 2>/dev/null)"
  applied_date="$(_dotfiles_applied date 2>/dev/null)"
  tier="$(_dotfiles_applied tier 2>/dev/null)"
  head="$(git -C "$src" rev-parse HEAD 2>/dev/null)"
  case "$applied" in unknown) applied="" ;; esac
  # A record whose commit is not in the clone says nothing we can read.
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

  # The headline: what this machine has, against the latest we know of.
  local mine="${applied:-$head}" behind=""
  printf '%sdotfiles %s%s' "$c_head" "$(_dotversion_number "$src" "$mine")" "$c_reset"
  [ -n "$tier" ] && printf '  %s(%s)%s' "$c_dim" "$tier" "$c_reset"
  if [ -n "$latest" ] && [ "$mine" != "$latest" ]; then
    if git -C "$src" merge-base --is-ancestor "$mine" "$latest" 2>/dev/null; then
      behind="$(git -C "$src" rev-list --count --first-parent "$mine..$latest" 2>/dev/null)"
      printf '  %s%s behind: run dotup%s\n' "$c_warn" "$behind" "$c_reset"
    else
      printf '  %snot on main: dotup will reset it%s\n' "$c_warn" "$c_reset"
    fi
  elif [ -n "$latest" ]; then
    printf '  %sup to date%s\n' "$c_ok" "$c_reset"
  else
    printf '\n'
  fi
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
    _dotversion_row "Installed" "$src" "$applied" "${c_dim}applied ${applied_date:-at an unknown time}${c_reset}"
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
  if [ -n "$candidate" ] && [ -n "$latest" ] && [ "$candidate" != "$latest" ] \
     && ! git -C "$src" merge-base --is-ancestor "$candidate" "$latest" 2>/dev/null; then
    local published age note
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
    local next
    next="$(_dotversion_number "$src" "$latest")"
    [ "$next" = "v?" ] || next="v$((${next#v} + 1))"
    _dotversion_row "Next" "$src" "$candidate" "$note" "$next"
  fi

  if [ -n "$url" ]; then
    echo
    [ -n "$mine" ] && echo "  ${c_dim}${url}/commit/${mine}${c_reset}"
    if [ -n "$latest" ] && [ "$latest" != "$mine" ]; then
      echo "  ${c_dim}${url}/compare/${mine:0:12}...${latest:0:12}${c_reset}"
    fi
    if [ -n "$candidate" ] && [ -n "$latest" ] && [ "$candidate" != "$latest" ] \
       && ! git -C "$src" merge-base --is-ancestor "$candidate" "$latest" 2>/dev/null; then
      echo "  ${c_dim}${url}/actions${c_reset}"
    fi
  fi
}
