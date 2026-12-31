#!/usr/bin/env bash
set -Eeuo pipefail

./mach build
./pack-latest-firefox-build.sh
./unpack-latest-firefox-build.sh

echo finalized ok!
