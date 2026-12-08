#!/system/bin/sh
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# LibreHU (JCAC10003 / AC8227L) : calibration d'usine de la dalle Goodix, comme ivi-services sous le stock (et
# librehu_touchcal de l'UJC201 / AC8257). Le pilote GT9xx Jancar applique la matrice "A B C D E F Div" de
# gt9xx_props ; elle vient de /jancar/config : pointercal-1024x600.xml puis pointercal.xml, noeud de l'identifiant
# de la dalle (19 premiers caracteres de /proc/gt9xx_config). Sans elle (identite), le tactile peut tomber hors de
# l'ecran ou etre inverse. Dans TWRP, la partition jancar est montee en lecture seule dans /tmp le temps de lire.
for P in "$TOUCHCAL_PROPS" /sys/devices/soc/soc:touch@/gt9xx_props /sys/devices/platform/touch/gt9xx_props; do
    [ -n "$P" ] && [ -e "$P" ] && { PROPS=$P; break; }
done
CFG=${TOUCHCAL_CFG:-/proc/gt9xx_config}
DIR=${TOUCHCAL_DIR:-/jancar/config}
[ -n "$PROPS" ] && [ -w "$PROPS" ] || { echo "touchcal: gt9xx_props absent ou non inscriptible (lancer en root)"; exit 1; }
MNT=""
if [ ! -d "$DIR" ]; then
    MNT=/tmp/touchcal_jancar
    mkdir -p "$MNT"
    mount -t ext4 -o ro /dev/block/platform/soc/11230000.mmc/by-name/jancar "$MNT" 2>/dev/null || { echo "touchcal: jancar non montable"; exit 1; }
    DIR=$MNT/config
fi
done_cal() { [ -n "$MNT" ] && umount "$MNT" 2>/dev/null; exit "$1"; }
ID=$(head -c 19 "$CFG" 2>/dev/null)
[ -n "$ID" ] || { echo "touchcal: identifiant de dalle illisible ($CFG)"; done_cal 1; }
for F in "$DIR/pointercal-1024x600.xml" "$DIR/pointercal.xml"; do
    [ -r "$F" ] || continue
    NODE=$(sed -n "/<node touch=\"$ID\">/,/<\/node>/p" "$F")
    [ -n "$NODE" ] || continue
    M=""
    for K in A B C D E F Div; do
        V=$(echo "$NODE" | sed -n "s/.*<item id=\"$K\">\(-\{0,1\}[0-9]\{1,\}\)<\/item>.*/\1/p" | head -n 1)
        [ -n "$V" ] || { M=""; break; }
        M="$M$V "
    done
    case "$M" in ""|*" 0 ") continue;; esac
    echo "$M" > "$PROPS" || { echo "touchcal: ecriture de $PROPS impossible"; done_cal 1; }
    echo "touchcal: $ID -> $M($F)"
    log -p i -t LibreHU-Touch "calibration $ID -> $M($F)" 2>/dev/null
    done_cal 0
done
echo "touchcal: aucune calibration pour la dalle $ID dans $DIR"
log -p w -t LibreHU-Touch "no calibration for panel $ID in $DIR" 2>/dev/null
done_cal 1
