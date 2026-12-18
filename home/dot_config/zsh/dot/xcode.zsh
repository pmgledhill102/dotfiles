#!/bin/zsh
# shellcheck shell=bash
# dot xcode: install/update Xcode via xcodes, select the toolchain, download the iOS platform

_dot_cmd_xcode() {
  case "${1:-}" in
    -h | --help)
      echo "usage: dot xcode"
      echo "Installs or updates the latest Xcode with xcodes, selects it, and downloads"
      echo "the iOS platform. Interactive: it asks for your Apple ID. macOS only."
      return 0
      ;;
    "") ;;
    *)
      echo "dot xcode: unknown option: $1 (try dot help xcode)" >&2
      return 2
      ;;
  esac
  if [ "$(uname -s)" != "Darwin" ]; then
    _dot_error "dot xcode is macOS-only."
    return 1
  fi

  if ! command -v xcodes >/dev/null 2>&1; then
    _dot_error "xcodes not found — run 'dot brew' first."
    return 1
  fi

  # Xcode downloads come from Apple and need an Apple ID + 2FA, so this
  # can never run unattended the way dot brew does.
  if [ ! -t 0 ]; then
    _dot_error "dot xcode requires an interactive shell (Apple ID sign-in)."
    return 1
  fi

  if ! command -v aria2c >/dev/null 2>&1; then
    _dot_note "aria2 not installed — download will be 3-5x slower."
    echo "      'dot brew' installs it from the Brewfile."
  fi

  _dot_step "Currently installed Xcode versions:"
  xcodes installed || echo "  (none)"

  # 'xcodes update' dumps the entire catalogue (every Xcode back to 1.0) to
  # stdout. Only the refresh matters here; stderr stays open for real errors.
  echo
  _dot_step "Refreshing available version list..."
  xcodes update >/dev/null

  # xcodes no-ops if the latest release is already installed. --select points
  # xcode-select at it either way, which is the part that silently stays on
  # CommandLineTools otherwise.
  echo
  _dot_step "Installing latest Xcode (prompts for Apple ID)..."
  if ! xcodes install --latest --select --experimental-unxip; then
    _dot_error "Xcode install failed."
    return 1
  fi

  echo
  _dot_step "Active toolchain: $(xcode-select -p)"

  # A fresh Xcode ships with no simulator runtimes; they are a separate
  # multi-GB download. xcodebuild no-ops when the platform is already
  # current, so this is safe to run on every invocation.
  echo
  _dot_step "Downloading iOS platform (simulator runtime)..."
  if ! xcodebuild -downloadPlatform iOS; then
    _dot_warn "iOS platform download failed."
    echo "         Retry with: xcodebuild -downloadPlatform iOS"
  fi

  local runtimes
  runtimes="$(xcrun simctl list runtimes 2>/dev/null | grep -c '^iOS\|^watchOS\|^tvOS\|^visionOS')"
  echo
  _dot_step "${runtimes} simulator runtime(s) installed."

  echo
  _dot_done "Xcode up to date."
}
