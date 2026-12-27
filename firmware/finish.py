#!/usr/bin/env python3
"""The last step of the build: our name, and without the pages we leave out.

  finish.py <brand folder> <finished root file system>

Run when every package's files are in place. Our name goes where people can read
Thingino's. Only what people see changes: names of files, settings and accounts stay, because the
programs, and the settings of cameras in use, depend on them. Thingino's licence
notice goes along in /usr/share/licenses. Safe to run twice.
"""
import json, re, sys
from pathlib import Path

WORD = re.compile(r'(?<![A-Za-z_])Thingino(?![A-Za-z_])')
WIKI = r' For detailed instructions, please consult\s+the <a href="https://github\.com/themactep[^"]*">[^<]*</a> in our wiki\.'

# Not part of WiserCam: the privacy screen, network test, file browser (with its
# editor) and hardware pins. Without the programs behind them, not only the links.
LEFT_OUT = """
var/www/config-privacy.html var/www/a/privacy-screen.js etc/init.d/S33raptor-privacy
var/www/tool-ping-trace.html var/www/a/tool-ping-trace.js var/www/x/tool-ping-trace.cgi
var/www/tool-file-manager.html var/www/a/tool-file-manager.js var/www/x/tool-file-manager.cgi var/www/x/texteditor.cgi
var/www/config-gpio.html var/www/a/config-gpio.js var/www/x/json-config-gpio.cgi var/www/x/json-gpio.cgi var/www/a/plugins/gpio.webui.json
""".split()

# Services on the internet can't be reached from here, and MQTT and XMPP have no program
# in this build. What stays can run at home: storage, FTP, webhook, Gotify and ntfy.
NO_SERVICE = 'email telegram pushover gphotos mqtt xmpp termbin'.split()
LEFT_OUT += [p.replace('*', s) for s in NO_SERVICE for p in ('var/www/tool-send2-*.html', 'var/www/a/tool-send2-*.js', 'usr/sbin/send2*')]
LEFT_OUT += """
usr/sbin/telegram-cam-agent usr/sbin/telegram-cam-register usr/sbin/mqtt-sub-dispatcher etc/init.d/S91mqttsub
var/www/gphotos-auth-callback.html var/www/a/gphotos-auth-callback.js var/www/x/json-gphotos-token.cgi
""".split()


def main(brand, root):
    name = (brand / 'NAME').read_text().strip()
    tagline = (brand / 'TAGLINE').read_text().strip()
    low = re.sub(r'[^a-z0-9]', '', name.lower())
    assert low
    www = root / 'var/www'

    def edit(path, *pairs):
        f = root / path
        s = f.read_text(encoding='utf-8', errors='surrogateescape')
        for old, new in pairs:
            n, count = re.subn(old, lambda m, new=new: new, s, flags=re.S)
            assert count or new in s, f'{path}: Thingino changed, look for {old}'
            s = n
        f.write_text(s, encoding='utf-8', errors='surrogateescape')

    for f in LEFT_OUT:
        (root / f).unlink(missing_ok=True)
    # What led there from other pages: a button, a link and an editor.
    edit('var/www/a/control-bar.js', (r'    const privacyBtn = createPrivacyModeButton\(\);\n    privacyBtn\.classList\.add\("flex-fill"\);\n    bar\.appendChild\(privacyBtn\);\n\n', '\n'))
    edit('var/www/a/tool-sdcard.js', (r'if \(isLink && value !== "—"\) \{', 'if (false) {'))
    edit('var/www/x/info.cgi', (r'<p><button class="btn btn-warning" onclick="editFile\([^\n]*</button></p>\n', ''))

    gone = '|'.join(NO_SERVICE)
    edit('var/www/tool-send2.html', (rf'\s*<tr>\s*<td><a href="tool-send2-(?:{gone})\.html">.*?</tr>', ''))
    edit('var/www/a/tool-send2.js', (rf'\n\s*(?:{gone}): \{{ photo[^\n]*', ''), (rf'\n\s*"(?:{gone})",(?=\n)', ''))
    edit('var/www/a/main.js', (rf'\n  \{{ key: "(?:{gone})", label:[^\n]*', ''))
    edit('var/www/a/info.js', (r'\n      heading\.appendChild\(share\);', ''))
    edit('var/www/x/send.cgi', (r'\n\ttelegram\)\n.*?\n\t\t;;(?=\n)', ''), (r'\n\ttermbin\)\n.*?\n\t\t;;(?=\n)', ''),
         (r'\n\temail \| ftp [^\n]*\)\n', '\n\tftp | gotify | ntfy | storage | webhook)\n'))
    edit('var/www/x/json-send2.cgi', (rf'\n  "(?:{gone})": \$\(get_domain_config[^\n]*', ''),
         (rf'\n\t(?:el)?if jct "\$temp_json" get (?:telegram|pushover|gphotos|mqtt) .*?import "\$temp_json"\n', ''))
    edit('usr/sbin/raptor-motion', (r'\nSERVICES="[^"]*"', '\nSERVICES="ftp gotify ntfy storage webhook"'))
    edit('etc/profile', (r'\nalias tb="send2termbin"', ''))
    edit('etc/hosts', (r'\n+# telegram\n[^\n]*api\.telegram\.org[^\n]*', ''))
    edit('var/www/config-admin.html', *[(rf'<p><label for="admin_{k}">.*?</p>', f'<input type="hidden" id="admin_{k}">') for k in ('telegram', 'discord')])
    edit('var/www/a/info.js', (r'Share via TermBin', ''), (r'/x/send\.cgi\?to=termbin&payload=', '#'))
    # ntfy: your own server only, there is no default that could work.
    edit('usr/sbin/send2ntfy', (r'\[ -z "\$host" \] && host="ntfy\.sh"', '[ -z "$host" ] && { echo_error "Set the address of your own ntfy server"; exit 1; }'))
    edit('var/www/tool-send2-ntfy.html', (r'placeholder="ntfy\.sh"', 'placeholder="192.168.1.10"'),
         (r'<small class="form-text text-secondary">Defaults to <a [^\n]*</small>', '<small class="form-text text-secondary">Your own ntfy server, on your network</small>'))
    edit('var/www/x/json-send2.cgi', (r'\tif jct "\$temp_json" get email .*?\n\n\telif', '\tif'))
    # The diagnostic report can be downloaded, not uploaded.
    edit('var/www/info-diagnostic.html', (r'\s*<div class="form-check mb-3">\s*<input[^>]*id="direct-upload".*?</div>', ''),
         (r'Generate a diagnostic bundle that you can share with the developers', 'A report about the camera, to download'),
         (r'The generated diagnostic bundle may contain.*?three days\.', 'The report may contain sensitive information. Read it before you give it to anyone.'))
    edit('var/www/a/info-diagnostic.js', (r'\n      if \(uploadBtn\) uploadBtn\.classList\.remove\("d-none"\);', ''))
    f = root / 'etc/send2.json'
    f.write_text(json.dumps({k: v for k, v in json.loads(f.read_text()).items() if k not in NO_SERVICE + ['discord']}, indent=2) + '\n')

    release = dict(re.findall(r'^(\w+)="?([^"\n]*)"?$', (root / 'etc/wisecam-release').read_text(), re.M))
    edit('var/www/about.html', (r'\{\{version\}\}', release['VERSION']), (r'\{\{build\}\}', release['BUILD']))

    # The word itself: web pages, messages, and texts on the command line.
    files = [f for d in (www, root / 'var/www-portal') for f in d.rglob('*')
             if f.suffix in ('.html', '.js', '.css', '.cgi') and 'vendor' not in f.parts and f.name != 'about.html']
    files += list((root / 'usr/sbin').glob('send2*')) + [root / p for p in ('usr/sbin/wlan', 'etc/init.d/F02failsafe')]
    for f in files:
        if not f.is_file() or f.is_symlink():
            continue
        s = f.read_text(encoding='utf-8', errors='surrogateescape')
        n = WORD.sub(name, s)
        if n != s:
            f.write_text(n, encoding='utf-8', errors='surrogateescape')

    edit('var/www/index.html', (r'<title>thingino</title>', f'<title>{name}</title>'))
    edit('var/www/tool-cameras.html', (r'>thingino cameras discovered', f'>{name} cameras discovered'),
         (r'No thingino cameras', f'No {name} cameras'),
         (r'the mDNS service <code>_thingino\._tcp</code> and only', 'mDNS and only'))
    edit('var/www/a/info-diagnostic.js', (r'`thingino-diag-', f'`{low}-diagnostic-'))
    edit('var/www/firmware-reset.html', (WIKI, ''))
    edit('var/www/x/info.cgi', (r' thingino top ', ' settings top '), (r'\bthingino\)', 'settings)'))
    edit('etc/send2.json', (r'Thingino', name), (r'thingino', low))
    # First setup: the Wi-Fi network, the address on it, and the camera's first name.
    edit('etc/init.d/S38wpa_supplicant', (r'ssid="THINGINO-', f'ssid="{low.upper()}-'))
    edit('etc/dnsd-ap.conf', (r'thingino\.local', f'{low}.local'))
    old = re.search(r'^HOSTNAME=(.+)$', (root / 'etc/os-release').read_text(), re.M).group(1)
    for f in ('etc/hostname', 'etc/hosts'):
        edit(f, (re.escape(old), low))
    edit('etc/os-release', (r'(?m)^HOSTNAME=.*?$', f'HOSTNAME={low}'), (r'(?m)^NAME=.*?$', f'NAME={name}'),
         (r'(?m)^PRETTY_NAME=.*?$', f'PRETTY_NAME="{name}"'), (r'(?m)^HOME_URL=[^\n]*\n', ''), )
    # Other devices: recorders that look for cameras, and formatted SD cards.
    edit('etc/init.d/S96onvif_discovery', (r'-n thingino ', f'-n {name} '))
    edit('usr/sbin/formatsd', (r'-n thingino ', f'-n {low.upper()[:11]} '))
    (root / 'etc/issue').write_text(f'Welcome to {name}!\n\n')
    (root / 'etc/banner').write_text(f'\n  {name}\n  {tagline}\n\n')
    (root / 'usr/share/licenses').mkdir(parents=True, exist_ok=True)
    (root / 'usr/share/licenses/thingino.txt').write_bytes((Path(__file__).parent / 'LICENSE-thingino.txt').read_bytes())
    print(f'finish: {name}, build {release["BUILD"]}')


if __name__ == '__main__':
    main(Path(sys.argv[1]), Path(sys.argv[2]))
