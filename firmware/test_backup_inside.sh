#!/bin/sh
# Runs inside the container started by test_backup.sh. Two pretend cameras, A and B.
B=/proc/sys/fs/binfmt_misc
mount -t binfmt_misc none $B 2>/dev/null
if [ ! -e $B/wisecam-mipsel ]; then
	printf '%s' ':wisecam-mipsel:M::\x7fELF\x01\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x08\x00:\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff:/usr/bin/qemu-mipsel:F' >$B/register
	trap 'echo -1 >$B/wisecam-mipsel' EXIT
fi
bad=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi; }
unsquashfs -q -n -no-xattrs -d /rom /r.sqsh >/dev/null 2>&1
cp -a /overlay/. /rom/

camera() { # <folder> <serial byte> <name>
	cp -a /rom /$1
	mkdir -p /$1/rom && mount -o bind /rom /$1/rom
	mount -t proc proc /$1/proc; mount -o bind /dev /$1/dev; mount -t tmpfs tmpfs /$1/tmp; mount -t tmpfs tmpfs /$1/run
	# Stand-ins for the chip's serial number, HomeKit and restarting
	printf '#!/bin/sh\necho 0x%s\n' "$2" >/$1/usr/sbin/devmem.t; rm -f /$1/usr/sbin/devmem /$1/usr/bin/devmem
	mv /$1/usr/sbin/devmem.t /$1/usr/sbin/devmem
	printf '#!/bin/sh\necho "$1" >>/tmp/rhkd.log\n' >/$1/etc/init.d/S98rhkd
	rm -f /$1/usr/sbin/reboot; printf '#!/bin/sh\necho reboot >>/tmp/reboot.log\n' >/$1/usr/sbin/reboot
	chmod 755 /$1/usr/sbin/devmem /$1/etc/init.d/S98rhkd /$1/usr/sbin/reboot
	run $1 "hostname() { echo $3; }; echo $3 >/etc/hostname
		printf '{\"eth\":{\"mac\":\"02:00:00:00:00:$4\"},\"wlan\":{\"mac\":\"02:00:00:00:01:$4\"}}' >/etc/thingino.user.json
		printf 'network={\n ssid=\"net-$3\"\n psk=$4\n}\n' >/etc/wpa_supplicant.conf
		mkdir -p /etc/homekit/store /etc/dropbear /root/.ssh; echo pair-$3 >/etc/homekit/store/A0.00; echo id-$3 >/etc/homekit/store/90.10
		echo key-$3 >/etc/dropbear/dropbear_ed25519_host_key; echo api-$3 >/etc/thingino-api.key
		sed -i 's/^password = .*/password = stream-$3/; s/^# *hflip.*/hflip = 1/' /etc/raptor.conf; echo '# $3' >>/etc/raptor.conf
		printf 'root:pass-$3-123\n' | chpasswd -c sha512
		/usr/sbin/thingino-config merge"
	# "hostname" is shared with the container, so read the camera's own file
	rm -f /$1/bin/hostname; printf '#!/bin/sh\ncat /etc/hostname\n' >/$1/usr/bin/hostname; chmod 755 /$1/usr/bin/hostname
}
run() { r=$1; shift; chroot /$r /bin/sh -c "$*"; }
cgi() { # <camera> <full|portal> <method> <type> <query> ; body on stdin
	cat >/tmp/body
	chroot /$1 /bin/sh -c "REQUEST_METHOD=$3 CONTENT_TYPE='$4' QUERY_STRING='$5' CONTENT_LENGTH=$(stat -c %s /tmp/body) /usr/sbin/wisecam-backup cgi $2" </tmp/body
}
say() { printf '{"do":"%s","file":"%s"}' "$1" "$2"; }
state() { run $1 'cat /etc/hostname /etc/thingino.user.json /etc/wpa_supplicant.conf /etc/raptor.conf /etc/homekit/store/* /etc/dropbear/* /etc/thingino-api.key; grep ^root /etc/shadow; cat /etc/wisecam-services.conf 2>/dev/null' | md5sum; }

camera a 11223344 cam-a 0a
camera b 55667788 cam-b 0b
before=$(state a)

echo "== save and check"
run a 'wisecam-backup create /tmp/x' ; ok "makes a backup ($(stat -c %s /a/tmp/x) bytes)" '[ -s /a/tmp/x ]'
j=$(run a 'wisecam-backup check /tmp/x'); echo "     $j"
ok "knows its own camera" 'echo "$j" | grep -q "\"name\":\"cam-a\".*\"same\":true"'
cp /a/tmp/x /b/tmp/x; ok "another camera sees it is not its own" 'run b "wisecam-backup check /tmp/x" | grep -q "\"same\":false"'
ok "holds only what differs from the firmware" '! gzip -dc /a/tmp/x | tar t | grep -q "crontabs\|interfaces.d"'
ok "leaves nothing behind in memory" '! ls /a/tmp | grep -q "wisecam-backup\."'

echo "== restore on the same camera, after everything was lost"
run a 'echo reset >/etc/hostname; rm -rf /etc/homekit/store/* /etc/dropbear/* /etc/thingino-api.key; echo new >/etc/homekit/store/A0.07; cp /rom/etc/raptor.conf /etc/raptor.conf; echo x >/etc/wpa_supplicant.conf; echo "ssh=on" >/etc/wisecam-services.conf; echo root:other-pass | chpasswd -c sha512; echo "{}" >/etc/thingino.user.json'
run a 'wisecam-backup restore /tmp/x'; ok "everything is back" '[ "$(state a)" = "$before" ]'
ok "a pairing made later is gone" '[ ! -e /a/etc/homekit/store/A0.07 ]'
ok "a setting changed later is back to standard" '[ ! -e /a/etc/wisecam-services.conf ]'
ok "HomeKit was stopped first" 'grep -q stop /a/tmp/rhkd.log'
ok "keys stay private" '[ "$(stat -c %a /a/etc/raptor.conf /a/etc/homekit/store/A0.00 /a/etc/wpa_supplicant.conf | tr "\n" " ")" = "600 600 600 " ] && [ "$(stat -c %a /a/etc/hostname)" = 644 ]'

echo "== restore on another camera"
run b 'wisecam-backup restore /tmp/x'
ok "name, Wi-Fi and picture are copied" 'grep -q cam-a /b/etc/hostname && grep -q net-cam-a /b/etc/wpa_supplicant.conf && grep -q "# cam-a" /b/etc/raptor.conf'
ok "password is copied" '[ "$(grep ^root /a/etc/shadow | cut -d: -f2)" = "$(grep ^root /b/etc/shadow | cut -d: -f2)" ]'
ok "pairing and keys are its own" 'grep -q pair-cam-b /b/etc/homekit/store/A0.00 && grep -q key-cam-b /b/etc/dropbear/dropbear_ed25519_host_key && grep -q api-cam-b /b/etc/thingino-api.key'
ok "network addresses are its own" 'grep -q "02:00:00:00:01:0b" /b/etc/thingino.user.json && grep -q "02:00:00:00:00:0b" /b/etc/thingino.user.json && ! grep -q ":0a" /b/etc/thingino.user.json'

echo "== files that must be refused"
refuse() { ok "$1" '! run b "wisecam-backup restore /tmp/bad" >/dev/null 2>&1 && [ "$(state b)" = "$s" ]'; }
s=$(state b); mkdir -p /m && cd /m
gzip -dc /a/tmp/x >good.tar; mkdir g && tar xf good.tar -C g
pack() { (cd g && tar cf - wisecam-backup "$@") | gzip >/b/tmp/bad; }
echo junk >/b/tmp/bad; refuse "not a backup"
head -c 900 /a/tmp/x >/b/tmp/bad; refuse "cut short"
echo evil >g/evil; pack evil; refuse "a file outside the list"
mkdir -p g/etc/init.d; echo evil >g/etc/init.d/S99evil; pack etc/init.d/S99evil; refuse "a start script"
rm g/etc/hostname; ln -s /etc/shadow g/etc/hostname; pack etc/hostname; refuse "a link"
odd() { python3 -I -c '
import tarfile,sys,io
t=tarfile.open("/b/tmp/bad","w:gz",format=tarfile.USTAR_FORMAT); d=open("/m/g/wisecam-backup","rb").read()
def f(n,b=b"x\n",**k):
    i=tarfile.TarInfo(n); i.size=len(b); [setattr(i,a,v) for a,v in k.items()]; t.addfile(i,io.BytesIO(b))
f("wisecam-backup",d)
k=sys.argv[1]
if k=="hard": f("etc/TZ"); f("etc/hostname",b"",type=tarfile.LNKTYPE,linkname="etc/TZ")
if k=="climb": f("etc/homekit/store/../../hostname")
if k=="slash": f("/etc/hostname")
if k=="folder": f("etc/homekit/store/x",b"",type=tarfile.DIRTYPE)
if k=="plain": f("etc/TZ",b"UTC0\n")
t.close()' $1; }
odd hard; refuse "a hard link"
odd climb; refuse "a path that climbs out"
odd slash; run b "wisecam-backup check /tmp/bad" >/dev/null 2>&1; ok "a full path never reaches the real file" '[ "$(state b)" = "$s" ]'
odd folder; refuse "a folder"
odd plain; ok "but a plain one made the same way is fine" 'run b "wisecam-backup check /tmp/bad" >/dev/null'
rm -f g/etc/hostname; head -c 2000000 /dev/zero >g/etc/hostname; pack etc/hostname; refuse "one that unpacks too large"
echo x >g/etc/hostname; sed -i 's/^format=1/format=2/' g/wisecam-backup; pack etc/hostname; refuse "one from a newer version"
[ ! -e /b/evil ] && [ ! -e /evil ] || { echo "FAIL something escaped"; bad=1; }

echo "== SD card"
ok "says there is no card" '[ "$(run a "wisecam-backup list")" = "{\"card\":false,\"backups\":[]}" ]'
ok "won't save without one" '! run a "wisecam-backup save" 2>/dev/null'
dd if=/dev/zero of=/card.img bs=1M count=40 2>/dev/null; mkfs.vfat /card.img >/dev/null 2>&1
for c in a b; do mkdir -p /$c/mnt/mmcblk0p1; done
mount -o loop /card.img /a/mnt/mmcblk0p1; mount -o bind /a/mnt/mmcblk0p1 /b/mnt/mmcblk0p1
# The loop device has another name than a real card, so give the tool a list to read
for c in a b; do sed -i 's#/proc/mounts#/tmp/mounts#' /$c/usr/sbin/wisecam-backup; echo "/dev/mmcblk0p1 /mnt/mmcblk0p1 vfat rw 0 0" >/$c/tmp/mounts; done
run a 'wisecam-backup save'; echo cam-b >/b/etc/hostname; run b 'wisecam-backup save'
cp /a/tmp/x "/a/mnt/mmcblk0p1/from my mac.wiser"; cp /a/tmp/x /a/mnt/mmcblk0p1/mac.wiser; echo junk >/a/mnt/mmcblk0p1/junk.wiser
j=$(run a 'wisecam-backup list'); echo "     $j"
ok "lists each camera's backup and copied files, not junk" '[ "$(echo "$j" | grep -o "\"file\"" | wc -l)" = 3 ] && ! echo "$j" | grep -q junk'
ok "marks only its own" '[ "$(echo "$j" | grep -o "\"same\":true" | wc -l)" = 2 ]'
ok "the list is valid JSON" 'echo "$j" >/a/tmp/j.json && run a "jct /tmp/j.json get card" | grep -q true'

echo "== web requests"
r=$(cgi a full GET "" download </dev/null | head -8 | tr -d "\000" 2>/dev/null); ok "logged in: download works" 'echo "$r" | grep -q "filename=\"cam-a-"'
r=$(cgi a portal GET "" download </dev/null); ok "first setup: no download" 'echo "$r" | grep -q "403 Forbidden"'
r=$(say save | cgi a portal POST application/json ""); ok "first setup: no saving" 'echo "$r" | grep -q "403 Forbidden"'
r=$(say restore /etc/shadow | cgi a portal POST application/json ""); ok "won't restore a path that isn't a listed backup" 'echo "$r" | grep -q "no longer there"'
r=$(say restore upload | cgi a portal POST text/plain ""); ok "refuses the type another web page could send" 'echo "$r" | grep -q "400 Bad"'
r=$(echo junk | cgi a portal POST application/x-wisecam ""); ok "refuses a junk upload" 'echo "$r" | grep -q "422" && [ ! -e /a/tmp/wisecam-upload ]'
r=$(cgi a portal POST application/x-wisecam "" </a/tmp/x); ok "accepts an upload" 'echo "$r" | grep -q "\"name\":\"cam-a\""'
echo lost >/a/etc/hostname
r=$(say restore upload | cgi a portal POST application/json ""); ok "restores it and restarts" 'echo "$r" | grep -q restarting && grep -q cam-a /a/etc/hostname && sleep 5 && grep -q reboot /a/tmp/reboot.log'
echo "== a crafted file sent to first setup, which has no login"
rm -rf /m/h && mkdir /m/h && gzip -dc /a/tmp/x | tar x -C /m/h; mkdir -p /m/h/etc/cron/crontabs /m/h/etc/default /m/h/root/.ssh
echo "* * * * * evil" >/m/h/etc/cron/crontabs/root; echo "evil" >/m/h/etc/default/rhkd; echo "ssh-rsa evil" >/m/h/root/.ssh/authorized_keys
printf '{"webui":{"auth_bypass_ips":"10."},"eth":{"mac":"02:00:00:00:00:0a"},"wlan":{"mac":"02:00:00:00:01:0a"}}' >/m/h/etc/thingino.user.json
(cd /m/h && tar cf - wisecam-backup $(find . -type f | sed "s/^..//" | grep -vx wisecam-backup)) | gzip >/m/crafted
evil() { grep -q evil /a/etc/cron/crontabs/root || grep -qs evil /a/etc/default/rhkd || grep -qs evil /a/root/.ssh/authorized_keys || grep -q bypass /a/etc/thingino.user.json; }
send() { cgi a $1 POST application/x-wisecam "" </m/crafted >/dev/null; say restore upload | cgi a $1 POST application/json ""; }
r=$(send portal); ok "no commands, SSH key or login bypass get in" 'echo "$r" | grep -q restarting && ! evil'
r=$(send full); ok "after a login, the owner's own ones are restored" 'echo "$r" | grep -q restarting && evil'
echo lost >/a/etc/hostname; f=$(echo "$j" | grep -o "/mnt/[^\"]*cam-a[^\"]*" | head -1)
r=$(say restore "$f" | cgi a portal POST application/json ""); ok "restores from the card" 'echo "$r" | grep -q restarting && grep -q cam-a /a/etc/hostname'
ok "leaves nothing behind in memory" '! ls /a/tmp /b/tmp | grep -q "wisecam-backup\.\|wisecam-upload"'
for c in a b; do umount /$c/mnt/mmcblk0p1 /$c/rom /$c/proc /$c/dev /$c/tmp /$c/run 2>/dev/null; done
exit $bad
