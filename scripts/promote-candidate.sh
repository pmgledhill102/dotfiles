#!/bin/sh
# promote-candidate.sh — move the public main to a candidate that passed.
#
# Usage: promote-candidate.sh [--check] <tested-sha>
#
# Runs in the public repository's Install workflow (ADR-0023), in a checkout
# of that repository with full history whose `origin` is the repository
# itself. Published there by name, from scripts/publish-paths.txt.
#
# Three outcomes:
#
#   fast-forward  main has not moved since the candidate was built. main
#                 becomes <tested-sha>.
#   agent merge   main has moved, but only under agent/: the other source
#                 published agent config while the matrix ran. main becomes a
#                 new commit whose parents are main and <tested-sha>, whose
#                 tree is <tested-sha>'s outside agent/ and main's inside it.
#                 Nothing outside agent/ differs from what was tested, and
#                 agent/ is never tested from the candidate anyway: machines,
#                 and the matrix, fetch it from main's archive at apply time.
#   refused       main moved outside agent/, or does not descend from the
#                 candidate's base. main is left alone; re-run the source's
#                 publish workflow to rebuild the candidate.
#
# A tested commit main already contains (a re-run) is a no-op.
#
# Nothing is ever force-pushed. If main moves again between the fetch and the
# push, the push is rejected and the whole decision is taken again.
#
# --check decides without pushing or committing, so the workflow can refuse
# before it mints a token. Exit 0 if promotable, 1 if refused.
#
# Environment:
#   PROMOTE_GIT_NAME, PROMOTE_GIT_EMAIL   identity for an agent merge commit
#   PROMOTE_MAX_ATTEMPTS  default 5
#   PROMOTE_RETRY_SLEEP   seconds, multiplied by the attempt number; default 3
#   GITHUB_STEP_SUMMARY   written to when set
#
# Push credentials come from the caller's environment (GIT_CONFIG_* header),
# never from this script.

set -eu

MESSAGE="Promote dotfiles onto agent config"

die() {
  printf 'promote-candidate: %s\n' "$1" >&2
  exit 2
}

summary() { # LINE...
  [ -n "${GITHUB_STEP_SUMMARY:-}" ] || return 0
  printf '%s\n' "$@" >>"$GITHUB_STEP_SUMMARY"
}

check_only=0
if [ "${1:-}" = "--check" ]; then
  check_only=1
  shift
fi
[ $# -eq 1 ] || {
  echo "usage: promote-candidate.sh [--check] <tested-sha>" >&2
  exit 2
}

tested="$(git rev-parse -q --verify "$1^{commit}")" || die "not a commit here: $1"
MAX="${PROMOTE_MAX_ATTEMPTS:-5}"
PAUSE="${PROMOTE_RETRY_SLEEP:-3}"
export GIT_TERMINAL_PROMPT=0

idx="$(mktemp)"
trap 'rm -f "$idx"' EXIT

# plan: fetch main and decide. Sets kind (ff, already, merge or refused), main,
# and reason when refused.
plan() {
  git fetch -q origin main
  main="$(git rev-parse FETCH_HEAD)"
  reason=""
  if git merge-base --is-ancestor "$main" "$tested"; then
    kind=ff
    return 0
  fi
  if git merge-base --is-ancestor "$tested" "$main"; then
    kind=already
    return 0
  fi
  # publish-tree.sh always builds the candidate with main as its first parent.
  kind=refused
  if ! base="$(git rev-parse -q --verify "$tested^1")"; then
    reason="the candidate has no parent, so there is no base to compare main with"
    return 0
  fi
  if ! git merge-base --is-ancestor "$base" "$main"; then
    reason="main ($main) does not descend from the candidate's base ($base)"
    return 0
  fi
  moved="$(git diff --name-only "$base" "$main" -- . ':(exclude,top)agent')"
  if [ -n "$moved" ]; then
    reason="main moved outside agent/ since the candidate was built: $(printf '%s' "$moved" | head -n 5 | tr '\n' ' ')"
    return 0
  fi
  kind=merge
}

# merge_commit: the tested tree with main's agent/, on main and the candidate.
merge_commit() {
  rm -f "$idx"
  GIT_INDEX_FILE="$idx" git read-tree "$tested"
  GIT_INDEX_FILE="$idx" git rm -rq --cached --ignore-unmatch -- ':(top)agent'
  if git cat-file -e "$main:agent" 2>/dev/null; then
    GIT_INDEX_FILE="$idx" git read-tree --prefix=agent/ "$main:agent"
  fi
  tree="$(GIT_INDEX_FILE="$idx" git write-tree)"

  # The guarantee, checked rather than assumed: outside agent/ this is exactly
  # what was tested, and inside it exactly what main holds.
  [ -z "$(git diff --name-only "$tested" "$tree" -- . ':(exclude,top)agent')" ] \
    || die "the merge tree differs from the tested commit outside agent/"
  [ -z "$(git diff --name-only "$main" "$tree" -- ':(top)agent')" ] \
    || die "the merge tree's agent/ differs from main's"

  name="${PROMOTE_GIT_NAME:-dotfiles-promote}"
  email="${PROMOTE_GIT_EMAIL:-dotfiles-promote@users.noreply.github.com}"
  printf '%s\n' "$MESSAGE" | GIT_AUTHOR_NAME="$name" GIT_AUTHOR_EMAIL="$email" \
    GIT_COMMITTER_NAME="$name" GIT_COMMITTER_EMAIL="$email" \
    git -c commit.gpgsign=false commit-tree "$tree" -p "$main" -p "$tested"
}

refuse() {
  summary "### Not promoted" "" "$reason" "" \
    "main is unchanged. Re-run the source's publish workflow to rebuild the candidate on the new main."
  printf '::error::Not promoted: %s\n' "$reason"
  exit 1
}

if [ "$check_only" -eq 1 ]; then
  plan
  case "$kind" in
    ff) printf 'Promotable: main %s fast-forwards to %s.\n' "$main" "$tested" ;;
    already) printf 'Already promoted: main %s contains %s.\n' "$main" "$tested" ;;
    merge) printf 'Promotable: main %s moved only under agent/; %s will be merged onto it.\n' "$main" "$tested" ;;
    refused) refuse ;;
  esac
  exit 0
fi

attempt=1
while [ "$attempt" -le "$MAX" ]; do
  plan
  case "$kind" in
    already)
      printf 'Already promoted: main %s contains %s.\n' "$main" "$tested"
      summary "### Already promoted" "" "main \`$main\` already contains \`$tested\`."
      exit 0
      ;;
    refused) refuse ;;
    ff) target="$tested" ;;
    merge) target="$(merge_commit)" ;;
  esac

  # Never --force: a push that is not a fast-forward is refused.
  if git push -q origin "$target:refs/heads/main"; then
    if [ "$kind" = ff ]; then
      printf 'Promoted: main is now %s.\n' "$target"
      summary "### Promoted" "" "main is now \`$target\`."
    else
      printf 'Promoted: main is now %s, merging %s onto agent config at %s.\n' "$target" "$tested" "$main"
      summary "### Promoted onto newer agent config" "" \
        "main moved only under \`agent/\` while \`$tested\` was tested, so main is now \`$target\`:" \
        "the tested tree outside \`agent/\`, main's \`agent/\` inside it."
    fi
    exit 0
  fi

  printf 'Push rejected on attempt %s of %s; fetching again.\n' "$attempt" "$MAX" >&2
  sleep $((PAUSE * attempt))
  attempt=$((attempt + 1))
done

die "could not promote after $MAX attempts"
