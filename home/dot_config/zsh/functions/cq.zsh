#!/bin/zsh
# shellcheck shell=bash
# Ask Claude a quick question and render the answer (cq -c follows up)
#
# A thin wrapper over `claude -p`, which uses the Claude subscription login.
# Separate LLM CLIs (llm, aichat, sgpt) need an API key and a second config,
# and `--bare` would start faster but cannot use a subscription login either.
#
# Piped stdin needs no code here: `claude -p` reads it and adds it to the
# prompt, so `git diff | cq review this` works as it stands.
#
# 'cq' rather than 'c': a bare 'c' is easy to hit by accident and reads like
# `claude -c`.

if command -v claude >/dev/null 2>&1; then

  # The 'function' keyword stops zsh expanding the alias below when this file
  # is sourced a second time (dot up does), which would fail with "defining
  # function based on alias".
  function cq {
    # Exit with Claude's status, not mdcat's, when the answer is rendered.
    setopt localoptions pipefail 2>/dev/null

    local -a args
    local opt OPTIND=1
    while getopts ":cm:h" opt; do
      case "$opt" in
        c) args+=(--continue) ;;
        m) args+=(--model "$OPTARG") ;;
        h)
          _cq_usage
          return 0
          ;;
        :)
          echo "cq: -$OPTARG needs a value" >&2
          _cq_usage >&2
          return 2
          ;;
        *)
          echo "cq: unknown option -$OPTARG" >&2
          _cq_usage >&2
          return 2
          ;;
      esac
    done
    shift $((OPTIND - 1))

    if [ $# -eq 0 ] && [ -t 0 ]; then
      _cq_usage >&2
      return 2
    fi

    # The default prompt is a coding assistant's, which pads a one-line answer.
    args+=(--append-system-prompt "The user is asking a quick question from a terminal and will read the answer there. Answer briefly and directly. Markdown is rendered.")

    # With only piped input there are no words: send no prompt argument rather
    # than an empty one.
    # '--' first, so a question that starts with '-' is not read as a flag.
    [ $# -gt 0 ] && args+=(-- "$*")

    # Render only for a terminal, so `cq ... > answer.md` keeps the Markdown.
    if [ -t 1 ] && command -v mdc >/dev/null 2>&1; then
      claude -p "${args[@]}" | mdc
    else
      claude -p "${args[@]}"
    fi
  }

  _cq_usage() {
    cat <<'USAGE'
usage: cq [-c] [-m model] question...

  cq is there a homebrew formula for rex?   no quotes needed for ? or *
  git diff | cq review this                piped input goes with the question
  cq -c and on Linux?                      follow up the last conversation here
  cq -m haiku what port does redis use?    pick a model (haiku, sonnet, opus)

Quote a question that holds an apostrophe, |, >, ; or #.
USAGE
  }

  # noglob: in zsh an unquoted '?' or '*' is a glob, and a question that
  # matches no file fails with "no matches found" before cq even runs.
  alias cq='noglob cq'

fi
