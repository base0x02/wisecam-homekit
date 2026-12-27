#!/bin/bash
# Build the Wiser firmware for both Wyze Cam V2 sensor variants.
# Usage: ./build.sh            full build, increments BUILD_NUMBER
# Needs Docker. Sources live in the Docker volume "wisecam-build", because
# the build needs a case-sensitive file system. Downloaded sources are kept in
# "wisecam-downloads", so only the first build has to fetch them (about 4 GB).
set -euo pipefail
cd "$(dirname "$0")"
THINGINO_COMMIT=285f79df205dc06cb42c9b20ca0f80969f9ae00c
IMAGE=ghcr.io/themactep/thingino-builder-image:latest
JOBS=${JOBS:-8}
VERSION=$(cat VERSION)
BUILD=$(( $(cat BUILD_NUMBER) + 1 )); echo "$BUILD" > BUILD_NUMBER
echo "Wiser $VERSION (build $BUILD)"

docker run --rm -u 0 -v wisecam-build:/build "$IMAGE" chown 1000:1000 /build
# No date or container name in the kernel: when it did not change, neither do its bytes,
# and an upgrade can leave it alone.
docker run --rm -u 1000:1000 -e HOME=/build/home -e VERSION="$VERSION" -e BUILD="$BUILD" \
  -e COMMIT="$THINGINO_COMMIT" -e JOBS="$JOBS" \
  -e KBUILD_BUILD_VERSION=1 -e KBUILD_BUILD_USER=wisercam -e KBUILD_BUILD_HOST=build \
  -e KBUILD_BUILD_TIMESTAMP="Thu Jan  1 00:00:00 UTC 2026" \
  -v wisecam-build:/build -v wisecam-downloads:/home/ubuntu/dl -v "$PWD":/fw "$IMAGE" bash -c "$(cat <<'IN'
set -euo pipefail
mkdir -p "$HOME"; git config --global --add safe.directory '*'
if [ ! -d /build/thingino/.git ]; then
  git clone https://github.com/themactep/thingino-firmware /build/thingino
fi
cd /build/thingino
[ "$(git rev-parse HEAD)" = "$COMMIT" ] || { git fetch origin "$COMMIT"; git checkout -f "$COMMIT"; }
git submodule update --init --depth 1
git checkout -q -- overlay configs scripts Makefile.utils package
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
# Some packages bring their web page with their own download (HomeKit). Those get our look
# here, when all files are in place. The others are done already and stay as they are.
sed -i "s|^# Both locations above are Ingenic.*|python3 /fw/restyle.py /fw/brand \"\${TARGET_DIR}/var/www\"\n&|" scripts/rootfs_script.sh
grep -n 'restyle.py' scripts/rootfs_script.sh
# The last step: our name wherever people can read it, and no pages we leave out.
printf '%s\n' 'python3 /fw/finish.py /fw/brand "${TARGET_DIR}" || exit 1' >> scripts/rootfs_script.sh
name=$(cat /fw/brand/NAME)
for f in /fw/rhkd-patches/*.patch; do sed "s/{{name}}/$name/g" "$f" > "package/thingino-rhkd/$(basename "$f")"; done
sed -i "s/O=Thingino,/O=$name,/" package/mbedtls-certgen/files/mbedtls-certgen.c
grep -q "O=$name,OU=Camera" package/mbedtls-certgen/files/mbedtls-certgen.c
cp -R /fw/overlay/. overlay/
# Our recorder changes, applied by the build after Thingino's own patch.
cp /fw/raptor-patches/*.patch package/thingino-raptor/
# The brand and the page design, on Thingino's pages and ours, and the logo for the video.
python3 /fw/restyle.py /fw/brand package overlay
python3 /fw/make_osd.py /fw/brand/wordmark.svg package/thingino-logo/files
# Not used any more: the web font, and what the old first-setup page was made of.
rm package/thingino-webui/files/www/a/vendor/montserrat.css package/thingino-webui/files/www/a/vendor/fonts/montserrat-latin.woff2
for f in logo.svg portal.min.css portal.min.js; do : > "package/wifi/files/$f"; done
printf 'NAME="Wiser"\nVERSION="%s"\nBUILD="%s"\nTHINGINO_COMMIT="%s"\n' \
  "$VERSION" "$BUILD" "$COMMIT" > overlay/etc/wisecam-release
mkdir -p user/common; cp /fw/local.fragment user/common/local.fragment
cp /fw/local.uenv.txt user/common/local.uenv.txt
for s in jxf22 jxf23; do
  cam=wyze_cam2_t20x_${s}_rtl8189ftv
  cp /fw/raptor.config configs/cameras/$cam/raptor.config
  echo "=== building $cam"
  # Same flash layout as every build so far. Without these the system part grows with its
  # contents and moves the settings, and an upgrade that keeps them would erase them instead.
  WORKFLOW=1 CAMERA=$cam BR2_JLEVEL=$JOBS make cleanbuild KERNEL_PARTITION_KB=1600 ROOTFS_PARTITION_KB=5632 </dev/null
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
(cd dist && shasum -a 256 ./thingino-*.bin | tee SHA256SUMS)
for s in jxf22 jxf23; do ./verify.sh "dist/thingino-wyze_cam2_t20x_${s}_rtl8189ftv.bin" "$VERSION" "$BUILD" "$s"; done
OUT="dist/wiser-$VERSION-build$BUILD-sd.img"
python3 -I make_sd_image.py installer/sd.zip dist "$OUT"
UP="dist/wiser-$VERSION-build$BUILD-upgrade.bin"
python3 -I make_upgrade.py dist "$VERSION" "$BUILD" "$UP"
(cd dist && shasum -a 256 "$(basename "$OUT")" "$(basename "$UP")" >> SHA256SUMS)
