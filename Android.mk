#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),8227l_demo)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif
