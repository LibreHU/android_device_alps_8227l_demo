/*
 * Copyright (C) 2026 LibreHU
 * SPDX-License-Identifier: AGPL-3.0-or-later
 *
 * Build settings of the Bluetooth stack (system/bt) for a head unit, read through
 * BOARD_BLUETOOTH_BDROID_BUILDCFG_INCLUDE_DIR (BoardConfig.mk; system/bt/build/fluoride.go: -DHAS_BDROID_BUILDCFG).
 * Same values as the AC8257 ROM; what is not set here keeps the value of system/bt/internal_include/bt_target.h.
 */

#ifndef _BDROID_BUILDCFG_H
#define _BDROID_BUILDCFG_H

/*
 * Class of Device shown to the phones, {SERVICE_CLASS, MAJOR_CLASS, MINOR_CLASS}: a car, not a smartphone
 * ({0x5A, 0x02, 0x0C}, default value of bt_target.h).
 *   SERVICE_CLASS 0x24: bit 21 Audio + bit 18 Rendering
 *   MAJOR_CLASS   0x04: Audio/Video
 *   MINOR_CLASS   0x20: Car audio
 */
#define BTA_DM_COD \
  { 0x24, 0x04, 0x20 }

/*
 * A2DP sink: the music of the phone played by the head unit. FALSE by default: the stack then does not publish the
 * "Audio Sink" SDP record and the phone does not see the head unit as a speaker.
 */
#define BTA_AV_SINK_INCLUDED TRUE

#endif
