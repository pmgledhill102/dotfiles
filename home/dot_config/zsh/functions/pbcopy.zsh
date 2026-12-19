#!/bin/zsh
# shellcheck shell=bash
# pbcopy on Linux: the macOS habit `cmd | pbcopy` on WSL, Wayland, X11 and SSH.
#
# macOS has the real one, so nothing is defined there and /usr/bin/pbcopy wins.
# The backend is chosen at call time, not when this file is sourced: a tmux
# server outlives the DISPLAY, WAYLAND_DISPLAY and SSH_CONNECTION of the shell
# that started it, so a choice made at source time goes stale.
#
#   WSL      clip.exe by absolute path. appendWindowsPath=false
#            (run_once_configure-wsl.sh.tmpl) keeps it off PATH, but interop
#            still runs it. clip.exe reads the legacy code page, so the text
#            goes over as UTF-16LE to keep non-ASCII intact.
#   Wayland  wl-copy (wl-clipboard)
#   X11      xclip -selection clipboard: without -selection, xclip writes the
#            middle-click PRIMARY selection instead
#   else     OSC 52, which asks the local terminal to set its clipboard, so it
#            works over SSH (Windows Terminal, iTerm2, kitty, WezTerm, recent
#            VTE). Under tmux it needs `set -g set-clipboard on`, and some
#            terminals cap the payload (around 100 KB). It writes to /dev/tty,
#            not stdout, so the escape still reaches the terminal when stdout
#            is redirected.

[[ "$(uname -s)" == Darwin ]] && return

pbcopy() {
  local win=/mnt/c/Windows/System32
  if grep -qi microsoft /proc/version 2>/dev/null && [[ -x "$win/clip.exe" ]]; then
    iconv -f utf-8 -t utf-16le | "$win/clip.exe"
  elif [[ -n "$WAYLAND_DISPLAY" ]] && command -v wl-copy >/dev/null 2>&1; then
    wl-copy
  elif [[ -n "$DISPLAY" ]] && command -v xclip >/dev/null 2>&1; then
    xclip -selection clipboard
  else
    printf '\033]52;c;%s\a' "$(base64 -w0)" >/dev/tty
  fi
}
