#!/usr/bin/env python3
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
"""Start the LK fastboot of a Jancar JCAC10003 (Autochips AC8227L) through the stock preloader. Writes nothing.

The stock LK ignores "adb reboot bootloader": Jancar replaced the MediaTek RTC check with a message ("close Check
RTC to know if system want to reboot to Fastboot"). But the stock preloader still runs the MediaTek tool handshake
on its USB serial port (MediaTek PreLoader USB VCOM, USB ID 0e8d:2000) for a short time at each boot: it sends
"READY", and when it then receives "FASTBOOT" it answers "TOOBTSAF" and hands boot mode 99 (FASTBOOT) to the LK,
which accepts it from the preloader and starts fastboot (checked in preloader_JCAC10003 20210324 and the
V1.1.21R7 LK).

  python3 mtk_fastboot.py [--port PORT] [--mode FASTBOOT] [--timeout SECONDS]

Start it, then reboot the unit (adb reboot, or ignition off / on) with its USB device port wired to the PC (the
port SP Flash Tool uses). The preloader port is found by its USB ID; --port forces one (COM5, /dev/ttyACM0).
Then: fastboot devices (the screen may stay black: the Jancar LK leaves the backlight to the ARM2).
This LK registers no `boot` command, so `fastboot boot <image>` does nothing and the unit boots normally;
`fastboot flash` is gated per partition and refused while `unlocked: no` (see docs/RECOVERY.md).
Needs pyserial (pip install pyserial); on Windows, the MediaTek USB VCOM driver of SP Flash Tool; on Linux, access
to /dev/ttyACM* (dialout group or root) and ModemManager stopped (it probes new serial ports).
"""
import argparse
import sys
import time

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    sys.exit("pyserial is missing: pip install pyserial")

MTK_VID = 0x0E8D
PRELOADER_PID = 0x2000
MODES = ("FASTBOOT", "METAMETA", "FACTFACT", "FACTORYM", "ADVEMETA")


def find_port():
    for p in list_ports.comports():
        if p.vid == MTK_VID and p.pid == PRELOADER_PID:
            return p.device
    return None


def try_port(port, cmd, reply, seconds):
    """Sends cmd until the preloader answers reply. Returns (answered, bytes received)."""
    try:
        s = serial.Serial(port, 115200, timeout=0.05, write_timeout=0.5)
    except (OSError, serial.SerialException):
        return False, b""
    got = b""
    try:
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            s.write(cmd)
            got += s.read(64)
            if reply in got:
                return True, got
    except (OSError, serial.SerialException):
        pass  # the port went away: the preloader handshake window closed
    finally:
        try:
            s.close()
        except (OSError, serial.SerialException):
            pass
    return False, got


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--port", help="serial port of the preloader (default: found by USB ID 0e8d:2000)")
    ap.add_argument("--mode", default="FASTBOOT", choices=MODES, help="boot mode keyword (default FASTBOOT)")
    ap.add_argument("--timeout", type=float, default=180, help="seconds to wait for the preloader (default 180)")
    args = ap.parse_args()

    cmd = args.mode.encode("ascii")
    reply = cmd[::-1]
    print("Waiting for the MediaTek preloader port (USB 0e8d:2000): reboot the unit now.")
    deadline = time.monotonic() + args.timeout
    seen = None
    while time.monotonic() < deadline:
        port = args.port or find_port()
        if port is None:
            time.sleep(0.01)
            continue
        if port != seen:
            print("Preloader port: " + port)
            seen = port
        ok, got = try_port(port, cmd, reply, 3.0)
        if ok:
            print("Preloader answered %s: boot mode %s handed to the LK." % (reply.decode(), args.mode))
            if args.mode == "FASTBOOT":
                print("Wait a few seconds, then: fastboot devices (the screen may stay black).")
            return 0
        if got:
            print("No %s yet (received %r)." % (reply.decode(), got[-24:]))
        time.sleep(0.01)
    print("Timed out: no preloader port, or no answer. Check the cable / port, the driver, ModemManager.",
          file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
