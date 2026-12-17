#!/bin/zsh
# shellcheck shell=bash
# Open the Mac shortcut guide in the browser (dotguide md: in the terminal;
# dotguide tip: one Daily row)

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

  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    printf '\033[2mtip\033[0m  \033[1m%s\033[0m  %s  \033[2m(dotguide)\033[0m\n' "$keys" "$what"
  else
    printf 'tip  %s  %s  (dotguide)\n' "$keys" "$what"
  fi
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

dotguide() {
  local dir="$HOME/.config/dotfiles/guide"

  case "${1:-}" in
    "")
      if [ ! -f "$dir/shortcuts.html" ]; then
        echo "dotguide: $dir/shortcuts.html not found; run 'chezmoi apply'." >&2
        return 1
      fi
      open "$dir/shortcuts.html"
      ;;
    md|--md|--markdown)
      if [ ! -f "$dir/shortcuts.md" ]; then
        echo "dotguide: $dir/shortcuts.md not found; run 'chezmoi apply'." >&2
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
        echo "dotguide: no Daily rows in $dir/shortcuts.md; run 'chezmoi apply'." >&2
        return 1
      fi
      ;;
    -h|--help)
      echo "Usage: dotguide [md|tip]"
      echo "  dotguide      Open the shortcut guide in the browser"
      echo "  dotguide md   Show the Markdown version in the terminal"
      echo "  dotguide tip  Print one Daily shortcut (also shown at shell start;"
      echo "                set DOTFILES_NO_TIP=1 in ~/.zshrc.local to stop that)"
      ;;
    *)
      echo "dotguide: unknown option '$1' (try 'dotguide --help')" >&2
      return 1
      ;;
  esac
}
