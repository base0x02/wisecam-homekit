#!/bin/bash
# Fetch the community SD installer this build is based on and take the two
# bootloaders out of it. Run once before build.sh. Everything is hash-checked.
set -euo pipefail
cd "$(dirname "$0")/installer"
URL=https://raw.githubusercontent.com/wltechblog/thingino-installers/2a48818d6304c4bae4e14b59119333ec802813d5/wyze-cam-2/wyze-cam-2-sd.zip
SHA256=1670abeb6b35fc1dce15a83dca0593d0cbb9a23e105fca0e25dac099ffb31170
[ -f sd.zip ] || curl -fL --retry 3 -o sd.zip "$URL"
echo "$SHA256  sd.zip" | shasum -a 256 -c
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
unzip -q -o sd.zip sd.img -d "$T"
python3 -I ../extract_bootloaders.py "$T/sd.img" .
shasum -a 256 -c bootloader.sha256
