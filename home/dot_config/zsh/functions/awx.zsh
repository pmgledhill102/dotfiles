#!/bin/zsh
# shellcheck shell=bash
# AWS access on this machine, in gcx's shape (awx)
#
# The script ships in ~/.claude/bin from agentic-coding-config; this makes it
# typeable and adds its zsh completion, as gcx.zsh does for gcx. A function
# rather than ~/.claude/bin on PATH, for the same reason. awx admin opens a
# shell of its own, or adds its login to a break-glass window that gcx admin
# opened: then it leaves what this shell needs in $ADMIN_WINDOW/env, sourced
# once, as in gcx.zsh.
#
# awx use, awx sandbox, awx everyday PROFILE and awx drop switch this terminal,
# through AWS_PROFILE. They use the directive gcx.zsh describes, in the temp file
# AWX_EXPORT_FILE names: `set NAME` exports it, `clear` unsets it.
#
# The [ -x ] guard keeps a machine without that external silent. An awx too old
# to have the completion command prints only its help, on stderr, so 2>/dev/null
# leaves the eval empty. The completion guards compdef itself, as gcx's does.

if [ -x "$HOME/.claude/bin/awx" ]; then
  awx() {
    local directive rc name
    directive="$(mktemp "${TMPDIR:-/tmp}/awx.XXXXXX")" || return 1
    ADMIN_SHELL_APPLIES=1 AWX_EXPORT_FILE="$directive" "$HOME/.claude/bin/awx" "$@"
    rc=$?
    case "$(cat "$directive")" in
      "set "*)
        name="$(sed -n '1s/^set //p' "$directive")"
        export AWS_PROFILE="$name"
        ;;
      clear) unset AWS_PROFILE ;;
    esac
    rm -f "$directive"
    if [ -n "${ADMIN_WINDOW:-}" ] && [ -f "$ADMIN_WINDOW/env" ]; then
      # shellcheck source=/dev/null
      source "$ADMIN_WINDOW/env"
      rm -f "$ADMIN_WINDOW/env"
    fi
    return "$rc"
  }
  eval "$("$HOME/.claude/bin/awx" completion zsh 2>/dev/null)"
fi

# Tab completion for aws itself, from the completer the CLI ships. It does
# not depend on awx.
if command -v aws_completer >/dev/null 2>&1 && [[ -o interactive ]]; then
  autoload -Uz bashcompinit && bashcompinit
  complete -C "$(command -v aws_completer)" aws
fi
