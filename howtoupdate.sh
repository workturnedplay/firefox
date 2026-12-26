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
        die "A rebase is already in progress."
done

git fetch origin

git switch main
git merge --ff-only origin/main

git switch firefox-daily-patches
git rebase main

