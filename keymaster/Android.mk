#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Software Keymaster 3.0 found by the stock vendor keymaster service once its own implementation fails to load on
# Android 9 and 10 (see librehu_keymaster.cpp). /system/lib/hw, system libraries of Android 9 / 10 only (the stock vendor has no
# copy of them, so they resolve to /system/lib).
#

LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.keymaster@3.0-impl-librehu
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_SRC_FILES := \
    legacy_keymaster_device_wrapper.cpp \
    librehu_keymaster.cpp
LOCAL_CFLAGS := -Wall -Werror
LOCAL_SHARED_LIBRARIES := \
    android.hardware.keymaster@3.0 \
    libcrypto \
    libcutils \
    libhardware \
    libhidlbase \
    libhidltransport \
    libkeymaster_messages \
    libkeymaster_portable \
    liblog \
    libsoftkeymasterdevice \
    libutils
include $(BUILD_SHARED_LIBRARY)
