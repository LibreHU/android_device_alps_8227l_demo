/*
 * Copyright (C) 2026 LibreHU
 * SPDX-License-Identifier: Apache-2.0
 *
 * Software Keymaster 3.0 for LineageOS 16.0 on the stock Android 8.1 vendor of the JCAC10003 (AC8227L).
 *
 * The stock /vendor/lib/hw/android.hardware.keymaster@3.0-impl.so needs libkeymaster_staging.so, an Android 8.1
 * library that Android 9 no longer has (system/keymaster), plus the 8.1 ABI of libsoftkeymasterdevice and
 * libkeymaster_portable: it no longer loads. The stock vendor manifest still declares
 * android.hardware.keymaster@3.0::IKeymasterDevice/default over hwbinder, so keystore would wait for it forever
 * (IKeymasterDevice::getService("default") retries while the HAL is declared).
 *
 * The stock service (/vendor/bin/hw/android.hardware.keymaster@3.0-service) loads its implementation in passthrough
 * mode: libhidltransport tries every android.hardware.keymaster@3.0-impl*.so of /odm/lib/hw, /vendor/lib/hw,
 * /system/lib/vndk-sp/hw and /system/lib/hw, and goes on after a library that fails to load. This one, in
 * /system/lib/hw, is then used: the software Keymaster of Android 9 (SoftKeymasterDevice) behind the Keymaster 3.0
 * wrapper of keystore (legacy_keymaster_device_wrapper.cpp, copied unchanged from AOSP android-9.0.0_r1
 * system/security/keystore). The Jancar TEE keymaster (keystore.ac8227l.so) is not used: it links the 8.1
 * libkeymaster_messages.
 */

#define LOG_TAG "android.hardware.keymaster@3.0-impl-librehu"

#include <hardware/keymaster2.h>
#include <keymaster/keymaster_configuration.h>
#include <keymaster/soft_keymaster_device.h>
#include <log/log.h>

#include "legacy_keymaster_device_wrapper.h"

using ::android::hardware::keymaster::V3_0::IKeymasterDevice;
using ::android::keystore::LegacyKeymasterDeviceWrapper;

extern "C" IKeymasterDevice* HIDL_FETCH_IKeymasterDevice(const char* name) {
    ALOGI("software Keymaster 3.0 for \"%s\"", name ? name : "");
    keymaster2_device_t* dev = (new ::keymaster::SoftKeymasterDevice)->keymaster2_device();
    keymaster_error_t rc = ::keymaster::ConfigureDevice(dev);
    if (rc != KM_ERROR_OK) {
        ALOGE("ConfigureDevice failed: %d", rc);
        dev->common.close(&dev->common);
        return nullptr;
    }
    return new LegacyKeymasterDeviceWrapper(dev);
}
