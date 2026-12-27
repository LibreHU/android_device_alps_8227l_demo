#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LineageOS for the Jancar JCAC10003 (Autochips AC8227L = MT8127 family, 4 x Cortex-A7, Mali-450, 1024 x 600 LVDS).
# Built: boot image (stock kernel + LineageOS ramdisk) and system image. The vendor partition stays the stock one.
# Values from the stock boot.img headers (V1.1.80R6 and V1.1.21R7: same), scatter and kernel config (docs/RECOVERY.md).
DEVICE_PATH := device/alps/8227l_demo

# Architecture
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a7

TARGET_BOARD_PLATFORM := ac8227l
TARGET_BOOTLOADER_BOARD_NAME := 8227L_demo
TARGET_NO_BOOTLOADER := true
TARGET_OTA_ASSERT_DEVICE := 8227L_demo,8227l_demo
# Recovery: TWRP (branch TWRP of this repository)
TARGET_NO_RECOVERY := true

# The stock kernel has CONFIG_ANDROID_BINDER_IPC_32BIT=y: 32-bit binder ABI in the system
TARGET_USES_64_BIT_BINDER := false

# Kernel: stock 3.18.79 of V1.1.21R7, the firmware of the stock vendor (its modules need it: prebuilt/README.md);
# it only unpacks gzip ramdisks.
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
# vendor/lineage/build/tasks/kernel.mk (lineage-16.0) stops when it is empty, even with a prebuilt kernel
# (run 2: "BOARD_KERNEL_IMAGE_NAME not defined"); the stock image is a zImage with the DTB appended
BOARD_KERNEL_IMAGE_NAME := zImage-dtb
BOARD_KERNEL_BASE := 0x80000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x04000000
BOARD_KERNEL_TAGS_OFFSET := 0x06900000
# clk_ignore_unused: as the images of the LibreHU kernel CI and its TWRP image (the display clocks the LK turned on
# stay on even when no driver claims them); the CI puts the LibreHU kernel in place of prebuilt/kernel
BOARD_KERNEL_CMDLINE := buildvariant=userdebug clk_ignore_unused
BOARD_MKBOOTIMG_ARGS := --kernel_offset $(BOARD_KERNEL_OFFSET) --ramdisk_offset $(BOARD_RAMDISK_OFFSET) \
    --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
# Same os_version / os_patch_level as the stock headers (12.0.0, 2021-10): the LK hands them to the TEE (keymaster
# rollback check). After the build's own values in the mkbootimg command (core/Makefile), so they win.
BOARD_MKBOOTIMG_ARGS += --os_version 12.0.0 --os_patch_level 2021-10-01

# Partitions (stock scatter)
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736
BOARD_VENDORIMAGE_PARTITION_SIZE := 536870912
BOARD_CACHEIMAGE_PARTITION_SIZE := 268435456
BOARD_USERDATAIMAGE_PARTITION_SIZE := 1048576000
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_COPY_OUT_VENDOR := vendor

# Audio policy: audio_policy_configuration.xml of the stock vendor, as the stock 8.1 system (its logcat: APM::Serializer
# reads /odm/etc then /vendor/etc/audio_policy_configuration.xml). Without this flag the audio policy of Android 9
# reads audio_policy.conf (frameworks/av/services/audiopolicy/Android.mk), and Android 10 does not build at all:
# "#error Audio policy no longer supports legacy .conf configuration format" (AudioPolicyManager.cpp, CI run
# 48977600118 of 12/12/2026).
USE_XML_AUDIO_POLICY_CONF := 1

# Bluetooth of a head unit: Class of Device "Car audio" and A2DP sink (bluetooth/bdroid_buildcfg.h); profiles of the car
# side in overlay/packages/apps/Bluetooth
BOARD_BLUETOOTH_BDROID_BUILDCFG_INCLUDE_DIR := $(DEVICE_PATH)/bluetooth

# Properties
TARGET_SYSTEM_PROP += $(DEVICE_PATH)/system.prop

# GPS program of the stock vendor: libmnl.so destroys the same mutex twice each time the GPS stops. Android 8.1 answers
# EBUSY and the program goes on; since Android 9 the C library stops a program of SDK 28 or more there. LineageOS lets the
# loader give one program the SDK version it was made for (bionic, linker.cpp SDK_VERSION_OVERRIDES).
TARGET_PROCESS_SDK_VERSION_OVERRIDE := /vendor/bin/mnld=27

# SELinux: the vendor policy is the stock one (vendor partition, 27.0 mapping). System side: the mtz_bootok domain.
BOARD_PLAT_PRIVATE_SEPOLICY_DIR += $(DEVICE_PATH)/sepolicy/private

# LineageOS labels fuseblk as vfat (device/lineage/sepolicy/common/private/genfs_contexts) and the stock Jancar
# vendor policy as sdcardfs (first line of nonplat_sepolicy.cil): at boot secilc refuses the two genfscon, init
# loads no policy and reboots to the bootloader (seen on the AC8257 tree, 12/11/2026). tools/patch_lineage_sources.sh
# drops the LineageOS line after repo sync; without it, the build stops here.
ifneq ($(filter-out 0,$(shell grep -s -c '^genfscon fuseblk ' device/lineage/sepolicy/common/private/genfs_contexts)),)
$(error genfscon fuseblk of LineageOS conflicts with the Jancar vendor policy: run device/alps/8227l_demo/tools/patch_lineage_sources.sh from the top of the sources)
endif

-include vendor/jancar/8227l_demo/BoardConfigVendor.mk
