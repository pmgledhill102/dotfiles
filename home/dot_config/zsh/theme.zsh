#!/bin/zsh
# shellcheck shell=bash disable=SC2034 # the c_* values are read by the callers
# The terminal colours every dot and up command shares, defined once
#
# The palette and its rules are the "Terminal output" section of the style
# guide in agentic-coding-config (docs/style-guide.md). This file is that
# table for the zsh helpers; gcx and gcp-credentials carry their own copy
# because they also run where these dotfiles are not installed.
#
# Sourced by .zshrc before the functions, and again by dotup's reload.
# Nothing here prints at shell start.

# The variables _dot_colour sets. A caller declares them local first, so the
# values stay in that call (zsh scopes dynamically):
#
#   local "${_dot_colour_names[@]}"
#   _dot_colour       # or: _dot_colour 2, for output on stderr
typeset -ga _dot_colour_names
_dot_colour_names=(c_head c_label c_cmd c_step c_bold c_ok c_warn c_fail c_dim c_reset)

# _dot_colour [FD]: set the palette for output on FD (default 1). Every value
# is empty unless FD is a terminal, NO_COLOR is unset (no-color.org) and TERM
# is not dumb, so piped output, agents and tests get the plain text.
_dot_colour() {
  local fd="${1:-1}"
  c_head="" c_label="" c_cmd="" c_step="" c_bold="" c_ok="" c_warn="" c_fail="" c_dim="" c_reset=""
  [ -t "$fd" ] || return 0
  [ -z "${NO_COLOR:-}" ] || return 0
  [ "${TERM:-}" != dumb ] || return 0
  c_head=$'\e[1;35m'  # heading: a section title in a listing
  c_label=$'\e[36m'   # label: a field name in a status block
  c_cmd=$'\e[1;36m'   # a command name in help or a listing
  c_step=$'\e[1;34m'  # the ==> arrow before each step
  c_bold=$'\e[1m'     # step text, and a command the reader should copy
  c_ok=$'\e[32m'      # good: running, up to date, done
  c_warn=$'\e[33m'    # attention: act on this soon
  c_fail=$'\e[1;31m'  # failing: broken now
  c_dim=$'\e[2m'      # secondary: paths, hints, idle states
  c_reset=$'\e[0m'
}

# _dot_step TEXT: one step of an update, "==> TEXT".
_dot_step() {
  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%s==>%s %s%s%s\n' "$c_step" "$c_reset" "$c_bold" "$*" "$c_reset"
}

# _dot_done TEXT: the last line of an update, its arrow green.
_dot_done() {
  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%s==>%s %s%s%s\n' "$c_ok$c_bold" "$c_reset" "$c_bold" "$*" "$c_reset"
}

# _dot_warn TEXT, _dot_error TEXT, _dot_note TEXT: the word takes the colour,
# the sentence stays plain. They print to stdout, as the commands always have;
# a caller that wants stderr redirects (_dot_error "..." >&2), and the colour
# test follows the redirect because it runs inside the function.
_dot_warn() {
  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%sWarning:%s %s\n' "$c_warn$c_bold" "$c_reset" "$*"
}

_dot_error() {
  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%sError:%s %s\n' "$c_fail" "$c_reset" "$*"
}

_dot_note() {
  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%sNote:%s %s\n' "$c_dim" "$c_reset" "$*"
}
