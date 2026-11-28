#!/bin/bash
# Phase A: host unit tests through the tree's own Linux path
rm -rf "$HOME/iboot" && cp -a /mnt/e/iOS/iboot "$HOME/iboot" && cd "$HOME/iboot" || exit 1
echo "tree copied: $(git log --oneline -1 2>/dev/null)"
make HOST_CC=clang -j4 > /tmp/build-tests.log 2>&1
echo "EXIT=$?"
echo "--- last 60 lines ---"
tail -60 /tmp/build-tests.log
