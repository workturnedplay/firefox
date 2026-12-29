# Shared configuration and safeguards for local Firefox Git scripts.

readonly FIREFOX_BASE_BRANCH="main"
readonly FIREFOX_WORK_BRANCH="firefox-daily-patches"
readonly FIREFOX_UPSTREAM_REMOTE="origin"
readonly FIREFOX_FORK_REMOTE="myfork"

firefox_git_die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

firefox_git_prepare() {
    local script_dir="$1"
    local git_prefix

    cd -- "$script_dir" ||
        firefox_git_die "Cannot enter repository directory."

    git_prefix="$(git rev-parse --show-prefix)" ||
        firefox_git_die "Not inside a Git repository."

    [[ -z "$git_prefix" ]] ||
        firefox_git_die "Maintenance scripts must reside in the repository root."

    firefox_git_require_clean_worktree
    firefox_git_require_no_operation
}

firefox_git_require_git_bash() {
    local git_executable

    git_executable="$(type -P git)" ||
        firefox_git_die "Could not locate the Git executable from PATH."

    if [[ "${git_executable,,}" == *mozilla-build* ]]; then
        firefox_git_die \
            "MozillaBuild's Git ('$git_executable') is blocked by the current firewall rules. Run this script from Git Bash instead, where 'type -P git' should resolve to /mingw64/bin/git."
    fi
}

firefox_git_require_clean_worktree() {
    local status

    status="$(git status --porcelain --untracked-files=all)" ||
        firefox_git_die "Could not inspect working tree."

    if [[ -n "$status" ]]; then
        git status --short
        firefox_git_die "Working tree is not clean. Commit or stash changes first."
    fi
}

firefox_git_require_no_operation() {
    local state state_path

    for state in rebase-merge rebase-apply sequencer; do
        state_path="$(git rev-parse --git-path "$state")" ||
            firefox_git_die "Could not inspect Git operation state."

        [[ ! -e "$state_path" ]] ||
            firefox_git_die "Git operation '$state' is already in progress."
    done

    for state in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD; do
        if git rev-parse --verify --quiet "$state" >/dev/null; then
            firefox_git_die "Git operation '$state' is already in progress."
        fi
    done
}

firefox_git_require_work_branch() {
    local current_branch

    current_branch="$(git branch --show-current)" ||
        firefox_git_die "Could not determine current branch."

    [[ "$current_branch" == "$FIREFOX_WORK_BRANCH" ]] ||
        firefox_git_die \
            "Expected branch '$FIREFOX_WORK_BRANCH', currently on '${current_branch:-detached HEAD}'."
}
