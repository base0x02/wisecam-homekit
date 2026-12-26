#!/usr/bin/env python3
"""extract_bootloaders.py <sd.img> <out dir>: save the bootloader of each camera image on the installer card."""
import hashlib, pathlib, sys
img = pathlib.Path(sys.argv[1]).read_bytes()
out = pathlib.Path(sys.argv[2])
want = {h: n for h, n in (l.split() for l in (out / "bootloader.sha256").read_text().splitlines())}
pos = 0
while want and (pos := img.find(bytes.fromhex("06050403"), pos)) >= 0:
    boot = img[pos:pos + 0x50000]
    name = want.pop(hashlib.sha256(boot).hexdigest(), None)
    if name:
        (out / name).write_bytes(boot)
        print("extracted", name)
    pos += 4
if want:
    sys.exit("not found: " + ", ".join(want.values()))
