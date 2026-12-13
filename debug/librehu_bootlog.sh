#!/system/bin/sh
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# DEBUG of the first JCAC10003 builds (owner's request, 13/12/2026: adb and as many logs as possible; to remove once
# the ROM is stable, with the rest of debug/). Keeps the logs of each boot in /data/misc/librehu/logs/boot-NNNNNN
# (the last 10 boots), copied to the internal storage (/sdcard/LibreHU/logs) once Android has booted:
#   adb pull /sdcard/LibreHU/logs   (or TWRP: /data/media/0/LibreHU/logs, /data/misc/librehu/logs)
#  early (post-fs-data): kernel log of the PREVIOUS boot (pstore console-ramoops / pmsg-ramoops of the LibreHU
#    kernel, MediaTek RAM console /proc/last_kmsg), command line, properties and dmesg so far;
#  late (sys.boot_completed): dmesg, properties, last 50000 lines of every logcat buffer, tombstones and ANR traces,
#    then the copy to the internal storage.
# The whole logcat of every boot is also kept by logpersist (persist.logd.logpersistd=logcatd, device.mk):
# /data/misc/logd/logcat*, or "adb shell logpersist.cat". Never stops the boot: every step may fail.

D=/data/misc/librehu/logs
KEEP=10
mkdir -p $D
chmod 0770 /data/misc/librehu $D

cur() { cat $D/count 2>/dev/null; }
dir_of() { echo $D/boot-$(printf %06d "${1:-0}"); }

case "$1" in
early)
    n=$(cur)
    n=$(( ${n:-0} + 1 ))
    echo $n > $D/count
    B=$(dir_of $n)
    mkdir -p $B/prev-pstore
    date > $B/date-early.txt 2>&1
    cp /sys/fs/pstore/* $B/prev-pstore/ 2>/dev/null
    [ -r /proc/last_kmsg ] && cat /proc/last_kmsg > $B/prev-last_kmsg.txt 2>/dev/null
    cat /proc/cmdline > $B/cmdline.txt 2>/dev/null
    getprop > $B/getprop-early.txt 2>/dev/null
    dmesg > $B/dmesg-early.txt 2>/dev/null
    # oldest boots out
    total=$(ls -d $D/boot-* 2>/dev/null | wc -l)
    if [ "$total" -gt $KEEP ]; then
        ls -d $D/boot-* | sort | head -n $((total - KEEP)) | while read -r old; do rm -rf "$old"; done
    fi
    ;;
late)
    B=$(dir_of "$(cur)")
    mkdir -p $B/tombstones $B/anr
    date > $B/date-boot_completed.txt 2>&1
    dmesg > $B/dmesg-boot_completed.txt 2>/dev/null
    getprop > $B/getprop.txt 2>/dev/null
    logcat -d -b all -v threadtime -t 50000 > $B/logcat-boot_completed.txt 2>&1
    cp /data/tombstones/* $B/tombstones/ 2>/dev/null
    cp -r /data/anr/* $B/anr/ 2>/dev/null
    # copy to the internal storage, owned by media_rw as the files of /sdcard
    S=/data/media/0
    if [ -d $S ]; then
        rm -rf $S/LibreHU/logs
        mkdir -p $S/LibreHU/logs
        cp -r $D/boot-* $S/LibreHU/logs/ 2>/dev/null
        chown -R 1023:1023 $S/LibreHU 2>/dev/null
        chmod -R ug+rwX $S/LibreHU/logs 2>/dev/null
    fi
    ;;
esac
exit 0
