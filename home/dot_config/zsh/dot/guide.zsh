#!/bin/zsh
# shellcheck shell=bash disable=SC2154 # c_* and _dot_colour_names: theme.zsh
# dot guide: open the Mac shortcut guide in the browser (md: in the terminal;
# tip: one Daily row; <words>: search it)

# Print one random row from the guide's Daily rows, read from the rendered
# Markdown so a machine only ever sees a tip for something it has. Pure shell,
# no subprocess: this runs at every shell start. Returns 1 with no output when
# the guide is missing or has no Daily rows.
_dotguide_tip() {
  local file="$HOME/.config/dotfiles/guide/shortcuts.md"
  local line keys what
  local -a rows
  rows=()

  [ -r "$file" ] || return 1
  while IFS= read -r line; do
    case "$line" in
      '| '*' | **Daily.** '*' |') rows+=("$line") ;;
    esac
  done < "$file"
  [ "${#rows[@]}" -gt 0 ] || return 1

  # zsh arrays count from 1.
  line="${rows[$((RANDOM % ${#rows[@]} + 1))]}"
  keys="${line%% | \*\*Daily.\*\* *}"
  keys="${keys#| }"
  what="${line#* | \*\*Daily.\*\* }"
  what="${what% |}"
  # Drop the Markdown: code ticks, and the escape a table needs on a pipe.
  keys="${keys//\`/}"
  what="${what//\`/}"
  keys="${keys//\\|/|}"
  what="${what//\\|/|}"

  local "${_dot_colour_names[@]}"
  _dot_colour
  printf '%stip%s  %s%s%s  %s  %s(dot guide)%s\n' "$c_dim" "$c_reset" \
    "$c_bold" "$keys" "$c_reset" "$what" "$c_dim" "$c_reset"
}

# The tip at shell start, called from the end of .zshrc. Silent unless a person
# is looking at a terminal: not in scripts or pipes, not in CI, not in an agent's
# shell, and not when DOTFILES_NO_TIP is set (in ~/.zshrc.local). Never fails.
_dotguide_startup_tip() {
  [[ -o interactive ]] || return 0
  [ -t 1 ] || return 0
  [ -z "${CI:-}${CLAUDECODE:-}${CODEX_SANDBOX:-}${DOTFILES_NO_TIP:-}" ] || return 0
  _dotguide_tip 2>/dev/null
  return 0
}

# One line per guide row that matches the words, for a picker or for printing:
# the command to put on the prompt (- for a key press), a tab, then the
# row laid out for reading. Matches all the words, in any order, ignoring
# case, anywhere in the row. Reads the index chezmoi renders beside the guide.
_dotguide_rows() {
  local file="$HOME/.config/dotfiles/guide/shortcuts.tsv"
  local command keys _title text section
  [ -r "$file" ] || return 2
  # awk picks the rows; zsh lays them out, because it pads by character and
  # awk pads by byte, which leaves the key glyphs out of line.
  awk -F '\t' -v query="$*" '
    BEGIN { n = split(tolower(query), words, " ") }
    {
      line = tolower($0)
      for (i = 1; i <= n; i++) if (index(line, words[i]) == 0) next
      print
    }
  ' "$file" | while IFS=$'\t' read -r command keys _title text section; do
    # shellcheck disable=SC2296 # zsh padding flag, not bash
    printf '%s\t%s  %s  [%s]\n' "$command" "${(r:22:)keys}" "$text" "$section"
  done
}

# Search the guide. One match, or one picked in fzf, goes on the prompt ready
# to edit and run when it is a command; a key press is printed, since there is
# nothing to type. Without fzf, or off a terminal, every match is printed.
_dotguide_search() {
  local rows pick command
  rows="$(_dotguide_rows "$@")"
  if [ $? -eq 2 ]; then
    echo "dot guide: no search index at ~/.config/dotfiles/guide/shortcuts.tsv; run 'chezmoi apply'." >&2
    return 1
  fi
  if [ -z "$rows" ]; then
    echo "dot guide: nothing in the guide matches '$*'" >&2
    return 1
  fi

  if [ -t 0 ] && [ -t 1 ] && command -v fzf >/dev/null 2>&1; then
    # --select-1 skips the picker when only one row matched.
    pick="$(printf '%s\n' "$rows" | fzf --delimiter='\t' --with-nth=2.. --select-1 \
      --no-sort --height=60% --prompt='guide> ')" || return 0
    command="${pick%%$'\t'*}"
    if [ "$command" != "-" ] && [[ -o interactive ]]; then
      print -z -- "$command"
    else
      printf '%s\n' "${pick#*$'\t'}"
    fi
  else
    printf '%s\n' "$rows" | cut -f2-
  fi
}

_dot_cmd_guide() {
  local dir="$HOME/.config/dotfiles/guide"

  case "${1:-}" in
    "")
      if [ ! -f "$dir/shortcuts.html" ]; then
        echo "dot guide: $dir/shortcuts.html not found; run 'chezmoi apply'." >&2
        return 1
      fi
      open "$dir/shortcuts.html"
      ;;
    md|--md|--markdown)
      if [ ! -f "$dir/shortcuts.md" ]; then
        echo "dot guide: $dir/shortcuts.md not found; run 'chezmoi apply'." >&2
        return 1
      fi
      # mdcp (from mdc.zsh) pages rendered Markdown; fall back to bat, then less.
      if command -v mdcp >/dev/null 2>&1; then
        mdcp "$dir/shortcuts.md"
      elif command -v bat >/dev/null 2>&1; then
        bat --language=markdown "$dir/shortcuts.md"
      else
        less "$dir/shortcuts.md"
      fi
      ;;
    tip|--tip)
      if ! _dotguide_tip; then
        echo "dot guide: no Daily rows in $dir/shortcuts.md; run 'chezmoi apply'." >&2
        return 1
      fi
      ;;
    -h|--help)
      echo "usage: dot guide [md|tip|<words>]"
      echo "  dot guide          Open the shortcut guide in the browser"
      echo "  dot guide md       Show the Markdown version in the terminal"
      echo "  dot guide tip      Print one Daily shortcut (also shown at shell start;"
      echo "                     set DOTFILES_NO_TIP=1 in ~/.zshrc.local to stop that)"
      echo "  dot guide <words>  Search the guide: 'dot guide clipboard', 'dot guide git push'."
      echo "                     A command you pick lands on the prompt, ready to run"
      echo "  dot guide -- md    Search for a word that is also a subcommand"
      ;;
    --)
      shift
      if [ "$#" -eq 0 ]; then
        echo "dot guide: nothing to search for after --" >&2
        return 2
      fi
      _dotguide_search "$@"
      ;;
    -*)
      echo "dot guide: unknown option '$1' (try dot help guide)" >&2
      return 2
      ;;
    *)
      _dotguide_search "$@"
      ;;
  esac
}
