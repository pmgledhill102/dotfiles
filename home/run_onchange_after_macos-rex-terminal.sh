#!/bin/sh
# Rex's Terminal font: the JetBrains Mono Nerd Font NL (no ligatures) variant
# at 13.5 pt, style Regular. The Brewfile's font-jetbrains-mono-nerd-font cask
# installs that variant.
#
# chezmoi re-runs this whenever its contents change, so every line must be
# safe to run again. It writes preferences and nothing else.
#
# Rex keeps its settings as preferences in com.superlogical.rex, not in a
# file, so they go in with `defaults write`. The plist itself is not managed:
# Rex also stores machine state there (server routes, sync hosts, window
# positions) that must not be copied between machines.
#
# Style needs no key: Rex stores only the family name, and shows that as
# Regular.
#
# Rex is not quit here, unlike Rectangle: `chezmoi apply` is usually running
# inside a Rex terminal, so quitting Rex would end the apply. A running Rex
# shows the new font after it is reopened.

set -eu

case "$(uname -s)" in
  Darwin) ;;
  *) exit 0 ;;
esac

REX=com.superlogical.rex

defaults write "$REX" Workspace.terminalFontName -string "JetBrainsMonoNL Nerd Font Mono"
defaults write "$REX" Workspace.terminalFontPointSize -float 13.5

# Asked by bundle id, which does not depend on the app's process name, and
# `is running` never launches the app.
if [ "$(osascript -e "application id \"$REX\" is running" 2>/dev/null || true)" = true ]; then
  echo "Rex terminal font set. Quit and reopen Rex to see it."
else
  echo "Rex terminal font set."
fi
