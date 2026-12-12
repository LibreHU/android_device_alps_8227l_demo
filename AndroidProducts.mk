#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS 15.1: "lunch lineage_8227l_demo" sets LINEAGE_BUILD=8227l_demo and build/core/product_config.mk then
# only looks for device/*/8227l_demo/lineage.mk (run 48128604797: 'Can not locate config makefile for product
# "lineage_8227l_demo"'). LineageOS 16.0 and later read PRODUCT_MAKEFILES instead (lineage_8227l_demo.mk there).
PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/lineage.mk

COMMON_LUNCH_CHOICES := \
    lineage_8227l_demo-userdebug
