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

# Telephony only when there is a modem: ro.radio.noril otherwise (boot/librehu_modem.sh)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_modem
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := boot/librehu_modem.sh
LOCAL_INIT_RC := boot/librehu_modem.rc
include $(BUILD_PREBUILT)

# Screen that stays on, once, on units installed before the defaults of the overlay (boot/librehu_screen.sh)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_screen
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := boot/librehu_screen.sh
LOCAL_INIT_RC := boot/librehu_screen.rc
include $(BUILD_PREBUILT)
