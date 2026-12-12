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
MODE=${1:-}
F=device/lineage/sepolicy/common/private/genfs_contexts
[ -f "$F" ] || { echo "not found: $F (run from the top of the LineageOS sources)" >&2; exit 2; }
if grep -q '^genfscon fuseblk ' "$F"; then
    if [ "$1" = --check ]; then echo "to fix: $F (genfscon fuseblk)"; exit 1; fi
    sed -i '/^genfscon fuseblk /d' "$F"
    echo "fixed: $F (genfscon fuseblk removed)"
else
    echo "ok: $F"
fi

# 2. frameworks/av (Android 10 on the stock vendor), patches of tools/lineage-patches/ taken from the AC8257 tree
#    (android_device_alps_ac8257_demo, lineage-17.1, items 7 and 10 of its patch_lineage_sources.sh):
#    - 0001: volume groups missing from the vendor audio_policy_configuration.xml (an older vendor has no
#      audio_policy_engine_configuration.xml): audioserver crashed at each boot in loadProductStrategies() (SIGSEGV)
#      and system_server waited for media.audio_policy for ever. A missing group takes the AUDIO_STREAM_MUSIC curves.
#    - 0002: cameraserver of Android 10 waits for every camera provider of the vendor VINTF manifest; one that no
#      service registers blocked it for ever. Only the providers registered now are waited for, the others arrive
#      by onRegistration().
P=$(cd "$(dirname "$0")" && pwd)/lineage-patches
apply_patch() {
    local proj=$1 witness=$2 mark=$3 p=$4 what=$5
    [ -f "$proj/$witness" ] || { echo "not found: $proj/$witness" >&2; exit 2; }
    if grep -q "$mark" "$proj/$witness"; then
        echo "ok: $proj ($what)"
    elif [ "$MODE" = --check ]; then
        echo "to fix: $proj ($what)"; exit 1
    else
        patch -p1 -N -s --dry-run -d "$proj" < "$p" >/dev/null \
            || { echo "$p does not apply to $proj (sources changed?)" >&2; exit 3; }
        patch -p1 -N -s -d "$proj" < "$p"
        echo "fixed: $proj ($what)"
    fi
}
apply_patch frameworks/av services/audiopolicy/engine/common/src/EngineBase.cpp librehuMissingVolumeGroups \
    "$P/frameworks_av/0001-librehu-missing-volume-groups.patch" "volume groups missing from the vendor"
apply_patch frameworks/av services/camera/libcameraservice/common/CameraProviderManager.cpp \
    librehuCameraProvidersRegistered "$P/frameworks_av/0002-librehu-camera-providers-registered.patch" \
    "camera providers of the manifest that nobody serves"
