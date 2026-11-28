#!/bin/bash
P="http://172.19.224.1:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120'
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
TS=${1:-20240919113218}
mkdir -p "$OUT"

fetch() {  # $1=url  $2=outfile
  curl -sS --compressed --max-time 120 -x "$P" -L -A "$UA" "$1" -o "$2" 2>/tmp/e || true
  if head -c 2 "$2" | od -An -tx1 | grep -qi '1f 8b'; then
    mv "$2" "$2.gz" && gunzip -f "$2.gz" && mv "$2.gz" "$2" 2>/dev/null || true
  fi
  echo "  $(stat -c%s "$2" 2>/dev/null) bytes  $(head -c 40 "$2" | tr -d '\0' | tr '\n' ' ')"
}

echo "== Firmware_Keys/9.x @ $TS =="
fetch "https://web.archive.org/web/${TS}id_/https://www.theiphonewiki.com/wiki/Firmware_Keys/9.x" "$OUT/keys-9x.html"

echo
echo "== iPad2 rows =="
python3 - "$OUT/keys-9x.html" <<'PY'
import re, sys
d = open(sys.argv[1], encoding='utf-8', errors='replace').read()
text = re.sub('<script.*?</script>', ' ', d, flags=re.S)
rows = re.split(r'<tr[^>]*>', text)
for r in rows:
    if 'iPad2' in r:
        cells = [re.sub('<[^>]+>', '', c).strip() for c in re.split(r'<t[dh][^>]*>', r)]
        cells = [c for c in cells if c]
        if cells:
            print(' | '.join(cells)[:300])
PY
