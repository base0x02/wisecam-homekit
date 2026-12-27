import re, struct, sys, zlib
d = open(sys.argv[1], 'rb').read(); e = d[0x50000:0x58000]
if zlib.crc32(e[4:]) != struct.unpack('<I', e[:4])[0]: sys.exit('settings checksum wrong')
v = dict(x.split(b'=', 1) for x in e[4:].split(b'\0') if b'=' in x)
parts = [(n, int(k) * 1024) for k, n in re.findall(rb'(\d+)k\((\w+)\)', v[b'mtdparts'])]
off, at = 0, {}
for n, k in parts: at[n] = off; off += k
if at[b'kernel'] != int(v[b'kern_addr'], 16) or d[at[b'kernel']:][:4] != b'\x27\x05\x19\x56': sys.exit('kernel not where settings say')
if d[at[b'rootfs']:][:4] != b'hsqs' or v[b'root'] != b'/dev/mtdblock4': sys.exit('root file system not where settings say')
if d[at[b'data']:][:2] not in (b'\x85\x19', b'\x19\x85'): sys.exit('data partition not where settings say')
if not all(k in v for k in (b'bootcmd', b'osmem', b'rmem', b'ispmem', b'init')): sys.exit('settings incomplete')
# What the bootloader needs to update from an SD card
if b'48o' not in v.get(b'gpio_default', b'').split() or v.get(b'disable_sd') != b'false' or not v.get(b'loadaddr') or int(v.get(b'flash_len', b'0'), 16) != len(d): sys.exit('SD card updates would not work')
