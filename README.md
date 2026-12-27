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

> **Flashing (is unlikely to but) can brick a camera.** You use WiserCam at your own risk: see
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

You can format the SD card and use it for recordings after the firmware is installed. It doesn't require files on the SD card to boot afterwards. Format it on the camera, under **Advanced > SD card**: the installer only sets up 255 MB of it.

**Going back to Wyze:** rename that camera's `combined_backup.bin` to `autoupdate-full.bin`, put it
alone on an SD card, insert it and power on.


## Upgrade (camera already runs WiserCam)

1. Back up your configuration, under Advanced > Backup and restore.
2. Download the file ending in upgrade.bin from Releases.
3. Open Advanced > Upgrade, choose the file, and keep the camera plugged in until it's done.

Build 16 or older:

1. Back up your configuration to an SD card, under Advanced > Backup and restore.
2. Copy the .bin file for your sensor (jxf22 or jxf23) from Releases to the same card
   and rename it to autoupdate-full.bin. SENSOR_VER in your WYZE_BACKUP folder says which one you have.
3. Unplug the camera, insert the card and plug it back in. Don't press SETUP. Wait 4 minutes.
4. Join the camera's Wi-Fi network and restore your configuration during setup.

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
