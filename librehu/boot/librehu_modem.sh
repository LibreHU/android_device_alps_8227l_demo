#!/system/bin/sh
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Telephony only when there is a modem. The VINTF manifest of the stock vendor declares android.hardware.radio slot1 to
# slot4 on every unit, although it starts no program that provides it: the Phone app waits for that service without end
# (RIL.<init> -> getRadioProxy -> IRadio.getService(slot1, true)) and stops responding at each boot (report of
# 24/12/2026). ro.radio.noril makes the unit a Wi-Fi only device: ConnectivityService then declares no mobile network
# and RIL.java no longer asks for the radio service. Bluetooth calls (LibreHU Dialer, hands-free profile) do not go
# through the RIL and stay available.
# A modem inside the SoC is told by the MediaTek CCCI driver of the kernel in /sys/kernel/ccci/md_en ("E-..." = modem 1
# enabled); this kernel does not have that file.
# persist.librehu.radio: "on" = telephony even without a modem found (USB modem with its own RIL, tests), "off" =
# never, anything else = detection. Same service as the AC8257 ROM. Started by librehu_modem.rc right after the
# properties of /data are loaded, before system_server.

[ -n "$(getprop ro.radio.noril)" ] && exit 0

MODE=$(getprop persist.librehu.radio)
MD=$(cat /sys/kernel/ccci/md_en 2>/dev/null)

case "$MODE" in
    on) log -p i -t LibreHU-Radio "telephony on (persist.librehu.radio=on, md_en: ${MD:-absent})"; exit 0 ;;
    off) ;;
    *)
        case "$MD" in
            E*) log -p i -t LibreHU-Radio "integrated modem enabled (md_en: $MD): telephony on"; exit 0 ;;
        esac
        ;;
esac

setprop ro.radio.noril 1
log -p i -t LibreHU-Radio "telephony off (md_en: ${MD:-absent}, persist.librehu.radio=${MODE:-auto}): ro.radio.noril=1, Wi-Fi only"
