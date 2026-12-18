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

# Rectangle and Rectangle Pro are separate apps with separate preferences:
# Pro keeps its own under com.knollsoft.Hookshot and takes the same keys.
# A machine may have either or both, so each is configured, and a domain
# written for an app that is not installed is never read.
configure_rectangle() {
  app=$1
  domain=$2

  # The app reads its preferences at launch, so stop it first and start it
  # again afterwards. Wait for it to go: a write made while it is still
  # quitting can be lost.
  was_running=0
  if pgrep -x "$app" >/dev/null 2>&1; then
    was_running=1
    killall "$app" 2>/dev/null || true
    tries=0
    while pgrep -x "$app" >/dev/null 2>&1 && [ "$tries" -lt 20 ]; do
      sleep 0.25
      tries=$((tries + 1))
    done
  fi

  # Pressing a half or quarter shortcut again cycles the width: 1/2, 2/3,
  # 1/3. 0 is that behaviour; the app's own default moves the window to the
  # next display instead, which Control-Option-Command-arrow already does.
  defaults write "$domain" subsequentExecutionMode -int 0

  # Centre Half cycles the same three widths, centred.
  defaults write "$domain" centerHalfCycles -int 1

  # Centre Half has no shortcut out of the box. Control-Option-Shift-C:
  # key code 8 is C, and 917504 is Control + Option + Shift.
  defaults write "$domain" centerHalf -dict-add keyCode -float 8 modifierFlags -float 917504

  if [ "$was_running" = 1 ]; then
    open -g -a "$app" 2>/dev/null || true
  fi
}

configure_rectangle "Rectangle" com.knollsoft.Rectangle
configure_rectangle "Rectangle Pro" com.knollsoft.Hookshot

# macOS 15 added its own tiling when a window is dragged to a screen edge or
# to the top, and when Option is held. Off, so one tool answers a drag.
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false

echo "Window tiling settings applied. macOS may need a log out for its own tiling to switch off."
