#!/bin/zsh
# shellcheck shell=bash
# Zsh aliases
#
# Shell functions live in ~/.config/zsh/functions/ — one file per command.

# --- CLI tool defaults ---

# eza: modern ls replacement
if command -v eza >/dev/null 2>&1; then
  alias ls='eza'
  alias l='eza -l --git'
  alias ll='eza -l --git'
  alias la='eza -la --git'
  alias lt='eza --tree --level=2'
fi

# bat: use as default pager and cat replacement
if command -v bat >/dev/null 2>&1; then
  alias cat='bat --paging=never'
  export BAT_THEME="Dracula"
  export PAGER="bat"
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
fi

# gcloud: log in and refresh application-default credentials in one step
if command -v gcloud >/dev/null 2>&1; then
  alias gal='gcloud auth login --update-adc'
fi
