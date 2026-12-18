#!/bin/zsh
# shellcheck shell=bash
# dot claude: configure Claude Code MCP servers (interactive, personal machines only)

_dot_cmd_claude() {
  case "${1:-}" in
    -h | --help)
      echo "usage: dot claude"
      echo "Sets up Claude Code's MCP servers: GitHub from your gh token, and Google"
      echo "Developer Knowledge with its key from Bitwarden. Interactive."
      return 0
      ;;
    "") ;;
    *)
      echo "dot claude: unknown option: $1 (try dot help claude)" >&2
      return 2
      ;;
  esac
  if ! command -v claude >/dev/null 2>&1; then
    _dot_error "Claude Code CLI is not installed."
    return 1
  fi

  if [ ! -t 0 ]; then
    _dot_error "dot claude requires an interactive shell."
    return 1
  fi

  _dot_step "Claude Code MCP server setup"

  local configured
  configured="$(claude mcp list 2>/dev/null)"

  # --- GitHub MCP (local binary + token from gh auth) ---
  if echo "$configured" | grep -q "github"; then
    echo
    _dot_step "GitHub MCP: already configured — skipping"
  else
    printf "\nConfigure GitHub MCP server? (y/n) "
    read -r answer
    if [ "$answer" = "y" ]; then
      if ! command -v github-mcp-server >/dev/null 2>&1; then
        _dot_warn "github-mcp-server not found — run 'dot brew' first"
      elif ! command -v gh >/dev/null 2>&1; then
        _dot_warn "gh CLI not found — skipping GitHub MCP"
      else
        local gh_token
        gh_token="$(gh auth token 2>/dev/null)"
        if [ -z "$gh_token" ]; then
          _dot_warn "gh auth token not available — run 'gh auth login' first"
        else
          _dot_step "Adding GitHub MCP server (local binary + gh auth token)..."
          claude mcp add-json github \
            "{\"type\":\"stdio\",\"command\":\"github-mcp-server\",\"args\":[\"stdio\"],\"env\":{\"GITHUB_PERSONAL_ACCESS_TOKEN\":\"$gh_token\"}}" \
            -s user
          _dot_step "GitHub MCP server configured."
        fi
      fi
    else
      echo "Skipping GitHub MCP."
    fi
  fi

  # Note: Google Calendar and Gmail MCP are first-party Claude.ai
  # integrations managed via Claude's own OAuth — not configured here.

  # --- Google Developer Knowledge API ---
  if echo "$configured" | grep -q "google-developer-knowledge"; then
    echo
    _dot_step "Google Developer Knowledge MCP: already configured — skipping"
  else
    printf "\nConfigure Google Developer Knowledge MCP server? (y/n) "
    read -r answer
    if [ "$answer" = "y" ]; then
      local dk_key
      dk_key="$(_claudeup_bw_get "claude-mcp-google-developer-knowledge-api-key")"
      if [ -z "$dk_key" ]; then
        _dot_warn "could not retrieve API key — skipping Google Developer Knowledge MCP"
      else
        claude mcp add-json google-developer-knowledge \
          "{\"type\":\"http\",\"url\":\"https://developerknowledge.googleapis.com/mcp\",\"headers\":{\"X-Goog-Api-Key\":\"$dk_key\"}}" \
          -s user
        _dot_step "Google Developer Knowledge MCP server configured."
      fi
    else
      echo "Skipping Google Developer Knowledge MCP."
    fi
  fi

  echo
  _dot_done "MCP server setup complete."
  echo "Run 'claude mcp list' to verify."
}

# Helper: retrieve a secret from Bitwarden (unlocks once per dot claude run)
_claudeup_bw_get() {
  local item_name="$1"

  if ! command -v bw >/dev/null 2>&1; then
    echo ""
    _dot_error "Bitwarden CLI not found — install with 'brew install bitwarden-cli'" >&2
    return 1
  fi
  if ! command -v jq >/dev/null 2>&1; then
    _dot_error "jq not found — install with 'brew install jq'" >&2
    return 1
  fi

  # Login if needed
  if ! bw login --check >/dev/null 2>&1; then
    echo "Logging in to Bitwarden..." >&2
    bw login >&2
  fi

  # Unlock once per session (reuse BW_SESSION if already set)
  if [ -z "${BW_SESSION:-}" ]; then
    echo "Unlocking Bitwarden vault..." >&2
    BW_SESSION=$(bw unlock --raw)
    export BW_SESSION
  fi

  # Exact name only: `bw get notes NAME` searches, and returns whichever
  # single item contains NAME (#548). Anything but one match prints nothing.
  bw list items --search "$item_name" --session "$BW_SESSION" 2>/dev/null |
    jq -r --arg n "$item_name" 'map(select(.name == $n)) | if length == 1 then .[0].notes // empty else empty end' 2>/dev/null
}
