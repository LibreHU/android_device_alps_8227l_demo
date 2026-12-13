#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#

LOCAL_PATH := $(call my-dir)

# Rotation of the panel chosen at each boot (rotation/librehu_rotation.rc), 32-bit ARM static binary built from
# tools/rotation (build.sh arm)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_rotation
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := rotation/librehu_rotation
LOCAL_INIT_RC := rotation/librehu_rotation.rc
include $(BUILD_PREBUILT)
