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

1. Write the `.img` file to an SD card of 512 MB or more, for example with Raspberry Pi Imager
   ("Use custom", no customisation). This erases the card.
2. With the camera unplugged, insert the card. Hold SETUP while plugging in the power, and let go
   when the light turns blue.
3. Wait 3 to 4 minutes, join the camera's own Wi-Fi network and open `http://172.16.0.1`. Set your
   Wi-Fi and a strong password.
4. **Copy the `WYZE_BACKUP_…` folder off the card and keep it.** It is your way back, and it is
   unique to that camera.
5. Open the camera's web page. Open **Apple Home** there for the code to add it in the Home app.
6. Everything except HomeKit and the web page is off. Turn on live preview, RTSP, ONVIF or SSH
   under **Advanced settings** if you need them.

### Updating a camera that already runs WiseCam

The `.img` file is only for cameras that still run Wyze's firmware. To update a WiseCam:

1. See which sensor it has: open Information → Info: os-release, and look for `jxf22` or `jxf23`.
2. Format an SD card as MS-DOS (FAT32) with a Master Boot Record. Copy
   `firmware/dist/thingino-wyze_cam2_t20x_<sensor>_rtl8189ftv.bin` to it as `autoupdate-full.bin`.
   Put nothing else on the card.
3. Remove the camera from the Home app. Unplug the camera, insert the card and plug it in.
4. After about 3 minutes, set it up again from step 3 above, without the backup.

This erases every setting, including Wi-Fi, passwords and the HomeKit pairing. The route is in the
bootloader's source, but has not been tried on a WiseCam yet.

Don't run Thingino's own update afterwards. It would replace this build and its privacy settings.

**Going back to Wyze:** rename that camera's `combined_backup.bin` to `autoupdate-full.bin`, put it
alone on an SD card, insert it and power on.

## What's in `firmware/`

| File | Purpose |
|---|---|
| `local.fragment`, `raptor.config` | Which programs are built in, and the video settings |
| `thingino-lan-only.patch` | Changes to Thingino's network scripts and web pages |
| `overlay/` | LAN-only settings, the random stream password, the web pages, the everyday settings (`wisecam-settings`) and the service switches (`wisecam-services`) |
| `verify.sh`, `check_env.py` | Checks on the finished images |
| `set_bootloader.py`, `make_sd_image.py` | Assemble the image and the SD card file |
