#!/bin/bash
cd "$HOME/FreeiBoot-master"
for f in uart clock interrupt timer pmu chipid a4 platform; do
  echo "===== hardware/$f.h ====="
  grep -nE '#define' plat-a4/includes/hardware/$f.h 2>/dev/null | head -12
  echo
done
