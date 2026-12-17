#!/bin/zsh
# shellcheck shell=bash
# Pick the gcloud configuration for this terminal only (gcpp name; gcpx clears it)
#
# Sets CLOUDSDK_ACTIVE_CONFIG_NAME, which gcloud reads ahead of the global
# active configuration, so one terminal can point at another project without
# changing what every other terminal sees. The prompt shows the configuration
# only in a terminal that has picked one, and a red PROD badge when its name or
# project contains "prod".
#
# 'gcpp', not 'gcp': Oh My Zsh's git plugin already has gcp (git cherry-pick).

if command -v gcloud >/dev/null 2>&1; then

  gcpp() {
    local name="${1:-}" names

    names="$(gcloud config configurations list --format='value(name)' 2>/dev/null)"
    if [ -z "$names" ]; then
      echo "gcpp: no gcloud configurations yet. Create one with: gcloud config configurations create <name>" >&2
      return 1
    fi

    if [ -z "$name" ]; then
      if command -v fzf >/dev/null 2>&1; then
        name="$(printf '%s\n' "$names" | fzf --prompt='gcloud configuration> ' --height=40%)" || return 1
      else
        printf '%s\n' "$names"
        echo "gcpp: fzf not found; pick one with: gcpp <name>" >&2
        return 1
      fi
    elif ! printf '%s\n' "$names" | grep -qxF -- "$name"; then
      echo "gcpp: no configuration named '$name' (gcpp with no name lists them)" >&2
      return 1
    fi

    export CLOUDSDK_ACTIVE_CONFIG_NAME="$name"
  }

  gcpx() {
    unset CLOUDSDK_ACTIVE_CONFIG_NAME
  }

fi
