#!/bin/sh
# Window tiling on macOS: macOS's own edge-drag tiling turned off, so only
# Rectangle snaps a dragged window. Rectangle itself is left on its defaults.
#
# chezmoi re-runs this whenever its contents change, so every line must be
# safe to run again. It writes preferences and nothing else.

set -eu

case "$(uname -s)" in
  Darwin) ;;
  *) exit 0 ;;
esac

# An earlier version of this script changed three Rectangle settings (width
# cycling on repeated half shortcuts, the same for Centre Half, and a Centre
# Half shortcut). Put Rectangle and Rectangle Pro back on their own defaults
# where those were written. Pro keeps its preferences under
# com.knollsoft.Hookshot. A key that is absent makes `defaults delete` fail,
# which is the normal case on a new machine.
restore_rectangle_defaults() {
  app=$1
  domain=$2
  changed=0
  for key in subsequentExecutionMode centerHalfCycles centerHalf; do
    if defaults delete "$domain" "$key" 2>/dev/null; then
      changed=1
    fi
  done
  # The app reads its preferences at launch, so restart it only if something
  # was removed and it is running.
  if [ "$changed" = 1 ] && pgrep -x "$app" >/dev/null 2>&1; then
    killall "$app" 2>/dev/null || true
    sleep 1
    open -g -a "$app" 2>/dev/null || true
  fi
}

restore_rectangle_defaults "Rectangle" com.knollsoft.Rectangle
restore_rectangle_defaults "Rectangle Pro" com.knollsoft.Hookshot

# macOS 15 added its own tiling when a window is dragged to a screen edge or
# to the top, and when Option is held. Off, so one tool answers a drag.
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false

echo "Window tiling settings applied. macOS may need a log out for its own tiling to switch off."
