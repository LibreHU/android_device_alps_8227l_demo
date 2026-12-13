#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS for the Jancar JCAC10003 (Autochips AC8227L), stock product full_8227L_demo.
# DEBUG of the first builds, to remove once stable (with the DEBUG block of device.mk): adb from boot without
# authorization (owner's request, 13/12/2026: adb in case Android boots). lineage-15.1 has no
# WITH_ADB_INSECURE and vendor/lineage/config/common.mk sets ro.adb.secure=1 on userdebug: this value comes first, and
# the first value of a property wins (build/make core/Makefile, uniq-pairs-by-first-component). Used by adbd on
# userdebug only (ALLOW_ADBD_NO_AUTH, system/core/adb/Android.mk). Anyone plugged into the unit's USB gets a shell.
PRODUCT_SYSTEM_DEFAULT_PROPERTIES += \
    ro.adb.secure=0

# adb root allowed (Developer options > Root access: "ADB only" = 2): without it LineageOS refuses adb root
# (system/core/adb/services.cpp, persist.sys.root_access & 2). A value chosen in the settings (in /data) wins.
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.root_access=2

$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, vendor/lineage/config/common_full_tablet_wifionly.mk)
$(call inherit-product, device/alps/8227l_demo/device.mk)

PRODUCT_DEVICE := 8227l_demo
PRODUCT_NAME := lineage_8227l_demo
PRODUCT_BRAND := alps
PRODUCT_MODEL := 8227L_demo
PRODUCT_MANUFACTURER := alps

# Same device name as the stock build.prop (ro.product.device=8227L_demo): some Jancar apps and the vendor
# read it.
PRODUCT_BUILD_PROP_OVERRIDES += \
    TARGET_DEVICE=8227L_demo \
    PRODUCT_NAME=full_8227L_demo
