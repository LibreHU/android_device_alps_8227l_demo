#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Fixes the LineageOS sources where they keep the system from booting on the stock JCAC10003 vendor. Run from the
# top of the sources after every repo sync (repo sync puts the files back). --check: only tells whether something is
# left to fix (exit 1 if so).
#
# 1. device/lineage/sepolicy/common/private/genfs_contexts: "genfscon fuseblk / u:object_r:vfat:s0".
#    The stock Jancar vendor policy (nonplat_sepolicy.cil, line 1) already labels fuseblk as sdcardfs. At boot, init
#    compiles the system + vendor policy with secilc, which refuses two different genfscon for the same file system
#    and path ("Found conflicting genfscon rules"); init then loads no policy and reboots to the bootloader. The
#    LineageOS line goes: fuseblk keeps the vendor label, as under stock.
set -e
F=device/lineage/sepolicy/common/private/genfs_contexts
[ -f "$F" ] || { echo "not found: $F (run from the top of the LineageOS sources)" >&2; exit 2; }
if grep -q '^genfscon fuseblk ' "$F"; then
    if [ "$1" = --check ]; then echo "to fix: $F (genfscon fuseblk)"; exit 1; fi
    sed -i '/^genfscon fuseblk /d' "$F"
    echo "fixed: $F (genfscon fuseblk removed)"
else
    echo "ok: $F"
fi
