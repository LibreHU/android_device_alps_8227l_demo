#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Usage: check_patches.sh <system folder of the build>
#
# Stops the build when a patch of tools/lineage-patches is in the sources but not in the image. A patched file is not
# always a built file: up to 23/12/2026 the rotation of the panel was only in SurfaceFlinger.cpp, and LineageOS 15.1
# builds SurfaceFlinger_hwc1.cpp for this unit (touch turned, picture not). Each patch leaves a text in the program:
# it is looked for there. "warn": place not confirmed on a real image yet, only told.
set -euo pipefail
SYSTEM=${1:?usage: check_patches.sh <system folder>}
bad=0 total=0
has() { # has <text> <file>; the code of an APK or JAR is compressed: look inside classes*.dex
    case "$2" in *.apk|*.jar) unzip -p "$2" 'classes*.dex' 2>/dev/null | grep -caF -- "$1" >/dev/null ;; *) grep -qaF -- "$1" "$2" ;; esac
}
need() { # need <error|warn> <text> <file under /system>... (one of them is enough)
    local level=$1 text=$2 f; shift 2
    total=$((total + 1))
    for f in "$@"; do
        if [ -f "$SYSTEM/$f" ] && has "$text" "$SYSTEM/$f"; then echo "ok: \"$text\" in /system/$f"; return; fi
    done
    if [ "$level" = warn ]; then echo "::warning::\"$text\" not found in: $*"; return; fi
    echo "::error::\"$text\" is not in: $* (patch not built?)"; bad=$((bad + 1))
}
SERVICES="framework/services.jar framework/oat/arm/services.vdex"
need error android.software.print etc/permissions/android.software.print.xml
need error "temporarily avoiding failed 5 GHz BSSID" framework/wifi-service.jar framework/oat/arm/wifi-service.vdex
need error persist.librehu.display_rotation lib/libsurfaceflinger.so
need error persist.librehu.display_rotation lib/libinputflinger.so
need error ro.librehu.backlight_inverted $SERVICES
need error "size not checked" lib/hw/bluetooth.default.so
need error "without Bluetooth LE" lib/hw/bluetooth.default.so
need error librehuApi1CameraId lib/libcameraservice.so
need error Set_BT_Phone_Volume lib/libaudioflinger.so
need error " in this system, " ../root/init
BLUETOOTH="app/Bluetooth/oat/arm/Bluetooth.vdex app/Bluetooth/Bluetooth.apk"
need error ro.librehu.a2dp_sink_auto_focus $BLUETOOTH
need error ro.librehu.hfp_atc_keys $BLUETOOTH
# Files of this tree: screen that stays on, no wait for a radio that does not exist
need error ro.lockscreen.disable.default=true build.prop
need error ro.radio.noril bin/librehu_modem
need error screen_off_timeout bin/librehu_screen
# Programs that the vendor runs in /system/bin
for f in iptables-wrapper-1.0 ip6tables-wrapper-1.0 ndc-wrapper-1.0 tc-wrapper-1.0 ip-wrapper-1.0; do
    [ -e "$SYSTEM/bin/$f" ] || [ -L "$SYSTEM/bin/$f" ] || { echo "::error::/system/bin/$f is missing"; bad=$((bad + 1)); }
done
[ "$bad" -eq 0 ] || exit 1
echo "patches: $total checks done in the image"
