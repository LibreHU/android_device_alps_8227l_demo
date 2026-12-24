#!/bin/bash
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# GitHub release of a LineageOS build of the JCAC10003 (AC8227L) tree (signed TWRP zip, boot images, system image,
# checksums) and feed of the LineageOS Updater app (updater.json of the release "lineage-<version>-8227l-ota", replaced
# at every published build; packages/apps/Updater, Utils.parseJsonUpdate: datetime = ro.build.date.utc, romtype,
# version). Same method as the UJC201 tree (android_device_alps_ac8257_demo, tools/ci/publish_release.sh).
#
#   tools/ci/publish_release.sh <version 15.1|16.0|17.1> <folder of the images> <commit of the build>
#
# Every GitHub call is tried 3 times, 90 s apart; a release created by an earlier attempt (same tag) only gets its
# files uploaded again (--clobber).
set -euo pipefail
VERSION=$1 DIR=$2 SHA=$3
R=$GITHUB_REPOSITORY
cd "$DIR"

retry() {
	local i
	for i in 1 2 3; do
		"$@" && return 0
		echo "attempt $i of 3 failed: $*" >&2
		[ $i = 3 ] || sleep 90
	done
	return 1
}

Z=$(ls LibreHU-LineageOS-"$VERSION"-8227l_demo-*.zip)
DT=$(sed -n 's/^ro.build.date.utc=//p' build.prop)
TYPE=$(sed -n 's/^ro.lineage.releasetype=//p' build.prop)
VER=$(sed -n 's/^ro.lineage.build.version=//p' build.prop)
# Only builds of this version in this feed (the Updater installs only the same ro.lineage.build.version)
[ "$VER" = "$VERSION" ] || { echo "::error::ro.lineage.build.version=$VER, not $VERSION: not published"; exit 1; }
# One tag per build: the build date (ro.build.date.utc), not the time of publishing
TAG=lineage-$VERSION-8227l-$(date -u -d "@$DT" +%Y%m%d-%H%M)-${SHA::7}
FILES=("$Z" boot-bootmenu.img boot-bootmenu-stockkernel.img system.img.zst build.prop SHA256SUMS)
sha256sum -c --quiet SHA256SUMS || { echo "::error::images damaged (SHA256SUMS)"; exit 1; }

KEYS=$(cat keys.txt 2>/dev/null || echo test)
if [ "$KEYS" = release ]; then
	SIGNED="Signee avec les release-keys de LibreHU (memes cles que les ROM de l'UJC201), zip compris"
else
	SIGNED="Signee avec les test-keys publiques d'AOSP (pas de secret LIBREHU_ROM_KEYS_B64) : pas de mise a jour possible vers une build release-keys par l'appli Mises a jour"
fi
TWRP=$(cat twrp.txt 2>/dev/null || echo aucune)
KERNEL=$(cat kernel.txt 2>/dev/null || echo inconnu)

TITLE="LineageOS $VERSION JCAC10003 (AC8227L), $(date -u -d "@$DT" +%d/%m/%Y) (${SHA::7})"
NOTES="LineageOS $VERSION EXPERIMENTALE pour la Jancar JCAC10003 (Autochips AC8227L), arbre ${SHA::7} (branche lineage-$VERSION). Noyau LibreHU AC8227L (branche main, $KERNEL), partition vendor de l'unite.

PAS ENCORE ESSAYEE SUR UN AUTORADIO : construite et controlee hors de l'unite seulement (bibliotheques, politique SELinux et montages du vendor stock). Garder une sauvegarde complete et un moyen de retour. Les images de cette branche publiees avant le 23/12/2026 ne demarrent pas : ne pas les installer.

KernelSU : le noyau et l'appli KernelSU Next 32 bits (installee au premier demarrage) donnent le root appli par appli. Comme sur l'UJC201, les applis LibreHU et ViPER4Android l'ont d'office ; toute autre appli se l'autorise dans KernelSU Next. Un refus fait dans KernelSU Next est garde.

Installation : sauvegarde TWRP (system, boot, data) puis, dans TWRP, Installer le zip $Z. Il ecrit system (ANDROID), boot (BOOTIMG, noyau LibreHU et menu de demarrage LibreHU : TWRP / Android / Fastboot, Android au bout de 3 s) et la TWRP du zip ($TWRP) dans RECOVERY seulement si elle est plus recente que celle installee (sauf LibreHU/keep-recovery dans la memoire interne). Sauvegardes de boot et recovery dans LibreHU/backup. Premiere installation : Wipe > Format Data. Mises a jour ensuite : appli Mises a jour de LineageOS (flux lineage-$VERSION-8227l-ota).

$SIGNED. Images a part : boot-bootmenu.img (BOOTIMG), system.img.zst (ANDROID, zstd -d). Si le noyau LibreHU ne demarre pas : boot-bootmenu-stockkernel.img (meme boot avec le noyau stock V1.1.21R7) sur BOOTIMG depuis TWRP ; apres plusieurs demarrages rates, le LK lance seul la recovery (compteur MetaZone 0x101A2, remis a zero par mtz_bootok quand Android demarre). Jamais Format All ni Firmware Upgrade dans SP Flash Tool."
OTA_TITLE="LineageOS $VERSION JCAC10003 (AC8227L) : flux de mises a jour"

# Commit the new tag points to: GitHub refuses the workflow token a new tag on a commit whose .github/workflows differ
# from the tip of its branch (HTTP 403 "Resource not accessible by integration", seen on the UJC201 tree). The release
# is then tagged on the tip when only files that are not in the ROM changed since the build commit.
BRANCH=lineage-$VERSION
TARGET=$SHA
CHANGED=$(gh api "repos/$R/compare/$SHA...$BRANCH" --jq 'if .status == "identical" then "" elif .status == "ahead" then ([.files[].filename] | join("\n")) else "DIVERGED" end' || echo FAILED)
if [ -n "$CHANGED" ] && grep -q '^\.github/workflows/' <<<"$CHANGED" && ! gh release view "$TAG" --repo "$R" >/dev/null 2>&1; then
	if ! grep -v -q -E '^(\.github/|tools/ci/|docs/)|\.md$' <<<"$CHANGED"; then
		TARGET=$(gh api "repos/$R/commits/$BRANCH" --jq .sha)
		NOTES="$NOTES

Tag sur ${TARGET::7}, pointe de $BRANCH : memes sources que ${SHA::7} (seuls des fichiers hors ROM ont change)."
	else
		echo "::error::workflows of $BRANCH changed since ${SHA::7} together with other files: the workflow token cannot tag ${SHA::7}. Build again from the tip of $BRANCH."
		exit 1
	fi
fi

publish() {
	if gh release view "$TAG" --repo "$R" >/dev/null 2>&1; then
		gh release upload "$TAG" "${FILES[@]}" --clobber --repo "$R"
	else
		gh release create "$TAG" "${FILES[@]}" --repo "$R" --target "$TARGET" --prerelease --title "$TITLE" --notes "$NOTES"
	fi
}
retry publish

printf '{"response":[{"datetime":%s,"filename":"%s","id":"%s","romtype":"%s","size":%s,"url":"%s","version":"%s"}]}\n' \
	"$DT" "$Z" "$(sha256sum "$Z" | cut -d' ' -f1)" "${TYPE:-UNOFFICIAL}" "$(stat -c %s "$Z")" \
	"https://github.com/$R/releases/download/$TAG/$Z" "$VER" > updater.json
cat updater.json
feed() {
	gh release view "lineage-$VERSION-8227l-ota" --repo "$R" >/dev/null 2>&1 || \
		gh release create "lineage-$VERSION-8227l-ota" --repo "$R" --target "$TARGET" --prerelease --title "$OTA_TITLE" \
			--notes "updater.json lu par l'appli Mises a jour de LineageOS (overlay de packages/apps/Updater) ; remplace a chaque build publiee."
	gh release upload "lineage-$VERSION-8227l-ota" updater.json --clobber --repo "$R"
}
retry feed
echo "published: https://github.com/$R/releases/tag/$TAG"
