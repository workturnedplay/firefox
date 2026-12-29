#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# shellcheck source=firefox-git-common.sh
source "$script_dir/firefox-git-common.sh"

firefox_git_require_git_bash
firefox_git_prepare "$script_dir"
firefox_git_require_work_branch

upstream_ref="$FIREFOX_UPSTREAM_REMOTE/$FIREFOX_BASE_BRANCH"
fork_ref="$FIREFOX_FORK_REMOTE/$FIREFOX_BASE_BRANCH"

printf '%s\n' '===== Fetching Mozilla upstream ====='
git fetch --no-tags "$FIREFOX_UPSTREAM_REMOTE" "$FIREFOX_BASE_BRANCH"

printf '\n%s\n' '===== Fetching fork main ====='
git fetch --no-tags "$FIREFOX_FORK_REMOTE" "$FIREFOX_BASE_BRANCH"

# Do not overwrite fork-only commits.
if ! git merge-base --is-ancestor "$fork_ref" "$upstream_ref"; then
    firefox_git_die \
        "$fork_ref is not an ancestor of $upstream_ref. Refusing to overwrite fork history."
fi

# Local main must also be a clean ancestor of upstream.
if ! git merge-base --is-ancestor "$FIREFOX_BASE_BRANCH" "$upstream_ref"; then
    firefox_git_die \
        "Local $FIREFOX_BASE_BRANCH contains commits not present in $upstream_ref."
fi

printf '\n%s\n' '===== Updating local main ====='
git switch "$FIREFOX_BASE_BRANCH"
git merge --ff-only "$upstream_ref"

printf '\n%s\n' '===== Updating fork main ====='
git push "$FIREFOX_FORK_REMOTE" \
    "$FIREFOX_BASE_BRANCH:$FIREFOX_BASE_BRANCH"

printf '\n%s\n' '===== Rebasing working branch ====='
git switch "$FIREFOX_WORK_BRANCH"
git rebase "$FIREFOX_BASE_BRANCH"

printf '\n%s\n' 'Firefox source update and rebase completed successfully.'

