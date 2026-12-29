#!/usr/bin/env bash
set -Eeuo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# shellcheck source=firefox-git-common.sh
source "$script_dir/firefox-git-common.sh"

firefox_git_require_git_bash
firefox_git_prepare "$script_dir"
firefox_git_require_work_branch

# Do not publish a working branch that doesn't contain the current base.
git merge-base --is-ancestor "$FIREFOX_BASE_BRANCH" "$FIREFOX_WORK_BRANCH" ||
    firefox_git_die "Working branch does not contain current main. Run update-firefox-source.sh first."

printf '%s\n' "===== not Publishing fork main (that is updater's job) ====="
#git push "$FIREFOX_FORK_REMOTE" \
#    "$FIREFOX_BASE_BRANCH:$FIREFOX_BASE_BRANCH"

printf '\n%s\n' '===== Publishing daily patches branch ====='
git push -u --force-with-lease "$FIREFOX_FORK_REMOTE" \
    "$FIREFOX_WORK_BRANCH:$FIREFOX_WORK_BRANCH"
