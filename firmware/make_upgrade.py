#!/usr/bin/env python3
"""Make the file for the Upgrade page.

Usage: python3 -I make_upgrade.py <dist dir> <version> <build> <out>

One file for both sensors: a 4096-byte description, then the kernel and the system
of each. The bootloader and the settings aren't in it, so an upgrade can't touch them.
A line per part: <sensor> <kernel|rootfs> <offset in this file> <size> <sha256>
"""
import hashlib, pathlib, sys

HEAD = 4096
PARTS = {'kernel': (0x70000, 0x190000, b'\x27\x05\x19\x56'), 'rootfs': (0x200000, 0x580000, b'hsqs')}

dist, version, build, out = sys.argv[1:]
about, body = f'WISERCAM-UPGRADE 1\nversion {version}\nbuild {build}\n', b''
for sensor in ('jxf22', 'jxf23'):
    image = (pathlib.Path(dist) / f'thingino-wyze_cam2_t20x_{sensor}_rtl8189ftv.bin').read_bytes()
    assert len(image) == 0x1000000, sensor
    for name, (start, size, magic) in PARTS.items():
        part = image[start:start + size]
        assert part.startswith(magic), (sensor, name)
        about += f'{sensor} {name} {HEAD + len(body)} {size} {hashlib.sha256(part).hexdigest()}\n'
        body += part
assert len(about) < HEAD
pathlib.Path(out).write_bytes(about.encode().ljust(HEAD, b'\n') + body)
print(about + out)
