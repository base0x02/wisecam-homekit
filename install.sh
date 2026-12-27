#!/bin/bash
# Put WiserCam on an SD card, for a camera that still runs Wyze's firmware (install)
# or one that already runs WiserCam (upgrade). macOS only.
#
#   ./install.sh            asks everything
#   ./install.sh upgrade    adds the update file; other files on the card stay
#   ./install.sh initial    writes the installer; erases the whole card
set -euo pipefail
cd "$(dirname "$0")"
DIST=firmware/dist
MODE=${1:-}
TEST_DISK=${WISECAM_TEST_DISK:-}   # for testing only: a disk image such as disk9

die() { printf '\n%s\n' "$*" >&2; exit 1; }
ask() { local a; read -r -p "$1" a || die "No answer. Nothing more was done."; printf '%s' "$a"; }
yes_no() { case "$(ask "$1 [y/N] ")" in y|Y|yes|Yes|YES) return 0;; *) return 1;; esac; }
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
check_sum() { # the file must match the checksum written at build time
  local want; want=$(awk -v f="$(basename "$1")" '{n=$2; sub(/^\.\//,"",n)} n==f {print $1}' "$DIST/SHA256SUMS")
  [ -n "$want" ] && [ "$(sha "$1")" = "$want" ] || die "$1 does not match its checksum. Build it again."
}

# One line per suitable card: disk|bytes|size|protocol|scheme|s1 type|s1 mount point|s1 name
cards() {
  python3 -I - "$TEST_DISK" <<'PY'
import plistlib, subprocess, sys
def du(*a):
    r = subprocess.run(['diskutil', *a], capture_output=True)
    return plistlib.loads(r.stdout) if r.returncode == 0 else {}
test = sys.argv[1]
rows = []
for d in du('list', '-plist').get('AllDisksAndPartitions', []):
    n = d['DeviceIdentifier']; i = du('info', '-plist', n)
    if test:
        if n != test or i.get('BusProtocol') != 'Disk Image': continue
    elif not i.get('RemovableMedia') or i.get('VirtualOrPhysical') == 'Virtual' or i.get('BusProtocol') == 'Disk Image':
        continue
    if not i.get('TotalSize') or not i.get('WritableMedia', True): continue
    p = du('info', '-plist', n + 's1')
    size = i['TotalSize']
    rows.append((i.get('BusProtocol') != 'Secure Digital', [n, size, '%.1f GB' % (size / 1e9), i.get('BusProtocol', '?'),
        d.get('Content', '') or '-', p.get('FilesystemUserVisibleName') or p.get('FilesystemName') or '-',
        p.get('MountPoint') or '-', p.get('VolumeName') or 'no name']))
for _, r in sorted(rows, key=lambda r: r[0]):
    print('|'.join(str(x).replace('|', '_') for x in r))
PY
}

choose_card() {
  local list n i line
  list=$(cards)
  [ -n "$list" ] || die "No SD card found. Insert one and run this again."
  n=$(printf '%s\n' "$list" | wc -l | tr -d ' ')
  printf '\nSD cards:\n'; i=0
  while IFS='|' read -r d _ s p _ f m v; do
    i=$((i + 1)); printf '  %d) "%s"  %s, %s, %s, /dev/%s%s\n' "$i" "$v" "$s" "$p" "$f" "$d" "$([ "$i" = 1 ] && echo '   <- suggested')"
  done <<<"$list"
  i=1
  if [ "$n" -gt 1 ]; then i=$(ask "Which card? [1] "); i=${i:-1}; fi
  case "$i" in ''|*[!0-9]*) die "Not a number from the list.";; esac
  [ "$i" -ge 1 ] && [ "$i" -le "$n" ] || die "Not a number from the list."
  CARD=$(printf '%s\n' "$list" | sed -n "${i}p")
  IFS='|' read -r DISK _ SIZE _ SCHEME FS MOUNT NAME <<<"$CARD"
}

# Settings saved by WiserCam itself. The card may be erased, so keep a copy of these too.
save_settings() {
  local f to
  [ "$MOUNT" != - ] || return 0
  for f in "$MOUNT"/WISER_BACKUP/*.wiser "$MOUNT"/*.wiser; do
    [ -f "$f" ] || continue
    to="backups/settings/$(date -r "$f" +%Y-%m-%d)-$(sha "$f" | cut -c1-8)-$(basename "$f")"
    [ ! -e "$to" ] || continue
    echo "Saving a copy of the settings backup to $to"
    (umask 077; mkdir -p backups/settings && cat "$f" > "$to") && [ "$(sha "$f")" = "$(sha "$to")" ] ||
      die "Could not copy the settings backup. Nothing was written to the card."
  done
}

same_card() { cards | grep -qxF "$CARD" || die "The card changed while waiting. Nothing was written. Run this again."; }

# A camera's Wyze backup is unique and the only way back, so keep a copy on this Mac.
save_backups() {
  local b to
  [ "$MOUNT" != - ] || return 0
  for b in "$MOUNT"/WYZE_BACKUP_*; do
    [ -d "$b" ] || continue
    to="backups/$(basename "$b")"
    if [ ! -e "$to" ]; then
      echo "Saving this camera's Wyze backup to $to"
      mkdir -p backups; cp -RX "$b" "$to" || die "Could not copy the backup. Nothing was written to the card."
    fi
    diff -rq "$b" "$to" >/dev/null || die "$to differs from the backup on the card. Move one of them away first."
  done
}

format_card() {
  same_card; save_backups; save_settings
  diskutil eraseDisk FAT32 WISER MBRFormat "/dev/$DISK" >/dev/null || die "Could not format the card."
  CARD=$(cards | grep "^$DISK|") || die "The card did not come back after formatting."
  IFS='|' read -r DISK _ SIZE _ SCHEME FS MOUNT NAME <<<"$CARD"
}

confirm_erase() {
  printf '\nThis ERASES EVERYTHING on "%s" (%s, /dev/%s).\n' "$NAME" "$SIZE" "$DISK"
  [ "$(ask 'Type erase to go on: ')" = erase ] || die "Stopped. The card was not changed."
}

choose_sensor() {
  local found="" f a
  for f in "$MOUNT"/WYZE_BACKUP_*/SENSOR_VER; do
    [ -f "$f" ] || continue
    a=$(grep -oE 'jxf2[23]' "$f" | head -1 || true)
    if [ -n "$found" ] && [ "$a" != "$found" ]; then found=""; break; fi
    found=$a
  done
  echo; echo "Which image sensor does the camera have? The wrong one gives no picture."
  if [ -n "$found" ]; then
    echo "The backup on this card is from a camera with $found."
    a=$(ask "Sensor, jxf22 or jxf23 [$found]: "); SENSOR=${a:-$found}
  else
    echo "On its web page: Advanced settings, Information, os-release."
    SENSOR=$(ask "Sensor, jxf22 or jxf23: ")
  fi
  case "$SENSOR" in jxf22|jxf23) ;; *) die "Answer jxf22 or jxf23. Nothing was written.";; esac
}

upgrade() {
  local src out f
  choose_card
  if [ "$SCHEME" != FDisk_partition_scheme ] || [[ "$FS" != *FAT32* ]]; then
    printf '\nThe camera cannot read this card as it is (%s). It has to be formatted.\n' "$FS"
    confirm_erase; format_card
  fi
  if [ "$MOUNT" = - ]; then
    diskutil mount "/dev/${DISK}s1" >/dev/null || die "Could not open the card."
    CARD=$(cards | grep "^$DISK|"); IFS='|' read -r DISK _ SIZE _ SCHEME FS MOUNT NAME <<<"$CARD"
  fi
  choose_sensor
  src=$DIST/thingino-wyze_cam2_t20x_${SENSOR}_rtl8189ftv.bin
  [ -f "$src" ] || die "$src is missing. Run firmware/build.sh first."
  check_sum "$src"
  for f in uEnv.txt boot.scr autoupdate-uboot.bin thingino_t20_kernel; do
    [ ! -e "$MOUNT/$f" ] || die "The card has a file named $f, which the camera would also act on. Remove it first."
  done
  cat <<TXT

Build $BUILD for $SENSOR goes on "$NAME" (/dev/$DISK). Other files on the card stay.
The upgrade erases the camera's Wi-Fi, password and Apple Home pairing.
TXT
  if [ -n "$(find "$MOUNT" -maxdepth 2 -name '*.wiser' ! -name '._*' 2>/dev/null)" ]; then
    echo "This card has a settings backup. From build 13, the camera offers to restore it during setup."
  else
    echo "To keep them, first save a backup on the camera's web page (from build 13): Advanced settings, Backup and restore."
  fi
  yes_no "Add the upgrade file to this card?" || die "Stopped. The card was not changed."
  same_card; save_backups; save_settings
  out="$MOUNT/autoupdate-full.bin"
  rm -f "$out" "$MOUNT/autoupdate-full.done"     # the .done mark makes the camera skip the file
  [ "$(df -k "$MOUNT" | awk 'NR==2 {print $4}')" -gt 17000 ] || die "The card needs 17 MB of free space."
  cp -X "$src" "$out" || { rm -f "$out"; die "Copying failed."; }
  # Read it back from the card itself, not from memory
  diskutil unmount "/dev/${DISK}s1" >/dev/null && diskutil mount "/dev/${DISK}s1" >/dev/null || die "Could not reopen the card to check it. Do not use it."
  MOUNT=$(cards | grep "^$DISK|" | cut -d'|' -f7); out="$MOUNT/autoupdate-full.bin"
  [ "$(sha "$out")" = "$(sha "$src")" ] || { rm -f "$out"; die "The copy on the card is damaged, so it was removed. Try another card."; }
  diskutil eject "/dev/$DISK" >/dev/null || echo "Eject the card before you take it out."
  cat <<TXT

Done. The copy was checked and the card is ready. (WiserCam build $BUILD, $SENSOR)

1. Unplug the camera, insert the card, plug the camera in. No button needed.
2. Do not unplug it for 4 minutes. The camera's own Wi-Fi network then appears.
3. Join that network and open http://172.16.0.1. Set it up again, or restore a backup (from build 13).
4. Take the card out. Without a backup, remove the old camera in the Home app and add it again.

If the camera simply starts as before, it did not read the card and nothing changed.
TXT
}

initial() {
  local img m t f bad n sudo=sudo
  img=$(ls "$DIST"/wiser-*-sd.img 2>/dev/null) || die "No SD card image in $DIST. Run firmware/build.sh first."
  [ "$(printf '%s\n' "$img" | wc -l | tr -d ' ')" = 1 ] || die "More than one SD card image in $DIST. Keep only one."
  check_sum "$img"
  choose_card
  [ "$(printf '%s' "$CARD" | cut -d'|' -f2)" -ge "$(stat -f %z "$img")" ] || die "The card is too small. Use 512 MB or more."
  confirm_erase
  same_card; save_backups; save_settings
  diskutil unmountDisk "/dev/$DISK" >/dev/null || die "The card is in use. Close what uses it and try again."
  if [ -w "/dev/r$DISK" ]; then sudo=; else echo "Writing needs your Mac password."; fi
  $sudo dd if="$img" of="/dev/r$DISK" bs=1m || die "Writing failed. Do not use this card."
  sync; sleep 2; diskutil mountDisk "/dev/$DISK" >/dev/null || die "Could not open the card to check it. Do not use it."
  m=$(cards | grep "^$DISK|" | cut -d'|' -f7)
  t=$(mktemp -d)
  hdiutil attach -quiet -readonly -nobrowse -imagekey diskimage-class=CRawDiskImage -mountroot "$t" "$img" || die "Could not open the image to check the card."
  bad=0; n=0
  for f in "$t"/*/*; do
    [ -f "$f" ] || continue
    n=$((n + 1)); cmp -s "$f" "$m/$(basename "$f")" || { echo "Damaged: $(basename "$f")"; bad=1; }
  done
  for f in "$t"/*; do hdiutil detach -quiet "$f" || true; done; rmdir "$t" 2>/dev/null || true
  [ "$bad" = 0 ] && [ "$n" -ge 4 ] || die "The card did not pass the check. Do not use it."
  diskutil eject "/dev/$DISK" >/dev/null || echo "Eject the card before you take it out."
  cat <<TXT

Done. The card was checked and is ready. (WiserCam build $BUILD, both sensors)

1. Unplug the camera and insert the card.
2. Hold SETUP while plugging in the power. Let go when the light turns blue.
3. Do not unplug it for 4 minutes. The camera's own Wi-Fi network then appears.
4. Join it, open http://172.16.0.1 and set it up.
5. Put the card back in this Mac and keep its WYZE_BACKUP_ folder. It is the only way back.
TXT
}

[ "$(uname)" = Darwin ] || die "This script needs macOS."
[ -f "$DIST/SHA256SUMS" ] || die "No finished build in $DIST. Run firmware/build.sh first."
BUILD=$(ls "$DIST" | sed -n 's/^wiser-.*-build\([0-9]*\)-sd\.img$/\1/p' | tail -1)
[ -n "$BUILD" ] || die "No finished build in $DIST. Run firmware/build.sh first."
if [ -z "$MODE" ]; then
  printf 'What does the camera run now?\n  1) Wyze firmware: first install, erases the card\n  2) WiserCam: upgrade\n'
  case "$(ask 'Choose 1 or 2: ')" in 1) MODE=initial;; 2) MODE=upgrade;; *) die "Choose 1 or 2.";; esac
fi
case "$MODE" in initial) initial;; upgrade) upgrade;; *) die "Use: ./install.sh [initial|upgrade]";; esac
