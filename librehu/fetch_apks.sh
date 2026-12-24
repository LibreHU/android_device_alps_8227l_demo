#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Downloads the LibreHU apps built into the ROM (latest-<branch> releases on GitHub) into this folder. The APKs are
# not in Git (.gitignore): run it before each build to take the latest versions (the CI runs it after repo sync).
# They keep the common LibreHU app signature (LOCAL_CERTIFICATE := PRESIGNED), so LibreHU Apps can update them.
# All go to /system/priv-app: check_privapp.py then checks that privapp-permissions-librehu.xml has every
# privileged permission they ask for, and stops otherwise.
#
# Same list as the AC8257 ROM (android_device_alps_ac8257_demo, lineage-16.0) without:
#  - LibreHU Disc: the JCAC10003 has no CD / DVD drive.
# KernelSU Next: LibreHU's 32-bit build (the official app is 64-bit only), the only manager that the KernelSU of the
# LibreHU AC8227L kernel accepts (docs/KERNELSU.md of the kernel: package org.librehu.ksunext, key of the LibreHU apps).
# LibreHU-service: beta channel, the only one that knows this head unit so far (platform jancar-jcac10003, MCU on
# /dev/ttyMT1); back to latest-main once these profiles are there.
# ViPER4Android: its ViPERFX_RE driver is put in /vendor by the TWRP zip (tools/fetch_viper.sh), the effect declared by
# configs/audio_effects.conf. KernelSU Next, LibreHU Helper, Aurora Store (userapps/): ordinary apps installed in /data/app at the
# first boot by librehu_userapps (boot/librehu_userapps.sh), as in the AC8257 ROM.
# The AC8227L is 32-bit only (armeabi-v7a): native_libs.py drops an app that has no 32-bit library.
# Runs in the Ubuntu 18.04 build container of the CI: bash, curl, unzip, Python 3.6.
#

set -e
cd "$(dirname "${BASH_SOURCE[0]}")"

# repository  tag  release file  local name
APPS=(
    "LibreHU-service      latest-main-beta        LibreHU-service-main-beta.apk           LibreHUService.apk"
    "LibreHU-launcher-app latest-librehu-service  LibreHU-Launcher-librehu-service.apk    LibreHULauncher.apk"
    "LibreHU-OTA-app      latest-main             LibreHU-OTA-main.apk                    LibreHUOTA.apk"
    "LibreHU-viper4android-app latest-librehu-service ViPER4Android-LibreHU-librehu-service.apk LibreHUViPER.apk"
    "LibreHU-dialer-app   latest-librehu-service  LibreHU-Dialer-librehu-service.apk      LibreHUDialer.apk"
    "LibreHU-FM-app       latest-librehu-service  LibreHU-FM-librehu-service.apk          LibreHUFM.apk"
    "LibreHU-widget-app   latest-librehu-service  LibreHU-Widgets-librehu-service.apk     LibreHUWidgets.apk"
    "LibreHU-BtnRemap-app latest-librehu-service  LibreHU-BtnRemap-librehu-service.apk    LibreHUBtnRemap.apk"
    "LibreHU-EasySource-app latest-main           LibreHU-EasySource-main.apk             LibreHUEasySource.apk"
    "LibreHU-open-headunit-app latest-main        OpenHeadunit-LibreHU-main.apk           LibreHUAndroidAuto.apk"
    "LibreHU-xcertplay-app latest-master          CarPlay-LibreHU-master.apk              LibreHUCarPlay.apk"
)

for line in "${APPS[@]}"; do
    read -r repo tag asset out <<< "$line"
    url="https://github.com/LibreHU/$repo/releases/download/$tag/$asset"
    echo "$out <- $url"
    curl -fL --retry 3 -o "$out.part" "$url"
    unzip -tq "$out.part" >/dev/null
    mv "$out.part" "$out"
done

# Apps installed in /data/app at the first boot (userapps/, boot/librehu_userapps.sh), as ordinary apps: they update
# themselves and the user can uninstall them (they do not come back, except KernelSU Next). Same as the AC8257 ROM:
#  - KernelSU Next, 32-bit build of LibreHU: checked with the SHA-256 of its release.txt;
#  - LibreHU Helper (diagnostics, reports): latest release, signed with the common key of the LibreHU apps;
#  - Aurora Store (GPL-3.0, https://gitlab.com/AuroraOSS/AuroraStore): fixed version, F-Droid build checked by its
#    SHA-256.
mkdir -p userapps
HELPER_URL=https://github.com/LibreHU/LibreHU-helper-app/releases/download/latest-main/LibreHU-Helper-main.apk
echo "userapps/LibreHUHelper.apk <- $HELPER_URL"
curl -fL --retry 3 -o userapps/LibreHUHelper.apk.part "$HELPER_URL"
unzip -tq userapps/LibreHUHelper.apk.part >/dev/null
mv userapps/LibreHUHelper.apk.part userapps/LibreHUHelper.apk
KSUN_URL=https://github.com/LibreHU/LibreHU-KernelSU-Next-App/releases/download/latest-dev
echo "userapps/KernelSUNext.apk <- $KSUN_URL/LibreHU-KernelSU-Next-dev.apk"
KSUN_SHA256=$(curl -fsSL --retry 3 "$KSUN_URL/release.txt" | sed -n 's/^sha256=//p')
curl -fL --retry 3 -o userapps/KernelSUNext.apk.part "$KSUN_URL/LibreHU-KernelSU-Next-dev.apk"
echo "$KSUN_SHA256  userapps/KernelSUNext.apk.part" | sha256sum -c -
unzip -l userapps/KernelSUNext.apk.part lib/armeabi-v7a/libksud.so >/dev/null
mv userapps/KernelSUNext.apk.part userapps/KernelSUNext.apk
AURORA_URL=https://f-droid.org/repo/com.aurora.store_76.apk
AURORA_SHA256=fd9c75d90d0f4a7c132b9b4a5a2cf1992a45e03b8d8ff988b7dcfbc0db2c4d11
echo "userapps/AuroraStore.apk <- $AURORA_URL (4.8.4)"
curl -fL --retry 3 -o userapps/AuroraStore.apk.part "$AURORA_URL"
echo "$AURORA_SHA256  userapps/AuroraStore.apk.part" | sha256sum -c -
mv userapps/AuroraStore.apk.part userapps/AuroraStore.apk

sha256sum ./*.apk userapps/*.apk
python3 -I check_privapp.py .
# Native libraries: 32-bit only, raw install of the APKs with compressed libraries (see native_libs.py)
python3 -I native_libs.py .
