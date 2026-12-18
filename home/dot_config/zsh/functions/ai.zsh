#!/bin/zsh
# shellcheck shell=bash
# Describe a shell command in plain English and get it on the prompt, not run
#
# `ai files over 100MB changed this week` asks Claude for one command and puts
# it in the edit buffer with print -z, so it is read, edited and run by hand.
# Nothing here ever executes what comes back.
#
# _ai_claude is also wtf's way to reach Claude, so the two files deploy
# together (personal machines only, home/.chezmoiignore).

if command -v claude >/dev/null 2>&1; then

  # _ai_claude MODEL SYSTEM PROMPT: one answer from `claude -p`, made as cheap
  # and as contained as a subscription login allows. --bare would start faster
  # but refuses a subscription login, so the rest is switched off by hand:
  #   - an empty temp directory as the working directory, with only project
  #     settings read, so neither this checkout's .claude/ (which may be
  #     untrusted) nor ~/.claude (CLAUDE.md, hooks, the telemetry exporter)
  #     loads; that also cuts the prompt from ~10k tokens to ~1.4k
  #   - disableAllHooks, in case a hook comes from anywhere else, and telemetry
  #     off, so a one-shot is not counted as a session
  #   - no tools and no MCP servers: Claude can only answer
  #   - no session saved to disk
  # stdin is closed: a caller that wants piped input puts it in PROMPT.
  _ai_claude() {
    local dir rc
    dir="$(mktemp -d "${TMPDIR:-/tmp}/ai.XXXXXX")" || return 1
    (
      cd "$dir" &&
        CLAUDE_CODE_ENABLE_TELEMETRY=0 claude -p \
          --model "$1" \
          --system-prompt "$2" \
          --setting-sources project \
          --settings '{"disableAllHooks":true}' \
          --tools "" \
          --strict-mcp-config \
          --no-session-persistence \
          -- "$3" </dev/null
    )
    rc=$?
    rmdir "$dir" 2>/dev/null
    return "$rc"
  }

  # The 'function' keyword stops zsh expanding the alias below when this file
  # is sourced a second time (dot up does), which would fail with "defining
  # function based on alias".
  function ai {
    local model=sonnet opt OPTIND=1
    while getopts ":m:h" opt; do
      case "$opt" in
        m) model="$OPTARG" ;;
        h)
          _ai_usage
          return 0
          ;;
        :)
          echo "ai: -$OPTARG needs a value" >&2
          _ai_usage >&2
          return 2
          ;;
        *)
          echo "ai: unknown option -$OPTARG" >&2
          _ai_usage >&2
          return 2
          ;;
      esac
    done
    shift $((OPTIND - 1))

    if [ $# -eq 0 ]; then
      _ai_usage >&2
      return 2
    fi

    # $OSTYPE (darwin24.0, linux-gnu) tells BSD flags from GNU ones without a
    # fork.
    local system="You turn a request into exactly one shell command for zsh on ${OSTYPE:-unknown}, run in the user's current directory. Reply with the command and nothing else: no prose, no explanation, no Markdown, no code fences. Prefer standard tools that are installed by default. If the request cannot be met by a command, reply with a single line starting with '# ' that says why."
    local own
    own="$(_ai_own_commands)"
    [ -n "$own" ] && system="$system

The user's dotfiles add the commands below to this shell. When one of them does what is asked, prefer it to a standard tool; otherwise ignore the list.
$own"

    local answer
    answer="$(_ai_claude "$model" "$system" "$*")" || {
      echo "ai: claude failed${answer:+: $answer}" >&2
      return 1
    }
    answer="$(_ai_clean "$answer")"
    if [ -z "$answer" ]; then
      echo "ai: no command came back" >&2
      return 1
    fi

    # print -z needs a line editor to hand the buffer to; in a script or a
    # test, print the command instead. Either way it is not run.
    if [[ -o interactive ]] && [ -t 1 ]; then
      print -z -- "$answer"
    else
      print -r -- "$answer"
    fi
  }

  # _ai_own_commands: the commands these dotfiles add, one line each, read
  # the way dot's own list reads them (dot.zsh), so a new function, script or
  # dot subcommand reaches ai with no list to keep. Empty where dot is not
  # loaded. It reads one comment line per file, which costs milliseconds
  # against a call of a second or more.
  # shellcheck disable=SC2154 # _dot_commands: dot.zsh
  _ai_own_commands() {
    typeset -f _dot_list_functions >/dev/null || return 0
    # dot.zsh's listers print these; empty, the lines come out plain.
    # shellcheck disable=SC2034 # read by the listers, by dynamic scope
    local c_section="" c_reset="" c_own="" c_other="" c_script=""
    local entry name rest
    print -r -- "dot subcommands"
    for entry in "${_dot_commands[@]}"; do
      name="${entry%%|*}"
      rest="${entry#*|}"
      typeset -f "_dot_cmd_$name" >/dev/null || continue
      printf '  dot %-11s %s\n' "$name" "${rest#*|}"
    done
    _dot_list_functions "${_DOT_LIB%/*}/functions"
    _dot_list_scripts "$HOME/.local/bin"
  }

  # _ai_clean TEXT: the command alone. Drops a code fence and a leading "$ "
  # the model added despite being asked not to, and blank lines at either end.
  _ai_clean() {
    print -r -- "$1" | awk '
      /^[[:space:]]*```/ { next }
      { sub(/^\$ /, ""); lines[++n] = $0 }
      END {
        first = 1; while (first <= n && lines[first] ~ /^[[:space:]]*$/) first++
        last = n;  while (last >= first && lines[last] ~ /^[[:space:]]*$/) last--
        for (i = first; i <= last; i++) print lines[i]
      }
    '
  }

  _ai_usage() {
    cat <<'USAGE'
usage: ai [-m model] what you want to do...

  ai files over 100MB changed this week   the command lands on the prompt
  ai list listening ports                 read it, edit it, press return
  ai -m opus rename *.jpeg to *.jpg       pick a model (default sonnet)

Nothing is run for you. No quotes needed for ? or *; quote a request that
holds an apostrophe, |, >, ; or #.
USAGE
  }

  # noglob: in zsh an unquoted '?' or '*' is a glob, and a request that
  # matches no file fails with "no matches found" before ai even runs.
  alias ai='noglob ai'

fi
