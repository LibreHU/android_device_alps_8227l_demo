#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS for the Jancar JCAC10003 (Autochips AC8227L), stock product full_8227L_demo.
# Privileged permission whitelist in "log", like the stock vendor build.prop (ro.control_privapp_permissions=log).
# LineageOS sets "enforce" (vendor/lineage/config/common.mk): a privileged permission of a /system/priv-app app
# missing from the lists then makes system_server crash at each boot (PermissionManagerService, systemReady). In
# "log" it is granted and only logged. ro.* keep their first value (core/Makefile uniq-pairs-by-first-component):
# set here, before the inherit-product lines, it wins over the LineageOS one. librehu/check_privapp.py keeps the
# list right anyway.
PRODUCT_SYSTEM_DEFAULT_PROPERTIES += \
    ro.control_privapp_permissions=log

# Audio effects with the ViPER4Android RE driver (configs/audio_effects.conf, driver put in /vendor/lib/soundfx by the
# TWRP zip). Before the inherits: the first PRODUCT_COPY_FILES entry of a destination wins (build/make core/Makefile,
# unique_product_copy_files_destinations), and AOSP's file has the same destination (full_base.mk).
PRODUCT_COPY_FILES += \
    device/alps/8227l_demo/configs/audio_effects.conf:system/etc/audio_effects.conf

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
