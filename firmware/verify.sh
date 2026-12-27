#!/bin/bash
# verify.sh <image> <version> <build> <sensor>: unpack a finished image and check what is really in it.
set -euo pipefail
img=$1; BLD=$3; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
[ "$(stat -f %z "$img")" = 16777216 ] || { echo "FAIL size"; exit 1; }
python3 -I - "$img" "$T/r.sqsh" <<'E'
import re,struct,sys
d=open(sys.argv[1],'rb').read()
for m in re.finditer(b'hsqs',d):
    s=struct.unpack_from('<Q',d,m.start()+40)[0]
    if 1<<20 < s <= len(d)-m.start():
        open(sys.argv[2],'wb').write(d[m.start():m.start()+s]); break
else: sys.exit('no root file system')
E
unsquashfs -q -no-xattrs -d "$T/r" "$T/r.sqsh" >/dev/null 2>&1 || true
R=$T/r; bad=0
ok(){ if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi; }
echo "== $(basename "$img")"
ok "version $2 build $3" 'grep -qx "VERSION=\"'"$2"'\"" $R/etc/wisecam-release && grep -qx "BUILD=\"'"$3"'\"" $R/etc/wisecam-release'
ok "sensor driver $4" 'find $R -name "*'"$4"'*" | grep -q .'
ok "Wi-Fi driver" 'find $R -name "*8189*.ko*" | grep -q .'
ok "HomeKit service" '[ -x $R/usr/bin/rhkd ] && [ -x $R/etc/init.d/S98rhkd ]'
ok "video and audio services" '[ -x $R/usr/bin/rvd ] && [ -x $R/usr/bin/rad ]'
ok "LAN-only on" 'grep -qx LAN_ONLY=true $R/etc/default/lan-only && grep -q LAN_ONLY $R/usr/share/udhcpc/default.script && [ -x $R/etc/network/if-up.d/lan_only ]'
ok "IPv6 router adverts ignored" 'grep -q "all.accept_ra = 0" $R/etc/sysctl.d/10-lan-only.conf'
ok "no IPv6 address client in LAN-only mode" 'grep -q "LAN-only: DHCPv6 off" $R/etc/network/if-up.d/odhcp6c'
ok "no public DNS servers" '! grep -rq "^nameserver" $R/etc/default/resolv.conf'
ok "20 frames a second, as upstream sets for this camera" 'grep -q "^\[stream0\] fps *= *20" <(awk "/^\[/{s=\$0} /^fps *=/{print s,\$0}" $R/etc/raptor.conf)'
ok "network page accepts blank DNS" '! grep "dns_primary" $R/var/www/config-network.html | grep -q required && grep -q "LAN-only mode uses no DNS" $R/var/www/x/json-config-network.cgi'
ok "live preview page works without WebRTC" '! grep -qi webrtc $R/var/www/preview.html && grep -q "data-stream=\"ch1\"" $R/var/www/preview.html && awk "/^\[/{s=\$0} /^jpeg_fps *=/{print s,\$0}" $R/etc/raptor.conf | grep -q "^\[stream1\] jpeg_fps *= *5"'
ok "live preview starts in Safari" 'grep -q "?raw=1&" $R/var/www/a/preview.js && grep -q "raw=1\*" $R/var/www/x/ch0.mjpg && grep -q "raw=1\*" $R/var/www/x/ch1.mjpg'
ok "fixed address still gets a clock" 'grep -q "IF_GATEWAY" $R/etc/network/if-up.d/lan_only && [ ! -s $R/etc/default/ntp.conf ]'
ok "no public NTP" '! grep -q "^server" $R/etc/default/ntp.conf'
ok "password randomiser" '[ -x $R/etc/init.d/S29wisecam ]'
ok "RTSP off, motion on, Opus" 'awk "/^\[/{s=\$0} /^(enabled|codec) *=/{print s,\$0}" $R/etc/raptor.conf > $T/c; grep -q "^\[rtsp\] enabled *= *false" $T/c && grep -q "^\[motion\] enabled *= *true" $T/c && grep -q "^\[audio\] codec *= *opus" $T/c'
ok "only HomeKit and the web page on by default" 'grep -q "^\[http\] enabled *= *false" $T/c && [ ! -e $R/etc/wisecam-services.conf ] && [ -x $R/usr/sbin/wisecam-services ] && grep -q "wisecam-services apply" $R/etc/init.d/S29wisecam'
ok "SSH, ONVIF, web page and announcements follow the switches" 'grep -q "wisecam-services allowed ssh" $R/etc/init.d/S30dropbear && [ ! -e $R/etc/init.d/S50dropbear ] && grep -q "wisecam-services allowed onvif" $R/etc/init.d/S96onvif_discovery && grep -q "wisecam-services allowed onvif" $R/etc/init.d/S97onvif_notify && grep -q "wisecam-services wanted web" $R/etc/init.d/S60uhttpd && grep -q "wisecam-services adverts" $R/etc/init.d/S50mdnsd'
ok "SETUP button brings the web page back" 'grep -q "^KEY_ENTER TIMED 5 /sbin/wlan reset;/usr/sbin/wisecam-services recover;reboot" $R/etc/thingino-button.conf'
missing=$(for h in home advanced about backup upgrade recordings login wait; do grep -oE '(src|href)="/[^"?#]+' "$R/var/www/$h.html" | cut -d'"' -f2; done | sort -u | while read -r f; do [ -s "$R/var/www$f" ] || echo "$f"; done)
ok "Home, Advanced, login and restart pages have all their files and links" 'grep -q "/home.html" $R/var/www/index.html && grep -q "/home.html" $R/var/www/index.cgi && [ -x $R/var/www/x/json-services.cgi ] && [ -x $R/var/www/x/json-everyday.cgi ] && [ -x $R/usr/sbin/wisecam-settings ] && [ -s $R/var/www/a/vendor/qrcode.js ] && [ -s $R/var/www/a/wisecam.js ] && [ -z "$missing" ]'
page=$(cat "$R/var/www/home.html" "$R/var/www/a/wisecam.css" "$R/var/www/a/wisecam.js" "$R/var/www/a/home.js" "$R/var/www/a/favicon.svg" "$R/var/www/a/brand.svg" | wc -c)
ok "Home page is under 50 KB ($((page / 1024)) KB) and loads no Bootstrap" '[ "$page" -lt 51200 ] && ! grep -qi "bootstrap\|main.js" $R/var/www/home.html $R/var/www/advanced.html $R/var/www/login.html $R/var/www/wait.html'
ok "our pages use nothing from the internet" '! grep -qE "https?://" $R/var/www/home.html $R/var/www/advanced.html $R/var/www/login.html $R/var/www/wait.html $R/var/www/backup.html $R/var/www/recordings.html $R/var/www/a/wisecam.css $R/var/www/a/wisecam.js $R/var/www/a/home.js $R/var/www/a/recordings.js && ! grep -oE "https?://[^\" ]+" $R/var/www/a/backup.js $R/var/www-portal/restore.js | grep -q "//[a-z]"'
ok "everyday settings never store the temporary HomeKit quality" '! grep -v "^#" $R/usr/sbin/wisecam-settings | grep -q "config save" && ! grep -q "agent.cgi\|config-save" $R/var/www/a/home.js && grep -q "require_auth" $R/var/www/x/json-everyday.cgi'
ok "old menu leads to the new pages" 'grep -q "/advanced.html" $R/var/www/a/navigation.js'
ok "HomeKit page waits for the answer before unpairing" 'grep -q "await confirm" $R/var/www/a/config-homekit.js && ! grep -q "(!confirm(" $R/var/www/a/config-homekit.js'
ok "no CDN links in web pages" '! grep -rqE "cdn.jsdelivr|fonts.googleapis" $R/var/www'
ok "no VPN, WebRTC, RTMP, SRT or MQTT programs" '! find $R/usr/bin $R/usr/sbin \( -name wg -o -name "wireguard*" -o -name rwd -o -name rsp -o -name rsr -o -name "mosquitto*" \) | grep -q .'
ok "no Wyze programs" '! find $R -name iCamera -o -name hl_client -o -name sinker | grep -q .'
ok "proven 2013.07 bootloader, not the experimental one" '! grep -aqE "U-Boot (SPL )?20[2-9][0-9]\." "$img" && grep -aq "u-boot-lzo.img" "$img"'
ok "bootloader is the community installer's, byte for byte" 'head -c 327680 "$img" | cmp -s - "installer/bootloader-'"$4"'.bin"'
ok "bootloader settings: 32 KB, checksum good, layout fits, SD card updates on" 'python3 -I check_env.py "$img"'
ok "flash layout is the same as in earlier builds" 'grep -aq "mtdparts=jz_sfc:320k(boot),64k(env),64k(backup),1600k(kernel),5632k(rootfs),8704k(data),16384k@0(all)" "$img"'
ok "backup and restore, in the web page and in first setup" '[ -x $R/usr/sbin/wisecam-backup ] && [ -x $R/var/www/x/json-backup.cgi ] && [ -x $R/var/www-portal/x/backup.cgi ] && [ -s $R/var/www-portal/restore.js ] && grep -q "src=\"restore.js\"" $R/var/www-portal/index.html && grep -q "/backup.html" $R/var/www/advanced.html'
ok "a backup download needs a login, and first setup has none to give" 'grep -q "^require_auth" $R/var/www/x/json-backup.cgi && grep -q "cgi portal" $R/var/www-portal/x/backup.cgi && ! grep -rq "cgi full" $R/var/www-portal'
ok "upgrade page needs a login, and fits this flash layout" '[ -x $R/usr/sbin/wisecam-upgrade ] && [ -x $R/var/www/x/upgrade.cgi ] && grep -qx require_auth $R/var/www/x/upgrade.cgi && grep -q "upgrade.html" $R/var/www/advanced.html && [ -x $R/usr/sbin/sysupgrade ] && [ -x $R/usr/sbin/flashcp ]'
ok "Linux agrees on the settings size" 'grep -qx "/dev/mtd1 0x0 0x8000" $R/etc/fw_env.config'
name=$(cat brand/NAME)
unstyled=$(grep -l "data-app-nav" "$R"/var/www/*.html | while read -r f; do grep -q "data-page-title" "$f" || basename "$f"; done)
ok "every Thingino page has our look${unstyled:+: not $(echo $unstyled)}" '[ -z "$unstyled" ] && grep -q "brand.svg" $R/var/www/a/navigation.js && cmp -s brand/wordmark.svg $R/var/www/a/brand.svg && [ ! -e $R/var/www/a/vendor/montserrat.css ] && ! grep -rqi "montserrat" $R/var/www --include="*.html" --include="*.css"'
ok "first setup has our look, and all its files" 'grep -q "alt=\"$name\"" $R/var/www-portal/index.html && [ -s $R/var/www-portal/wisecam.css ] && [ -s $R/var/www-portal/brand.svg ] && [ -s $R/var/www-portal/setup.js ] && [ -s $R/var/www-portal/restore.js ]'
ok "no gaps left where the name or colours go" '! grep -rlE "\{\{(name|tagline|colors)\}\}" $R/var/www $R/var/www-portal | grep -q .'
awk '/^\[/{s=$0} /^(visible|path|enabled|record) *=/{print s,$0}' "$R/etc/raptor.conf" > "$T/o"
ok "the logo on the video is ours, and off" 'grep -q "^\[osd.logo\] visible *= *false" $T/o && grep -q "^\[osd.logo\] path *= .*thingino_210x64" $T/o && python3 -I make_osd.py brand/wordmark.svg $T/osd >/dev/null && cmp -s $T/osd/thingino_210x64.bgra $R/usr/share/images/thingino_210x64.bgra && cmp -s $T/osd/thingino_100x30.bgra $R/usr/share/images/thingino_100x30.bgra'
ok "recording: off by default, page needs a login, card is kept from filling up" '! grep -q "^\[recording\] enabled *= *true" $T/o && grep -q "^require_auth" $R/var/www/x/recordings.cgi && [ -x $R/var/www/x/recordings.cgi ] && [ -x $R/usr/sbin/wisecam-recording ] && [ -x $R/etc/init.d/S34wisecam-recording ]'
ok "the recorder writes an index, for quick playback" 'python3 -I has_word.py $R/usr/bin/rmr sidx'
ok "recorder waits for the clock after a restart" 'grep -aq /run/sync_success $R/usr/bin/rmr'
ok "a card that was in the slot during a restart is woken up" '[ -x $R/etc/init.d/S10wisecam-card ] && grep -q "\"mmc_power\"" $R/etc/thingino.json'
ok "network page shows only the connections the camera has" 'grep -q "\"present\":" $R/var/www/x/json-config-network.cgi && grep -q "data.present === false" $R/var/www/a/config-network.js'
gone=$(python3 -I - "$R" <<'PY'
import sys; from pathlib import Path; from importlib.util import spec_from_file_location as s, module_from_spec as m
x=s('finish','finish.py'); f=m(x); x.loader.exec_module(f); r=Path(sys.argv[1])
names=[Path(p).name for p in f.LEFT_OUT if p.endswith(('.html','.cgi'))]
print(*[p for p in f.LEFT_OUT if (r/p).exists()], *[h.name for h in (r/'var/www').glob('*.html') if any('/'+n in h.read_text(errors='replace') for n in names)])
PY
)
ok "no privacy screen, network test, file browser or hardware pins${gone:+: still $gone}" '[ -z "$gone" ]'
ok "About page: version, licence, credits" 'grep -q "<dd>$BLD</dd>" $R/var/www/about.html && grep -q "gpl-3.0" $R/var/www/about.html && grep -q "/about.html" $R/var/www/home.html && [ -s ../LICENSE ]'
ok "no internet notification services" '! grep -rqiE "api\.telegram|send2(telegram|pushover|gphotos|email|xmpp|mqtt)|(>|\")(Telegram|Pushover|Google Photos|XMPP)" $R/var/www/*.html $R/var/www/a/*.js $R/etc/hosts && [ "$(ls $R/usr/sbin/send2* | sed "s/.*send2//" | tr "\n" " ")" = "ftp gotify ntfy storage webhook " ]'
left=$(python3 -I names_left.py "$R")
ok "our name everywhere people look${left:+: not $left}" '[ -z "$left" ] && [ -s $R/usr/share/licenses/thingino.txt ]'
free=$(( 5632 * 1024 - $(stat -f %z "$T/r.sqsh") ))
ok "the system fits its part of the flash ($((free / 1024)) KB free)" '[ "$free" -ge 0 ]'
exit $bad
