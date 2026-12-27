# WiserCam: features

Private, LAN-only HomeKit firmware for the Wyze Cam V2 (WYZEC2BK). It is built from portions of
[Thingino](https://github.com/themactep/thingino-firmware) and
[thingino-homekit](https://github.com/Small6oy/thingino-homekit), with an extra layer that keeps
the camera off the internet. The original firmware was inspected to understand how the camera functions. All WYZE software and cloud connectivity has been removed.

## Privacy

| Feature | What it means |
|---|---|
| No route to the internet | The camera never sets a default route, so it can only reach your own subnet. |
| No DNS | The camera uses no DNS servers, so it can't look up internet names. Any you enter in settings are ignored. |
| No public IPv6 address | By default, IPv6 router announcements are ignored and the IPv6 address client is off. |
| Local clock | Time comes from your router or the time server it names, never a public one. |
| No Wyze software | The Wyze programs are gone, and no account is needed. |
| No outside web content | The web page loads its fonts, styles and scripts from the camera itself. |
| No remote-access extras | VPN, WebRTC, WebTorrent sharing, RTMP, SRT and MQTT programs are left out of the build. |

## Security

| Feature | What it means |
|---|---|
| Your own admin password | Chosen during setup. The stock firmware used the same built-in root password on every camera, WiserCam does not. |
| Random stream password | Created on each camera at first boot in place of the default `thingino` |
| Login required | Video, settings and ONVIF requests without a login are refused. |
| Encrypted HomeKit | Pairing needs the camera's own setup code. Control and media are encrypted by HomeKit. HomeKit can be used for remote camera access via Apple's HomeKit feature not using any other 3rd party or VPN server. |
| HTTPS and SSH | Certificates and SSH keys are created on the camera, not shared between cameras (unlike the stock firmware) |

## Recordings

The **Recordings** page has the switch, the player and the list.

| Feature | What it means |
|---|---|
| Record when something moves | Starts a few seconds before the movement and stops 15 seconds after it |
| Record all the time | In pieces of 5 minutes |
| Watch in the browser | Pick a day, tap the 24-hour strip or the list, skip through a recording |
| Download and delete | One recording or a whole day |
| Never fills the card | The oldest recordings go first |

- It needs a card of at least 512 MB, formatted as FAT32.
- NOTE: **Recordings aren't encrypted on the SD card** Whoever takes the card can watch them.

## Backup and restore:
Backup and Restore your WiFi/HomeKit/and customization settings. This is useful when upgrading to a new build.

NOTE: **Backups aren't encrypted.** They hold the Wi-Fi key, the password hash and the HomeKit keys, so
  keep the file and the card somewhere safe.

## Only HomeKit, unless you say otherwise -

By default things are pretty locked down. Most features are off and only HomeKit is up. You can enable other features in the **Advanced settings** page. You can even turn off the webpage so HomeKit is the only thing working (a 5 second push of the setup button will bring it back)

## HomeKit

| Feature | What it means |
|---|---|
| Native HomeKit | Adds straight to the Home app, with no Homebridge or other server |
| Setup code and QR | On the camera's own HomeKit page |
| Live view with sound | Quality adapts to what your device asks for |
| Snapshots | Still pictures on the Home tile |
| Motion sensor | Detected on the camera; can trigger Home automations |
| Pairing survives a reboot | Stored in the camera's flash memory |
| Two-way talk | Speak through the camera from the Home app |
| Night vision and on/off switches | Controlled from the Home app |
| HomeKit Secure Video | Motion clips with a few seconds from before the event. Needs a home hub and iCloud+ |

## Limits worth knowing

- **iCloud is optional, but it is still iCloud.** The camera only talks to your network. If you use
  remote viewing or Secure Video, your home hub sends that video through Apple.
- **Your network can still reach the web page.** Whoever has its password controls the camera
  completely, with or without SSH, so use a strong one.
- **LAN-only is a setting on the camera.** Anyone with the admin password could turn it off in
  `/etc/default/lan-only`. Blocking the camera at your router gives you a second barrier.
- **No automatic updates.** The camera never updates itself. You install new versions yourself.
- **Old kernel.** The chip's drivers need Linux 3.10, which is one more reason to keep the camera
  offline.
- **2.4 GHz Wi-Fi only.**
