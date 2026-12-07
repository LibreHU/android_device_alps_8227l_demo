LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),8227l_demo)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif
