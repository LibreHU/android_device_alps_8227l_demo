#!/sbin/sh
# LibreHU - LineageOS pour la Jancar JCAC10003 (AC8227L) : installateur TWRP fait par tools/make_flashable_zip.py.
# Ecrit system (ANDROID : image brute en morceaux de 1 Gio, empreinte relue sur toute l'image), boot (BOOTIMG : image
# avec le menu de demarrage LibreHU, ou sans si « plain » est dans le nom du zip), et la TWRP du zip dans RECOVERY
# seulement si elle est plus recente que celle qui tourne (getprop ro.librehu.twrp ; sauf LibreHU/keep-recovery dans
# la memoire interne). Sauvegarde boot et recovery avant de les ecrire. N'efface pas /data, ne touche ni vendor ni
# jancar. Mises a jour par l'appli Mises a jour de LineageOS : meme version de LineageOS seulement.
# Essai sur PC : L8_TEST=1 L8_BYNAME=<dossier de fichiers> L8_SDCARD=<dossier> L8_TMP=<dossier> L8_TWRP=<version>.
OUTFD=$2
ZIPFILE=$3
ui_print() { if [ -n "$OUTFD" ] && [ -e /proc/self/fd/$OUTFD ] && [ -z "$L8_TEST" ]; then echo "ui_print $1" > /proc/self/fd/$OUTFD; echo "ui_print" > /proc/self/fd/$OUTFD; else echo "$1"; fi; }
abort() { ui_print "ERROR: $1"; cleanup; exit 1; }

BYNAME=${L8_BYNAME:-/dev/block/platform/soc/11230000.mmc/by-name}
SDCARD=${L8_SDCARD:-/data/media/0}
TMPD=${L8_TMP:-/tmp}/librehu_lineage
OTAZIP=${L8_TMP:-/tmp}/librehu_lineage_ota.zip

cleanup() {
	rm -f $OTAZIP
	[ -n "$L8_TEST" ] && return
	sync
	rm -rf $TMPD
}

# Mise a jour par l'appli Mises a jour de LineageOS (RecoverySystem.installPackage) : le zip est dans /data, TWRP passe
# « @/cache/recovery/block.map », ecrit par uncrypt : 1re ligne le peripherique bloc de /data, 2e la taille du zip et
# celle d'un bloc, 3e le nombre de plages, puis une plage « debut fin » par ligne, en blocs, fin exclue
# (bootable/recovery : uncrypt/uncrypt.cpp). Le zip est relu plage par plage dans /tmp (en memoire), comme sur l'UJC201.
blockmap_zip() {
	{
		read -r DEV || return 1
		read -r FSIZE BSIZE || return 1
		read -r NRANGES || return 1
		[ -b "$DEV" ] || [ -f "$DEV" ] || return 1
		case "$FSIZE$BSIZE$NRANGES" in ''|*[!0-9]*) return 1;; esac
		[ "$BSIZE" -gt 0 ] && [ "$NRANGES" -gt 0 ] || return 1
		: > "$2" || return 1
		POS=0
		I=0
		while [ $I -lt "$NRANGES" ]; do
			read -r START END || return 1
			[ "$END" -gt "$START" ] || return 1
			dd if="$DEV" of="$2" bs="$BSIZE" skip="$START" seek="$POS" count=$((END - START)) conv=notrunc 2>/dev/null || return 1
			POS=$((POS + END - START))
			I=$((I + 1))
		done
	} < "$1"
	dd if=/dev/null of="$2" bs=1 seek="$FSIZE" 2>/dev/null
	[ "$(stat -c %s "$2")" = "$FSIZE" ]
}
OTA=0
case "$ZIPFILE" in
	@*)
		OTA=1
		ui_print "Zip of the Updater app: reading it back from /data (block map)..."
		blockmap_zip "${ZIPFILE#@}" $OTAZIP || abort "update zip unreadable (${ZIPFILE#@})"
		ZIPFILE=$OTAZIP
		;;
esac

part() { [ -n "$L8_TEST" ] && echo "$BYNAME/$1" && return; [ -e $BYNAME/$1 ] && echo $BYNAME/$1 && return; echo /dev/block/by-name/$1; }
info() { unzip -p "$ZIPFILE" info/$1 2>/dev/null; }
psize() { S=$(blockdev --getsize64 $1 2>/dev/null); [ -z "$S" ] && S=$(stat -c %s $1); echo $S; }

ZVER=$(info lineage_version)
ui_print "LibreHU - LineageOS ${ZVER:-?} (JCAC10003 / AC8227L)"
ui_print "--------------------------------"
ui_print "build: $(info build)"

# --- appareil : TWRP LibreHU de la JCAC10003 (ro.librehu.twrp = 8227L-b<N>-<commit>) ou ro.product.device 8227l_demo
if [ -z "$L8_TEST" ]; then
	DEV=$(getprop ro.product.device | tr 'A-Z' 'a-z')
	case "$(getprop ro.librehu.twrp)" in
		8227L-*) ;;
		*) [ "$DEV" = 8227l_demo ] || abort "device \"$DEV\" not supported (JCAC10003, 8227l_demo)";;
	esac
fi

# --- canal de mise a jour : l'appli Mises a jour ne passe que d'une LineageOS a la meme version (chaque version a son
# flux, release lineage-<version>-8227l-ota). Un flash a la main dans TWRP reste libre. Rien n'est ecrit avant ce point.
if [ "$OTA" = 1 ]; then
	[ -n "$ZVER" ] || abort "zip without a LineageOS version (info/lineage_version): update refused"
	SYSRO=${L8_TMP:-/tmp}/librehu_sysro
	mkdir -p $SYSRO
	CUR=
	if mount -t ext4 -o ro $(part ANDROID) $SYSRO 2>/dev/null; then
		for bp in $SYSRO/system/build.prop $SYSRO/build.prop; do
			[ -f $bp ] && CUR=$(sed -n 's/^ro.lineage.build.version=//p' $bp | head -n 1) && break
		done
		umount $SYSRO 2>/dev/null
	fi
	rmdir $SYSRO 2>/dev/null
	[ -n "$CUR" ] || abort "installed LineageOS version unreadable: update refused (flash the zip by hand in TWRP)"
	if [ "$CUR" != "$ZVER" ]; then
		ui_print "LineageOS $ZVER update over LineageOS $CUR: refused,"
		ui_print "each version has its own update channel."
		ui_print "To change version: flash the zip by hand in TWRP."
		abort "update channel: LineageOS $CUR, zip $ZVER"
	fi
	ui_print "update channel: LineageOS $CUR -> $ZVER: OK"
fi

rm -rf $TMPD; mkdir -p $TMPD
unzip -o -q "$ZIPFILE" 'info/*' 'boot*.img' -d $TMPD || abort "cannot extract the zip"
unzip -o -q "$ZIPFILE" 'recovery/*' -d $TMPD 2>/dev/null

# --- protection d'ecriture logicielle de l'eMMC (pilote msdc stock, docs/RECOVERY.md piege 17) : 0 sous TWRP, mais
# on la coupe si un autre recovery l'a mise
WP=/sys/kernel/debug/mmc0/sw_wp_en
[ -z "$L8_TEST" ] && [ "$(cat $WP 2>/dev/null)" = 1 ] && echo 0 > $WP && ui_print "eMMC write protection turned off"

# --- sauvegardes (memoire interne)
BK=""
if [ -d $SDCARD ]; then
	BK=$SDCARD/LibreHU/backup
	mkdir -p $BK || BK=""
fi
[ -n "$BK" ] || ui_print "No internal storage: no backup of boot or recovery (a TWRP backup is advised)"

# --- system : morceaux bruts ecrits a leur place, puis empreinte de toute l'image relue sur la partition
SYS=$(part ANDROID)
SIZE=$(cat $TMPD/info/system.size)
CHUNK_MIB=$(cat $TMPD/info/system.chunk_mib)
PSZ=$(psize $SYS)
# awk : tailles au-dela de 2 Gio (arithmetique 32 bits du shell de TWRP)
[ -n "$PSZ" ] && awk -v s="$SIZE" -v p="$PSZ" 'BEGIN { exit !(s + 0 > 0 && s + 0 <= p + 0) }' \
	|| abort "system ($SIZE bytes) larger than the partition ($PSZ)"
[ -z "$L8_TEST" ] && { umount /system_root 2>/dev/null; umount /system 2>/dev/null; blockdev --setrw $SYS 2>/dev/null; }
N=0
for c in $(cat $TMPD/info/system.chunks); do
	ui_print "system: chunk $((N + 1)) / $(wc -w < $TMPD/info/system.chunks)"
	unzip -p "$ZIPFILE" $c | dd of=$SYS bs=1048576 seek=$((N * CHUNK_MIB)) conv=notrunc 2>/dev/null || abort "cannot write system ($c)"
	N=$((N + 1))
done
sync
ui_print "system: check (whole image, about one minute)"
[ "$(head -c $SIZE $SYS | sha256sum | cut -d' ' -f1)" = "$(cat $TMPD/info/system.sha256)" ] || abort "system read back different: flash the zip again (or restore the TWRP backup)"
ui_print "system written and checked ($SIZE bytes)"

# --- ecriture d'une image (boot, recovery) : empreinte du zip, sauvegarde, ecriture, relecture
write_img() { # <image> <partition> <nom>
	E=$(grep " $3\$" $TMPD/info/SHA256SUMS | cut -d' ' -f1)
	[ -n "$E" ] && [ "$(sha256sum $1 | cut -d' ' -f1)" = "$E" ] || abort "$3 damaged (checksum)"
	ISZ=$(stat -c %s $1)
	PS=$(psize $2)
	[ -n "$PS" ] && [ "$ISZ" -le "$PS" ] || abort "$3 ($ISZ bytes) larger than $2 ($PS)"
	B=""
	if [ -n "$BK" ]; then
		B=$BK/$(basename $2 | tr 'A-Z' 'a-z')-$(date +%Y%m%d-%H%M%S).img
		dd if=$2 of=$B bs=1048576 2>/dev/null && ui_print "$(basename $2) backed up: $B"
	fi
	[ -z "$L8_TEST" ] && blockdev --setrw $2 2>/dev/null
	dd if=$1 of=$2 bs=1048576 conv=notrunc 2>/dev/null || abort "cannot write $(basename $2)"
	sync
	[ "$(head -c $ISZ $2 | sha256sum | cut -d' ' -f1)" = "$E" ] || abort "$(basename $2) read back different: restore ${B:-the TWRP backup}"
}

# --- boot : menu de demarrage LibreHU (TWRP / Android / Fastboot, Android au bout de 3 s) sauf « plain » dans le nom
case "$(basename "$ZIPFILE")" in
	*plain*) IMG=boot.img ;;
	*) IMG=boot-bootmenu.img ;;
esac
write_img $TMPD/$IMG $(part BOOTIMG) $IMG
ui_print "boot: $IMG written and checked"

# --- TWRP : celle du zip seulement si plus recente (numero de build) que celle qui tourne
if [ -f $TMPD/recovery/twrp.img ]; then
	ZT=$(info twrp_version); ZN=$(info twrp_build)
	CURT=${L8_TWRP-$(getprop ro.librehu.twrp)}
	CN=$(echo "$CURT" | sed -n 's/^8227L-b\([0-9][0-9]*\)-.*/\1/p')
	if [ -f $SDCARD/LibreHU/keep-recovery ]; then
		ui_print "TWRP: kept (LibreHU/keep-recovery), zip has $ZT"
	elif [ -n "$CN" ] && [ "$CN" -ge "${ZN:-0}" ]; then
		ui_print "TWRP: ${CURT} is up to date (zip: $ZT)"
	else
		ui_print "TWRP: ${CURT:-unknown} -> $ZT"
		write_img $TMPD/recovery/twrp.img $(part RECOVERY) recovery/twrp.img
		ui_print "recovery: TWRP $ZT written and checked"
	fi
fi

# --- /data : jamais effacee ici
if [ -f /data/system/packages.xml ] && ! grep -q "org.lineageos" /data/system/packages.xml 2>/dev/null; then
	ui_print " "
	ui_print "WARNING: /data comes from another ROM (stock?)."
	ui_print "First install: Wipe > Format Data (type yes)"
	ui_print "BEFORE rebooting, or LineageOS does not boot."
fi

ui_print " "
ui_print "Done. To go back: restore the TWRP backup."
cleanup
exit 0
