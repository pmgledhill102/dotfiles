#!/bin/zsh
# shellcheck shell=bash disable=SC2034,SC2154 # c_* are read by the callers; DOT_* come from palette.sh
# The terminal colours every dot and up command shares, from one palette
#
# The colours themselves are in ~/.config/dotfiles/palette.sh, plain sh so the
# scripts in ~/.claude/bin source the same file. This adds the rules (when to
# colour) and the helpers the zsh functions use. Without the palette file every
# value is empty and the output plain. DOTFILES_PALETTE points elsewhere, which
# the tests use to load the repo's copy.
#
# Sourced by .zshrc before the functions, and again by dot up's reload.
# Nothing here prints at shell start.

# shellcheck source=/dev/null
[ -r "${DOTFILES_PALETTE:-$HOME/.config/dotfiles/palette.sh}" ] \
  && . "${DOTFILES_PALETTE:-$HOME/.config/dotfiles/palette.sh}"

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
  c_head="${DOT_C_HEAD:-}"
  c_label="${DOT_C_LABEL:-}"
  c_cmd="${DOT_C_CMD:-}"
  c_step="${DOT_C_STEP:-}"
  c_bold="${DOT_C_BOLD:-}"
  c_ok="${DOT_C_OK:-}"
  c_warn="${DOT_C_WARN:-}"
  c_fail="${DOT_C_FAIL:-}"
  c_dim="${DOT_C_DIM:-}"
  c_reset="${DOT_C_RESET:-}"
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
