#!/usr/bin/env bash
# Security & bugfix patch script applied to padavan-ng before compilation.
# Designed for TL_EC220_G5-V2 (padavan-ng commit 5d69a44 and similar).
set -euo pipefail

SRC="padavan-ng/trunk"
if [[ ! -d "$SRC" ]]; then
  echo "[ERROR] Directory $SRC not found!"
  exit 1
fi

log_ok()   { echo "[PATCH OK]   $*"; }
log_skip() { echo "[PATCH SKIP] $*"; }

# 1. Board header: fix stray token after #undef and wrong product description
BOARD_H="$SRC/configs/boards/TPLINK/TL_EC220_G5-V2/board.h"
if [[ -f "$BOARD_H" ]]; then
  python3 - "$BOARD_H" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = re.sub(r'#undef\s+BOARD_GPIO_LED_POWER\s+42', '#undef  BOARD_GPIO_LED_POWER', s)
s2 = s2.replace('"TP-Link Archer C5 Wireless Router"', '"TP-Link EC220-G5 V2 Wireless Router"')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print('[PATCH OK]   board.h (fixed #undef and BOARD_DESC)')
else:
    print('[PATCH SKIP] board.h (already patched or pattern changed)')
PY
fi

# 2. base64.c: fix signed-char negative array index OOB read
B64_C="$SRC/user/httpd/base64.c"
if [[ -f "$B64_C" ]]; then
  python3 - "$B64_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = 'b64_decode_table[(int)*cp]'
new = 'b64_decode_table[(unsigned char)*cp]'
if old in s:
    open(p, 'w', encoding='utf-8').write(s.replace(old, new))
    print('[PATCH OK]   base64.c (unsigned char index)')
else:
    print('[PATCH SKIP] base64.c')
PY
fi

# 3. httpd.c: http_login_check return 0, set_preferred_lang strtok_r,
#    Content-Length base-10, sscanf field width, security response headers
HTTPD_C="$SRC/user/httpd/httpd.c"
if [[ -f "$HTTPD_C" ]]; then
  python3 - "$HTTPD_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
orig = s

# 3a. Fix http_login_check returning 3 instead of 0 for other IP
old_login = '''\tif ((unsigned long)(uptime() - login_timestamp) > LOGIN_TIMEOUT) {
\t\treset_login_data();
\t\treturn 2;
\t}

\treturn 3;'''
new_login = '''\tif ((unsigned long)(uptime() - login_timestamp) > LOGIN_TIMEOUT) {
\t\treset_login_data();
\t\treturn 2;
\t}

\treturn 0;'''
if old_login in s:
    s = s.replace(old_login, new_login, 1)
    print('[PATCH OK]   httpd.c (http_login_check return 0)')
else:
    print('[PATCH SKIP] httpd.c (http_login_check)')

# 3b. Fix stack over-read in set_preferred_lang (strtok_r)
old_lang = '''\tp = lang_buf;
\tp_lang = NULL;
\twhile (p != NULL) {
\t\tp = strtok (p, "\\r\\n ,;");
\t\tif (p == NULL)
\t\t\tbreak;

\t\tfor (p_lt = language_tables; p_lt->Lang != NULL; ++p_lt) {
\t\t\tif (strcasecmp(p, p_lt->Lang)==0) {
\t\t\t\tp_lang = p_lt->Target_Lang;
\t\t\t\tbreak;
\t\t\t}
\t\t}

\t\tif (p_lang)
\t\t\tbreak;

\t\tp+=strlen(p)+1;
\t}'''
new_lang = '''\tchar *saveptr = NULL;
\tp_lang = NULL;
\tfor (p = strtok_r(lang_buf, "\\r\\n ,;", &saveptr); p != NULL; p = strtok_r(NULL, "\\r\\n ,;", &saveptr)) {
\t\tfor (p_lt = language_tables; p_lt->Lang != NULL; ++p_lt) {
\t\t\tif (strcasecmp(p, p_lt->Lang)==0) {
\t\t\t\tp_lang = p_lt->Target_Lang;
\t\t\t\tbreak;
\t\t\t}
\t\t}
\t\tif (p_lang)
\t\t\tbreak;
\t}'''
if old_lang in s:
    s = s.replace(old_lang, new_lang, 1)
    print('[PATCH OK]   httpd.c (set_preferred_lang strtok_r)')
else:
    print('[PATCH SKIP] httpd.c (set_preferred_lang)')

# 3c. Fix Content-Length strtoul base 0 -> base 10
old_clen = 'clen = strtoul( cp, NULL, 0 );'
new_clen = 'clen = (int)strtol( cp, NULL, 10 );'
if old_clen in s:
    s = s.replace(old_clen, new_clen, 1)
    print('[PATCH OK]   httpd.c (Content-Length base 10)')
else:
    print('[PATCH SKIP] httpd.c (Content-Length)')

# 3d. Add field width to sscanf on /proc/net/arp
old_sscanf = 'sscanf(buffer, "%s %*s 0x%x %31s %*s %31s", s_addr2,'
new_sscanf = 'sscanf(buffer, "%15s %*s 0x%x %31s %*s %31s", s_addr2,'
if old_sscanf in s:
    # Check if IPv6 buffer is used (46 bytes)
    if 'INET6_ADDRSTRLEN' in s[:s.find(old_sscanf)][-400:]:
        new_sscanf = 'sscanf(buffer, "%45s %*s 0x%x %31s %*s %31s", s_addr2,'
    s = s.replace(old_sscanf, new_sscanf, 1)
    print('[PATCH OK]   httpd.c (sscanf width limit)')
else:
    print('[PATCH SKIP] httpd.c (sscanf)')

# 3e. Add basic HTTP security headers in send_headers (SAMEORIGIN required for Padavan internal iframes!)
old_hdr = 'fprintf( conn_fp, "Connection: close\\r\\n" );'
new_hdr = '''fprintf( conn_fp, "X-Frame-Options: SAMEORIGIN\\r\\n" );
\tfprintf( conn_fp, "X-Content-Type-Options: nosniff\\r\\n" );
\tfprintf( conn_fp, "Referrer-Policy: no-referrer\\r\\n" );
\tfprintf( conn_fp, "Connection: close\\r\\n" );'''
if old_hdr in s and 'X-Frame-Options' not in s:
    s = s.replace(old_hdr, new_hdr, 1)
    print('[PATCH OK]   httpd.c (security headers)')
else:
    print('[PATCH SKIP] httpd.c (security headers)')

if s != orig:
    open(p, 'w', encoding='utf-8').write(s)
PY
fi

# 4. https.c: disable TLS 1.0 and TLS 1.1
HTTPS_C="$SRC/user/httpd/https.c"
if [[ -f "$HTTPS_C" ]]; then
  python3 - "$HTTPS_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = 'SSL_OP_NO_SSLv2 | SSL_OP_NO_SSLv3 |'
new = 'SSL_OP_NO_SSLv2 | SSL_OP_NO_SSLv3 | SSL_OP_NO_TLSv1 | SSL_OP_NO_TLSv1_1 |'
if old in s and 'SSL_OP_NO_TLSv1' not in s:
    open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[PATCH OK]   https.c (disabled TLS 1.0/1.1)')
else:
    print('[PATCH SKIP] https.c')
PY
fi

# 5. https-cert.sh and openvpn-cert.sh: RSA/DH 2048, umask 0077, no SHA-1 fallback
while IFS= read -r CERT_SH; do
  python3 - "$CERT_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
orig = s
s = s.replace('umask 0022', 'umask 0077')
s = s.replace('RSA_BITS=1024', 'RSA_BITS=2048')
s = s.replace('DH_BITS=1024', 'DH_BITS=2048')
old_sha = '''  DGST_ALG="-sha1"
  openssl list -1 --digest-commands 2>&1 | grep -q 'sha256' && DGST_ALG="-sha256"'''
new_sha = '''  if openssl list -1 --digest-commands 2>&1 | grep -q 'sha256'; then
    DGST_ALG="-sha256"
  else
    echo "Error: SHA-256 digest not supported by openssl!" >&2
    return 1
  fi'''
s = s.replace(old_sha, new_sha)
if s != orig:
    open(p, 'w', encoding='utf-8').write(s)
    print(f'[PATCH OK]   {p} (RSA/DH 2048, umask 0077, no SHA-1)')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f \( -name 'https-cert.sh' -o -name 'openvpn-cert.sh' \))

# 6. upload.c: guard root_ofs + root_len overflow for TP-Link firmware header
UPLOAD_C="$SRC/user/httpd/upload.c"
if [[ -f "$UPLOAD_C" ]]; then
  python3 - "$UPLOAD_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = '\t\t} else {\n\t\t\t*file_len = (long)(root_ofs + root_len); // need padding?\n\t\t\tres = 0;\n\t\t}'
new = '\t\t} else if (root_len > (0x7FFFFFFFU - root_ofs) || (root_ofs + root_len) > (unsigned int)get_mtd_size(FW_MTD_NAME)) {\n\t\t\thttpd_log("%s: Firmware image size is invalid!", "Firmware update");\n\t\t} else {\n\t\t\t*file_len = (long)(root_ofs + root_len);\n\t\t\tres = 0;\n\t\t}'
if old in s:
    open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[PATCH OK]   upload.c (TP-Link root_ofs+root_len overflow & MTD size guard)')
else:
    print('[PATCH SKIP] upload.c')
PY
fi

# 7. aidisk.c: validate disk_devn against command injection
AIDISK_C="$SRC/user/httpd/aidisk.c"
if [[ -f "$AIDISK_C" ]]; then
  python3 - "$AIDISK_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = '\tchar *disk_devn = websGetVar(wp, "devn", "");\n\n\tport_num = atoi(disk_port);'
new = '''\tchar *disk_devn = websGetVar(wp, "devn", "");
\t{
\t\tconst char *q;
\t\tfor (q = disk_devn; *q; q++) {
\t\t\tif (!((*q >= 'a' && *q <= 'z') || (*q >= 'A' && *q <= 'Z') || (*q >= '0' && *q <= '9'))) {
\t\t\t\twebsWrite(wp, "<script>safely_remove_disk_error('Invalid device');</script>\\n");
\t\t\t\treturn 0;
\t\t\t}
\t\t}
\t}

\tport_num = atoi(disk_port);'''
if old in s:
    open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[PATCH OK]   aidisk.c (disk_devn whitelist)')
else:
    print('[PATCH SKIP] aidisk.c')
PY
fi

# 8. wgc.sh: umask 077 for private key temp file, grep -qF, IPv6 bracket strip
while IFS= read -r WGC_SH; do
  python3 - "$WGC_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
orig = s
s = s.replace('    cat > "/tmp/${IF_NAME}.conf.$$" <<EOF',
              '    local old_umask; old_umask=$(umask); umask 077\n    cat > "/tmp/${IF_NAME}.conf.$$" <<EOF', 1)
s = s.replace('    local res=$($WG setconf $IF_NAME "/tmp/${IF_NAME}.conf.$$" 2>&1)',
              '    umask "$old_umask"\n    local res=$($WG setconf $IF_NAME "/tmp/${IF_NAME}.conf.$$" 2>&1)', 1)
s = s.replace('grep -qE "nameserver ${i}\\s*$" /etc/resolv.conf',
              'grep -qF "nameserver ${i}" /etc/resolv.conf')
s = s.replace("sed -r 's/^.+\\t//; s/:[0-9]+$//'",
              "sed -r 's/^.+\\t//; s/:[0-9]+$//; s/^\\[//; s/\\]$//'")
if s != orig:
    open(p, 'w', encoding='utf-8').write(s)
    print(f'[PATCH OK]   {p}')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'wgc.sh')

# 9. wgs.sh: umask 077, fix .255 broadcast, fix TB math, quote nvram set, fix printf args
while IFS= read -r WGS_SH; do
  python3 - "$WGS_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
orig = s
s = s.replace('    cat > "/tmp/${IF_NAME}.conf.$$" <<EOF',
              '    local old_umask; old_umask=$(umask); umask 077\n    cat > "/tmp/${IF_NAME}.conf.$$" <<EOF', 1)
s = s.replace('    local res=$($WG setconf ${IF_NAME} "/tmp/${IF_NAME}.conf.$$" 2>&1)',
              '    umask "$old_umask"\n    local res=$($WG setconf ${IF_NAME} "/tmp/${IF_NAME}.conf.$$" 2>&1)', 1)
s = s.replace('    max="$(nvram get vpns_num_x)"\n    for i in $(seq 0 $((max-1))); do\n        [ ! "$(nvram get vpns_user_x$i)" == "$1" ] && continue',
              '    local old_umask\n    old_umask=$(umask)\n    umask 077\n    max="$(nvram get vpns_num_x)"\n    for i in $(seq 0 $((max-1))); do\n        [ ! "$(nvram get vpns_user_x$i)" == "$1" ] && continue', 1)
s = s.replace('    chmod 0600 "$EXPORT_CONF" || die "not found"',
              '    umask "$old_umask"\n    chmod 0600 "$EXPORT_CONF" || die "not found"', 1)
s = s.replace('free_num=$(seq 2 255 | grep -vwF "$nums" | head -n1)',
              'free_num=$(seq 2 254 | grep -vwF "$nums" | head -n1)')
s = s.replace('printf "%.1fT", bytes/(1024^3)',
              'printf "%.1fT", bytes/(1024^4)')
s = s.replace('nvram set vpns_user_x$max=$name',
              'nvram set vpns_user_x"$max"="$name"')
s = s.replace('printf "%-12s %s %s ↓%s ↑%s %s %s\\n", c[$1], $1, $2, $3, $4, $5, $6, $7',
              'printf "%-12s %s %s ↓%s ↑%s %s %s\\n", c[$1], $1, $2, $3, $4, $5, $6')
if s != orig:
    open(p, 'w', encoding='utf-8').write(s)
    print(f'[PATCH OK]   {p}')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'wgs.sh')

# 10. dev_init.sh: sticky bit 1777 instead of world-writable 0777
while IFS= read -r DEV_INIT; do
  python3 - "$DEV_INIT" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = s.replace('mkdir -p -m 777 ', 'mkdir -p -m 1777 ')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print(f'[PATCH OK]   {p} (sticky bit 1777)')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'dev_init.sh')

# 11. sshd.sh: fix double-underscore legacy key migration bug
while IFS= read -r SSHD_SH; do
  python3 - "$SSHD_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = s.replace('${old_pattern}_${i}', '${old_pattern}${i}')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print(f'[PATCH OK]   {p} (dropbear__ migration bug)')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'sshd.sh')

# 12. stubby_proxy.sh: send SIGTERM instead of SIGHUP on stop
while IFS= read -r STUBBY_SH; do
  python3 - "$STUBBY_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = s.replace('killall -SIGHUP stubby', 'killall -SIGTERM stubby')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print(f'[PATCH OK]   {p} (SIGTERM on stop)')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'stubby_proxy.sh')

# 13. net_wan.c: tighten /tmp/ppp and PPP_PEERS_DIR from 0777 to 0750
NET_WAN_C="$SRC/user/rc/net_wan.c"
if [[ -f "$NET_WAN_C" ]]; then
  python3 - "$NET_WAN_C" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = s.replace('mkdir("/tmp/ppp", 0777);', 'mkdir("/tmp/ppp", 0750);')
s2 = s2.replace('mkdir(PPP_PEERS_DIR, 0777);', 'mkdir(PPP_PEERS_DIR, 0750);')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print('[PATCH OK]   net_wan.c (/tmp/ppp 0750)')
else:
    print('[PATCH SKIP] net_wan.c')
PY
fi

# 14. zapret.sh: quote PID_FILE in reload_service
while IFS= read -r ZAPRET_SH; do
  python3 - "$ZAPRET_SH" <<'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
s2 = s.replace('kill -HUP $(cat "$PID_FILE")', '[ -s "$PID_FILE" ] && kill -HUP "$(cat "$PID_FILE")"')
if s2 != s:
    open(p, 'w', encoding='utf-8').write(s2)
    print(f'[PATCH OK]   {p} (safe reload PID)')
else:
    print(f'[PATCH SKIP] {p}')
PY
done < <(find "$SRC/user" -type f -name 'zapret.sh')

# 15. Branding: add Amu (Gaissxawd) credit to WebUI footer and SSH login banner
python3 - "$SRC" <<'PY'
import pathlib, re

src = pathlib.Path(__import__('sys').argv[1])
patched_web = 0
for fp in (src / 'user' / 'www').rglob('*'):
    if not fp.is_file() or fp.suffix not in ('.js', '.asp', '.htm', '.html'):
        continue
    try:
        txt = fp.read_text(encoding='utf-8', errors='replace')
    except Exception:
        continue
    if 'Hadzhioglu' in txt and 'Gaissxawd' not in txt:
        new_txt = re.sub(
            r'(<a[^>]*>Hadzhioglu</a>)',
            r'\1 | Build by Amu (Gaissxawd)',
            txt,
        )
        if new_txt == txt:
            new_txt = txt.replace('Hadzhioglu', 'Hadzhioglu | Build by Amu (Gaissxawd)')
        if new_txt != txt:
            fp.write_text(new_txt, encoding='utf-8')
            print(f'[PATCH OK]   {fp} (added Amu (Gaissxawd) to footer)')
            patched_web += 1
if not patched_web:
    print('[PATCH SKIP] WebUI footer (Hadzhioglu anchor not found)')

# SSH/console banner via dev_init.sh -> /etc/motd (tmpfs)
for dev_init in (src / 'user').rglob('dev_init.sh'):
    t = dev_init.read_text(encoding='utf-8', errors='replace')
    if 'Gaissxawd' not in t and 'mtd_storage.sh fill' in t:
        banner = 'echo "Padavan EC220-G5 V2 (hardened build by Amu / Gaissxawd)" > /etc/motd\n'
        t = t.replace('mtd_storage.sh fill', 'mtd_storage.sh fill\n' + banner, 1)
        dev_init.write_text(t, encoding='utf-8')
        print(f'[PATCH OK]   {dev_init} (added SSH/console MOTD)')
PY

# 16. Syntax-check patched shell scripts (skip wg-json.sh which has #!/bin/bash)
echo "=== Checking syntax of patched shell scripts ==="
for name in wgc.sh wgs.sh sshd.sh stubby_proxy.sh dev_init.sh zapret.sh; do
  while IFS= read -r f; do
    sh -n "$f" && echo "[SH OK] $f" || { echo "[SH ERR] $f"; exit 1; }
  done < <(find "$SRC/user" -type f -name "$name")
done

echo "=== pre-build.sh completed ==="
