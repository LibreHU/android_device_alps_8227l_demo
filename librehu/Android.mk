#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LibreHU apps built into /system/priv-app (APKs downloaded by fetch_apks.sh, original signature kept). A missing APK
# is skipped: the ROM builds without it. Taken from the AC8257 tree (android_device_alps_ac8257_demo, lineage-16.0),
# without LibreHU Disc (see fetch_apks.sh).
# All privileged, as LibreHU-service asks (SET_TIME, Bluetooth, reliable start): their Android 9 privileged
# permissions are in privapp-permissions-librehu.xml, checked against each downloaded APK by check_privapp.py.
# lineage_8227l_demo.mk sets ro.control_privapp_permissions=log like the stock vendor: a miss is only a logcat
# warning, not a system_server crash at boot.
# Precompiled at build time (dexpreopt, speed filter from PRODUCT_DEXPREOPT_SPEED_APPS in device.mk) without removing
# the dex from the APK (nostripping): the original signature stays valid and an update in /data installs.
#

LOCAL_PATH := $(call my-dir)

LIBREHU_APPS := LibreHUService LibreHULauncher LibreHUOTA LibreHUViPER LibreHUDialer LibreHUFM LibreHUWidgets \
    LibreHUBtnRemap LibreHUEasySource LibreHUAndroidAuto LibreHUCarPlay

# $(1): module name (= APK name), $(2): replaced packages
# <App>.raw (native_libs.py): libraries compressed in the APK. The LineageOS 16.0 build would recompress the APK
# (core/prebuilt_internal.mk, uncompress-shared-libs), which strips its v2 signature: PackageManager would refuse it.
# The APK is then installed as is (ETC module in /system/priv-app/$(1)/, no dexpreopt: Android compiles it at first
# boot) and device.mk copies its extracted libraries to /system/priv-app/$(1)/lib/arm/.
define librehu-priv-app
ifneq ($$(wildcard $$(LOCAL_PATH)/$(1).apk),)
include $$(CLEAR_VARS)
LOCAL_MODULE := $(1)
LOCAL_SRC_FILES := $(1).apk
LOCAL_REQUIRED_MODULES := privapp-permissions-librehu.xml
ifneq ($$(wildcard $$(LOCAL_PATH)/$(1).raw),)
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_SUFFIX := .apk
LOCAL_MODULE_PATH := $$(TARGET_OUT)/priv-app/$(1)
else
LOCAL_MODULE_CLASS := APPS
LOCAL_MODULE_SUFFIX := $$(COMMON_ANDROID_PACKAGE_SUFFIX)
LOCAL_CERTIFICATE := PRESIGNED
LOCAL_DEX_PREOPT := nostripping
LOCAL_PRIVILEGED_MODULE := true
LOCAL_OVERRIDES_PACKAGES := $(2)
endif
include $$(BUILD_PREBUILT)
endif
endef

# LibreHU Launcher: home screen; Trebuchet (LineageOS launcher) stays as a fallback: if LibreHU Launcher crashed at
# boot, without another home screen the boot animation would never end. At first boot Android asks which one to
# keep: choose LibreHU Launcher, "Always".
$(eval $(call librehu-priv-app,LibreHULauncher,Launcher3 Launcher3QuickStep))
# ViPER4Android: equalizer and effects of the ROM; replaces AudioFX (LineageOS equalizer, applied on top of ViPER:
# effects twice, conflict seen on the AC8257 ROM on 13/11/2026) and MusicFX (AOSP's). Without the ViPER APK, AudioFX
# stays.
$(eval $(call librehu-priv-app,LibreHUViPER,AudioFX MusicFX))
$(foreach app,$(filter-out LibreHULauncher LibreHUViPER,$(LIBREHU_APPS)),$(eval $(call librehu-priv-app,$(app),)))

include $(CLEAR_VARS)
LOCAL_MODULE := privapp-permissions-librehu.xml
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_RELATIVE_PATH := permissions
LOCAL_SRC_FILES := privapp-permissions-librehu.xml
include $(BUILD_PREBUILT)

# Dangerous permissions of the LibreHU apps granted at first boot (permissions/, /system/etc/default-permissions)
include $(CLEAR_VARS)
LOCAL_MODULE := default-permissions-librehu.xml
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_RELATIVE_PATH := default-permissions
LOCAL_SRC_FILES := permissions/default-permissions-librehu.xml
include $(BUILD_PREBUILT)

# Every permission to the LibreHU apps at each boot, without asking the user (boot/librehu_grants.sh)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_grants
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := boot/librehu_grants.sh
LOCAL_INIT_RC := boot/librehu_grants.rc
include $(BUILD_PREBUILT)

# KernelSU Next root given at each boot to the LibreHU apps that have no profile yet (ksugrant/), as on the AC8257
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_ksugrant
LOCAL_SRC_FILES := ksugrant/librehu_ksugrant.c
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_CFLAGS := -Wall -Werror
LOCAL_INIT_RC := ksugrant/librehu_ksugrant.rc
include $(BUILD_EXECUTABLE)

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

# Rotation of the panel chosen at each boot (rotation/librehu_rotation.rc), 32-bit ARM static binary built from
# tools/rotation (build.sh arm)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_rotation
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := rotation/librehu_rotation
LOCAL_INIT_RC := rotation/librehu_rotation.rc
include $(BUILD_PREBUILT)

# Ordinary apps installed in /data/app at the first boot (userapps/: KernelSU Next, LibreHU Helper, Aurora Store), APKs in
# /system/etc/librehu, by boot/librehu_userapps.sh
LIBREHU_USERAPPS := $(foreach a,KernelSUNext LibreHUHelper AuroraStore,$(if $(wildcard $(LOCAL_PATH)/userapps/$(a).apk),$(a).apk))
define librehu-user-apk
include $$(CLEAR_VARS)
LOCAL_MODULE := $(1)
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_RELATIVE_PATH := librehu
LOCAL_SRC_FILES := userapps/$(1)
include $$(BUILD_PREBUILT)
endef
$(foreach a,$(LIBREHU_USERAPPS),$(eval $(call librehu-user-apk,$(a))))

ifneq ($(LIBREHU_USERAPPS),)
include $(CLEAR_VARS)
LOCAL_MODULE := librehu_userapps
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
LOCAL_SRC_FILES := boot/librehu_userapps.sh
LOCAL_INIT_RC := boot/librehu_userapps.rc
LOCAL_REQUIRED_MODULES := $(LIBREHU_USERAPPS)
include $(BUILD_PREBUILT)
endif
