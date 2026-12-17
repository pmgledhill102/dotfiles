#!/bin/zsh
# shellcheck shell=bash
# Pick the AWS profile for this terminal only (awsp name; awsx clears it)
#
# A terminal has no AWS profile until one is picked here, so a command run in
# the wrong tab fails for want of a profile instead of reaching whichever
# account is the default. That needs ~/.aws/config to have no [default]
# profile. The prompt shows the profile and region once one is set, and a red
# PROD badge when its name contains "prod".
#
# ~/.aws/config is not managed by the dotfiles: account details stay on the
# machine.

if command -v aws >/dev/null 2>&1; then

  awsp() {
    local profile="${1:-}" profiles

    if [ -z "$profile" ]; then
      profiles="$(aws configure list-profiles 2>/dev/null)"
      if [ -z "$profiles" ]; then
        echo "awsp: no AWS profiles yet. Create one with: aws login --profile <name>" >&2
        return 1
      fi
      if command -v fzf >/dev/null 2>&1; then
        profile="$(printf '%s\n' "$profiles" | fzf --prompt='AWS profile> ' --height=40%)" || return 1
      else
        printf '%s\n' "$profiles"
        echo "awsp: fzf not found; pick one with: awsp <name>" >&2
        return 1
      fi
    elif ! aws configure list-profiles 2>/dev/null | grep -qxF -- "$profile"; then
      echo "awsp: no profile named '$profile' (awsp with no name lists them)" >&2
      return 1
    fi

    export AWS_PROFILE="$profile"
    # A region set by hand would outlive the profile it was meant for.
    unset AWS_REGION AWS_DEFAULT_REGION

    # Say so now if the profile cannot sign requests, rather than at the first
    # real command. Quiet on success: the account ID stays off the screen.
    if ! aws sts get-caller-identity >/dev/null 2>&1; then
      echo "awsp: '$profile' has no valid credentials. Sign in with: aws login --profile $profile" >&2
    fi
  }

  awsx() {
    unset AWS_PROFILE AWS_REGION AWS_DEFAULT_REGION
  }

  # Tab completion for aws itself, from the completer the CLI ships.
  if command -v aws_completer >/dev/null 2>&1 && [[ -o interactive ]]; then
    autoload -Uz bashcompinit && bashcompinit
    complete -C "$(command -v aws_completer)" aws
  fi

fi
