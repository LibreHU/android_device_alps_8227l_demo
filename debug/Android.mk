#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# DEBUG of the first builds (owner's request, 13/12/2026): logs of each boot kept in /data/misc/librehu/logs and
# copied to /sdcard/LibreHU/logs (librehu_bootlog.sh). To remove once the ROM is stable, with the DEBUG block of
# device.mk and /system/bin/librehu_bootlog in sepolicy/private/file_contexts.

LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := librehu_bootlog
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := librehu_bootlog.sh
LOCAL_INIT_RC := librehu_bootlog.rc
include $(BUILD_PREBUILT)
