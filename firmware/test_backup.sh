#!/bin/bash
# Test backup and restore with the camera's own programs, in an emulated copy of
# a finished image. Needs Docker. Usage: ./test_backup.sh [image]
# The image can be an older build: the files from overlay/ are put on top.
set -euo pipefail
cd "$(dirname "$0")"
IMG=${1:-dist/thingino-wyze_cam2_t20x_jxf23_rtl8189ftv.bin}
T=$(mktemp -d); C=wisecam-test-$$
trap 'docker rm -f $C >/dev/null 2>&1; rm -rf "$T"' EXIT
python3 -I - "$IMG" "$T/r.sqsh" <<'P'
import sys
d=open(sys.argv[1],'rb').read()[0x200000:]
assert d[:4]==b'hsqs', 'no root file system'
open(sys.argv[2],'wb').write(d[:int.from_bytes(d[40:48],'little')])
P
docker run -d --name $C --privileged alpine sleep 3600 >/dev/null
docker exec $C apk add -q qemu-mipsel squashfs-tools python3
docker cp -q "$T/r.sqsh" $C:/r.sqsh; COPYFILE_DISABLE=1 tar cf - --exclude .DS_Store overlay | docker exec -i $C tar xf - -C /
docker cp -q test_backup_inside.sh $C:/t.sh
docker exec $C sh /t.sh
