# TWRP for the Jancar JCAC10003 (Autochips AC8227L = MT8127 family, 4 x Cortex-A7, Mali-450, 1024 x 600 LVDS).
# Values from the stock V1.1.21R7 images of the project owner's unit (boot.img header, recovery.fstab, GPT); the
# V1.1.80R6 images have the same header values.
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

# Kernel: stock 3.18.79 of V1.1.21R7, the one the unit runs (prebuilt/README.md). It only unpacks gzip ramdisks.
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
BOARD_KERNEL_BASE := 0x80000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x04000000
BOARD_KERNEL_TAGS_OFFSET := 0x06900000
# No BOARD_KERNEL_CMDLINE: the build adds buildvariant=$(TARGET_BUILD_VARIANT) itself (twrp-8227l-build-5 had
# "buildvariant=eng buildvariant=eng"). Stock recovery: "buildvariant=userdebug" only.
BOARD_MKBOOTIMG_ARGS := --kernel_offset $(BOARD_KERNEL_OFFSET) --ramdisk_offset $(BOARD_RAMDISK_OFFSET) \
    --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
# Same os_version / os_patch_level as the stock boot and recovery headers (12.0.0, 2021-10): the LK hands them to
# the TEE (keymaster rollback check). Placed after the build's own values in the mkbootimg command, so they win.
BOARD_MKBOOTIMG_ARGS += --os_version 12.0.0 --os_patch_level 2021-10-01

# Partitions (stock scatter; userdata grows to the end of the eMMC)
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 16777216
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736
BOARD_VENDORIMAGE_PARTITION_SIZE := 536870912
BOARD_CACHEIMAGE_PARTITION_SIZE := 268435456
BOARD_USERDATAIMAGE_PARTITION_SIZE := 1048576000
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_COPY_OUT_VENDOR := vendor

# Recovery
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
BOARD_HAS_NO_SELECT_BUTTON := true
BOARD_HAS_LARGE_FILESYSTEM := true
BOARD_SUPPRESS_SECURE_ERASE := true
RECOVERY_SDCARD_ON_DATA := true
# Pixel format: not set, TWRP reads it from the framebuffer. If the colours are swapped on the unit, try
# TARGET_RECOVERY_PIXEL_FORMAT := "BGRA_8888" (then "RGBX_8888").
RECOVERY_GRAPHICS_USE_LINELENGTH := true
# TWRP fills in the LUN number (%d). The MTK f_mass_storage names the first LUN "lun" and the next ones lun0, lun1
# (fsg_sysfs_update): lun%d reaches the second one; USB mass storage is a fallback here, MTP is the main path.
TARGET_USE_CUSTOM_LUN_FILE_PATH := /sys/class/android_usb/android0/f_mass_storage/lun%d/file

# TWRP
# Landscape theme (1024 x 600). Portrait MIPI panels (720 x 1280, 800 x 1280) mounted sideways: persist.twrp.rotation
# = 90, set at boot by librehu_rotation (init.recovery.ac8227l.rc); TWRP turns the picture and scales the theme,
# touchrot turns the touch.
TW_THEME := landscape_mdpi
TW_DEVICE_VERSION := 8227L
# Size: the stock kernel only unpacks gzip ramdisks and RECOVERY is 16 MiB (build 2 made 20.3 MB). French stays
# (theme/common/languages); the CJK fonts (4.4 MB), python3, nano, bash and tzdata go.
TW_EXTRA_LANGUAGES := false
TW_EXCLUDE_PYTHON := true
TW_EXCLUDE_NANO := true
TW_EXCLUDE_BASH := true
TW_EXCLUDE_TZDATA := true
TW_DEFAULT_LANGUAGE := fr
TW_USE_TOOLBOX := true
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_SUPERSU := true
TW_NO_SCREEN_BLANK := true
# Brightness: the Jancar LED driver is inverted (0 = brightest, 255 = dimmest: led-core.c of the kernel, rebuilt
# from the stock). TWRP writes 0..255 to /tmp/twbl, jacfix writes 255 - value to lcd-backlight (as touchfix on the
# UJC201).
TW_BRIGHTNESS_PATH := "/tmp/twbl"
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 180
# Status line written by /sbin/jacfix (CPU temperature of thermal_zone0 + MCU state); TWRP shows it as is
# (tools/twrp/apply_twrp_patches_8227l.py, patch 1). Without jacfix the file holds the temperature only.
TW_CUSTOM_CPU_TEMP_PATH := "/tmp/twcpu"
# /data is not encrypted on the stock firmware (encryptable=footer, no forceencrypt): no crypto, smaller image
TW_INCLUDE_CRYPTO := false
