#!/system/bin/sh
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Installe dans /data/app les applis ordinaires de la ROM (APK de /system/etc/librehu), une fois Android demarre
# (librehu_userapps.rc), comme la ROM AC8257 (librehu_ksunext.sh, sans le gestionnaire KernelSU Next : pas de
# KernelSU dans le noyau AC8227L) : LibreHU Helper (LibreHUHelper.apk) et Aurora Store (AuroraStore.apk), installes une
# seule fois (persist.librehu.inst.<paquet>) ; desinstalles par l'utilisateur, ils ne reviennent pas.

DIR=/system/etc/librehu

# $1 : APK, $2 : paquet
install_once() {
    [ -f "$DIR/$1" ] || return 0
    pm path "$2" 2>/dev/null | grep -q '^package:' && return 0
    [ "$(getprop persist.librehu.inst.$2)" = 1 ] && return 0
    if out=$(pm install "$DIR/$1" 2>&1); then
        log -p i -t LibreHU-Apps "$2 installed: $out"
        setprop persist.librehu.inst.$2 1
    else
        log -p e -t LibreHU-Apps "$2 not installed: $out"
    fi
}

install_once LibreHUHelper.apk org.librehu.helper
install_once AuroraStore.apk com.aurora.store
