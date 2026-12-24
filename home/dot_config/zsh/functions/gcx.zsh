#!/bin/zsh
# shellcheck shell=bash
# GCP access on this machine: status, the access levels, use, drop (gcx)
#
# The script ships in ~/.claude/bin from agentic-coding-config; this makes it
# typeable and adds its zsh completion. A function rather than ~/.claude/bin on
# PATH: that directory also holds hook scripts and agent helpers that should
# not shadow anything or appear in completion.
#
# Several subcommands switch this terminal (gcx sandbox, gcx estate, gcx use,
# gcx drop). They set CLOUDSDK_ACTIVE_CONFIG_NAME, which gcloud reads ahead of
# the machine-wide active configuration, so one terminal can point somewhere
# else without changing what every other terminal sees; the prompt shows it. A
# script cannot change its caller's environment, so this runs every subcommand
# with GCX_EXPORT_FILE naming a temp file and applies what the script writes
# there: `set NAME` exports it, `clear` unsets it. Nothing written, nothing
# changed, whatever the exit code.
#
# gcx admin run inside a break-glass window that awx admin opened adds its login
# to that window, and leaves what this shell needs in $ADMIN_WINDOW/env, which is
# sourced once. ADMIN_SHELL_APPLIES tells the script so, or it prints the line
# to run. awx.zsh does the same.
#
# The [ -x ] guard keeps a machine without that external silent. The
# completion it prints guards compdef itself, so the eval is safe before
# compinit.

if [ -x "$HOME/.claude/bin/gcx" ]; then
  gcx() {
    local directive rc name
    directive="$(mktemp "${TMPDIR:-/tmp}/gcx.XXXXXX")" || return 1
    ADMIN_SHELL_APPLIES=1 GCX_EXPORT_FILE="$directive" "$HOME/.claude/bin/gcx" "$@"
    rc=$?
    case "$(cat "$directive")" in
      "set "*)
        name="$(sed -n '1s/^set //p' "$directive")"
        export CLOUDSDK_ACTIVE_CONFIG_NAME="$name"
        ;;
      clear) unset CLOUDSDK_ACTIVE_CONFIG_NAME ;;
    esac
    rm -f "$directive"
    if [ -n "${ADMIN_WINDOW:-}" ] && [ -f "$ADMIN_WINDOW/env" ]; then
      # shellcheck source=/dev/null
      source "$ADMIN_WINDOW/env"
      rm -f "$ADMIN_WINDOW/env"
    fi
    return "$rc"
  }
  eval "$("$HOME/.claude/bin/gcx" completion zsh)"
fi
