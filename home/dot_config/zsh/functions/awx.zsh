#!/bin/zsh
# shellcheck shell=bash
# AWS access on this machine, in gcx's shape (awx)
#
# The script ships in ~/.claude/bin from agentic-coding-config; this makes it
# typeable, as gcx.zsh does for gcx. A function rather than ~/.claude/bin on
# PATH, for the same reason. awx admin opens a shell of its own and the rest
# only print pages, so it needs none of gcx's export-file handling yet. Once
# awx switches terminals, it takes the AWX_EXPORT_FILE directive shape that
# gcx.zsh uses.
#
# The [ -x ] guard keeps a machine without that external silent.

if [ -x "$HOME/.claude/bin/awx" ]; then
  awx() { "$HOME/.claude/bin/awx" "$@"; }
fi

# Tab completion for aws itself, from the completer the CLI ships. It lived in
# the parked awsp.zsh; it does not depend on awx.
if command -v aws_completer >/dev/null 2>&1 && [[ -o interactive ]]; then
  autoload -Uz bashcompinit && bashcompinit
  complete -C "$(command -v aws_completer)" aws
fi
