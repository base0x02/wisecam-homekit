"""names_left.py <root file system>: files where people can still read Thingino's name."""
import re, sys
from pathlib import Path
r = Path(sys.argv[1])
bad = set()
for d in ('var/www', 'var/www-portal'):
    for f in (r / d).rglob('*'):
        if 'vendor' in f.parts or not f.is_file() or f.name == 'about.html':  # credits belong there
            continue
        t = f.read_text(errors='replace')
        if f.suffix == '.html':
            t = re.sub(r'<script.*?</script>', '', t, flags=re.S)
            seen = re.sub(r'<[^>]+>', ' ', t) + ' '.join(re.findall(r'(?:value|placeholder|title|alt|href|data-help)="([^"]*)"', t))
            if re.search('thingino', seen, re.I):
                bad.add(f.name)
        elif f.suffix in ('.js', '.cgi') and re.search(r'(?<![A-Za-z_])Thingino(?![A-Za-z_])', t):
            bad.add(f.name)
for f, w in (('etc/issue', 'thingino'), ('etc/banner', 'thingino'), ('etc/init.d/S38wpa_supplicant', 'thingino-$'),
             ('etc/hostname', 'ing-'), ('etc/dnsd-ap.conf', 'thingino'), ('etc/send2.json', 'thingino')):
    if w in (r / f).read_text(errors='replace').lower():
        bad.add(f)
for f, w in (('usr/bin/rhkd', b'Thingino\0'), ('usr/bin/mbedtls-certgen', b'O=Thingino')):
    if w in (r / f).read_bytes():
        bad.add(f)
print(*sorted(bad))
