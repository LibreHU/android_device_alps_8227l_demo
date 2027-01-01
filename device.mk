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

# Android 8.1 libraries the stock vendor was linked with
include $(LOCAL_PATH)/vndk/vndk-27.mk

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

# Wi-Fi: configuration files the Android 8.1 wpa_supplicant of the stock vendor needs before its first start
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/init.librehu.wificonf.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.librehu.wificonf.rc

# Factory touch calibration of the Goodix panel at boot (gt9xx_props from /jancar/config/pointercal*.xml), as
# ivi-services does on the stock firmware
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/librehu_touchcal.sh:$(TARGET_COPY_OUT_SYSTEM)/bin/librehu_touchcal.sh

# Device nodes of the stock root /ueventd.rc (reverse camera driver, camera video node)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/ueventd.ac8227l.rc:root/ueventd.ac8227l.rc

# Software Keymaster 3.0 (keymaster/), spare: the stock vendor keymaster (TEE) loads with the libraries of
# vndk/vndk-27.mk and is used first, as on the stock system. Before them, it needed libkeymaster_staging, an
# Android 8.1 library absent from Android 9, and keystore would wait for the HAL declared by the vendor manifest
# forever. The stock vendor service falls back to this /system/lib/hw implementation.
PRODUCT_PACKAGES += \
    android.hardware.keymaster@3.0-impl-librehu

# LibreHU apps in /system/priv-app (service, launcher, OTA, ViPER4Android, phone, FM, widgets, steering wheel keys,
# sources, Android Auto, CarPlay), with the whitelist of their privileged permissions
# (librehu/privapp-permissions-librehu.xml; APKs from librehu/fetch_apks.sh, which checks it; a missing APK is
# skipped). Same set as the AC8257 ROM without LibreHU Disc (no drive).
# ViPERFX_RE driver: put in /vendor/lib/soundfx by the TWRP zip (tools/fetch_viper.sh), effect declared by
# configs/audio_effects.conf (lineage_8227l_demo.mk). KernelSU Next, LibreHU Helper, Aurora Store: ordinary apps installed at
# the first boot (librehu/userapps, librehu_userapps below).
# Apps targeting Android 9: not for LineageOS 15.1.
PRODUCT_PACKAGES += \
    $(foreach app,LibreHUService LibreHULauncher LibreHUOTA LibreHUViPER LibreHUDialer LibreHUFM LibreHUWidgets \
        LibreHUBtnRemap LibreHUEasySource LibreHUAndroidAuto LibreHUCarPlay,\
        $(if $(wildcard $(LOCAL_PATH)/librehu/$(app).apk),$(app)))

# Apps with compressed native libraries (librehu/native_libs.py, installed as is by librehu/Android.mk): their
# extracted 32-bit libraries in /system/priv-app/<app>/lib/arm/, where Android 9 looks for them for a system app (it
# never extracts them itself).
librehu_lib_app = $(patsubst %-lib,%,$(notdir $(patsubst %/,%,$(dir $(patsubst %/,%,$(dir $(1)))))))
PRODUCT_COPY_FILES += \
    $(foreach f,$(wildcard $(LOCAL_PATH)/librehu/*-lib/arm/*.so),\
        $(f):$(TARGET_COPY_OUT_SYSTEM)/priv-app/$(call librehu_lib_app,$(f))/lib/arm/$(notdir $(f)))

# Speed precompilation (full native code) of these apps when the ROM is built (Android 9 dexpreopt)
PRODUCT_DEXPREOPT_SPEED_APPS += \
    LibreHUService LibreHULauncher LibreHUOTA LibreHUViPER LibreHUDialer LibreHUFM LibreHUWidgets \
    LibreHUBtnRemap LibreHUEasySource LibreHUAndroidAuto LibreHUCarPlay

# Every permission to the LibreHU apps, without asking the user (head unit apps: Android Auto, CarPlay and the
# service start without a visible screen where a request could show):
# - default-permissions-librehu.xml (librehu/permissions): dangerous permissions granted by Android at first boot;
# - librehu_grants (librehu/boot/librehu_grants.sh), at each boot: every dangerous permission asked (updated apps
#   included), overlay, settings, install, VPN and screen capture without asking, no battery saving, notification
#   access, accessibility (BtnRemap), device admin (Android Auto), LibreHU Launcher as default home while none is
#   chosen;
# - config_defaultListenerAccessPackages (overlay): notification access at first boot.
PRODUCT_PACKAGES += \
    default-permissions-librehu.xml \
    librehu_grants

# Serial port of the MCU and amplifier mute for LibreHU-service alone (permission -> group of /dev/ttyMT1 and
# /dev/gpios_ioctl)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/librehu/permissions/librehu-mcu-port.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/permissions/librehu-mcu-port.xml

# KernelSU Next root given by default to every LibreHU app (librehu/ksugrant: org.librehu.* and ViPER4Android), as in the
# AC8257 ROM: KernelSU shows no request, an app without a profile is refused silently. A choice of the user in the manager
# (refusal included) is never changed.
PRODUCT_PACKAGES += \
    librehu_ksugrant

# KernelSU Next (32-bit), LibreHU Helper and Aurora Store installed in /data/app after the first boot (librehu/boot/librehu_userapps.sh),
# when fetch_apks.sh downloaded them
PRODUCT_PACKAGES += \
    $(if $(wildcard $(LOCAL_PATH)/librehu/userapps/*.apk),librehu_userapps)

# Head unit declared to LibreHU-service (core/platform/PlatformMatcher.kt): it takes the Jancar JCAC10003 profile
# (MCU profile jancar-jc-8227l, /dev/ttyMT1) without the automatic detection, as the UJC201 ROM does with
# jancar-ujc201. Read before the service's RRO strings and /vendor/etc/librehu/platform.json; a choice made by hand in
# the service wins. Only believed while the profile's "all" conditions hold (ro.board.platform=ac8227l).
# ro.librehu.platform and ro.librehu.mcu are in system.prop: with a separate vendor partition, this build system writes
# PRODUCT_PROPERTY_OVERRIDES into /vendor/build.prop, which is never flashed on this unit.

# --- DEBUG of the first builds (owner's request, 13/12/2026: adb and as many logs as possible; to remove once the ROM
# is stable, with debug/, its line in sepolicy/private/file_contexts, the DEBUG block of system.prop and the adb
# lines of the product makefile). The properties are in system.prop (see above) ---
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
PRODUCT_PACKAGES += \
    logpersist.start \
    librehu_bootlog

# Values of the stock /vendor/build.prop to replace (never flashed here). Android 10 reads /system/product/build.prop
# last, and there the last file wins, even for ro.*:
# - qemu.hw.mainkeys=1 (the Jancar system draws its own buttons) removes the navigation bar, whatever the overlay says;
# - ro.sf.lcd_density=320 for a 160 dpi panel;
# - ro.adb.secure=1 on the V1.1.80R6 units: DEBUG only, to remove with the block above.
PRODUCT_PRODUCT_PROPERTIES += \
    qemu.hw.mainkeys=0 \
    ro.sf.lcd_density=160 \
    ro.adb.secure=0
