#!/bin/bash
# Build and validate the MailDev TOS 7 Docker application package.
#
# The submission archive contains exactly four files at its root:
#   config.ini, maildev.lang, maildev.svg, docker-compose.yml
set -euo pipefail
cd "$(dirname "$0")"

APPID="mailhog"
PLATFORM_ARG="${1:-x86_64}"
case "$PLATFORM_ARG" in
    x86_64|aarch64) PLATFORM="$PLATFORM_ARG" ;;
    *) echo "ERROR: unsupported platform: $PLATFORM_ARG" >&2; exit 2 ;;
esac
ROOT="$(pwd)"
DIST="$ROOT/dist"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
FILES=(config.ini "${APPID}.lang" "${APPID}.svg" docker-compose.yml)
for f in "${FILES[@]}"; do
    [ -f "$f" ] || { echo "ERROR: missing required file: $f" >&2; exit 1; }
done
cp "${FILES[@]}" "$STAGE"/
python3 - "$STAGE/config.ini" "$PLATFORM" <<'PYCFG'
import json, sys
p, plat = sys.argv[1], sys.argv[2]
with open(p, encoding='utf-8') as fh:
    cfg = json.load(fh)
cfg['platform'] = plat
with open(p, 'w', encoding='utf-8') as fh:
    json.dump(cfg, fh, ensure_ascii=False, indent=2)
    fh.write('\n')
PYCFG
cd "$STAGE"
export TARGET_PLATFORM="$PLATFORM"
OUT="$DIST/${APPID}_${PLATFORM}.tar.gz"

die() { echo "ERROR: $*" >&2; exit 1; }

# --- config.ini ---
python3 - "$APPID" <<'PY'
import json, os, re, sys
appid = sys.argv[1]
cfg = json.load(open('config.ini', encoding='utf-8'))
required = ['id', 'icon', 'publisher', 'exec', 'version', 'help', 'category',
            'platform', 'application_type', 'user', 'compose_project', 'depend']
for key in required:
    if key not in cfg or cfg[key] in ('', None, [], {}):
        raise SystemExit(f'config.ini: required field {key!r} is missing/empty')
if cfg['id'] != appid:
    raise SystemExit(f"config.ini: id must be {appid!r}")
if cfg['application_type'] != 'docker':
    raise SystemExit("config.ini: application_type must be 'docker'")
if cfg['platform'] != os.environ.get('TARGET_PLATFORM'):
    raise SystemExit(f"config.ini: platform must be {os.environ.get('TARGET_PLATFORM')!r}")
if cfg['icon'] != f'/images/icons/{appid}.svg':
    raise SystemExit('config.ini: icon path must be /images/icons/<appid>.svg')
if 'DockerEngine' not in cfg.get('depend', []):
    raise SystemExit('config.ini: depend must include DockerEngine')
if cfg.get('open_path') is not True:
    raise SystemExit('config.ini: open_path must be true')
if cfg.get('path') != 'http://${ip}:8025':
    raise SystemExit('config.ini: path must be http://${ip}:8025')
if cfg.get('compose_project') != appid:
    raise SystemExit('config.ini: compose_project must equal id')
if cfg.get('user') != appid:
    raise SystemExit('config.ini: user must equal id')
if not re.fullmatch(r'\d+(\.\d+){0,2}(-[0-9A-Za-z.]+)?', str(cfg.get('version', ''))):
    raise SystemExit('config.ini: version must look like 3.0.0 or 3.0.0-1')
if not isinstance(cfg.get('category'), list) or not cfg['category']:
    raise SystemExit('config.ini: category must be a non-empty list')
if not os.path.isfile(f'{appid}.svg'):
    raise SystemExit(f'missing icon: {appid}.svg')
print('config.ini OK')
PY

# --- app.lang ---
python3 - "$APPID" <<'PY'
import configparser, sys
appid = sys.argv[1]
raw = open(f'{appid}.lang', 'rb').read()
if raw.startswith(b'\xef\xbb\xbf'):
    raise SystemExit('app.lang: UTF-8 BOM is not allowed')
if b'\r\n' in raw:
    raise SystemExit('app.lang: CRLF is not allowed')
cp = configparser.ConfigParser(interpolation=None, strict=False)
cp.read_string(raw.decode('utf-8'))
expected = ['zh-cn','zh-hk','en-us','ko-kr','ja-jp','de-de','fr-fr','it-it',
            'es-es','hu-hu','pl-pl','tr-tr','ru-ru','pt-pt','cs-cz','da-dk',
            'nl-nl','nb-no','sv-se','el-gr','ro-ro','th-th','vi-vn','id-id',
            'ar-sa','he-il']
missing = [s for s in expected if s not in cp.sections()]
if missing:
    raise SystemExit(f'app.lang: missing sections: {missing}')
for section in cp.sections():
    for key in ('name', 'auth', 'descript'):
        value = (cp.get(section, key, fallback='') or '').strip().strip('"').strip()
        if not value:
            raise SystemExit(f'app.lang: [{section}] {key} is empty')
print(f'app.lang OK ({len(cp.sections())} sections)')
PY

# --- icon ---
python3 - "$APPID" <<'PY'
import os, sys, xml.etree.ElementTree as ET
appid = sys.argv[1]
path = f'{appid}.svg'
raw = open(path, 'rb').read()
if len(raw) > 50 * 1024:
    raise SystemExit('icon exceeds 50 KB')
if b'<!DOCTYPE' in raw.upper() or b'<!ENTITY' in raw.upper():
    raise SystemExit('icon must not contain DOCTYPE/ENTITY')
root = ET.fromstring(raw)
for elem in root.iter():
    if isinstance(elem.tag, str):
        local = elem.tag.rsplit('}', 1)[-1].lower()
        if local in {'script', 'foreignobject', 'iframe', 'object', 'embed'}:
            raise SystemExit(f'icon contains forbidden tag: {local}')
    for key, value in elem.attrib.items():
        lk = key.rsplit('}', 1)[-1].lower()
        if lk.startswith('on'):
            raise SystemExit(f'icon contains event attribute: {key}')
        if lk == 'href' and value.strip().lower().split(':', 1)[0] in {'javascript','vbscript','file','ftp','about','blob'}:
            raise SystemExit(f'icon contains forbidden href: {value}')
print(f'icon OK ({len(raw)} bytes)')
PY

# --- docker-compose.yml ---
python3 <<'PY'
import re
text = open('docker-compose.yml', encoding='utf-8').read()
if '\r\n' in text:
    raise SystemExit('docker-compose.yml: CRLF is not allowed')
for needle, msg in [('privileged: true','privileged mode is prohibited'),
                    ('network_mode: host','host network is prohibited'),
                    ('build:','images must be prebuilt')]:
    if needle in text:
        raise SystemExit(f'docker-compose.yml: {msg}')
if ':latest' in text:
    raise SystemExit('docker-compose.yml: :latest tag is prohibited')
if re.search(r'(?<!\$)\$(?!\$)(?!\{)', text):
    raise SystemExit('docker-compose.yml: unescaped $ found')
if 'healthcheck:' not in text:
    raise SystemExit('docker-compose.yml: healthcheck is required')
if 'user: "1000:1000"' not in text:
    raise SystemExit('docker-compose.yml: non-root user is required')
if 'x-app-meta:' not in text:
    raise SystemExit('docker-compose.yml: x-app-meta is required')
if re.search(r'^\s*-?\s*/Volume\*', text, re.M):
    raise SystemExit('docker-compose.yml: /Volume* is not allowed')
print('docker-compose.yml basic checks OK')
PY

python3 <<'PY'
try:
    import yaml
except ImportError:
    print('WARN: PyYAML unavailable; skipped YAML structural validation')
    raise SystemExit(0)
doc = yaml.safe_load(open('docker-compose.yml', encoding='utf-8'))
services = doc.get('services')
if not isinstance(services, dict) or set(services) != {'mailhog'}:
    raise SystemExit('compose: expected exactly one service maildev')
svc = services['mailhog']
if svc.get('image') != 'mailhog/mailhog:v1.0.1':
    raise SystemExit('compose: image must be maildev/maildev:3.0.0')
if svc.get('container_name') != 'mailhog':
    raise SystemExit('compose: container_name must be mailhog')
if svc.get('restart') != 'unless-stopped':
    raise SystemExit('compose: restart must be unless-stopped')
if svc.get('user') != '1000:1000':
    raise SystemExit('compose: user must be 1000:1000')
ports = svc.get('ports') or []
if '1025:1025' not in ports or '8025:8025' not in ports:
    raise SystemExit('compose: ports must include 1025:1025 and 8025:8025')
if 'healthcheck' not in svc:
    raise SystemExit('compose: healthcheck is required')
if 'privileged' in svc or svc.get('network_mode') == 'host' or 'build' in svc:
    raise SystemExit('compose: privileged/host-network/build is prohibited')
meta = (doc.get('x-app-meta') or {}).get('web') or {}
if meta.get('port') != 8025 or meta.get('protocol') != 'http':
    raise SystemExit('compose: x-app-meta.web must be 8025/http')
print('compose YAML structure OK')
PY

if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    docker compose -f docker-compose.yml config -q
    echo 'docker compose config OK'
else
    echo 'WARN: docker compose CLI unavailable; skipped compose config validation' >&2
fi

# --- text hygiene ---
python3 - "${FILES[@]}" <<'PY'
import sys
for path in sys.argv[1:]:
    raw = open(path, 'rb').read()
    if raw.startswith(b'\xef\xbb\xbf'):
        raise SystemExit(f'{path}: UTF-8 BOM is not allowed')
    if b'\r\n' in raw:
        raise SystemExit(f'{path}: CRLF is not allowed')
print('text hygiene OK')
PY

# --- package exactly four files ---
mkdir -p "$DIST"
tar -czf "$OUT" "${FILES[@]}"
mapfile -t entries < <(tar -tzf "$OUT" | sed 's|^\./||')
if [ "${#entries[@]}" -ne 4 ]; then
    echo "ERROR: archive must contain exactly 4 files, found ${#entries[@]}" >&2
    printf '  %s\n' "${entries[@]}" >&2
    exit 1
fi
for f in "${FILES[@]}"; do
    printf '%s\n' "${entries[@]}" | grep -qx "$f" || die "archive missing $f"
done

echo ">>> Package: $OUT"
sha256sum "$OUT"
tar -tzf "$OUT"
