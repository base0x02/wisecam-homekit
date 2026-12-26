#!/usr/bin/env python3
"""set_bootloader.py <image> <bootloader>: use the community installer's exact bootloader (first 320 KB)."""
import sys
img, boot = sys.argv[1:]
b = open(boot, 'rb').read()
if len(b) != 0x50000 or b[:4] != bytes.fromhex('06050403') or b'u-boot-lzo.img' not in b:
    sys.exit('not a T20 bootloader')
with open(img, 'r+b') as f:
    f.write(b)
print('bootloader set in', img)
