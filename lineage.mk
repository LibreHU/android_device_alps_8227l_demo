#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS for the Jancar JCAC10003 (Autochips AC8227L), stock product full_8227L_demo.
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
