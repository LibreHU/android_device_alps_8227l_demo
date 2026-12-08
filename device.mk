#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS system on the stock Jancar vendor partition of the JCAC10003 (Android 8.1, never rebuilt here).
LOCAL_PATH := device/alps/8227l_demo

# The stock vendor shipped with Android 8.1: full Treble, VNDK-lite (no BOARD_VNDK_VERSION, ro.vndk.version unset,
# ld.config.vndk_lite.txt as the stock system), split SELinux policy with the 27.0 mapping.
PRODUCT_SHIPPING_API_LEVEL := 27

# System-side blobs the stock vendor links against (proprietary-files.txt)
$(call inherit-product-if-exists, vendor/jancar/8227l_demo/8227l_demo-vendor.mk)

PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := normal mdpi
PRODUCT_AAPT_PREF_CONFIG := mdpi
TARGET_SCREEN_WIDTH := 1024
TARGET_SCREEN_HEIGHT := 600

DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay

# Resets the LK boot counter (MetaZone 0x101A2) after each boot, as the stock firmware does
PRODUCT_PACKAGES += \
    mtz_bootok

# zram swap of the stock ramdisk: the vendor init.ac8227l.rc runs "swapon_all /fstab.enableswap"
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.enableswap:root/fstab.enableswap

# Device permissions of the stock /init.jancar.rc (boot ramdisk), without its daemons
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/init.ac8227l.librehu.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.ac8227l.librehu.rc

# Factory touch calibration of the Goodix panel at boot (gt9xx_props from /jancar/config/pointercal*.xml), as
# ivi-services does on the stock firmware
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/librehu_touchcal.sh:$(TARGET_COPY_OUT_SYSTEM)/bin/librehu_touchcal.sh

# Device nodes of the stock root /ueventd.rc (reverse camera driver, camera video node)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/ueventd.ac8227l.rc:root/ueventd.ac8227l.rc
