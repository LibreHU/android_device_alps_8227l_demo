#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Usage: check_mount_points.sh <root folder of the build>
#
# Stops the build when the root of the system image (<out>/root) lacks a folder on which the stock vendor mounts a
# partition (vendor-mount-points.txt). The root is read-only: one folder missing and init never starts Android.
set -euo pipefail
ROOT=${1:?usage: check_mount_points.sh <root folder>}
LIST=$(dirname "$0")/vendor-mount-points.txt
bad=0; n=0
while read -r dir; do
    case "$dir" in ''|\#*) continue ;; esac
    n=$((n + 1))
    [ -d "$ROOT$dir" ] \
        || { echo "::error::no $dir in the root folder: the vendor mounts a partition there, no boot"; bad=1; }
done < "$LIST"
[ "$n" -gt 0 ] || { echo "::error::$LIST is empty"; bad=1; }
[ "$bad" -eq 0 ] || exit 1
echo "root of the system image: the $n mount points of the stock vendor are there"
