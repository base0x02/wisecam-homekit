# WiseCam HomeKit: features

Private, LAN-only HomeKit firmware for the Wyze Cam V2 (WYZEC2BK). It is built on
[Thingino](https://github.com/themactep/thingino-firmware) and
[thingino-homekit](https://github.com/Small6oy/thingino-homekit), with an extra layer that keeps
the camera off the internet.

**Status key**

- ✅ Seen working on a real camera (build 7 plus the fixes in build 10, 26 December 2026)
- 🔧 Checked in the firmware files or in an emulated copy of the camera only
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
| Encrypted HomeKit | Pairing needs the camera's own setup code. Control and media are encrypted by HomeKit | ✅ |
| HTTPS and SSH | Certificates and SSH keys are created on the camera, not shared between cameras | 🔧 |

## A simple web page

New in build 12. The everyday settings are on one page, and everything else is under **Advanced settings**.

| Feature | What it means | Status |
|---|---|---|
| One page for everyday settings | Apple Home, name, Wi-Fi, password, picture, night vision, sound and time zone. Each row shows its current value | 🔧 |
| Light | About 25 KB in place of about 500 KB, with no outside fonts or scripts | 🔧 |
| Picture check | Takes a still picture, so you can see what night vision and turning the picture change. Works with live preview off | 🔧 |
| Light and dark | Follows your phone or computer | 🔧 |
| Asks first | Unpairing, restarting, changing Wi-Fi, stopping sound, turning on SSH and turning off the web page wait for your answer | 🔧 |
| Safe saving | Each change writes only its own setting, and never the temporary picture quality HomeKit asks for | 🔧 |
| New password, new logins | Changing the password logs out every other browser | 🔧 |

- The username is always `root`.
- The camera's name can have letters, digits and hyphens. A name you gave it in the Home app stays.
- The detailed pages behind Advanced settings still look like Thingino's. Change them while nobody is
  watching in the Home app: they can store a temporary, lower picture quality.

## Only HomeKit, unless you say otherwise

The switches are on the **Advanced settings** page.

| Service | Default | Status |
|---|---|---|
| HomeKit | Always on | ✅ |
| This web page | On, because it holds the switches. Can be turned off | 🔧 |
| Live preview in the web page | Off | 🔧 |
| RTSP video for other apps | Off. When on, the page shows the address and password | 🔧 |
| ONVIF for recorders | Off, including its address on the web server. Turning it on turns on RTSP | 🔧 |
| SSH | Off | 🔧 |

- Choices take effect right away and stay after a restart. A factory reset goes back to HomeKit only.
- The camera only announces services that are on.
- With the web page off, hold SETUP for 5 seconds to get it back. This also resets Wi-Fi, but
  HomeKit stays paired.
- "Unpair" and "New setup code" on the HomeKit page now wait for your answer. Before build 11 they
  acted as soon as you tapped them.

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
| Browser preview | Live picture on the web page at about 4 frames a second. Starts by itself in Safari and Chrome once Live preview is on | ✅ |
| On-screen text | Time, camera name and uptime, all editable | ✅ |
| Night vision | Switches the infrared filter and lights as it gets dark | ✅ |
| SD card recording | Continuous or on motion, kept locally. Off by default | ⬜ |
| Timelapse | Recorded to the SD card. Off by default | ⬜ |

## Installing and going back

- **Installs from an SD card**, without opening the camera.
- **Guided card setup:** `./install.sh` suggests the SD card, asks before writing, and checks what it wrote.
- **Upgrades from an SD card** 🔧, new in build 12 and not tried on a camera yet. Settings and pairing are erased.
- **Backs up first:** the installer saves the original firmware to the card (`WYZE_BACKUP_…`).
- **Picks the right version:** it detects which of the two image sensors (JXF22 or JXF23) you have.
- **Known-good bootloader:** byte for byte the one the community installer uses.
- **Checked builds:** each build is made from a fixed Thingino version, then `firmware/verify.sh`
  inspects the finished images.
- **Numbered builds:** the version and build are stored on the camera in `/etc/wisecam-release`.

## Limits worth knowing

- **iCloud is optional, but it is still iCloud.** The camera only talks to your network. If you use
  remote viewing or Secure Video, your home hub sends that video through Apple.
- **Your network can still reach the web page.** Whoever has its password controls the camera
  completely, with or without SSH, so use a strong one.
- **LAN-only is a setting on the camera.** Anyone with the admin password could turn it off in
  `/etc/default/lan-only`. Blocking the camera at your router gives you a second barrier.
- **No automatic updates.** Don't use Thingino's own updates or images, because they would replace
  this build and its privacy settings.
- **Old kernel.** The chip's drivers need Linux 3.10, which is one more reason to keep the camera
  offline.
- **Internet notifications don't work.** The web page still lists services such as Telegram and
  Pushover, but the camera can't reach them.
- **2.4 GHz Wi-Fi only.**
