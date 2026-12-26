# Wyze Cam V2 stock firmware 4.9.9.3006: findings

Source: `demo_4.9.9.3006.bin`, SHA-256 `2ed6dc67…4d72583`. Static analysis only, with
REA 7.1.0 (container, ELF hardening, dependencies, kernel modules), `unsquashfs` and
`jefferson`. No code was run and nothing was decompiled.

## Image layout

A 64-byte uImage header (`jz_fw`, both CRCs valid) wraps four raw partitions. It is
checksummed, not signed.

| File offset | Size | Content |
|---|---|---|
| 0x000040 | 2048 KB | Linux 3.10.14 kernel, LZMA uImage |
| 0x200040 | 3392 KB | root file system, squashfs (xz) |
| 0x550040 | 640 KB | `/driver`, squashfs (xz): 12 kernel modules |
| 0x5F0040 | 4736 KB | `/system`, JFFS2: all Wyze software |

## Hardware, as the firmware uses it

- Ingenic T20 SoC, 16 MB NOR flash
- Image sensor JXF22 or JXF23 (drivers for both are shipped)
- Realtek RTL8189FTV Wi-Fi
- GPIO 47 and 63 are driven high at boot. Thingino's board file names them USB power and speaker.

These match Thingino's `wyze_cam2_t20x_*` board definition.

## What talks to the cloud

`/system/init/app_init.sh` starts these. All live in `/system`, so replacing the image removes them.

| Program | Role (from strings and linked libraries) |
|---|---|
| `iCamera` | main camera application |
| `hl_client`, `iotclient` | AWS IoT messaging |
| `libIOTCAPIs`, `libAVAPIs`, `libP2PTunnelAPIs` | ThroughTek (TUTK) P2P libraries |
| `sinker` | fetches a process list and downloads from a cloud-supplied location |
| `dongle_app` | Wyze Sense bridge |
| `dumpload` | contacts `api.wyzecam.com`; its name and setup suggest crash-dump upload |
| `timesync` | time from `ntp1.aliyun.com` and `time.windows.com` |

`etc/cloud_profile.ini` lists the production, beta and test hosts under `wyzecam.com`.

## Security observations

- `iCamera`, `hl_client`, `sinker` and `dongle_app` have no PIE and no RELRO, and their stack is executable.
- `iCamera` contains `telnetd &` and a `telnet` setting. What triggers it was not traced.
- One root password hash and one set of Dropbear host keys are baked into the image, so they are
  the same on every camera running it. No Dropbear binary was found in `/bin` or `/sbin`.
- The kernel dates from May 2020 and libcurl is 7.74.0-DEV.
