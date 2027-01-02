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
# 2. frameworks/base (lineage-patches/frameworks_base, 0001): the Jancar LED driver of the kernel (stock and LibreHU,
#    drivers/leds/led-core.c) is inverted: lcd-backlight 0 = brightest, 255 = dimmest (TWRP docs/RECOVERY.md, trap 21;
#    the stock system makes up for it). LightsService converts Android's brightness (255 - value) when
#    ro.librehu.backlight_inverted is true (system.prop, with ro.librehu.backlight_min=255). Patch of the AC8257 ROM
#    (android_device_alps_ac8257_demo), comments for this unit.
# 3. frameworks/native (lineage-patches/frameworks_native, 0001): rotation of the panel. SurfaceFlinger takes
#    persist.librehu.display_rotation, else ro.librehu.display_rotation, set at boot by librehu_rotation from the
#    MetaZone of the unit (librehu/rotation); the InputReader turns the internal touch by as much. 0 on the
#    JCAC10003 (1024 x 600 landscape panel): nothing changes there. LineageOS 15.1 already turns the screen by
#    ro.sf.hwrotation (SurfaceFlinger mHwOrientation) but not the touch: the patch reads the two LibreHU properties
#    first and adds the InputReader part of the 16.0 patch. The code is there twice: SurfaceFlinger_hwc1.cpp is the
#    file built here (no TARGET_USES_HWC2), SurfaceFlinger.cpp the other one; both are patched.
# 4. system/keymaster (lineage-patches/system_keymaster, 0001): the vendor key service gives the secure world the
#    version of the boot image header (12.0.0, 2021-10, as the stock images and BoardConfig.mk), which the bootloader
#    gives it too, and not 8.1.0. Android asks for the two to match (hardware/keymaster2.h); if the secure world refuses,
#    the service stops and Android waits for it forever. 16.0 and 17.1 have their own key service (keymaster/).
# 5. system/bt (lineage-patches/system_bt, 0001): start of Bluetooth (device/src/controller.cc). LineageOS sends an LE
#    vendor command (0xFD53) to every chip and waits for its answer without a time limit; AOSP and the stock system do
#    not. On this unit Bluetooth stopped there and never started ("enable timeout"). The command goes. A chip
#    without "Read Encryption Key Size" (asked by the 2019 security patches, after the stock system) no longer
#    stops Bluetooth: the size of the key is then not checked, as on the stock system.
#    0002: this chip has classic Bluetooth only. The stack asks it about Bluetooth LE at each start without looking
#    first whether it has LE, and stops ("Check failed: ble_supported", then "LE Rand return status must be zero"):
#    the Bluetooth app crashed in a loop. The questions now give the answer of a chip without LE, and the LE identity
#    keys (btm_ble_reset_id) are not asked to it.
# 6. frameworks/av (lineage-patches/frameworks_av, 0001): the camera HAL of the vendor does not number its cameras from
#    0 (one camera, "5"), and Android 8.1 takes the number of the old camera API for the id: every app that lists the
#    cameras stopped (Gallery, at each boot). The number becomes the rank of the camera, as in Android 9.
# 7. packages/apps/Bluetooth (lineage-patches/packages_apps_Bluetooth, 0001 and 0002) and frameworks/av (0002),
#    Bluetooth of a head unit, as in 16.0 and 17.1: the audio focus is taken when the phone starts its music
#    (ro.librehu.a2dp_sink_auto_focus), and calls go through the Autochips path of the audio HAL
#    (ro.librehu.hfp_atc_keys) with their volume (Set_BT_Phone_Volume). Patches of the AC8257 ROM, adapted to Android 8.1.
# 8. system/core (lineage-patches/system_core, 0001): the vendor of another unit may mount a partition on a folder that this
#    system does not have. fs_mgr counted it as an error and init then started no main service (boot animation without
#    end). The partition is now skipped and told in the log ("No folder ... in this system"), like one marked "nofail".
#    A partition whose folder exists (/data, /cache) stops the boot as before.
#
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

# Patches of tools/lineage-patches (project, witness file, marker, patch, what)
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
apply_patch frameworks/native cmds/dumpstate/DumpstateUtil.cpp \
    librehuUseSu "$P/frameworks_native/0003-librehu-dumpstate-missing-su.patch" \
    "collect available diagnostics when the optional xbin su helper is absent"
apply_patch frameworks/opt/net/wifi service/java/com/android/server/wifi/WifiStateMachine.java \
    librehuTrackFailed5Ghz "$P/frameworks_opt_net_wifi/0004-librehu-auth-bssid.patch" \
    "track repeated 5 GHz authentication failures on known networks"
apply_patch frameworks/base services/core/java/com/android/server/lights/LightsService.java \
    ro.librehu.backlight_inverted "$P/frameworks_base/0001-librehu-backlight-inverted.patch" \
    "inverted backlight of the Jancar LED driver"
apply_patch frameworks/native services/surfaceflinger/SurfaceFlinger_hwc1.cpp librehu.display_rotation \
    "$P/frameworks_native/0001-librehu-display-rotation.patch" "rotation of the panel and of the touch"
apply_patch system/keymaster keymaster_configuration.cpp librehuBootOsVersion \
    "$P/system_keymaster/0001-librehu-boot-header-version.patch" "version of the boot image header for the key service"
apply_patch system/bt device/src/controller.cc librehuBtControllerStart \
    "$P/system_bt/0001-librehu-bt-controller-start.patch" "start of Bluetooth with the chip of this unit"
apply_patch system/bt device/src/controller.cc librehuBtClassicOnly \
    "$P/system_bt/0002-librehu-bt-classic-only.patch" "chip without Bluetooth LE"
apply_patch frameworks/av services/camera/libcameraservice/CameraService.cpp librehuApi1CameraId \
    "$P/frameworks_av/0001-librehu-camera-api1-ids.patch" "cameras of the vendor in the old camera API"
apply_patch packages/apps/Bluetooth src/com/android/bluetooth/a2dpsink/A2dpSinkStreamHandler.java \
    librehu.a2dp_sink_auto_focus "$P/packages_apps_Bluetooth/0001-librehu-a2dp-sink-auto-focus.patch" \
    "audio focus of the Bluetooth music"
apply_patch packages/apps/Bluetooth src/com/android/bluetooth/hfpclient/connserv/HfpClientConnection.java \
    librehuHfpVoipAudioMode "$P/packages_apps_Bluetooth/0002-librehu-hfp-call-audio-autochips.patch" \
    "Bluetooth calls through the Autochips path"
apply_patch frameworks/av services/audioflinger/AudioFlinger.cpp librehuBtPhoneVolume \
    "$P/frameworks_av/0002-librehu-bt-phone-volume.patch" "volume of the Bluetooth calls (Set_BT_Phone_Volume)"
apply_patch system/core fs_mgr/fs_mgr.cpp librehuNoMountPoint "$P/system_core/0001-librehu-no-mount-point.patch" \
    "partition of another unit without a folder in this system"
