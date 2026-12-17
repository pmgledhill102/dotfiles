#!/bin/zsh
# shellcheck shell=bash
# Which package provides a command: Homebrew where brew exists, apt on Ubuntu

# The on-demand half of the oh-my-zsh command-not-found plugin, which these
# dotfiles leave out: it ran the same lookups on every mistyped command, and
# Homebrew's took about 2s each time. Both lookups run when both exist, since
# a Linux machine can have Homebrew too.
whichpkg() {
  if [ $# -ne 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    echo "usage: whichpkg <command>" >&2
    return 2
  fi

  local cmd="$1" ran=0 out

  if command -v brew >/dev/null 2>&1; then
    ran=1
    # Prints nothing when no formula provides the command.
    out=$(brew which-formula --explain "$cmd" 2>/dev/null)
    if [ -n "$out" ]; then
      echo "$out"
    else
      echo "brew: no formula provides '$cmd'"
    fi
  fi

  # Ubuntu's command-not-found package. --ignore-installed so it answers even
  # for a command this machine already has.
  if [ -x /usr/lib/command-not-found ]; then
    ran=1
    /usr/lib/command-not-found --ignore-installed -- "$cmd"
  fi

  if [ "$ran" -eq 0 ]; then
    echo "whichpkg: no lookup available (needs Homebrew, or apt's command-not-found package)" >&2
    return 1
  fi
}
