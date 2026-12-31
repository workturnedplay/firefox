#!/usr/bin/env bash
set -Eeuo pipefail

MOZ_SKIP_LOCAL_INSTALLER=1 ./mach package

