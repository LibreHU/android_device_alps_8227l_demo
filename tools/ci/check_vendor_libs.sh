#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Usage: check_vendor_libs.sh <system folder of the build>
#
# Stops the build when a library that the stock vendor partition loads from /system is not in the image. The vendor
# (Android 8.1, VNDK-lite) is not rebuilt: a missing library is only seen on the unit, where the GPU driver, the
# gralloc or the Wi-Fi do not start (all the images up to 22/12/2026 included: no Android 8.1 libraries, black screen).
# List: vendor-system-libs.txt, paths under /system/lib, made with the linker namespaces of this Android version.
set -euo pipefail
SYSTEM=${1:?usage: check_vendor_libs.sh <system folder>}
LIST=$(cd "$(dirname "$0")" && pwd)/vendor-system-libs.txt
missing=0 total=0
while read -r f; do
    case $f in ''|'#'*) continue ;; esac
    total=$((total + 1))
    # -L: links to the runtime APEX (Android 10)
    if [ ! -s "$SYSTEM/lib/$f" ] && [ ! -L "$SYSTEM/lib/$f" ]; then
        echo "::error::/system/lib/$f is missing: the stock vendor needs it"
        missing=$((missing + 1))
    fi
done < "$LIST"
[ "$total" -gt 0 ] || { echo "::error::$LIST is empty"; exit 1; }
[ "$missing" -eq 0 ] || exit 1
echo "stock vendor: the $total libraries it loads from /system are in the image"
