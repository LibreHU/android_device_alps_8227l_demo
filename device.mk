#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS system on the stock Jancar vendor partition of the JCAC10003 (Android 8.1, never rebuilt here).
LOCAL_PATH := device/alps/8227l_demo

# The stock vendor shipped with Android 8.1: full Treble, VNDK-lite (no BOARD_VNDK_VERSION, ro.vndk.version unset,
# ld.config.vndk_lite.txt as the stock system), split SELinux policy with the 27.0 mapping.
PRODUCT_SHIPPING_API_LEVEL := 27

# Settings registers a print listener in Connected devices. Expose the bundled print service.
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.print.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/permissions/android.software.print.xml

# System-side blobs the stock vendor links against (proprietary-files.txt)
$(call inherit-product-if-exists, vendor/jancar/8227l_demo/8227l_demo-vendor.mk)

# Libraries of the stock vendor that AOSP can build but only installs on request (checked after each build by
# tools/ci/check_vendor_libs.sh):
# - vndk-sp (vndk/): /system/lib/vndk-sp, for the GPU driver, gralloc and the graphics mapper inside the system
#   processes; without it libGLES_mali.so is refused by the linker and SurfaceFlinger aborts;
# - libion: gralloc, hwcomposer, video codecs, camera, reverse camera; libyuv: camera; libcurl: GPS (mnld);
#   libxml2: iAP2 service;
# - HIDL interfaces of the vendor services for Wi-Fi, wpa_supplicant and USB.
PRODUCT_PACKAGES += \
    vndk-sp \
    libcurl \
    libion \
    libxml2 \
    libyuv \
    android.hardware.usb@1.0 \
    android.hardware.wifi@1.0 \
    android.hardware.wifi@1.1 \
    android.hardware.wifi.supplicant@1.0

# Bluetooth audio module named by the audio policy of the vendor (in /system/lib/hw on the stock system too)
PRODUCT_PACKAGES += \
    audio.a2dp.default

# iptables-wrapper-1.0, ndc-wrapper-1.0...: programs that the vendor (netdagent) runs in /system/bin, installed by the
# stock system and by LineageOS 16.0 and 17.1, not by this version
PRODUCT_PACKAGES += \
    netutils-wrapper-1.0

PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := normal mdpi
PRODUCT_AAPT_PREF_CONFIG := mdpi
TARGET_SCREEN_WIDTH := 1024
TARGET_SCREEN_HEIGHT := 600

DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay

# Resets the LK boot counter (MetaZone 0x101A2) after each boot, as the stock firmware does
PRODUCT_PACKAGES += \
    mtz_bootok

# Rotation of the panel chosen at each boot (librehu/rotation, tools/rotation): MetaZone dword 0x10033 of the unit,
# else the shape of the framebuffer, else 0; read by the patched SurfaceFlinger and InputReader
# (tools/patch_lineage_sources.sh)
PRODUCT_PACKAGES += \
    librehu_rotation

# Telephony only when there is a modem (librehu/boot/librehu_modem.sh), and a screen that stays on for the units installed
# before the defaults of overlay/frameworks/base/packages/SettingsProvider (librehu/boot/librehu_screen.sh)
PRODUCT_PACKAGES += \
    librehu_modem \
    librehu_screen

# zram swap of the stock ramdisk: the vendor init.ac8227l.rc runs "swapon_all /fstab.enableswap"
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.enableswap:root/fstab.enableswap

# Device permissions of the stock /init.jancar.rc (boot ramdisk), without its daemons
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/init.ac8227l.librehu.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.ac8227l.librehu.rc

# Crash recorder of the stock vendor off (one CPU full for minutes after each crash)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/init.librehu.nodump.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.librehu.nodump.rc

# Factory touch calibration of the Goodix panel at boot (gt9xx_props from /jancar/config/pointercal*.xml), as
# ivi-services does on the stock firmware
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/librehu_touchcal.sh:$(TARGET_COPY_OUT_SYSTEM)/bin/librehu_touchcal.sh

# Device nodes of the stock root /ueventd.rc (reverse camera driver, camera video node)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/ueventd.ac8227l.rc:root/ueventd.ac8227l.rc

# Head unit declared to LibreHU-service (core/platform/PlatformMatcher.kt): it takes the Jancar JCAC10003 profile
# (MCU profile jancar-jc-8227l, /dev/ttyMT1) without the automatic detection, as the UJC201 ROM does with
# jancar-ujc201. Read before the service's RRO strings and /vendor/etc/librehu/platform.json; a choice made by hand in
# the service wins. Only believed while the profile's "all" conditions hold (ro.board.platform=ac8227l).
# ro.librehu.platform is in system.prop.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.librehu.mcu=jancar-jc-8227l

# --- DEBUG of the first builds (owner's request, 13/12/2026: adb and as many logs as possible; to remove once the ROM
# is stable, with debug/, its line in sepolicy/private/file_contexts and the adb lines of the product makefile) ---
# - persist.sys.usb.config=adb: adb on from boot (as the stock), so that a LineageOS that boots can be reached over USB
#   even without its screen (userdebug init also adds adb once the /data properties are loaded);
# - logpersist: logcatd writes every logcat buffer to /data/misc/logd/logcat* (1 MiB files, 256 at most, kernel
#   buffer included) across reboots: adb shell logpersist.cat, or /data/misc/logd from TWRP (system/core
#   logcat/logcatd.rc; logpersist.start is otherwise only in PRODUCT_PACKAGES_DEBUG);
# - ro.logd.kernel=true: logd copies the kernel log into the logcat "kernel" buffer (default on userdebug only);
# - ro.logd.size=4M: 4 MiB per logcat buffer instead of 256 KiB;
# - persist.sys.disable_rescue=true: no Rescue Party (frameworks/base RescueParty.java): a boot loop of the framework
#   does not reset settings nor ask TWRP to wipe /data, so the logs stay;
# - librehu_bootlog (debug/): previous-boot kernel log (pstore console-ramoops / pmsg-ramoops, /proc/last_kmsg),
#   dmesg, properties, logcat, tombstones of each boot in /data/misc/librehu/logs, copied to /sdcard/LibreHU/logs.
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.usb.config=adb \
    persist.logd.logpersistd=logcatd \
    ro.logd.kernel=true \
    ro.logd.size=4M \
    persist.sys.disable_rescue=true
PRODUCT_PACKAGES += \
    logpersist.start \
    librehu_bootlog
