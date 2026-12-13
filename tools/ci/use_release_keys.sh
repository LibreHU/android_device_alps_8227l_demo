#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Release-keys of LibreHU for the ROM build of the JCAC10003 (AC8227L), the same keys as the UJC201 (AC8257) ROMs
# (decision of the owner, 13/12/2026). Run from the root of the sources after repo sync, with LIBREHU_ROM_KEYS_B64 =
# base64 of a tar.gz of <name>.pk8 / <name>.x509.pem (keys/rom of the private LibreHU vault,
# `tar -C keys/rom -czf - --sort=name . | base64 -w0`; repository secret of the same name).
#
# The keys go to vendor/lineage-priv/keys, with keys.mk: PRODUCT_DEFAULT_DEV_CERTIFICATE := .../releasekey.
# vendor/lineage/config/common.mk of LineageOS 15.1, 16.0 and 17.1 reads it (`-include vendor/lineage-priv/keys/keys.mk`).
# Every app then signs with the key of the same name in that folder (platform, shared, media, networkstack...,
# releasekey when it names none: build/make/core/config.mk, DEFAULT_SYSTEM_DEV_CERTIFICATE); the LibreHU apps stay
# PRESIGNED (key of the LibreHU apps). otacerts.zip (keys the Updater app checks a downloaded zip against) is made by
# the build from releasekey alone: no ROM of this unit was ever signed otherwise, so no transition with the AOSP
# testkey as on the UJC201 (its tools/ci/use_release_keys.sh); the update zip is signed with releasekey.
#
# Nothing private is printed: subjects and SHA-256 fingerprints of the certificates only.
set -euo pipefail

D=vendor/lineage-priv/keys
AOSP=build/make/target/product/security
[ -n "${LIBREHU_ROM_KEYS_B64:-}" ] || { echo "use_release_keys: LIBREHU_ROM_KEYS_B64 is empty" >&2; exit 1; }
[ -f build/make/core/Makefile ] && [ -f "$AOSP/testkey.x509.pem" ] || { echo "use_release_keys: run from the root of the sources" >&2; exit 2; }

umask 077
rm -rf "$D"
mkdir -p "$D"
# A secret pasted with a new line or a CRLF (PowerShell pipe) still works: blanks and line breaks removed first.
tr -d ' \r\n' <<<"$LIBREHU_ROM_KEYS_B64" | base64 -d | tar -xzf - -C "$D" --no-same-owner
fp() { openssl x509 -in "$1" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d : | tr 'A-F' 'a-f'; }
# Every name the LineageOS signing wiki lists (development/tools/make_key) and testkey (= releasekey): a module that
# names one of them signs with it; a missing one would stop the build.
for k in releasekey testkey platform shared media networkstack nfc bluetooth sdk_sandbox verity cyngn-app testcert; do
	[ -s "$D/$k.pk8" ] && [ -s "$D/$k.x509.pem" ] || { echo "use_release_keys: $k.pk8 / $k.x509.pem missing" >&2; exit 1; }
	[ "$(openssl pkey -inform DER -in "$D/$k.pk8" -pubout | sha256sum)" = "$(openssl x509 -in "$D/$k.x509.pem" -pubkey -noout | sha256sum)" ] \
		|| { echo "use_release_keys: $k.pk8 does not match $k.x509.pem" >&2; exit 1; }
	# a key of AOSP in the secret would make a test-keys build that says release-keys
	if [ -f "$AOSP/$k.x509.pem" ] && [ "$(fp "$D/$k.x509.pem")" = "$(fp "$AOSP/$k.x509.pem")" ]; then
		echo "use_release_keys: $k is the public AOSP key" >&2
		exit 1
	fi
	echo "$k: $(openssl x509 -in "$D/$k.x509.pem" -noout -subject | sed 's/^subject=//') sha256 $(fp "$D/$k.x509.pem")"
done
[ "$(fp "$D/testkey.x509.pem")" = "$(fp "$D/releasekey.x509.pem")" ] || { echo "use_release_keys: testkey must be releasekey" >&2; exit 1; }

cat > "$D/keys.mk" <<'EOF'
# Written by device/alps/8227l_demo/tools/ci/use_release_keys.sh (CI of LibreHU), read by
# vendor/lineage/config/common.mk.
PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/lineage-priv/keys/releasekey
EOF
grep -q 'lineage-priv/keys/keys.mk' vendor/lineage/config/common.mk \
	|| { echo "use_release_keys: vendor/lineage/config/common.mk does not read keys.mk" >&2; exit 3; }
echo "release-keys of LibreHU in $D"
