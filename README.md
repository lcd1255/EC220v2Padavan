# Padavan-NG для TP-Link EC220-G5 V2 (Hardened Build)

[![Build firmware](https://github.com/lcd1255/EC220v2Padavan/actions/workflows/build-firmware.yml/badge.svg)](https://github.com/lcd1255/EC220v2Padavan/actions/workflows/build-firmware.yml)
[![Latest Release](https://img.shields.io/github/v/release/lcd1255/EC220v2Padavan?label=release)](https://github.com/lcd1255/EC220v2Padavan/releases/latest)
[![Platform](https://img.shields.io/badge/SoC-MT7620%20%7C%20MT7612E-blue)](#целевое-устройство)
[![License](https://img.shields.io/badge/license-GPL--2.0-green)](#благодарности-и-лицензия)
[![Maintainer](https://img.shields.io/badge/build%20by-Amu%20%28Gaissxawd%29-purple)](#благодарности-и-лицензия)
[![EN](https://img.shields.io/badge/lang-EN-lightgrey)](README.en.md)

Облегчённая и укреплённая сборка прошивки **Padavan-NG** для роутера **TP-Link EC220-G5 V2** с автоматическим применением патчей безопасности и исправлением ошибок исходного кода перед компиляцией в GitHub Actions.

> **Важно:** сборка предназначена **строго для `TL_EC220_G5-V2`**. Не прошивайте эти образы на Archer C5 V4 (`TL_C5-V4`) или другие ревизии — у плат различается распиновка GPIO (кнопка WPS, индикаторы, USB).

---

## Целевое устройство

| Параметр | Значение |
|---|---|
| Модель / ProductID | **TP-Link EC220-G5 V2** (`TL_EC220_G5-V2`) |
| Процессор | MediaTek MT7620 @ 600 MHz |
| Wi-Fi | 2.4 ГГц (MT7620 v2.7) + 5 ГГц (MT7612E v3.0, 802.11ac) |
| Память | 64 МБ ОЗУ (ZRAM включён) / 8 МБ Flash (раздел `Firmware`: `0x780000` / 7.5 МБ) |
| USB | Нет |
| База прошивки | [`hadzhioglu/padavan-ng`](https://gitlab.com/hadzhioglu/padavan-ng) (зафиксирован коммит `5d69a44`, `3.4.3.9L-102_5d69a44`) |

---

## Состав сборки (`build.config`)

Из конфигурации убраны неиспользуемые компоненты для экономии места на флеш-памяти 7.5 МБ и уменьшения поверхности атаки.

### Включено
- **Сеть и маршрутизация:** IPv6, IPSet, аппаратный NAT (`hw_nat`)
- **VPN:** WireGuard, AmneziaWG, OpenVPN
- **Обход DPI:** `nfqws` (zapret) + необходимые модули Netfilter Queue / `ebtables`
- **DNS-прокси:** DNSCrypt-proxy, Stubby (DoT), `doh_proxy` (DoH)
- **Доступ и безопасность:** Dropbear SSH (fast code), HTTPS (OpenSSL EC), EAP-TTLS/PEAP, DDNS SSL
- **Система:** ZRAM, русский язык интерфейса, `-Os` оптимизация размера

### Отключено (можно вернуть в `build.config`, убрав `#`)
- `shortcut-fe` *(на MT7620 уже работает аппаратный `hw_nat`)*
- `vlmcsd`, `lua`, `socat`, `xupnpd`, `eoip`, `wpad`, `sftp`, `strongswan`, `xfrm`, `privoxy`, `curl`, `iperf3`, `openssl-exe`

---

## Что исправлено

### 1. CI/CD (`.github/workflows/build-firmware.yml`)
- **Проверка размера прошивки перенесена до публикации:** релиз и артефакты не создаются, если образ превышает размер раздела `Firmware` (`0x780000`).
- **Воспроизводимость:** исходники `padavan-ng` зафиксированы по коммиту (`5d69a44` в `variables`), опционально поддерживается проверка `PADAVAN_TOOLCHAIN_SHA256`.
- **Контрольные суммы:** к каждому релизу прикладывается файл `SHA256SUMS.txt`.
- **Актуальные и безопасные экшены:** вместо архивных `create-release@v1` / `upload-release-asset@v1` используется `softprops/action-gh-release@v2` с минимальными правами `permissions: contents: write`.
- **Безопасная передача переменных:** запись в `$GITHUB_ENV` через heredoc-разделитель; `safe.directory` задаётся только для каталога сборки, а не глобально `*`.
- **Без пустых ежедневных релизов:** сборка запускается вручную (`workflow_dispatch`) или по пушу тега.

### 2. Патчи исходного кода (`pre-build.sh`)

| Компонент | Исправление |
|---|---|
| `board.h` | Убран лишний токен `42` после `#undef BOARD_GPIO_LED_POWER`, исправлено описание `BOARD_DESC` |
| `base64.c` | Исправлено чтение по отрицательному индексу при знаковом `char` на MIPS (`(unsigned char)*cp`) |
| `httpd.c` | Исправлен возврат `http_login_check()` (`return 0` вместо `3`), заменён `strtok` на безопасный `strtok_r` в `set_preferred_lang`, `Content-Length` переведён на `strtol(..., 10)`, добавлена ширина `%s` в `sscanf` для `/proc/net/arp`, добавлены заголовки `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy` |
| `https.c` | Отключены устаревшие протоколы TLS 1.0 и TLS 1.1 |
| `https-cert.sh`, `openvpn-cert.sh` | Ключи и параметры DH по умолчанию увеличены до `2048` бит, выставлен `umask 0077`, удалён fallback на SHA-1 |
| `upload.c` | Добавлена проверка переполнения `root_ofs + root_len` и лимита MTD-раздела для заголовков TP-Link |
| `aidisk.c` | Добавлена проверка `disk_devn` по белому списку `[a-zA-Z0-9]` против инъекции команд |
| `wgc.sh` | `umask 077` для временного конфига с `PrivateKey`, `grep -qF` вместо regex, корректное удаление квадратных скобок у IPv6-endpoint |
| `wgs.sh` | `umask 077` (устраняет гонку прав при экспорте ключа), исключён broadcast `.255`, исправлен расчёт ТБ (`1024^4` вместо `1024^3`), кавычки в `nvram set`, исправлено число аргументов `printf` |
| `dev_init.sh` | Права `1777` (sticky bit) вместо `0777` на `/var/run`, `/var/tmp`, `/var/log` и служебных каталогах |
| `sshd.sh` | Исправлено двойное подчёркивание `dropbear__` при миграции старых ключей |
| `stubby_proxy.sh` | Отправка `SIGTERM` вместо `SIGHUP` при остановке сервиса |
| `net_wan.c` | Права `0750` вместо `0777` на `/tmp/ppp` и `PPP_PEERS_DIR` |
| `zapret.sh` | Безопасная проверка существования и чтение `PID_FILE` при `reload` |

---

## Установка и обновление

Скачайте файлы из раздела [**Releases**](https://github.com/lcd1255/EC220v2Padavan/releases/latest) и **проверьте контрольные суммы** перед прошивкой:

```bash
# Linux / macOS
sha256sum -c SHA256SUMS.txt
```

```powershell
# Windows (PowerShell)
Get-FileHash .\*.bin -Algorithm SHA256
# Сравните вывод со строками в SHA256SUMS.txt
```

### Обновление (если Padavan уже установлен)
1. Подключитесь к роутеру **по кабелю LAN** (не по Wi-Fi).
2. Откройте веб-интерфейс (`http://192.168.1.1`) → **Администрирование → Обновление прошивки**.
3. Выберите обычный файл **`.bin`** *(не `tp_recovery.bin` и не архив)*.
4. Нажмите **Обновить** и дождитесь перезагрузки (~3–5 минут).

### Первая установка (со стоковой прошивки через TFTP)
1. Подключите ПК к LAN-порту роутера, задайте статический IP `192.168.0.66` (маска `255.255.255.0`), временно отключите брандмауэр.
2. Положите **`tp_recovery.bin`** (образ со 128 КБ заголовком) в рабочую папку TFTP-сервера (например, `tftpd64`).
3. Выключите роутер, зажмите **Reset**, включите питание и удерживайте **10–15 секунд**, затем отпустите.
4. Дождитесь загрузки файла и автоматической перезагрузки роутера, после чего верните получение IP по DHCP.

> **Важно:** после установки обязательно закройте SSH от WAN (если не нужен доступ извне) и задайте надёжный пароль администратора.

---

## Своя сборка через GitHub Actions

1. Сделайте **Fork** этого репозитория.
2. При необходимости отредактируйте:
   - `build.config` — включение/отключение пакетов и модулей;
   - `variables` — обновление `PADAVAN_COMMIT` и/или `PADAVAN_TOOLCHAIN_SHA256`.
3. Перейдите в **Actions → Build firmware (EC220-G5 V2 hardened) → Run workflow**.
4. По завершении (обычно 10–15 минут) готовые `.bin`, `tp_recovery.bin` и `SHA256SUMS.txt` появятся в **Releases** и артефактах запуска.

---

## Дисклеймер

Прошивка кастомного ПО выполняется на ваш страх и риск. Авторы и контрибьюторы не несут ответственности за возможную потерю данных или выход устройства из строя.

## Благодарности и лицензия

- Сборка, аудит и исправления: **Amu (Gaissxawd)**
- Оригинальная прошивка **Padavan** (RT-N56U)
- [**Padavan-NG**](https://gitlab.com/hadzhioglu/padavan-ng) от Hadzhioglu и сообщества
- Идея базового конфига для EC220-G5 V2: [`danayer/TP-Link-EC220-G5-v2.0-Padavan`](https://github.com/danayer/TP-Link-EC220-G5-v2.0-Padavan)

Конфигурации и патчи следуют условиям лицензии базового проекта **Padavan-NG** (`GPL-2.0`).
