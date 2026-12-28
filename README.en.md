# Padavan-NG for TP-Link EC220-G5 V2 (Hardened Build)

[![Build firmware](https://github.com/lcd1255/EC220v2Padavan/actions/workflows/build-firmware.yml/badge.svg)](https://github.com/lcd1255/EC220v2Padavan/actions/workflows/build-firmware.yml)
[![Latest Release](https://img.shields.io/github/v/release/lcd1255/EC220v2Padavan?label=release)](https://github.com/lcd1255/EC220v2Padavan/releases/latest)
[![Platform](https://img.shields.io/badge/SoC-MT7620%20%7C%20MT7612E-blue)](#target-device)
[![License](https://img.shields.io/badge/license-GPL--2.0-green)](#credits-and-license)
[![Maintainer](https://img.shields.io/badge/build%20by-Amu%20%28Gaissxawd%29-purple)](#credits-and-license)
[![RU](https://img.shields.io/badge/lang-RU-lightgrey)](README.md)

Lightweight and hardened **Padavan-NG** firmware build for the **TP-Link EC220-G5 V2** router with automated security and bugfix patches applied before compilation in GitHub Actions.

> **Important:** This build is **strictly for `TL_EC220_G5-V2`**. Do not flash these images onto Archer C5 V4 (`TL_C5-V4`) or other hardware revisions — their GPIO pinouts (WPS button, LEDs, USB) differ.

---

## Target Device

| Parameter | Value |
|---|---|
| Model / ProductID | **TP-Link EC220-G5 V2** (`TL_EC220_G5-V2`) |
| CPU | MediaTek MT7620 @ 600 MHz |
| Wi-Fi | 2.4 GHz (MT7620 v2.7) + 5 GHz (MT7612E v3.0, 802.11ac) |
| Memory | 64 MB RAM (ZRAM enabled) / 8 MB Flash (`Firmware` partition: `0x780000` / 7.5 MB) |
| USB | None |
| Firmware base | [`hadzhioglu/padavan-ng`](https://gitlab.com/hadzhioglu/padavan-ng) (pinned commit `5d69a44`, `3.4.3.9L-102_5d69a44`) |

---

## Build Contents (`build.config`)

Unused components were removed to save space on the 7.5 MB flash and reduce attack surface.

### Enabled
- **Networking & routing:** IPv6, IPSet, hardware NAT (`hw_nat`)
- **VPN:** WireGuard, AmneziaWG, OpenVPN
- **DPI bypass:** `nfqws` (zapret) + required Netfilter Queue / `ebtables` modules
- **DNS proxies:** DNSCrypt-proxy, Stubby (DoT), `doh_proxy` (DoH)
- **Access & security:** Dropbear SSH (fast code), HTTPS (OpenSSL EC), EAP-TTLS/PEAP, DDNS SSL
- **System:** ZRAM, Russian & English WebUI, `-Os` size optimization

### Disabled (re-enable by removing `#` in `build.config`)
- `shortcut-fe` *(MT7620 already uses hardware `hw_nat`)*
- `vlmcsd`, `lua`, `socat`, `xupnpd`, `eoip`, `wpad`, `sftp`, `strongswan`, `xfrm`, `privoxy`, `curl`, `iperf3`, `openssl-exe`

---

## Fixes Applied

### CI/CD (`.github/workflows/build-firmware.yml`)
- Moved **`Check firmware size`** **before** artifact upload and GitHub Release creation (prevents publishing oversized images).
- Pinned `PADAVAN_COMMIT="5d69a44"` in `variables` with optional `PADAVAN_TOOLCHAIN_SHA256` verification.
- Updated GitHub Actions to `softprops/action-gh-release@v2` with explicit `permissions: contents: write`.
- Added `SHA256SUMS.txt` generation and safe heredoc writes to `$GITHUB_ENV`.
- Disabled daily empty scheduled releases (runs on manual `workflow_dispatch` or tag push).

### Firmware Patches (`pre-build.sh`)

| File | Fix |
|---|---|
| `board.h` | Removed stray token `42` after `#undef BOARD_GPIO_LED_POWER`, fixed `BOARD_DESC` |
| `base64.c` | Fixed signed-`char` negative index OOB read on MIPS (`(unsigned char)*cp`) |
| `httpd.c` | Fixed `http_login_check` (`return 0`), replaced unsafe `strtok` loop in `set_preferred_lang` with `strtok_r`, base-10 `Content-Length` parsing, `sscanf` width limit, added HTTP security headers |
| `https.c` | Disabled legacy TLS 1.0 and TLS 1.1 |
| `https-cert.sh` / `openvpn-cert.sh` | Default RSA/DH 2048-bit, `umask 0077`, removed SHA-1 fallback |
| `upload.c` | Added overflow & MTD partition size checks for `root_ofs + root_len` on TP-Link headers |
| `aidisk.c` | Added `[a-zA-Z0-9]` whitelist for `disk_devn` against command injection |
| `wgc.sh` | `umask 077` for temp config holding `PrivateKey`, `grep -qF` instead of regex, fixed IPv6 endpoint bracket stripping |
| `wgs.sh` | `umask 077` (fixes TOCTOU key exposure on export), excluded broadcast `.255`, fixed TB math (`1024^4` instead of `1024^3`), quoted `nvram set`, fixed `printf` arg count |
| `dev_init.sh` | Sticky bit `1777` instead of `0777` on `/var/run`, `/var/tmp`, `/var/log`, etc. |
| `sshd.sh` | Fixed double-underscore `dropbear__` legacy key migration bug |
| `stubby_proxy.sh` | Send `SIGTERM` instead of `SIGHUP` on stop |
| `net_wan.c` | Permissions `0750` instead of `0777` on `/tmp/ppp` and `PPP_PEERS_DIR` |
| `zapret.sh` | Safe `PID_FILE` existence check and quoting on `reload` |

---

## Installation and Upgrade

Download files from [**Releases**](https://github.com/lcd1255/EC220v2Padavan/releases/latest) and **verify checksums** before flashing:

```bash
# Linux / macOS
sha256sum -c SHA256SUMS.txt
```

```powershell
# Windows (PowerShell)
Get-FileHash .\*.bin -Algorithm SHA256
# Compare output with SHA256SUMS.txt
```

### Upgrading (from an existing Padavan installation)
1. Connect to the router (**LAN cable recommended**, avoid interrupting power during flashing).
2. Open the web UI (`http://192.168.1.1`) → **Administration → Firmware Upgrade**.
3. Select the regular **`.bin`** file *(not `tp_recovery.bin` and not an archive)*.
4. Click **Upload** and wait for the router to reboot (~3–5 minutes).

### First-time Install (from stock firmware via TFTP)
1. Connect a PC to a LAN port, set static IP `192.168.0.66` (mask `255.255.255.0`), temporarily disable firewall.
2. Put **`tp_recovery.bin`** (image with 128 KB empty header) in your TFTP server folder (e.g. `tftpd64`).
3. Power off the router, hold **Reset**, power on and keep holding for **10–15 seconds**, then release.
4. Wait for the transfer and automatic reboot, then switch PC back to DHCP.

> **Important:** After installation, close SSH from WAN if remote access is not needed and set a strong admin password.

---

## Build It Yourself (GitHub Actions)

1. **Fork** this repository.
2. Optionally edit:
   - `build.config` — toggle packages and kernel modules;
   - `variables` — update `PADAVAN_COMMIT` and/or `PADAVAN_TOOLCHAIN_SHA256`.
3. Open **Actions → Build firmware (EC220-G5 V2 hardened) → Run workflow**.
4. After ~10–15 minutes, `.bin`, `tp_recovery.bin`, and `SHA256SUMS.txt` will appear in **Releases** and workflow artifacts.

---

## Disclaimer

Flashing custom firmware is at your own risk. Authors and contributors are not responsible for any data loss or bricked hardware.

## Credits and License

- Build, audit & fixes: **Amu (Gaissxawd)**
- Original **Padavan** firmware (RT-N56U)
- [**Padavan-NG**](https://gitlab.com/hadzhioglu/padavan-ng) by Hadzhioglu and community
- Base config reference for EC220-G5 V2: [`danayer/TP-Link-EC220-G5-v2.0-Padavan`](https://github.com/danayer/TP-Link-EC220-G5-v2.0-Padavan)

Configurations and patches follow the **Padavan-NG** license (`GPL-2.0`).
