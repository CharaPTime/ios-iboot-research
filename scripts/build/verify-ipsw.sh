#!/bin/bash
for f in "$HOME/ipsw/x/iBoot.k93.RELEASE.img3" "$HOME/ipsw/x/LLB.k93.RELEASE.img3"; do
  echo "########## $f"
  python3 /mnt/e/iOS/iboot-build/img3-verify.py "$f"
  echo
done
echo "== other all_flash entries =="
python3 - <<'PY'
import zipfile, os
zf = zipfile.ZipFile(os.path.expanduser('~/ipsw/iPad2,1_9.0_13A344_Restore.ipsw'))
for n in zf.namelist():
    if n.startswith('Firmware/all_flash') or n.startswith('Firmware/dfu'):
        print('  %-70s %d' % (n, zf.getinfo(n).file_size))
PY
