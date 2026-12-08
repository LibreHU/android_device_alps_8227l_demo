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
#  - ViPER4Android: its ViPERFX driver goes into /vendor, and this ROM never rebuilds the stock vendor partition;
#  - LibreHU Disc: the JCAC10003 has no CD / DVD drive;
#  - KernelSU Next, LibreHU Helper and Aurora Store: the stock 3.18 kernel has no KernelSU (the AC8257 ROM installs
#    them with its KernelSU Next manager).
# The AC8227L is 32-bit only (armeabi-v7a): native_libs.py drops an app that has no 32-bit library.
# Runs in the Ubuntu 18.04 build container of the CI: bash, curl, unzip, Python 3.6.
#

set -e
cd "$(dirname "${BASH_SOURCE[0]}")"

# repository  tag  release file  local name
APPS=(
    "LibreHU-service      latest-main             LibreHU-service-main.apk                LibreHUService.apk"
    "LibreHU-launcher-app latest-librehu-service  LibreHU-Launcher-librehu-service.apk    LibreHULauncher.apk"
    "LibreHU-OTA-app      latest-main             LibreHU-OTA-main.apk                    LibreHUOTA.apk"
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
sha256sum ./*.apk
python3 -I check_privapp.py .
# Native libraries: 32-bit only, raw install of the APKs with compressed libraries (see native_libs.py)
python3 -I native_libs.py .
