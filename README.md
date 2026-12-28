# 📡 Прошивка Padavan для TP-Link EC220-G5 v2.0

Кастомная, защищённая и очищенная сборка прошивки Padavan для роутера **TP-Link EC220-G5 v2.0** (`TL_EC220_G5-V2`) на чипсете MT7620.

Сборка и исправления: **Amu (Gaissxawd)**

## ⭐ Особенности

- 🚀 Процессор: MT7620 @ 600MHz
- 📶 Wi-Fi: 2.4 ГГц (MT7620 v2.7) + 5 ГГц (MT7612E v3.0)
- 🌐 Поддержка IPv6
- 🔒 Dropbear SSH с оптимизированным кодом
- 🔐 OpenVPN, WireGuard и AmneziaWG туннели
- 🛡️ HTTPS, SSL/TLS поддержка (TLS 1.2+, RSA/DH 2048, SHA-256)
- 💾 ZRAM и аппаратный HW NAT (вместо лишнего SFE)
- 🛜 DNSCrypt, Stubby (DoT) и DoH прокси
- 🌍 EAP-TTLS/PEAP аутентификация
- 🔧 IPSet и NFQWS (zapret) утилиты
- 🇷🇺 Русский интерфейс

## 🛡️ Исправления безопасности и багов (`pre-build.sh`)

- `board.h`: убран лишний токен после `#undef BOARD_GPIO_LED_POWER`, исправлено описание модели
- `base64.c`: фикс выхода за границы массива при отрицательном `char` на MIPS (`(unsigned char)*cp`)
- `httpd.c`: фикс `http_login_check`, безопасный `strtok_r` в `set_preferred_lang`, base-10 парсинг `Content-Length`, лимит ширины `%s` в `sscanf`, HTTP security headers (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`)
- `https.c`: отключены устаревшие TLS 1.0 и TLS 1.1
- `https-cert.sh` / `openvpn-cert.sh`: дефолт RSA/DH 2048, `umask 0077`, убран fallback на SHA-1
- `upload.c`: защита от переполнения `root_ofs + root_len` и проверка лимита MTD для TP-Link
- `aidisk.c`: whitelist для `disk_devn`
- `wgc.sh` / `wgs.sh`: `umask 077` для временных конфигов с `PrivateKey`, фикс IPv6-endpoint, `grep -qF`, исключён `.255`, исправлена математика ТБ и аргументы `printf`
- `dev_init.sh`: sticky bit `1777` вместо `0777` на `/var/run`, `/var/tmp`, `/var/log` и др.
- `sshd.sh`: исправлена миграция ключей `dropbear__`
- `stubby_proxy.sh`: `SIGTERM` вместо `SIGHUP` на остановку
- `net_wan.c`: права `0750` вместо `0777` на `/tmp/ppp` и `PPP_PEERS_DIR`
- `zapret.sh`: безопасное чтение `PID_FILE` при `reload`
- **CI/CD**: проверка размера прошивки выполняется **до** публикации релиза, добавлен `SHA256SUMS.txt`

*(Убраны лишние для 7.5 МБ флеша пакеты `vlmcsd`, `shortcut-fe`, `lua`, `socat`, `xupnpd`, `eoip`, `wpad`, `sftp`, `strongswan`, `openssl-exe` — любой можно вернуть в `build.config`.)*

## 🔄 Сборки

- 📦 Последняя версия доступна в разделе **Releases** (вместе с `SHA256SUMS.txt`)
- ⚡ Запуск вручную через **Actions → Run workflow** или по тегу (без лишнего ежедневного спама релизами)
- 🔍 Размер прошивки автоматически проверяется до публикации

## 📥 Установка

1. Скачайте последний `.bin` из раздела Releases (при желании проверьте хеш по `SHA256SUMS.txt`)
2. Зайдите в веб-интерфейс роутера (`http://192.168.1.1`)
3. Перейдите в **Администрирование → Обновление прошивки**
4. Загрузите и прошейте файл `.bin` (не `tp_recovery.bin`!)
5. Дождитесь перезагрузки роутера (~3–5 минут), не отключайте питание

## ⚠️ Внимание

Прошивка кастомного ПО несёт в себе риски. Внимательно прочитайте инструкцию перед установкой.
Автор сборки не несёт ответственности за возможные повреждения устройства.

## ⚙️ Сборка

Прошивка собирается автоматически через GitHub Actions. Исходники `padavan-ng` зафиксированы на коммите `5d69a44` в файле `variables`, а патчи применяются через `pre-build.sh`.

## 📜 Лицензия

Проект основан на Padavan-NG и следует его условиям лицензирования.

## 🙏 Благодарности

- 👤 **Amu (Gaissxawd)** — кастомная сборка, аудит и исправления
- 📟 Оригинальная прошивка Padavan
- 🔧 Padavan-NG от https://gitlab.com/hadzhioglu
- 📦 Конфигурация-основа от https://github.com/danayer/TP-Link-EC220-G5-v2.0-Padavan
- 🛠️ Загрузчик BREED
