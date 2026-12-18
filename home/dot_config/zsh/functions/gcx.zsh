#!/bin/zsh
# shellcheck shell=bash
# GCP access on this machine: status, login, project, use, admin, logout (gcx)
#
# The script ships in ~/.claude/bin from agentic-coding-config; this makes it
# typeable and adds its zsh completion. A function rather than ~/.claude/bin on
# PATH: that directory also holds hook scripts and agent helpers that should
# not shadow anything or appear in completion.
#
# `gcx use` is the one subcommand handled here. It sets
# CLOUDSDK_ACTIVE_CONFIG_NAME, which gcloud reads ahead of the machine-wide
# active configuration, so one terminal can point somewhere else without
# changing what every other terminal sees; the prompt shows it. A script cannot
# change its caller's environment, so the script only picks and checks the
# name (`gcx use-name`, with fzf when there is no name) and this exports it.
#
# The [ -x ] guard keeps a machine without that external silent. The
# completion it prints guards compdef itself, so the eval is safe before
# compinit.

if [ -x "$HOME/.claude/bin/gcx" ]; then
  gcx() {
    if [ "${1:-}" != use ]; then
      "$HOME/.claude/bin/gcx" "$@"
      return
    fi
    shift
    if [ "${1:-}" = --clear ]; then
      [ $# -eq 1 ] || { echo "gcx: use --clear takes nothing else" >&2; return 2; }
      unset CLOUDSDK_ACTIVE_CONFIG_NAME
      echo "this terminal: back to the machine-wide gcloud configuration"
      return 0
    fi
    local name
    name="$("$HOME/.claude/bin/gcx" use-name "$@")" || return
    export CLOUDSDK_ACTIVE_CONFIG_NAME="$name"
    echo "this terminal: gcloud configuration '$name'"
  }
  eval "$("$HOME/.claude/bin/gcx" completion zsh)"
fi
