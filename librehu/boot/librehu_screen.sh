#!/system/bin/sh
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Units installed before the defaults of overlay/frameworks/base/packages/SettingsProvider: Android copies them into its
# settings at the first boot only, an updated ROM keeps the 60 seconds of Android. Panel and touch controller are then
# switched off after one minute, and this unit has no power key to wake it up.
# Once only (persist.librehu.screen_defaults): what the user chooses later in the settings of Android is kept. Values
# other than the defaults of Android are left alone. A lock screen with a PIN, pattern or password is kept:
# "locksettings" refuses the change without it.

TAG=LibreHU-Screen
[ "$(getprop persist.librehu.screen_defaults)" = 1 ] && exit 0

timeout=$(settings get system screen_off_timeout 2>/dev/null)
case "$timeout" in
    60000) settings put system screen_off_timeout 2147483647 ;;
    ''|*[!0-9]*)
        log -p w -t "$TAG" "settings not readable (screen_off_timeout: ${timeout:-empty}), next try at the next boot"
        exit 0 ;;
esac
stay=$(settings get global stay_on_while_plugged_in 2>/dev/null)
# 1 = mains, 2 = USB, 4 = wireless
[ "$stay" = 0 ] && settings put global stay_on_while_plugged_in 7
lock=$(locksettings set-disabled true 2>&1 | head -n 1)

setprop persist.librehu.screen_defaults 1
log -p i -t "$TAG" "screen_off_timeout: $timeout -> $(settings get system screen_off_timeout), stay_on_while_plugged_in: $stay -> $(settings get global stay_on_while_plugged_in), lock screen: $lock"
