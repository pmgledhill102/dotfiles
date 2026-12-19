#!/bin/zsh
# shellcheck shell=bash disable=SC2154 # c_* and _dot_colour_names: theme.zsh
# The dotfiles' own commands (dot up, dot status, ...), and everything else they install

# Each subcommand lives in its own file in ~/.config/zsh/dot/, beside this
# functions directory, and defines _dot_cmd_<name>. The directory is found
# from this file's own path, so a test can source the repository's copy. A
# subcommand chezmoi did not deploy on this machine (xcode off macOS, brew
# where there is no Homebrew, guide where there is no guide) has no function,
# so the list, help and completion never offer it.
#
# The subcommands are not in functions/, so the scan below for "other
# commands" never lists them twice. They are named _dot_cmd_*, not _dot_*,
# because theme.zsh's output helpers (_dot_step, _dot_warn, ...) hold that
# prefix.

# shellcheck disable=SC2296,SC2298 # zsh: this file's own path, from the prompt escape %x
_DOT_LIB="${${(%):-%x}:A:h:h}/dot"
for _dot_file in "$_DOT_LIB"/*.zsh; do
  # shellcheck source=/dev/null
  [ -f "$_dot_file" ] && source "$_dot_file"
done
unset _dot_file

# Every subcommand, in the order the list shows them: name|group|description.
typeset -ga _dot_commands
_dot_commands=(
  "up|Dotfiles|pull and apply the dotfiles, update Oh My Zsh and plugins"
  "status|Dotfiles|version, last apply, what's waiting, pending changes"
  "guide|Dotfiles|open, page, tip or search the shortcut guide"
  "brew|Tools|bundle the Brewfile, then upgrade"
  "claude|Tools|set up Claude Code's MCP servers"
  "xcode|Tools|install or update Xcode and the iOS platform"
)

dot() {
  case "${1:-}" in
    "")
      # Graphviz's dot reads a graph on stdin when given no arguments.
      if [ ! -t 0 ] && _dot_graphviz >/dev/null; then
        command dot
        return
      fi
      _dot_list
      ;;
    help | -h | --help)
      shift
      if [ "$#" -eq 0 ]; then
        _dot_list
      elif typeset -f "_dot_cmd_$1" >/dev/null; then
        "_dot_cmd_$1" --help
      else
        echo "dot: no command '$1'. Run dot for the list." >&2
        return 2
      fi
      ;;
    version | --version)
      _dot_version
      ;;
    *)
      if [ -n "$1" ] && typeset -f "_dot_cmd_$1" >/dev/null; then
        local name="$1"
        shift
        "_dot_cmd_$name" "$@"
        return
      fi
      # A call shaped like Graphviz's (an option that is not ours, or a
      # file) goes to that program when it is installed. Programs and scripts
      # never see this function, so only a prompt needs the pass-through.
      case "$1" in
        -*) _dot_graphviz >/dev/null && { command dot "$@"; return; } ;;
        *) [ -f "$1" ] && _dot_graphviz >/dev/null && { command dot "$@"; return; } ;;
      esac
      echo "dot: no command '$1'. Run dot for the list." >&2
      return 2
      ;;
  esac
}

# _dot_graphviz: the path of an external dot (Graphviz), or 1 when none.
_dot_graphviz() {
  whence -p dot
}

# The version line, then every command these dotfiles install: dot's own, the
# other shell functions, and the scripts on PATH. Never fetches, so it is
# instant; the version line says how old its view of GitHub is.
_dot_list() {
  local "${_dot_colour_names[@]}" c_section="" c_own="" c_other="" c_script=""
  _dot_colour
  c_section="$c_head"
  if [ -n "$c_reset" ]; then
    c_own="$c_ok$c_bold"
    c_other="$c_cmd"
    c_script="$c_warn$c_bold"
  fi
  # _dot_headline's own styles: a bold line, not a heading.
  c_head="$c_bold"

  local src
  if src="$(_dot_source 2>/dev/null)"; then
    _dot_headline "$src" checked
  else
    printf '%sdotfiles%s  %sno chezmoi source found%s\n' "$c_head" "$c_reset" "$c_warn" "$c_reset"
  fi

  local group entry name rest shown
  for group in Dotfiles Tools; do
    shown=0
    for entry in "${_dot_commands[@]}"; do
      name="${entry%%|*}"
      rest="${entry#*|}"
      [ "${rest%%|*}" = "$group" ] || continue
      typeset -f "_dot_cmd_$name" >/dev/null || continue
      [ "$shown" -eq 1 ] || printf '\n%s%s%s\n' "$c_section" "$group" "$c_reset"
      shown=1
      # Named as typed (dot up, not up), so the list reads as commands. Escape
      # codes sit outside the width field so the columns still line up.
      printf '  %s%-11s%s %s\n' "$c_own" "dot $name" "$c_reset" "${rest#*|}"
    done
  done

  _dot_list_functions "${_DOT_LIB%/*}/functions"
  _dot_list_scripts "$HOME/.local/bin"

  printf '\n%sdot help <command> for its options · dot --version for the number%s\n' "$c_dim" "$c_reset"
}

# _dot_first_comment FILE [NAME]: the description from a file's first comment
# line after the shebang and shellcheck pragma. Scripts open with
# "name — description", so NAME, when given, is stripped from the front.
_dot_first_comment() {
  awk -v n="${2:-}" '
    /^#!/           { next }
    /^# shellcheck/ { next }
    /^#[[:space:]]/ {
      sub(/^#[[:space:]]*/, "")
      if (n != "") {
        # An alternation, not a bracket: a byte-wise awk (mawk) reads the
        # em dash in [-—] as three separate bytes and strips only one.
        sub("^" n "[[:space:]]*(-|—)[[:space:]]*", "")
        sub(/\.$/, "")
        $0 = toupper(substr($0, 1, 1)) substr($0, 2)
      }
      print
      exit
    }
  ' "$1"
}

# The shell functions these dotfiles install, other than dot itself.
_dot_list_functions() {
  local dir="$1" file name shown=0
  [ -d "$dir" ] || return 0
  for file in "$dir"/*.zsh; do
    [ -f "$file" ] || continue
    name="${file##*/}"
    name="${name%.zsh}"
    [ "$name" = dot ] && continue
    [ "$shown" -eq 1 ] || printf '\n%sOther commands%s\n' "$c_section" "$c_reset"
    shown=1
    printf '  %s%-11s%s %s\n' "$c_other" "$name" "$c_reset" "$(_dot_first_comment "$file")"
  done
}

# The standalone scripts these dotfiles install onto PATH. ~/.local/bin also
# holds the chezmoi binary and personal symlinks into project checkouts, so
# only regular files with a shebang and a description are listed.
_dot_list_scripts() {
  local dir="$1" file name desc shown=0
  [ -d "$dir" ] || return 0
  for file in "$dir"/*; do
    [ -f "$file" ] && [ ! -L "$file" ] || continue
    head -n 1 "$file" | grep -q '^#!' || continue
    name="${file##*/}"
    desc="$(_dot_first_comment "$file" "$name")"
    [ -n "$desc" ] || continue
    [ "$shown" -eq 1 ] || printf '\n%sScripts%s\n' "$c_section" "$c_reset"
    shown=1
    printf '  %s%-21s%s %s\n' "$c_script" "$name" "$c_reset" "$desc"
  done
}

# Tab completion: the subcommands this machine has, then each one's options.
# Oh My Zsh has run compinit before .zshrc sources this file; where nothing
# has, compdef does not exist and dot simply has no completion. Not named
# _dot, which is close to zsh's own Graphviz completion.
_dot_complete() {
  local -a cmds opts
  local entry name rest
  for entry in "${_dot_commands[@]}"; do
    name="${entry%%|*}"
    rest="${entry#*|}"
    typeset -f "_dot_cmd_$name" >/dev/null || continue
    cmds+=("$name:${rest#*|}")
  done
  cmds+=("help:every command, or one command's options")

  # shellcheck disable=SC2154 # CURRENT and words: set by zsh's completion system
  if [ "$CURRENT" -eq 2 ]; then
    _describe 'dot command' cmds
    return
  fi
  # shellcheck disable=SC2034 # opts is read by name, by _describe
  case "${words[2]}" in
    up) opts=('--candidate:install the publish still in the install test' '--all:then run dot brew') ;;
    status) opts=('--offline:skip the fetch') ;;
    guide) opts=('md:the Markdown version, in the terminal' 'tip:one Daily shortcut') ;;
    help) opts=("${cmds[@]}") ;;
    *) return 1 ;;
  esac
  [ "$CURRENT" -eq 3 ] && _describe 'option' opts
}
if typeset -f compdef >/dev/null 2>&1; then
  compdef _dot_complete dot
fi
