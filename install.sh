#!/bin/sh

# Bootstrap and install dotfiles on a fresh machine.
# Handles macOS (Xcode CLT + Homebrew), Linux (git + curl), then chezmoi.
#
# Usage:
#   sh -c "$(curl -fsSL https://raw.githubusercontent.com/pmgledhill102/dotfiles/main/install.sh)"
#   sh -c "$(curl -fsSL https://raw.githubusercontent.com/.../install.sh)" -- feature-branch

set -e

DEFAULT_BRANCH="main"
BRANCH_NAME="${1:-$DEFAULT_BRANCH}"
CHEZMOI_SOURCE_DIR="$HOME/.local/share/chezmoi"

# --- Platform-specific prerequisites ---
case "$(uname -s)" in
  Darwin*)
    echo "macOS detected"

    # Install Xcode Command Line Tools if not present (provides git, clang, make)
    if ! xcode-select -p >/dev/null 2>&1; then
      echo "Installing Xcode Command Line Tools (this may take a few minutes)..."
      # Non-interactive CLT install via softwareupdate
      touch /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
      CLT_PACKAGE=$(softwareupdate -l 2>/dev/null \
        | grep -o '.*Command Line Tools.*' \
        | sort -V | tail -1 \
        | sed 's/^[* ]*//' | sed 's/ *$//')
      if [ -n "$CLT_PACKAGE" ]; then
        softwareupdate -i "$CLT_PACKAGE" --verbose
      else
        echo "Error: Could not find Command Line Tools in softwareupdate."
        echo "Please install manually: xcode-select --install"
        rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
        exit 1
      fi
      rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
    fi
    echo "Xcode Command Line Tools: OK"

    # Install Homebrew if not present (also validates CLT is working)
    if ! command -v brew >/dev/null 2>&1; then
      echo "Installing Homebrew..."
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" # nosemgrep: bash.curl.security.curl-pipe-bash.curl-pipe-bash -- Homebrew official installer, run from HEAD by design
      # Add Homebrew to PATH for the remainder of this script
      if [ -f /opt/homebrew/bin/brew ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [ -f /usr/local/bin/brew ]; then
        eval "$(/usr/local/bin/brew shellenv)"
      fi
    fi
    echo "Homebrew: OK"

    # Install Rosetta 2 on Apple Silicon (required by many Intel-based apps)
    if [ "$(uname -m)" = "arm64" ] && ! /usr/bin/pgrep -q oahd; then
      echo "Installing Rosetta 2..."
      softwareupdate --install-rosetta --agree-to-license
    fi
    echo "Rosetta 2: OK"
    ;;

  Linux*)
    echo "Linux detected"
    # Ensure minimum prerequisites are available
    MISSING=""
    command -v git >/dev/null 2>&1 || MISSING="$MISSING git"
    command -v curl >/dev/null 2>&1 || MISSING="$MISSING curl"
    if [ -n "$MISSING" ]; then
      echo "Installing missing prerequisites:$MISSING"
      sudo apt-get update
      # shellcheck disable=SC2086
      sudo apt-get install -y $MISSING
    fi
    echo "Prerequisites: OK"

    # On WSL, appendWindowsPath=false (written by run_once_configure-wsl) only
    # takes effect after 'wsl --shutdown', so a first apply would otherwise run
    # with the whole Windows PATH. The Windows 'code' and npm on /mnt/c then
    # leak into the Linux setup (dotfiles#437). Drop /mnt/* entries so this
    # apply sees the same PATH every later shell will.
    if grep -qi microsoft /proc/version 2>/dev/null; then
      echo "WSL detected - removing Windows (/mnt/*) entries from PATH"
      PATH=$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/' | paste -sd: -)
      export PATH
    fi
    ;;
esac

# --- Clean existing chezmoi state ---
# Ensures init re-processes the config template (useful for re-installs)
if [ -d "$CHEZMOI_SOURCE_DIR" ]; then
  echo "Removing existing chezmoi source directory: $CHEZMOI_SOURCE_DIR"
  rm -rf "$CHEZMOI_SOURCE_DIR"
fi
if [ -d "$HOME/.config/chezmoi" ]; then
  echo "Removing existing chezmoi config: $HOME/.config/chezmoi"
  rm -rf "$HOME/.config/chezmoi"
fi

# --- Install chezmoi and apply dotfiles ---
# chezmoi comes from this repository's own installer, which pins a version and
# checks the download against a SHA-256, rather than from an installer piped
# to a shell. It is fetched from the same branch as the dotfiles.
echo "Installing chezmoi (pinned and checksum-verified)"
CHEZMOI_INSTALLER="$(mktemp)"
curl -fsSL --retry 3 -o "$CHEZMOI_INSTALLER" \
  "https://raw.githubusercontent.com/pmgledhill102/dotfiles/$BRANCH_NAME/scripts/install-chezmoi.sh"
sh "$CHEZMOI_INSTALLER" "$HOME/.local/bin"
rm -f "$CHEZMOI_INSTALLER"

echo "Running chezmoi installation from branch: $BRANCH_NAME"
"$HOME/.local/bin/chezmoi" init --apply --branch "$BRANCH_NAME" https://github.com/pmgledhill102/dotfiles.git

echo "Installation complete!"

# Print summary of installed custom shell functions, if any were deployed.
# Sources them in a clean zsh subshell (install.sh is POSIX sh) and invokes
# 'dotfuncs' to produce the list. Fail-safe — never blocks install.
if command -v zsh >/dev/null 2>&1 && [ -d "$HOME/.config/zsh/functions" ]; then
  echo ""
  zsh -c '
    [ -f "$HOME/.config/zsh/theme.zsh" ] && source "$HOME/.config/zsh/theme.zsh"
    for f in "$HOME/.config/zsh/functions"/*.zsh; do
      [ -f "$f" ] && source "$f"
    done
    command -v dotfuncs >/dev/null 2>&1 && dotfuncs
  ' 2>/dev/null || true
fi
