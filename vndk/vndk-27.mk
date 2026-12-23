#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Android 8.1 libraries for the stock vendor partition (VNDK-lite, never rebuilt), included by device.mk.
#
# Its programs and drivers were linked with the /system of Android 8.1. With the libraries of this LineageOS version
# most of them do not load (GPU driver, gralloc, hwcomposer, audio, Wi-Fi, camera: symbols or libraries that are
# gone), and the unit stays on the boot logo. They get their own copies, apart from those of the system:
# - /system/lib/vndk-sp-27: libraries used inside the system processes too, by the GPU driver, gralloc and
#   RenderScript;
# - /system/lib/vndk-27: the others, for the vendor processes;
# - /system/lib/vndk-sp/hw: HIDL shared memory. The libhidltransport of Android 8.1 opens it by this path
#   (ro.vndk.version is not set); without it, it would take the module of this LineageOS version in /system/lib/hw.
# Linker namespaces: tools/lineage-patches/system_core (ld.config.vndk_lite.txt).
#
# Sources of the copies:
# - prebuilts/vndk/v27: AOSP snapshot of the Android 8.1 VNDK, part of the LineageOS sources (its own install rules are
#   hidden from the build by tools/patch_lineage_sources.sh);
# - vendor/jancar/8227l_demo/proprietary/lib: stock libraries that AOSP does not have;
# - vendor/jancar/8227l_demo/proprietary/lib/vndk-27: stock copies of AOSP libraries, taken instead of the snapshot:
#   changed by MediaTek (binder, gui, ui, stagefright, media_helper, netutils, sysutils) or absent from the snapshot
#   (camera: libskia and what it needs).
# tools/ci/check_vendor_libs.sh stops the CI when one of the files that the vendor loads is not in the image.

vndk27_aosp := prebuilts/vndk/v27/arm/arch-arm-armv7-a-neon/shared
vndk27_blobs := vendor/jancar/8227l_demo/proprietary/lib

vndk27_stock := $(wildcard $(vndk27_blobs)/*.so) $(wildcard $(vndk27_blobs)/vndk-27/*.so)
vndk27_core := $(wildcard $(vndk27_aosp)/vndk-core/*.so)
vndk27_sp := $(wildcard $(vndk27_aosp)/vndk-sp/*.so)
vndk27_hidl_memory := $(vndk27_aosp)/vndk-sp/android.hidl.memory@1.0-impl.so

ifeq ($(wildcard $(vndk27_blobs)/vndk-27/libbinder.so),)
$(error $(vndk27_blobs)/vndk-27 not found: update android_vendor_jancar_8227l_demo)
endif
ifeq ($(wildcard $(vndk27_hidl_memory)),)
$(error $(vndk27_aosp) not found: repo sync prebuilts/vndk/v27)
endif

# The stock copy wins over the one of the snapshot
vndk27_stock_names := $(notdir $(vndk27_stock))
vndk27_core := $(foreach f,$(vndk27_core),$(if $(filter $(notdir $(f)),$(vndk27_stock_names)),,$(f)))

PRODUCT_COPY_FILES += \
    $(foreach f,$(vndk27_stock) $(vndk27_core),$(f):$(TARGET_COPY_OUT_SYSTEM)/lib/vndk-27/$(notdir $(f))) \
    $(foreach f,$(filter-out $(vndk27_hidl_memory),$(vndk27_sp)),$(f):$(TARGET_COPY_OUT_SYSTEM)/lib/vndk-sp-27/$(notdir $(f))) \
    $(vndk27_hidl_memory):$(TARGET_COPY_OUT_SYSTEM)/lib/vndk-sp/hw/android.hidl.memory@1.0-impl.so
