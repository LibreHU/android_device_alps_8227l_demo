#!/usr/bin/env python3
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
"""Native libraries of the LibreHU APKs of this folder, for librehu/Android.mk and device.mk. Run by fetch_apks.sh.

32-bit version of the AC8257 script (the AC8227L is armeabi-v7a only), Python 3.6 (CI build container).

Android 9 never extracts the native libraries of a system app that was not updated (PackageManagerService
derivePackageAbi: "We shouldn't attempt to extract libs from system app when it was not updated"): a priv-app
loads them from <app>/lib/<isa>/, or straight from the APK when they are stored uncompressed and 4 KiB aligned.
And the build of LineageOS 16.0 rewrites a PRESIGNED prebuilt APK whose libraries are compressed
(core/prebuilt_internal.mk, uncompress-shared-libs: zip -d + zip -0), which strips its APK Signature Scheme v2
block: PackageManager then refuses the app ("Signature stripped?").

So, for each APK:
  - no native library: nothing to do;
  - native libraries but none for armeabi-v7a: the app cannot run on this device, the APK is deleted (the build
    then skips it, as any missing APK);
  - armeabi-v7a libraries all stored and aligned: nothing to do (normal prebuilt app, the build leaves it as is);
  - otherwise "raw" install: <App>.raw is written and the armeabi-v7a libraries are extracted to <App>-lib/arm/;
    Android.mk installs the APK untouched in /system/priv-app/<App>/ and device.mk copies <App>-lib/arm/*.so to
    /system/priv-app/<App>/lib/arm/ (no dexpreopt for such an app: Android compiles it at first boot).
Files of an earlier run are replaced.

  native_libs.py <folder>
"""
import shutil
import struct
import sys
import zipfile
from pathlib import Path

ABI = "armeabi-v7a"
ISA = "arm"


def data_offset(f, info):
    f.seek(info.header_offset)
    h = f.read(30)
    name_len, extra_len = struct.unpack("<HH", h[26:30])
    return info.header_offset + 30 + name_len + extra_len


def main(folder):
    folder = Path(folder)
    for apk in sorted(folder.glob("*.apk")):
        app = apk.stem
        raw, libdir = folder / (app + ".raw"), folder / (app + "-lib")
        if raw.exists():
            raw.unlink()
        shutil.rmtree(str(libdir), ignore_errors=True)
        z = zipfile.ZipFile(str(apk))
        libs = {}
        for i in z.infolist():
            parts = i.filename.split("/")
            if len(parts) == 3 and parts[0] == "lib" and parts[2].endswith(".so"):
                libs.setdefault(parts[1], []).append(i)
        if not libs:
            print("{}: no native library".format(app))
            continue
        if ABI not in libs:
            z.close()
            apk.unlink()
            print("{}: no {} library (only {}): not installable on this 32-bit device, APK removed".format(
                app, ABI, ", ".join(sorted(libs))))
            continue
        with open(str(apk), "rb") as f:
            bad = [i.filename for i in libs[ABI] if i.compress_type != zipfile.ZIP_STORED or data_offset(f, i) % 4096]
        if not bad:
            print("{}: {}, {} libraries loadable from the APK".format(app, ABI, len(libs[ABI])))
            continue
        out = libdir / ISA
        out.mkdir(parents=True)
        for i in libs[ABI]:
            (out / i.filename.split("/")[2]).write_bytes(z.read(i))
        raw.write_text(ABI + "\n")
        print("{}: {}, {} of {} libraries compressed or unaligned: raw install, libraries extracted to {}/".format(
            app, ABI, len(bad), len(libs[ABI]), out.relative_to(folder)))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
