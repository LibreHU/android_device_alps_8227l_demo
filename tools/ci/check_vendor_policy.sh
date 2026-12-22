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
set -euo pipefail
S=${1:?usage: check_vendor_policy.sh <system folder>}/etc/selinux
bad=0
for t in hal_dvr hal_iap hal_metalogo; do
    grep -qxF "(type $t)" "$S/plat_sepolicy.cil" \
        || { echo "::error::plat_sepolicy.cil does not declare $t: the vendor policy needs it, the unit would not boot"; bad=1; }
    grep -qxF "(typeattributeset ${t}_27_0 ($t))" "$S/mapping/27.0.cil" \
        || { echo "::error::mapping/27.0.cil does not map ${t}_27_0: the vendor policy needs it, the unit would not boot"; bad=1; }
done
[ "$bad" -eq 0 ] || exit 1
echo "stock vendor: the 3 domains its SELinux policy takes from the system are there"
