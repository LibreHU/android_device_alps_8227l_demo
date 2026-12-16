#!/bin/sh
# Compile touchrot (ARM32 Cortex-A7, statique, sans libc) dans recovery/root/sbin/touchrot
set -e
cd "$(dirname "$0")"
clang --target=armv7a-linux-gnueabi -mcpu=cortex-a7 -marm -mfloat-abi=soft -Os -Wall -Wextra -ffreestanding \
      -fno-stack-protector -nostdlib -static -fno-builtin -fuse-ld=lld -Wl,-e,_start -Wl,--gc-sections -s \
      -o ../../recovery/root/sbin/touchrot touchrot.c
echo "OK : recovery/root/sbin/touchrot ($(wc -c < ../../recovery/root/sbin/touchrot) octets)"
