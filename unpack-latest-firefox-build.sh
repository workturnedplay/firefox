#!/usr/bin/env bash
set -Eeuo pipefail

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
DIST_DIR="$SCRIPT_DIR/obj-x86_64-pc-windows-msvc/dist"
DEST_DIR="/c/firefox-built"
CURRENT_DIR="$DEST_DIR/firefox"

stage_dir=""
backup_dir=""

cleanup() {
  local status=$?
  trap - EXIT

  # Restore the previous build if replacement did not complete.
  if [[ -n "$backup_dir" && -d "$backup_dir" ]]; then
    if [[ ! -e "$CURRENT_DIR" && ! -L "$CURRENT_DIR" ]]; then
      if ! mv -- "$backup_dir" "$CURRENT_DIR"; then
        printf 'ERROR: Could not restore previous build from:\n  %s\n' \
          "$backup_dir" >&2
      fi
    else
      # A new build is in place; the previous one is no longer needed.
      if ! rm -rf -- "$backup_dir"; then
        printf 'WARNING: Could not remove previous build:\n  %s\n' \
          "$backup_dir" >&2
      fi
    fi
  fi

  if [[ -n "$stage_dir" && -d "$stage_dir" ]]; then
    rm -rf -- "$stage_dir" || {
      printf 'WARNING: Could not remove temporary directory:\n  %s\n' \
        "$stage_dir" >&2
    }
  fi

  exit "$status"
}
trap cleanup EXIT

# Ensure the destination exists, even if no package is found.
mkdir -p -- "$DEST_DIR" || die "Could not create $DEST_DIR"

[[ -d "$DIST_DIR" ]] || die "Distribution directory not found: $DIST_DIR"

# Select the newest actual Firefox package, excluding artifact archives.
latest_archive="$(
  find "$DIST_DIR" -maxdepth 1 -type f \
    -name 'firefox-*.win64.zip' \
    -printf '%T@ %p\n' |
    sort -nr |
    sed -n '1s/^[^ ]* //p'
)"

[[ -n "$latest_archive" ]] ||
  die "No firefox-*.win64.zip package found in $DIST_DIR"

printf 'Selected package:\n  %s\n' "$(basename -- "$latest_archive")"

# Check the archive before extracting anything.
unzip -tq "$latest_archive" >/dev/null ||
  die "Package archive is invalid: $latest_archive"

# Extract into a temporary directory on the destination filesystem.
stage_dir="$(mktemp -d "$DEST_DIR/.firefox-stage.XXXXXX")" ||
  die "Could not create temporary extraction directory"

unzip -q "$latest_archive" -d "$stage_dir" ||
  die "Extraction failed"

# Verify that this is the expected Firefox distribution layout.
[[ -f "$stage_dir/firefox/firefox.exe" ]] ||
  die "Archive does not contain firefox/firefox.exe"

[[ -f "$stage_dir/firefox/application.ini" ]] ||
  die "Archive does not appear to contain a complete Firefox distribution"

# Move the existing build aside so it can be restored on failure.
if [[ -e "$CURRENT_DIR" || -L "$CURRENT_DIR" ]]; then
  [[ -d "$CURRENT_DIR" && ! -L "$CURRENT_DIR" ]] ||
    die "Existing destination is not a regular directory: $CURRENT_DIR"

  backup_dir="$DEST_DIR/.firefox-backup.$$"

  [[ ! -e "$backup_dir" && ! -L "$backup_dir" ]] ||
    die "Backup path already exists: $backup_dir"

  mv -- "$CURRENT_DIR" "$backup_dir" ||
    die "Could not move the existing build out of the way"
fi

# Install the newly extracted Firefox directory.
mv -- "$stage_dir/firefox" "$CURRENT_DIR" ||
  die "Could not move the extracted Firefox directory into place"

printf '\nFirefox build extracted successfully:\n  %s\n' "$CURRENT_DIR"
