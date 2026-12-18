# shellcheck shell=sh disable=SC2034 # every value is read by whoever sources this
# The terminal palette, once, for everything that colours its output.
#
# Plain sh, so the zsh helpers (theme.zsh) and the sh scripts in ~/.claude/bin
# (gcx, gcp-credentials) all source this one file. It only defines values: each
# caller decides whether to use them (a terminal, NO_COLOR unset, TERM not
# dumb). A caller that finds no file here prints plain text, which is what a
# cloud sandbox or a machine without these dotfiles gets.
#
# The meaning of each role is the "Terminal output" section of the style guide
# in agentic-coding-config (docs/style-guide.md). Change a colour here.

_dot_palette_e=$(printf '\033')
DOT_C_HEAD="${_dot_palette_e}[1;35m"  # heading: a section title in a listing
DOT_C_LABEL="${_dot_palette_e}[36m"   # label: a field name in a status block
DOT_C_CMD="${_dot_palette_e}[1;36m"   # a command name in help or a listing
DOT_C_STEP="${_dot_palette_e}[1;34m"  # the ==> arrow before each step
DOT_C_BOLD="${_dot_palette_e}[1m"     # step text, and a command to copy
DOT_C_OK="${_dot_palette_e}[32m"      # good: running, up to date, done
DOT_C_WARN="${_dot_palette_e}[33m"    # attention: act on this soon
DOT_C_FAIL="${_dot_palette_e}[1;31m"  # failing: broken now
DOT_C_DIM="${_dot_palette_e}[2m"      # secondary: paths, hints, idle states
DOT_C_RESET="${_dot_palette_e}[0m"
DOT_M_WARN="▲ "                       # marks a status line to act on soon
DOT_M_FAIL="✗ "                       # marks a status line that is broken now
unset _dot_palette_e
