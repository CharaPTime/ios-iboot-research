#!/bin/bash
# Generate the MIB header that the real build generates in its "headers" pass.
# Output goes to the build include dir, matching makefiles/headers.mk behaviour.
set -e
cd "$HOME/iboot"
OUT="build-fw/build/include/lib/mib"
mkdir -p "$OUT"
awk -f lib/mib/mib_gen_hdr.awk "$OUT" lib/mib/mib.base
echo "generated: $OUT/mib_nodes.h ($(wc -l < "$OUT/mib_nodes.h") lines)"
