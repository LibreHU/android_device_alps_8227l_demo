#!/bin/bash
#
# Copyright (C) 2016 The CyanogenMod Project
# Copyright (C) 2017-2018 The LineageOS Project
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: Apache-2.0
#
# Usage: ./extract-files.sh            (unit connected with adb root)
#        ./extract-files.sh <dump>     (folder holding system/, or a mounted system image)
set -e

DEVICE=8227l_demo
VENDOR=jancar

MY_DIR="${BASH_SOURCE%/*}"
if [[ ! -d "$MY_DIR" ]]; then MY_DIR="$PWD"; fi
LINEAGE_ROOT="$MY_DIR"/../../..

HELPER="$LINEAGE_ROOT"/vendor/lineage/build/tools/extract_utils.sh
if [ ! -f "$HELPER" ]; then
    echo "Unable to find helper script at $HELPER"
    exit 1
fi
. "$HELPER"

# Imports that the libc of Android 10 gives under another version name (camera service of the vendor)
function blob_fixup() {
    case "$1" in
        */vndk-27/libmediautils.so)
            python3 "$MY_DIR"/tools/unversion_imports.py "$2" get_malloc_leak_info free_malloc_leak_info ;;
        */vndk-27/libmemunreachable.so)
            python3 "$MY_DIR"/tools/unversion_imports.py "$2" \
                malloc_iterate malloc_disable malloc_enable malloc_backtrace ;;
    esac
}

CLEAN_VENDOR=true
SRC=""
while [ "$1" != "" ]; do
    case $1 in
        -n | --no-cleanup ) CLEAN_VENDOR=false ;;
        * ) SRC=$1 ;;
    esac
    shift
done
if [ -z "$SRC" ]; then SRC=adb; fi

setup_vendor "$DEVICE" "$VENDOR" "$LINEAGE_ROOT" false "$CLEAN_VENDOR"
extract "$MY_DIR"/proprietary-files.txt "$SRC"
extract "$MY_DIR"/proprietary-files-vndk27.txt "$SRC"
"$MY_DIR"/setup-makefiles.sh
