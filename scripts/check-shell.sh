#!/bin/sh
# check-shell.sh: two checks on the deployed zsh configuration.
#
# Usage:
#   check-shell.sh syntax              zsh -n over ~/.zshrc and every function file
#   check-shell.sh startup [budget]    median start-up time of five login shells
#
# syntax exits 1 and names each file that does not parse. ShellCheck reads
# .zsh files as bash, so a zsh-only syntax error passes it; this is the check
# that reads them as zsh.
#
# startup prints the median in milliseconds and exits 1 when it is above the
# budget (default 1000). `zsh -lic exit` is a coarse measure, and a shared CI
# runner is noisy, so callers treat an overrun as a warning.
#
# Both read ${ZDOTDIR:-$HOME}, so a test can point them at a planted directory.

set -eu

command -v zsh >/dev/null 2>&1 || {
  echo "check-shell: zsh is not installed" >&2
  exit 2
}

zhome="${ZDOTDIR:-$HOME}"

case "${1:-}" in
  syntax)
    bad=0
    count=0
    for f in "$zhome/.zshrc" "$HOME/.config/zsh/functions"/*.zsh "$HOME/.config/zsh/dot"/*.zsh "$HOME/.config/zsh"/*.zsh; do
      [ -f "$f" ] || continue
      count=$((count + 1))
      if ! zsh -n "$f"; then
        echo "does not parse: $f" >&2
        bad=1
      fi
    done
    [ "$count" -gt 0 ] || {
      echo "check-shell: no zsh files found under $zhome" >&2
      exit 2
    }
    echo "zsh -n: $count files checked"
    exit "$bad"
    ;;
  startup)
    budget="${2:-1000}"
    # One warm-up, then five timed runs. zsh keeps the clock, because neither
    # BSD date nor bash 3.2 has sub-second time. The two variables skip the
    # completion-directory audits, which abort a shell with no terminal on a
    # runner whose completion directories are group-writable.
    times="$(
      skip_global_compinit=1 ZSH_DISABLE_COMPFIX=true zsh -fc '
        zmodload zsh/datetime
        zsh -lic exit >/dev/null 2>&1 </dev/null
        for i in 1 2 3 4 5; do
          start=$EPOCHREALTIME
          zsh -lic exit >/dev/null 2>&1 </dev/null
          printf "%d\n" $(( (EPOCHREALTIME - start) * 1000 ))
        done
      '
    )"
    median="$(printf '%s\n' "$times" | sort -n | sed -n 3p)"
    echo "zsh start-up: median ${median} ms of five (runs: $(printf '%s' "$times" | tr '\n' ' '); budget ${budget} ms)"
    [ "$median" -le "$budget" ]
    ;;
  *)
    echo "usage: check-shell.sh syntax | startup [budget-ms]" >&2
    exit 2
    ;;
esac
