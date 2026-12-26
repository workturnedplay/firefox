#!/usr/bin/env bash
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd -- "$repo_root"

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

current_branch="$(git branch --show-current)"
[[ "$current_branch" == "firefox-daily-patches" ]] ||
    die "Expected firefox-daily-patches, currently on '${current_branch:-detached HEAD}'."

if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
    git status --short
    die "Working tree is not clean. Commit or stash changes first."
fi

for state in rebase-merge rebase-apply; do
    state_path="$(git rev-parse --git-path "$state")"
    [[ ! -d "$state_path" ]] ||
        die "A rebase is in progress. Finish or abort it before pushing."
done

#-u establishes upstream tracking, while --force-with-lease protects against overwriting unexpected remote changes.
git push -u --force-with-lease myfork "$current_branch"


