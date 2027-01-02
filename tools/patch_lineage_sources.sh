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
# 3. frameworks/base (lineage-patches/frameworks_base, 0001): the Jancar LED driver of the kernel (stock and LibreHU,
#    drivers/leds/led-core.c) is inverted: lcd-backlight 0 = brightest, 255 = dimmest (TWRP docs/RECOVERY.md, trap 21;
#    the stock system makes up for it). LightsService converts Android's brightness (255 - value) when
#    ro.librehu.backlight_inverted is true (system.prop, with ro.librehu.backlight_min=255). Patch of the AC8257 ROM
#    (android_device_alps_ac8257_demo), comments for this unit.
# 4. frameworks/opt/net/wifi (lineage-patches/frameworks_opt_net_wifi, 0001): no internal Wi-Fi scan of Android while
#    a Wi-Fi Direct group is up (wireless Android Auto / CarPlay): a scan on the shared radio cut the group. Patch of
#    the AC8257 ROM, as is.
#    0002: Wi-Fi never came on. Since Android 9 wpa_supplicant is started before the interface is created; the one of
#    this vendor (Android 8.1) opens wlan0 and p2p0 as soon as it starts and stops without them ("Could not read
#    interface wlan0 flags: No such device", exit 255), and the Wi-Fi HAL only switches the chip on, which makes these
#    interfaces, when Android creates the interface. With ro.librehu.wifi_supplicant_after_iface (system.prop) the
#    order is the one of Android 8.1: HAL, interface, wificond, then the supplicant.
#    0003: Wi-Fi Direct (wireless Android Auto) never opened again once closed, and Android tried again without end
#    (26 times a second, one core busy). The supplicant of this vendor (version 1.0) cannot remove the interface:
#    Android leaves it open, then refused to open it "again". It is now used as it is, as Android 8.1 did.
# 5. frameworks/base (lineage-patches/frameworks_base, 0002): SystemUI crashed (NullPointerException in
#    PhoneStateMonitor.isLauncherShowing) on each task moved to front without a top activity; AOSP 10 bug, seen on the
#    AC8257 ROM (logs of 23/11/2026). Patch of the AC8257 ROM, as is.
# 6. frameworks/native (lineage-patches/frameworks_native, 0001): rotation of the panel. SurfaceFlinger takes
#    persist.librehu.display_rotation, else ro.librehu.display_rotation, set at boot by librehu_rotation from the
#    MetaZone of the unit (librehu/rotation); the InputReader turns the internal touch by as much. 0 on the
#    JCAC10003 (1024 x 600 landscape panel): nothing changes there. Patch of the AC8257 ROM
#    (android_device_alps_ac8257_demo, lineage-17.1), comments for this unit.
#    0002: black panel. Without layers drawn by the GPU in the last frame, SurfaceFlinger asks the composer to present at
#    once, without validating. The composer service of Android 9 only does so when the composer declares SKIP_VALIDATE;
#    the one of this vendor (Android 8.1) always does, and SurfaceFlinger of Android 8.1 looked at SKIP_VALIDATE itself.
#    The composer of this unit does not declare it: no frame ever reached the panel, without any error.
# 7. system/core (lineage-patches/system_core, 0001): the stock vendor programs load the Android 8.1 libraries of
#    /system/lib/vndk-27 and vndk-sp-27 (vndk/vndk-27.mk), not those of this LineageOS version, and find the ones
#    of /vendor/lib/hw, as with the ld.config.txt of the stock system.
# 8. packages/apps/Bluetooth and frameworks/av, Bluetooth of a head unit: calls through the Autochips path of the audio
#    HAL (ro.librehu.hfp_atc_keys) with their volume (Set_BT_Phone_Volume). audio.primary.ac8227l.so has
#    these keys. Patches of the AC8257 ROM (android_device_alps_ac8257_demo, lineage-17.1), as is.
#    packages/apps/Bluetooth 0002: MapClientService stopped without having been started (after a crash of the Bluetooth
#    app) crashed the app again, in a loop. Receiver handled as in Android 11.
#    frameworks/av 0004: the media codec service of the vendor (Android 8.1) stopped at each start on the second
#    @include of its seccomp policy; players, and the apps that ask for the list of codecs, then waited for ever
#    (Bluetooth music, Android Auto). One @include and the three missing rules: same system calls allowed.
# 9. system/bt (lineage-patches/system_bt, 0001): start of Bluetooth (device/src/controller.cc). LineageOS sends an LE
#    vendor command (0xFD53) to every chip and waits for its answer without a time limit; AOSP and the stock system do
#    not. On this unit Bluetooth stopped there and never started ("enable timeout"). The command goes. A chip
#    without "Read Encryption Key Size" (asked by the 2019 security patches, after the stock system) no longer
#    stops Bluetooth: the size of the key is then not checked, as on the stock system.
#    0002: this chip has classic Bluetooth only. The stack asks it about Bluetooth LE at each start without looking
#    first whether it has LE, and stops ("Check failed: ble_supported", then "LE Rand return status must be zero"):
#    the Bluetooth app crashed in a loop. The questions now give the answer of a chip without LE, and the LE identity
#    keys (btm_ble_reset_id) are not asked to it.
# 10. prebuilts/vndk/v27/.find-ignore (new, empty): the module finder of Android 10 (build/soong/ui/build/finder.go)
#    then skips this folder. Its Android.bp installs each library in the same place as vndk/vndk-27.mk, and Android 10
#    refuses two rules for one file; accepted (BUILD_BROKEN_DUP_RULES), they still ask for a target that only exists
#    with BOARD_VNDK_VERSION ("NOTICE-...libclang_rt.builtins-arm-android.vendor missing"). vndk-27.mk copies the
#    files itself: only the rules go.
# 11. system/core (lineage-patches/system_core, 0002): the vendor of another unit may mount a partition on a folder that this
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
apply_patch frameworks/native cmds/dumpstate/DumpstateUtil.cpp \
    librehuUseSu "$P/frameworks_native/0003-librehu-dumpstate-missing-su.patch" \
    "collect available diagnostics when the optional xbin su helper is absent"
apply_patch frameworks/opt/net/wifi service/java/com/android/server/wifi/ClientModeImpl.java \
    librehuTrackFailed5Ghz "$P/frameworks_opt_net_wifi/0004-librehu-auth-bssid.patch" \
    "track repeated 5 GHz authentication failures on known networks"
apply_patch frameworks/base services/core/java/com/android/server/lights/LightsService.java \
    ro.librehu.backlight_inverted "$P/frameworks_base/0001-librehu-backlight-inverted.patch" \
    "inverted backlight of the Jancar LED driver"
apply_patch frameworks/opt/net/wifi service/java/com/android/server/wifi/WifiConnectivityManager.java \
    librehuP2pGroupScanHold "$P/frameworks_opt_net_wifi/0001-librehu-p2p-group-scan-hold.patch" \
    "no Wi-Fi scan while a Wi-Fi Direct group is up"
apply_patch frameworks/opt/net/wifi service/java/com/android/server/wifi/WifiNative.java \
    librehuSupplicantAfterIface "$P/frameworks_opt_net_wifi/0002-librehu-supplicant-after-iface.patch" \
    "Wi-Fi: supplicant started once the interface exists"
apply_patch frameworks/base packages/SystemUI/src/com/android/systemui/assist/PhoneStateMonitor.java \
    librehuLauncherShowingNull "$P/frameworks_base/0002-librehu-systemui-launcher-showing-null.patch" \
    "SystemUI crash on a task without a top activity"
apply_patch frameworks/native services/surfaceflinger/SurfaceFlinger.cpp librehu.display_rotation \
    "$P/frameworks_native/0001-librehu-display-rotation.patch" "rotation of the panel and of the touch"
apply_patch frameworks/native services/surfaceflinger/DisplayHardware/HWComposer.cpp librehuSkipValidate \
    "$P/frameworks_native/0002-librehu-skip-validate.patch" "frames sent to the panel by the vendor composer"
apply_patch system/core rootdir/etc/ld.config.vndk_lite.txt vndk-sp-27 \
    "$P/system_core/0001-librehu-vndk-27.patch" "Android 8.1 libraries for the stock vendor"
apply_patch packages/apps/Bluetooth src/com/android/bluetooth/hfpclient/connserv/HfpClientConnection.java \
    librehuHfpVoipAudioMode "$P/packages_apps_Bluetooth/0001-librehu-hfp-call-audio-autochips.patch" \
    "Bluetooth calls through the Autochips path"
apply_patch frameworks/av services/audioflinger/AudioFlinger.cpp librehuBtPhoneVolume \
    "$P/frameworks_av/0003-librehu-bt-phone-volume.patch" "volume of the Bluetooth calls (Set_BT_Phone_Volume)"
apply_patch system/bt device/src/controller.cc librehuBtControllerStart \
    "$P/system_bt/0001-librehu-bt-controller-start.patch" "start of Bluetooth with the chip of this unit"
apply_patch system/bt device/src/controller.cc librehuBtClassicOnly \
    "$P/system_bt/0002-librehu-bt-classic-only.patch" "chip without Bluetooth LE"
apply_patch frameworks/opt/net/wifi service/java/com/android/server/wifi/p2p/SupplicantP2pIfaceHal.java \
    librehuP2pIfaceKept "$P/frameworks_opt_net_wifi/0003-librehu-p2p-iface-kept.patch" \
    "Wi-Fi Direct opened again after it was closed"
apply_patch packages/apps/Bluetooth src/com/android/bluetooth/mapclient/MapClientService.java librehuMapStop \
    "$P/packages_apps_Bluetooth/0002-librehu-map-client-stop.patch" "Bluetooth restarted after a crash"
apply_patch frameworks/av services/mediacodec/seccomp_policy/mediacodec-arm.policy librehuOneInclude \
    "$P/frameworks_av/0004-librehu-one-seccomp-include.patch" "media codec service of the Android 8.1 vendor"
apply_patch system/core fs_mgr/fs_mgr.cpp librehuNoMountPoint "$P/system_core/0002-librehu-no-mount-point.patch" \
    "partition of another unit without a folder in this system"

V=prebuilts/vndk/v27
[ -d "$V/arm" ] || { echo "not found: $V" >&2; exit 2; }
if [ -e "$V/.find-ignore" ]; then
    echo "ok: $V (install rules hidden)"
elif [ "$MODE" = --check ]; then
    echo "to fix: $V (install rules hidden)"; exit 1
else
    touch "$V/.find-ignore"
    echo "fixed: $V (install rules hidden)"
fi
