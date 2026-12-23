#!/bin/bash
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Usage: check_vendor_policy.sh <system folder of the build>
#
# Stops the build when the SELinux policy of the system lacks a domain that the policy of the stock vendor partition
# (Android 8.1, policy 27.0, never rebuilt) uses without declaring it. init compiles the two together at each boot: one
# name missing and the unit restarts before Android starts (all the images up to 22/12/2026 included). The other names
# of the vendor policy are those of Android 8.1, kept by the 27.0 mapping of LineageOS.
# Then checks that init can start each boot service of the ROM (*librehu*.rc, mtz_bootok.rc): init refuses, even in
# permissive mode, a service whose program has no label with a domain transition, or whose "seclabel" is unknown.
set -euo pipefail
ROOT=${1:?usage: check_vendor_policy.sh <system folder>}
S=$ROOT/etc/selinux
bad=0
for t in hal_dvr hal_iap hal_metalogo; do
    grep -qxF "(type $t)" "$S/plat_sepolicy.cil" \
        || { echo "::error::plat_sepolicy.cil does not declare $t: the vendor policy needs it, the unit would not boot"; bad=1; }
    grep -qxF "(typeattributeset ${t}_27_0 ($t))" "$S/mapping/27.0.cil" \
        || { echo "::error::mapping/27.0.cil does not map ${t}_27_0: the vendor policy needs it, the unit would not boot"; bad=1; }
done
grep -qxF "(type aee_aedv_exec)" "$S/plat_sepolicy.cil" \
    || { echo "::error::plat_sepolicy.cil does not declare aee_aedv_exec, label of a file of the vendor partition"; bad=1; }
# Android 10 only lets the listed ioctl commands through on files (sepolicy/private/vendor_proc_ioctl.te)
for t in proc_ged proc_lk_env proc_m4u_device proc_mtk_mdp_cmdq; do
    grep -q "^(allowx domain $t (ioctl file " "$S/plat_sepolicy.cil" \
        || { echo "::error::plat_sepolicy.cil has no list of ioctl commands for $t: display and GPU commands would be denied"; bad=1; }
done

n=0
while read -r name prog dom; do
    n=$((n + 1))
    if [ "$dom" != - ]; then
        dom=${dom#u:r:}; dom=${dom%:s0}
        grep -qxF "(type $dom)" "$S/plat_sepolicy.cil" \
            || { echo "::error::service $name: unknown domain $dom in its seclabel"; bad=1; }
        continue
    fi
    label=$(awk -v p="$prog" '$1 == p { split($NF, c, ":"); print c[3] }' "$S/plat_file_contexts")
    [ -n "$label" ] || { echo "::error::service $name: no label for $prog in plat_file_contexts"; bad=1; continue; }
    grep -q "^(typetransition init $label process " "$S/plat_sepolicy.cil" \
        || { echo "::error::service $name: no domain transition from init for $label"; bad=1; }
done < <(find "$ROOT/etc/init" -name '*librehu*.rc' -o -name mtz_bootok.rc | sort | xargs awk '
    function out() { if (n != "") print n, p, d; n = "" }
    FNR == 1 { out() }
    $1 == "service" { out(); n = $2; p = $3; d = "-"; next }
    $1 == "on" { out() }
    $1 == "seclabel" { d = $2 }
    END { out() }')
[ "$n" -gt 0 ] || { echo "::error::no boot service of the ROM found in $ROOT/etc/init"; bad=1; }
# Each program of the ROM that has a label is in the image: PRODUCT_PACKAGES ignores a name that no module has
while read -r prog; do
    [ -f "$ROOT/${prog#/system/}" ] || { echo "::error::$prog is not in the image"; bad=1; }
done < <(awk '$NF ~ /:(mtz_bootok|librehu_boot)_exec:/ { print $1 }' "$S/plat_file_contexts")
[ "$bad" -eq 0 ] || exit 1
echo "stock vendor: the 3 domains its SELinux policy takes from the system are there"
echo "boot services of the ROM: init has a domain for each of the $n"
