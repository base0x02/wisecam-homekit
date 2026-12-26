#!/bin/bash
# Build the WiseCam HomeKit firmware for both Wyze Cam V2 sensor variants.
# Usage: ./build.sh            full build, increments BUILD_NUMBER
# Needs Docker. Sources live in the Docker volume "wisecam-build", because
# the build needs a case-sensitive file system.
set -euo pipefail
cd "$(dirname "$0")"
THINGINO_COMMIT=285f79df205dc06cb42c9b20ca0f80969f9ae00c
IMAGE=ghcr.io/themactep/thingino-builder-image:latest
JOBS=${JOBS:-8}
VERSION=$(cat VERSION)
BUILD=$(( $(cat BUILD_NUMBER) + 1 )); echo "$BUILD" > BUILD_NUMBER
echo "WiseCam HomeKit $VERSION (build $BUILD)"

docker run --rm -u 0 -v wisecam-build:/build "$IMAGE" chown 1000:1000 /build
docker run --rm -u 1000:1000 -e HOME=/build/home -e VERSION="$VERSION" -e BUILD="$BUILD" \
  -e COMMIT="$THINGINO_COMMIT" -e JOBS="$JOBS" \
  -v wisecam-build:/build -v "$PWD":/fw "$IMAGE" bash -c "$(cat <<'IN'
set -euo pipefail
mkdir -p "$HOME"; git config --global --add safe.directory '*'
if [ ! -d /build/thingino/.git ]; then
  git clone https://github.com/themactep/thingino-firmware /build/thingino
fi
cd /build/thingino
[ "$(git rev-parse HEAD)" = "$COMMIT" ] || { git fetch origin "$COMMIT"; git checkout -f "$COMMIT"; }
git submodule update --init --depth 1
git checkout -q -- overlay configs scripts Makefile.utils package/thingino-kopt/files package/thingino-webui/files package/thingino-raptor
git clean -fdq overlay configs user
git apply /fw/thingino-lan-only.patch
# Bootloader: the 2013.07 U-Boot that stable Thingino ships on this camera, not the
# mainline release candidate. Makefile reads the first match, so change it at the source.
sed -i 's/^BR2_THINGINO_UBOOT_VERSION_2026_10=y$/BR2_THINGINO_UBOOT_VERSION_2013_07=y/' configs/fragments/core.fragment
grep -qx 'BR2_THINGINO_UBOOT_VERSION_2013_07=y' configs/fragments/core.fragment
# That bootloader keeps its settings in 32 KB, but the build packs 64 KB: the checksum would
# fail, and the first fw_setenv could leave the camera unable to boot. Fix both sides.
sed -i 's/mkenvimage -s $(UB_ENV_PARTITION_SIZE)/mkenvimage -s 0x8000/' Makefile.utils
grep -q 'mkenvimage -s 0x8000' Makefile.utils
sed -i "s|^# Both locations above are Ingenic.*|printf '/dev/mtd1 0x0 0x8000\\\\n' >\"\${TARGET_DIR}/etc/fw_env.config\"\n&|" scripts/rootfs_script.sh
grep -n 'mtd1 0x0 0x8000' scripts/rootfs_script.sh
cp -R /fw/overlay/. overlay/
printf 'NAME="WiseCam HomeKit"\nVERSION="%s"\nBUILD="%s"\nTHINGINO_COMMIT="%s"\n' \
  "$VERSION" "$BUILD" "$COMMIT" > overlay/etc/wisecam-release
mkdir -p user/common; cp /fw/local.fragment user/common/local.fragment
for s in jxf22 jxf23; do
  cam=wyze_cam2_t20x_${s}_rtl8189ftv
  cp /fw/raptor.config configs/cameras/$cam/raptor.config
  echo "=== building $cam"
  WORKFLOW=1 CAMERA=$cam BR2_JLEVEL=$JOBS make cleanbuild </dev/null
  img=output/master/$cam-3.10.14-uclibc/images/thingino-$cam.bin
  [ -f "$img" ] || { echo "no image for $cam"; exit 1; }
  mkdir -p /fw/dist; cp "$img" "/fw/dist/thingino-$cam.bin"; sync
  cmp "$img" "/fw/dist/thingino-$cam.bin"; echo "copied $cam"
done
IN
)"
for s in jxf22 jxf23; do
  f=dist/thingino-wyze_cam2_t20x_${s}_rtl8189ftv.bin
  for _ in $(seq 1 30); do [ -f "$f" ] && break; sleep 1; done
  [ -f "$f" ] || { echo "missing $f"; exit 1; }
done
(cd installer && shasum -a 256 -c bootloader.sha256)
for s in jxf22 jxf23; do
  python3 -I set_bootloader.py "dist/thingino-wyze_cam2_t20x_${s}_rtl8189ftv.bin" "installer/bootloader-$s.bin"
done
(cd dist && shasum -a 256 ./*.bin | tee SHA256SUMS)
for s in jxf22 jxf23; do ./verify.sh "dist/thingino-wyze_cam2_t20x_${s}_rtl8189ftv.bin" "$VERSION" "$BUILD" "$s"; done
OUT="dist/wisecam-homekit-$VERSION-build$BUILD-sd.img"
python3 -I make_sd_image.py installer/sd.zip dist "$OUT"
(cd dist && shasum -a 256 "$(basename "$OUT")" >> SHA256SUMS)
