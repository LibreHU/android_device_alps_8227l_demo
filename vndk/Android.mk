# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# /system/lib/vndk-sp: second copy of the libraries that the drivers of the stock vendor (GPU, gralloc, mapper) load
# inside the system processes. Those drivers live in the linker namespace "sphal", which takes these libraries from
# the namespace "vndk" only, and that one searches /vendor/lib/vndk-sp and /system/lib/vndk-sp
# (/system/etc/ld.config.txt): without this folder libGLES_mali.so cannot be loaded and SurfaceFlinger aborts.
# Same recipe as the LineageOS 15.1 trees that keep a stock Android 8 vendor without BOARD_VNDK_VERSION
# (android_device_xiaomi_msm8996-common, vndk/).
LOCAL_PATH := $(call my-dir)

include $(LOCAL_PATH)/vndk-sp-libs.mk

define define-vndk-sp-lib
include $$(CLEAR_VARS)
LOCAL_MODULE := $1.vndk-sp-gen
LOCAL_MODULE_CLASS := SHARED_LIBRARIES
LOCAL_PREBUILT_MODULE_FILE := $$(TARGET_OUT_INTERMEDIATE_LIBRARIES)/$1.so
LOCAL_STRIP_MODULE := false
LOCAL_MULTILIB := first
LOCAL_MODULE_TAGS := optional
LOCAL_INSTALLED_MODULE_STEM := $1.so
LOCAL_MODULE_SUFFIX := .so
LOCAL_MODULE_RELATIVE_PATH := vndk-sp
include $$(BUILD_PREBUILT)
endef

$(foreach lib,$(VNDK_SP_LIBRARIES),\
    $(eval $(call define-vndk-sp-lib,$(lib))))

include $(CLEAR_VARS)
LOCAL_MODULE := vndk-sp
LOCAL_MODULE_TAGS := optional
LOCAL_REQUIRED_MODULES := $(addsuffix .vndk-sp-gen,$(VNDK_SP_LIBRARIES))
include $(BUILD_PHONY_PACKAGE)
