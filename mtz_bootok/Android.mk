#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Android.mk, not Android.bp: Android 8.1 only reads the Android.bp files of the folders listed in build/soong/root.bp
# (device/*/*, this folder is one level below), and PRODUCT_PACKAGES ignores a name that no module has. With an
# Android.bp here the program was in no 15.1 image. Android 9 and later find the files at any depth.
LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := mtz_bootok
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := mtz_bootok.c
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_CFLAGS := -Wall -Werror
LOCAL_INIT_RC := mtz_bootok.rc
include $(BUILD_EXECUTABLE)
