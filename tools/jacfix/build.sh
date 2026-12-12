#!/bin/sh
# Compile jacfix (ARM32 Cortex-A7, statique, sans libc) dans recovery/root/sbin/jacfix
set -e
cd "$(dirname "$0")"
clang --target=armv7a-linux-gnueabi -mcpu=cortex-a7 -marm -mfloat-abi=soft -Os -ffreestanding -fno-stack-protector \
      -nostdlib -static -fno-builtin -fuse-ld=lld -Wl,-e,_start -Wl,--gc-sections -s -o ../../recovery/root/sbin/jacfix jacfix.c
echo "OK : recovery/root/sbin/jacfix ($(wc -c < ../../recovery/root/sbin/jacfix) octets)"
