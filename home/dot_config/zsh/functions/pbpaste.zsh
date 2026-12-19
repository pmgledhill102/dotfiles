#!/bin/zsh
# shellcheck shell=bash
# pbpaste on Linux, in the same order as pbcopy.zsh, chosen at call time.
#
# macOS has the real one, so nothing is defined there. On WSL, Get-Clipboard
# takes half a second or so to start and ends with a newline; the CR of every
# CRLF is stripped. OSC 52 has no portable read, so with no local clipboard
# (SSH, a plain tty) this says so and returns 1.

[[ "$(uname -s)" == Darwin ]] && return

pbpaste() {
  local ps=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  if grep -qi microsoft /proc/version 2>/dev/null && [[ -x "$ps" ]]; then
    "$ps" -NoLogo -NoProfile -Command Get-Clipboard | sed 's/\r$//'
  elif [[ -n "$WAYLAND_DISPLAY" ]] && command -v wl-paste >/dev/null 2>&1; then
    wl-paste --no-newline
  elif [[ -n "$DISPLAY" ]] && command -v xclip >/dev/null 2>&1; then
    xclip -selection clipboard -o
  else
    echo "pbpaste: no clipboard here (no WSL, Wayland or X11 session); OSC 52 cannot read one back" >&2
    return 1
  fi
}
