# WiseCam HomeKit: features

Private, LAN-only HomeKit firmware for the Wyze Cam V2 (WYZEC2BK). It is built on
[Thingino](https://github.com/themactep/thingino-firmware) and
[thingino-homekit](https://github.com/Small6oy/thingino-homekit), with an extra layer that keeps
the camera off the internet.

**Status key**

- ✅ Seen working on a real camera (build 7 plus the fixes in build 10, 26 December 2026)
- 🔧 Checked in the firmware files or in a test environment only
- ⬜ Included, not tried yet

## Privacy

| Feature | What it means | Status |
|---|---|---|
| No route to the internet | The camera never sets a default route, so it can only reach your own subnet | ✅ |
| No DNS | It can't look up internet names. DNS servers from your router or the settings page are ignored | ✅ |
| No public IPv6 address | IPv6 router announcements are ignored and the IPv6 address client is off | ✅ |
| Local clock | Time comes from your router or the time server it names, never a public one | ✅ |
| No Wyze software | The Wyze programs are gone, and no account is needed | 🔧 |
| No outside web content | The web page loads its fonts, styles and scripts from the camera itself | 🔧 |
| No remote-access extras | VPN, WebRTC, WebTorrent sharing, RTMP, SRT and MQTT programs are left out of the build | 🔧 |
| Privacy mode | Covers the video from the web page, and can be set to start at boot | ⬜ |

## Security

| Feature | What it means | Status |
|---|---|---|
| Your own admin password | Chosen during setup. The stock firmware uses the same built-in root password on every camera | ✅ |
| Random stream password | 24 random characters, created on each camera at first boot in place of the default `thingino` | ✅ |
| Login required | Video, settings and ONVIF requests without a login are refused | ✅ |
| RTSP off | The usual open video port is closed unless you turn it on | ✅ |
| Encrypted HomeKit | Pairing needs the camera's own setup code. Control and media are encrypted by HomeKit | ✅ |
| HTTPS and SSH | Certificates and SSH keys are created on the camera, not shared between cameras | 🔧 |

## HomeKit

| Feature | What it means | Status |
|---|---|---|
| Native HomeKit | Adds straight to the Home app, with no Homebridge or other server | ✅ |
| Setup code and QR | On the camera's own HomeKit page | ✅ |
| Live view with sound | Quality adapts to what your device asks for | ✅ |
| Snapshots | Still pictures on the Home tile | ✅ |
| Motion sensor | Detected on the camera; can trigger Home automations | ✅ |
| Pairing survives a reboot | Stored in the camera's flash memory | ✅ |
| Two-way talk | Speak through the camera from the Home app | ⬜ |
| Night vision and on/off switches | Controlled from the Home app | ⬜ |
| HomeKit Secure Video | Motion clips with a few seconds from before the event. Needs a home hub and iCloud+ | ⬜ |

## Video and camera

| Feature | What it means | Status |
|---|---|---|
| Two video streams | 1080p and 360p, both H.264, set to 20 frames a second (about 18 measured at 1080p) | ✅ |
| Browser preview | Live picture on the web page at about 4 frames a second. Starts by itself in Safari and Chrome | ✅ |
| On-screen text | Time, camera name and uptime, all editable | ✅ |
| Night vision | Switches the infrared filter and lights as it gets dark | ✅ |
| SD card recording | Continuous or on motion, kept locally. Off by default | ⬜ |
| Timelapse | Recorded to the SD card. Off by default | ⬜ |
| ONVIF | Lets local recorders find and use the camera. Video for them also needs RTSP turned on | ⬜ |

## Installing and going back

- **Installs from an SD card**, without opening the camera.
- **Backs up first:** the installer saves the original firmware to the card (`WYZE_BACKUP_…`).
- **Picks the right version:** it detects which of the two image sensors (JXF22 or JXF23) you have.
- **Known-good bootloader:** byte for byte the one the community installer uses.
- **Checked builds:** each build is made from a fixed Thingino version, then `firmware/verify.sh`
  inspects the finished images.
- **Numbered builds:** the version and build are stored on the camera in `/etc/wisecam-release`.

## Limits worth knowing

- **iCloud is optional, but it is still iCloud.** The camera only talks to your network. If you use
  remote viewing or Secure Video, your home hub sends that video through Apple.
- **Your network can still reach the camera.** The web page and SSH are open to other devices on it,
  so use a strong password.
- **LAN-only is a setting on the camera.** Anyone with the admin password could turn it off in
  `/etc/default/lan-only`. Blocking the camera at your router gives you a second barrier.
- **No automatic updates.** Don't use Thingino's own updates or images, because they would replace
  this build and its privacy settings.
- **Old kernel.** The chip's drivers need Linux 3.10, which is one more reason to keep the camera
  offline.
- **Internet notifications don't work.** The web page still lists services such as Telegram and
  Pushover, but the camera can't reach them.
- **2.4 GHz Wi-Fi only.**
