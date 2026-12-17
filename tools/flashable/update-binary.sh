#!/sbin/sh
# LibreHU - LineageOS pour la Jancar JCAC10003 (AC8227L) : installateur TWRP fait par tools/make_flashable_zip.py.
# Ecrit system (ANDROID : image brute en morceaux de 1 Gio, empreinte relue sur toute l'image), boot (BOOTIMG : noyau
# LibreHU et menu de demarrage LibreHU, toujours), et la TWRP du zip dans RECOVERY
# seulement si elle est plus recente que celle qui tourne (getprop ro.librehu.twrp ; sauf LibreHU/keep-recovery dans
# la memoire interne). Sauvegarde boot et recovery avant de les ecrire. Dans vendor : pilote ViPER4Android RE (zips
# 16.0 et plus, sauf LibreHU/no-viper), puis retrait des applis du fabricant et du RRO MediaTek de vendor et jancar,
# apres sauvegarde relue dans la memoire interne (sauf LibreHU/keep-vendor-apps). N'efface pas /data. Mises a jour par
# l'appli Mises a jour de LineageOS : meme version de LineageOS seulement.
# Essai sur PC : L8_TEST=1 L8_BYNAME=<dossier de fichiers> L8_SDCARD=<dossier> L8_TMP=<dossier> L8_TWRP=<version>
# L8_VENMNT=<dossier vendor> L8_JANMNT=<dossier jancar>.
OUTFD=$2
ZIPFILE=$3
ui_print() { if [ -n "$OUTFD" ] && [ -e /proc/self/fd/$OUTFD ] && [ -z "$L8_TEST" ]; then echo "ui_print $1" > /proc/self/fd/$OUTFD; echo "ui_print" > /proc/self/fd/$OUTFD; else echo "$1"; fi; }
abort() { ui_print "ERROR: $1"; cleanup; exit 1; }

BYNAME=${L8_BYNAME:-/dev/block/platform/soc/11230000.mmc/by-name}
SDCARD=${L8_SDCARD:-/data/media/0}
TMPD=${L8_TMP:-/tmp}/librehu_lineage
OTAZIP=${L8_TMP:-/tmp}/librehu_lineage_ota.zip

MOUNTED_VEN=0
MOUNTED_JAN=0
unmount_vendor() {
	[ $MOUNTED_JAN = 1 ] && { sync; umount $JANMNT 2>/dev/null && rmdir $JANMNT 2>/dev/null; MOUNTED_JAN=0; }
	[ $MOUNTED_VEN = 1 ] && { sync; umount $VENMNT 2>/dev/null; MOUNTED_VEN=0; }
	return 0
}
cleanup() {
	rm -f $OTAZIP
	unmount_vendor
	[ -n "$L8_TEST" ] && return
	sync
	rm -rf $TMPD
}

# TWRP b16 ships a standalone dd with conv disabled and a working Toybox applet.
# Probe without touching the target. Never drop notrunc on chunked writes.
DD=dd
if toybox dd if=/dev/null of=/dev/null count=0 conv=notrunc 2>/dev/null; then
	DD="toybox dd"
elif ! dd if=/dev/null of=/dev/null count=0 conv=notrunc 2>/dev/null; then
	abort "dd with conv=notrunc required"
fi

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
			$DD if="$DEV" of="$2" bs="$BSIZE" skip="$START" seek="$POS" count=$((END - START)) conv=notrunc 2>/dev/null || return 1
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

# TWRP b16 unzip accepts literal names only. A glob may return success with no files.
rm -rf "$TMPD" || abort "cannot clear temporary directory"
mkdir -p "$TMPD/info" "$TMPD/recovery" || abort "cannot create temporary directory"
extract() {
	unzip -o -q -d "$TMPD" "$ZIPFILE" "$@" || return 1
	for entry in "$@"; do
		[ -s "$TMPD/$entry" ] || return 1
	done
}
extract info/system.size info/system.chunk_mib info/system.chunks info/system.sha256 info/SHA256SUMS boot-bootmenu.img \
	|| abort "missing or unreadable system metadata or boot image"
if grep -q '  recovery/twrp.img$' "$TMPD/info/SHA256SUMS"; then
	extract recovery/twrp.img info/twrp_version info/twrp_build || abort "missing TWRP files"
fi

# Check before writing anything. TWRP's awk fails on 'exit !(...)'.
SYS=$(part ANDROID)
SIZE=$(cat "$TMPD/info/system.size")
CHUNK_MIB=$(cat "$TMPD/info/system.chunk_mib")
PSZ=$(psize "$SYS")
positive_decimal() {
	case "$1" in ''|0*|*[!0-9]*) return 1;; esac
}
positive_decimal "$SIZE" || abort "invalid info/system.size"
positive_decimal "$CHUNK_MIB" || abort "invalid info/system.chunk_mib"
positive_decimal "$PSZ" || abort "cannot determine ANDROID partition size"
if awk -v s="$SIZE" -v p="$PSZ" 'BEGIN { if (s + 0 > p + 0) exit 1; exit 0 }'; then
	ui_print "system: $SIZE bytes, partition: $PSZ bytes"
else
	[ "$?" = 1 ] || abort "cannot compare system and partition sizes"
	abort "system ($SIZE bytes) larger than the partition ($PSZ)"
fi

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
[ -z "$L8_TEST" ] && { umount /system_root 2>/dev/null; umount /system 2>/dev/null; blockdev --setrw $SYS 2>/dev/null; }
N=0
for c in $(cat $TMPD/info/system.chunks); do
	ui_print "system: chunk $((N + 1)) / $(wc -w < $TMPD/info/system.chunks)"
	unzip -p "$ZIPFILE" $c | $DD of=$SYS bs=1048576 seek=$((N * CHUNK_MIB)) conv=notrunc 2>/dev/null || abort "cannot write system ($c)"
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
	$DD if=$1 of=$2 bs=1048576 conv=notrunc 2>/dev/null || abort "cannot write $(basename $2)"
	sync
	[ "$(head -c $ISZ $2 | sha256sum | cut -d' ' -f1)" = "$E" ] || abort "$(basename $2) read back different: restore ${B:-the TWRP backup}"
}

# --- boot : noyau LibreHU et menu de demarrage LibreHU (TWRP / Android / Fastboot, Android au bout de 3 s), toujours
# (decision du proprietaire, 13/12/2026)
IMG=boot-bootmenu.img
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

# --- vendor (VENDOR) monte en ecriture une seule fois pour les deux etapes suivantes (pilote ViPER, nettoyage). Un echec
# ici n'arrete pas l'installation : system et boot sont deja ecrits.
VENMNT=${L8_VENMNT:-/vendor}
JANMNT=${L8_JANMNT:-/tmp/librehu_jancar}
vendor_mount() {
	[ -n "$L8_TEST" ] && return 0
	umount $VENMNT 2>/dev/null
	mkdir -p $VENMNT
	blockdev --setrw $(part VENDOR) 2>/dev/null
	mount -t ext4 -o rw $(part VENDOR) $VENMNT && MOUNTED_VEN=1
}

# --- pilote ViPER4Android RE (ViPERFX_RE de l'appli ViPER4Android LibreHU de la ROM, meme version ; zips 16.0 et plus
# seulement, l'appli demande Android 9) : libv4a_re.so dans /vendor/lib/soundfx (le HAL d'effets du vendor 8.1 ne charge
# que des bibliotheques du vendor). L'effet « v4a_standard_re » est declare par /system/etc/audio_effects.conf de la ROM
# (configs/audio_effects.conf), lu par la libeffects du vendor 8.1 (pas de /vendor/etc/audio_effects.xml ni .conf sur la
# JCAC10003). Rien n'est fait si la memoire interne contient LibreHU/no-viper.
viper_install() {
	while read -r S F; do
		[ -n "$F" ] || continue
		[ "$(sha256sum $TMPD/viper/$F | cut -d' ' -f1)" = "$S" ] || { ui_print "ViPER: wrong checksum for $F"; return 1; }
	done < $TMPD/viper/SHA256SUMS
	VV=$(cat $TMPD/viper/version)
	d=$VENMNT/lib/soundfx
	[ -d $d ] || { ui_print "ViPER: $d not found"; return 1; }
	so=$TMPD/viper/libv4a_re_armeabi-v7a.so
	if cmp -s $so $d/libv4a_re.so; then
		ui_print "ViPER: driver already $VV"
		return 0
	fi
	if [ -f $d/libv4a_re.so ]; then ST="updated"; else ST="installed"; fi
	cp $so $d/libv4a_re.so.librehu.new || { rm -f $d/libv4a_re.so.librehu.new; ui_print "ViPER: cannot copy into $d (vendor full?)"; return 1; }
	chmod 0644 $d/libv4a_re.so.librehu.new; chown 0:0 $d/libv4a_re.so.librehu.new 2>/dev/null
	[ -z "$L8_TEST" ] && chcon u:object_r:vendor_file:s0 $d/libv4a_re.so.librehu.new
	mv -f $d/libv4a_re.so.librehu.new $d/libv4a_re.so || { ui_print "ViPER: cannot replace $d/libv4a_re.so"; return 1; }
	ui_print "ViPER: $d/libv4a_re.so $ST ($VV)"
	return 0
}

# --- applis d'origine et restes du fabricant (confiance zero, comme la ROM AC8257) : toutes les applis de /vendor/app
# (sur la V1.1.21R7 : TXZ assistant vocal, EasyConnection / CarbitLink, SpeedPlay, CarPlay Autochips, timacarnet, outils
# d'usine Jancar, MTKLogger), le RRO MediaTek de framework-res (/vendor/overlay : il passe par-dessus les reglages de
# la ROM ; ce qu'il fallait en garder est dans l'overlay de la ROM) et les applis de /jancar/oem/app. Tout est d'abord
# copie dans la memoire interne (LibreHU/backup/vendor-cleanup-<date> : fichiers, droits, proprietaire, contexte SELinux,
# SHA-256, README.md en anglais, restore.sh), chaque copie relue, puis seulement retire. Pas de memoire interne, pas
# assez de place ou une copie differente : rien n'est retire. Rien n'est fait si la memoire interne contient
# LibreHU/keep-vendor-apps. Le reste de vendor (HAL, bibliotheques, firmwares, init) et /jancar/config ne sont pas touches.
TAB=$(printf '\t')
# Chemins a retirer, relatifs a la racine de la partition, un par ligne : « vendor <chemin> » ou « jancar <chemin> »
clean_targets() {
	for d in $VENMNT/app/*; do [ -e "$d" ] && echo "vendor app/${d##*/}"; done
	[ -e $VENMNT/overlay/framework-res__auto_generated_rro.apk ] && echo "vendor overlay/framework-res__auto_generated_rro.apk"
	if [ $MOUNTED_JAN = 1 ] || [ -n "$L8_TEST" ]; then
		for d in $JANMNT/oem/app/*; do [ -e "$d" ] && echo "jancar oem/app/${d##*/}"; done
	fi
}
root_of() { [ $1 = vendor ] && echo $VENMNT || echo $JANMNT; }
# Une ligne de files.txt par entree (dossiers avant leur contenu) : partie, type, droits, uid, gid, contexte, sha256 ou
# cible du lien, chemin
clean_list() {
	R=$(root_of $1)
	find "$R/$2" | while read -r F; do
		REL=${F#$R/}
		CTX=$(ls -dZ "$F" 2>/dev/null | awk '{print $1}')
		case "$CTX" in u:*) ;; *) CTX=-;; esac
		if [ -L "$F" ]; then T=l; X=$(readlink "$F")
		elif [ -d "$F" ]; then T=d; X=-
		else T=f; X=$(sha256sum "$F" | cut -d' ' -f1)
		fi
		echo "$1$TAB$T$TAB$(stat -c "%a$TAB%u$TAB%g" "$F")$TAB$CTX$TAB$X$TAB$REL"
	done
}
vendor_cleanup() {
	if [ -z "$L8_TEST" ]; then
		mkdir -p $JANMNT
		blockdev --setrw $(part jancar) 2>/dev/null
		if mount -t ext4 -o rw $(part jancar) $JANMNT; then MOUNTED_JAN=1; else ui_print "cleanup: jancar partition not mounted, /jancar/oem/app left alone"; fi
	fi
	LIST=$TMPD/clean_targets
	clean_targets > $LIST
	if [ ! -s $LIST ]; then
		ui_print "cleanup: no maker app or MediaTek overlay left: nothing to do"
		return 0
	fi
	[ -n "$BK" ] || { ui_print "cleanup: no internal storage for the backup, nothing removed"; return 1; }
	NEED=0
	while read -r P REL; do
		K=$(du -sk "$(root_of $P)/$REL" 2>/dev/null | awk '{print $1}')
		NEED=$((NEED + ${K:-0}))
	done < $LIST
	FREE=$(df -k $SDCARD 2>/dev/null | tail -1 | awk '{print $4}')
	[ "${FREE:-0}" -gt $((NEED + 65536)) ] 2>/dev/null || { ui_print "cleanup: $((NEED / 1024)) MiB needed for the backup, $((${FREE:-0} / 1024)) MiB free: nothing removed"; return 1; }
	CB=$BK/vendor-cleanup-$(date +%Y%m%d-%H%M%S)
	mkdir -p $CB || { ui_print "cleanup: cannot create $CB, nothing removed"; return 1; }
	ui_print "cleanup: backing up $((NEED / 1024)) MiB to $CB"
	: > $CB/files.txt
	while read -r P REL; do
		R=$(root_of $P)
		clean_list $P "$REL" >> $CB/files.txt
		mkdir -p "$CB/$P/$(dirname "$REL")"
		cp -a "$R/$REL" "$CB/$P/$(dirname "$REL")/" || { ui_print "cleanup: cannot back up $P/$REL, nothing removed"; return 1; }
	done < $LIST
	# chaque fichier relu dans la sauvegarde avant de retirer quoi que ce soit
	BAD=0
	while IFS="$TAB" read -r P T MODE U G CTX SUM REL; do
		[ $T = f ] || continue
		[ "$(sha256sum "$CB/$P/$REL" 2>/dev/null | cut -d' ' -f1)" = "$SUM" ] || { BAD=$((BAD + 1)); ui_print "cleanup: backup of $P/$REL differs"; }
	done < $CB/files.txt
	[ $BAD = 0 ] || { ui_print "cleanup: $BAD file(s) not backed up correctly, nothing removed"; return 1; }
	extract vendor-cleanup/README.md vendor-cleanup/restore.sh && cp $TMPD/vendor-cleanup/README.md $TMPD/vendor-cleanup/restore.sh $CB/ \
		|| ui_print "cleanup: README.md / restore.sh not found in the zip (see files.txt)"
	cp $LIST $CB/removed.txt
	N=0
	while read -r P REL; do
		rm -rf "$(root_of $P)/$REL" && N=$((N + 1))
	done < $LIST
	sync
	ui_print "cleanup: $N item(s) removed: maker apps, MediaTek overlay (list: $CB/removed.txt)"
	ui_print "cleanup: why, and how to put them back: $CB/README.md"
	return 0
}

VIPER=0
if [ -n "$(unzip -p "$ZIPFILE" viper/version 2>/dev/null)" ]; then
	extract viper/version viper/SHA256SUMS viper/libv4a_re_armeabi-v7a.so viper/LICENSE viper/SOURCE \
		&& VIPER=1 || ui_print "ViPER: incomplete files, driver skipped"
fi
if ! vendor_mount; then
	ui_print "vendor: cannot mount read-write: ViPER driver and cleanup skipped"
else
	if [ $VIPER = 1 ]; then
		if [ -f $SDCARD/LibreHU/no-viper ]; then
			ui_print "ViPER: LibreHU/no-viper in internal storage, driver left alone"
		elif ! viper_install; then
			ui_print "ViPER: driver not installed, the rest of the ROM is: flash the zip again"
		fi
	fi
	if [ -f $SDCARD/LibreHU/keep-vendor-apps ]; then
		ui_print "cleanup: LibreHU/keep-vendor-apps in internal storage, maker apps left alone"
	elif ! vendor_cleanup; then
		ui_print "cleanup: the maker apps stay; the rest of the ROM is installed"
	fi
fi
unmount_vendor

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
