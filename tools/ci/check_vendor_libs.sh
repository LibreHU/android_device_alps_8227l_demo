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

# The linker of Android 9 and 10 takes a library already loaded in the namespace "system" before the search paths of the
# vendor: a name open there that vndk-27 also has mixes two Android versions in one program (camera service lost).
CONF=$SYSTEM/etc/ld.config.vndk_lite.txt
vendor=$(awk '/^\[/ { v = ($0 == "[vendor]") } v && !/^#/' "$CONF")
names=$(sed -n 's/^namespace\.default\.link\.system\.shared_libs *+\{0,1\}= *//p' <<< "$vendor" | tr ':' '\n')
[ -n "$names" ] || { echo "::error::$CONF: no list of system libraries for the vendor"; exit 1; }
if grep -q '^namespace\.default\.link\.system\.allow_all' <<< "$vendor"; then
    echo "::error::$CONF opens every system library to the vendor"; exit 1
fi
for f in $names; do
    if [ -e "$SYSTEM/lib/vndk-27/$f" ] || [ -e "$SYSTEM/lib/vndk-sp-27/$f" ]; then
        echo "::error::$f: open to the vendor from /system/lib, and also in vndk-27"; missing=$((missing + 1))
    elif [ ! -e "$SYSTEM/lib/$f" ] && [ ! -L "$SYSTEM/lib/$f" ]; then
        echo "::error::/system/lib/$f is missing: it is in the list of $CONF"; missing=$((missing + 1))
    fi
done
[ "$missing" -eq 0 ] || exit 1
echo "stock vendor: the $total libraries it loads from /system are in the image, $(wc -w <<< "$names") of them open to it by name"
