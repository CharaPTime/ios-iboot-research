#!/bin/bash
# Download the iPad2,1 iOS 9.0 (13A344) restore IPSW into the WSL filesystem.
set -e
mkdir -p "$HOME/ipsw"
cd "$HOME/ipsw"
URL='https://secure-appldnld.apple.com/ios9/058-15433-20150916-2CFDDE78-5678-11E5-B33D-EDF76CA99CB1/iPad2,1_9.0_13A344_Restore.ipsw'
OUT='iPad2,1_9.0_13A344_Restore.ipsw'
echo "downloading -> $PWD/$OUT"
curl -L --retry 5 --retry-delay 3 -C - -o "$OUT" "$URL"
ls -l "$OUT"
sha1sum "$OUT"
