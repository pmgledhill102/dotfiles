#!/bin/zsh
# shellcheck shell=bash
# Explain why the last command failed (cmd 2>&1 | wtf -o sends its output too)
#
# `wtf` sends Claude the last command line and its exit status, and nothing
# else: the command's output is never read unless it is piped in with -o.
# Words after wtf go along as a question: `wtf why is it denied?`.
#
# Reaches Claude through _ai_claude in ai.zsh, which deploys with this file.

if command -v claude >/dev/null 2>&1; then

  function wtf {
    # First, before anything else changes it: the status of the command before.
    local rc=$?
    local model=sonnet with_output=0 opt OPTIND=1
    while getopts ":om:h" opt; do
      case "$opt" in
        o) with_output=1 ;;
        m) model="$OPTARG" ;;
        h)
          _wtf_usage
          return 0
          ;;
        :)
          echo "wtf: -$OPTARG needs a value" >&2
          _wtf_usage >&2
          return 2
          ;;
        *)
          echo "wtf: unknown option -$OPTARG" >&2
          _wtf_usage >&2
          return 2
          ;;
      esac
    done
    shift $((OPTIND - 1))

    if ! typeset -f _ai_claude >/dev/null; then
      echo "wtf: needs ai.zsh, which is not loaded" >&2
      return 1
    fi

    local failed
    failed="$(_wtf_last_command)"
    if [ -z "$failed" ]; then
      echo "wtf: no earlier command in this shell's history" >&2
      return 1
    fi

    local status_line="It exited with status $rc."
    local output=""
    if [ "$with_output" -eq 1 ]; then
      # A pipe or a redirected file; not a terminal, and not /dev/null.
      if ! { [ -p /dev/stdin ] || [ -f /dev/stdin ]; }; then
        echo "wtf: -o reads output piped in: cmd 2>&1 | wtf -o" >&2
        return 2
      fi
      # In a pipeline wtf starts alongside the command, so the status it sees
      # is not the command's.
      status_line="Its exit status is not known: the output was piped."
      # The end of the output is where an error usually is; cap what is sent.
      output="$(tail -n 200 | tail -c 16000)"
    elif [ -p /dev/stdin ]; then
      status_line="Its exit status is not known: wtf was at the end of a pipe."
      echo "wtf: piped output is not sent without -o; nothing was read" >&2
    fi

    local system="The user ran a shell command (zsh on ${OSTYPE:-unknown}) that did not do what they expected. Explain briefly and concretely what most likely went wrong and how to fix it, with the corrected command when there is one. Keep it under 80 words, no preamble. Markdown is rendered."
    # The command may be one the dotfiles add, which Claude cannot know.
    local own
    own="$(_ai_own_commands)"
    [ -n "$own" ] && system="$system

The user's dotfiles add the commands below to this shell; the failed command may be one of them.
$own"
    local prompt="Command: $failed
$status_line"
    [ -n "$output" ] && prompt="$prompt
Output (the last lines at most):
$output"
    [ $# -gt 0 ] && prompt="$prompt
Question: $*"

    # Exit with Claude's status, not mdc's, when the answer is rendered.
    setopt localoptions pipefail 2>/dev/null
    if [ -t 1 ] && command -v mdc >/dev/null 2>&1; then
      _ai_claude "$model" "$system" "$prompt" | mdc
    else
      _ai_claude "$model" "$system" "$prompt"
    fi
  }

  # _wtf_last_command: the command wtf is asking about. When wtf shares its
  # line with it (`false; wtf`, `cmd 2>&1 | wtf -o`) that is the current
  # line up to wtf; when wtf is alone on its line, the line before. fc never
  # shows the line still running, so the current one comes from $history.
  _wtf_last_command() {
    zmodload zsh/parameter 2>/dev/null
    _wtf_before "${history[$HISTCMD]:-}" || fc -ln -1 2>/dev/null
  }

  # _wtf_before LINE: LINE up to its last 'wtf', when wtf is a command of its
  # own there (a separator before it); fails when LINE has nothing before it.
  _wtf_before() {
    setopt localoptions extendedglob
    local head="${1%wtf([[:space:]]*|)}"
    local before="${head%%[[:space:];|&]##}"
    [ "$head" != "$1" ] && [ "$before" != "$head" ] && [ -n "$before" ] || return 1
    print -r -- "$before"
  }

  _wtf_usage() {
    cat <<'USAGE'
usage: wtf [-o] [-m model] [question...]

  false; wtf                    the last command and its exit status, no output
  wtf                           on its own line: the command on the line before
  make 2>&1 | wtf -o            also send the output (its last 200 lines)
  wtf why is it denied?         ask something particular
  wtf -m opus                   pick a model (default sonnet)

Output is only ever sent with -o.
USAGE
  }

  alias wtf='noglob wtf'

fi
