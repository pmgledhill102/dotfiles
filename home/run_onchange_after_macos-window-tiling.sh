#!/bin/sh
# Window tiling on macOS: Rectangle's settings for a wide screen, and macOS's
# own edge-drag tiling turned off so only Rectangle snaps a dragged window.
#
# chezmoi re-runs this whenever its contents change, so every line must be
# safe to run again. It writes preferences and nothing else.
#
# Rectangle's settings go in with `defaults write`, not as a managed JSON
# file: Rectangle imports RectangleConfig.json once at launch and then renames
# it, so a managed copy would come back and be re-imported on every apply.

set -eu

case "$(uname -s)" in
  Darwin) ;;
  *) exit 0 ;;
esac

RECTANGLE=com.knollsoft.Rectangle

# Rectangle reads its preferences at launch and may write them back when it
# quits, so stop it first and start it again afterwards.
was_running=0
if pgrep -x Rectangle >/dev/null 2>&1; then
  was_running=1
  killall Rectangle 2>/dev/null || true
fi

# Pressing a half or quarter shortcut again cycles the width: 1/2, 2/3, 1/3.
# 0 is that behaviour; Rectangle's own default moves the window to the next
# display instead, which Control-Option-Command-arrow already does.
defaults write "$RECTANGLE" subsequentExecutionMode -int 0

# Centre Half cycles the same three widths, centred.
defaults write "$RECTANGLE" centerHalfCycles -int 1

# Centre Half has no shortcut out of the box. Control-Option-Shift-C:
# key code 8 is C, and 917504 is Control + Option + Shift.
defaults write "$RECTANGLE" centerHalf -dict-add keyCode -float 8 modifierFlags -float 917504

# macOS 15 added its own tiling when a window is dragged to a screen edge or
# to the top, and when Option is held. Off, so one tool answers a drag.
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false

if [ "$was_running" = 1 ]; then
  open -g -a Rectangle 2>/dev/null || true
fi

echo "Window tiling settings applied. macOS may need a log out for its own tiling to switch off."
