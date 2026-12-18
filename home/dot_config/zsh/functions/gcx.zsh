#!/bin/zsh
# shellcheck shell=bash
# GCP access on this machine: status, login, project, admin, logout (gcx)
#
# The script ships in ~/.claude/bin from agentic-coding-config; this makes it
# typeable and adds its zsh completion. A function rather than ~/.claude/bin on
# PATH: that directory also holds hook scripts and agent helpers that should
# not shadow anything or appear in completion.
#
# The [ -x ] guard keeps a machine without that external silent. The
# completion it prints guards compdef itself, so the eval is safe before
# compinit.

if [ -x "$HOME/.claude/bin/gcx" ]; then
  gcx() { "$HOME/.claude/bin/gcx" "$@"; }
  eval "$("$HOME/.claude/bin/gcx" completion zsh)"
fi
