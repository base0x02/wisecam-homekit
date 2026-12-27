<img src="firmware/brand/wordmark.svg" alt="Wiser" width="320">

*Security is Wyze, Privacy is even Wiser.*

# WiserCam - A custom firmware for WyzeCam v2.

Private, LAN-only HomeKit firmware for the end-of-life Wyze Cam V2 (WYZEC2BK). The camera adds
straight to Apple's Home app and has no route to the internet. It removes all Wyze code and features and replaces them with features built on Thingino's firmware.

You can lockdown the camera now to have no external internet access, reduce all open ports and protocols, and securely use this camera without worry. Some AI was used in building this project. If you run into any bugs or issues please report them. 

<table><tr>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/home-dark.png"><img src="docs/screenshots/home-light.png" alt="The settings page: Apple Home, name, Wi-Fi, picture, sound and recording"></picture></td>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/recordings-dark.png"><img src="docs/screenshots/recordings-light.png" alt="The recordings page: player, timeline and list"></picture></td>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/advanced-dark.png"><img src="docs/screenshots/advanced-light.png" alt="Advanced settings: a switch for each other service"></picture></td>
<td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/login-dark.png"><img src="docs/screenshots/login-light.png" alt="The login page"></picture></td>
</tr></table>

> **Flashing can brick a camera.** This runs on three cameras so far, all with the JXF23 image sensor.
> The JXF22 version is built and checked, but has not been run. You use WiserCam at your own risk: see
> [Disclaimer](#disclaimer).

## Install
Get the latest image under [Releases](https://github.com/base0x02/wisercam/releases).

1. Write the `.img` file to an SD card of 512 MB or more, for example with Raspberry Pi Imager
   ("Use custom", no customisation). This erases the card.
2. With the camera unplugged, insert the card. Hold SETUP while plugging in the power, and let go
   when the light turns blue.
3. Wait 3 to 4 minutes, join the camera's own Wi-Fi network and open `http://172.16.0.1`. Set your
   Wi-Fi and a strong password.
4. **Copy the `WYZE_BACKUP_…` folder off the card and keep it.** It is your way back, and it is
   unique to that camera.
5. Open the camera's web page. Open **Apple Home** there for the code to add it in the Home app.
6. Everything except HomeKit and the web page is off. Turn on live preview, RTSP, ONVIF or SSH under
   **Advanced** if you need them.

Don't run Thingino's own update afterwards. It would replace this build and its privacy settings.

You can format the SD card and use it for recordings after the firmware is installed. It doesn't require files on the SD card to boot afterwards. Format it on the camera, under **Advanced > SD card**: the installer only sets up 255 MB of it.

**Going back to Wyze:** rename that camera's `combined_backup.bin` to `autoupdate-full.bin`, put it
alone on an SD card, insert it and power on.

## Upgrade (camera already runs WiserCam)

Copy the `.bin` file for your camera's image sensor, `jxf22` or `jxf23`, from Releases to an SD card and
name it `autoupdate-full.bin`. The file `SENSOR_VER` in your `WYZE_BACKUP_…` folder says which sensor you
have. The wrong one gives no picture.

1. Unplug the camera, insert the card and plug it in. No button needed.
2. Wait 4 minutes, take the card out and set the camera up again.

This erases every setting, including Wi-Fi, passwords and the HomeKit pairing. To keep them, save a
backup to the same card first (see below); first setup then offers to restore it. The bootloader
checks for this file at every start and marks the card when it is done, so it runs only once.

**Not tried on a camera yet.** Builds before 12 don't tell the bootloader to switch on power to the
card slot, so they may ignore the card. In that case the camera starts as before, unchanged.

## Backup and restore

Open **Advanced settings**, then **Backup and restore**. You can download your settings as a file, or
save them to an SD card in the camera. To put them back, use the same page. During first setup, the
camera looks for backups on the SD card and offers them. Restoring from a file works there too, on
the encrypted address `https://172.16.0.1`.

- On the camera that made it, a backup brings everything back, including the Apple Home pairing.
- On another camera, it copies the name, Wi-Fi, password and settings. The pairing, network address
  and keys are left out, so two cameras never share them.
- **Backups aren't encrypted.** They hold the Wi-Fi key, the password hash and the HomeKit keys.

## Recording to an SD card

Open **Recordings**. Choose **When something moves** or **All the time**, and watch, download or
delete what was recorded on the same page. The oldest recordings are deleted when the card gets full.
Recordings aren't encrypted: whoever takes the card can watch them.

## Development Notes:
I built this on MacOS using Docker. If you want to develop for this project, you will need Docker to make the images or create your own development environment. If you are just installing the firmware you wont need any of that. 

You need Docker, `python3`, `curl`, `unzip` and `unsquashfs` (Homebrew: `squashfs`). The scripts
are written for macOS.

```
firmware/get-installer.sh   # once: fetches and checks the SD card installer
firmware/build.sh           # builds both sensor versions, checks them, makes the SD card image
```

The result is `firmware/dist/wiser-<version>-build<n>-sd.img`. Each run raises
`firmware/BUILD_NUMBER`. The first build downloads about 4 GB of sources and keeps them for the next ones.

`./install.sh` puts your build on an SD card: it suggests the card, asks before writing and checks what it
wrote. `firmware/test_backup.sh` tests backup and restore in an emulated camera.

The name, wordmark and colours are in [`firmware/brand/`](firmware/brand/README.md). Programs and folders
inside the camera are still called `wisecam`, the project's first name.

### Modules used: 
[Thingino](https://github.com/themactep/thingino-firmware) (commit `285f79df`), with HomeKit from
[thingino-homekit](https://github.com/Small6oy/thingino-homekit) and the SD card installer from
[thingino-installers](https://github.com/wltechblog/thingino-installers).

### What's in `firmware/`

| File | Purpose |
|---|---|
| `local.fragment`, `raptor.config`, `local.uenv.txt` | Which programs are built in, the video settings, and power for the SD card slot at start |
| `thingino-lan-only.patch` | Changes to Thingino's network scripts and web pages |
| `overlay/` | LAN-only settings, the random stream password, the web pages, the everyday settings (`wisecam-settings`), the service switches (`wisecam-services`), and backup and restore (`wisecam-backup`) |
| `verify.sh`, `check_env.py` | Checks on the finished images |
| `test_backup.sh`, `test_backup_inside.sh` | Tests backup and restore in an emulated camera |
| `restyle.py`, `finish.py`, `make_osd.py` | Put the Wiser look and name on all pages, take out the ones not included, and draw the logo for the video |
| `raptor-patches/`, `rhkd-patches/` | Changes to the recorder and the HomeKit program |
| `set_bootloader.py`, `make_sd_image.py` | Assemble the image and the SD card file |

## License

WiserCam is free software under the [GNU General Public License, version 3](LICENSE). It is built on other
open source projects, which keep their own licenses. The main ones are Thingino (MIT, see
[`firmware/LICENSE-thingino.txt`](firmware/LICENSE-thingino.txt)), Raptor and thingino-homekit (GPL-3.0). The
camera's **About** page lists them all. The finished image also contains a video library from the chip's
maker, Ingenic, which isn't open source.

## Disclaimer

WiserCam comes without any warranty. Installing it replaces your camera's original software and can make the
camera unusable. You do this at your own risk. The author isn't responsible for any damage to your hardware,
loss of data or other problems.

WiserCam is an independent project. It isn't made, approved or supported by Wyze or Apple. Wyze and Wyze Cam
are trademarks of Wyze Labs. Apple, HomeKit and Apple Home are trademarks of Apple.

Parts of WiserCam were developed with AI.
