#!/usr/bin/env python3
"""Put the brand and the shared page design on every web page of the camera.

  restyle.py <brand folder> <folder with web pages> [more folders...]

Run by build.sh on Thingino's page sources and on our overlay, before the build.
Safe to run twice. Thingino's pages keep their forms and scripts. They get our
title, one heading in the same place, and our style sheet instead of the web font.
"""
import re, sys
from pathlib import Path

# Page -> its name. The same words as the links on the Advanced page.
TITLES = {
    '401': 'Log in first', 'config-admin': 'Owner details', 'config-audio': 'Sound details',
    'config-gpio': 'Hardware pins', 'config-homekit': 'HomeKit', 'config-network': 'Network',
    'config-photosensing': 'Night vision details', 'config-privacy': 'Privacy screen',
    'config-syslog': 'Remote logging', 'config-time': 'Time servers', 'config-webui': 'Web page',
    'firmware-reset': 'Resetting', 'gphotos-auth-callback': 'Google Photos',
    'info': 'Status and logs', 'info-diagnostic': 'Diagnostic report', 'info-overlay': 'Changed files',
    'info-usage': 'Memory and storage', 'preview': 'Live preview', 'reset': 'Reset',
    'streamer-image': 'Image quality', 'streamer-main': 'Main video', 'streamer-osd': 'Text on the picture',
    'streamer-sensor': 'Sensor tuning file', 'streamer-substream': 'Small video',
    'tool-cameras': 'Cameras on your network', 'tool-file-manager': 'Files', 'tool-ping-trace': 'Network test',
    'tool-sdcard': 'SD card', 'tool-send2': 'Send pictures and clips', 'tool-send2-email': 'Send by email',
    'tool-send2-ftp': 'Send to FTP', 'tool-send2-gotify': 'Send to Gotify', 'tool-send2-gphotos': 'Send to Google Photos',
    'tool-send2-mqtt': 'Send to MQTT', 'tool-send2-ntfy': 'Send to ntfy', 'tool-send2-pushover': 'Send to Pushover',
    'tool-send2-storage': 'Copy to storage', 'tool-send2-telegram': 'Send to Telegram',
    'tool-send2-webhook': 'Send to a webhook', 'tool-send2-xmpp': 'Send to XMPP',
    'tool-sensor-data': 'Sensor data', 'tool-timelapse': 'Timelapse',
}
FONT = re.compile(r'[ \t]*<link[^>]*(?:fonts\.googleapis|fonts\.gstatic|montserrat)[^>]*>\n?', re.S)
MARK = '<header data-page-title>'
# Small changes in Thingino's scripts: file, what it says, what it should say.
SCRIPTS = {
    # No footer: the bar at the top is enough. Messages still come from this file.
    'footer.js': [('  ready(mountFooter);\n', '')],
    # The legend has the colours of the bar it explains (see main.css).
    'info-usage.js': [('"#ff6b6b"', '"var(--accent)"'), ('"#ffb347"', '"var(--edge)"'), ('"#95a5a6"', '"var(--soft)"'), ('"#b084f7"', '"var(--accent)"'),
                      ('"#4ecdc4"', '"color-mix(in srgb, var(--accent) 55%, var(--panel))"')],
    # Only the connections this camera has: no Ethernet box on a camera without a port.
    'json-config-network.cgi': [("""printf '"%s":{"enabled":%s,""", """printf '"%s":{"present":'"$([ -e "/sys/class/net/$1" ] && echo true || echo false)"',"enabled":%s,""")],
    'config-network.js': [('    updateLinkStatus(card, data);\n  }', '    updateLinkStatus(card, data);\n    card.parentElement.hidden = data.present === false;\n  }')],
    # Light and dark follow the device instead of a setting.
    'main.js': [('  let resolvedTheme = theme;\n', '  let resolvedTheme = window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";\n  theme = resolvedTheme;\n')],
}


def thingino_page(name, s):
    title = TITLES[name]
    s = FONT.sub('', s)
    s = re.sub(r'<title>.*?</title>', f'<title>{title}</title>', s, count=1, flags=re.S)
    if MARK in s or 'class="container"' not in s:
        return s
    head, main = s.split('<main', 1)
    main, tail = main.split('</main>', 1)
    # The page's own name goes: the first heading that is only text.
    main = re.sub(r'\n?[ \t]*<(h[1-3])(?: class="[^"]*")?>[^<]+</\1>', '', main, count=1)
    bar = re.search(r'<div data-app-controls></div>', main) or re.search(r'<div class="container"[^>]*>', main)
    main = main[:bar.end()] + f'\n    {MARK}<h1>{title}</h1></header>' + main[bar.end():]
    tail = re.sub(r'<footer class="p-3">.*?</footer>\n?', '', tail, flags=re.S)
    # The row of quick controls belongs with the live picture, not on every page.
    if name != 'preview':
        main = re.sub(r'[ \t]*<div data-app-controls></div>\n?', '', main)
    return head + '<main' + main + '</main>' + tail


def main(brand, roots):
    name = (brand / 'NAME').read_text().strip()
    assert name and not re.search(r'[<>&"\'\\]', name), 'NAME must be plain text'
    tagline = (brand / 'TAGLINE').read_text().strip()
    colors = (brand / 'colors.css').read_text().strip()
    pages = 0
    for root in roots:
        for f in sorted(p for p in root.rglob('*') if p.is_file() and not p.is_symlink()):
            if f.suffix not in ('.html', '.js', '.css', '.cgi') or 'vendor' in f.parts:
                continue
            old = s = f.read_text(encoding='utf-8', errors='surrogateescape')
            if f.suffix == '.html' and f.stem in TITLES and 'data-app-nav' in s:
                s = thingino_page(f.stem, s)
                pages += 1
            for a, b in SCRIPTS.get(f.name, ()):
                assert a in s or not b or b in s, f'{f}: Thingino changed, look at SCRIPTS in restyle.py'
                s = s.replace(a, b)
            s = s.replace('/*{{colors}}*/', colors).replace('{{name}}', name).replace('{{tagline}}', tagline)
            if s != old:
                f.write_text(s, encoding='utf-8', errors='surrogateescape')
        # The brand files go wherever our style sheet is.
        for css in root.rglob('www/a/wisecam.css'):
            (css.parent / 'brand.svg').write_bytes((brand / 'wordmark.svg').read_bytes())
            (css.parent / 'favicon.svg').write_bytes((brand / 'icon.svg').read_bytes())
            # First setup is a web site of its own, with a copy of the same files.
            portal = css.parent.parent.parent / 'www-portal'
            if portal.is_dir():
                for f in (css, css.parent / 'brand.svg', css.parent / 'favicon.svg'):
                    (portal / f.name).write_bytes(f.read_bytes())
    print(f'restyle: {name}, {pages} Thingino pages')


if __name__ == '__main__':
    main(Path(sys.argv[1]), [Path(a) for a in sys.argv[2:]])
