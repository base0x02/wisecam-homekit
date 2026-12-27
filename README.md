# WiserCam - A custom firmware for WyzeCam v2.

Private, LAN-only HomeKit firmware for the end-of-life Wyze Cam V2 (WYZEC2BK). The camera adds
straight to Apple's Home app and has no route to the internet. It removes all Wyze code and features and replaces them with features built on Thingio's firmware.

You can lockdown the camera now to have no external internet access, reduce all open ports and protocols, and securely use this camera without worry. Some AI was used in building this project. If you run into any bugs or issues please report them. 

## Install
Check for the latest image under Releases. 

1. Write the `.img` file to an SD card of 512 MB or more, for example with Raspberry Pi Imager
   ("Use custom", no customisation). This erases the card.
2. With the camera unplugged, insert the card. Hold SETUP while plugging in the power, and let go
   when the light turns blue.
3. Wait 3 to 4 minutes, join the camera's own Wi-Fi network and open `http://172.16.0.1`. Set your
   Wi-Fi and a strong password.
4. **Copy the `WYZE_BACKUP_…` folder off the card and keep it.** It is your way back, and it is
   unique to that camera.
5. Open the camera's web page and use the code on the HomeKit page to add it in the Home app.

Don't run Thingino's own update afterwards. It would replace this build and its privacy settings.

You can format the SD card and use it for recordings after the firmware is installed. It doesn't require files on the SD card to boot afterwards. 

**Going back to Wyze:** rename that camera's `combined_backup.bin` to `autoupdate-full.bin`, put it
alone on an SD card, insert it and power on.

## Development Notes:
I built this on MacOS using Docker. If you want to develop for this project, you will need Docker to make the images or create your own development environment. If you are just installing the firmware you wont need any of that. 

You need Docker, `python3`, `curl`, `unzip` and `unsquashfs` (Homebrew: `squashfs`). The scripts
are written for macOS.

```
firmware/get-installer.sh   # once: fetches and checks the SD card installer
firmware/build.sh           # builds both sensor versions, checks them, makes the SD card image
```

The result is `firmware/dist/wisecam-homekit-<version>-build<n>-sd.img`. Each run raises
`firmware/BUILD_NUMBER`.


### Modules used: 
[Thingino](https://github.com/themactep/thingino-firmware) (commit `285f79df`), with HomeKit from
[thingino-homekit](https://github.com/Small6oy/thingino-homekit) and the SD card installer from
[thingino-installers](https://github.com/wltechblog/thingino-installers).



### What's in `firmware/`

| File | Purpose |
|---|---|
| `local.fragment`, `raptor.config` | Which programs are built in, and the video settings |
| `thingino-lan-only.patch` | Changes to Thingino's network scripts and web pages |
| `overlay/` | LAN-only settings and the random stream password |
| `verify.sh`, `check_env.py` | Checks on the finished images |
| `set_bootloader.py`, `make_sd_image.py` | Assemble the image and the SD card file |
