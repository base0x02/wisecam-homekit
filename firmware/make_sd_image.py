#!/usr/bin/env python3
"""Put the WiseCam firmware into the Wyze Cam V2 SD installer image.

Usage: python3 -I make_sd_image.py <installer sd.zip> <dist dir> <out.img>

The installer (wltechblog/thingino-installers, wyze-cam-2) boots from the stock
bootloader, backs up the whole flash to the card, detects the image sensor and
flashes the file with the matching name. Only those two files are replaced, in
place: they are the same size (16 MiB) and stored contiguously.
"""
import hashlib, pathlib, struct, sys, zipfile

ZIP_SHA256 = "1670abeb6b35fc1dce15a83dca0593d0cbb9a23e105fca0e25dac099ffb31170"
SIZE = 16 * 1024 * 1024
NAMES = [f"thingino-wyze_cam2_t20x_{s}_rtl8189ftv.bin" for s in ("jxf22", "jxf23")]


def fat_files(img):
    """Yield (long name, size, [cluster byte offsets], cluster size) of the root dir."""
    part = struct.unpack_from("<I", img, 446 + 8)[0] * 512
    bps, spc, rsvd, nfat = struct.unpack_from("<HBHB", img, part + 11)
    spf, _, _, root = struct.unpack_from("<IHHI", img, part + 36)
    fat, data, cs = part + rsvd * bps, part + (rsvd + nfat * spf) * bps, bps * spc

    def chain(c):
        while 2 <= c < 0x0FFFFFF8:
            yield data + (c - 2) * cs
            c = struct.unpack_from("<I", img, fat + 4 * c)[0] & 0x0FFFFFFF

    raw = b"".join(img[o:o + cs] for o in chain(root))
    lfn = ""
    for i in range(0, len(raw), 32):
        e = raw[i:i + 32]
        if e[0] == 0:
            break
        if e[0] == 0xE5:
            lfn = ""
        elif e[11] == 0x0F:
            part_name = (e[1:11] + e[14:26] + e[28:32]).decode("utf-16-le")
            lfn = part_name.split("\0")[0].rstrip("\uffff") + lfn
        else:
            hi, = struct.unpack_from("<H", e, 20)
            lo, size = struct.unpack_from("<HI", e, 26)
            yield lfn, size, list(chain(hi << 16 | lo)), cs
            lfn = ""


def content(img, size, offs, cs):
    return b"".join(img[o:o + cs] for o in offs)[:size]


def main():
    src, dist, out = map(pathlib.Path, sys.argv[1:4])
    if hashlib.sha256(src.read_bytes()).hexdigest() != ZIP_SHA256:
        sys.exit("installer zip is not the reviewed version")
    img = bytearray(zipfile.ZipFile(src).read("sd.img"))
    before = {n: hashlib.sha256(content(img, s, o, c)).hexdigest() for n, s, o, c in fat_files(img)}
    for name in NAMES:
        fw = (dist / name).read_bytes()
        if len(fw) != SIZE:
            sys.exit(f"{name}: {len(fw)} bytes, expected {SIZE}")
        n, size, offs, cs = next(f for f in fat_files(img) if f[0] == name)
        if size != SIZE:
            sys.exit(f"{name}: unexpected size in installer")
        for i, o in enumerate(offs):
            img[o:o + cs] = fw[i * cs:(i + 1) * cs]
    after = {n: hashlib.sha256(content(img, s, o, c)).hexdigest() for n, s, o, c in fat_files(img)}
    for name in after:
        if name in NAMES:
            ok = after[name] == hashlib.sha256((dist / name).read_bytes()).hexdigest()
        else:
            ok = after[name] == before[name]
        print("ok " if ok else "BAD", name, after[name][:16])
        if not ok:
            sys.exit(1)
    out.write_bytes(img)
    print(out, hashlib.sha256(img).hexdigest())


main()
