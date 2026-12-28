# TP-Link EC220-G5 V2 — Padavan (by Amu / Gaissxawd)

Готовый проект для облачной сборки прошивки `TL_EC220_G5-V2` с исправлениями из аудита безопасности (`padavan-ng`).
Сборка и кастомизация: **Amu (Gaissxawd)**.

## Что исправлено

### CI/CD (`.github/workflows/Build firmware.yml`)
- **`Check firmware size`** перенесён **до** публикации релиза (раньше слишком большой образ успевал выложиться в GitHub Releases).
- Зафиксирован `PADAVAN_COMMIT="5d69a44"` (соответствует твоей текущей рабочей прошивке от `16.01.2026`). При желании можно обновить SHA в `variables`.
- Обновлены устаревшие GitHub Actions (`softprops/action-gh-release@v2`, `permissions: contents: write`).
- Добавлены `SHA256SUMS.txt` и безопасная запись переменных в `$GITHUB_ENV`.
- Убран спам ежедневными пустыми релизами (`schedule` отключён — запуск вручную или по тегу).

### `build.config`
- Сохранены: `TL_EC220_G5-V2`, Wi-Fi 2.4/5 ГГц, IPv6, IPSet, WireGuard, AmneziaWG, `nfqws` (zapret), OpenVPN, DNSCrypt, Stubby, DoH, Dropbear, HTTPS, OpenSSL EC, ZRAM, русский язык.
- Отключён лишний хлам (экономия флеша 7.5 МБ и меньше поверхность атаки): `vlmcsd`, `shortcut-fe` (на MT7620 уже есть аппаратный `hw_nat`), `lua`, `socat`, `xupnpd`, `eoip`, `wpad`, `sftp`, `strongswan`, `openssl-exe`. Любой пункт можно вернуть, убрав `#`.

### Патчи в `pre-build.sh`
- `board.h`: убран лишний токен `42` после `#undef BOARD_GPIO_LED_POWER`, исправлено `BOARD_DESC`.
- `base64.c`: фикс выхода за границы массива при отрицательном `char` на MIPS (`(unsigned char)*cp`).
- `httpd.c`: фикс `http_login_check` (`return 0`), безопасный `strtok_r` в `set_preferred_lang`, `strtol(..., 10)` для `Content-Length`, лимит ширины `%s` в `sscanf`, добавлены HTTP security headers.
- `https.c`: отключены TLS 1.0 и TLS 1.1.
- `https-cert.sh`, `openvpn-cert.sh`: RSA/DH по умолчанию `2048`, `umask 0077`, убран fallback на SHA-1.
- `upload.c`: защита от переполнения `root_ofs + root_len` и проверка лимита MTD-раздела для TP-Link.
- `aidisk.c`: whitelist на `disk_devn` против command injection.
- `wgc.sh`: `umask 077` для временного конфига с `PrivateKey`, `grep -qF`, фикс IPv6-endpoint со скобками.
- `wgs.sh`: `umask 077` (без гонки TOCTOU при экспорте), исключён `.255`, исправлена математика ТБ (`1024^4`), кавычки в `nvram set`, фикс аргументов `printf`.
- `dev_init.sh`: `1777` (sticky bit) вместо `0777` для `/var/run`, `/var/tmp`, `/var/log` и др.
- `sshd.sh`: фикс двойного подчёркивания `dropbear__` при миграции ключей.
- `stubby_proxy.sh`: `SIGTERM` вместо `SIGHUP` на остановку.
- `net_wan.c`: права `0750` вместо `0777` на `/tmp/ppp` и `PPP_PEERS_DIR`.
- `zapret.sh`: безопасное чтение `PID_FILE` при reload.

## Как собрать прошивку (3 шага)

1. Создай новый репозиторий на GitHub (например, `ec220-g5-v2-padavan`).
2. Залей туда все файлы из этой папки (включая скрытую папку `.github/workflows/Build firmware.yml`).
3. Открой вкладку **Actions** → **Build firmware (EC220-G5 V2 hardened)** → **Run workflow**.

Через ~10–15 минут в разделе **Releases** появятся `.bin`, `tp_recovery.bin` и `SHA256SUMS.txt`.

> **Важно при обновлении:** прошивай через веб-интерфейс **только по кабелю LAN** и выбирай обычный `.bin` (не `tp_recovery.bin`).
