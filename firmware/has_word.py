"""has_word.py <mips program> <four letters>: is this word in the program?
As text, or as a number the compiler made of it (lui + ori, or lui + addiu)."""
import struct, sys
d = open(sys.argv[1], 'rb').read()
w = sys.argv[2].encode()
code = struct.unpack('<%dI' % (len(d) // 4), d[:len(d) // 4 * 4])
v = struct.unpack('<I', w)[0]
hi, lo = v >> 16, v & 0xffff
found = w in d or any(
    x >> 26 == 0xf and x & 0xffff in (hi, hi + 1)
    and any(y & 0xffff == lo and y >> 26 in (0xd, 9) for y in code[i + 1:i + 12])
    for i, x in enumerate(code))
sys.exit(not found)
