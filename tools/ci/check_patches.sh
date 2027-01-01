#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Usage: check_patches.sh <system folder of the build> <lib folder of the vendor blobs>
#
# Stops the build when a patch of tools/lineage-patches is in the sources but not in the image. A patched file is not
# always a built file: up to 23/12/2026 the rotation of the panel was only in SurfaceFlinger.cpp, and LineageOS 15.1
# builds SurfaceFlinger_hwc1.cpp for this unit (touch turned, picture not). Each patch leaves a text in the program:
# it is looked for there. "warn": place not confirmed on a real image yet, only told.
set -euo pipefail
SYSTEM=${1:?usage: check_patches.sh <system folder> <lib folder of the vendor blobs>}
BLOBS=${2:?missing: lib folder of the vendor blobs}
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
need error ro.librehu.p2p_legacy=true build.prop
need error persist.librehu.display_rotation lib/libsurfaceflinger.so
need error librehuSkipValidate lib/libsurfaceflinger.so
need error persist.librehu.display_rotation lib/libinputreader.so
need error ro.librehu.backlight_inverted $SERVICES
need error "size not checked" lib/libbluetooth.so
need error "without Bluetooth LE" lib/libbluetooth.so
need error Set_BT_Phone_Volume lib/libaudioflinger.so
need error " in this system, " lib/libfs_mgr.so
need error "is in the manifest but not registered" lib/libcameraservice.so
# Files of this tree the unit does not work without: Wi-Fi configuration, MCU port and sound of LibreHU-service
need error /data/misc/wifi/wpa_supplicant.conf etc/init/init.librehu.wificonf.rc
need error "chown system oem_2950 /dev/ttyMT1" etc/init/init.ac8227l.librehu.rc
need error "chown system oem_2950 /dev/gpios_ioctl" etc/init/init.ac8227l.librehu.rc
need error "chown system oem_2950 /jancar/config/touch_key.xml" etc/init/init.ac8227l.librehu.rc
need error org.librehu.permission.MCU_PORT etc/permissions/librehu-mcu-port.xml
# 32-bit KernelSU Next, the manager of the kernel's KernelSU, and its installation at the first boot
total=$((total + 1))
unzip -l "$SYSTEM/etc/librehu/KernelSUNext.apk" lib/armeabi-v7a/libksud.so >/dev/null 2>&1 \
    || { echo "::error::/system/etc/librehu/KernelSUNext.apk: no 32-bit KernelSU Next"; bad=$((bad + 1)); }
need error "install_apk KernelSUNext.apk org.librehu.ksunext" bin/librehu_userapps
# KernelSU root by default for the LibreHU apps
need error LibreHU-KSU bin/librehu_ksugrant
need error "/system/bin/librehu_ksugrant org.librehu.*" etc/init/librehu_ksugrant.rc
need error ro.librehu.wifi_supplicant_after_iface framework/wifi-service.jar framework/oat/arm/wifi-service.vdex
need error ro.librehu.wifi_supplicant_after_iface=true build.prop
need error "P2P interface still open in the supplicant" framework/wifi-service.jar framework/oat/arm/wifi-service.vdex
need error "stop() without start(), no receiver to remove" app/Bluetooth/oat/arm/Bluetooth.vdex app/Bluetooth/Bluetooth.apk
# GPS program of the vendor run as an Android 8.1 program (BoardConfig.mk). The compiler may split so short a text: told only
need warn /vendor/bin/mnld=27 apex/com.android.runtime.release/bin/linker apex/com.android.runtime.debug/bin/linker bin/bootstrap/linker
# Media codec service of the vendor: its Android 8.1 libminijail takes one @include, and none in the included file
total=$((total + 1)) sec="$SYSTEM/etc/seccomp_policy"
inc=$(sed -n 's/^@include *//p' "$sec/mediacodec.policy") || inc=missing
if [ "$(grep -c . <<< "$inc")" -gt 1 ] || { [ -n "$inc" ] && { [ ! -f "$sec/${inc##*/}" ] || grep -q '^@include' "$sec/${inc##*/}"; }; }; then
    echo "::error::/system/etc/seccomp_policy/mediacodec.policy: the vendor (Android 8.1) cannot read it: $inc"; bad=$((bad + 1))
else
    echo "ok: /system/etc/seccomp_policy/mediacodec.policy (${inc:-no include})"
fi
need error ro.lockscreen.disable.default=true build.prop
need error ro.radio.noril bin/librehu_modem
need error screen_off_timeout bin/librehu_screen
# The stock copies of vndk/vndk-27.mk, not those of the AOSP snapshot, whose Android.bp installs the same files (hidden by
# tools/patch_lineage_sources.sh). Another copy would mean the MediaTek changes are lost (binder, gui, stagefright).
[ -s "$BLOBS/vndk-27/libbinder.so" ] || { echo "::error::$BLOBS/vndk-27 not found"; exit 1; }
for f in "$BLOBS"/vndk-27/*.so; do
    total=$((total + 1))
    cmp -s "$f" "$SYSTEM/lib/vndk-27/$(basename "$f")" \
        || { echo "::error::/system/lib/vndk-27/$(basename "$f") is not the stock copy"; bad=$((bad + 1)); }
done
[ "$bad" -eq 0 ] || exit 1
echo "patches: $total checks done in the image"
