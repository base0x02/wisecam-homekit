# WiseCam HomeKit

Private, LAN-only HomeKit firmware for the end-of-life Wyze Cam V2 (WYZEC2BK). The camera adds
straight to Apple's Home app and has no route to the internet.

It is a configuration and patch layer on top of
[Thingino](https://github.com/themactep/thingino-firmware) (commit `285f79df`), with HomeKit from
[thingino-homekit](https://github.com/Small6oy/thingino-homekit) and the SD card installer from
[thingino-installers](https://github.com/wltechblog/thingino-installers).

- [FEATURES.md](FEATURES.md): features, privacy and security, and what has been tested
- [FINDINGS.md](FINDINGS.md): what the stock Wyze firmware contains and contacts

> **Flashing can brick a camera.** This has been tried on one camera, with the JXF23 image sensor.
> The JXF22 version is built and checked, but has not been run. Not affiliated with Wyze or Apple.

## Build

You need Docker, `python3`, `curl`, `unzip` and `unsquashfs` (Homebrew: `squashfs`). The scripts
are written for macOS.

```
firmware/get-installer.sh   # once: fetches and checks the SD card installer
firmware/build.sh           # builds both sensor versions, checks them, makes the SD card image
```

The result is `firmware/dist/wisecam-homekit-<version>-build<n>-sd.img`. Each run raises
`firmware/BUILD_NUMBER`.

## Install

```
./install.sh
```

It asks whether the camera still runs Wyze's firmware or already runs WiseCam, suggests an SD card,
asks you to confirm it, writes the files, checks them and ejects the card. macOS only.

### First install (camera still runs Wyze's firmware)

`./install.sh initial` needs a card of 512 MB or more and **erases it**.

1. With the camera unplugged, insert the card. Hold SETUP while plugging in the power, and let go
   when the light turns blue.
2. Wait 4 minutes, join the camera's own Wi-Fi network and open `http://172.16.0.1`. Set your
   Wi-Fi and a strong password.
3. **Copy the `WYZE_BACKUP_…` folder off the card and keep it.** It is your way back, and it is
   unique to that camera. `install.sh` also saves it to `backups/` when it next uses that card.
4. Open the camera's web page. Open **Apple Home** there for the code to add it in the Home app.
5. Everything except HomeKit and the web page is off. Turn on live preview, RTSP, ONVIF or SSH
   under **Advanced settings** if you need them.

### Upgrade (camera already runs WiseCam)

`./install.sh upgrade` adds one file, `autoupdate-full.bin`, and keeps the other files on the card.
It needs to know the image sensor, `jxf22` or `jxf23`, and suggests it from a backup on the card.

1. Unplug the camera, insert the card and plug it in. No button needed.
2. Wait 4 minutes, take the card out and set the camera up again.

This erases every setting, including Wi-Fi, passwords and the HomeKit pairing. The bootloader
checks for this file at every start and marks the card when it is done, so it runs only once.

**Not tried on a camera yet.** Builds before 12 don't tell the bootloader to switch on power to the
card slot, so they may ignore the card. In that case the camera starts as before, unchanged.

Don't run Thingino's own update afterwards. It would replace this build and its privacy settings.

**Going back to Wyze:** rename that camera's `combined_backup.bin` to `autoupdate-full.bin`, put it
alone on an SD card, insert it and power on.

## What's in `firmware/`

| File | Purpose |
|---|---|
| `local.fragment`, `raptor.config`, `local.uenv.txt` | Which programs are built in, the video settings, and power for the SD card slot at start |
| `thingino-lan-only.patch` | Changes to Thingino's network scripts and web pages |
| `overlay/` | LAN-only settings, the random stream password, the web pages, the everyday settings (`wisecam-settings`) and the service switches (`wisecam-services`) |
| `verify.sh`, `check_env.py` | Checks on the finished images |
| `set_bootloader.py`, `make_sd_image.py` | Assemble the image and the SD card file |
